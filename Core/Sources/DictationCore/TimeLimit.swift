import Foundation

/// Runs `work`, but answers `nil` after `seconds` if it has not finished by then.
///
/// It does NOT wait for work that is stuck (a task group would: it waits for all its children). The stuck work
/// is told to stop and left behind. Used for Apple's listening and writing help, which can wait without end
/// (measured 1 December 2026: an empty recording never gets an answer).
public func withTimeLimit<T: Sendable>(_ seconds: Double, _ work: @escaping @Sendable () async -> T?) async -> T? {
    let once = OnceAnswer<T>()
    return await withCheckedContinuation { (continuation: CheckedContinuation<T?, Never>) in
        once.set(continuation)
        let task = Task {
            let value = await work()
            once.answer(value)
        }
        Task {
            try? await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
            task.cancel()
            once.answer(nil)
        }
    }
}

/// Hands exactly one answer to a continuation, whoever comes first.
private final class OnceAnswer<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T?, Never>?

    func set(_ continuation: CheckedContinuation<T?, Never>) {
        lock.lock(); self.continuation = continuation; lock.unlock()
    }

    func answer(_ value: T?) {
        lock.lock()
        let waiting = continuation
        continuation = nil
        lock.unlock()
        waiting?.resume(returning: value)
    }
}
