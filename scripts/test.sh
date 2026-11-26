#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/ModuleCache
export CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
# Pure C boundary tests use a test-only IOKit shim, never real hardware writes.
xcrun clang -std=c11 -Wall -Wextra -Werror -fsanitize="${THERMOBAR_C_SANITIZERS:-undefined}" \
  -I Tests/SMCStubs -I Sources/SMC/include \
  Sources/SMC/SMC.c Tests/SMCBridgeTests.c -o build/SMCBridgeTests
build/SMCBridgeTests
swift test --arch arm64 "$@"
