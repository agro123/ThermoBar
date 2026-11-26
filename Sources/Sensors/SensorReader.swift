import Foundation
import Darwin
#if SWIFT_PACKAGE
import SMC
#endif
public func processorName() -> String {
 var n=0
 guard sysctlbyname("machdep.cpu.brand_string", nil, &n, nil, 0)==0, n>0 else { return "Procesador desconocido" }
 var bytes=[CChar](repeating:0,count:n)
 guard sysctlbyname("machdep.cpu.brand_string", &bytes, &n, nil, 0)==0 else { return "Procesador desconocido" }
 return String(cString:bytes)
}
public final class SensorReader: TemperatureProvider {
 // M3 Pro only: CPU probe groups, not a one-to-one core mapping.
 public static let candidates=[
  "Te04","Te05","Te06","Te0G","Te0H","Te0I","Te0R","Te0S","Te0T","Te0P",
  "Tp04","Tp05","Tp06","Tp0C","Tp0D","Tp0E","Tp0K","Tp0L","Tp0M",
  "Tp0R","Tp0S","Tp0T","Tp0U","Tp0V","Tp0W","Tp0a","Tp0b","Tp0c",
  "Tp0g","Tp0h","Tp0i","Tp0m","Tp0n","Tp0o","Tp16","Tp17","Tp18",
  "Tp1E","Tp1F","Tp1G","Tp1I","Tp1J","Tp1K","Tp1Q","Tp1R","Tp1S"]
 private let supported = processorName()=="Apple M3 Pro"

 private var connection: UInt32=0
 private var keys: [(key:String,size:UInt32,type:UInt32)]=[]
 public init() {}
 public func close() { tb_close(connection); connection=0; keys=[] }
 deinit { close() }
 private func ensureOpen() throws {
  guard supported else { throw ThermalError.unsupportedHardware }
  if connection==0 {
   guard tb_open(&connection)==0 else { connection=0; throw ThermalError.unavailable }
   keys=Self.candidates.compactMap { key in
    var size: UInt32=0, type: UInt32=0
    guard tb_info(connection,key,&size,&type)==0,
          (type==0x666c7420 && size==4) || (type==0x73703738 && size==2) else { return nil }
    return (key,size,type)
   }
  }
 }
 public func readings() throws -> [(String,Double)] {
  try ensureOpen()
  let values=keys.compactMap { sensor -> (String,Double)? in
   var v=0.0
   guard tb_sample(connection,sensor.key,sensor.size,sensor.type,&v)==0,
         Temperature.valid(v) else { return nil }
   return (sensor.key,v)
  }
  guard !values.isEmpty else { close(); throw ThermalError.unavailable }; return values
 }
 public func read() throws -> Double {
  try ensureOpen()
  var maximum: Double?
  for sensor in keys {
   var value = 0.0
   if tb_sample(connection, sensor.key, sensor.size, sensor.type, &value) == 0,
      Temperature.valid(value) {
    maximum = max(maximum ?? value, value)
   }
  }
  guard let maximum else { close(); throw ThermalError.unavailable }
  return maximum
 }
}
