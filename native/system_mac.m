// Lo que BloodyTerm le pide a macOS por su cuenta: la lista de letras y dónde van los botones de la ventana.
#include <AppKit/AppKit.h>
#include <CoreText/CoreText.h>
#include <objc/runtime.h>
#include <stdint.h>
#include <string.h>

// Mide lo mismo en letras finas, anchas y números.
static bool fixed_width(CTFontRef f) {
    const UniChar c[4] = {'i', 'M', '0', '.'};
    CGGlyph g[4];
    CGSize w[4];
    if (!CTFontGetGlyphsForCharacters(f, c, g, 4)) return false;
    CTFontGetAdvancesForGlyphs(f, kCTFontOrientationHorizontal, g, w, 4);
    for (int i = 1; i < 4; i++) if (w[i].width != w[0].width) return false;
    return w[0].width > 0;
}

// Una letra de símbolos, como Webdings, tiene dibujos donde van las letras.
static bool has_letters(CTFontRef f) {
    if ((CTFontGetSymbolicTraits(f) & kCTFontTraitClassMask) == kCTFontClassSymbolic) return false;
    const UniChar c[3] = {'a', 'Z', '5'};
    CGGlyph g[3];
    if (!CTFontGetGlyphsForCharacters(f, c, g, 3)) return false;
    // Las de símbolos dicen tener letras, pero no figuran como usables para el inglés.
    CFArrayRef langs = CTFontCopySupportedLanguages(f);
    if (!langs) return false;
    bool en = CFArrayContainsValue(langs, CFRangeMake(0, CFArrayGetCount(langs)), CFSTR("en"));
    CFRelease(langs);
    return en;
}

// Familias instaladas, una por línea. Devuelve los bytes escritos.
uint64_t bt_fonts(int32_t fixed, uint8_t *out, size_t cap) {
    uint64_t used = 0;
    @autoreleasepool {
        CFArrayRef all = CTFontManagerCopyAvailableFontFamilyNames();
        if (!all) return 0;
        for (CFIndex i = 0; i < CFArrayGetCount(all); i++) {
            CFStringRef name = CFArrayGetValueAtIndex(all, i);
            char text[256];
            if (!CFStringGetCString(name, text, sizeof text, kCFStringEncodingUTF8) || text[0] == '.' || !text[0]) continue;
            CTFontRef f = CTFontCreateWithName(name, 100, NULL);
            if (!f) continue;
            bool good = has_letters(f) && (!fixed || fixed_width(f));
            CFRelease(f);
            size_t n = strlen(text);
            if (!good || used + n + 1 > cap) continue;
            memcpy(out + used, text, n);
            out[used + n] = '\n';
            used += n + 1;
        }
        CFRelease(all);
    }
    return used;
}

// La barra compacta mide casi lo mismo que la de pestañas, así que los tres botones quedan en su misma línea.
// Devuelve en puntos la altura de su centro (`out[0]`) y dónde termina el último (`out[1]`): cambian según la versión de macOS.
void bt_compact_bar(float *out, size_t n) {
    @autoreleasepool {
        for (NSWindow *w in NSApp.windows) {
            if (!w.toolbar) continue;
            w.toolbarStyle = NSWindowToolbarStyleUnifiedCompact;
            [w layoutIfNeeded];
            NSButton *b = [w standardWindowButton:NSWindowZoomButton];
            if (!b || n < 2) continue;
            NSRect r = [b convertRect:b.bounds toView:nil];
            out[0] = (float)(w.frame.size.height - NSMidY(r));
            out[1] = (float)NSMaxX(r);
        }
    }
}

// Las contraseñas y las preguntas de ssh acá las resuelven programas del sistema: ver `secrets.blood`.
int32_t bt_secret_put(const uint8_t *key, size_t key_len, const uint8_t *value, size_t len) { (void)key; (void)key_len; (void)value; (void)len; return 0; }
int64_t bt_secret_get(const uint8_t *key, size_t key_len, uint8_t *out, size_t cap) { (void)key; (void)key_len; (void)out; (void)cap; return -1; }
void bt_secret_drop(const uint8_t *key, size_t key_len) { (void)key; (void)key_len; }
int64_t bt_ask(const uint8_t *prompt, size_t len, int32_t show, uint8_t *out, size_t cap) { (void)prompt; (void)len; (void)show; (void)out; (void)cap; return -1; }
int32_t bt_quit_ssh(void) { return 0; }

// Mantener una letra apretada para elegir su acento. La vista es de `pkg/ui` (Blood 0.0.27), que ya le pasa las teclas al
// sistema pero ignora qué letra hay que reemplazar. Acá se completa eso, sin tocar la biblioteca.
static bool hold_on = true;
static IMP old_insert, old_mark, old_command, old_interpret, old_rect, old_next;
static bool menu_open;      // El sistema mostró las opciones, y las flechas, Enter y Esc son suyos.
static bool asked;          // Preguntó dónde ponerlas: esta letra tiene acentos.
static bool inserted;       // Escribió algo.
static bool commanded;      // Devolvió la tecla: no era para él.
static int repeats;         // De la tecla que se mantiene apretada.

static const NSRange nowhere = {NSNotFound, 0};

static void write_text(id view, id text, NSRange range) {
    inserted = true;
    ((void (*)(id, SEL, id, NSRange))old_insert)(view, @selector(insertText:replacementRange:), text, range);
}

// Lo que hay que borrar antes viaja como caracteres 127 delante del texto, así llega todo junto y en orden: ver `split_erase`.
static void insert_text(id view, SEL sel, id text, NSRange range) {
    (void)sel;
    if (range.location != NSNotFound && range.length > 0 && range.length <= 8 && ![view hasMarkedText]) {
        NSString *plain = [text isKindOfClass:NSAttributedString.class] ? [text string] : text;
        text = [[@"" stringByPaddingToLength:range.length withString:@"\x7f" startingAtIndex:0] stringByAppendingString:plain];
    }
    write_text(view, text, range);
}

// Con las flechas el acento queda a prueba hasta confirmarlo: la letra que reemplaza se borra al empezar.
static void mark_text(id view, SEL sel, id text, NSRange picked, NSRange range) {
    if (range.location != NSNotFound && range.length > 0 && range.length <= 8 && ![view hasMarkedText]) insert_text(view, sel, @"", range);
    ((void (*)(id, SEL, id, NSRange, NSRange))old_mark)(view, sel, text, picked, nowhere);
}

static void do_command(id view, SEL sel, SEL command) {
    commanded = true;
    ((void (*)(id, SEL, SEL))old_command)(view, sel, command);
}

static NSRect first_rect(id view, SEL sel, NSRange range, NSRangePointer actual) {
    asked = true;
    return ((NSRect (*)(id, SEL, NSRange, NSRangePointer))old_rect)(view, sel, range, actual);
}

static void interpret(id view, SEL sel, NSArray<NSEvent *> *events) {
    void (*system)(id, SEL, id) = (void (*)(id, SEL, id))old_interpret;
    NSEvent *e = events.firstObject;
    NSEventModifierFlags chord = NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption;
    bool letter = e.type == NSEventTypeKeyDown && !(e.modifierFlags & chord) && e.characters.length > 0 && ![view hasMarkedText];
    inserted = false;
    if (!letter || !e.isARepeat) {
        repeats = 0;
        asked = false;
        system(view, sel, events);
        if (inserted) menu_open = false;
        return;
    }
    repeats++;
    if (!hold_on) { write_text(view, e.characters, nowhere); return; }
    if (asked) menu_open = true;
    // Una letra sin acentos se repite, como en cualquier terminal. Se espera a la segunda vez para saber si los tiene.
    if (!asked && repeats > 2) { write_text(view, e.characters, nowhere); return; }
    system(view, sel, events);
    if (asked) menu_open = true;
}

// `pkg/ui` manda las teclas con nombre directo al programa. Con las opciones a la vista son para elegir.
static bool menu_key(NSEvent *e) {
    if (!menu_open || e.type != NSEventTypeKeyDown || (e.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl))) return false;
    switch (e.keyCode) { case 36: case 48: case 49: case 51: case 53: case 76: case 123: case 124: case 125: case 126: return true; }
    return false;
}

static NSEvent *next_event(id app, SEL sel, NSEventMask mask, NSDate *until, NSRunLoopMode mode, BOOL take) {
    NSEvent *(*system)(id, SEL, NSEventMask, NSDate *, NSRunLoopMode, BOOL) = (NSEvent *(*)(id, SEL, NSEventMask, NSDate *, NSRunLoopMode, BOOL))old_next;
    NSEvent *e = system(app, sel, mask, until, mode, take);
    while (take && e && menu_key(e)) {
        NSView *view = (NSView *)e.window.firstResponder;
        if (![view isKindOfClass:NSClassFromString(@"UiMetalView")]) break;
        bool arrow = e.keyCode >= 123;
        commanded = false;
        BOOL took = [view.inputContext handleEvent:e];
        if (!arrow || !took || commanded) menu_open = false;
        if (!took || commanded) break;
        e = system(app, sel, mask, NSDate.distantPast, mode, take);
    }
    return e;
}

static IMP replace(Class c, SEL sel, IMP with) {
    Method m = class_getInstanceMethod(c, sel);
    if (!m) return NULL;
    IMP was = method_getImplementation(m);
    // Si el método es heredado se agrega a esta clase, sin cambiárselo a las demás.
    if (!class_addMethod(c, sel, with, method_getTypeEncoding(m))) method_setImplementation(m, with);
    return was;
}

void bt_hold_letters(int32_t on) {
    hold_on = on != 0;
    Class view = NSClassFromString(@"UiMetalView");
    if (old_insert || !view || !NSApp) return;
    if (![view instancesRespondToSelector:@selector(insertText:replacementRange:)]) return;
    old_command = replace(view, @selector(doCommandBySelector:), (IMP)do_command);
    old_rect = replace(view, @selector(firstRectForCharacterRange:actualRange:), (IMP)first_rect);
    old_next = replace(object_getClass(NSApp), @selector(nextEventMatchingMask:untilDate:inMode:dequeue:), (IMP)next_event);
    old_insert = replace(view, @selector(insertText:replacementRange:), (IMP)insert_text);
    old_mark = replace(view, @selector(setMarkedText:selectedRange:replacementRange:), (IMP)mark_text);
    old_interpret = replace(view, @selector(interpretKeyEvents:), (IMP)interpret);
}

// Archivos arrastrados desde el Finder. `pkg/ui` (Blood 0.0.27) no los recibe: se le agrega a su vista lo que macOS pide.
// Acá solo se anota; la app pregunta en cada vuelta con `bt_drop_zone`.
static NSRect drop_area;            // En partes de la vista, desde arriba.
static bool drop_over;
static NSMutableData *dropped;      // Rutas, cada una terminada en cero.

static NSDragOperation drag_over(id view, SEL sel, id<NSDraggingInfo> info) {
    (void)sel;
    NSRect b = [view bounds];
    NSPoint p = [view convertPoint:info.draggingLocation fromView:nil];
    drop_over = false;
    if (b.size.width < 1 || b.size.height < 1 || !(info.draggingSourceOperationMask & NSDragOperationCopy)) return NSDragOperationNone;
    CGFloat x = (p.x - b.origin.x) / b.size.width, y = (p.y - b.origin.y) / b.size.height;
    if (![view isFlipped]) y = 1 - y;
    drop_over = x >= NSMinX(drop_area) && x < NSMaxX(drop_area) && y >= NSMinY(drop_area) && y < NSMaxY(drop_area);
    return drop_over ? NSDragOperationCopy : NSDragOperationNone;
}

static void drag_out(id view, SEL sel, id<NSDraggingInfo> info) { (void)view; (void)sel; (void)info; drop_over = false; }

static BOOL drag_ready(id view, SEL sel, id<NSDraggingInfo> info) { return drag_over(view, sel, info) != NSDragOperationNone; }

static BOOL drag_drop(id view, SEL sel, id<NSDraggingInfo> info) {
    bool here = drag_over(view, sel, info) != NSDragOperationNone;
    drop_over = false;
    if (!here) return NO;
    NSArray<NSURL *> *urls = [info.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey: @YES}];
    bool any = false;
    for (NSURL *u in urls) {
        // El Finder puede mandar un número de archivo en lugar de la ruta.
        NSURL *f = u.filePathURL ?: u;
        NSString *folder = f.path.stringByDeletingLastPathComponent, *name = nil;
        // El nombre tal como está en el disco: las tildes se pueden escribir de dos maneras.
        if (![f getResourceValue:&name forKey:NSURLNameKey error:NULL] || !name.length) name = f.path.lastPathComponent;
        const char *path = [folder stringByAppendingPathComponent:name].UTF8String;
        if (!path || !*path) continue;
        if (!dropped) dropped = [NSMutableData new];
        [dropped appendBytes:path length:strlen(path) + 1];
        any = true;
    }
    return any;
}

static bool drop_ready(void) {
    static bool ready;
    if (ready) return true;
    Class c = NSClassFromString(@"UiMetalView");
    if (!c || !NSApp) return false;
    for (NSWindow *w in NSApp.windows) {
        NSMutableArray<NSView *> *left = [NSMutableArray new];
        if (w.contentView) [left addObject:w.contentView];
        while (left.count) {
            NSView *v = left.lastObject;
            [left removeLastObject];
            [left addObjectsFromArray:v.subviews];
            if (![v isKindOfClass:c]) continue;
            // Los tipos de `NSDraggingDestination`, para que el sistema los llame bien.
            const struct { SEL sel; IMP to; } add[] = {
                {@selector(draggingEntered:), (IMP)drag_over}, {@selector(draggingUpdated:), (IMP)drag_over}, {@selector(draggingExited:), (IMP)drag_out},
                {@selector(prepareForDragOperation:), (IMP)drag_ready}, {@selector(performDragOperation:), (IMP)drag_drop},
            };
            for (size_t i = 0; i < sizeof add / sizeof *add; i++) {
                Method m = class_getInstanceMethod(NSView.class, add[i].sel);
                struct objc_method_description d = protocol_getMethodDescription(@protocol(NSDraggingDestination), add[i].sel, NO, YES);
                const char *types = m ? method_getTypeEncoding(m) : d.types;
                if (types) class_replaceMethod(c, add[i].sel, add[i].to, types);
            }
            [v registerForDraggedTypes:@[NSPasteboardTypeFileURL]];
            ready = true;
        }
    }
    return ready;
}

int64_t bt_drop_zone(const float *zone, size_t n) {
    @autoreleasepool {
        if (n < 4 || !drop_ready()) return 0;
        drop_area = NSMakeRect(zone[0], zone[1], zone[2], zone[3]);
        if (zone[2] <= 0) drop_over = false;
        return (int64_t)dropped.length * 2 + (drop_over ? 1 : 0);
    }
}

uint64_t bt_drop_take(uint8_t *out, size_t cap) {
    size_t n = dropped.length;
    if (n > cap) return 0;
    if (n) memcpy(out, dropped.bytes, n);
    dropped = nil;
    return n;
}
