//
//  KeyBindings.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 7/20/25.
//

import AppKit
import Carbon.HIToolbox
import Defaults

/// A game action that can be performed from the keyboard.
enum KeyAction: String, CaseIterable, Identifiable {
    case reveal
    case flag
    case chord
    case moveUp
    case moveDown
    case moveLeft
    case moveRight

    var id: Self { self }

    /// The actions performed on the selected tile, or the tile under the pointer.
    static let tileActions: [KeyAction] = [.reveal, .flag, .chord]

    /// The actions that move the selection.
    static let movementActions: [KeyAction] = [.moveUp, .moveDown, .moveLeft, .moveRight]

    var title: LocalizedStringResource {
        switch self {
        case .reveal: "Reveal tile"
        case .flag: "Flag tile"
        case .chord: "Chord"
        case .moveUp: "Move up"
        case .moveDown: "Move down"
        case .moveLeft: "Move left"
        case .moveRight: "Move right"
        }
    }

    var defaultShortcut: KeyShortcut {
        let keyCode =
            switch self {
            case .reveal: kVK_Space
            case .flag: kVK_ANSI_F
            case .chord: kVK_ANSI_C
            case .moveUp: kVK_UpArrow
            case .moveDown: kVK_DownArrow
            case .moveLeft: kVK_LeftArrow
            case .moveRight: kVK_RightArrow
            }
        return KeyShortcut(keyCode: keyCode)
    }
}

/// The shortcut chosen for each key action.
struct KeyBindings: Codable, Defaults.Serializable {

    private var shortcuts: [String: KeyShortcut] = [:]

    subscript(action: KeyAction) -> KeyShortcut {
        get { shortcuts[action.rawValue] ?? action.defaultShortcut }
        set { shortcuts[action.rawValue] = newValue == action.defaultShortcut ? nil : newValue }
    }

    /// Whether every action uses its default shortcut.
    var isDefault: Bool { shortcuts.isEmpty }

    /// The action a key press performs. None does with ⌘ held, as shortcuts can't use it.
    func action(for event: NSEvent) -> KeyAction? {
        guard !event.modifierFlags.contains(.command) else { return nil }
        let shortcut = KeyShortcut(event: event)
        return KeyAction.allCases.first { self[$0] == shortcut }
    }

    /// The other actions that use the same shortcut as `action`.
    func conflicts(with action: KeyAction) -> [KeyAction] {
        KeyAction.allCases.filter { $0 != action && self[$0] == self[action] }
    }
}
