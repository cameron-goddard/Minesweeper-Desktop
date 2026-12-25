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
                    // TODO: Decrement right clicks by 1
                    isChord = true
                    board.adjacentPressAt(r: tile.r, c: tile.c)
                }
            }
        }
    }

    override func mouseUp(with event: NSEvent) {
        let clickedNode = self.nodes(at: event.location(in: scene!))

        if clickedNode.isEmpty {
            mainButton.set(state: .Happy)
            if isChord {
                // Raise tiles if we were chording and released outside a tile
                if let tileName = currentTile {
                    let coords = convertLocation(name: tileName)
                    board.adjacentRaiseAt(r: coords[0], c: coords[1])
                }
                isChord = false
            }
            return
        }

        if let name = clickedNode[0].name {
            if name == "Main Button" {
                mainButton.set(state: .Happy)
                newGame()
            } else {
                if gameState.isFinished { return }

                mainButton.set(state: .Happy)
                let coords = convertLocation(name: name)
                revealTile(r: coords[0], c: coords[1], isChord: isChord)
                isChord = false
            }
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        selection = .none

        if gameState.isFinished { return }
        let clickedNode = self.nodes(at: event.location(in: scene!))

        if let name = clickedNode[0].name {
            if name == "Main Button" { return }

            let coords = convertLocation(name: name)
            let tile = board.tileAt(r: coords[0], c: coords[1])!

            if Defaults[.Gameplay.chording] && isMiddleClick() {
                isChord = true
                board.adjacentPressAt(r: tile.r, c: tile.c)
                return
            }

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
                    gameTimer.start()
                    gameState = .InProgress
                }

                let coords = convertLocation(name: name)

                if board.revealAt(r: coords[0], c: coords[1], isChord: true) {
                    finishGame(won: false)
                } else if board.revealedTiles == rows * cols - mines {
                    finishGame(won: true)
                }
            } else if let tileName = currentTile {
                // If not over a tile, use the last known tile position
                let coords = convertLocation(name: tileName)
                board.adjacentRaiseAt(r: coords[0], c: coords[1])
            }

            isChord = false
            mainButton.set(state: .Happy)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let clickedNode = self.nodes(at: event.location(in: scene!))

        if clickedNode.count != 0, let name = clickedNode[0].name {
            if name == "Main Button" { return }
            if gameState.isFinished { return }

            if currentTile == clickedNode[0].name {
                let coords = convertLocation(name: name)
                let tile = board.tileAt(r: coords[0], c: coords[1])

                if tile?.state != .Uncovered {
                    tile?.pressed()
                }
                if isChord {
                    board.adjacentPressAt(r: tile!.r, c: tile!.c)
                }
            } else {
                let coords = convertLocation(name: currentTile!)
                let tile = board.tileAt(r: coords[0], c: coords[1])

                if isChord {
                    let coords = convertLocation(name: clickedNode[0].name!)
                    board.adjacentRaiseAt(r: tile!.r, c: tile!.c, diffR: coords[0], diffC: coords[1])
                } else {
                    tile?.raised()
                }
                currentTile = clickedNode[0].name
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
