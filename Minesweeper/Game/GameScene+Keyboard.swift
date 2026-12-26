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
            if let (r, c) = selectedTile(for: event) {
                record(.leftDown, .leftUp, r: r, c: c, at: event.timestamp)
                revealTile(r: r, c: c, isChord: false, at: event.timestamp)
            }
        case .flag:
            if let (r, c) = selectedTile(for: event) {
                record(.rightDown, .rightUp, r: r, c: c, at: event.timestamp)
                toggleFlag(r: r, c: c)
            }
        case .chord:
            // Only a revealed number can be chorded
            if let (r, c) = selectedTile(for: event), Defaults[.Gameplay.chording],
                board.tileAt(r: r, c: c)?.state == .Uncovered
            {
                record(.middleDown, .middleUp, r: r, c: c, at: event.timestamp)
                revealTile(r: r, c: c, isChord: true, at: event.timestamp)
            }
        }
    }

    /// The selected tile, unless the key is repeating.
    private func selectedTile(for event: NSEvent) -> (r: Int, c: Int)? {
        guard !event.isARepeat, case .at(let r, let c) = selection else { return nil }
        return (r, c)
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
