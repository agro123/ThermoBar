// Test-only ABI shim; never linked into the app or the Swift production target.
#ifndef THERMOBAR_TEST_IOKIT_H
#define THERMOBAR_TEST_IOKIT_H
#include <stdint.h>
#include <stddef.h>
typedef int32_t kern_return_t;
typedef uint32_t io_service_t;
typedef void *CFMutableDictionaryRef;
#define IO_OBJECT_NULL 0
#define kIOMainPortDefault 0
#define mach_task_self() 1
CFMutableDictionaryRef IOServiceMatching(const char *name);
io_service_t IOServiceGetMatchingService(uint32_t port, CFMutableDictionaryRef matching);
kern_return_t IOServiceOpen(io_service_t service, uint32_t task, uint32_t type, uint32_t *connection);
kern_return_t IOObjectRelease(io_service_t service);
kern_return_t IOServiceClose(uint32_t connection);
kern_return_t IOConnectCallStructMethod(uint32_t connection, uint32_t selector,
    const void *input, size_t inputSize, void *output, size_t *outputSize);
#endif
