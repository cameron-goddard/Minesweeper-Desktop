//
//  BoardTests.swift
//  MinesweeperTests
//
//  Created by Cameron Goddard on 12/25/26.
//

import Defaults
import Foundation
import Testing

@testable import Minesweeper

@MainActor
@Suite struct BoardTests {

    /// Builds a board from rows of `.` (safe) and `*` (mine) characters
    private func makeBoard(_ art: [String]) -> Board {
        let layout = art.enumerated().flatMap { r, row in
            row.enumerated().filter { $0.element == "*" }.map { (r, $0.offset) }
        }
        return Board(scale: 1, rows: art.count, cols: art[0].count, mines: layout.count, minesLayout: layout)
    }

    private func makeRandomBoard(rows: Int, cols: Int, mines: Int) -> Board {
        Board(scale: 1, rows: rows, cols: cols, mines: mines, minesLayout: nil)
    }

    /// Every tile's value, with the digits 0 to 8 for numbers and `*` for mines
    private func values(of board: Board) -> [String] {
        let digits: [Tile.Value: Character] = [
            .Empty: "0", .One: "1", .Two: "2", .Three: "3", .Four: "4", .Five: "5", .Six: "6", .Seven: "7",
            .Eight: "8", .Mine: "*",
        ]
        return (0..<board.rows).map { r in
            String((0..<board.cols).map { c in digits[board.tileAt(r: r, c: c)!.value] ?? "?" })
        }
    }

    /// Every tile's value worked out from the mine positions alone, in the same form as `values(of:)`
    private func expectedValues(of board: Board) -> [String] {
        let mines = Set(board.minesLayout.map { [$0.0, $0.1] })
        return (0..<board.rows).map { r in
            (0..<board.cols).map { c in
                if mines.contains([r, c]) { return "*" }
                return String(mines.filter { abs($0[0] - r) <= 1 && abs($0[1] - c) <= 1 }.count)
            }.joined()
        }
    }

    // MARK: - Numbers and mines

    @Test func numbersCountAdjacentMines() {
        #expect(values(of: makeBoard(["*..", "...", "..*"])) == ["*10", "121", "01*"])
        #expect(values(of: makeBoard(["***", "*.*", "***"])) == ["***", "*8*", "***"])
        #expect(values(of: makeBoard(["*.*", "...", "*.."])) == ["*2*", "231", "*10"])
    }

    @Test(arguments: [(8, 8, 10), (16, 16, 40), (16, 30, 99), (3, 7, 0)])
    func randomBoardsPlaceEveryMineOnce(rows: Int, cols: Int, mines: Int) {
        let board = makeRandomBoard(rows: rows, cols: cols, mines: mines)

        #expect(board.minesLayout.count == mines)
        #expect(Set(board.minesLayout.map { [$0.0, $0.1] }).count == mines)
        #expect(values(of: board) == expectedValues(of: board))
    }

    // MARK: - 3BV

    @Test(arguments: [
        (["...", ".*.", "..."], 8),
        (["*..", "...", "..."], 1),
        (["..*..", "..*..", "..*.."], 2),
        (["**", "**"], 0),
        (
            ["*.......", "*.......", ".*..*...", "........", "....*...", "...*...*", ".***....", "........"],
            14
        ),
        (
            ["........", ".*..*...", "........", "..*.....", ".......*", ".**...*.", ".*....*.", "....*..."],
            24
        ),
    ])
    func calculates3BV(art: [String], expected: Int) {
        #expect(makeBoard(art).calculate3BV() == expected)
    }

    // MARK: - Safe first click

    @Test(
        .enabled("Needs the safe first click setting on") { Defaults[.Gameplay.safeFirstClick] },
        arguments: [(8, 8, 10), (16, 30, 99), (4, 4, 15)])
    func safeFirstClickNeverHitsAMine(rows: Int, cols: Int, mines: Int) {
        for _ in 0..<50 {
            let board = makeRandomBoard(rows: rows, cols: cols, mines: mines)
            let (r, c) = board.minesLayout[0]

            #expect(!board.revealAt(r: r, c: c, isChord: false))
            #expect(board.tileAt(r: r, c: c)?.state == .Uncovered)
            #expect(board.minesLayout.count == mines)
            #expect(values(of: board) == expectedValues(of: board))
        }
    }

    @Test func openedBoardsKeepTheirLayoutOnTheFirstClick() {
        let board = makeBoard(["*..", "...", "..."])
        #expect(board.revealAt(r: 0, c: 0, isChord: false))
        #expect(board.minesLayout.map { [$0.0, $0.1] } == [[0, 0]])
    }

    // MARK: - Board files

    /// `.mbf` files store columns before rows, unlike everywhere else
    @Test func serializesColumnsBeforeRows() {
        let board = makeBoard(["....*", ".....", "*...."])
        #expect([UInt8](board.serialize()) == [5, 3, 0, 2, 4, 0, 0, 2])
    }

    @Test func serializesMineCountsAbove255() {
        let data = [UInt8](makeRandomBoard(rows: 16, cols: 30, mines: 300).serialize())
        #expect(data.prefix(4) == [30, 16, 1, 44])
        #expect(data.count == 4 + 300 * 2)
    }

    @Test func theLargestBoardCanOpenAllAtOnce() {
        let board = makeRandomBoard(rows: 250, cols: 250, mines: 0)
        #expect(board.calculate3BV() == 1)
        #expect(!board.revealAt(r: 0, c: 0, isChord: false))
        #expect(board.revealedTiles == 250 * 250)
    }

    @Test(arguments: [(8, 8, 10), (16, 30, 300), (250, 250, 62_499), (1, 1, 0)])
    func savedBoardsLoadBackTheSame(rows: Int, cols: Int, mines: Int) throws {
        let board = makeRandomBoard(rows: rows, cols: cols, mines: mines)
        let loaded = try Board.deserialize(board.serialize())
        #expect(loaded.rows == rows)
        #expect(loaded.cols == cols)
        #expect(loaded.minesLayout.elementsEqual(board.minesLayout, by: ==))
    }

    @Test(arguments: [
        [],
        [3, 2, 0],
        [0, 2, 0, 0],  // No columns
        [251, 2, 0, 0],  // Too many columns
        [3, 2, 0, 1],  // Missing its mine
        [3, 2, 0, 1, 0, 0, 1],  // Half a mine too many
        [3, 2, 0, 1, 3, 0],  // A mine past the last column
        [3, 2, 0, 1, 0, 2],  // A mine past the last row
        [3, 2, 0, 2, 1, 1, 1, 1],  // The same mine twice
        [2, 1, 0, 2, 0, 0, 1, 0],  // Nothing but mines
    ])
    func invalidBoardFilesAreRejected(bytes: [Int]) {
        #expect(throws: NSError.self) { try Board.deserialize(Data(bytes.map { UInt8($0) })) }
    }

    @Test func restartingKeepsEveryMineInPlace() {
        let board = makeRandomBoard(rows: 8, cols: 8, mines: 10)
        let before = values(of: board)
        board.reset(restart: true)
        #expect(values(of: board) == before)

        // Safe first click must not move this mine
        let (r, c) = board.minesLayout[0]
        #expect(board.revealAt(r: r, c: c, isChord: false))
    }

    // MARK: - No-guess mode

    @Test(arguments: [
        (["....", "....", "...."], true),
        (["...", "...", ".**"], true),  // Needs only one number at a time
        (["...", "...", "*.*"], true),  // Needs two numbers compared
        (["..*.."], true),  // Needs the mine counter
        (["..", "..", "*.", ".."], false),  // A 50/50
    ])
    func solverOnlyGuessesWhenItMust(art: [String], isSolvable: Bool) {
        var board = NoGuessBoard(rows: art.count, cols: art[0].count)
        board.isMine = art.joined().map { $0 == "*" }
        let solved = board.isSolvable(from: 0)
        #expect(solved == isSolvable)
    }

    @Test(arguments: [(8, 8, 10), (16, 16, 40), (16, 30, 99), (3, 7, 0)])
    func noGuessBoardsOpenAtTheFirstClickAndAreSolvable(rows: Int, cols: Int, mines: Int) {
        for (r, c) in [(0, 0), (rows / 2, cols / 2), (rows - 1, cols - 1)] {
            let board = makeRandomBoard(rows: rows, cols: cols, mines: mines)
            board.setAt(r: 0, c: 1, state: .Flagged)

            #expect(board.generateNoGuess(r: r, c: c))
            #expect(board.isNoGuess)
            #expect(board.minesLayout.count == mines)
            #expect(values(of: board) == expectedValues(of: board))
            #expect(board.tileAt(r: r, c: c)?.value == .Empty)
            #expect(board.tileAt(r: 0, c: 1)?.state == .Flagged)

            var solver = NoGuessBoard(rows: rows, cols: cols)
            for (r, c) in board.minesLayout { solver.isMine[r * cols + c] = true }
            let solved = solver.isSolvable(from: r * cols + c)
            #expect(solved)
        }
    }

    @Test func tooManyMinesForNoGuessLeavesTheBoardAlone() {
        let board = makeRandomBoard(rows: 8, cols: 8, mines: 60)
        let before = values(of: board)

        #expect(!board.generateNoGuess(r: 4, c: 4))
        #expect(!board.isNoGuess)
        #expect(values(of: board) == before)
    }

    @Test func aBlankAreaIsSolvedOnceAllOfItIsOpen() {
        // The two flags split the blank area
        let board = makeBoard(["......*", "......."])
        for r in 0..<2 { board.setAt(r: r, c: 2, state: .Flagged) }
        #expect(board.calculate3BV(solvedOnly: true) == 0)

        #expect(!board.revealAt(r: 0, c: 0, isChord: false))
        #expect(board.calculate3BV(solvedOnly: true) == 0)

        for r in 0..<2 { #expect(!board.revealAt(r: r, c: 2, isChord: false)) }
        #expect(board.calculate3BV(solvedOnly: true) == 1)
    }
}
