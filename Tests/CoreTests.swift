import XCTest
import ServiceManagement
import SMC
@testable import Core

final class CoreTests: XCTestCase {
    func testFormatting() {
        XCTAssertEqual(Temperature.text(47.6), "CPU 48°C")
        XCTAssertEqual(Temperature.text(47.4), "CPU 47°C")
        XCTAssertEqual(Temperature.text(nil), "CPU N/D")
        for value in [0.0, -1, .nan, .infinity, -.infinity, 151] {
            XCTAssertEqual(Temperature.text(value), "CPU N/D")
        }
        XCTAssertEqual(Temperature.text(125), "CPU 125°C")
    }

    func testMaximum() {
        XCTAssertEqual(Temperature.maximum([45,48.1,46.3,.nan,.infinity,-1,0,151]),48.1)
        XCTAssertNil(Temperature.maximum([]))
        XCTAssertNil(Temperature.maximum([.nan,.infinity]))
    }

    func testPreferences() {
        let name = "ThermoBarTests.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = Preferences(defaults)
        XCTAssertEqual(preferences.interval, 5)
        for interval in Preferences.intervals {
            preferences.interval = interval
            XCTAssertEqual(Preferences(defaults).interval, interval)
        }
        preferences.interval = 3
        XCTAssertEqual(preferences.interval, 60)
        defaults.set(-100, forKey: "interval")
        XCTAssertEqual(preferences.interval, 5)
    }

    func testExpiryAndRecovery() {
        var state = ReadingState()
        XCTAssertNil(state.value(at: 0, interval: 5))
        state.accept(48, at: 10)
        XCTAssertEqual(state.value(at: 19.9, interval: 5), 48)
        XCTAssertNil(state.value(at: 20, interval: 5))
        XCTAssertNil(state.value(at: 9, interval: 5))
        state.accept(.nan, at: 20)
        XCTAssertNil(state.value(at: 21, interval: 5))
        state.accept(50, at: 22)
        XCTAssertEqual(state.value(at: 23, interval: 2), 50)
        XCTAssertNil(state.value(at: 26, interval: 2))
        XCTAssertEqual(state.expiry(interval: 2), 26)
    }

    func testBackoffAndRecoveryWithoutSleeping() {
        for interval in Preferences.intervals {
            var retry = RetryPolicy()
            retry.failed(at: 0, interval: interval)
            XCTAssertEqual(retry.nextAttempt, Double(interval))
            retry.failed(at: 10, interval: interval)
            XCTAssertEqual(retry.nextAttempt, 10 + Double(interval))
            for _ in 0..<1000 { retry.failed(at: 20, interval: interval) }
            XCTAssertEqual(retry.failures, 3)
            XCTAssertEqual(retry.nextAttempt, 20 + max(30, Double(interval)))
            retry.succeeded(at: 100, interval: interval)
            XCTAssertEqual(retry.failures, 0)
            XCTAssertEqual(retry.nextAttempt, 100 + Double(interval))
        }
    }

    func testPendingLoginCanBeCancelledWithoutChangingSystemState() throws {
        XCTAssertTrue(try LoginItemManager.shouldRegister(for: .notRegistered))
        XCTAssertFalse(try LoginItemManager.shouldRegister(for: .enabled))
        XCTAssertFalse(try LoginItemManager.shouldRegister(for: .requiresApproval))
        XCTAssertThrowsError(try LoginItemManager.shouldRegister(for: .notFound))
    }

    func testSensorSelectionHasNoGPUOrAmbiguousClusterKeys() {
        let keys = SensorReader.candidates
        XCTAssertEqual(keys.count, 46)
        XCTAssertEqual(Set(keys).count, keys.count)
        for excluded in ["Tf14", "Tg05", "TB0T", "Tp0u", "Tp0v", "Tp0w", "Tp0y", "Tp0z", "Tp10", "Te0U", "Te0V"] {
            XCTAssertFalse(keys.contains(excluded))
        }
    }
}

// The lock makes test counters safe to inspect while the worker queue runs.
private final class ProbeProvider: TemperatureProvider {
    private let lock = NSLock()
    private var count = 0
    private var closes = 0
    private var active = 0
    private var peak = 0
    private let result: (Int) throws -> Double
    private let gate: DispatchSemaphore?
    private let entered: ((Int) -> Void)?
    init(gate: DispatchSemaphore? = nil, entered: ((Int) -> Void)? = nil,
         result: @escaping (Int) throws -> Double = { _ in 48 }) {
        self.gate = gate; self.entered = entered; self.result = result
    }
    var counts: (reads: Int, closes: Int, peak: Int) {
        lock.lock(); defer { lock.unlock() }
        return (count, closes, peak)
    }
    func read() throws -> Double {
        lock.lock(); count += 1; active += 1; peak = max(peak, active); let index = count; lock.unlock()
        defer { lock.lock(); active -= 1; lock.unlock() }
        entered?(index)
        if index == 1, let gate {
            guard gate.wait(timeout: .now() + 5) == .success else { throw ThermalError.unavailable }
        }
        return try result(index)
    }
    func close() { lock.lock(); closes += 1; lock.unlock() }
}

final class MonitorTests: XCTestCase {
    @MainActor
    func testStopDoesNotBlockMainOrDeliverCancelledRead() async {
        let entered = expectation(description: "read started")
        let closed = expectation(description: "closed after read")
        let gate = DispatchSemaphore(value: 0)
        defer { gate.signal() }
        let provider = ProbeProvider(gate: gate, entered: { _ in entered.fulfill() })
        let monitor = TemperatureMonitor(provider: provider)
        var updates = [String]()
        monitor.onChange = { updates.append($0) }
        monitor.start(interval: 5)
        await fulfillment(of: [entered], timeout: 2)
        monitor.stop { closed.fulfill() }
        // stop returned while the provider is still blocked: no main-thread join.
        XCTAssertEqual(provider.counts.closes, 0)
        gate.signal()
        await fulfillment(of: [closed], timeout: 2)
        XCTAssertEqual(provider.counts.reads, 1)
        XCTAssertGreaterThanOrEqual(provider.counts.closes, 1)
        XCTAssertTrue(updates.isEmpty)
    }

    @MainActor
    func testRapidChangesCoalesceWhileReadIsBlocked() async {
        let entered = expectation(description: "old read started")
        let fresh = expectation(description: "latest read delivered")
        let gate = DispatchSemaphore(value: 0)
        defer { gate.signal() }
        let provider = ProbeProvider(gate: gate, entered: { if $0 == 1 { entered.fulfill() } },
                                     result: { $0 == 1 ? 99 : 48 })
        let monitor = TemperatureMonitor(provider: provider)
        var updates = [String]()
        monitor.onChange = { updates.append($0); fresh.fulfill() }
        monitor.start(interval: 2)
        await fulfillment(of: [entered], timeout: 2)
        for _ in 0..<100 { for interval in Preferences.intervals { monitor.start(interval: interval) } }
        XCTAssertEqual(provider.counts.reads, 1)
        gate.signal()
        await fulfillment(of: [fresh], timeout: 2)
        let closed = expectation(description: "stopped")
        monitor.stop { closed.fulfill() }
        await fulfillment(of: [closed], timeout: 2)
        XCTAssertEqual(updates, ["CPU 48°C"])
        XCTAssertEqual(provider.counts.reads, 2)
        XCTAssertEqual(provider.counts.peak, 1)
    }

    @MainActor
    func testSleepWakeDiscardsOldReadAndReopensInOrder() async {
        let entered = expectation(description: "pre-sleep read")
        let fresh = expectation(description: "wake read")
        let gate = DispatchSemaphore(value: 0)
        defer { gate.signal() }
        let provider = ProbeProvider(gate: gate, entered: { if $0 == 1 { entered.fulfill() } },
                                     result: { $0 == 1 ? 99 : 51 })
        let monitor = TemperatureMonitor(provider: provider)
        var updates = [String]()
        monitor.onChange = { updates.append($0); fresh.fulfill() }
        monitor.start(interval: 5)
        await fulfillment(of: [entered], timeout: 2)
        monitor.stop()
        monitor.start(interval: 5)
        gate.signal()
        await fulfillment(of: [fresh], timeout: 2)
        let closed = expectation(description: "closed")
        monitor.stop { closed.fulfill() }
        await fulfillment(of: [closed], timeout: 2)
        XCTAssertEqual(updates, ["CPU 51°C"])
        XCTAssertEqual(provider.counts.reads, 2)
        XCTAssertEqual(provider.counts.closes, 2)
        XCTAssertEqual(provider.counts.peak, 1)
    }

    @MainActor
    func testUnchangedTemperatureDoesNotDeliverAnotherCallback() async {
        let first = expectation(description: "initial display")
        let secondRead = expectation(description: "real second timer firing")
        let provider = ProbeProvider(entered: { if $0 == 2 { secondRead.fulfill() } })
        let monitor = TemperatureMonitor(provider: provider)
        var updates = [String]()
        monitor.onChange = { updates.append($0); first.fulfill() }
        monitor.start(interval: 2)
        await fulfillment(of: [first, secondRead], timeout: 4)
        let closed = expectation(description: "closed")
        monitor.stop { closed.fulfill() }
        await fulfillment(of: [closed], timeout: 2)
        XCTAssertEqual(updates, ["CPU 48°C"])
        XCTAssertEqual(provider.counts.reads, 2)
    }

    @MainActor
    func testInvalidProviderResultAndRecovery() async {
        let unavailable = expectation(description: "invalid rejected")
        let recovered = expectation(description: "recovered")
        let provider = ProbeProvider(result: { index in index == 1 ? .nan : 53 })
        let monitor = TemperatureMonitor(provider: provider)
        monitor.onChange = { XCTAssertEqual($0, "CPU N/D"); unavailable.fulfill() }
        monitor.start(interval: 2)
        await fulfillment(of: [unavailable], timeout: 2)
        monitor.onChange = { XCTAssertEqual($0, "CPU 53°C"); recovered.fulfill() }
        monitor.start(interval: 5)
        await fulfillment(of: [recovered], timeout: 2)
        let closed = expectation(description: "closed")
        monitor.stop { closed.fulfill() }
        await fulfillment(of: [closed], timeout: 2)
        XCTAssertEqual(provider.counts.reads, 2)
        XCTAssertGreaterThanOrEqual(provider.counts.closes, 2)
    }

    @MainActor
    func testManualReadsOnlyOnRequestAndMarksStale() async {
        let sampled = expectation(description: "manual sample")
        let provider = ProbeProvider()
        let monitor = TemperatureMonitor(provider: provider)
        var updates = [String]()
        monitor.onChange = { text in updates.append(text); if text == "CPU 48°C*" { sampled.fulfill() } }
        monitor.start(interval: 0)
        XCTAssertEqual(updates, ["CPU N/D"])
        XCTAssertEqual(provider.counts.reads, 0)
        monitor.readManually()
        await fulfillment(of: [sampled], timeout: 2)
        try? await Task.sleep(nanoseconds: 2_300_000_000)
        XCTAssertEqual(provider.counts.reads, 1)
        XCTAssertEqual(updates, ["CPU N/D", "CPU 48°C*"])
        let closed = expectation(description: "closed")
        monitor.stop { closed.fulfill() }
        await fulfillment(of: [closed], timeout: 2)
    }

    @MainActor
    func testInvalidIntervalAndDeallocation() async {
        let provider = ProbeProvider()
        var monitor: TemperatureMonitor? = TemperatureMonitor(provider: provider)
        weak var weakMonitor = monitor
        monitor?.start(interval: 1)
        let closed = expectation(description: "closed")
        monitor?.stop { closed.fulfill() }
        monitor = nil
        await fulfillment(of: [closed], timeout: 2)
        XCTAssertEqual(provider.counts.reads, 0)
        XCTAssertNil(weakMonitor)
    }
}

final class DecoderTests: XCTestCase {
    private func decode(_ bytes: [UInt8], type: UInt32) -> (Int32, Double) {
        var value = 123.0
        let code = bytes.withUnsafeBufferPointer { tb_decode($0.baseAddress, UInt32($0.count), type, &value) }
        return (code, value)
    }
    func testFloatLittleEndian() {
        let value = decode([0,0,0x3e,0x42], type: 0x666c7420) // 47.5
        XCTAssertEqual(value.0, 0); XCTAssertEqual(value.1, 47.5)
    }
    func testSignedFixedPointAndUnsignedCount() {
        XCTAssertEqual(decode([0x30,0x80], type: 0x73703738).1, 48.5)
        XCTAssertEqual(decode([0xff,0x80], type: 0x73703738).1, -0.5)
        XCTAssertEqual(decode([0x80,0], type: 0x73703738).1, -128)
        XCTAssertEqual(decode([0x7f,0xff], type: 0x73703738).1, 127.99609375)
        XCTAssertEqual(decode([0xff,0xff,0xff,0xff], type: 0x75693332).1, 4294967295)
    }
    func testMalformedFormatsAndNonfiniteValues() {
        for (bytes,type): ([UInt8], UInt32) in [([],0x666c7420), ([0],0x666c7420), ([0,0,0,0],0), ([0,0,0x80,0x7f],0x666c7420), ([0,0,0xc0,0x7f],0x666c7420)] {
            XCTAssertNotEqual(decode(bytes, type: type).0, 0)
        }
        var value = 48.0
        XCTAssertNotEqual(tb_sample(0, "T", 4, 0x666c7420, &value), 0)
        XCTAssertTrue(value.isNaN)
    }
}

final class HardwareTests: XCTestCase {
    func testConsecutiveReadsAndReconnect() throws {
        guard ProcessInfo.processInfo.environment["THERMOBAR_HARDWARE_TESTS"] == "1" else {
            throw XCTSkip("Run explicitly on the physical M3 Pro")
        }
        let reader = SensorReader()
        defer { reader.close() }
        var samples = [Double]()
        let start = ProcessInfo.processInfo.systemUptime
        for _ in 0..<20 { let value = try reader.read(); XCTAssertTrue(Temperature.valid(value)); samples.append(value) }
        let elapsed = ProcessInfo.processInfo.systemUptime - start
        reader.close()
        XCTAssertTrue(Temperature.valid(try reader.read()))
        print("Hardware: 20 samples, min=\(samples.min()!), max=\(samples.max()!), elapsed=\(elapsed) s (includes discovery)")
    }
}
