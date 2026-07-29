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

import Foundation

struct BiometricLogParser: Sendable {
    private struct LogRecord: Decodable {
        let eventMessage: String
    }

    private let decoder = JSONDecoder()

    func parse(line: String) -> BiometricEvent? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("{"),
              let data = trimmed.data(using: .utf8),
              let record = try? decoder.decode(LogRecord.self, from: data)
        else { return nil }

        return parse(eventMessage: record.eventMessage)
    }

    func parse(eventMessage message: String) -> BiometricEvent? {
        guard let match = message.firstMatch(of: /MechanismTouchId\[(\d+)\]/),
              let id = Int(match.1)
        else { return nil }

        // Order matters: match the most specific strings first.
        if message.contains("will start matching") {
            return .matching(id: id)
        }
        if message.contains("has received finger-on") {
            return .fingerOn(id: id)
        }
        if message.contains("has received finger-off") {
            return .fingerOff(id: id)
        }
        if message.contains("has matched") {
            return .matched(id: id)
        }
        if message.contains("has finished with") {
            return .finished(id: id)
        }
        if message.contains("dropped (mechanism finished)") {
            return .finished(id: id)
        }

        return nil
    }
}
