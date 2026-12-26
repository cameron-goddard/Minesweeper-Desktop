//
//  KeyBindingsSettingsView.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/21/26.
//

import Defaults
import SwiftUI

struct KeyBindingsSettingsView: View {

    @Default(.Keyboard.bindings) private var bindings
    @Default(.Gameplay.flags) private var flags
    @Default(.Gameplay.chording) private var chording

    /// The action whose shortcut is being recorded, if any
    @State private var recordingAction: KeyAction?

    var body: some View {
        Form {
            Section("Actions") {
                ForEach(KeyAction.tileActions) { row(for: $0) }
            }

            Section("Movement") {
                ForEach(KeyAction.movementActions) { row(for: $0) }
            }

            Section {
            } footer: {
                HStack {
                    Spacer()
                    Button("Restore Defaults") {
                        recordingAction = nil
                        _bindings.reset()
                    }
                    .disabled(bindings.isDefault)
                    .padding(.trailing, -10)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func row(for action: KeyAction) -> some View {
        LabeledContent {
            HStack(spacing: 6) {
                conflictWarning(for: action)

                KeyShortcutRecorder(
                    shortcut: bindings[action], isRecording: isRecording(action),
                    onRecord: { bindings[action] = $0 }
                )
                .accessibilityLabel(Text(action.title))
            }
            .padding(.trailing, -4)
        } label: {
            Text(action.title)
        }
        .disabled((action == .flag && !flags) || (action == .chord && !(flags && chording)))
    }

    @ViewBuilder private func conflictWarning(for action: KeyAction) -> some View {
        let conflicts = bindings.conflicts(with: action)

        if !conflicts.isEmpty {
            let others = conflicts.map { String(localized: $0.title) }.formatted(.list(type: .and))
            let message = String(localized: "Also used by \(others)")

            Image(systemName: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.multicolor)
                .help(message)
                .accessibilityLabel(Text(verbatim: message))
        }
    }

    private func isRecording(_ action: KeyAction) -> Binding<Bool> {
        Binding {
            recordingAction == action
        } set: {
            recordingAction = $0 ? action : nil
        }
    }
}
