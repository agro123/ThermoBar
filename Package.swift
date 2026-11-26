// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "ThermoBar", platforms: [.macOS(.v13)], products: [
 .executable(name: "ThermoBar", targets: ["ThermoBar"]),
 .executable(name: "SensorProbe", targets: ["SensorProbe"])], targets: [
 .target(name: "SMC", path: "Sources/SMC", linkerSettings: [.linkedFramework("IOKit")]),
 .target(name: "Core", dependencies: ["SMC"], path: "Sources", exclude: ["SMC", "App", "UI"], sources: ["Sensors", "Monitoring", "System"]),
 .executableTarget(name: "ThermoBar", dependencies: ["Core"], path: "Sources/App"),
 .executableTarget(name: "SensorProbe", dependencies: ["Core", "SMC"], path: "tools/SensorProbe"),
 .testTarget(name: "CoreTests", dependencies: ["Core", "SMC"], path: "Tests", exclude: ["SMCStubs", "SMCBridgeTests.c"])])
