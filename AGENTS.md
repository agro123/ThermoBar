# ThermoBar
Single purpose: CPU temperature in the macOS menu bar. Swift/AppKit, ARM64,
macOS 13+. No SwiftUI, runtime dependencies, network, telemetry, history,
privileged helpers, fan control or hardware writes. Read-only sensor access.
Keep architecture small. One serial sampling timer, default 5 seconds, tolerance
20%; suspend during sleep. Never invent temperatures or test results.
Only identified CPU sensors contribute to the maximum; hardware validation must
be reported separately from compilation. No extra features without justification.
Use UserDefaults only for interval, ServiceManagement for login state.
Build: ./scripts/build.sh. Test: ./scripts/test.sh.
No global configuration changes, installs or stress tests without authorization.
