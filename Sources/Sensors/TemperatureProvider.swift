import Foundation
public protocol TemperatureProvider: AnyObject {
 func read() throws -> Double
 func close()
}
public enum ThermalError: Error { case unavailable, unsupportedHardware }
public enum Temperature {
 // CPU thermal readings: reject zero (SMC unavailable sentinel) and values
 // beyond a broad operating envelope; this is not a throttling threshold.
 public static func valid(_ x: Double) -> Bool { x.isFinite && x > 0 && x <= 150 }
 public static func maximum(_ values: [Double]) -> Double? { values.filter(valid).max() }
 public static func text(_ value: Double?) -> String {
  guard let value, valid(value) else { return "CPU N/D" }
  return "CPU \(Int(value.rounded()))°C"
 }
}
public struct ReadingState {
 public private(set) var last: Double?
 public private(set) var time: TimeInterval?
 public mutating func accept(_ value: Double, at now: TimeInterval) {
  if Temperature.valid(value) { last=value; time=now }
 }
 public func expiry(interval: Int) -> TimeInterval? { time.map { $0 + Double(interval * 2) } }
 public init() {}
 public func value(at now: TimeInterval, interval: Int) -> Double? {
  guard let time, now >= time, now-time < Double(interval*2) else { return nil }; return last
 }
}
