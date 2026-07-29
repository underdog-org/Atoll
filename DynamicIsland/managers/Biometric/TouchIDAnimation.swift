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

import Lottie

/// Single source of truth for the `touchid.json` timeline. The asset carries no
/// markers, so playback always uses `.fromFrame`.
enum TouchIDAnimation {

    static let name = "touchid"

    static let fps: Double = 60

    static let scanStart: AnimationFrameTime = 0

    /// Shared cut point: end of the scan segment and start of the success ripple.
    static let successStart: AnimationFrameTime = 72

    static let end: AnimationFrameTime = 152

    static let restFrame: AnimationFrameTime = 0

    static let scanSpeed: Double = 3

    static let successSpeed: Double = 1

    static let successLinger: Duration = .milliseconds(800)

    /// A real finger-on to matched is often 100-300ms, shorter than this segment,
    /// so the success animation has to wait for it rather than cut it off.
    static var scanDuration: Duration {
        let seconds = Double(successStart - scanStart) / fps / scanSpeed
        return .milliseconds(Int(seconds * 1000))
    }

    static var successDuration: Duration {
        let seconds = Double(end - successStart) / fps / successSpeed
        return .milliseconds(Int(seconds * 1000))
    }

    static var successHold: Duration { successDuration + successLinger }
}
