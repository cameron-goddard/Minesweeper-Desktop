//
//  NoGuessBoard.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/25/26.
//

/// Generates mine layouts that can be solved without guessing
struct NoGuessBoard {

    /// The tiles in the 3×3 area around each tile, including itself
    let areas: [[Int]]
    var isMine: [Bool]

    /// The tiles the solver has worked out, whether safe or mines
    private var isKnown: [Bool] = []

    init(rows: Int, cols: Int) {
        areas = (0..<rows * cols).map { tile in
            (tile / cols - 1...tile / cols + 1).clamped(to: 0...rows - 1).flatMap { r in
                (tile % cols - 1...tile % cols + 1).clamped(to: 0...cols - 1).map { c in r * cols + c }
            }
        }
        isMine = Array(repeating: false, count: areas.count)
    }

    /// Generates a layout that opens a blank area at the first click, and never needs a guess after it
    /// - Returns: The (row, column) of each mine, or nil if there are too many mines to find a layout quickly
    static func generate(rows: Int, cols: Int, mines: Int, r: Int, c: Int) -> [(Int, Int)]? {
        var board = NoGuessBoard(rows: rows, cols: cols)
        let areas = board.areas
        let first = r * cols + c
        let candidates = areas.indices.filter { !areas[first].contains($0) }
        guard mines <= candidates.count else { return nil }

        for tile in candidates.shuffled().prefix(mines) { board.isMine[tile] = true }

        let deadline = ContinuousClock.now + .milliseconds(250)
        while !board.isSolvable(from: first) {
            guard ContinuousClock.now < deadline else { return nil }

            // Reshuffle only within two tiles of where the solver got stuck. Any closer packs the mines together
            let stuck = candidates.filter { areas[$0].contains { areas[$0].contains { !board.isKnown[$0] } } }
            for (tile, isMine) in zip(stuck, stuck.map { board.isMine[$0] }.shuffled()) {
                board.isMine[tile] = isMine
            }
        }
        return areas.indices.filter { board.isMine[$0] }.map { ($0 / cols, $0 % cols) }
    }

    /// Plays the board using only certain moves
    /// - Parameter first: The first tile to reveal
    /// - Returns: Whether that was enough to finish the board
    mutating func isSolvable(from first: Int) -> Bool {
        isKnown = Array(repeating: false, count: areas.count)
        isKnown[first] = true
        var minesLeft = areas.map { $0.count { isMine[$0] } }

        // Numbers to look at alone, then those that need comparing with others, which is slower
        var queue = [first]
        var unsolved: Set<Int> = []

        while let a = queue.popLast() ?? unsolved.popFirst() {
            let aroundA = areas[a].filter { !isKnown[$0] }
            var found: [Int] = []

            if minesLeft[a] == 0 || minesLeft[a] == aroundA.count {
                found = aroundA
            } else if !queue.isEmpty {
                unsolved.insert(a)
            } else {
                for b in Set(aroundA.flatMap { areas[$0] }) where isKnown[b] && !isMine[b] {
                    let onlyA = aroundA.filter { !areas[b].contains($0) }
                    let onlyB = areas[b].filter { !isKnown[$0] && !aroundA.contains($0) }
                    let extraMines = minesLeft[a] - minesLeft[b]

                    // If one number's own tiles must all be mines, the other's must all be safe
                    if extraMines == onlyA.count || -extraMines == onlyB.count {
                        found += onlyA + onlyB
                    }
                }
            }

            for tile in found where !isKnown[tile] {
                isKnown[tile] = true
                if isMine[tile] {
                    for neighbor in areas[tile] { minesLeft[neighbor] -= 1 }
                }
                queue += areas[tile].filter { isKnown[$0] && !isMine[$0] }
            }
        }

        // The mine counter settles the rest if they're all safe
        let unknown = areas.indices.filter { !isKnown[$0] }
        return unknown.allSatisfy { isMine[$0] } || unknown.allSatisfy { !isMine[$0] }
    }
}
