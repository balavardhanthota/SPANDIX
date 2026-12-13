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

import SwiftUI

struct CallClosedLiveActivityView: View {
    let call: CallInfo
    let closedNotchWidth: CGFloat
    let closedHeight: CGFloat
    let isHovering: Bool
    let onAnswer: () -> Void
    let onHangUp: () -> Void

    private var pillControlSize: CGFloat {
        max(22, min(28, closedHeight - 4))
    }

    var body: some View {
        let horizontalHeight = max(28, closedHeight + (isHovering ? 6 : 0))
        let leadingWidth = max(135, closedNotchWidth * 0.9)
        let trailingTimerAllowance: CGFloat = call.connectedAt != nil ? 52 : 0
        let trailingWidth = (call.canAnswer && call.canHangUp ? (pillControlSize * 2 + 12) : (pillControlSize + 8)) + trailingTimerAllowance

        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: call.isIncoming ? "phone.arrow.down.left.fill" : "phone.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(call.isIncoming ? Color.green : SpandixBrand.Colors.electricBlue)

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

            HStack(spacing: 6) {
                if let connectedAt = call.connectedAt {
                    CallTalkTimerText(connectedAt: connectedAt)
                }

                if call.canHangUp {
                    Button(action: onHangUp) {
                        Image(systemName: "phone.down.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: pillControlSize, height: pillControlSize)
                            .background(Color.red)
                            .clipShape(Circle())
                    }
                    .buttonStyle(PlainButtonStyle())
                    .help("Hang Up")
                    .accessibilityLabel("Hang Up Call")
                }

                if call.canAnswer {
                    Button(action: onAnswer) {
                        Image(systemName: "phone.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: pillControlSize, height: pillControlSize)
                            .background(Color.green)
                            .clipShape(Circle())
                    }
                    .buttonStyle(PlainButtonStyle())
                    .help("Lift / Answer")
                    .accessibilityLabel("Answer Call")
                }
            }
            .frame(minWidth: trailingWidth, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .frame(height: horizontalHeight, alignment: .center)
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

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill((call.isIncoming ? Color.green : SpandixBrand.Colors.electricBlue).opacity(0.2))
                    .frame(width: 42, height: 42)
                Image(systemName: call.isIncoming ? "phone.arrow.down.left.fill" : "phone.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(call.isIncoming ? Color.green : SpandixBrand.Colors.electricBlue)
            }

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

            HStack(spacing: 8) {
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
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
