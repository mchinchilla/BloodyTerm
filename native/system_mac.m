// Lo que BloodyTerm le pide a macOS por su cuenta: la lista de letras y dónde van los botones de la ventana.
#include <AppKit/AppKit.h>
#include <CoreText/CoreText.h>
#include <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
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
void bt_prefer_x11(int32_t on) { (void)on; }

// Mantener una letra apretada para elegir su acento. La vista es de `pkg/ui` (Blood 0.0.27), que ya le pasa las teclas al
// sistema pero ignora qué letra hay que reemplazar. Acá se completa eso, sin tocar la biblioteca.
static bool hold_on = true;
static IMP old_insert, old_mark, old_command, old_interpret, old_rect, old_next;
static bool menu_open;      // El sistema mostró las opciones, y las flechas, Enter y Esc son suyos.
static bool asked;          // Preguntó dónde ponerlas: esta letra tiene acentos.
static bool inserted;       // Escribió algo.
static bool commanded;      // Devolvió la tecla: no era para él.
static int repeats;         // De la tecla que se mantiene apretada.
static NSEvent *last_mouse;  // Para empezar un arrastre hace falta el evento que lo causó.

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

// Doble clic en la parte libre de la barra. La vista ocupa también ese lugar, así que macOS no lo atiende, y tampoco le pasa esos
// clics a la app: se los mira antes. Ancho de la ventana y alto de la barra, y después los botones, en las medidas de la app.
static NSData *bar_parts;
void bt_bar_parts(const float *parts, size_t n) { bar_parts = [NSData dataWithBytes:parts length:n * sizeof(float)]; }

static bool bar_free(NSEvent *e) {
    NSWindow *w = e.window;
    NSView *view = w.contentView;
    const float *f = bar_parts.bytes;
    size_t n = bar_parts.length / sizeof(float);
    if (!w.toolbar || n < 2 || f[0] < 1 || (w.styleMask & NSWindowStyleMaskFullScreen)) return false;
    // Los tres botones de la ventana son de macOS.
    if (![[view.superview hitTest:e.locationInWindow] isKindOfClass:NSClassFromString(@"UiMetalView")]) return false;
    NSPoint p = [view convertPoint:e.locationInWindow fromView:nil];
    CGFloat k = f[0] / view.bounds.size.width, x = p.x * k, y = (view.isFlipped ? p.y : view.bounds.size.height - p.y) * k;
    if (y < 0 || y >= f[1]) return false;
    for (size_t i = 2; i + 3 < n; i += 4) if (x >= f[i] && x < f[i] + f[i + 2] && y >= f[i + 1] && y < f[i + 1] + f[i + 3]) return false;
    return true;
}

// Verdadero si el clic ya se usó: con la ventana agrandada caería adentro de la terminal.
static bool bar_click(NSEvent *e) {
    static bool first;      // El primer clic también tiene que ser acá, y no en una pestaña que se cerró.
    bool here = bar_free(e), twice = here && first && e.clickCount == 2;
    first = here && e.clickCount == 1;
    // Lo que diga Ajustes del Sistema > Escritorio y Dock: agrandar, que es lo habitual, minimizar o nada.
    NSString *what = [NSUserDefaults.standardUserDefaults stringForKey:@"AppleActionOnDoubleClick"];
    if (!twice || [what isEqual:@"None"]) return false;
    NSWindow *w = e.window;
    bool small = [what isEqual:@"Minimize"];
    // Afuera de este evento: cambiar el tamaño manda otros.
    dispatch_async(dispatch_get_main_queue(), ^{ if (small) [w performMiniaturize:nil]; else [w performZoom:nil]; });
    return true;
}

static NSEvent *next_event(id app, SEL sel, NSEventMask mask, NSDate *until, NSRunLoopMode mode, BOOL take) {
    NSEvent *(*system)(id, SEL, NSEventMask, NSDate *, NSRunLoopMode, BOOL) = (NSEvent *(*)(id, SEL, NSEventMask, NSDate *, NSRunLoopMode, BOOL))old_next;
    NSEvent *e = system(app, sel, mask, until, mode, take);
    if (take && (e.type == NSEventTypeLeftMouseDown || e.type == NSEventTypeLeftMouseDragged)) last_mouse = e;
    if (take && e.type == NSEventTypeLeftMouseDown && bar_click(e)) return system(app, sel, mask, NSDate.distantPast, mode, take);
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

int32_t bt_wake_on(uint64_t window) { (void)window; return 0; }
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

// Archivos arrastrados: desde el Finder, y del servidor hacia afuera. `pkg/ui` (Blood 0.0.27) no lo ofrece: se le agrega a
// su vista lo que macOS pide. Acá solo se anota; la app pregunta en cada vuelta con `bt_drop_zone` y `bt_drag_waiting`.
static NSRect drop_area[2];         // Servidor y este equipo, en partes de la vista, desde arriba.
static bool drop_over[2];
static bool own_dropped;            // Lo nuestro se soltó en el panel de este equipo.
static bool own_drag;               // Hay un arrastre nuestro en marcha.
static NSMutableData *dropped;      // Rutas, cada una terminada en cero.

// Lo que se arrastra del servidor se promete: recién al soltarlo se sabe adónde va, y ahí se baja.
@interface BtDragOut : NSObject <NSDraggingSource, NSFilePromiseProviderDelegate>
@end
static BtDragOut *out_source;
static NSOperationQueue *out_queue;
static NSMutableData *out_asked;    // Pedidos: número, equipo, tipo, origen y destino, cada uno terminado en cero.
static NSMutableDictionary<NSNumber *, void (^)(NSError *)> *out_waiting;
static int64_t out_last;

@implementation BtDragOut
- (NSDragOperation)draggingSession:(NSDraggingSession *)s sourceOperationMaskForDraggingContext:(NSDraggingContext)c { (void)s; (void)c; return NSDragOperationCopy; }
- (void)draggingSession:(NSDraggingSession *)s endedAtPoint:(NSPoint)p operation:(NSDragOperation)o { (void)s; (void)p; (void)o; own_drag = false; drop_over[1] = false; }
- (NSString *)filePromiseProvider:(NSFilePromiseProvider *)f fileNameForType:(NSString *)type { (void)type; return [f.userInfo[2] lastPathComponent]; }
- (NSOperationQueue *)operationQueueForFilePromiseProvider:(NSFilePromiseProvider *)f { (void)f; return out_queue; }
- (void)filePromiseProvider:(NSFilePromiseProvider *)f writePromiseToURL:(NSURL *)url completionHandler:(void (^)(NSError *))done {
    // No corre en el hilo de la ventana.
    @synchronized(out_waiting) {
        out_last++;
        out_waiting[@(out_last)] = [done copy];
        NSArray<NSString *> *what = f.userInfo;
        for (NSString *t in @[@(out_last).stringValue, what[0], what[1], what[2], url.path]) {
            const char *c = t.UTF8String;
            [out_asked appendBytes:c length:strlen(c) + 1];
        }
    }
}
@end

// Empieza a arrastrar afuera de la app. `data` trae el equipo y, por cada cosa, "f" o "d" y su ruta en el servidor.
int32_t bt_drag_out(const uint8_t *data, size_t n) {
    @autoreleasepool {
        NSView *view = (NSView *)last_mouse.window.contentView;
        view = [last_mouse.window.firstResponder isKindOfClass:NSView.class] ? (NSView *)last_mouse.window.firstResponder : view;
        if (own_drag || !view || !n || data[n - 1] || !(NSEvent.pressedMouseButtons & 1)) return 0;
        NSMutableArray<NSString *> *parts = [NSMutableArray new];
        for (size_t at = 0; at < n;) {
            size_t len = strlen((const char *)data + at);
            NSString *s = [[NSString alloc] initWithBytes:data + at length:len encoding:NSUTF8StringEncoding];
            if (!s) return 0;
            [parts addObject:s];
            at += len + 1;
        }
        if (!out_source) {
            out_source = [BtDragOut new];
            out_queue = [NSOperationQueue new];
            out_asked = [NSMutableData new];
            out_waiting = [NSMutableDictionary new];
        }
        NSPoint p = [view convertPoint:last_mouse.locationInWindow fromView:nil];
        NSMutableArray<NSDraggingItem *> *items = [NSMutableArray new];
        for (NSUInteger i = 1; i + 1 < parts.count; i += 2) {
            bool folder = [parts[i] isEqual:@"d"];
            UTType *type = folder ? UTTypeFolder : [UTType typeWithFilenameExtension:parts[i + 1].pathExtension conformingToType:UTTypeData] ?: UTTypeData;
            NSFilePromiseProvider *f = [[NSFilePromiseProvider alloc] initWithFileType:type.identifier delegate:out_source];
            f.userInfo = @[parts[0], parts[i], parts[i + 1]];
            NSDraggingItem *item = [[NSDraggingItem alloc] initWithPasteboardWriter:f];
            [item setDraggingFrame:NSMakeRect(p.x - 16, p.y - 16, 32, 32) contents:[NSWorkspace.sharedWorkspace iconForContentType:type]];
            [items addObject:item];
        }
        if (!items.count) return 0;
        own_dropped = false;
        own_drag = [view beginDraggingSessionWithItems:items event:last_mouse source:out_source] != nil;
        return own_drag ? 1 : 0;
    }
}

// También cuenta como afuera otra ventana que la tape.
int32_t bt_drag_left(void) {
    NSWindow *w = last_mouse.window;
    return w && [NSWindow windowNumberAtPoint:NSEvent.mouseLocation belowWindowWithWindowNumber:0] != w.windowNumber ? 1 : 0;
}

int64_t bt_drag_waiting(void) {
    if (!out_waiting) return 0;
    @synchronized(out_waiting) { return (int64_t)out_asked.length; }
}

uint64_t bt_drag_take(uint8_t *out, size_t cap) {
    if (!out_waiting) return 0;
    @synchronized(out_waiting) {
        size_t n = out_asked.length;
        if (n > cap) return 0;
        if (n) memcpy(out, out_asked.bytes, n);
        out_asked.length = 0;
        return n;
    }
}

// Avisa a quien lo recibió que el archivo ya está entero, o que no va a estar.
void bt_drag_done(int64_t id, int32_t ok) {
    void (^done)(NSError *) = nil;
    if (!out_waiting) return;
    @synchronized(out_waiting) {
        done = out_waiting[@(id)];
        [out_waiting removeObjectForKey:@(id)];
    }
    // Lo que falló ya lo dice la app: así el Finder no muestra otro cartel.
    if (done) done(ok ? nil : [NSError errorWithDomain:NSCocoaErrorDomain code:NSUserCancelledError userInfo:nil]);
}

static NSDictionary *only_files(void) { return @{NSPasteboardURLReadingFileURLsOnlyKey: @YES}; }

static NSDragOperation drag_over(id view, SEL sel, id<NSDraggingInfo> info) {
    (void)sel;
    NSRect b = [view bounds];
    NSPoint p = [view convertPoint:info.draggingLocation fromView:nil];
    drop_over[0] = drop_over[1] = false;
    if (b.size.width < 1 || b.size.height < 1 || !(info.draggingSourceOperationMask & NSDragOperationCopy)) return NSDragOperationNone;
    // Lo nuestro viene del servidor, así que solo puede caer en este equipo.
    int side = out_source && info.draggingSource == out_source ? 1 : 0;
    if (!side && ![info.draggingPasteboard canReadObjectForClasses:@[NSURL.class] options:only_files()]) return NSDragOperationNone;
    CGFloat x = (p.x - b.origin.x) / b.size.width, y = (p.y - b.origin.y) / b.size.height;
    if (![view isFlipped]) y = 1 - y;
    NSRect r = drop_area[side];
    drop_over[side] = x >= NSMinX(r) && x < NSMaxX(r) && y >= NSMinY(r) && y < NSMaxY(r);
    return drop_over[side] ? NSDragOperationCopy : NSDragOperationNone;
}

static void drag_away(id view, SEL sel, id<NSDraggingInfo> info) { (void)view; (void)sel; (void)info; drop_over[0] = drop_over[1] = false; }

static BOOL drag_ready(id view, SEL sel, id<NSDraggingInfo> info) { return drag_over(view, sel, info) != NSDragOperationNone; }

static BOOL drag_drop(id view, SEL sel, id<NSDraggingInfo> info) {
    bool here = drag_over(view, sel, info) != NSDragOperationNone, own = drop_over[1];
    drop_over[0] = drop_over[1] = false;
    if (!here) return NO;
    if (own) { own_dropped = true; return YES; }
    NSArray<NSURL *> *urls = [info.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:only_files()];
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
                {@selector(draggingEntered:), (IMP)drag_over}, {@selector(draggingUpdated:), (IMP)drag_over}, {@selector(draggingExited:), (IMP)drag_away},
                {@selector(prepareForDragOperation:), (IMP)drag_ready}, {@selector(performDragOperation:), (IMP)drag_drop},
            };
            for (size_t i = 0; i < sizeof add / sizeof *add; i++) {
                Method m = class_getInstanceMethod(NSView.class, add[i].sel);
                struct objc_method_description d = protocol_getMethodDescription(@protocol(NSDraggingDestination), add[i].sel, NO, YES);
                const char *types = m ? method_getTypeEncoding(m) : d.types;
                if (types) class_replaceMethod(c, add[i].sel, add[i].to, types);
            }
            [v registerForDraggedTypes:[@[NSPasteboardTypeFileURL] arrayByAddingObjectsFromArray:NSFilePromiseReceiver.readableDraggedTypes]];
            ready = true;
        }
    }
    return ready;
}

int64_t bt_drop_zone(uint64_t window, const float *zone, size_t n) {
    (void)window;
    @autoreleasepool {
        if (n < 8 || !drop_ready()) return 0;
        for (int i = 0; i < 2; i++) {
            drop_area[i] = NSMakeRect(zone[i * 4], zone[i * 4 + 1], zone[i * 4 + 2], zone[i * 4 + 3]);
            if (drop_area[i].size.width <= 0) drop_over[i] = false;
        }
        int64_t state = (int64_t)dropped.length * 16 + (drop_over[0] ? 1 : 0) + (drop_over[1] ? 2 : 0) + (own_dropped ? 4 : 0) + (own_drag ? 8 : 0);
        own_dropped = false;
        return state;
    }
}

uint64_t bt_drop_take(uint8_t *out, size_t cap) {
    size_t n = dropped.length;
    if (n > cap) return 0;
    if (n) memcpy(out, dropped.bytes, n);
    dropped = nil;
    return n;
}

// Telnet y puerto serie de Windows: acá los hace `line.blood`.
int32_t bt_line_console(void) { return 0; }
int32_t bt_line_say(const uint8_t *data, size_t len) { (void)data; (void)len; return 0; }
int64_t bt_line_size(void) { return 0; }
int64_t bt_line_telnet(const uint8_t *host, size_t len, int32_t to, uint8_t *out, size_t cap) { (void)host; (void)len; (void)to; (void)out; (void)cap; return -1; }
int64_t bt_line_serial(const uint8_t *name, size_t len, uint32_t speed, const uint8_t *frame, size_t frame_len, int32_t flow, uint8_t *out, size_t cap) { (void)name; (void)len; (void)speed; (void)frame; (void)frame_len; (void)flow; (void)out; (void)cap; return -3; }
int32_t bt_line_start(void) { return 0; }
int64_t bt_line_wait(uint32_t ms, uint8_t *out, size_t cap) { (void)ms; (void)out; (void)cap; return 6; }
void bt_line_send(const uint8_t *data, size_t len) { (void)data; (void)len; }
void bt_line_hold(void) {}
int32_t bt_line_break(const uint8_t *mark, size_t len) { (void)mark; (void)len; return 0; }
uint64_t bt_line_ports(uint8_t *out, size_t cap) { (void)out; (void)cap; return 0; }
uint64_t bt_pythons(uint8_t *out, size_t cap) { (void)out; (void)cap; return 0; }

// "Acerca de" en el menú de la app, que arma la biblioteca sin él. Abre la pantalla propia, no el panel de macOS.
static bool about_asked;

@interface BTAbout : NSObject
@end
@implementation BTAbout
- (void)show:(id)sender { (void)sender; about_asked = true; }
@end

void bt_about_menu(const uint8_t *title, size_t n) {
    @autoreleasepool {
        static BTAbout *target;
        static NSMenuItem *item;
        NSMenu *menu = NSApp.mainMenu.numberOfItems > 0 ? [NSApp.mainMenu itemAtIndex:0].submenu : nil;
        NSString *text = [[NSString alloc] initWithBytes:title length:n encoding:NSUTF8StringEncoding];
        if (!menu || !text) return;
        if (!item) {
            target = [BTAbout new];
            item = [[NSMenuItem alloc] initWithTitle:text action:@selector(show:) keyEquivalent:@""];
            item.target = target;
            [menu insertItem:item atIndex:0];
            [menu insertItem:[NSMenuItem separatorItem] atIndex:1];
        }
        item.title = text;
    }
}

int32_t bt_about_asked(void) {
    bool was = about_asked;
    about_asked = false;
    return was;
}

int32_t bt_soft_draw(int32_t on) { (void)on; return 0; }
void bt_alert(const uint8_t *text, size_t n) { (void)text; (void)n; }
int32_t bt_trash(const uint8_t *paths, size_t n) { (void)paths; (void)n; return 0; }
size_t bt_take_env(const uint8_t *name, size_t len, uint8_t *out, size_t cap) { (void)name; (void)len; (void)out; (void)cap; return 0; }
