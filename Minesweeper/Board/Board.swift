//
//  Board.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import Defaults
import SpriteKit

/// Representation of a Minesweeper board
@MainActor
final class Board {

    /// The row and column counts a board can have
    static let sizes = 1...250

    /// The anchor node for the board
    let node = SKNode()

    let rows, cols, mines: Int

    /// The (row, column) of every mine on the board
    private(set) var minesLayout: [(Int, Int)]

    /// Counter to keep track of game progress
    private(set) var revealedTiles = 0

    /// Whether this board layout was loaded or restarted
    private(set) var loadedBoard: Bool

    /// Whether this board layout can be solved without guessing
    private(set) var isNoGuess = false

    /// The tile highlighted with the keyboard, if any
    var highlightedPosition: (r: Int, c: Int)? {
        didSet { layoutHighlight() }
    }

    private var tiles: [[Tile]] = []

    /// The outline around the highlighted tile
    private let highlightNode = SKShapeNode()

    private var scale: CGFloat
    private var tileSize: CGSize { CGSize(width: 16 * scale, height: 16 * scale) }

    /// Whether this board is a preview for the settings window
    private let isThemePreview: Bool

    init(
        scale: CGFloat, rows: Int, cols: Int, mines: Int, minesLayout: [(Int, Int)]?,
        isThemePreview: Bool = false
    ) {
        self.scale = scale
        self.rows = rows
        self.cols = cols
        self.mines = mines
        self.minesLayout = minesLayout ?? []
        self.loadedBoard = minesLayout != nil
        self.isThemePreview = isThemePreview

        highlightNode.strokeColor = .controlAccentColor
        highlightNode.isAntialiased = false
        highlightNode.zPosition = 1

        setUpTiles()
    }

    // MARK: - Setup

    /// Re-initializes the board
    /// - Parameter restart: Whether to replay the current board
    func reset(restart: Bool = false) {
        revealedTiles = 0
        loadedBoard = restart
        isNoGuess = false
        setUpTiles()
    }

    /// Replaces every tile with a covered one, then sets the mines and numbers
    private func setUpTiles() {
        tiles = (0..<rows).map { r in (0..<cols).map { c in Tile(r: r, c: c) } }

        node.removeAllChildren()
        for tile in tiles.joined() { node.addChild(tile.node) }

        // The tiles were replaced, so put the highlight back over them
        node.addChild(highlightNode)
        layoutTiles()

        if !loadedBoard {
            minesLayout = (0..<rows * cols).shuffled().prefix(mines).map { ($0 / cols, $0 % cols) }
        }
        for (r, c) in minesLayout { tiles[r][c].value = .mine }
        setNumbers()

        if isThemePreview { setUpThemePreview() }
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
        for (r, c) in minesLayout { tiles[r][c].value = .empty }
        for (r, c) in layout { tiles[r][c].value = .mine }
        minesLayout = layout
        isNoGuess = true
        setNumbers()
        return true
    }

    /// Sets the number of every tile that isn't a mine
    private func setNumbers() {
        for tile in tiles.joined() where tile.value != .mine {
            tile.value = Tile.Value(rawValue: adjacentMines(to: tile))!
        }
    }

    /// Opens some of the board, to show a theme's tiles in settings
    private func setUpThemePreview() {
        _ = revealAt(r: 2, c: 2, isChord: false)
        tiles[2][0].setState(.question)
        for (r, c) in [(1, 5), (5, 1), (7, 1)] { tiles[r][c].setState(.flagged) }
    }

    // MARK: - Drawing

    /// Force update tile textures. Called when a theme is changed
    /// - Parameter theme: The theme to update to
    func updateTextures(to theme: Theme) {
        for tile in tiles.joined() { tile.updateTexture(theme: theme) }
    }

    /// Force update the size of all tiles. Called when the scale setting is changed, or the Zoom button is pressed
    func updateScale(scale: CGFloat) {
        self.scale = scale
        layoutTiles()
    }

    /// Sets the size and position of every tile for the current scale
    private func layoutTiles() {
        let originX = -CGFloat(cols) * tileSize.width / 2
        let originY = CGFloat(rows) * tileSize.height / 2 - 21.5 * scale

        for tile in tiles.joined() {
            tile.node.size = tileSize
            tile.node.position = CGPoint(
                x: originX + CGFloat(tile.c) * tileSize.width, y: originY - CGFloat(tile.r) * tileSize.height)
        }
        layoutHighlight()
    }

    /// Fits the highlight to the highlighted tile at the current scale
    private func layoutHighlight() {
        guard let (r, c) = highlightedPosition else {
            highlightNode.isHidden = true
            return
        }

        let lineWidth = 2 * scale
        let outline = CGRect(origin: CGPoint(x: 0, y: -tileSize.height), size: tileSize)
            .insetBy(dx: lineWidth / 2, dy: lineWidth / 2)

        highlightNode.path = CGPath(rect: outline, transform: nil)
        highlightNode.lineWidth = lineWidth
        highlightNode.position = tiles[r][c].node.position
        highlightNode.isHidden = false
    }

    /// Draws the tiles around a tile as pressed. Used for chording
    func pressTiles(around tile: Tile) {
        for neighbor in adjacentTiles(to: tile) { neighbor.press() }
    }

    /// Stops drawing a tile and the ones around it as pressed. Used for chording
    func raiseTiles(around tile: Tile) {
        tile.updateTexture()
        for neighbor in adjacentTiles(to: tile) { neighbor.updateTexture() }
    }

    // MARK: - Finding tiles

    /// Returns the tile at a specified position, or nil if that's off the board
    func tileAt(r: Int, c: Int) -> Tile? {
        guard tiles.indices.contains(r), tiles[r].indices.contains(c) else { return nil }
        return tiles[r][c]
    }

    /// Returns a list of the adjacent tiles to a target tile
    private func adjacentTiles(to tile: Tile) -> [Tile] {
        let nearRows = max(tile.r - 1, 0)...min(tile.r + 1, rows - 1)
        let nearCols = max(tile.c - 1, 0)...min(tile.c + 1, cols - 1)
        return nearRows.flatMap { tiles[$0][nearCols] }.filter { $0 != tile }
    }

    private func adjacentMines(to tile: Tile) -> Int {
        adjacentTiles(to: tile).count { $0.value == .mine }
    }

    // MARK: - Playing

    /// Sets the state of the specified tile. Updates the number of revealed tiles if necessary
    func setAt(r: Int, c: Int, state: Tile.State) {
        tiles[r][c].setState(state)
        if state == .uncovered { revealedTiles += 1 }
    }

    /// Reveals the tile at the specified target, including any adjacent blanks
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    ///   - isChord: Whether this is a chord click
    /// - Returns: True if a mine was revealed, false otherwise
    func revealAt(r: Int, c: Int, isChord: Bool) -> Bool {
        let tile = tiles[r][c]
        print("[" + String(r) + ", " + String(c) + "]")

        if isChord { return chord(on: tile) }
        guard tile.state != .uncovered else { return false }

        if tile.value == .mine, revealedTiles == 0, !loadedBoard, Defaults[.Gameplay.safeFirstClick] {
            makeSafe(tile)
        }

        setAt(r: r, c: c, state: .uncovered)
        switch tile.value {
        case .mine:
            tile.value = .mineRed
            tile.updateTexture()
            return true
        case .empty:
            revealTiles(around: tile)
            return false
        default:
            return false
        }
    }

    /// Reveals the tiles around a number, if it has that many flags around it
    /// - Returns: True if any revealed tiles are mines, false otherwise
    private func chord(on tile: Tile) -> Bool {
        NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Middle": 1])
        guard tile.state == .uncovered, tile.isNumber else { return false }

        let neighbors = adjacentTiles(to: tile)
        let flags = neighbors.count { $0.state == .flagged }
        guard flags == adjacentMines(to: tile) else { return false }

        // Reveal everything from the chord before losing the game
        var didHitMine = false
        for neighbor in neighbors where neighbor.state != .flagged {
            if revealAt(r: neighbor.r, c: neighbor.c, isChord: false) { didHitMine = true }
        }
        return didHitMine
    }

    /// Reveals the blank area around a blank tile, and the numbers at its edge, except for any that are flagged
    private func revealTiles(around blank: Tile) {
        var blanks = [blank]
        while let blank = blanks.popLast() {
            for tile in adjacentTiles(to: blank) where tile.state == .covered || tile.state == .question {
                setAt(r: tile.r, c: tile.c, state: .uncovered)
                if tile.value == .empty { blanks.append(tile) }
            }
        }
    }

    /// Moves the mine under the first click. Also moves the ones around it if there's room, to open a blank area
    private func makeSafe(_ tile: Tile) {
        let area = adjacentTiles(to: tile) + [tile]
        let cleared = mines <= rows * cols - area.count ? area : [tile]

        for tile in cleared where tile.value == .mine { moveMine(from: tile, avoiding: cleared) }
        setNumbers()
    }

    /// Moves a mine to a random tile that doesn't have one
    private func moveMine(from tile: Tile, avoiding avoided: [Tile]) {
        let candidates = tiles.joined().filter { $0.value != .mine && !avoided.contains($0) }
        guard let target = candidates.randomElement() else { return }

        tile.value = .empty
        target.value = .mine
        minesLayout.removeAll { $0 == (tile.r, tile.c) }
        minesLayout.append((target.r, target.c))
    }

    // MARK: - Finishing

    /// Uncovers all mines and marks incorrectly flagged mines. Called when a player loses a game
    func revealMines() {
        for tile in tiles.joined() {
            if tile.state == .flagged {
                guard tile.value != .mine else { continue }
                tile.value = .mineWrong
                tile.setState(.uncovered)
            } else if tile.value == .mine {
                tile.setState(.uncovered)
            }
        }
    }

    /// Flags all mines. Called when a player wins a game
    func flagMines() {
        for tile in tiles.joined() where tile.value == .mine { tile.setState(.flagged) }
    }
}

// MARK: - Board files

extension Board {

    /// Serializes this board (dimensions and mine layout). Used for board saving
    /// - Returns: The serialized board
    func serialize() -> Data {
        var data = Data([UInt8(cols), UInt8(rows), UInt8(mines >> 8), UInt8(mines & 0xFF)])
        for (r, c) in minesLayout { data.append(contentsOf: [UInt8(c), UInt8(r)]) }
        return data
    }

    /// Reads a board saved by `serialize()`
    /// - Returns: The board dimensions and mine layout
    static func deserialize(_ data: Data) throws -> (rows: Int, cols: Int, minesLayout: [(Int, Int)]) {
        let bytes = data.map(Int.init)
        guard bytes.count >= 4 else { throw FileError.invalidBoard }

        let (cols, rows, mines) = (bytes[0], bytes[1], bytes[2] << 8 | bytes[3])
        let minesLayout = stride(from: 4, to: bytes.count - 1, by: 2).map { (bytes[$0 + 1], bytes[$0]) }

        guard sizes.contains(rows), sizes.contains(cols), mines < rows * cols, bytes.count == 4 + mines * 2,
            minesLayout.allSatisfy({ $0 < rows && $1 < cols }),
            Set(minesLayout.map { $0 * cols + $1 }).count == mines
        else { throw FileError.invalidBoard }

        return (rows, cols, minesLayout)
    }
}

// MARK: - 3BV

extension Board {

    /// Calculates the 3BV of the current board
    /// - Parameter solvedOnly: Whether to leave out what hasn't been uncovered yet
    /// - Returns: The total or solved 3BV value
    func calculate3BV(solvedOnly: Bool = false) -> Int {
        var marked = Array(repeating: Array(repeating: false, count: cols), count: rows)
        var total = 0

        // Count each blank area once, along with the numbers at its edge
        for tile in tiles.joined() where tile.value == .empty && !marked[tile.r][tile.c] {
            marked[tile.r][tile.c] = true

            var isSolved = true
            var blanks = [tile]
            while let blank = blanks.popLast() {
                if blank.state != .uncovered { isSolved = false }

                for neighbor in adjacentTiles(to: blank) where !marked[neighbor.r][neighbor.c] {
                    marked[neighbor.r][neighbor.c] = true
                    if neighbor.value == .empty { blanks.append(neighbor) }
                }
            }
            if isSolved || !solvedOnly { total += 1 }
        }

        // Count each number that isn't next to a blank area
        for tile in tiles.joined() where tile.isNumber && !marked[tile.r][tile.c] {
            if tile.state == .uncovered || !solvedOnly { total += 1 }
        }
        return total
    }
}
