//
//  BestTimesTests.swift
//  MinesweeperTests
//
//  Created by Cameron Goddard on 12/25/26.
//

import Testing

@testable import Minesweeper

@MainActor
@Suite struct BestTimesTests {

    private let empty = [Double](repeating: -1, count: 9)

    @Test func eachDifficultyKeepsItsOwnTopThree() {
        var times = empty
        for time in [50.0, 40, 60, 45] { times = GameScene.addBestTime(time, for: "Intermediate", to: times) }
        for time in [9.0, 7, 8, 10] { times = GameScene.addBestTime(time, for: "Beginner", to: times) }
        times = GameScene.addBestTime(200, for: "Hard", to: times)

        #expect(times == [7, 8, 9, 40, 45, 50, 200, -1, -1])
    }

    @Test(arguments: ["Custom", "Loaded Custom", ""])
    func otherDifficultiesNeverCount(difficulty: String) {
        #expect(GameScene.addBestTime(1, for: difficulty, to: empty) == empty)
    }
}
