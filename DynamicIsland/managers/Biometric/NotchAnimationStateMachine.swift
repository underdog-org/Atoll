/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

struct NotchAnimationStateMachine {

    private(set) var state: NotchAnimationState = .hidden

    /// Returns nil when the state did not change.
    mutating func handle(_ session: BiometricSession) -> NotchAnimationState? {
        let next: NotchAnimationState

        switch session {
        case .began:
            next = .breathing
        case .fingerOn:
            next = .scanning
        case .fingerOff:
            next = .breathing
        case .succeeded:
            next = .success
        case .ended:
            next = .hidden
        }

        return transition(to: next)
    }

    /// Success never dismisses itself. `matched` and `finished` are milliseconds
    /// apart in the log, so an event-driven dismiss would cut the success
    /// animation off before it plays. The caller drives this on a timer instead.
    mutating func successAnimationDidFinish() -> NotchAnimationState? {
        guard state == .success else { return nil }
        return transition(to: .hidden)
    }

    mutating func timedOut() -> NotchAnimationState? {
        transition(to: .hidden)
    }

    private mutating func transition(to next: NotchAnimationState) -> NotchAnimationState? {
        guard next != state else { return nil }
        state = next
        return next
    }
}
