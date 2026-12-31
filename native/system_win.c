// La lista de letras de Windows.
#ifndef UNICODE
#define UNICODE
#endif
#include <windows.h>
#include <stdint.h>
#include <string.h>

typedef struct { uint8_t *out; size_t cap, used; int32_t fixed; } List;

static int CALLBACK each(const LOGFONTW *lf, const TEXTMETRICW *tm, DWORD type, LPARAM arg) {
    List *l = (List *)arg;
    // Las que empiezan con @ son las mismas giradas; las de mapa de bits no se pueden agrandar.
    if (lf->lfFaceName[0] == L'@' || !lf->lfFaceName[0] || lf->lfCharSet == SYMBOL_CHARSET || (type & RASTER_FONTTYPE)) return 1;
    if (l->fixed && (lf->lfPitchAndFamily & 3) != FIXED_PITCH) return 1;
    (void)tm;
    char name[LF_FACESIZE * 4];
    int n = WideCharToMultiByte(CP_UTF8, 0, lf->lfFaceName, -1, name, sizeof name, NULL, NULL) - 1;
    if (n <= 0 || l->used + (size_t)n + 1 > l->cap) return 1;
    // Cada familia viene una vez por alfabeto.
    for (size_t at = 0; at < l->used;) {
        const uint8_t *end = memchr(l->out + at, '\n', l->used - at);
        size_t len = (size_t)(end - (l->out + at));
        if (len == (size_t)n && !memcmp(l->out + at, name, len)) return 1;
        at += len + 1;
    }
    memcpy(l->out + l->used, name, (size_t)n);
    l->out[l->used + (size_t)n] = '\n';
    l->used += (size_t)n + 1;
    return 1;
}

uint64_t bt_fonts(int32_t fixed, uint8_t *out, size_t cap) {
    List l = {out, cap, 0, fixed};
    LOGFONTW want = {0};
    want.lfCharSet = DEFAULT_CHARSET;
    HDC dc = GetDC(NULL);
    if (!dc) return 0;
    EnumFontFamiliesExW(dc, &want, (FONTENUMPROCW)each, (LPARAM)&l, 0);
    ReleaseDC(NULL, dc);
    return l.used;
}

void bt_compact_bar(float *out, size_t n) { (void)out; (void)n; }
