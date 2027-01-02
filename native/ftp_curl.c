/* Una conexión FTP o FTPS con libcurl, para el proceso ayudante de src/ftp.blood, y las bajadas del de src/update.blood.
   Hay una sola por proceso y se usa desde un solo hilo. No decide nada: solo mueve bytes y cuenta qué contestó el servidor. */
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include <time.h>

#ifdef _WIN32
/* La deja `scripts/curl.ps1`, con el cifrado de Windows. */
#define CURL_STATICLIB
#include <fcntl.h>
#include <io.h>
#pragma comment(lib, "libcurl")
#pragma comment(lib, "ws2_32")
#pragma comment(lib, "crypt32")
#pragma comment(lib, "secur32")
#pragma comment(lib, "bcrypt")
#pragma comment(lib, "advapi32")
#pragma comment(lib, "iphlpapi")
#endif
#include <curl/curl.h>

#define HOLD (1u << 20)
#define TALK 65536

static CURL *easy;
static CURLM *multi;
static struct curl_slist *quote;
static char *opt[5]; /* 1 usuario, 2 contraseña, 3 huella fijada, 4 modo: "none", "explicit", "implicit", con "13" atrás para permitir TLS 1.3 */
static uint8_t *held; static size_t held_n, held_at;
static const uint8_t *src; static size_t src_n;
static int fresh = 1; /* La conexión es nueva: hay que decirle de nuevo cómo queremos hablar. */
static time_t last; /* Cuándo terminó lo anterior. */
static int active, done, result, ended, in_paused, out_paused;
static char said[TALK]; static size_t said_n;
static char print_[128], entry[4096];

static char *copy_of(const uint8_t *p, size_t n) { char *s = malloc(n + 1); if (!s) abort(); memcpy(s, p, n); s[n] = 0; return s; }

static void note(char mark, const char *p, size_t n) {
    if (said_n + n + 3 > TALK) return;
    said[said_n++] = mark;
    memcpy(said + said_n, p, n); said_n += n;
    if (!n || p[n - 1] != '\n') said[said_n++] = '\n';
}

static int on_debug(CURL *h, curl_infotype t, char *p, size_t n, void *u) {
    (void)h; (void)u;
    /* Ni el usuario ni la contraseña quedan anotados. */
    if (t == CURLINFO_HEADER_OUT) { if (n < 5 || (memcmp(p, "PASS ", 5) && memcmp(p, "USER ", 5))) note('>', p, n); }
    else if (t == CURLINFO_HEADER_IN) note('<', p, n);
    else if (t == CURLINFO_TEXT) {
        static const char k[] = "public key hash: ";
        for (size_t i = 0; i + sizeof k <= n; i++) if (!memcmp(p + i, k, sizeof k - 1)) {
            size_t j = i + sizeof k - 1, m = 0;
            while (j < n && p[j] > ' ' && m + 1 < sizeof print_) print_[m++] = p[j++];
            print_[m] = 0; break;
        }
    }
    return 0;
}

static size_t on_write(char *p, size_t s, size_t n, void *u) {
    (void)u; n *= s;
    if (held_n - held_at > HOLD) { out_paused = 1; return CURL_WRITEFUNC_PAUSE; }
    if (held_at) { memmove(held, held + held_at, held_n - held_at); held_n -= held_at; held_at = 0; }
    uint8_t *q = realloc(held, held_n + n + 1);
    if (!q) return 0;
    held = q; memcpy(held + held_n, p, n); held_n += n;
    return n;
}

static size_t on_read(char *p, size_t s, size_t n, void *u) {
    (void)u; n *= s;
    if (!src_n) { if (ended) return 0; in_paused = 1; return CURL_READFUNC_PAUSE; }
    if (n > src_n) n = src_n;
    memcpy(p, src, n); src += n; src_n -= n;
    return n;
}

static int on_seek(void *u, curl_off_t o, int w) { (void)u; (void)o; (void)w; return CURL_SEEKFUNC_CANTSEEK; }
static size_t on_none(char *p, size_t s, size_t n, void *u) { (void)p; (void)u; return s * n; }

static void step(int wait) {
    int run = 0, left;
    if (curl_multi_perform(multi, &run)) { done = 1; result = CURLE_RECV_ERROR; return; }
    for (CURLMsg *m; (m = curl_multi_info_read(multi, &left));) if (m->msg == CURLMSG_DONE) { done = 1; result = m->data.result; }
    if (!done && !run) { done = 1; result = CURLE_RECV_ERROR; }
    if (!done && wait) curl_multi_poll(multi, NULL, 0, 200, NULL);
}

int32_t bt_ftp_set(int32_t k, const uint8_t *p, size_t n) {
    if (k < 1 || k > 4 || memchr(p, 0, n)) return -1;
#ifdef _WIN32
    /* Con la ventana se habla en bytes: Windows cambiaría los saltos de renglón. */
    for (int i = 0; i < 3; i++) _setmode(i, _O_BINARY);
#endif
    free(opt[k]); opt[k] = n ? copy_of(p, n) : NULL;
    return 0;
}

void bt_ftp_abort(void) {
    if (active) { curl_multi_remove_handle(multi, easy); fresh = 1; }
    active = 0; held_n = held_at = 0; src_n = 0;
}

/* Siempre cifrado y comprobando el certificado; sin cifrar solo se habla con esta misma computadora, para las pruebas. */
static int32_t web(char *url, char *cmd) {
    int local = !strncmp(url, "http://127.0.0.1:", 17);
#if LIBCURL_VERSION_NUM >= 0x075500
    curl_easy_setopt(easy, CURLOPT_PROTOCOLS_STR, local ? "http" : "https");
    curl_easy_setopt(easy, CURLOPT_REDIR_PROTOCOLS_STR, local ? "http" : "https");
#else
    curl_easy_setopt(easy, CURLOPT_PROTOCOLS, (long)(local ? CURLPROTO_HTTP : CURLPROTO_HTTPS));
    curl_easy_setopt(easy, CURLOPT_REDIR_PROTOCOLS, (long)(local ? CURLPROTO_HTTP : CURLPROTO_HTTPS));
#endif
    curl_easy_setopt(easy, CURLOPT_FOLLOWLOCATION, 1L);
    curl_easy_setopt(easy, CURLOPT_MAXREDIRS, 5L);
    curl_easy_setopt(easy, CURLOPT_FAILONERROR, 1L);
    curl_easy_setopt(easy, CURLOPT_USERAGENT, "BloodyTerm");
    curl_easy_setopt(easy, CURLOPT_SSLVERSION, (long)CURL_SSLVERSION_TLSv1_2);
    curl_easy_setopt(easy, CURLOPT_NETRC, (long)CURL_NETRC_IGNORED);
    curl_easy_setopt(easy, CURLOPT_NOSIGNAL, 1L);
    curl_easy_setopt(easy, CURLOPT_CONNECTTIMEOUT, 15L);
    curl_easy_setopt(easy, CURLOPT_LOW_SPEED_LIMIT, 1L);
    curl_easy_setopt(easy, CURLOPT_LOW_SPEED_TIME, 40L);
    curl_easy_setopt(easy, CURLOPT_HEADERFUNCTION, on_none);
    curl_easy_setopt(easy, CURLOPT_WRITEFUNCTION, on_write);
    free(url); free(cmd);
    if (curl_multi_add_handle(multi, easy)) return -1;
    active = 1;
    return 0;
}

/* op: 0 órdenes sueltas, 1 listar con la orden de `q`, 2 bajar desde `a` (con `b`, solo hasta ahí), 3 subir (con `a`, agregando al final), 4 entrar a una carpeta, 5 bajar de la web.
   En 0 y en 3, `q` lleva una orden por renglón; las que empiezan con * pueden fallar. */
int32_t bt_ftp_begin(int32_t op, const uint8_t *u, size_t un, const uint8_t *q, size_t qn, uint64_t a, uint64_t b) {
    if (!multi) {
        /* La versión de Apple trae dos motores de TLS; este es el que reutiliza la sesión y acepta la huella. */
        curl_global_sslset(CURLSSLBACKEND_OPENSSL, NULL, NULL);
        if (curl_global_init(CURL_GLOBAL_DEFAULT)) return -1;
        multi = curl_multi_init(); easy = curl_easy_init();
        if (!multi || !easy) return -1;
        curl_multi_setopt(multi, CURLMOPT_MAXCONNECTS, 1L);
    }
    bt_ftp_abort();
    curl_easy_reset(easy);
    curl_slist_free_all(quote); quote = NULL;
    done = ended = in_paused = out_paused = 0; result = 0; said_n = 0; print_[0] = 0;
    char *url = copy_of(u, un), *cmd = copy_of(q, qn);
    curl_easy_setopt(easy, CURLOPT_URL, url);
    if (op == 5) return web(url, cmd);
#if LIBCURL_VERSION_NUM >= 0x075500
    curl_easy_setopt(easy, CURLOPT_PROTOCOLS_STR, "ftp,ftps");
#else
    curl_easy_setopt(easy, CURLOPT_PROTOCOLS, (long)(CURLPROTO_FTP | CURLPROTO_FTPS));
#endif
    curl_easy_setopt(easy, CURLOPT_PROXY, "");
    curl_easy_setopt(easy, CURLOPT_NETRC, (long)CURL_NETRC_IGNORED);
    curl_easy_setopt(easy, CURLOPT_NOSIGNAL, 1L);
    curl_easy_setopt(easy, CURLOPT_USERNAME, opt[1] ? opt[1] : "anonymous");
    curl_easy_setopt(easy, CURLOPT_PASSWORD, opt[2] ? opt[2] : (opt[1] ? "" : "anonymous@"));
    curl_easy_setopt(easy, CURLOPT_CONNECTTIMEOUT, 15L);
    curl_easy_setopt(easy, CURLOPT_SERVER_RESPONSE_TIMEOUT, 40L);
    curl_easy_setopt(easy, CURLOPT_LOW_SPEED_LIMIT, 1L);
    curl_easy_setopt(easy, CURLOPT_LOW_SPEED_TIME, 40L);
    curl_easy_setopt(easy, CURLOPT_TCP_KEEPALIVE, 1L);
    curl_easy_setopt(easy, CURLOPT_FTP_SKIP_PASV_IP, 1L);
    curl_easy_setopt(easy, CURLOPT_FTP_FILEMETHOD, (long)(op == 1 || op == 4 ? CURLFTPMETHOD_SINGLECWD : CURLFTPMETHOD_NOCWD));
    if (!opt[4] || strcmp(opt[4], "none")) {
        /* Nunca sigue sin cifrar: si el servidor no puede, falla antes de mandar la contraseña. */
        curl_easy_setopt(easy, CURLOPT_USE_SSL, (long)CURLUSESSL_ALL);
        /* Muchos servidores exigen reutilizar la sesión TLS en los datos, y en 1.3 esta librería no sabe. */
        curl_easy_setopt(easy, CURLOPT_SSLVERSION, (long)(opt[4] && strstr(opt[4], "13") ? CURL_SSLVERSION_TLSv1_2 : CURL_SSLVERSION_TLSv1_2 | CURL_SSLVERSION_MAX_TLSv1_2));
        if (opt[3]) {
            /* La huella aceptada reemplaza a la autoridad que firma; se comprueba antes de mandar nada. */
            curl_easy_setopt(easy, CURLOPT_SSL_VERIFYPEER, 0L);
            curl_easy_setopt(easy, CURLOPT_SSL_VERIFYHOST, 0L);
            if (curl_easy_setopt(easy, CURLOPT_PINNEDPUBLICKEY, opt[3])) { free(url); free(cmd); return -1; }
        }
    }
    curl_easy_setopt(easy, CURLOPT_VERBOSE, 1L);
    curl_easy_setopt(easy, CURLOPT_DEBUGFUNCTION, on_debug);
    curl_easy_setopt(easy, CURLOPT_HEADERFUNCTION, on_none);
    curl_easy_setopt(easy, CURLOPT_WRITEFUNCTION, on_write);
    curl_easy_setopt(easy, CURLOPT_READFUNCTION, on_read);
    curl_easy_setopt(easy, CURLOPT_SEEKFUNCTION, on_seek);
    /* Tras un rato quieto el servidor suele haber cortado, y curl vuelve a entrar sin avisar. */
    if (fresh || time(NULL) - last > 10) {
        fresh = 1;
        quote = curl_slist_append(quote, "*OPTS UTF8 ON");
        quote = curl_slist_append(quote, "*OPTS MLST type;size;modify;UNIX.mode;");
    }
    if (op == 0 || op == 3) for (char *l = strtok(cmd, "\n"); l; l = strtok(NULL, "\n")) quote = curl_slist_append(quote, l);
    curl_easy_setopt(easy, CURLOPT_QUOTE, quote);
    if (op == 0 || op == 4) curl_easy_setopt(easy, CURLOPT_NOBODY, 1L);
    if (op == 1) curl_easy_setopt(easy, CURLOPT_CUSTOMREQUEST, cmd);
    if (op == 2 && b) {
        char r[64]; char t[24]; size_t n = 0; uint64_t v[2] = {a, b - 1};
        for (int i = 0; i < 2; i++) { size_t k = 0; do { t[k++] = (char)('0' + v[i] % 10); v[i] /= 10; } while (v[i]); while (k) r[n++] = t[--k]; if (!i) r[n++] = '-'; }
        r[n] = 0; curl_easy_setopt(easy, CURLOPT_RANGE, r);
    } else if (op == 2 && a) curl_easy_setopt(easy, CURLOPT_RESUME_FROM_LARGE, (curl_off_t)a);
    if (op == 3) { curl_easy_setopt(easy, CURLOPT_UPLOAD, 1L); if (a) curl_easy_setopt(easy, CURLOPT_APPEND, 1L); }
    free(url); free(cmd);
    if (curl_multi_add_handle(multi, easy)) return -1;
    active = 1;
    return 0;
}

/* Espera hasta tener `n` bytes o llegar al final. */
int64_t bt_ftp_take(uint8_t *p, size_t n) {
    while (active && held_n - held_at < n && !done) {
        if (out_paused) { out_paused = 0; curl_easy_pause(easy, CURLPAUSE_CONT); }
        step(1);
    }
    size_t k = held_n - held_at;
    if (k > n) k = n;
    if (k) memcpy(p, held + held_at, k);
    held_at += k;
    return (int64_t)k;
}

/* Espera a que curl se lleve todo. Falla si la subida ya terminó. */
int32_t bt_ftp_feed(const uint8_t *p, size_t n) {
    src = p; src_n = n;
    while (active && src_n && !done) {
        if (in_paused) { in_paused = 0; curl_easy_pause(easy, CURLPAUSE_CONT); }
        step(1);
    }
    int bad = src_n != 0;
    src_n = 0; src = NULL;
    return bad ? -1 : 0;
}

/* Termina y devuelve el código de curl. */
int32_t bt_ftp_finish(void) {
    if (!active) return result;
    ended = 1;
    while (!done) {
        if (in_paused) { in_paused = 0; curl_easy_pause(easy, CURLPAUSE_CONT); }
        if (out_paused) { out_paused = 0; held_n = held_at = 0; curl_easy_pause(easy, CURLPAUSE_CONT); }
        step(1);
    }
    char *e = NULL;
    if (!curl_easy_getinfo(easy, CURLINFO_FTP_ENTRY_PATH, &e) && e && strlen(e) < sizeof entry) strcpy(entry, e);
    curl_socket_t at = CURL_SOCKET_BAD;
    long joined = 0;
    curl_easy_getinfo(easy, CURLINFO_NUM_CONNECTS, &joined);
    fresh = curl_easy_getinfo(easy, CURLINFO_ACTIVESOCKET, &at) || at == CURL_SOCKET_BAD || (joined && !fresh);
    last = time(NULL);
    curl_multi_remove_handle(multi, easy);
    active = 0;
    return result;
}

/* 0 lo hablado con el servidor, 1 huella del certificado, 2 carpeta inicial. */
size_t bt_ftp_text(int32_t w, uint8_t *p, size_t n) {
    const char *s = w == 0 ? said : w == 1 ? print_ : entry;
    size_t k = w == 0 ? said_n : strlen(s);
    if (k > n) k = n;
    memcpy(p, s, k);
    return k;
}
