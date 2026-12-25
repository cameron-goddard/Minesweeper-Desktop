//
//  GameScene+Mouse.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/13/22.
//

import Defaults
import GameplayKit
import SpriteKit

extension GameScene {

    // MARK: - Left button

    override func mouseDown(with event: NSEvent) {
        selection = .none
        if isMainButton(event) { mainButton.set(state: .HappyPressed) }
        if gameState.isFinished { return }

        let canChord = Defaults[.Gameplay.chording]
        switch mousePress {
        case .right(let wasted) where canChord:
            if wasted {
                // The right click only started this chord, so don't count it too
                NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Right": -1])
            }
            mousePress = .chord(bothButtons: true)
        case .chordReleased:
            mousePress = .chord(bothButtons: true)
        default:
            let isCommandClick = event.modifierFlags.contains(.command)
            mousePress = canChord && isCommandClick ? .chord(bothButtons: false) : .left
        }
        press(tile(under: event))
    }

    override func mouseDragged(with event: NSEvent) {
        movePress(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        // The main button only counts as clicked if the press started on it
        let clickedMainButton = isMainButton(event) && mainButton.state == .HappyPressed
        if clickedMainButton { newGame() }

        switch mousePress {
        case .left, .chord: release(with: event)
        case .chordReleased: mousePress = .none
        case .none, .right: updateFace()
        }
    }

    // MARK: - Right button

    override func rightMouseDown(with event: NSEvent) {
        selection = .none
        if gameState.isFinished { return }

        let tile = tile(under: event)
        switch mousePress {
        case .left where Defaults[.Gameplay.chording], .chordReleased:
            mousePress = .chord(bothButtons: true)
            press(tile ?? pressedTile)
            return
        case .chord:
            return  // A one-button chord ends with that button
        case .left:
            break
        case .none, .right:
            mousePress = .right(wasted: tile?.state == .Uncovered)
        }
        if let tile { toggleFlag(r: tile.r, c: tile.c) }
    }

    override func rightMouseDragged(with event: NSEvent) {
        movePress(with: event)
    }

    override func rightMouseUp(with event: NSEvent) {
        switch mousePress {
        case .chord(bothButtons: true): release(with: event)
        case .right, .chordReleased: mousePress = .none
        default: break
        }
    }

    // MARK: - Middle button

    override func otherMouseDown(with event: NSEvent) {
        selection = .none
        guard event.buttonNumber == 2, Defaults[.Gameplay.chording], !gameState.isFinished,
            let tile = tile(under: event)
        else { return }

        mousePress = .chord(bothButtons: false)
        press(tile)
    }

    override func otherMouseDragged(with event: NSEvent) {
        movePress(with: event)
    }

    override func otherMouseUp(with event: NSEvent) {
        if event.buttonNumber == 2, mousePress == .chord(bothButtons: false) { release(with: event) }
    }

    // MARK: - Presses

    /// Draws a tile as pressed, along with its neighbors for a chord, and raises the ones that were before
    private func press(_ tile: Tile?) {
        if let pressedTile { board.adjacentRaiseAt(r: pressedTile.r, c: pressedTile.c) }
        pressedTile = tile

        guard let tile else { return }
        mainButton.set(state: .Cautious)
        if tile.state != .Uncovered { tile.pressed() }
        if case .chord = mousePress { board.adjacentPressAt(r: tile.r, c: tile.c) }
    }

    /// Moves a press to the tile now under the pointer
    private func movePress(with event: NSEvent) {
        guard let pressedTile, !gameState.isFinished, let tile = tile(under: event), tile != pressedTile
        else { return }
        press(tile)
    }

    /// Ends a left click or chord
    private func release(with event: NSEvent) {
        let isChord = mousePress != .left
        let startedOnTile = pressedTile != nil
        mousePress = mousePress == .chord(bothButtons: true) ? .chordReleased : .none
        press(nil)
        updateFace()

        if startedOnTile, !gameState.isFinished, let tile = tile(under: event) {
            revealTile(r: tile.r, c: tile.c, isChord: isChord, at: event.timestamp)
        }
    }

    /// Shows the face for the state of the game, once the mouse isn't pressing anything
    func updateFace() {
        switch gameState {
        case .Won: mainButton.set(state: .Cool)
        case .Lost: mainButton.set(state: .Dead)
        default: mainButton.set(state: .Happy)
        }
    }

    // MARK: - Locations

    private func isMainButton(_ event: NSEvent) -> Bool {
        nodes(at: event.location(in: self)).first == mainButton
    }

    /// The tile under the pointer, whose node is named with its row and column
    private func tile(under event: NSEvent) -> Tile? {
        let name = nodes(at: event.location(in: self)).first?.name ?? ""
        let position = name.split(separator: ",").compactMap { Int($0) }
        guard position.count == 2 else { return nil }
        return board.tileAt(r: position[0], c: position[1])
    }
}
