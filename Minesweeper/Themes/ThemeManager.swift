//
//  ThemeManager.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/24/25.
//

import Defaults
import Foundation
import NaturalLanguage
import SpriteKit

@MainActor @Observable
class ThemeManager {

    static let shared = ThemeManager()

    var current: Theme
    var themes: [Theme]

    let defaultThemes: [Theme] = [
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

    let themesURL: URL = {
        let appSupportURL = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        ).first!
        return appSupportURL.appendingPathComponent("Minesweeper Desktop/Themes")
    }()

    private init() {
        current = defaultThemes.first!
        themes = defaultThemes
    }

    func setCurrent(with name: String) {
        current = theme(with: name)
    }

    @discardableResult
    func addTheme(fileName: String) throws -> Theme {
        let themePath = themesURL.appendingPathComponent(fileName)

        let name = themePath.deletingPathExtension().lastPathComponent
        let image = NSImage(contentsOf: themePath)!
        image.size = NSSize(width: 144, height: 122)  // Account for different DPIs

        let theme = Theme(
            name: toTheme(name: name),
            fileName: fileName,
            isFavorite: Defaults[.Themes.favorites].contains(name),
            spriteSheet: image
        )
        themes.append(theme)
        return theme
    }

    func loadSavedThemes() throws {
        let themes = try FileManager.default.contentsOfDirectory(atPath: themesURL.path)

        for theme in themes {
            if theme == ".DS_Store" { continue }
            let themePath = themesURL.appendingPathComponent(theme)

            let name = toTheme(name: themePath.deletingPathExtension().lastPathComponent)
            let fileName = themePath.lastPathComponent

            guard let image = NSImage(contentsOf: themePath) else {
                throw NSError(
                    domain: "Invalid Theme", code: 0,
                    userInfo: [
                        NSLocalizedDescriptionKey: "Failed to load theme from file: \(theme)"
                    ])
            }
            image.size = NSSize(width: 144, height: 122)  // Account for different DPIs

            let theme = Theme(
                name: name,
                fileName: fileName,
                isFavorite: Defaults[.Themes.favorites].contains(name),
                spriteSheet: image
            )
            self.themes.append(theme)
        }
        NotificationCenter.default.post(name: .updateFavorites, object: nil)
    }

    /// Copies the sprite sheet at `url` into the themes folder and adds it as a custom theme.
    /// - Parameter url: The sprite sheet image to import
    /// - Returns: The new theme
    @discardableResult
    func importTheme(from url: URL) throws -> Theme {
        let destination = themesURL.appendingPathComponent(url.lastPathComponent)
        let name = toTheme(name: url.deletingPathExtension().lastPathComponent)

        let isDuplicate =
            FileManager.default.fileExists(atPath: destination.path) || themes.contains { $0.name == name }
        if isDuplicate {
            throw NSError.duplicateThemeError(named: name)
        }
        guard NSImage(contentsOf: url) != nil else {
            throw NSError.invalidThemeError()
        }

        try FileManager.default.copyItem(at: url, to: destination)
        return try addTheme(fileName: destination.lastPathComponent)
    }

    /// Deletes a custom theme's sprite sheet, and removes the theme from the themes and favorites.
    /// - Parameter theme: The custom theme to remove
    func removeTheme(_ theme: Theme) throws {
        precondition(!theme.isDefault, "Built-in themes can't be removed")

        try FileManager.default.removeItem(at: themesURL.appendingPathComponent(theme.fileName))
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
        return themes.first(where: { $0.name == name }) ?? themes.first!
    }

    func toTheme(name: String) -> String {
        let spaced = name.components(separatedBy: "_").joined(separator: " ")

        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = spaced
        let options: NLTagger.Options = [.omitPunctuation, .omitWhitespace]

        var ret = [String]()

        tagger.enumerateTags(
            in: spaced.startIndex..<spaced.endIndex, unit: .word, scheme: .lexicalClass, options: options
        ) { tag, tokenRange in
            if let tag {
                if tag == .preposition {
                    ret.append("\(spaced[tokenRange])")
                } else {
                    ret.append("\(spaced[tokenRange])".capitalized)
                }
            }
            return true
        }
        return ret.joined(separator: " ")
    }
}
