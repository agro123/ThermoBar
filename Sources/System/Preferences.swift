import Foundation
public final class Preferences {
 public static let intervals=[2,5,10,30,60]
 private let defaults: UserDefaults
 public init(_ defaults: UserDefaults = .standard) { self.defaults=defaults }
 public var interval: Int {
  get { let x=defaults.integer(forKey:"interval"); return (Self.intervals.contains(x) || (x == 0 && defaults.object(forKey:"interval") != nil)) ? x : 5 }
  set { if Self.intervals.contains(newValue) || newValue == 0 { defaults.set(newValue,forKey:"interval") } }
 }
}
