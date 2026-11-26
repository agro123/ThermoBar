#include "SMC.h"
#include <IOKit/IOKitLib.h>
#include <stddef.h>
#include <string.h>
#include <math.h>

// Private AppleSMC user-client ABI. Only read bytes (5), index (8), metadata (9).
typedef struct { uint8_t major, minor, build, reserved; uint16_t release; } Version;
typedef struct { uint16_t version, length; uint32_t cpuPLimit, gpuPLimit, memPLimit; } Limits;
typedef struct { uint32_t size, type; uint8_t attributes; } Info;
typedef struct {
    uint32_t key;
    Version version;
    Limits limits;
    Info info;
    uint8_t result, status, command;
    uint32_t data;
    uint8_t bytes[32];
} Packet;
_Static_assert(sizeof(Packet) == 80, "SMC ABI size mismatch");
_Static_assert(offsetof(Packet, info) == 28, "SMC metadata offset mismatch");
_Static_assert(offsetof(Packet, command) == 42, "SMC command offset mismatch");
_Static_assert(offsetof(Packet, bytes) == 48, "SMC payload offset mismatch");

static int call(uint32_t c, Packet *in, Packet *out) {
    size_t n = sizeof(*out);
    kern_return_t r = IOConnectCallStructMethod(c, 2, in, sizeof(*in), out, &n);
    return r ? (int)r : (n != sizeof(*out) ? -1 : out->result);
}

int tb_open(uint32_t *c) {
    if (!c) return -2;
    *c = IO_OBJECT_NULL;
    CFMutableDictionaryRef matching = IOServiceMatching("AppleSMC");
    if (!matching) return -1;
    // IOServiceGetMatchingService consumes matching, including on failure.
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, matching);
    if (!service) return -1;
    int r = IOServiceOpen(service, mach_task_self(), 0, c);
    IOObjectRelease(service);
    return r;
}

void tb_close(uint32_t c) { if (c) IOServiceClose(c); }

static uint32_t four(const char *key) {
    return (uint32_t)(uint8_t)key[0] << 24 | (uint32_t)(uint8_t)key[1] << 16 |
           (uint32_t)(uint8_t)key[2] << 8 | (uint8_t)key[3];
}

static int valid_key(const char *key) { return key && strnlen(key, 5) == 4; }

int tb_info(uint32_t c, const char *key, uint32_t *size, uint32_t *type) {
    if (!size || !type) return -2;
    *size = 0; *type = 0;
    if (!valid_key(key)) return -2;
    Packet in = {0}, out = {0};
    in.key = four(key); in.command = 9;
    int r = call(c, &in, &out);
    if (r) return r;
    if (!out.info.size || out.info.size > 32) return -2;
    *size = out.info.size; *type = out.info.type;
    return 0;
}

static int supported_format(uint32_t size, uint32_t type) {
    return (type == 0x666c7420 && size == 4) || // flt : IEEE754 little endian
           (type == 0x73703738 && size == 2) || // sp78: signed big endian 8.8
           (type == 0x75693332 && size == 4);   // ui32: unsigned big endian
}

int tb_decode(const uint8_t *bytes, uint32_t size, uint32_t type, double *value) {
    if (!value) return -2;
    *value = NAN;
    if (!bytes || !supported_format(size, type)) return -3;
    if (type == 0x666c7420) {
        uint32_t bits = (uint32_t)bytes[0] | (uint32_t)bytes[1] << 8 |
                        (uint32_t)bytes[2] << 16 | (uint32_t)bytes[3] << 24;
        float f;
        memcpy(&f, &bits, sizeof(f));
        *value = f;
    } else if (type == 0x73703738) {
        uint32_t bits = (uint32_t)bytes[0] << 8 | bytes[1];
        *value = (bits & 0x8000 ? (int32_t)bits - 65536 : (int32_t)bits) / 256.0;
    } else {
        *value = (uint32_t)bytes[0] << 24 | (uint32_t)bytes[1] << 16 |
                 (uint32_t)bytes[2] << 8 | bytes[3];
    }
    return isfinite(*value) ? 0 : -4;
}

int tb_sample(uint32_t c, const char *key, uint32_t size, uint32_t type, double *value) {
    if (!value) return -2;
    *value = NAN;
    if (!valid_key(key) || !supported_format(size, type)) return -3;
    Packet in = {0}, out = {0};
    in.key = four(key); in.info.size = size; in.info.type = type; in.command = 5;
    int r = call(c, &in, &out);
    return r ? r : tb_decode(out.bytes, size, type, value);
}

int tb_read(uint32_t c, const char *key, double *value, uint32_t *type) {
    if (!value) return -2;
    *value = NAN;
    uint32_t size = 0;
    int r = tb_info(c, key, &size, type);
    return r ? r : tb_sample(c, key, size, *type, value);
}

int tb_key(uint32_t c, uint32_t index, char key[5]) {
    if (!key) return -2;
    key[0] = 0;
    Packet in = {0}, out = {0}; in.command = 8; in.data = index;
    int r = call(c, &in, &out);
    if (r) return r;
    for (int i = 0; i < 4; i++) key[i] = (char)(out.key >> (24 - i * 8));
    key[4] = 0;
    return 0;
}
