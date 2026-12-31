// Lo que BloodyTerm le pide a macOS por su cuenta: la lista de letras y dónde van los botones de la ventana.
#include <AppKit/AppKit.h>
#include <CoreText/CoreText.h>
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
