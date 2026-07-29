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

import SwiftUI
import Lottie

struct BiometricLiveActivity: View {
    @EnvironmentObject var vm: DynamicIslandViewModel

    let state: NotchAnimationState

    @State private var isHovering: Bool = false
    @State private var isExpanded: Bool = false

    /// Height of the strip that grows below the notch, matching the Alcove-style
    /// capsule the indicator was designed for.
    private static let dropHeight: CGFloat = 62

    private static let indicatorInset: CGFloat = 7

    /// The artwork only fills about 69% of its 1000x1000 canvas, so scale it up
    /// to reclaim the padding baked into the asset.
    private static let artworkFill: CGFloat = 1.4

    private var indicatorSize: CGFloat {
        Self.dropHeight - Self.indicatorInset * 2
    }

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(.black)
                .frame(
                    width: vm.closedNotchSize.width + (isHovering ? 8 : 0),
                    height: vm.effectiveClosedNotchHeight + (isHovering ? 8 : 0)
                )

            indicator
                .frame(width: indicatorSize, height: indicatorSize)
                .padding(.bottom, Self.indicatorInset)
                .opacity(isExpanded ? 1 : 0)
                .frame(height: isExpanded ? Self.dropHeight : 0)
        }
        .frame(width: vm.closedNotchSize.width + (isHovering ? 8 : 0))
        .onAppear {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { isExpanded = true }
        }
        .onDisappear {
            isExpanded = false
        }
    }

    /// Each state builds its own `LottieView` so switching branches rebuilds the
    /// view and restarts playback from the beginning of the segment.
    @ViewBuilder
    private var indicator: some View {
        if Self.animation != nil {
            lottieIndicator
                .scaleEffect(Self.artworkFill)
        } else {
            Image(systemName: "touchid")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(state == .success ? Color.green : Color.white)
        }
    }

    @ViewBuilder
    private var lottieIndicator: some View {
        switch state {
            case .hidden:
                lottie.currentFrame(TouchIDAnimation.restFrame)

            case .breathing:
                // The asset has no seamless loop, so hold a frame and let SwiftUI
                // supply the pulse.
                lottie
                    .currentFrame(TouchIDAnimation.restFrame)
                    .phaseAnimator([false, true]) { content, isUp in
                        content
                            .opacity(isUp ? 1 : 0.5)
                            .scaleEffect(isUp ? 1 : 0.9)
                    } animation: { _ in
                        .easeInOut(duration: 1.1)
                    }

            case .scanning:
                // Holds on the last frame; scan length is not fixed, so the
                // segment has to sit at completion while waiting for a result.
                lottie
                    .playing(.fromFrame(
                        TouchIDAnimation.scanStart,
                        toFrame: TouchIDAnimation.successStart,
                        loopMode: .playOnce
                    ))
                    .animationSpeed(TouchIDAnimation.scanSpeed)

            case .success:
                lottie
                    .playing(.fromFrame(
                        TouchIDAnimation.successStart,
                        toFrame: TouchIDAnimation.end,
                        loopMode: .playOnce
                    ))
                    .animationSpeed(TouchIDAnimation.successSpeed)
        }
    }

    private static let animation: LottieAnimation? = {
        if let animation = LottieAnimation.named(TouchIDAnimation.name) {
            return animation
        }
        print("⚠️ [BiometricLiveActivity] Missing \(TouchIDAnimation.name).json – falling back to SF Symbols")
        return nil
    }()

    private var lottie: LottieView<EmptyView> {
        LottieView(animation: Self.animation)
    }
}
