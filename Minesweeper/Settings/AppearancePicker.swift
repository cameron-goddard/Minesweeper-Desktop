//
//  AppearancePicker.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/22/26.
//

import Defaults
import SwiftUI

/// How the game chooses between its light and dark looks.
///
/// The raw values are what earlier versions saved, so changing one would reset that setting.
enum Appearance: String, CaseIterable, Identifiable, Defaults.Serializable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var id: Self { self }

    /// The name shown under the appearance's thumbnail.
    var title: LocalizedStringResource {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// The appearance the app uses, or `nil` to follow the system's.
    var appKitAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

/// A row of appearance thumbnails to choose from.
struct AppearancePicker: View {

    @Binding var selection: Appearance

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(Appearance.allCases) { appearance in
                option(for: appearance)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
    }

    /// The thumbnail and name for `appearance`, ringed in the accent color when it's selected.
    private func option(for appearance: Appearance) -> some View {
        let isSelected = appearance == selection

        return Button {
            selection = appearance
        } label: {
            VStack(spacing: 4) {
                AppearanceThumbnail(appearance: appearance)
                    .clipShape(.rect(cornerRadius: 5))
                    .overlay {
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(.quaternary, lineWidth: 1)
                    }
                    .padding(3)
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(Color.accentColor, lineWidth: 3)
                            .opacity(isSelected ? 1 : 0)
                    }

                Text(appearance.title)
                    .font(.callout)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A miniature desktop in the colors of an appearance.
struct AppearanceThumbnail: View {

    let appearance: Appearance

    var body: some View {
        switch appearance {
        case .light:
            MiniatureDesktop(isDark: false)
        case .dark:
            MiniatureDesktop(isDark: true)
        case .system:
            MiniatureDesktop(isDark: false)
                .overlay {
                    MiniatureDesktop(isDark: true)
                        .mask {
                            HStack(spacing: 0) {
                                Color.clear
                                Color.black
                            }
                        }
                }
        }
    }
}

private struct MiniatureDesktop: View {

    let isDark: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: isDark
                    ? [Color(red: 0.24, green: 0.2, blue: 0.55), Color(red: 0.08, green: 0.07, blue: 0.27)]
                    : [Color(red: 0.7, green: 0.83, blue: 0.97), Color(red: 0.36, green: 0.56, blue: 0.9)],
                startPoint: .topLeading, endPoint: .bottomTrailing)

            // A menu with its highlighted item
            RoundedRectangle(cornerRadius: 2)
                .fill(isDark ? Color(white: 0.16) : Color(white: 0.97))
                .frame(width: 30, height: 11)
                .overlay {
                    Capsule()
                        .fill(Color.accentColor)
                        .padding(2.5)
                }
                .offset(x: 4, y: 4)

            // A window with its traffic lights
            UnevenRoundedRectangle(topLeadingRadius: 4)
                .fill(isDark ? Color(white: 0.1) : Color(white: 0.95))
                .frame(width: 35, height: 19)
                .overlay(alignment: .topLeading) {
                    HStack(spacing: 2) {
                        ForEach([Color.red, .yellow, .green], id: \.self) { color in
                            Circle()
                                .fill(color.opacity(0.85))
                                .frame(width: 3.5, height: 3.5)
                        }
                    }
                    .padding(3.5)
                }
                .offset(x: 21, y: 17)
        }
        .frame(width: 56, height: 36)
    }
}
