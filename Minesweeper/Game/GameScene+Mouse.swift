//
//  GameScene+Mouse.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/13/22.
//

import SpriteKit

extension GameScene {

    // MARK: - Left button

    override func mouseDown(with event: NSEvent) {
        // Control clicks are registered as left clicks
        if event.modifierFlags.contains(.control), mousePress == .none { return rightMouseDown(with: event) }

        highlight = nil
        if isMainButton(event) { mainButton.set(state: .happyPressed) }
        if gameState.isFinished { return }

        switch mousePress {
        case .right(let wasted) where enableChords:
            if wasted {
                // The right click only started this chord, so don't count it too
                NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Right": -1])
            }
            mousePress = .chord(bothButtons: true)
        case .right:
            // Chording is off. Let go of the right button first, or other programs would chord
            record(.rightUp, with: event)
            mousePress = .left
        case .chordReleased:
            mousePress = .chord(bothButtons: true)
        case .middle:
            return
        default:
            let isCommandClick = event.modifierFlags.contains(.command)
            mousePress = enableChords && isCommandClick ? .chord(bothButtons: false) : .left
        }
        record(mousePress == .chord(bothButtons: false) ? .commandClickDown : .leftDown, with: event)
        press(tile(under: event))
    }

    override func mouseDragged(with event: NSEvent) {
        movePress(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        // The main button only counts as clicked if the press started on it
        let clickedMainButton = isMainButton(event) && mainButton.state == .happyPressed
        if clickedMainButton { newGame() }

        switch mousePress {
        case .left, .chord: release(.leftUp, with: event)
        case .chordReleased:
            record(.leftUp, with: event)
            mousePress = .none
        // Control clicks are registered as left clicks
        case .right: rightMouseUp(with: event)
        case .none, .middle: updateMainButton()
        }
    }

    // MARK: - Right button

    override func rightMouseDown(with event: NSEvent) {
        highlight = nil
        if gameState.isFinished { return }

        let tile = tile(under: event)
        guard canFlag(tile) else { return }

        switch mousePress {
        case .left where enableChords, .chordReleased:
            record(.rightDown, with: event)
            mousePress = .chord(bothButtons: true)
            press(tile ?? pressedTile)
            return
        case .chord, .middle:
            return  // A one-button chord ends with that button
        case .left:
            // Chording is off. Let go of the left button for this click, or other programs would chord
            record(.leftUp, with: event, isIgnored: true)
            record(.rightDown, with: event)
            record(.rightUp, with: event)
            record(.leftDown, with: event)
        case .none, .right:
            record(.rightDown, with: event)
            mousePress = .right(wasted: tile?.state == .uncovered)
        }
        if let tile { toggleFlag(r: tile.r, c: tile.c) }
    }

    override func rightMouseDragged(with event: NSEvent) {
        movePress(with: event)
    }

    override func rightMouseUp(with event: NSEvent) {
        switch mousePress {
        case .chord(bothButtons: true): release(.rightUp, with: event)
        case .right, .chordReleased:
            record(.rightUp, with: event)
            mousePress = .none
        default: break
        }
    }

    // MARK: - Middle button

    override func otherMouseDown(with event: NSEvent) {
        highlight = nil
        guard event.buttonNumber == 2, enableChords, !gameState.isFinished,
            let tile = tile(under: event)
        else { return }

        record(.middleDown, with: event)
        mousePress = .middle
        press(tile)
    }

    override func otherMouseDragged(with event: NSEvent) {
        movePress(with: event)
    }

    override func otherMouseUp(with event: NSEvent) {
        if event.buttonNumber == 2, mousePress == .middle { release(.middleUp, with: event) }
    }

    // MARK: - Movement

    override func mouseMoved(with event: NSEvent) {
        highlight = nil
        if gameState == .inProgress { record(.move, with: event) }
    }

    // MARK: - Presses

    /// Draws a tile as pressed, along with its neighbors for a chord, and raises the ones that were before
    func press(_ tile: Tile?) {
        if let pressedTile { board.raiseTiles(around: pressedTile) }
        pressedTile = tile

        guard let tile else { return }
        mainButton.set(state: .cautious)
        tile.press()
        if mousePress != .left { board.pressTiles(around: tile) }
    }

    /// Moves a press to the tile now under the pointer
    private func movePress(with event: NSEvent) {
        if gameState.isFinished { return }
        record(.move, with: event)

        guard let pressedTile, let tile = tile(under: event), tile != pressedTile else { return }
        press(tile)
    }

    /// Records and ends a left click or chord
    private func release(_ action: Replay.Action, with event: NSEvent) {
        record(action, with: event, isIgnored: pressedTile == nil)
        release(on: tile(under: event), at: event.timestamp)
    }

    /// Ends a left click or chord
    func release(on tile: Tile?, at time: TimeInterval) {
        let isChord = mousePress != .left
        let startedOnTile = pressedTile != nil
        mousePress = mousePress == .chord(bothButtons: true) ? .chordReleased : .none
        press(nil)
        updateMainButton()

        if startedOnTile, !gameState.isFinished, let tile {
            revealTile(r: tile.r, c: tile.c, isChord: isChord, at: time)
        }
    }

    /// Shows the face for the state of the game, once the mouse isn't pressing anything
    func updateMainButton() {
        switch gameState {
        case .won: mainButton.set(state: .cool)
        case .lost: mainButton.set(state: .dead)
        default: mainButton.set(state: .happy)
        }
    }

    // MARK: - Locations

    private func isMainButton(_ event: NSEvent) -> Bool {
        nodes(at: event.location(in: self)).first == mainButton
    }

    /// The tile under the pointer
    private func tile(under event: NSEvent) -> Tile? {
        tile(at: event.location(in: self))
    }

    func tile(at location: CGPoint) -> Tile? {
        let name = nodes(at: location).first?.name ?? ""
        let position = name.split(separator: ",").compactMap { Int($0) }
        guard position.count == 2 else { return nil }
        return board.tileAt(r: position[0], c: position[1])
    }
}
