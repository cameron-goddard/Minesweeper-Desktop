//
//  Tile.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import SpriteKit

@MainActor
final class Tile {

    enum State {
        case covered
        case uncovered
        case flagged
        case question
    }

    enum Value: Int {
        case empty
        case one
        case two
        case three
        case four
        case five
        case six
        case seven
        case eight
        case mine
        case mineRed
        case mineWrong
    }

    let node = SKSpriteNode()
    let r: Int
    let c: Int

    private(set) var state = State.covered
    var value = Value.empty

    var isNumber: Bool {
        (Value.one.rawValue...Value.eight.rawValue).contains(value.rawValue)
    }

    init(r: Int, c: Int) {
        self.r = r
        self.c = c
        node.anchorPoint = CGPoint(x: 0, y: 1)
        node.name = "\(r),\(c)"
        updateTexture()
    }

    func setState(_ state: State) {
        self.state = state
        updateTexture()
    }

    /// Draws the tile as pressed, if applicable
    func press() {
        switch state {
        case .covered: node.texture = ThemeManager.shared.current.tiles.pressed
        case .question: node.texture = ThemeManager.shared.current.tiles.questionPressed
        case .flagged, .uncovered: break
        }
    }

    /// Draws the tile as it is when it isn't pressed
    func updateTexture(theme: Theme = ThemeManager.shared.current) {
        node.texture =
            switch state {
            case .uncovered: texture(for: value, in: theme.tiles)
            case .covered: theme.tiles.covered
            case .flagged: theme.tiles.flagged
            case .question: theme.tiles.question
            }
    }

    private func texture(for value: Value, in textures: Theme.Tiles) -> SKTexture {
        switch value {
        case .empty: textures.empty
        case .one: textures.one
        case .two: textures.two
        case .three: textures.three
        case .four: textures.four
        case .five: textures.five
        case .six: textures.six
        case .seven: textures.seven
        case .eight: textures.eight
        case .mine: textures.mine
        case .mineRed: textures.mineRed
        case .mineWrong: textures.mineWrong
        }
    }
}

extension Tile: Equatable {
    nonisolated static func == (lhs: Tile, rhs: Tile) -> Bool {
        lhs.r == rhs.r && lhs.c == rhs.c
    }
}

extension Tile: CustomStringConvertible {
    nonisolated var description: String { "[\(r), \(c)]" }
}
