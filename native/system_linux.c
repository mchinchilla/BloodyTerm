// Lo que BloodyTerm le pide a Linux por su cuenta: la lista de letras, por qué pantalla abrir y arrastrar archivos con otras apps.
#define _GNU_SOURCE
#include <ctype.h>
#include <dirent.h>
#include <dlfcn.h>
#include <errno.h>
#include <fontconfig/fontconfig.h>
#include <ftw.h>
#include <signal.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include <xcb/xcb.h>

// Familias instaladas, una por línea. Devuelve los bytes escritos.
uint64_t bt_fonts(int32_t fixed, uint8_t *out, size_t cap) {
    uint64_t used = 0;
    FcPattern *any = FcPatternCreate();
    FcObjectSet *want = FcObjectSetBuild(FC_FAMILY, FC_SPACING, FC_CHARSET, (char *)0);
    FcFontSet *all = any && want ? FcFontList(NULL, any, want) : NULL;
    for (int i = 0; all && i < all->nfont; i++) {
        FcChar8 *name;
        FcCharSet *has;
        int spacing = FC_PROPORTIONAL;
        // El primero es el nombre con el que se la puede pedir.
        if (FcPatternGetString(all->fonts[i], FC_FAMILY, 0, &name) != FcResultMatch || !name[0] || name[0] == '.') continue;
        FcPatternGetInteger(all->fonts[i], FC_SPACING, 0, &spacing);
        if (fixed && spacing != FC_MONO && spacing != FC_DUAL && spacing != FC_CHARCELL) continue;
        // Una letra de símbolos no sirve para leer.
        if (FcPatternGetCharSet(all->fonts[i], FC_CHARSET, 0, &has) != FcResultMatch || !FcCharSetHasChar(has, 'a') || !FcCharSetHasChar(has, 'Z') || !FcCharSetHasChar(has, '5')) continue;
        size_t n = strlen((const char *)name);
        if (used + n + 1 > cap) continue;
        // Viene una por cada variante.
        bool seen = false;
        for (uint64_t at = 0; at < used && !seen;) {
            uint64_t len = (uint64_t)((uint8_t *)memchr(out + at, '\n', used - at) - (out + at));
            seen = len == n && !memcmp(out + at, name, n);
            at += len + 1;
        }
        if (seen) continue;
        memcpy(out + used, name, n);
        out[used + n] = '\n';
        used += n + 1;
    }
    if (all) FcFontSetDestroy(all);
    if (want) FcObjectSetDestroy(want);
    if (any) FcPatternDestroy(any);
    return used;
}

// La biblioteca de ventanas elige Wayland si está. Ahí GNOME no le pone barra a la ventana, así que no se la puede mover, y
// tampoco hay cómo arrastrar archivos. Por X11, que todos los escritorios con Wayland también atienden, anda todo.
// Con 1 le esconde Wayland mientras abre la ventana; con 0 lo devuelve, que lo usan los programas de la terminal.
void bt_prefer_x11(int32_t on) {
    static char *was;
    const char *x = getenv("DISPLAY"), *way = getenv("WAYLAND_DISPLAY"), *no = getenv("BLOODYTERM_WAYLAND");
    if (!on) {
        if (was) setenv("WAYLAND_DISPLAY", was, 1);
        free(was);
        was = NULL;
    } else if (!was && x && *x && way && *way && !(no && *no)) {
        was = strdup(way);
        if (was) unsetenv("WAYLAND_DISPLAY");
    }
}

void bt_compact_bar(float *out, size_t n) { (void)out; (void)n; }

// Las contraseñas y las preguntas de ssh acá las resuelven programas del sistema: ver `secrets.blood`.
int32_t bt_secret_put(const uint8_t *key, size_t key_len, const uint8_t *value, size_t len) { (void)key; (void)key_len; (void)value; (void)len; return 0; }
int64_t bt_secret_get(const uint8_t *key, size_t key_len, uint8_t *out, size_t cap) { (void)key; (void)key_len; (void)out; (void)cap; return -1; }
void bt_secret_drop(const uint8_t *key, size_t key_len) { (void)key; (void)key_len; }
int64_t bt_ask(const uint8_t *prompt, size_t len, int32_t show, uint8_t *out, size_t cap) { (void)prompt; (void)len; (void)show; (void)out; (void)cap; return -1; }
int32_t bt_quit_ssh(void) { return 0; }

int32_t bt_wake_on(uint64_t window) { (void)window; return 0; }
// Elegir el acento de una letra que se mantiene apretada es de macOS.
void bt_hold_letters(int32_t on) { (void)on; }
// Arrastrar archivos con otras apps, por el protocolo XDND. La ventana es de `pkg/ui` (Blood 0.0.27), que lee sus avisos y no
// sabe de arrastres: acá se los mira antes, en su misma conexión, y se le saca los que no son para ella.
typedef struct Drag Drag;

// Una lista que otra app pidió y se le va mandando de a partes, mientras termina de bajar lo que dice.
typedef struct { Drag *of; xcb_window_t to; xcb_atom_t prop; size_t at; bool room; int64_t last; } Reply;

struct Drag {
    char **parts;      // El equipo y, por cada cosa, "f" o "d" y su ruta en el servidor.
    size_t count;      // Cuántas cosas.
    char *dir;         // La carpeta donde se bajan.
    bool *good;
    int64_t first;     // Número del primer pedido.
    size_t left;       // Cuántos faltan.
    bool asked;
    char *list;        // Lo que se contesta cuando está todo.
    Drag *next;
};

static xcb_connection_t *con;
static xcb_window_t root, win, helper;   // `helper` no se ve: recibe las respuestas.
static int win_w, win_h;
static xcb_timestamp_t last_time;
enum { AWARE, PROXY, ENTER, POSITION, STATUS, LEAVE, DROP, FINISHED, SELECTION, TYPES, COPY, URIS, INCR, TARGETS, MINE, ATOMS };
static xcb_atom_t atom[ATOMS];

static float drop_area[2][4];      // Servidor y este equipo, en partes de la ventana.
static bool over[2], own_dropped;
static uint8_t *dropped;           // Rutas, cada una terminada en cero.
static size_t dropped_len;

static xcb_window_t source;        // Quién arrastra hacia acá.
static bool source_files, landing, in_parts;
static uint8_t *text;              // La lista que va llegando.
static size_t text_len;
static int64_t landing_since;

static Drag *drags, *now, *given;  // Todos, el que está en marcha y el último que se soltó afuera.
static xcb_window_t target, target_box;  // Sobre quién está, y a qué ventana suya se le escribe.
static xcb_window_t held, held_box; // Dónde se soltó, mientras se baja lo que se soltó.
static xcb_timestamp_t held_time;
static bool accepted, waiting, moved, releasing;
static int16_t move_x, move_y;
static int64_t release_since;
static bool outside;
static Reply replies[8];
static uint8_t *asks;              // Pedidos: número, equipo, tipo, origen y destino, cada uno terminado en cero.
static size_t asks_len;
static int64_t last_id;
static xcb_cursor_t yes_cursor, no_cursor;

static int64_t millis(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

static bool append(uint8_t **to, size_t *len, const void *data, size_t n) {
    uint8_t *more = realloc(*to, *len + n + 1);
    if (!more) return false;
    *to = more;
    if (n) memcpy(more + *len, data, n);
    *len += n;
    more[*len] = 0;
    return true;
}

static void tell(xcb_window_t box, xcb_window_t to, xcb_atom_t what, uint32_t a, uint32_t b, uint32_t c, uint32_t d, uint32_t e) {
    xcb_client_message_event_t m = {.response_type = XCB_CLIENT_MESSAGE, .format = 32, .window = to, .type = what};
    uint32_t data[5] = {a, b, c, d, e};
    memcpy(m.data.data32, data, sizeof data);
    xcb_send_event(con, 0, box, 0, (const char *)&m);
}

static uint32_t number(xcb_window_t w, xcb_atom_t prop, xcb_atom_t type) {
    xcb_get_property_reply_t *r = xcb_get_property_reply(con, xcb_get_property(con, 0, w, prop, type, 0, 1), NULL);
    uint32_t n = r && r->format == 32 && xcb_get_property_value_length(r) >= 4 ? *(uint32_t *)xcb_get_property_value(r) : 0;
    free(r);
    return n;
}

static xcb_cursor_t glyph(xcb_font_t font, uint16_t n) {
    xcb_cursor_t c = xcb_generate_id(con);
    xcb_create_glyph_cursor(con, c, font, font, n, (uint16_t)(n + 1), 0, 0, 0, 65535, 65535, 65535);
    return c;
}

static void setup(xcb_window_t w) {
    static const char *const names[ATOMS] = {"XdndAware", "XdndProxy", "XdndEnter", "XdndPosition", "XdndStatus", "XdndLeave", "XdndDrop", "XdndFinished",
        "XdndSelection", "XdndTypeList", "XdndActionCopy", "text/uri-list", "INCR", "TARGETS", "BLOODYTERM_DROP"};
    xcb_intern_atom_cookie_t ask[ATOMS];
    for (int i = 0; i < ATOMS; i++) ask[i] = xcb_intern_atom(con, 0, (uint16_t)strlen(names[i]), names[i]);
    for (int i = 0; i < ATOMS; i++) {
        xcb_intern_atom_reply_t *r = xcb_intern_atom_reply(con, ask[i], NULL);
        atom[i] = r ? r->atom : XCB_ATOM_NONE;
        free(r);
    }
    xcb_get_geometry_reply_t *g = xcb_get_geometry_reply(con, xcb_get_geometry(con, w), NULL);
    if (!g) return;
    win = w;
    root = g->root;
    win_w = g->width;
    win_h = g->height;
    free(g);
    helper = xcb_generate_id(con);
    uint32_t events = XCB_EVENT_MASK_PROPERTY_CHANGE, version = 5;
    xcb_create_window(con, 0, helper, root, -10, -10, 1, 1, 0, XCB_WINDOW_CLASS_INPUT_ONLY, XCB_COPY_FROM_PARENT, XCB_CW_EVENT_MASK, &events);
    xcb_change_property(con, XCB_PROP_MODE_REPLACE, win, atom[AWARE], XCB_ATOM_ATOM, 32, 1, &version);
    xcb_font_t font = xcb_generate_id(con);
    xcb_open_font(con, font, 6, "cursor");
    yes_cursor = glyph(font, 90);   // La cruz de "más" y el cartel de "no" de la letra de cursores.
    no_cursor = glyph(font, 24);
    xcb_close_font(con, font);
    xcb_flush(con);
}

static bool inside(int side, int x, int y) {
    const float *in = drop_area[side];
    float fx = (float)x / (float)(win_w > 0 ? win_w : 1), fy = (float)y / (float)(win_h > 0 ? win_h : 1);
    return in[2] > 0 && fx >= in[0] && fx < in[0] + in[2] && fy >= in[1] && fy < in[1] + in[3];
}

// Lo que llega de otra app.

static void finish_landing(bool good) {
    tell(source, source, atom[FINISHED], win, good, good ? atom[COPY] : 0, 0, 0);
    xcb_flush(con);
    source = 0;
    landing = in_parts = false;
    free(text);
    text = NULL;
    text_len = 0;
}

static int hex(char c) { return c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1; }

// Anota las rutas de una lista de direcciones. Las que no son de este equipo no se pueden subir.
static bool note_paths(const char *s) {
    bool any = false;
    char host[256] = "";
    gethostname(host, sizeof host - 1);
    while (s && *s) {
        size_t n = strcspn(s, "\r\n");
        if (n > 7 && !strncasecmp(s, "file://", 7)) {
            const char *p = s + 7, *slash = memchr(p, '/', n - 7);
            size_t h = slash ? (size_t)(slash - p) : 0;
            if (slash && (!h || (h == 9 && !strncasecmp(p, "localhost", 9)) || (h == strlen(host) && !strncasecmp(p, host, h)))) {
                char *path = malloc(n + 1);
                size_t m = 0;
                bool bad = !path;
                for (const char *c = slash; !bad && c < s + n; c++) {
                    char b = *c;
                    if (b == '%') {
                        int hi = c + 2 < s + n ? hex(c[1]) : -1, lo = hi >= 0 ? hex(c[2]) : -1;
                        if (lo < 0) { bad = true; break; }
                        b = (char)(hi * 16 + lo);
                        c += 2;
                    }
                    if (!b) { bad = true; break; }
                    path[m++] = b;
                }
                while (!bad && m > 1 && path[m - 1] == '/') m--;
                if (!bad) { path[m] = 0; any = append(&dropped, &dropped_len, path, m + 1) || any; }
                free(path);
            }
        }
        s += n;
        s += strspn(s, "\r\n");
    }
    return any;
}

// Lee lo que dejaron en nuestra propiedad. Devuelve cuánto, o -1 si van a mandarlo de a partes.
static int64_t read_text(void) {
    int64_t got = 0;
    for (;;) {
        xcb_get_property_reply_t *r = xcb_get_property_reply(con, xcb_get_property(con, 0, helper, atom[MINE], XCB_GET_PROPERTY_TYPE_ANY, (uint32_t)(got / 4), 65536), NULL);
        if (!r) break;
        bool parts = r->type == atom[INCR], more = r->bytes_after > 0;
        int n = parts ? 0 : xcb_get_property_value_length(r);
        if (n > 0 && text_len < (64u << 20)) append(&text, &text_len, xcb_get_property_value(r), (size_t)n);
        free(r);
        got = parts ? -1 : got + n;
        if (parts || !more || n <= 0) break;
    }
    xcb_delete_property(con, helper, atom[MINE]);
    xcb_flush(con);
    return got;
}

static void on_enter(const uint32_t *d) {
    source = d[0];
    source_files = false;
    if (landing) { landing = in_parts = false; free(text); text = NULL; text_len = 0; }
    if (d[1] & 1) {
        xcb_get_property_reply_t *r = xcb_get_property_reply(con, xcb_get_property(con, 0, source, atom[TYPES], XCB_ATOM_ATOM, 0, 1024), NULL);
        int n = r && r->format == 32 ? xcb_get_property_value_length(r) / 4 : 0;
        for (int i = 0; i < n; i++) source_files |= ((xcb_atom_t *)xcb_get_property_value(r))[i] == atom[URIS];
        free(r);
    } else for (int i = 2; i < 5; i++) source_files |= d[i] == atom[URIS];
}

static void on_position(const uint32_t *d) {
    if (d[0] != source) return;
    xcb_translate_coordinates_reply_t *r = xcb_translate_coordinates_reply(con, xcb_translate_coordinates(con, root, win, (int16_t)(d[2] >> 16), (int16_t)(d[2] & 0xFFFF)), NULL);
    over[0] = r && source_files && inside(0, r->dst_x, r->dst_y);
    free(r);
    tell(source, source, atom[STATUS], win, over[0] ? 3 : 2, 0, 0, over[0] ? atom[COPY] : 0);
    xcb_flush(con);
}

static void on_drop(const uint32_t *d) {
    if (d[0] != source) return;
    bool good = over[0];
    over[0] = false;
    if (!good) { finish_landing(false); return; }
    landing = true;
    landing_since = millis();
    xcb_convert_selection(con, helper, atom[SELECTION], atom[URIS], atom[MINE], d[2]);
    xcb_flush(con);
}

static void on_text(bool refused) {
    if (!landing) return;
    landing_since = millis();
    if (refused) { finish_landing(false); return; }
    int64_t n = read_text();
    if (n < 0) { in_parts = true; return; }
    if (in_parts && n > 0) return;
    finish_landing(note_paths((const char *)text));
}

// Lo que sale hacia otra app. No se puede saber en qué carpeta cae: la otra app pide una lista de archivos ya hechos. Al soltar
// se bajan a una carpeta propia y recién cuando están se le avisa que se soltó, porque las hechas con Qt esperan la lista solo
// 5 segundos. Si la pide antes (con Wayland, el escritorio ve el botón y no nos espera), se le contesta al terminar, y mientras
// tanto se le mandan renglones de comentario, que la lista permite, para que no crea que nos colgamos.

static int wipe_one(const char *path, const struct stat *st, int kind, struct FTW *at) { (void)st; (void)kind; (void)at; return remove(path); }

static char *drag_home(void) {
    const char *cache = getenv("XDG_CACHE_HOME"), *home = getenv("HOME");
    char *out = NULL;
    if (cache && cache[0] == '/') { if (asprintf(&out, "%s/bloodyterm", cache) < 0) return NULL; mkdir(cache, 0700); }
    else {
        if (!home || home[0] != '/' || asprintf(&out, "%s/.cache", home) < 0) return NULL;
        mkdir(out, 0700);
        free(out);
        if (asprintf(&out, "%s/.cache/bloodyterm", home) < 0) return NULL;
    }
    mkdir(out, 0700);
    return out;
}

// Borra lo que quedó de arrastres viejos: los de un programa que ya no está, y los propios de hace más de una hora, que la otra
// app ya copió.
static void wipe_old(const char *home) {
    DIR *d = opendir(home);
    struct dirent *e;
    while (d && (e = readdir(d))) {
        char *rest, *path;
        struct stat st;
        if (strncmp(e->d_name, "drag-", 5)) continue;
        long pid = strtol(e->d_name + 5, &rest, 10);
        if (pid <= 0 || *rest != '-' || asprintf(&path, "%s/%s", home, e->d_name) < 0) continue;
        bool busy = false;
        for (Drag *g = drags; g; g = g->next) busy |= g->dir && !strcmp(g->dir, path) && g->left;
        bool gone = kill((pid_t)pid, 0) && errno == ESRCH;
        bool old = pid == getpid() && !busy && !lstat(path, &st) && time(NULL) - st.st_mtime > 3600;
        if ((gone || old) && !lstat(path, &st) && S_ISDIR(st.st_mode) && st.st_uid == getuid()) nftw(path, wipe_one, 32, FTW_DEPTH | FTW_PHYS | FTW_MOUNT);
        free(path);
    }
    if (d) closedir(d);
}

static const char *name_of(const Drag *g, size_t i) {
    const char *from = g->parts[2 + i * 2], *slash = strrchr(from, '/');
    return slash ? slash + 1 : from;
}

static void ask_for(Drag *g) {
    g->asked = true;
    if (!g->dir || mkdir(g->dir, 0700)) { g->left = 0; g->list = strdup(""); return; }
    for (size_t i = 0; i < g->count; i++) {
        char id[32], *to;
        snprintf(id, sizeof id, "%lld", (long long)g->first + (long long)i);
        if (asprintf(&to, "%s/%s", g->dir, name_of(g, i)) < 0) abort();
        const char *all[5] = {id, g->parts[0], g->parts[1 + i * 2], g->parts[2 + i * 2], to};
        for (int j = 0; j < 5; j++) append(&asks, &asks_len, all[j], strlen(all[j]) + 1);
        free(to);
    }
}

// Con `all`, todo lo que se va a bajar; si no, lo que bajó bien.
static char *write_list(const Drag *g, bool all) {
    uint8_t *out = NULL;
    size_t n = 0;
    append(&out, &n, "", 0);
    for (size_t i = 0; i < g->count; i++) {
        if (!all && !g->good[i]) continue;
        append(&out, &n, "file://", 7);
        for (int part = 0; part < 2; part++) {
            for (const char *c = part ? name_of(g, i) : g->dir; *c; c++) {
                char code[4];
                if (isascii((unsigned char)*c) && (isalnum((unsigned char)*c) || strchr("/-._~", *c))) append(&out, &n, c, 1);
                else { snprintf(code, sizeof code, "%%%02X", (unsigned char)*c); append(&out, &n, code, 3); }
            }
            if (!part) append(&out, &n, "/", 1);
        }
        append(&out, &n, "\r\n", 2);
    }
    return (char *)out;
}

static void send_position(void) {
    if (!target_box || waiting || !moved) return;
    moved = false;
    waiting = true;
    tell(target_box, target, atom[POSITION], helper, 0, (uint32_t)(uint16_t)move_x << 16 | (uint16_t)move_y, last_time, atom[COPY]);
}

static void set_drag_cursor(bool yes) {
    xcb_change_active_pointer_grab(con, yes ? yes_cursor : no_cursor, XCB_CURRENT_TIME, XCB_EVENT_MASK_BUTTON_PRESS | XCB_EVENT_MASK_BUTTON_RELEASE | XCB_EVENT_MASK_POINTER_MOTION);
}

static void drag_move(int16_t x, int16_t y) {
    move_x = x;
    move_y = y;
    xcb_window_t found = 0, box = 0, at = root;
    int version = 0;
    for (int depth = 0; depth < 32; depth++) {
        xcb_translate_coordinates_reply_t *r = xcb_translate_coordinates_reply(con, xcb_translate_coordinates(con, root, at, x, y), NULL);
        xcb_window_t child = r ? r->child : 0;
        int cx = r ? r->dst_x : 0, cy = r ? r->dst_y : 0;
        free(r);
        if (at == win) { found = win; over[1] = inside(1, cx, cy); break; }
        if (at != root) {
            xcb_window_t proxy = number(at, atom[PROXY], XCB_ATOM_WINDOW);
            if (proxy && number(proxy, atom[PROXY], XCB_ATOM_WINDOW) != proxy) proxy = 0;
            version = (int)number(proxy ? proxy : at, atom[AWARE], XCB_ATOM_ATOM);
            if (version >= 3) { found = at; box = proxy ? proxy : at; break; }
        }
        if (!child) break;
        at = child;
    }
    if (found != win) over[1] = false;
    if (found != target) {
        if (target_box) tell(target_box, target, atom[LEAVE], helper, 0, 0, 0, 0);
        target = found;
        target_box = box;
        accepted = waiting = false;
        if (box) tell(box, found, atom[ENTER], helper, (uint32_t)(version < 5 ? version : 5) << 24, atom[URIS], 0, 0);
    }
    moved = true;
    send_position();
    set_drag_cursor(found == win ? over[1] : accepted);
    xcb_flush(con);
}

static void drag_end(bool drop) {
    if (!now) return;
    if (drop && target == win) own_dropped = over[1];
    else if (drop && target_box && accepted) {
        given = now;
        held = target;
        held_box = target_box;
        held_time = last_time;
        if (!given->asked) ask_for(given);
    }
    else if (target_box) tell(target_box, target, atom[LEAVE], helper, 0, 0, 0, 0);
    now = NULL;
    target = target_box = 0;
    accepted = waiting = moved = releasing = over[1] = outside = false;
    xcb_flush(con);
}

// Avisa que se soltó, cuando ya está todo; si no bajó nada, que se fue.
static void let_go(bool cancel) {
    if (!held_box || (given->left && !cancel)) return;
    bool any = !cancel && given->list && *given->list;
    tell(held_box, held, atom[any ? DROP : LEAVE], helper, 0, any ? held_time : 0, 0, 0);
    held = held_box = 0;
    xcb_flush(con);
}

static void drag_release(void) {
    // Todavía no contestó si acepta acá: se espera su respuesta.
    if (target_box && (waiting || moved)) { releasing = true; release_since = millis(); return; }
    drag_end(true);
}

static void on_request(const xcb_selection_request_event_t *e) {
    xcb_selection_notify_event_t n = {.response_type = XCB_SELECTION_NOTIFY, .time = e->time, .requestor = e->requestor, .selection = e->selection, .target = e->target};
    xcb_atom_t prop = e->property ? e->property : e->target;
    if (e->target == atom[TARGETS]) {
        xcb_atom_t all[2] = {atom[TARGETS], atom[URIS]};
        xcb_change_property(con, XCB_PROP_MODE_REPLACE, e->requestor, prop, XCB_ATOM_ATOM, 32, 2, all);
        n.property = prop;
    } else if (e->target == atom[URIS] && now && now->dir) {
        // Todavía no se soltó: hay quien mira la lista para decidir si acepta. Se le dice cómo se van a llamar.
        char *list = write_list(now, true);
        size_t size = list ? strlen(list) : 0;
        if (size && size < 200000) {
            xcb_change_property(con, XCB_PROP_MODE_REPLACE, e->requestor, prop, atom[URIS], 8, (uint32_t)size, list);
            n.property = prop;
        }
        free(list);
    } else if (e->target == atom[URIS] && given) {
        Reply *r = NULL;
        for (int i = 0; i < 8 && !r; i++) if (!replies[i].of) r = &replies[i];
        if (r) {
            if (!given->asked) ask_for(given);
            *r = (Reply){.of = given, .to = e->requestor, .prop = prop, .last = millis()};
            uint32_t events = XCB_EVENT_MASK_PROPERTY_CHANGE, size = 4096;
            xcb_change_window_attributes(con, e->requestor, XCB_CW_EVENT_MASK, &events);
            xcb_change_property(con, XCB_PROP_MODE_REPLACE, e->requestor, prop, atom[INCR], 32, 1, &size);
            n.property = prop;
        }
    }
    xcb_send_event(con, 0, e->requestor, 0, (const char *)&n);
    xcb_flush(con);
}

static void send_replies(void) {
    int64_t t = millis();
    for (int i = 0; i < 8; i++) {
        Reply *r = &replies[i];
        if (!r->of) continue;
        const char *list = r->of->left ? NULL : r->of->list;
        // Quien pidió ya no está, o no contesta.
        if (!r->room) { if (t - r->last > 120000) r->of = NULL; continue; }
        if (!list) {
            if (t - r->last < 1500) continue;
            xcb_change_property(con, XCB_PROP_MODE_REPLACE, r->to, r->prop, atom[URIS], 8, 3, "#\r\n");
        } else {
            size_t n = strlen(list) - r->at;
            if (n > 60000) n = 60000;
            xcb_change_property(con, XCB_PROP_MODE_REPLACE, r->to, r->prop, atom[URIS], 8, (uint32_t)n, list + r->at);
            r->at += n;
            // Una parte vacía dice que ya está.
            if (!n) r->of = NULL;
        }
        r->room = false;
        r->last = t;
        xcb_flush(con);
    }
}

// Devuelve si el aviso era nuestro.
static bool take(const xcb_generic_event_t *ev) {
    switch (ev->response_type & 0x7F) {
    case XCB_EXPOSE: if (!win) setup(((const xcb_expose_event_t *)ev)->window); return false;
    case XCB_FOCUS_IN: if (!win) setup(((const xcb_focus_in_event_t *)ev)->event); return false;
    case XCB_CONFIGURE_NOTIFY: {
        const xcb_configure_notify_event_t *e = (const void *)ev;
        if (!win) setup(e->window);
        if (e->window == win) { win_w = e->width; win_h = e->height; }
        return false;
    }
    default: break;
    }
    if (!win) return false;
    switch (ev->response_type & 0x7F) {
    case XCB_BUTTON_PRESS: last_time = ((const xcb_button_press_event_t *)ev)->time; return false;
    case XCB_MOTION_NOTIFY: {
        const xcb_motion_notify_event_t *e = (const void *)ev;
        if (e->event != win) return false;
        last_time = e->time;
        outside = e->event_x < 0 || e->event_y < 0 || e->event_x >= win_w || e->event_y >= win_h;
        if (now && !releasing) drag_move(e->root_x, e->root_y);
        return false;
    }
    case XCB_BUTTON_RELEASE: {
        const xcb_button_release_event_t *e = (const void *)ev;
        last_time = e->time;
        if (now && e->detail == 1) drag_release();
        return false;
    }
    case XCB_KEY_PRESS:
        // Esc corta el arrastre.
        if (!now || ((const xcb_key_press_event_t *)ev)->detail != 9) return false;
        drag_end(false);
        return true;
    case XCB_CLIENT_MESSAGE: {
        const xcb_client_message_event_t *e = (const void *)ev;
        const uint32_t *d = e->data.data32;
        if (e->format != 32) return false;
        if (e->type == atom[ENTER]) on_enter(d);
        else if (e->type == atom[POSITION]) on_position(d);
        else if (e->type == atom[LEAVE]) { if (d[0] == source && !landing) { over[0] = false; source = 0; } }
        else if (e->type == atom[DROP]) on_drop(d);
        else if (e->type == atom[STATUS]) {
            if (!now || d[0] != target) return true;
            accepted = d[1] & 1;
            waiting = false;
            send_position();
            if (releasing && !waiting) { drag_end(true); return true; }
            set_drag_cursor(accepted);
            xcb_flush(con);
        } else return e->type == atom[FINISHED];
        return true;
    }
    case XCB_SELECTION_NOTIFY: {
        const xcb_selection_notify_event_t *e = (const void *)ev;
        if (e->requestor != helper) return false;
        on_text(!e->property);
        return true;
    }
    case XCB_SELECTION_REQUEST:
        if (((const xcb_selection_request_event_t *)ev)->owner != helper) return false;
        on_request((const void *)ev);
        return true;
    case XCB_SELECTION_CLEAR: return ((const xcb_selection_clear_event_t *)ev)->owner == helper;
    case XCB_PROPERTY_NOTIFY: {
        const xcb_property_notify_event_t *e = (const void *)ev;
        if (e->window == win) return false;
        if (e->window == helper) { if (e->atom == atom[MINE] && e->state == XCB_PROPERTY_NEW_VALUE && in_parts) on_text(false); return true; }
        for (int i = 0; i < 8; i++) if (replies[i].of && replies[i].to == e->window && replies[i].prop == e->atom && e->state == XCB_PROPERTY_DELETE) { replies[i].room = true; return true; }
        // Los demás son de la biblioteca de ventanas, como el cambio de teclado, que llega por la raíz.
        return false;
    }
    default: return false;
    }
}

// Ocupa el lugar de la de libxcb solo para lo que se compila con el programa. La primera conexión que pregunta es la de la ventana.
__attribute__((visibility("hidden"))) xcb_generic_event_t *xcb_poll_for_event(xcb_connection_t *c) {
    static xcb_generic_event_t *(*real)(xcb_connection_t *);
    if (!real) real = (xcb_generic_event_t *(*)(xcb_connection_t *))dlsym(RTLD_NEXT, "xcb_poll_for_event");
    if (!real) abort();
    if (!con) con = c;
    for (;;) {
        xcb_generic_event_t *ev = real(c);
        if (!ev || c != con || !take(ev)) return ev;
        free(ev);
    }
}

int64_t bt_drop_zone(uint64_t window, const float *zone, size_t n) {
    (void)window;
    if (n < 8 || !win) return 0;
    memcpy(drop_area, zone, sizeof drop_area);
    if (zone[2] <= 0) over[0] = false;
    if (zone[6] <= 0) over[1] = false;
    int64_t t = millis();
    if (landing && t - landing_since > 30000) finish_landing(false);
    // No contestó: se lo da por rechazado.
    if (releasing && t - release_since > 3000) drag_end(false);
    let_go(false);
    send_replies();
    int64_t state = (int64_t)dropped_len * 16 + (over[0] ? 1 : 0) + (over[1] ? 2 : 0) + (own_dropped ? 4 : 0) + (now ? 8 : 0);
    own_dropped = false;
    return state;
}

static uint64_t hand_out(uint8_t **from, size_t *len, uint8_t *out, size_t cap) {
    size_t n = *len;
    if (n > cap) return 0;
    if (n) memcpy(out, *from, n);
    free(*from);
    *from = NULL;
    *len = 0;
    return n;
}

uint64_t bt_drop_take(uint8_t *out, size_t cap) { return hand_out(&dropped, &dropped_len, out, cap); }

int32_t bt_drag_out(const uint8_t *data, size_t n) {
    if (!win || now) return 0;
    size_t texts = 0;
    for (size_t i = 0; i < n; i++) texts += !data[i];
    if (texts < 3 || texts % 2 == 0 || data[n - 1]) return 0;
    Drag *g = calloc(1, sizeof *g);
    if (!g) return 0;
    g->count = g->left = texts / 2;
    g->parts = calloc(texts, sizeof *g->parts);
    g->good = calloc(g->count, sizeof *g->good);
    if (!g->parts || !g->good) { free(g->parts); free(g->good); free(g); return 0; }
    for (size_t i = 0, at = 0; i < texts; at += strlen((const char *)data + at) + 1, i++) if (!(g->parts[i] = strdup((const char *)data + at))) abort();
    g->first = last_id + 1;
    last_id += (int64_t)g->count;
    g->next = drags;
    let_go(true);
    drags = now = g;
    char *home = drag_home();
    if (home) {
        wipe_old(home);
        if (asprintf(&g->dir, "%s/drag-%ld-%lld", home, (long)getpid(), (long long)g->first) < 0) g->dir = NULL;
    }
    free(home);
    xcb_set_selection_owner(con, helper, atom[SELECTION], last_time);
    xcb_change_property(con, XCB_PROP_MODE_REPLACE, helper, atom[TYPES], XCB_ATOM_ATOM, 32, 1, &atom[URIS]);
    set_drag_cursor(false);
    xcb_flush(con);
    return 1;
}

int32_t bt_drag_left(void) { return outside; }
int64_t bt_drag_waiting(void) { return (int64_t)asks_len; }
uint64_t bt_drag_take(uint8_t *out, size_t cap) { return hand_out(&asks, &asks_len, out, cap); }

void bt_drag_done(int64_t id, int32_t ok) {
    for (Drag *g = drags; g; g = g->next) {
        if (id < g->first || id >= g->first + (int64_t)g->count || !g->left) continue;
        g->good[id - g->first] = ok;
        if (!--g->left) g->list = write_list(g, false);
        return;
    }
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

// El menú de la app es solo de macOS.
void bt_about_menu(const uint8_t *title, size_t n) { (void)title; (void)n; }
int32_t bt_about_asked(void) { return 0; }
void bt_bar_parts(const float *parts, size_t n) { (void)parts; (void)n; }

int32_t bt_soft_draw(int32_t on) { (void)on; return 0; }
void bt_alert(const uint8_t *text, size_t n) { (void)text; (void)n; }
int32_t bt_trash(const uint8_t *paths, size_t n) { (void)paths; (void)n; return 0; }

size_t bt_take_env(const uint8_t *name, size_t len, uint8_t *out, size_t cap) {
    char key[64];
    if (len >= sizeof key) return 0;
    memcpy(key, name, len); key[len] = 0;
    const char *v = getenv(key);
    size_t n = v ? strlen(v) : 0;
    if (n > cap) n = 0;
    if (n) memcpy(out, v, n);
    unsetenv(key);
    return n;
}
