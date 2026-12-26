//
//  ReplayControlsView.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/26/26.
//

import SwiftUI

/// The controls for a replay
struct ReplayControlsView: View {

    let scene: ReplayScene
    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(format(scene.shownTime))
                Slider(
                    value: .init(get: { scene.shownTime }, set: { scene.seek(to: $0) }), in: scene.game.times
                ) {
                    Text("Position")
                }
                .labelsHidden()
                .controlSize(.mini)
                .tint(.secondary)
                Text(format(scene.game.times.upperBound))
            }
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(.secondary)

            HStack {
                Menu("\(scene.playbackSpeed.formatted())×") {
                    ForEach([0.1, 0.25, 0.5, 1, 2, 5], id: \.self) { speed in
                        Toggle(
                            "\(speed.formatted())×",
                            isOn: .init(
                                get: { scene.playbackSpeed == speed },
                                set: { _ in scene.playbackSpeed = speed }))
                    }
                }
                .fixedSize()
                .font(.system(size: 14))
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

                Button("Previous Click", systemImage: "backward.frame.fill") { scene.skip(forward: false) }
                Button(
                    scene.isPlaying ? "Pause" : "Play",
                    systemImage: scene.isPlaying ? "pause.fill" : "play.fill",
                    action: scene.togglePlaying
                )
                .font(.system(size: 28))
                .frame(width: 50)
                Button("Next Click", systemImage: "forward.frame.fill") { scene.skip(forward: true) }

                Menu {
                    Button("Save…", systemImage: "square.and.arrow.down") {
                        NSApp.sendAction(#selector(AppDelegate.saveReplay(_:)), to: nil, from: nil)
                    }
                    ShareLink(
                        item: scene.game.replay, preview: SharePreview(scene.game.replay.fileName))
                } label: {
                    Label("More", systemImage: "ellipsis")
                        .frame(height: 24)
                        .contentShape(.rect)
                }
                .fixedSize()
                .font(.system(size: 16))
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.system(size: 18))
        }
        .padding(EdgeInsets(top: 24, leading: 16, bottom: 14, trailing: 16))
        .frame(width: 280)
        .overlay(alignment: .topLeading) {
            Button("Close", systemImage: "xmark.circle.fill") {
                NSApp.sendAction(#selector(AppDelegate.closeReplay(_:)), to: nil, from: nil)
            }
            .foregroundStyle(.secondary)
            .padding(6)
            .opacity(isHovering ? 1 : 0)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .labelStyle(.iconOnly)
        .onHover { isHovering = $0 }
    }

    private func format(_ time: TimeInterval) -> String {
        Duration.seconds(max(time, 0)).formatted(
            .time(pattern: .minuteSecond(padMinuteToLength: 2, roundFractionalSeconds: .down)))
    }
}
