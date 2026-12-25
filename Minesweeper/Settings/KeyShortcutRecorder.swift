//
//  KeyShortcutRecorder.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/24/26.
//

import Carbon.HIToolbox
import SwiftUI

/// A button that shows a shortcut and records the next key press as its new shortcut.
struct KeyShortcutRecorder: View {

    let shortcut: KeyShortcut
    @Binding var isRecording: Bool
    let onRecord: (KeyShortcut) -> Void

    @State private var monitor: Any?
    @Environment(\.controlActiveState) private var controlActiveState

    var body: some View {
        Group {
            if isRecording {
                button.buttonStyle(.borderedProminent)
            } else {
                button.buttonStyle(.bordered)
            }
        }
        .onChange(of: isRecording) { _, isRecording in
            if isRecording { startMonitoring() } else { stopMonitoring() }
        }
        .onChange(of: controlActiveState) { _, state in
            // Stop when the window is no longer in front, so keys meant for another window aren't taken
            if state != .key { isRecording = false }
        }
        .onDisappear {
            isRecording = false
            stopMonitoring()
        }
    }

    private var button: some View {
        Button {
            isRecording.toggle()
        } label: {
            Text(verbatim: isRecording ? String(localized: "Press a key…") : shortcut.displayName)
                .frame(minWidth: 72)
        }
        .accessibilityValue(isRecording ? Text("Press a key") : Text(verbatim: shortcut.displayName))
        .accessibilityHint("Records a new shortcut")
    }

    private func startMonitoring() {
        stopMonitoring()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Local monitors are called on the main thread
            let isHandled = MainActor.assumeIsolated { record(event) }
            return isHandled ? nil : event
        }
    }

    private func stopMonitoring() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    /// - Returns: Whether the key press was used, and shouldn't reach the rest of the app
    private func record(_ event: NSEvent) -> Bool {
        guard isRecording else { return false }
        let shortcut = KeyShortcut(event: event)

        if event.keyCode == kVK_Escape && shortcut.modifierFlags.isEmpty {
            isRecording = false
        } else if event.modifierFlags.contains(.command) || !shortcut.isSupported {
            NSSound.beep()
        } else {
            onRecord(shortcut)
            isRecording = false
        }
        return true
    }
}
