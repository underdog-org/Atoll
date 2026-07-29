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

struct BiometricSessionTracker {
    private enum Phase {
        case idle
        case waiting
        case scanning
        case succeeded
    }

    private var activeID: Int?
    private var phase: Phase = .idle

    /// Returns an empty array when the event carries no semantic change.
    mutating func handle(_ event: BiometricEvent) -> [BiometricSession] {
        if case let .matching(id) = event {
            guard activeID == nil else { return [] }
            activeID = id
            phase = .waiting
            return [.began]
        }

        // finger-on adopts a new session when none is active, covering the case
        // where the app starts after authentication has already begun.
        if case let .fingerOn(id) = event, activeID == nil {
            activeID = id
            phase = .scanning
            return [.began, .fingerOn]
        }

        guard event.id == activeID else { return [] }

        switch event {
        case .matching:
            return []

        case .fingerOn:
            guard phase == .waiting else { return [] }
            phase = .scanning
            return [.fingerOn]

        case .fingerOff:
            guard phase == .scanning else { return [] }
            phase = .waiting
            return [.fingerOff]

        case .matched:
            guard phase != .succeeded else { return [] }
            phase = .succeeded
            return [.succeeded]

        case .finished:
            let succeeded = phase == .succeeded
            activeID = nil
            phase = .idle
            return succeeded ? [] : [.ended]
        }
    }
}
