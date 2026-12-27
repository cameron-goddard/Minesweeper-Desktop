import XCTest

final class MenuTests: MinesweeperUITestCase {

    func testDifficultyShortcutsResizeWindow() throws {
        try skipUnlessCI()

        app.typeKey("1", modifierFlags: .command)
        let beginner = mainWindow.frame.width

        app.typeKey("2", modifierFlags: .command)
        let intermediate = mainWindow.frame.width

        app.typeKey("3", modifierFlags: .command)
        let hard = mainWindow.frame.width

        XCTAssertLessThan(beginner, intermediate, "Intermediate should be wider than Beginner")
        XCTAssertLessThan(intermediate, hard, "Hard should be wider than Intermediate")
    }
}
