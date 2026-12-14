/*
 * SPANDIX (derived from Atoll / DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 * Copyright (C) 2026 Balavardhan Thota
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 */

import AppKit
import SwiftUI

private struct CallContactAvatarView: View {
    let call: CallInfo
    let size: CGFloat

    var body: some View {
        if let data = call.contactThumbnailData,
           let nsImage = NSImage(data: data) {
            Image(nsImage: nsImage)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.2), lineWidth: 0.75)
                )
        } else {
            ZStack {
                Circle()
                    .fill((call.isIncoming ? Color.green : SpandixBrand.Colors.electricBlue).opacity(0.22))
                    .frame(width: size, height: size)
                Image(systemName: call.isIncoming ? "phone.arrow.down.left.fill" : "phone.fill")
                    .font(.system(size: max(10, size * 0.48), weight: .semibold))
                    .foregroundStyle(call.isIncoming ? Color.green : SpandixBrand.Colors.electricBlue)
            }
        }
    }
}

struct CallClosedLiveActivityView: View {
    let call: CallInfo
    let closedNotchWidth: CGFloat
    let closedHeight: CGFloat
    let isHovering: Bool
    let onAnswer: () -> Void
    let onHangUp: () -> Void
    var onToggleMute: () -> Void = {}
    var onToggleVideo: () -> Void = {}
    var onKeypad: () -> Void = {}
    var onMore: () -> Void = {}

    private var pillControlSize: CGFloat {
        max(22, min(26, closedHeight - 4))
    }

    var body: some View {
        let horizontalHeight = max(28, closedHeight + (isHovering ? 6 : 0))
        let leadingWidth = max(138, closedNotchWidth * 0.92)
        let trailingTimerAllowance: CGFloat = call.connectedAt != nil ? 46 : 0
        let activeButtonCount: CGFloat = {
            if call.isIncoming {
                return (call.canHangUp ? 1 : 0) + (call.canAnswer ? 1 : 0)
            }
            var count: CGFloat = call.canHangUp ? 1 : 0
            if call.canSwitchToVideo { count += 1 }
            if call.canMute { count += 1 }
            if call.canOpenMore || call.canOpenKeypad { count += 1 }
            return max(1, count)
        }()
        let trailingWidth = (activeButtonCount * pillControlSize) + max(0, activeButtonCount - 1) * 5 + 8 + trailingTimerAllowance

        HStack(spacing: 8) {
            HStack(spacing: 6) {
                CallContactAvatarView(call: call, size: max(20, pillControlSize - 2))

                VStack(alignment: .leading, spacing: 0) {
                    Text(call.callerName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if let number = call.phoneNumber, !number.isEmpty, number != call.callerName {
                        Text(number)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.72))
                            .lineLimit(1)
                    } else {
                        Text(call.stateLabel)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.68))
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: leadingWidth, alignment: .leading)

            Rectangle()
                .fill(.clear)
                .frame(width: max(40, closedNotchWidth - 16), height: horizontalHeight)

            HStack(spacing: 5) {
                if let connectedAt = call.connectedAt {
                    CallTalkTimerText(connectedAt: connectedAt)
                }

                if call.isIncoming {
                    if call.canHangUp {
                        CallPillCircleButton(
                            systemName: "phone.down.fill",
                            background: Color.red,
                            foreground: .white,
                            size: pillControlSize,
                            helpText: "Hang Up",
                            accessibility: "Hang Up Call",
                            action: onHangUp
                        )
                    }
                    if call.canAnswer {
                        CallPillCircleButton(
                            systemName: "phone.fill",
                            background: Color.green,
                            foreground: .white,
                            size: pillControlSize,
                            helpText: "Lift / Answer",
                            accessibility: "Answer Call",
                            action: onAnswer
                        )
                    }
                } else {
                    if call.canSwitchToVideo {
                        CallPillCircleButton(
                            systemName: "video.fill",
                            background: Color.white.opacity(0.18),
                            foreground: .white,
                            size: pillControlSize,
                            helpText: "FaceTime Video",
                            accessibility: "Switch to FaceTime Video",
                            action: onToggleVideo
                        )
                    }
                    if call.canMute {
                        CallPillCircleButton(
                            systemName: call.isMuted ? "mic.slash.fill" : "mic.fill",
                            background: call.isMuted ? Color.orange.opacity(0.92) : Color.white.opacity(0.18),
                            foreground: .white,
                            size: pillControlSize,
                            helpText: call.isMuted ? "Unmute" : "Mute",
                            accessibility: call.isMuted ? "Unmute Call" : "Mute Call",
                            action: onToggleMute
                        )
                    }
                    if call.canOpenMore || call.canOpenKeypad {
                        CallPillCircleButton(
                            systemName: "ellipsis",
                            background: Color.white.opacity(0.18),
                            foreground: .white,
                            size: pillControlSize,
                            helpText: "More Call Options",
                            accessibility: "More Call Options",
                            action: call.canOpenMore ? onMore : onKeypad
                        )
                    }
                    if call.canHangUp {
                        CallPillCircleButton(
                            systemName: "phone.down.fill",
                            background: Color.red,
                            foreground: .white,
                            size: pillControlSize,
                            helpText: "Hang Up",
                            accessibility: "Hang Up Call",
                            action: onHangUp
                        )
                    }
                }
            }
            .frame(minWidth: trailingWidth, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .frame(height: horizontalHeight, alignment: .center)
    }
}

private struct CallPillCircleButton: View {
    let systemName: String
    let background: Color
    let foreground: Color
    let size: CGFloat
    let helpText: String
    let accessibility: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: max(10, size * 0.44), weight: .bold))
                .foregroundStyle(foreground)
                .frame(width: size, height: size)
                .background(background)
                .clipShape(Circle())
        }
        .buttonStyle(PlainButtonStyle())
        .help(helpText)
        .accessibilityLabel(accessibility)
    }
}

private struct CallTalkTimerText: View {
    let connectedAt: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let elapsed = max(0, context.date.timeIntervalSince(connectedAt))
            Text(CallMonitorParser.formatTalkDuration(elapsed))
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.green)
                .lineLimit(1)
        }
    }
}

struct CallExpandedBannerView: View {
    let call: CallInfo
    let onAnswer: () -> Void
    let onHangUp: () -> Void
    var onToggleMute: () -> Void = {}
    var onToggleVideo: () -> Void = {}
    var onKeypad: () -> Void = {}
    var onMore: () -> Void = {}

    var body: some View {
        HStack(spacing: 12) {
            CallContactAvatarView(call: call, size: 42)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(call.callerName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                        .help("Processed locally on your Mac only")
                }
                HStack(spacing: 6) {
                    Text(call.formattedSubtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                    if let connectedAt = call.connectedAt {
                        Text("·")
                            .foregroundStyle(.white.opacity(0.45))
                        CallTalkTimerText(connectedAt: connectedAt)
                    }
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 7) {
                if call.isIncoming {
                    if call.canHangUp {
                        Button(action: onHangUp) {
                            Label("Hang Up", systemImage: "phone.down.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.red)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                    }

                    if call.canAnswer {
                        Button(action: onAnswer) {
                            Label("Lift", systemImage: "phone.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.green)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                } else {
                    if call.canSwitchToVideo {
                        CallPillCircleButton(
                            systemName: "video.fill",
                            background: Color.white.opacity(0.16),
                            foreground: .white,
                            size: 30,
                            helpText: "FaceTime Video",
                            accessibility: "Switch to FaceTime Video",
                            action: onToggleVideo
                        )
                    }
                    if call.canMute {
                        CallPillCircleButton(
                            systemName: call.isMuted ? "mic.slash.fill" : "mic.fill",
                            background: call.isMuted ? Color.orange.opacity(0.92) : Color.white.opacity(0.16),
                            foreground: .white,
                            size: 30,
                            helpText: call.isMuted ? "Unmute" : "Mute",
                            accessibility: call.isMuted ? "Unmute Call" : "Mute Call",
                            action: onToggleMute
                        )
                    }
                    if call.canOpenKeypad {
                        CallPillCircleButton(
                            systemName: "circle.grid.3x3.fill",
                            background: Color.white.opacity(0.16),
                            foreground: .white,
                            size: 30,
                            helpText: "Keypad",
                            accessibility: "Call Keypad",
                            action: onKeypad
                        )
                    }
                    if call.canOpenMore {
                        CallPillCircleButton(
                            systemName: "ellipsis",
                            background: Color.white.opacity(0.16),
                            foreground: .white,
                            size: 30,
                            helpText: "More Options",
                            accessibility: "More Call Options",
                            action: onMore
                        )
                    }
                    if call.canHangUp {
                        Button(action: onHangUp) {
                            Label("Hang Up", systemImage: "phone.down.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.red)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
