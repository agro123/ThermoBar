import Foundation

/// All lifecycle, timer and UI state belongs to the main actor. Only provider
/// operations run on the serial utility queue. At most one read is in flight.
@MainActor
public final class TemperatureMonitor {
    private let access: ProviderAccess
    private var timer: DispatchSourceTimer?
    private var state = ReadingState()
    private var retry = RetryPolicy()
    private var interval = 5
    private var manual = false
    private var active = false
    private var generation = 0
    private var isReading = false
    private var needsInitialRead = false
    private var initialDeadline: TimeInterval = 0
    private var lastText: String?
    public var onChange: ((String) -> Void)?

    public init(provider: TemperatureProvider) { access = ProviderAccess(provider) }

    public func start(interval: Int) {
        guard Preferences.intervals.contains(interval) || interval == 0 else { return }
        if interval == 0 {
            generation += 1; active = true; manual = true
            timer?.cancel(); timer = nil; needsInitialRead = false
            state = ReadingState(); lastText = nil
            onChange?("CPU N/D")
            return
        }
        active = true; manual = false
        generation += 1
        self.interval = interval
        retry = RetryPolicy()
        needsInitialRead = true
        initialDeadline = ProcessInfo.processInfo.systemUptime + Double(interval * 2)
        lastText = nil
        timer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.setEventHandler { [weak self] in self?.tick() }
        self.timer = timer
        timer.schedule(deadline: .now())
        timer.resume()
    }

    /// Closing is queued after any active read. Neither sleep nor Quit blocks
    /// AppKit on a synchronous IOKit call. Quit waits using terminateLater.
    public func stop(completion: (@MainActor @Sendable () -> Void)? = nil) {
        generation += 1
        active = false; manual = false
        timer?.cancel()
        timer = nil
        needsInitialRead = false
        state = ReadingState()
        retry = RetryPolicy()
        lastText = nil
        let access = access
        access.queue.async {
            access.close()
            if let completion { DispatchQueue.main.async(execute: completion) }
        }
    }

    /// Manual samples are always labelled as the last reading: their age
    /// grows without a timer, so they are never presented as live values.
    public func readManually() {
        guard active, manual, !isReading else { return }
        isReading = true
        let token = generation
        let access = access
        access.queue.async { [self] in
            let value: Double?
            do {
                let reading = try access.read()
                guard Temperature.valid(reading) else { throw ThermalError.unavailable }
                value = reading
            } catch { access.close(); value = nil }
            DispatchQueue.main.async { [self] in
                isReading = false
                guard active else { return }
                if token != generation {
                    if !manual && needsInitialRead { tick() }
                    return
                }
                let text = value.map { Temperature.text($0) + "*" } ?? "CPU N/D"
                if text != lastText { lastText = text; onChange?(text) }
            }
        }
    }

    private func tick() {
        guard timer != nil else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if isReading {
            // The previous read may be stalled. Expire its preceding value,
            // then park the timer until completion instead of queueing work.
            let expiry = state.expiry(interval: interval) ?? initialDeadline
            if expiry > now {
                schedule(at: expiry, now: now)
            } else {
                emit(at: now)
                timer?.schedule(deadline: .distantFuture)
            }
            return
        }
        guard needsInitialRead || now >= retry.nextAttempt else {
            emit(at: now)
            scheduleNext(now: now)
            return
        }
        needsInitialRead = false
        isReading = true
        let token = generation
        let access = access
        // One expiry event suffices if the read blocks. There is no repeating
        // timer and no sampling backlog, even while AppKit is busy.
        schedule(at: state.expiry(interval: interval) ?? now + Double(interval * 2), now: now)
        access.queue.async { [self] in
            let result: Result<Double, Error>
            do {
                let value = try access.read()
                guard Temperature.valid(value) else { throw ThermalError.unavailable }
                result = .success(value)
            } catch {
                access.close()
                result = .failure(error)
            }
            let completedAt = ProcessInfo.processInfo.systemUptime
            DispatchQueue.main.async { [self] in
                isReading = false
                guard active else { return }
                if manual { return }
                guard timer != nil else { return }
                guard token == generation else {
                    // Rapid interval changes / wake coalesce into one fresh
                    // read after the old read and queued close have finished.
                    if needsInitialRead { tick() }
                    return
                }
                switch result {
                case .success(let value):
                    state.accept(value, at: completedAt)
                    retry.succeeded(at: completedAt, interval: interval)
                case .failure:
                    retry.failed(at: completedAt, interval: interval)
                }
                let now = ProcessInfo.processInfo.systemUptime
                emit(at: now)
                scheduleNext(now: now)
            }
        }
    }

    private func emit(at now: TimeInterval) {
        let text = Temperature.text(state.value(at: now, interval: interval))
        guard text != lastText else { return }
        lastText = text
        onChange?(text)
    }

    private func scheduleNext(now: TimeInterval) {
        var deadline = retry.nextAttempt
        if let expiry = state.expiry(interval: interval), expiry > now {
            deadline = min(deadline, expiry)
        }
        schedule(at: deadline, now: now)
    }

    private func schedule(at deadline: TimeInterval, now: TimeInterval) {
        timer?.schedule(deadline: .now() + max(0, deadline - now),
                        leeway: .milliseconds(interval * 200))
    }

    deinit {
        timer?.cancel()
        let access = access
        access.queue.async { access.close() }
    }
}

/// Deterministic retry policy: no wall-clock waits are needed in unit tests.
struct RetryPolicy {
    private(set) var failures = 0
    private(set) var nextAttempt: TimeInterval = 0

    mutating func succeeded(at now: TimeInterval, interval: Int) {
        failures = 0
        nextAttempt = now + Double(interval)
    }

    mutating func failed(at now: TimeInterval, interval: Int) {
        failures = min(failures + 1, 3)
        nextAttempt = now + (failures >= 3 ? max(30, Double(interval)) : Double(interval))
    }
}

/// The only unchecked concurrency boundary: its non-Sendable provider is
/// private and every access is asserted to be on this one serial queue.
private final class ProviderAccess: @unchecked Sendable {
    let queue = DispatchQueue(label: "com.thermobar.sampling", qos: .utility)
    private let provider: TemperatureProvider
    init(_ provider: TemperatureProvider) { self.provider = provider }
    func read() throws -> Double {
        dispatchPrecondition(condition: .onQueue(queue))
        return try provider.read()
    }
    func close() {
        dispatchPrecondition(condition: .onQueue(queue))
        provider.close()
    }
}
