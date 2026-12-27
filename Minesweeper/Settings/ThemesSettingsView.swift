//
//  ThemesSettingsView.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/21/26.
//

import Defaults
import SpriteKit
import SwiftUI

struct ThemesSettingsView: View {

    private static let thumbnailWidth: CGFloat = 86

    @Default(.Themes.favorites) private var favorites
    @Environment(\.openURL) private var openURL

    @State private var previewScene = GameScene.themePreview()
    @State private var isImporting = false
    @State private var hoveredTheme: Theme?
    @State private var themePendingDeletion: Theme?
    @State private var failure: Failure?

    var body: some View {
        let manager = ThemeManager.shared
        let current = manager.current

        VStack(spacing: 0) {
            header(for: current)
                .padding(20)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    section("Default", themes: manager.themes.filter(\.isDefault), current: current)
                    section(
                        "Custom", themes: manager.themes.filter { !$0.isDefault }, current: current,
                        allowsAdding: true)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onChange(of: current, initial: true) { _, theme in
            previewScene.updateTextures(to: theme)
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.png, .jpeg, .bmp]) { result in
            importTheme(from: result)
        }
        .confirmationDialog(
            Text("Delete “\(themePendingDeletion?.name ?? "")”?"),
            isPresented: isPresenting($themePendingDeletion), titleVisibility: .visible,
            presenting: themePendingDeletion
        ) { theme in
            Button("Delete", role: .destructive) {
                delete(theme)
            }
        } message: { _ in
            Text("The sprite sheet will be deleted. This can’t be undone.")
        }
        .alert(Text(failure?.title ?? ""), isPresented: isPresenting($failure), presenting: failure) { _ in
        } message: { failure in
            Text(failure.error.localizedDescription)
        }
    }

    /// The preview of `theme` beside its details and a button for finding more themes.
    private func header(for theme: Theme) -> some View {
        HStack(alignment: .top, spacing: 16) {
            SpriteView(scene: previewScene)
                .frame(width: previewScene.size.width, height: previewScene.size.height)
                .shadow(color: .black.opacity(0.10), radius: 3, y: 1)

            VStack(alignment: .trailing, spacing: 12) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.name)
                        Text(theme.desc)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    favoriteButton(for: theme)
                }
                .padding(10)
                .background(.quinary, in: .rect(cornerRadius: 10))

                Spacer()

                Button("Get Themes…") {
                    openURL(URL(string: "https://mzrg.com/mines/msx/index.html")!)
                }
                .help("Find more themes online")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// A headed grid of thumbnails for `themes`, ringing the one that's `current`, and ending with a card
    /// for adding a theme if `allowsAdding`.
    private func section(
        _ title: LocalizedStringKey, themes: [Theme], current: Theme, allowsAdding: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .fontWeight(.medium)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: Self.thumbnailWidth), spacing: 12, alignment: .top)],
                alignment: .leading, spacing: 12
            ) {
                ForEach(themes, id: \.self) { theme in
                    thumbnail(for: theme, isSelected: theme == current)
                }

                if allowsAdding {
                    addThemeCard
                }
            }
        }
    }

    /// A button showing `theme`'s swatch and name
    private func thumbnail(for theme: Theme, isSelected: Bool) -> some View {
        Button {
            NotificationCenter.default.post(name: .setTheme, object: theme.name)
        } label: {
            VStack(spacing: 4) {
                ThemeSwatch(theme: theme)
                    .clipShape(.rect(cornerRadius: 3))
                    .padding(3)
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color.accentColor, lineWidth: 3)
                            .opacity(isSelected ? 1 : 0)
                    }

                Text(theme.name)
                    .font(.callout)
                    .lineLimit(1)
            }
            .frame(width: Self.thumbnailWidth)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .overlay(alignment: .topLeading) {
            if theme == hoveredTheme, !theme.isDefault {
                deleteButton(for: theme)
                    .offset(x: -5, y: -5)
            }
        }
        .onHover { isHovering in
            if isHovering {
                hoveredTheme = theme
            } else if hoveredTheme == theme {
                hoveredTheme = nil
            }
        }
        .contextMenu {
            if !theme.isDefault {
                Button("Delete Theme", role: .destructive) {
                    themePendingDeletion = theme
                }
            }
        }
    }

    private func deleteButton(for theme: Theme) -> some View {
        Button {
            themePendingDeletion = theme
        } label: {
            Image(systemName: "minus.circle.fill")
                .font(.title2)
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, .gray)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
        }
        .buttonStyle(.plain)
        .help("Delete theme")
        .accessibilityLabel("Delete \(theme.name)")
    }

    private var addThemeCard: some View {
        Button {
            isImporting = true
        } label: {
            VStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(.quaternary)
                    .frame(width: ThemeSwatch.size.width, height: ThemeSwatch.size.height)
                    .overlay {
                        Image(systemName: "plus")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .fontWeight(.medium)
                    }
                    .padding(3)

                Text("Add…")
                    .font(.callout)
                    .lineLimit(1)
            }
            .frame(width: Self.thumbnailWidth)
        }
        .buttonStyle(.plain)
        .help("Add a new theme")
    }

    /// A star that adds `theme` to, or removes it from, the favorites listed in the toolbar's Themes menu.
    private func favoriteButton(for theme: Theme) -> some View {
        let isFavorite = favorites.contains(theme.name)

        return Button {
            ThemeManager.shared.setFavorite(!isFavorite, for: theme)
        } label: {
            Image(systemName: isFavorite ? "star.fill" : "star")
                .foregroundStyle(isFavorite ? .primary : .secondary)
        }
        .buttonStyle(.borderless)
        .help(isFavorite ? "Remove from the toolbar’s Themes menu" : "Add to the toolbar’s Themes menu")
        .accessibilityLabel("Favorite")
        .accessibilityAddTraits(isFavorite ? .isSelected : [])
    }

    /// Imports the sprite sheet the user picked and makes it the current theme.
    private func importTheme(from result: Result<URL, any Error>) {
        do {
            let url = try result.get()
            // The sandbox only lets the app read the file the user picked while it holds this access
            let isAccessing = url.startAccessingSecurityScopedResource()
            defer {
                if isAccessing { url.stopAccessingSecurityScopedResource() }
            }

            let theme = try ThemeManager.shared.importTheme(from: url)
            NotificationCenter.default.post(name: .setTheme, object: theme.name)
        } catch {
            failure = Failure(title: "Couldn’t Add Theme", error: error)
        }
    }

    /// Deletes `theme`, first switching to Classic if it's the current theme.
    private func delete(_ theme: Theme) {
        if theme == ThemeManager.shared.current {
            NotificationCenter.default.post(name: .setTheme, object: "Classic")
        }

        do {
            try ThemeManager.shared.removeTheme(theme)
        } catch {
            failure = Failure(title: "Couldn’t Delete Theme", error: error)
        }
    }

    /// Whether an optional value is set, for presenting it in an alert or dialog
    private func isPresenting<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
        Binding {
            value.wrappedValue != nil
        } set: {
            if !$0 { value.wrappedValue = nil }
        }
    }
}

/// An import or deletion that failed, shown in an alert.
private struct Failure {
    let title: LocalizedStringResource
    let error: any Error
}

extension GameScene {
    /// Creates a non-interactive board for previewing themes.
    fileprivate static func themePreview() -> GameScene {
        GameScene(
            size: CGSize(width: 152, height: 195),
            scale: 1,
            rows: 8,
            cols: 8,
            mines: 10,
            minesLayout: [(0, 0), (0, 1), (2, 0), (1, 5), (0, 4), (5, 5), (5, 7), (7, 6), (5, 1), (7, 1)],
            isThemePreview: true
        )
    }
}
