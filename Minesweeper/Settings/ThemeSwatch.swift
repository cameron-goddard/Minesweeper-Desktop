//
//  ThemeSwatch.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/22/26.
//

import SpriteKit
import SwiftUI

/// A small patch of a theme's tiles, as in a game in progress, used as the theme's thumbnail.
struct ThemeSwatch: View {

    let theme: Theme

    /// The tiles to show, row by row from the top.
    private static let layout: [[KeyPath<Theme.Tiles, SKTexture>]] = [
        [\.covered, \.covered, \.flagged, \.covered, \.covered],
        [\.one, \.two, \.two, \.covered, \.covered],
        [\.empty, \.empty, \.one, \.three, \.covered],
        [\.empty, \.empty, \.one, \.flagged, \.covered],
    ]

    /// The swatch's size, at one point per pixel of the theme's 16-pixel tiles.
    static let size = CGSize(width: layout[0].count * 16, height: layout.count * 16)

    var body: some View {
        let spriteSheet = theme.spriteSheet.cgImage(forProposedRect: nil, context: nil, hints: nil)

        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            ForEach(Self.layout.indices, id: \.self) { row in
                GridRow {
                    ForEach(Self.layout[row].indices, id: \.self) { column in
                        let texture = theme.tiles[keyPath: Self.layout[row][column]]

                        Group {
                            if let tile = spriteSheet.flatMap({ Self.crop($0, to: texture) }) {
                                Image(decorative: tile, scale: 1)
                                    .resizable()
                                    .interpolation(.none)
                            } else {
                                Color.clear
                            }
                        }
                        .frame(width: 16, height: 16)
                    }
                }
            }
        }
    }

    /// The part of `spriteSheet` that `texture` shows.
    ///
    /// Cropped from the image rather than taken from `SKTexture.cgImage()`, which renders on the GPU and
    /// stalls the main thread when called for each tile.
    private static func crop(_ spriteSheet: CGImage, to texture: SKTexture) -> CGImage? {
        let width = CGFloat(spriteSheet.width)
        let height = CGFloat(spriteSheet.height)
        let rect = texture.textureRect()

        return spriteSheet.cropping(
            to: CGRect(
                x: rect.minX * width,
                y: (1 - rect.maxY) * height,
                width: rect.width * width,
                height: rect.height * height
            ).integral)
    }
}
