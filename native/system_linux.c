// En Linux todavía no se listan las letras: la configuración ofrece las conocidas que estén instaladas.
#include <stddef.h>
#include <stdint.h>

uint64_t bt_fonts(int32_t fixed, uint8_t *out, size_t cap) { (void)fixed; (void)out; (void)cap; return 0; }
void bt_compact_bar(float *out, size_t n) { (void)out; (void)n; }

// Las contraseñas y las preguntas de ssh acá las resuelven programas del sistema: ver `secrets.blood`.
int32_t bt_secret_put(const uint8_t *key, size_t key_len, const uint8_t *value, size_t len) { (void)key; (void)key_len; (void)value; (void)len; return 0; }
int64_t bt_secret_get(const uint8_t *key, size_t key_len, uint8_t *out, size_t cap) { (void)key; (void)key_len; (void)out; (void)cap; return -1; }
void bt_secret_drop(const uint8_t *key, size_t key_len) { (void)key; (void)key_len; }
int64_t bt_ask(const uint8_t *prompt, size_t len, int32_t show, uint8_t *out, size_t cap) { (void)prompt; (void)len; (void)show; (void)out; (void)cap; return -1; }
int32_t bt_quit_ssh(void) { return 0; }

// Elegir el acento de una letra que se mantiene apretada es de macOS.
void bt_hold_letters(int32_t on) { (void)on; }
int64_t bt_drop_zone(uint64_t window, const float *zone, size_t n) { (void)window; (void)zone; (void)n; return 0; }
uint64_t bt_drop_take(uint8_t *out, size_t cap) { (void)out; (void)cap; return 0; }
int32_t bt_drag_out(const uint8_t *data, size_t n) { (void)data; (void)n; return 0; }
int32_t bt_drag_left(void) { return 0; }
int64_t bt_drag_waiting(void) { return 0; }
uint64_t bt_drag_take(uint8_t *out, size_t cap) { (void)out; (void)cap; return 0; }
void bt_drag_done(int64_t id, int32_t ok) { (void)id; (void)ok; }
