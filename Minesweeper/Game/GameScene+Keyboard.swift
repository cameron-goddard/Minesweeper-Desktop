//
//  GameScene+Keyboard.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/24/26.
//

import Defaults
import SpriteKit

extension GameScene {

    override func keyDown(with event: NSEvent) {
        guard !isThemePreview, let action = Defaults[.Keyboard.bindings].action(for: event) else {
            super.keyDown(with: event)
            return
        }

        guard !gameState.isFinished, mousePress == .none else { return }

        switch action {
        case .moveUp: moveHighlight(rows: -1, columns: 0)
        case .moveDown: moveHighlight(rows: 1, columns: 0)
        case .moveLeft: moveHighlight(rows: 0, columns: -1)
        case .moveRight: moveHighlight(rows: 0, columns: 1)
        case .reveal:
            if let (tile, location) = targetTile(for: event) {
                record(.leftDown, .leftUp, at: location, time: event.timestamp)
                revealTile(r: tile.r, c: tile.c, isChord: false, at: event.timestamp)
            }
        case .flag:
            if let (tile, location) = targetTile(for: event), canFlag(tile) {
                record(.rightDown, .rightUp, at: location, time: event.timestamp)
                toggleFlag(r: tile.r, c: tile.c)
            }
        case .chord:
            // Only a revealed number can be chorded
            if let (tile, location) = targetTile(for: event), enableChords, tile.state == .uncovered {
                record(.middleDown, .middleUp, at: location, time: event.timestamp)
                revealTile(r: tile.r, c: tile.c, isChord: true, at: event.timestamp)
            }
        }
    }

    /// The highlighted tile and its center, or the tile under the pointer and where it points.
    private func targetTile(for event: NSEvent) -> (tile: Tile, location: CGPoint)? {
        guard !event.isARepeat, let view, let window = view.window else { return nil }

        if let (r, c) = highlight, let tile = board.tileAt(r: r, c: c) {
            return (tile, CGPoint(x: tile.node.frame.midX, y: tile.node.frame.midY))
        }

        // Key events don't say where the pointer is
        let pointer = view.convert(window.mouseLocationOutsideOfEventStream, from: nil)
        let location = convertPoint(fromView: pointer)
        return tile(at: location).map { ($0, location) }
    }

    /// Moves the highlight by the given number of tiles, stopping at the board's edges.
    private func moveHighlight(rows rowOffset: Int, columns columnOffset: Int) {
        guard let (r, c) = highlight else {
            highlight = lastHighlightedPosition ?? (rows / 2, cols / 2)
            return
        }
        highlight = (min(max(r + rowOffset, 0), rows - 1), min(max(c + columnOffset, 0), cols - 1))
    }
}
