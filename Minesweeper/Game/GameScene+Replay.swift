//
//  GameScene+Replay.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/26/26.
//

import CoreTransferable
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

    /// The game in a replay to play back
    struct Game {
        let replay: Replay
        let player: String
        let rows, cols: Int
        let minesLayout: [(Int, Int)]
        let enableMarks: Bool
        let events: [Event]
        /// When the first and last events happened
        let times: ClosedRange<TimeInterval>
    }

    /// Parses the board and mouse events
    @MainActor func read() throws -> Game {
        let lines = content.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        let header = lines.prefix { $0 != "Board:" }
        let board = lines.dropFirst(header.count + 1).prefix { $0.allSatisfy { "0*".contains($0) } }

        func value(for name: String) -> String? {
            header.first { $0.hasPrefix(name + ":") }?.dropFirst(name.count + 1)
                .trimmingCharacters(in: .whitespaces)
        }
        // Tiles are 16 pixels wide unless the file says otherwise
        let tileSize = value(for: "SquareSize").flatMap(Double.init) ?? 16
        guard tileSize >= 1 else { throw FileError.invalidReplay }

        // Turn lines into Events. Skip lines that aren't mouse events
        let events = lines.dropFirst(header.count + 1 + board.count).compactMap { line -> Event? in
            let fields = line.split { " ()\t".contains($0) }
            guard fields.count >= 4,
                let time = Double(fields[0]), (-1e6...1e6).contains(time),
                let action = Action(rawValue: String(fields[1])),
                let x = Int32(fields[fields.count - 2]), let y = Int32(fields[fields.count - 1])
            else { return nil }
            return Event(
                action: action, x: Int(floor(Double(x) * 16 / tileSize)),
                y: Int(floor(Double(y) * 16 / tileSize)), time: time)
        }

        let rows = board.count
        let cols = board.first?.count ?? 0
        let minesLayout = zip(0..., board).flatMap { r, line in
            zip(0..., line).filter { $1 == "*" }.map { c, _ in (r, c) }
        }

        guard Board.sizes.contains(rows), Board.sizes.contains(cols),
            board.allSatisfy({ $0.count == cols }), minesLayout.count < rows * cols,
            let start = events.map(\.time).min(), let end = events.map(\.time).max()
        else { throw FileError.invalidReplay }

        return Game(
            replay: self, player: value(for: "Player") ?? "", rows: rows, cols: cols,
            minesLayout: minesLayout, enableMarks: value(for: "Marks")?.lowercased() == "on", events: events,
            times: start...max(end, start + 0.01))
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

    /// Writes a temporary file to share, because AirDrop doesn't accept the contents alone
    func temporaryFile() throws -> URL {
        let url = URL.temporaryDirectory.appending(path: fileName)
        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

extension Replay: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { try $0.temporaryFile() }
    }
}

extension GameScene {

    /// Records a mouse event
    /// - Parameter isIgnored: Whether to put the event off the board, because the game ignored it
    func record(_ action: Replay.Action, with event: NSEvent, isIgnored: Bool = false) {
        record(action, at: event.location(in: self), time: event.timestamp, isIgnored: isIgnored)
    }

    /// Records a key press as a click
    func record(_ actions: Replay.Action..., at location: CGPoint, time: TimeInterval) {
        usedKeyboard = true
        for action in actions { record(action, at: location, time: time, isIgnored: false) }
    }

    private func record(_ action: Replay.Action, at location: CGPoint, time: TimeInterval, isIgnored: Bool) {
        let corner = board.tileAt(r: 0, c: 0)!.node.position

        // A tile includes its left and bottom edges, so the two round differently
        var x = Int(floor((location.x - corner.x) / scale))
        var y = Int(ceil((corner.y - location.y) / scale)) - 1

        if isIgnored {
            x = -16
        } else if action != .move, let tile = tile(at: location) {
            // Handle clicks on the line between two tiles
            x = min(max(x, tile.c * 16), tile.c * 16 + 15)
            y = min(max(y, tile.r * 16), tile.r * 16 + 15)
        }

        // Other Minesweeper apps round -1 to -15 up to 0, which is on the board
        if x < 0 { x = min(x, -16) }
        if y < 0 { y = min(y, -16) }

        replayEvents.append(.init(action: action, x: x, y: y, time: time))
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
            Marks: \(enableMarks ? "On" : "Off")
            Time: \(GameTimer.format(time, decimals: 3))
            BBBV: \(total3BV)
            Timestamp: \(Int(Date.now.timeIntervalSince1970 - time))
            Status: \(gameState == .won ? "Won" : "Lost")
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
