#ifndef THERMOBAR_SMC_H
#define THERMOBAR_SMC_H
#include <stdint.h>

// Keys are NUL-terminated, exactly four ASCII bytes. Functions return zero on
// success; outputs are cleared on failure. All calls on a connection are serial.
int tb_open(uint32_t *connection);
void tb_close(uint32_t connection);
int tb_read(uint32_t connection, const char *key, double *value, uint32_t *type);
int tb_key(uint32_t connection, uint32_t index, char key[5]);
// Metadata is cached only until the connection closes.
int tb_info(uint32_t connection, const char *key, uint32_t *size, uint32_t *type);
int tb_sample(uint32_t connection, const char *key, uint32_t size, uint32_t type, double *value);
// Pure conversion, shared by the real read path and byte-level tests.
int tb_decode(const uint8_t *bytes, uint32_t size, uint32_t type, double *value);
#endif
