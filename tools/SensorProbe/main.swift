import Foundation
import Core
import SMC

func enumerate() throws {
    var connection: UInt32 = 0
    let result = tb_open(&connection)
    guard result == 0 else { throw NSError(domain: "AppleSMC", code: Int(result)) }
    defer { tb_close(connection) }
    var count = 0.0, type: UInt32 = 0
    let code = tb_read(connection, "#KEY", &count, &type)
    guard code == 0, type == 0x75693332, count > 0, count < 100000 else {
        throw NSError(domain: "AppleSMC.enumeration", code: Int(code == 0 ? -1 : code))
    }
    for index in 0..<UInt32(count) {
        var bytes = [CChar](repeating: 0, count: 5)
        let code = tb_key(connection, index, &bytes)
        guard code == 0 else { print("Key index \(index): error \(code)"); continue }
        let key = String(cString: bytes)
        if key.hasPrefix("T") {
            var value = 0.0, format: UInt32 = 0
            let result = tb_read(connection, key, &value, &format)
            print("\(key) type=\(String(format,radix:16)) value=\(value) error=\(result) CPU-candidate=\(SensorReader.candidates.contains(key))")
        }
    }
}

func probe() throws {
    if CommandLine.arguments.contains("--all") { try enumerate() }
    let reader = SensorReader()
    defer { reader.close() }
    let start = ProcessInfo.processInfo.systemUptime
    let values = try reader.readings()
    let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
    for (key, value) in values { print("\(key): \(value) °C") }
    if let maximum = values.map(\.1).max() {
        print("Maximum: \(maximum) °C; discovery+sample latency: \(elapsed) ms (excludes printing)")
    }
}

print("Provider: AppleSMC (read-only), CPU: \(processorName())")
do { try probe() }
catch { print("Read error: \(error)"); exit(1) }
