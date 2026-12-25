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

    override func mouseDown(with event: NSEvent) {
        selection = .none
        currentTile = nil

        let clickedNode = self.nodes(at: event.location(in: scene!))
        if let name = clickedNode[0].name {
            if name == "Main Button" {
                mainButton.set(state: .HappyPressed)
            } else {
                if gameState.isFinished { return }
                mainButton.set(state: .Cautious)

                currentTile = clickedNode[0].name

                let coords = convertLocation(name: name)
                let tile = board.tileAt(r: coords[0], c: coords[1])!

                if tile.state != .Uncovered {
                    tile.pressed()
                }
                if Defaults[.Gameplay.chording]
                    && (isMiddleClick() || event.modifierFlags.contains(.command))
                {
                    isChord = true
                    if isMiddleClick() && rightClickWasted {
                        // The right click only started this chord, so don't count it too
                        NotificationCenter.default.post(
                            name: .updateStat, object: nil, userInfo: ["Right": -1])
                        rightClickWasted = false
                    }
                    board.adjacentPressAt(r: tile.r, c: tile.c)
                }
            }
        }
    }

    override func mouseUp(with event: NSEvent) {
        let name = self.nodes(at: event.location(in: scene!)).first?.name

        // The main button only counts as clicked if the press started on it
        let clickedMainButton = name == "Main Button" && mainButton.state == .HappyPressed

        switch gameState {
        case .Won: mainButton.set(state: .Cool)
        case .Lost: mainButton.set(state: .Dead)
        default: mainButton.set(state: .Happy)
        }

        if clickedMainButton {
            mainButton.set(state: .Happy)
            newGame()
            return
        }

        // Ignore presses that didn't start on a tile
        guard let currentTile, !gameState.isFinished else { return }

        if let name, name != "Main Button" {
            let coords = convertLocation(name: name)
            revealTile(r: coords[0], c: coords[1], isChord: isChord, at: event.timestamp)
        } else {
            // Let go off the board, so raise the pressed tiles without revealing anything
            let coords = convertLocation(name: currentTile)
            if isChord {
                board.adjacentRaiseAt(r: coords[0], c: coords[1])
            } else {
                board.tileAt(r: coords[0], c: coords[1])?.raised()
            }
        }
        isChord = false
    }

    override func rightMouseDown(with event: NSEvent) {
        selection = .none
        rightClickWasted = false

        if gameState.isFinished { return }
        let clickedNode = self.nodes(at: event.location(in: scene!))

        if let name = clickedNode[0].name {
            if name == "Main Button" { return }

            let coords = convertLocation(name: name)
            let tile = board.tileAt(r: coords[0], c: coords[1])!

            if Defaults[.Gameplay.chording] && isMiddleClick() {
                isChord = true
                currentTile = name
                board.adjacentPressAt(r: tile.r, c: tile.c)
                return
            }

            rightClickWasted = tile.state == .Uncovered
            toggleFlag(r: tile.r, c: tile.c)
        }
    }

    override func rightMouseUp(with event: NSEvent) {
        // If we were chording, we need to perform the chord action
        if isChord {
            let clickedNode = self.nodes(at: event.location(in: scene!))

            // If still over a tile, perform the chord
            if !clickedNode.isEmpty, let name = clickedNode[0].name, name != "Main Button" {
                if gameState.isFinished {
                    isChord = false
                    return
                }
                if gameState == .Unstarted {
                    gameTimer.start(at: event.timestamp)
                    gameState = .InProgress
                }

                let coords = convertLocation(name: name)

                if board.revealAt(r: coords[0], c: coords[1], isChord: true) {
                    finishGame(won: false, at: event.timestamp)
                } else if board.revealedTiles == rows * cols - mines {
                    finishGame(won: true, at: event.timestamp)
                }
            } else if let tileName = currentTile {
                // If not over a tile, use the last known tile position
                let coords = convertLocation(name: tileName)
                board.adjacentRaiseAt(r: coords[0], c: coords[1])
            }

            isChord = false
            currentTile = nil  // The left button is still down, but letting go of it shouldn't do anything
            mainButton.set(state: .Happy)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        // Ignore drags that didn't start on a tile
        guard let currentTile else { return }

        let clickedNode = self.nodes(at: event.location(in: scene!))

        if clickedNode.count != 0, let name = clickedNode[0].name {
            if name == "Main Button" { return }
            if gameState.isFinished { return }

            if currentTile == name {
                let coords = convertLocation(name: name)
                let tile = board.tileAt(r: coords[0], c: coords[1])

                if tile?.state != .Uncovered {
                    tile?.pressed()
                }
                if isChord {
                    board.adjacentPressAt(r: tile!.r, c: tile!.c)
                }
            } else {
                let coords = convertLocation(name: currentTile)
                let tile = board.tileAt(r: coords[0], c: coords[1])

                if isChord {
                    let coords = convertLocation(name: clickedNode[0].name!)
                    board.adjacentRaiseAt(r: tile!.r, c: tile!.c, diffR: coords[0], diffC: coords[1])
                } else {
                    tile?.raised()
                }
                self.currentTile = name
            }
        }
    }

    private func isMiddleClick() -> Bool {
        return (NSEvent.pressedMouseButtons & 0b11) == 0b11
    }

    private func convertLocation(name: String) -> [Int] {
        let coords = name.components(separatedBy: ",")
        let r = Int(String(coords[0]))!
        let c = Int(String(coords[1]))!
        return [r, c]
    }
}
