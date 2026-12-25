//
//  Board.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import Defaults
import Foundation
import SpriteKit

/// Representation of a Minesweeper board
@MainActor
class Board {

    /// The anchor node for the board
    let node: SKNode

    /// Board size and density
    let rows, cols, mines: Int

    /// Tiles representation
    private var tiles: [[Tile]]

    /// Coordinates for all mines on the board
    var minesLayout: [(Int, Int)] = []

    /// Counter to keep track of game progress
    var revealedTiles = 0

    /// The scaled size of the board
    private var scale: CGFloat

    /// Whether this board layout was loaded or restarted
    private(set) var loadedBoard: Bool = false

    /// Whether this board layout can be solved without guessing
    private(set) var isNoGuess = false

    /// Whether this board is being loaded as a preview for the settings window
    private var isThemePreview: Bool

    /// The outline around a tile selected via keyboard
    private let selectionNode = SKShapeNode()

    /// The tile outlined as selected with the keyboard, if any
    var selectedPosition: (r: Int, c: Int)? {
        didSet { layoutSelection() }
    }
    
    /// The row and column counts a board can have
    static let sizes = 1...250

    private var tileSize: CGSize {
        CGSize(
            width: 16 * scale,
            height: 16 * scale
        )
    }

    init(
        scale: CGFloat, rows: Int, cols: Int, mines: Int, minesLayout: [(Int, Int)]?,
        isThemePreview: Bool = false
    ) {
        self.node = SKNode()
        self.scale = scale

        self.rows = rows
        self.cols = cols
        self.mines = mines

        self.isThemePreview = isThemePreview

        selectionNode.strokeColor = .controlAccentColor
        selectionNode.fillColor = .clear
        selectionNode.isAntialiased = false
        selectionNode.zPosition = 1

        // Mark this as a loaded board if given a predefined mine layout
        if let minesLayout {
            self.minesLayout = minesLayout
            self.loadedBoard = true
        }

        self.tiles = [[Tile]](repeating: [Tile](repeating: Tile(), count: cols), count: rows)
        initBoard()
    }

    /// Adds tiles to the anchor node. Sets mines and numbers. Calculates total 3BV
    private func initBoard() {
        // Remove all old tile nodes
        node.removeAllChildren()

        // Init tiles
        for r in 0..<rows {
            for c in 0..<cols {
                let tile = Tile(r: r, c: c, state: .Covered)
                self.tiles[r][c] = tile
                node.addChild(tile.node)
            }
        }

        // The tiles were replaced, so put the selection back over them
        node.addChild(selectionNode)
        layoutTiles()

        // Add mines
        if loadedBoard {
            for (r, c) in minesLayout {
                tiles[r][c].setValue(val: .Mine)
            }
        } else {
            minesLayout = []

            var positions = (0..<(rows * cols)).map { (r: $0 / cols, c: $0 % cols) }
            positions.shuffle()

            for (r, c) in positions.prefix(mines) {
                tiles[r][c].setValue(val: .Mine)
                minesLayout.append((r, c))
            }
        }

        // Set adjacency numbers
        setNumbers()

        if isThemePreview {
            // Set up the board to act as a preview for themes
            initThemePreview()
        }
    }

    /// Replaces the mines with a layout that can be solved without guessing
    /// - Parameters:
    ///   - r: The row of the first click
    ///   - c: The column of the first click
    /// - Returns: False if there are too many mines, which leaves the board as it was
    func generateNoGuess(r: Int, c: Int) -> Bool {
        guard let layout = NoGuessBoard.generate(rows: rows, cols: cols, mines: mines, r: r, c: c) else {
            return false
        }
        for (r, c) in minesLayout { tiles[r][c].setValue(val: .Empty) }
        for (r, c) in layout { tiles[r][c].setValue(val: .Mine) }
        minesLayout = layout
        isNoGuess = true
        setNumbers()
        return true
    }

    /// Force update tile textures. Called when a theme is changed
    /// - Parameter theme: The theme to update to
    func updateTextures(to theme: Theme) {
        for r in 0..<rows {
            for c in 0..<cols {
                let tile = tiles[r][c]
                tile.setState(state: tile.state, theme: theme)
            }
        }
    }

    /// Force update the size of all tiles. Called when the scale setting is changed, or the Zoom button is pressed
    func updateScale(scale: CGFloat) {
        self.scale = scale
        layoutTiles()
    }

    /// Sets the size and position of every tile, and the selection outline, for the current scale
    private func layoutTiles() {
        let originX = -(CGFloat(cols) * tileSize.width) / 2
        let originY = (CGFloat(rows) * tileSize.height) / 2

        for r in 0..<rows {
            for c in 0..<cols {
                let x = originX + CGFloat(c) * tileSize.width
                let y = originY - CGFloat(r) * tileSize.height - (21.5 * scale)

                tiles[r][c].node.size = tileSize
                tiles[r][c].node.position = CGPoint(x: x, y: y)
            }
        }
        layoutSelection()
    }

    /// Fits the selection outline to the selected tile at the current scale
    private func layoutSelection() {
        guard let (r, c) = selectedPosition else {
            selectionNode.isHidden = true
            return
        }

        let lineWidth = 2 * scale
        let outline = CGRect(origin: CGPoint(x: 0, y: -tileSize.height), size: tileSize)
            .insetBy(dx: lineWidth / 2, dy: lineWidth / 2)

        selectionNode.path = CGPath(rect: outline, transform: nil)
        selectionNode.lineWidth = lineWidth
        selectionNode.position = tiles[r][c].node.position
        selectionNode.isHidden = false
    }

    /// Returns a list of the adjacent tiles to a target tile
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    /// - Returns: A list of the adjacent tiles
    private func getAdjacentTiles(r: Int, c: Int) -> [Tile] {
        var ret = [Tile]()
        if let tile = tileAt(r: r - 1, c: c) { ret.append(tile) }
        if let tile = tileAt(r: r - 1, c: c - 1) { ret.append(tile) }
        if let tile = tileAt(r: r - 1, c: c + 1) { ret.append(tile) }
        if let tile = tileAt(r: r, c: c - 1) { ret.append(tile) }
        if let tile = tileAt(r: r, c: c + 1) { ret.append(tile) }
        if let tile = tileAt(r: r + 1, c: c) { ret.append(tile) }
        if let tile = tileAt(r: r + 1, c: c - 1) { ret.append(tile) }
        if let tile = tileAt(r: r + 1, c: c + 1) { ret.append(tile) }
        return ret
    }

    /// Returns the number of adjacent mines to a target tile
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    /// - Returns: The number of adjacent mines
    private func numberOfAdjacentMines(r: Int, c: Int) -> Int {
        var ret = 0
        for tile in getAdjacentTiles(r: r, c: c) {
            if tile.value == .Mine {
                ret += 1
            }
        }
        return ret
    }

    /// Sets the adjacency numbers for every tile on the board, and sends the total 3BV to Stats
    private func setNumbers() {
        for r in 0..<rows {
            for c in 0..<cols {
                if tiles[r][c].value != .Mine {
                    switch numberOfAdjacentMines(r: r, c: c) {
                    case 1:
                        tiles[r][c].setValue(val: .One)
                    case 2:
                        tiles[r][c].setValue(val: .Two)
                    case 3:
                        tiles[r][c].setValue(val: .Three)
                    case 4:
                        tiles[r][c].setValue(val: .Four)
                    case 5:
                        tiles[r][c].setValue(val: .Five)
                    case 6:
                        tiles[r][c].setValue(val: .Six)
                    case 7:
                        tiles[r][c].setValue(val: .Seven)
                    case 8:
                        tiles[r][c].setValue(val: .Eight)
                    default:
                        tiles[r][c].setValue(val: .Empty)
                    }
                }
            }
        }

        if !isThemePreview {
            NotificationCenter.default.post(
                name: .updateStat, object: nil, userInfo: ["Total3BV": calculate3BV()])
        }
    }

    /// Registers a press at the specified tile, including all adjacent tiles. Used for chording
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    func adjacentPressAt(r: Int, c: Int) {
        for tile in getAdjacentTiles(r: r, c: c) {
            if tile.state == .Covered || tile.state == .Question {
                tile.pressed()
            }
        }
    }

    /// Registers a press raise at the specified tile, including all adjacent tiles. Used for chording
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    ///   - diffR: The row of the last adjacently raised tile
    ///   - diffC: The column of the last adjacently raised tile
    func adjacentRaiseAt(r: Int, c: Int, diffR: Int = -1, diffC: Int = -1) {
        if diffR != -1 && diffC != -1 {
            let fromTiles = getAdjacentTiles(r: r, c: c)
            var toTiles = getAdjacentTiles(r: diffR, c: diffC)
            toTiles.append(tileAt(r: diffR, c: diffC)!)
            let diff = fromTiles.filter { !toTiles.contains($0) }

            for tile in diff {
                tile.raised()
            }
            return
        }
        tiles[r][c].raised()
        for tile in getAdjacentTiles(r: r, c: c) {
            tile.raised()
        }
    }

    /// Perform a chord at the specified target
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    /// - Returns: True if any revealed tiles are mines, false otherwise
    private func chordAt(r: Int, c: Int) -> Bool {
        let tile = tiles[r][c]

        NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Middle": 0])
        if !tile.isNumber() {
            adjacentRaiseAt(r: r, c: c)
            return false
        }

        let adjacentTiles = getAdjacentTiles(r: r, c: c)
        let flaggedCount = adjacentTiles.filter { $0.state == .Flagged }.count
        if flaggedCount != numberOfAdjacentMines(r: r, c: c) {
            adjacentRaiseAt(r: r, c: c)
            return false
        }

        tile.setState(state: .Uncovered)

        var didHitMine = false
        for tile in adjacentTiles {
            if tile.state == .Covered {
                if revealAt(r: tile.r, c: tile.c, isChord: false) {
                    // Reveal everything from the chord before losing the game
                    didHitMine = true
                }
            }
        }
        return didHitMine
    }

    /// Reveals the tile at the specified target, including any adjacent blanks
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    ///   - isChord: Whether this is a chord click
    /// - Returns: True if the revealed tile is a mine, false otherwise
    func revealAt(r: Int, c: Int, isChord: Bool) -> Bool {
        let tile = tiles[r][c]
        print("[" + String(r) + ", " + String(c) + "]")

        if isChord {
            return chordAt(r: r, c: c)
        }

        if tile.state != .Uncovered {
            NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Effective": 0])

            if tileAt(r: r, c: c)?.value == .Empty
                || (tileAt(r: r, c: c)?.value != .Mine
                    && !getAdjacentTiles(r: r, c: c).contains(where: { $0.value == .Empty }))
            {
                NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["3BV": 0])
            }

            if tile.value == .Empty {
                reveal(r: r, c: c)
            } else {
                if revealedTiles == 0 && Defaults[.Gameplay.safeFirstClick] && tile.value == .Mine
                    && !loadedBoard
                {
                    let neighborhood = getAdjacentTiles(r: tile.r, c: tile.c) + [tile]
                    let tilesOutsideNeighborhood = rows * cols - neighborhood.count

                    if mines <= tilesOutsideNeighborhood {
                        neighborhood.forEach { adjTile in
                            createBlankFrom(row: adjTile.r, col: adjTile.c, avoid: neighborhood)
                        }
                    } else if mines < rows * cols {
                        createBlankFrom(row: r, col: c, avoid: [tile])
                    }
                    setNumbers()
                    reveal(r: r, c: c)
                } else {
                    tile.setState(state: .Uncovered)
                    revealedTiles += 1
                }
            }
        } else {
            NotificationCenter.default.post(
                name: .updateStat, object: nil, userInfo: ["NonEffective": 0])
        }

        NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Left": 0])

        if tile.value == .Mine {
            tile.setValue(val: .MineRed)
            tile.setState(state: .Uncovered)
            revealedTiles += 1
            return true
        }
        return false
    }

    /// Reveals a blank section of tiles
    /// - Parameters:
    ///   - r: The row of the current file to reveal at
    ///   - c: The column of the current tile to reveal at
    private func reveal(r: Int, c: Int) {
        setAt(r: r, c: c, state: .Uncovered)

        var blanks = [tiles[r][c]]
        while let blank = blanks.popLast() {
            for tile in getAdjacentTiles(r: blank.r, c: blank.c) {
                if tile.isNumber() && tile.state != .Uncovered {
                    setAt(r: tile.r, c: tile.c, state: .Uncovered)
                } else if tile.value == .Empty && tile.state == .Covered {
                    setAt(r: tile.r, c: tile.c, state: .Uncovered)
                    blanks.append(tile)
                }
            }
        }
    }

    /// Sets the state of the specified tile. Updates the number of revealed tiles if necessary
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    ///   - state: The new state of the tile
    func setAt(r: Int, c: Int, state: Tile.State) {
        tiles[r][c].setState(state: state)
        if state == .Uncovered {
            revealedTiles += 1
        }
    }

    /// Returns the tile at a specified position, if it exists
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    /// - Returns: The specified tile if it exists, or nil otherwise
    func tileAt(r: Int, c: Int) -> Tile? {
        if r < 0 || r > rows - 1 || c < 0 || c > cols - 1 {
            return nil
        }
        return tiles[r][c]
    }

    /// Uncovers all mines and marks incorrectly flagged mines. Called when a player loses a game
    func lostGame() {
        for r in 0..<rows {
            for c in 0..<cols {
                let tile = tiles[r][c]
                if tile.state == .Flagged && tile.value != .Mine {
                    tile.setValue(val: .MineWrong)
                }
                if (tile.value == .Mine && tile.state != .Flagged) || tile.value == .MineWrong {
                    tile.setState(state: .Uncovered)
                }
            }
        }
    }

    /// Re-initializes the board
    /// - Parameter restart: Whether to replay the current board
    func reset(restart: Bool = false) {
        revealedTiles = 0
        loadedBoard = restart
        isNoGuess = false
        initBoard()
    }

    /// Flags all mines that are not already flagged. Called when a player wins a games
    func flagMines() {
        for r in 0..<rows {
            for c in 0..<cols {
                let tile = tiles[r][c]

                if tile.value == .Mine && tile.state != .Flagged {
                    tile.setState(state: .Flagged)
                }
            }
        }
    }

    /// Creates a new blank space from a tile with a mine on it. Called when the "Guarantee safe first click" setting is enabled
    /// - Parameters:
    ///   - row: The row of the target tile
    ///   - col: The column of the target tile
    ///   - avoid: A list of tiles to avoid putting a mine on
    private func createBlankFrom(row: Int, col: Int, avoid: [Tile]) {
        if tiles[row][col].value != .Mine {
            return
        }
        tiles[row][col].setValue(val: .Empty)

        // Collect and shuffle all valid candidates, then pick the first one
        let candidates = (0..<rows).flatMap { r in
            (0..<cols).compactMap { c -> Tile? in
                let tile = tiles[r][c]
                guard tile.value != .Mine && !avoid.contains(tile) else { return nil }
                return tile
            }
        }.shuffled()

        guard let target = candidates.first else { return }

        target.setValue(val: .Mine)

        minesLayout.removeAll(where: { $0 == (row, col) })
        minesLayout.append((target.r, target.c))
    }

    /// Serializes this board (dimensions and mine layout). Used for board saving
    /// - Returns: The serialized board
    func serialize() -> Data {
        var data = Data()

        data.append(UInt8(cols))
        data.append(UInt8(rows))

        let mines = UInt16(mines)
        data.append(UInt8((mines >> 8) & 0xFF))
        data.append(UInt8(mines & 0xFF))

        for (r, c) in minesLayout {
            data.append(UInt8(c))
            data.append(UInt8(r))
        }

        return data
    }

    /// Reads a board saved by `serialize()`
    /// - Returns: The board dimensions and mine layout
    static func deserialize(_ data: Data) throws -> (rows: Int, cols: Int, minesLayout: [(Int, Int)]) {
        let bytes = data.map(Int.init)
        guard bytes.count >= 4 else { throw NSError.invalidBoardError() }

        let (cols, rows, mines) = (bytes[0], bytes[1], bytes[2] << 8 | bytes[3])
        let minesLayout = stride(from: 4, to: bytes.count - 1, by: 2).map { (bytes[$0 + 1], bytes[$0]) }

        guard sizes.contains(rows), sizes.contains(cols), mines < rows * cols, bytes.count == 4 + mines * 2,
            minesLayout.allSatisfy({ $0 < rows && $1 < cols }),
            Set(minesLayout.map { $0 * cols + $1 }).count == mines
        else { throw NSError.invalidBoardError() }

        return (rows, cols, minesLayout)
    }

    /// Sets up a board to be used for previewing a theme in settings
    private func initThemePreview() {
        let _ = revealAt(r: 2, c: 2, isChord: false)
        tiles[2][0].setState(state: .Question)
        tiles[1][5].setState(state: .Flagged)
        tiles[5][1].setState(state: .Flagged)
        tiles[7][1].setState(state: .Flagged)
    }
}

extension Board {

    /// Helper method for calculating 3BV
    /// - Parameters:
    ///   - marked: The list of already-marked tiles
    ///   - r: The row of the current tile to flood fill at
    ///   - c: The column of the current tile to flood fill at
    private func floodFill(marked: inout [[Bool]], r: Int, c: Int) {
        marked[r][c] = true

        var blanks = [tiles[r][c]]
        while let blank = blanks.popLast() {
            for tile in getAdjacentTiles(r: blank.r, c: blank.c) where !marked[tile.r][tile.c] {
                marked[tile.r][tile.c] = true
                if tile.value == .Empty { blanks.append(tile) }
            }
        }
    }

    /// Calculates the 3BV of the current board
    /// - Returns: The total 3BV value
    func calculate3BV() -> Int {
        var marked = Array(repeating: Array(repeating: false, count: cols), count: rows)
        var bvCount = 0

        // Count regions of empty tiles
        for r in 0..<rows {
            for c in 0..<cols {
                if tiles[r][c].value == .Empty && !marked[r][c] {
                    bvCount += 1
                    floodFill(marked: &marked, r: r, c: c)
                }
            }
        }

        // Count individually revealed numbered tiles
        for r in 0..<rows {
            for c in 0..<cols {
                if !marked[r][c] && tiles[r][c].isNumber() {
                    bvCount += 1
                }
            }
        }

        return bvCount
    }
}
