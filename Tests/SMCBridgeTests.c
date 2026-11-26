#include <IOKit/IOKitLib.h>
#include "SMC.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

static int matches = 1, serviceFound = 1, openResult, released, consumed, closed;
static int kernelResult, smcResult, calls;
static size_t replySize = 80;
static uint8_t commands[8];
CFMutableDictionaryRef IOServiceMatching(const char *name) {
    assert(strcmp(name, "AppleSMC") == 0);
    return matches ? (void *)1 : NULL;
}
io_service_t IOServiceGetMatchingService(uint32_t port, CFMutableDictionaryRef matching) {
    (void)port; assert(matching); consumed++; return serviceFound ? 10 : 0;
}
kern_return_t IOServiceOpen(io_service_t service, uint32_t task, uint32_t type, uint32_t *connection) {
    (void)task; assert(service == 10 && type == 0);
    *connection = openResult ? 0 : 77; return openResult;
}
kern_return_t IOObjectRelease(io_service_t service) { assert(service == 10); released++; return 0; }
kern_return_t IOServiceClose(uint32_t connection) { assert(connection == 77); closed++; return 0; }
kern_return_t IOConnectCallStructMethod(uint32_t connection, uint32_t selector,
    const void *input, size_t inputSize, void *output, size_t *outputSize) {
    assert(connection == 77 && selector == 2 && inputSize == 80 && *outputSize == 80);
    const uint8_t *in = input;
    uint8_t *out = output;
    uint8_t command = in[42];
    assert(command == 5 || command == 8 || command == 9); // no hardware writes
    if (calls < 8) commands[calls] = command;
    calls++;
    memset(out, 0, 80);
    out[40] = (uint8_t)smcResult;
    if (command == 9) {
        uint32_t size = 4, type = 0x666c7420;
        memcpy(out + 28, &size, 4); memcpy(out + 32, &type, 4);
    } else if (command == 5) {
        float value = 48.5;
        memcpy(out + 48, &value, 4);
    } else {
        uint32_t key = 0x54653035;
        memcpy(out, &key, 4);
    }
    *outputSize = replySize;
    return kernelResult;
}

int main(void) {
    uint32_t connection = 0, type = 0, size = 0;
    double value = 0;
    assert(tb_open(NULL) != 0);
    matches = 0; assert(tb_open(&connection) != 0 && connection == 0 && consumed == 0);
    matches = 1; serviceFound = 0; assert(tb_open(&connection) != 0 && consumed == 1);
    serviceFound = 1; openResult = 5;
    assert(tb_open(&connection) == 5 && released == 1 && consumed == 2);
    openResult = 0;
    assert(tb_open(&connection) == 0 && connection == 77 && released == 2 && consumed == 3);
    assert(tb_read(connection, "Te05", &value, &type) == 0 && value == 48.5);
    assert(calls == 2 && commands[0] == 9 && commands[1] == 5);
    for (int i = 0; i < 3; i++) {
        replySize = i == 0 ? 0 : (i == 1 ? 79 : 81);
        value = 48;
        assert(tb_sample(connection, "Te05", 4, type, &value) != 0 && isnan(value));
    }
    replySize = 80; kernelResult = 123;
    assert(tb_sample(connection, "Te05", 4, type, &value) == 123 && isnan(value));
    kernelResult = 0; smcResult = 0x84;
    assert(tb_sample(connection, "Te05", 4, type, &value) == 0x84 && isnan(value));
    smcResult = 0;
    int before = calls;
    assert(tb_info(connection, "T", &size, &type) != 0 && size == 0 && type == 0);
    assert(tb_info(connection, NULL, &size, &type) != 0);
    assert(tb_sample(connection, "Te05", 33, 0x666c7420, &value) != 0);
    assert(tb_sample(connection, "Te05", 4, 0x12345678, &value) != 0);
    assert(calls == before); // malformed inputs never reach IOKit
    char key[5] = {0};
    assert(tb_key(connection, 0, key) == 0 && strcmp(key, "Te05") == 0);
    tb_close(0); assert(closed == 0);
    tb_close(connection); assert(closed == 1);
    puts("SMC bridge: ownership, read-only commands, ABI, malformed replies and errors PASS");
    return 0;
}
