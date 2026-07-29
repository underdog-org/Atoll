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

/// `buffer` and `process` are only touched on `queue`. That invariant is what
/// makes `@unchecked Sendable` sound here — preserve it when editing.
final class BiometricEventStream: @unchecked Sendable {
    static let predicate = """
    subsystem == "com.apple.LocalAuthentication" \
    AND category == "Server,Interactive,Biometry"
    """

    private let queue = DispatchQueue(label: "com.atoll.biometric-log")
    private let parser = BiometricLogParser()

    private var buffer = LineBuffer()
    private var process: Process?

    func start() -> AsyncStream<BiometricEvent> {
        AsyncStream(bufferingPolicy: .unbounded) { continuation in
            queue.async { [self] in
                launch(yieldingTo: continuation)
            }
            continuation.onTermination = { [self] _ in
                queue.async { [self] in terminate() }
            }
        }
    }

    private func launch(yieldingTo continuation: AsyncStream<BiometricEvent>.Continuation) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/log")
        process.arguments = [
            "stream",
            "--style", "ndjson",
            "--predicate", Self.predicate,
        ]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        // Never dispatch with `Task {}` here — each chunk would become an
        // independent unit of work and finger-on could be delivered after matched.
        pipe.fileHandleForReading.readabilityHandler = { [self] handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else { return }
            queue.async { [self] in
                for line in buffer.append(chunk) {
                    if let event = parser.parse(line: line) {
                        continuation.yield(event)
                    }
                }
            }
        }

        process.terminationHandler = { _ in
            continuation.finish()
        }

        do {
            try process.run()
            self.process = process
        } catch {
            continuation.finish()
        }
    }

    private func terminate() {
        process?.terminationHandler = nil
        process?.terminate()
        process = nil
    }
}
