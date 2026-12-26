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
        case .moveUp: moveSelection(rows: -1, columns: 0)
        case .moveDown: moveSelection(rows: 1, columns: 0)
        case .moveLeft: moveSelection(rows: 0, columns: -1)
        case .moveRight: moveSelection(rows: 0, columns: 1)
        case .reveal:
            if let (tile, location) = targetTile(for: event) {
                record(.leftDown, .leftUp, at: location, time: event.timestamp)
                revealTile(r: tile.r, c: tile.c, isChord: false, at: event.timestamp)
            }
        case .flag:
            if let (tile, location) = targetTile(for: event) {
                record(.rightDown, .rightUp, at: location, time: event.timestamp)
                toggleFlag(r: tile.r, c: tile.c)
            }
        case .chord:
            // Only a revealed number can be chorded
            if let (tile, location) = targetTile(for: event), Defaults[.Gameplay.chording],
                tile.state == .Uncovered
            {
                record(.middleDown, .middleUp, at: location, time: event.timestamp)
                revealTile(r: tile.r, c: tile.c, isChord: true, at: event.timestamp)
            }
        }
    }

    /// The keyboard-selected tile and its center, or the tile under the pointer and where it points.
    private func targetTile(for event: NSEvent) -> (tile: Tile, location: CGPoint)? {
        guard !event.isARepeat, let view, let window = view.window else { return nil }

        if case .at(let r, let c) = selection, let tile = board.tileAt(r: r, c: c) {
            return (tile, CGPoint(x: tile.node.frame.midX, y: tile.node.frame.midY))
        }

        // Key events don't say where the pointer is
        let pointer = view.convert(window.mouseLocationOutsideOfEventStream, from: nil)
        let location = convertPoint(fromView: pointer)
        return tile(at: location).map { ($0, location) }
    }

    /// Moves the selection by the given number of tiles, stopping at the board's edges.
    private func moveSelection(rows rowOffset: Int, columns columnOffset: Int) {
        switch selection {
        case .none:
            let position = lastSelectedPosition ?? (r: rows / 2, c: cols / 2)
            selection = .at(r: position.r, c: position.c)
        case .at(let r, let c):
            selection = .at(
                r: min(max(r + rowOffset, 0), rows - 1),
                c: min(max(c + columnOffset, 0), cols - 1))
        }
    }
}
