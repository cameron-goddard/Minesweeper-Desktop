//
//  KeyShortcut.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/24/26.
//

import AppKit
import Carbon.HIToolbox
import Defaults

/// A key that performs a game action.
struct KeyShortcut: Hashable, Codable, Defaults.Serializable {

    /// The modifiers a shortcut can use
    private static let allowedModifiers: NSEvent.ModifierFlags = [.control, .option, .shift]

    /// The raw keycode
    let keyCode: UInt16

    /// The raw value of the modifiers, a subset of `allowedModifiers`
    private let modifiers: UInt

    var modifierFlags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers) }

    init(keyCode: Int, modifierFlags: NSEvent.ModifierFlags = []) {
        self.keyCode = UInt16(keyCode)
        self.modifiers = modifierFlags.intersection(Self.allowedModifiers).rawValue
    }

    /// The shortcut a key press matches. Modifiers other than ⌃, ⌥ and ⇧ are ignored.
    init(event: NSEvent) {
        self.init(keyCode: Int(event.keyCode), modifierFlags: event.modifierFlags)
    }
}

extension KeyShortcut {

    /// The shortcut as menus show it
    @MainActor var displayName: String {
        let modifiers = Self.modifierSymbols.filter { modifierFlags.contains($0.flag) }.map(\.symbol)
        return modifiers.joined() + (keyName ?? "Key \(keyCode)")
    }

    /// Whether the key can be used in a shortcut
    @MainActor var isSupported: Bool { keyName != nil }

    /// In the order macOS shows them: ⌃⌥⇧
    private static let modifierSymbols: [(flag: NSEvent.ModifierFlags, symbol: String)] = [
        (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"),
    ]

    /// The keys that type no visible character but can still be used
    private static let specialKeyNames: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
    ]

    @MainActor private var keyName: String? {
        Self.specialKeyNames[Int(keyCode)] ?? Self.character(for: keyCode)
    }

    /// The character the key types on the current keyboard layout, ignoring modifiers.
    @MainActor private static func character(for keyCode: UInt16) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            let layoutData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }

        let data = Unmanaged<CFData>.fromOpaque(layoutData).takeUnretainedValue() as Data
        var deadKeyState: UInt32 = 0
        var characters = [UniChar](repeating: 0, count: 4)
        var length = 0

        let status = data.withUnsafeBytes { buffer in
            UCKeyTranslate(
                buffer.assumingMemoryBound(to: UCKeyboardLayout.self).baseAddress, keyCode,
                UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeyState, characters.count, &length,
                &characters)
        }
        guard status == noErr, length > 0 else { return nil }

        // Keys without a visible character, such as F1 or Home, translate to control characters
        let character = String(utf16CodeUnits: characters, count: length)
        let invisible = CharacterSet.controlCharacters.union(.whitespacesAndNewlines)
        guard !character.unicodeScalars.contains(where: invisible.contains) else { return nil }
        return character.uppercased()
    }
}
