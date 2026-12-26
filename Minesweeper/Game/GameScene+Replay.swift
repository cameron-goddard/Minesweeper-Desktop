//
//  GameScene+Replay.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/26/26.
//

import Defaults
import SpriteKit

/// Representation of a finished game in the RAWVF format
struct Replay {
    let fileName: String
    let content: String

    static let folder = URL.applicationSupportDirectory.appending(path: "Minesweeper Desktop/Replays")

    struct Event {
        let action: Action
        let x, y: Int
        let time: TimeInterval
    }

    enum Action: String {
        case move = "mv"
        case leftDown = "lc"
        case leftUp = "lr"
        case rightDown = "rc"
        case rightUp = "rr"
        case middleDown = "mc"
        case middleUp = "mr"
        case commandClickDown = "sc"
    }

    /// Saves to the replays folder
    func save() throws {
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)

        var url = Self.folder.appending(path: fileName)
        var number = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = Self.folder.appending(path: fileName.replacing(".rawvf", with: " (\(number)).rawvf"))
            number += 1
        }
        try content.write(to: url, atomically: true, encoding: .utf8)
    }
}

extension GameScene {

    /// Records a mouse event
    /// - Parameter isIgnored: Whether to put the event off the board, because the game ignored it
    func record(_ action: Replay.Action, with event: NSEvent, isIgnored: Bool = false) {
        let location = event.location(in: board.node)
        let corner = board.tileAt(r: 0, c: 0)!.node.position

        // A tile includes its left and bottom edges, so the two round differently
        var x = Int(floor((location.x - corner.x) / scale))
        var y = Int(ceil((corner.y - location.y) / scale)) - 1

        if isIgnored {
            x = -16
        } else if action != .move, let tile = tile(under: event) {
            // SpriteKit can pick either tile for a click on the line between them, so stay inside the one it picked
            x = min(max(x, tile.c * 16), tile.c * 16 + 15)
            y = min(max(y, tile.r * 16), tile.r * 16 + 15)
        }

        // Other programs round toward zero, which would put the 15 pixels before the board on it
        if x < 0 { x = min(x, -16) }
        if y < 0 { y = min(y, -16) }

        replayEvents.append(.init(action: action, x: x, y: y, time: event.timestamp))
    }

    /// Records a key press as clicking the middle of a tile
    func record(_ actions: Replay.Action..., r: Int, c: Int, at time: TimeInterval) {
        usedKeyboard = true
        for action in actions {
            replayEvents.append(.init(action: action, x: c * 16 + 8, y: r * 16 + 8, time: time))
        }
    }

    /// Turns the finished game into a replay
    func makeReplay() -> Replay {
        let levels = ["Beginner": "Beginner", "Intermediate": "Intermediate", "Hard": "Expert"]
        let level = levels[difficulty] ?? "Custom"
        let time = gameTimer.elapsedTime
        let total3BV = board.calculate3BV()

        var layout = [[String]](repeating: [String](repeating: "0", count: cols), count: rows)
        for (r, c) in board.minesLayout { layout[r][c] = "*" }

        let events = replayEvents.map {
            let time = GameTimer.format($0.time - gameTimer.startTime!, decimals: 3)
            return "\(time) \($0.action.rawValue) \($0.x / 16 + 1) \($0.y / 16 + 1) (\($0.x) \($0.y))"
        }

        let content = """
            RawVF_Version: Rev6
            Program: Minesweeper Desktop
            Version: \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "")
            Player: \(Defaults[.General.playerName])
            Level: \(level)
            Width: \(cols)
            Height: \(rows)
            Mines: \(mines)
            Marks: \(Defaults[.Gameplay.questions] ? "On" : "Off")
            Time: \(GameTimer.format(time, decimals: 3))
            BBBV: \(total3BV)
            Timestamp: \(Int(Date.now.timeIntervalSince1970 - time))
            Status: \(gameState)
            Mode: \(board.loadedBoard ? "UPK" : "Classic")
            Keybind: \(usedKeyboard ? 1 : 0)
            Board:
            \(layout.map { $0.joined() }.joined(separator: "\n"))
            Events:
            \(events.joined(separator: "\n"))

            """

        let mode = level == "Custom" ? "Custom \(cols)x\(rows) \(mines) mines" : difficulty
        let fileName = "\(mode) \(GameTimer.format(time))s 3BV \(total3BV).rawvf"

        return Replay(fileName: fileName, content: content)
    }
}
