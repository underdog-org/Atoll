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
import Combine
import Defaults

@MainActor
final class BiometricManager: ObservableObject {
    static let shared = BiometricManager()

    @Published private(set) var animationState: NotchAnimationState = .hidden

    /// Diagnostic only. There is no way to warn ahead of time that the log strings
    /// broke: `com.apple.LocalAuthentication` interactive messages never reach the
    /// persistent store, so `log show` always returns nothing.
    @Published private(set) var lastParsedEventAt: Date?

    // MARK: - Private Properties

    private let eventStream = BiometricEventStream()
    private var tracker = BiometricSessionTracker()
    private var machine = NotchAnimationStateMachine()

    private var streamTask: Task<Void, Never>?
    private var successTask: Task<Void, Never>?
    private var watchdogTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    private var scanStartedAt: ContinuousClock.Instant?
    private var reconnectDelay: Duration = .seconds(1)

    private static let watchdogTimeout: Duration = .seconds(15)
    private static let maxReconnectDelay: Duration = .seconds(30)

    /// The log strings are undocumented and only verified on macOS 26.x.
    private static var isSupportedOS: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)
        )
    }

    private init() {}

    // MARK: - Lifecycle

    func startMonitoring() {
        guard Self.isSupportedOS else {
            NSLog("BiometricManager: unsupported macOS, Touch ID indicator disabled")
            return
        }

        Defaults.publisher(.enableTouchIDIndicator, options: [])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] change in
                guard let self else { return }
                if change.newValue {
                    self.startStream()
                } else {
                    self.stopStream()
                }
            }
            .store(in: &cancellables)

        if Defaults[.enableTouchIDIndicator] {
            startStream()
        }
    }

    func stopMonitoring() {
        cancellables.removeAll()
        stopStream()
    }

    private func startStream() {
        guard streamTask == nil else { return }

        streamTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }

                var sawAnyEvent = false
                // Consume sequentially. `handle` may suspend to let an animation
                // finish; buffered events keep their order across that suspension.
                for await event in self.eventStream.start() {
                    sawAnyEvent = true
                    self.lastParsedEventAt = Date()
                    await self.handle(event)
                }

                guard !Task.isCancelled else { return }
                self.reset()

                if sawAnyEvent { self.reconnectDelay = .seconds(1) }
                let delay = self.reconnectDelay
                NSLog("BiometricManager: log stream ended, reconnecting in \(delay)")
                try? await Task.sleep(for: delay)
                self.reconnectDelay = min(delay * 2, Self.maxReconnectDelay)
            }
        }
    }

    private func stopStream() {
        streamTask?.cancel()
        streamTask = nil
        successTask?.cancel()
        successTask = nil
        reset()
    }

    private func reset() {
        watchdogTask?.cancel()
        watchdogTask = nil
        tracker = BiometricSessionTracker()
        machine = NotchAnimationStateMachine()
        scanStartedAt = nil
        apply(.hidden)
    }

    // MARK: - Event Handling

    private func handle(_ event: BiometricEvent) async {
        for session in tracker.handle(event) {
            guard let state = machine.handle(session) else { continue }

            if state == .success {
                await waitForScanToFinish()
            }

            apply(state)

            switch state {
            case .scanning: scanStartedAt = .now
            case .hidden: scanStartedAt = nil
            default: break
            }

            if state == .success {
                successTask?.cancel()
                successTask = Task { [weak self] in
                    try? await Task.sleep(for: TouchIDAnimation.successHold)
                    guard let self, !Task.isCancelled,
                          let hidden = self.machine.successAnimationDidFinish() else { return }
                    self.apply(hidden)
                }
            }
        }
    }

    private func waitForScanToFinish() async {
        guard let start = scanStartedAt else { return }
        let remaining = TouchIDAnimation.scanDuration - (ContinuousClock.now - start)
        guard remaining > .zero else { return }
        try? await Task.sleep(for: remaining)
    }

    private func apply(_ state: NotchAnimationState) {
        // Muted while locked: the shield covers the notch, so drawing there only
        // risks a stale frame flashing at unlock.
        let resolved: NotchAnimationState = LockScreenManager.shared.isLocked ? .hidden : state

        guard resolved != animationState else { return }
        animationState = resolved

        watchdogTask?.cancel()
        guard resolved != .hidden else {
            watchdogTask = nil
            return
        }

        watchdogTask = Task { [weak self] in
            try? await Task.sleep(for: Self.watchdogTimeout)
            guard let self, !Task.isCancelled else { return }
            NSLog("BiometricManager: watchdog fired, forcing dismiss")
            if let hidden = self.machine.timedOut() {
                self.apply(hidden)
            }
        }
    }
}
