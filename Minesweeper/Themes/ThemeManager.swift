//
//  ThemeManager.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/24/25.
//

import Defaults
import NaturalLanguage
import SpriteKit

@MainActor @Observable
final class ThemeManager {

    static let shared = ThemeManager()

    private(set) var current: Theme
    private(set) var themes: [Theme]

    private let defaultThemes: [Theme] = [
        Theme(
            name: "Classic",
            desc: "The original Minesweeper theme",
            isDefault: true,
            isFavorite: Defaults[.Themes.favorites].contains("Classic"),
            spriteSheet: NSImage(resource: .classic)
        ),
        Theme(
            name: "Classic 95",
            desc: "The default theme from Windows 95",
            isDefault: true,
            isFavorite: Defaults[.Themes.favorites].contains("Classic 95"),
            spriteSheet: NSImage(resource: .classic95)
        ),
        Theme(
            name: "Classic Dark",
            desc: "A dark twist on the original theme",
            isDefault: true,
            isFavorite: Defaults[.Themes.favorites].contains("Classic Dark"),
            spriteSheet: NSImage(resource: .classicDark)
        ),
    ]

    private let folder = URL.applicationSupportDirectory.appending(path: "Minesweeper Desktop/Themes")

    private init() {
        current = defaultThemes[0]
        themes = defaultThemes

        // Add all themes from the Themes folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for fileName in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] {
            _ = try? addTheme(fileName: fileName)
        }
    }

    func setCurrent(with name: String) {
        current = theme(with: name)
    }

    private func addTheme(fileName: String) throws -> Theme {
        let url = folder.appending(path: fileName)
        guard let image = NSImage(contentsOf: url) else { throw FileError.invalidTheme }
        image.size = NSSize(width: 144, height: 122)  // Account for different DPIs

        let name = themeName(for: url)
        let theme = Theme(
            name: name,
            fileName: fileName,
            isFavorite: Defaults[.Themes.favorites].contains(name),
            spriteSheet: image
        )
        themes.append(theme)
        return theme
    }

    /// Copies the sprite sheet at `url` into the themes folder and adds it as a custom theme.
    /// - Parameter url: The sprite sheet image to import
    /// - Returns: The new theme
    func importTheme(from url: URL) throws -> Theme {
        let destination = folder.appending(path: url.lastPathComponent)
        let name = themeName(for: url)

        let isDuplicate =
            FileManager.default.fileExists(atPath: destination.path) || themes.contains { $0.name == name }
        if isDuplicate {
            throw FileError.duplicateTheme(name: name)
        }
        guard NSImage(contentsOf: url) != nil else {
            throw FileError.invalidTheme
        }

        try FileManager.default.copyItem(at: url, to: destination)
        return try addTheme(fileName: destination.lastPathComponent)
    }

    /// Deletes a custom theme's sprite sheet, and removes the theme from the themes and favorites.
    /// - Parameter theme: The custom theme to remove
    func removeTheme(_ theme: Theme) throws {
        precondition(!theme.isDefault, "Built-in themes can't be removed")

        try FileManager.default.removeItem(at: folder.appending(path: theme.fileName))
        themes.removeAll { $0 == theme }
        setFavorite(false, for: theme)
    }

    /// Adds a theme to, or removes it from, the favorites listed in the toolbar's Themes menu.
    /// - Parameters:
    ///   - isFavorite: Whether the theme should be a favorite
    ///   - theme: The theme to change
    func setFavorite(_ isFavorite: Bool, for theme: Theme) {
        theme.isFavorite = isFavorite
        Defaults[.Themes.favorites].removeAll { $0 == theme.name }
        if isFavorite {
            Defaults[.Themes.favorites].append(theme.name)
        }
        NotificationCenter.default.post(name: .updateFavorites, object: nil)
    }

    func theme(with name: String) -> Theme {
        themes.first { $0.name == name } ?? defaultThemes[0]
    }

    /// Prettifies a file name for a theme
    private func themeName(for url: URL) -> String {
        let spaced = url.deletingPathExtension().lastPathComponent.replacing("_", with: " ")

        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = spaced
        let options: NLTagger.Options = [.omitPunctuation, .omitWhitespace]

        var words: [String] = []

        tagger.enumerateTags(
            in: spaced.startIndex..<spaced.endIndex, unit: .word, scheme: .lexicalClass, options: options
        ) { tag, tokenRange in
            if let tag {
                let word = String(spaced[tokenRange])
                words.append(tag == .preposition ? word : word.capitalized)
            }
            return true
        }
        return words.joined(separator: " ")
    }
}
