import Foundation

/// How the hold key behaves on the Mac. Pure rules, no keyboard here, so it can be tested.
///
/// - Hold the key: it listens while the key is down; letting go delivers the text.
/// - Tap it twice quickly: it locks on. One more tap stops and delivers.
/// - Another key pressed while holding means the hold key was part of a shortcut: the listening is dropped.
/// - Escape drops the listening, held or locked.
public struct KeyGesture: Sendable {

    public enum Event: Sendable, Equatable {
        case down, up
        /// Any other real key went down while the hold key is down.
        case otherKey
        case escape
    }

    public enum Action: Sendable, Equatable {
        /// Start listening.
        case start
        /// Stop listening and deliver the text.
        case deliver
        /// Stop listening and throw the sound away.
        case cancel
        /// The listening that is running is now locked on.
        case lock
    }

    enum State: Equatable {
        case idle
        case holding(since: TimeInterval)
        /// A short tap just ended; a second tap within the gap locks on.
        case tapped(at: TimeInterval)
        /// Locked on. `keyIsDown` is true until the second tap's key comes up.
        case locked(keyIsDown: Bool)
        /// Wait for the key to come up, then do nothing.
        case spent
    }

    /// A press shorter than this is a tap, not a hold.
    public var tapLength: TimeInterval = 0.30
    /// The second tap must start within this time after the first ended.
    public var doubleTapGap: TimeInterval = 0.40

    private(set) var state: State = .idle

    public init() {}

    public var isListening: Bool {
        switch state {
        case .holding, .locked: return true
        default: return false
        }
    }
    public var isLocked: Bool { if case .locked = state { return true } else { return false } }

    /// 0.20: listening reached its time limit and was stopped by the app. A key still held waits to come up,
    /// so letting go later does nothing.
    public mutating func timeUp() {
        switch state {
        case .holding, .locked(keyIsDown: true): state = .spent
        case .locked(keyIsDown: false): state = .idle
        default: break
        }
    }

    /// Feed one event with its time (seconds, any steady clock). Returns what to do, in order.
    public mutating func handle(_ event: Event, at time: TimeInterval) -> [Action] {
        switch (state, event) {

        case (.idle, .down):
            state = .holding(since: time)
            return [.start]

        case (.tapped(let at), .down):
            if time - at <= doubleTapGap {
                state = .locked(keyIsDown: true)
                return [.start, .lock]
            }
            state = .holding(since: time)
            return [.start]

        case (.holding(let since), .up):
            if time - since < tapLength {
                // Too short to be speech: it was a tap. Maybe the first of two.
                state = .tapped(at: time)
                return [.cancel]
            }
            state = .idle
            return [.deliver]

        case (.holding, .otherKey):
            state = .spent
            return [.cancel]

        case (.holding, .escape):
            state = .spent
            return [.cancel]

        case (.locked(true), .up):
            state = .locked(keyIsDown: false)
            return []

        case (.locked(false), .down):
            state = .spent
            return [.deliver]

        case (.locked, .escape):
            state = .idle
            return [.cancel]

        case (.spent, .up):
            state = .idle
            return []

        case (.tapped, .up), (.idle, .up):
            state = .idle
            return []

        default:
            return []
        }
    }
}
