//
//  GameSceneMouseTests.swift
//  MinesweeperTests
//
//  Created by Cameron Goddard on 12/25/26.
//

import Defaults
import SpriteKit
import Testing

@testable import Minesweeper

extension Trait where Self == ConditionTrait {
    /// Skips a test if the owner has turned chording off, because tests can't change settings
    fileprivate static var needsChording: Self {
        .enabled("Needs the chording setting on") { Defaults[.Gameplay.chording] }
    }
}

@MainActor
@Suite final class GameSceneMouseTests {

    /// Places the mouse can be
    enum Location {
        case tile(Int, Int)
        case mainButton
        case mineCounter
        case leftBorder
    }

    private let window: NSWindow
    private let view: SKView
    private let scene: GameScene

    /// An 8×8 game with mines along the top row, where (1, 1) is a 3 and the middle is blank. Three more mines
    /// wall off the safe tile at (7, 7), so opening the blank area can't win
    init() {
        let size = CGSize(width: 24 + 8 * 16, height: 67 + 8 * 16)
        let frame = CGRect(origin: .zero, size: size)

        window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        view = SKView(frame: frame)
        window.contentView = view

        let mines = (0..<8).map { (0, $0) } + [(6, 6), (6, 7), (7, 6)]
        scene = GameScene(size: size, scale: 1, rows: 8, cols: 8, mines: mines.count, minesLayout: mines)
        view.presentScene(scene)
    }

    // MARK: - Helpers

    private func send(
        _ type: NSEvent.EventType, _ location: Location, modifiers: NSEvent.ModifierFlags = [],
        button: Int64 = 2, at time: TimeInterval = 0
    ) {
        let point: CGPoint
        switch location {
        case .tile(let r, let c):
            let frame = scene.board.tileAt(r: r, c: c)!.node.frame
            point = CGPoint(x: frame.midX, y: frame.midY)
        case .mainButton:
            point = CGPoint(x: scene.mainButton.frame.midX, y: scene.mainButton.frame.midY)
        case .mineCounter:
            point = CGPoint(x: scene.mineCounter.position.x + 5, y: scene.mineCounter.position.y - 5)
        case .leftBorder:
            point = CGPoint(x: -scene.size.width / 2 + 3, y: 0)
        }

        var event = NSEvent.mouseEvent(
            with: type, location: view.convert(scene.convertPoint(toView: point), to: nil),
            modifierFlags: modifiers, timestamp: time, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1)!

        if [.otherMouseDown, .otherMouseUp].contains(type) {
            // Only a CGEvent can say which button it was
            let cgEvent = event.cgEvent!
            cgEvent.setIntegerValueField(.mouseEventButtonNumber, value: button)
            event = NSEvent(cgEvent: cgEvent)!
        }

        switch type {
        case .leftMouseDown: scene.mouseDown(with: event)
        case .leftMouseDragged: scene.mouseDragged(with: event)
        case .leftMouseUp: scene.mouseUp(with: event)
        case .rightMouseDown: scene.rightMouseDown(with: event)
        case .rightMouseUp: scene.rightMouseUp(with: event)
        case .rightMouseDragged: scene.rightMouseDragged(with: event)
        case .otherMouseDown: scene.otherMouseDown(with: event)
        case .otherMouseUp: scene.otherMouseUp(with: event)
        default: Issue.record("Unsupported event type")
        }
    }

    private func click(_ location: Location) {
        send(.leftMouseDown, location)
        send(.leftMouseUp, location)
    }

    /// Opens the 3 at (1, 1) and flags its mines, so chording on it opens the blank area
    private func prepareChord() {
        click(.tile(1, 1))
        for c in 0..<3 { scene.toggleFlag(r: 0, c: c) }
    }

    private func state(_ r: Int, _ c: Int) -> Tile.State {
        scene.board.tileAt(r: r, c: c)!.state
    }

    /// The tiles that are drawn pressed in
    private var pressedTiles: Set<[Int]> {
        let pressed = ThemeManager.shared.current.tiles.pressed
        let positions = (0..<8).flatMap { r in (0..<8).map { c in [r, c] } }
        return Set(positions.filter { scene.board.tileAt(r: $0[0], c: $0[1])!.node.texture === pressed })
    }

    // MARK: - Drags that start off the board

    @Test(arguments: [Location.mainButton, .mineCounter, .leftBorder])
    func draggingOntoTheBoardDoesNothing(from start: Location) {
        send(.leftMouseDown, start)
        send(.leftMouseDragged, .tile(3, 3))
        send(.leftMouseDragged, .tile(3, 3))
        send(.leftMouseDragged, .tile(3, 4))
        #expect(pressedTiles.isEmpty)

        send(.leftMouseUp, .tile(3, 4))
        #expect(scene.gameState == .Unstarted)
        #expect(scene.board.revealedTiles == 0)
        #expect(scene.mainButton.state == .Happy)
    }

    @Test(arguments: [Location.mainButton, .mineCounter, .leftBorder])
    func draggingOntoTheBoardDoesNothingAfterATileWasClicked(from start: Location) {
        click(.tile(1, 1))
        #expect(scene.board.revealedTiles == 1)

        send(.leftMouseDown, start)
        send(.leftMouseDragged, .tile(3, 3))
        send(.leftMouseDragged, .tile(3, 3))
        #expect(pressedTiles.isEmpty)

        send(.leftMouseUp, .tile(3, 3))
        #expect(scene.board.revealedTiles == 1)
        #expect(scene.gameState == .InProgress)
        scene.gameTimer.stop()
    }

    @Test func lettingGoOfTheMainButtonElsewhereDoesNotLeaveItPressed() {
        send(.leftMouseDown, .mainButton)
        #expect(scene.mainButton.state == .HappyPressed)
        send(.leftMouseUp, .leftBorder)
        #expect(scene.mainButton.state == .Happy)

        // After a loss, the face goes back to showing the loss
        click(.tile(0, 0))
        #expect(scene.gameState == .Lost)
        send(.leftMouseDown, .mainButton)
        send(.leftMouseUp, .tile(3, 3))
        #expect(scene.mainButton.state == .Dead)
    }

    @Test func clickingTheMainButtonStartsANewGame() {
        click(.tile(1, 1))
        click(.mainButton)
        #expect(scene.gameState == .Unstarted)
        #expect(scene.board.revealedTiles == 0)
        #expect(scene.mainButton.state == .Happy)
    }

    @Test(arguments: [Location.tile(3, 3), .mineCounter, .leftBorder])
    func lettingGoOnTheMainButtonDoesNothingIfThePressStartedElsewhere(from start: Location) {
        click(.tile(1, 1))

        send(.leftMouseDown, start)
        send(.leftMouseDragged, .mainButton)
        send(.leftMouseUp, .mainButton)
        #expect(scene.gameState == .InProgress)
        #expect(scene.board.revealedTiles == 1)
        #expect(scene.mainButton.state == .Happy)
        #expect(pressedTiles.isEmpty)
        scene.gameTimer.stop()
    }

    @Test func loadedAndRestartedBoardsAreKeptOutOfBestTimes() {
        // The test board counts as a loaded one
        #expect(!scene.countsForBestTimes)
        scene.newGame()
        #expect(scene.countsForBestTimes)
        scene.newGame(restart: true)
        #expect(!scene.countsForBestTimes)
    }

    /// The real time these tests take is nothing like 12.345 seconds, so only the events' own times can match
    @Test(.needsChording, arguments: [NSEvent.EventType.leftMouseUp, .rightMouseUp])
    func gamesAreTimedFromTheFirstActionToTheLast(lastEvent: NSEvent.EventType) {
        send(.leftMouseDown, .tile(1, 1), at: 99)
        send(.leftMouseUp, .tile(1, 1), at: 100)

        if lastEvent == .leftMouseUp {
            send(.leftMouseDown, .tile(0, 0), at: 112)
            send(.leftMouseUp, .tile(0, 0), at: 112.345)
        } else {
            // Chord on the 3 with three wrong flags
            for (r, c) in [(1, 0), (2, 0), (2, 1)] { scene.toggleFlag(r: r, c: c) }
            send(.leftMouseDown, .tile(1, 1), at: 112)
            send(.rightMouseDown, .tile(1, 1), at: 112)
            send(.rightMouseUp, .tile(1, 1), at: 112.345)
        }

        #expect(scene.gameState == .Lost)
        #expect(abs(scene.gameTimer.elapsedTime - 12.345) < 0.000_001)
        #expect(!scene.gameTimer.gameTimer.isValid)

        let digits = ThemeManager.shared.current.numbers.digits
        #expect(scene.gameTimer.nodeTens.texture === digits[1])
        #expect(scene.gameTimer.nodeOnes.texture === digits[2])
    }

    @Test(arguments: [
        (0, "0.00"), (0.29, "0.29"), (9.996, "9.99"), (10, "10.00"), (59.999, "59.99"), (123.456, "123.45"),
    ])
    func timesAreCutOffAfterHundredths(time: TimeInterval, text: String) {
        #expect(GameTimer.format(time) == text)
    }

    @Test func newGameClearsTheLastTime() {
        scene.gameTimer.elapsedTime = 73
        scene.newGame()
        #expect(scene.gameTimer.elapsedTime == 0)
    }

    // MARK: - Drags that start on the board

    @Test(arguments: [NSEvent.ModifierFlags(), .command])
    func lettingGoOffTheBoardCancelsThePress(modifiers: NSEvent.ModifierFlags) {
        send(.leftMouseDown, .tile(3, 3), modifiers: modifiers)
        send(.leftMouseUp, .leftBorder, modifiers: modifiers)
        #expect(scene.gameState == .Unstarted)
        #expect(scene.mainButton.state == .Happy)
        #expect(pressedTiles.isEmpty)
        #expect(scene.mousePress == .none)
    }

    @Test func draggingBetweenTilesRevealsOnlyTheLast() {
        send(.leftMouseDown, .tile(1, 1))
        #expect(pressedTiles == [[1, 1]])
        #expect(scene.mainButton.state == .Cautious)

        send(.leftMouseDragged, .tile(1, 2))
        send(.leftMouseDragged, .tile(1, 2))
        #expect(pressedTiles == [[1, 2]])

        send(.leftMouseUp, .tile(1, 2))
        #expect(state(1, 1) == .Covered)
        #expect(state(1, 2) == .Uncovered)
        #expect(scene.board.revealedTiles == 1)
        #expect(scene.gameState == .InProgress)
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func draggingAChordMovesThePressedTiles() {
        prepareChord()

        // Start on a covered tile, then drag to the revealed 3, whose mines are all flagged
        send(.leftMouseDown, .tile(1, 3), modifiers: .command)
        #expect(pressedTiles.contains([2, 4]))
        for c in [2, 2, 1, 1] { send(.leftMouseDragged, .tile(1, c), modifiers: .command) }
        #expect(pressedTiles == [[1, 0], [1, 2], [2, 0], [2, 1], [2, 2]])

        // The chord opens the blank area
        send(.leftMouseUp, .tile(1, 1), modifiers: .command)
        #expect(state(3, 3) == .Uncovered)
        #expect(scene.gameState == .InProgress)
        #expect(pressedTiles.isEmpty)
        scene.gameTimer.stop()
    }

    // MARK: - Flags

    @Test func leftClickingAFlagDoesNothing() {
        let stats = openStats()
        scene.toggleFlag(r: 1, c: 1)

        send(.leftMouseDown, .tile(1, 1))
        #expect(pressedTiles.isEmpty)
        send(.leftMouseUp, .tile(1, 1))
        #expect(state(1, 1) == .Flagged)
        #expect(scene.gameState == .Unstarted)
        #expect(scene.mineCounter.mines == scene.mines - 1)

        // It's still a click, just a wasted one
        #expect(clicks(in: stats) == [1, 1, 0])
    }

    @Test func openingABlankAreaKeepsItsFlags() {
        // A number and a blank, both safe
        let flags = [(1, 2), (3, 3)]
        for (r, c) in flags { scene.toggleFlag(r: r, c: c) }
        click(.tile(4, 1))
        for (r, c) in flags { #expect(state(r, c) == .Flagged) }
        #expect(scene.board.revealedTiles == 50)
        #expect(scene.mineCounter.mines == scene.mines - 2)
        scene.gameTimer.stop()
    }

    // MARK: - Number displays

    @Test func numberDisplaysStopAtTheirLimits() {
        let digits = ThemeManager.shared.current.numbers.digits
        func shows(_ display: NumberDisplay, _ expected: [SKTexture?]) -> Bool {
            [display.nodeHundreds, display.nodeTens, display.nodeOnes].map(\.texture) == expected
        }

        scene.gameTimer.start(at: 100)
        scene.gameTimer.stop(at: 1100.5)
        #expect(shows(scene.gameTimer, [digits[9], digits[9], digits[9]]))
        #expect(scene.gameTimer.elapsedTime == 1000.5)

        scene.mineCounter.set(value: 1500)
        #expect(shows(scene.mineCounter, [digits[9], digits[9], digits[9]]))
        scene.mineCounter.set(value: -100)
        #expect(shows(scene.mineCounter, [digits.last, digits[9], digits[9]]))
    }

    // MARK: - Chords

    @Test(.needsChording, arguments: [NSEvent.EventType.leftMouseDown, .rightMouseDown])
    func eitherButtonOfAChordCanStartOffTheBoard(first: NSEvent.EventType) {
        prepareChord()
        send(first, .leftBorder)
        send(first == .leftMouseDown ? .rightMouseDown : .leftMouseDown, .tile(1, 1))
        send(.leftMouseUp, .tile(1, 1))
        send(.rightMouseUp, .tile(1, 1))
        #expect(state(3, 3) == .Uncovered)
        scene.gameTimer.stop()
    }

    @Test func restartingClearsTheFace() {
        click(.tile(0, 0))
        #expect(scene.mainButton.state == .Dead)
        scene.newGame(restart: true)
        #expect(scene.mainButton.state == .Happy)
    }

    @Test(.needsChording) func aButtonThatStaysDownCanChordAgain() {
        prepareChord()
        send(.leftMouseDown, .tile(1, 1))
        for _ in 0..<2 {
            send(.rightMouseDown, .tile(1, 2))
            #expect(pressedTiles == [[0, 3], [1, 2], [1, 3], [2, 1], [2, 2], [2, 3]])
            send(.rightMouseUp, .tile(1, 2))
            #expect(pressedTiles.isEmpty)
        }
        send(.leftMouseUp, .tile(1, 2))
        #expect(state(1, 2) == .Covered)
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func theMiddleButtonChords() {
        prepareChord()
        send(.otherMouseDown, .tile(1, 1))
        #expect(pressedTiles == [[1, 0], [1, 2], [2, 0], [2, 1], [2, 2]])
        send(.otherMouseUp, .tile(1, 1))
        #expect(state(3, 3) == .Uncovered)
        #expect(pressedTiles.isEmpty)

        // It was a whole chord, so the next left click is an ordinary one
        click(.tile(7, 7))
        #expect(state(7, 7) == .Uncovered)
    }

    @Test(.needsChording, arguments: [NSEvent.EventType.otherMouseUp, .rightMouseUp])
    func theRightButtonDoesNothingDuringAMiddleClick(firstUp: NSEvent.EventType) {
        send(.otherMouseDown, .tile(3, 3))
        send(.rightMouseDown, .tile(3, 3))
        send(firstUp, .tile(3, 3))
        send(firstUp == .rightMouseUp ? .otherMouseUp : .rightMouseUp, .tile(3, 3))
        #expect(state(3, 3) == .Covered)
        #expect(scene.mousePress == .none)
        scene.gameTimer.stop()
    }

    @Test func otherMouseButtonsDoNothing() {
        prepareChord()
        send(.otherMouseDown, .tile(1, 1), button: 3)
        send(.otherMouseUp, .tile(1, 1), button: 3)
        #expect(scene.board.revealedTiles == 1)
        scene.gameTimer.stop()
    }

    @Test(.needsChording, arguments: [NSEvent.EventType.leftMouseUp, .rightMouseUp])
    func losingWithAChordShowsTheLoss(firstUp: NSEvent.EventType) {
        click(.tile(1, 1))
        for (r, c) in [(1, 0), (2, 0), (2, 1)] { scene.toggleFlag(r: r, c: c) }
        send(.leftMouseDown, .tile(1, 1))
        send(.rightMouseDown, .tile(1, 1))
        send(firstUp, .tile(1, 1))
        send(firstUp == .leftMouseUp ? .rightMouseUp : .leftMouseUp, .tile(1, 1))
        #expect(scene.gameState == .Lost)
        #expect(scene.mainButton.state == .Dead)
    }

    @Test(.needsChording) func chordingOnACoveredTileDoesNothing() {
        for c in 0..<3 { scene.toggleFlag(r: 0, c: c) }
        for location in [Location.tile(1, 1), .tile(0, 0)] {
            send(.leftMouseDown, location, modifiers: .command)
            send(.leftMouseUp, location, modifiers: .command)
        }
        #expect(state(1, 1) == .Covered)
        #expect(scene.board.revealedTiles == 0)
        #expect(scene.mineCounter.mines == scene.mines - 3)
        #expect(pressedTiles.isEmpty)
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func aChordOpensQuestionMarks() {
        click(.tile(1, 1))
        for (r, c) in [(0, 0), (0, 1), (1, 0)] { scene.toggleFlag(r: r, c: c) }

        // This is the third mine, so opening it loses
        scene.board.setAt(r: 0, c: 2, state: .Question)
        send(.otherMouseDown, .tile(1, 1))
        send(.otherMouseUp, .tile(1, 1))
        #expect(state(0, 2) == .Uncovered)
        #expect(scene.gameState == .Lost)
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func aChordCannotStartTheGame() {
        let stats = openStats()
        send(.otherMouseDown, .tile(1, 1))
        send(.otherMouseUp, .tile(1, 1))
        #expect(scene.gameState == .Unstarted)
        #expect(clicks(in: stats) == [0, 0, 1])
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func draggingAChordQuicklyLeavesNoTilesPressed() {
        send(.leftMouseDown, .tile(1, 1))
        send(.rightMouseDown, .tile(1, 1))
        send(.rightMouseDragged, .tile(4, 4))
        #expect(pressedTiles == Set((3...5).flatMap { r in (3...5).map { [r, $0] } }))
        send(.rightMouseUp, .tile(4, 4))
        send(.leftMouseUp, .tile(4, 4))
        #expect(pressedTiles.isEmpty)
        scene.gameTimer.stop()
    }

    // MARK: - Stats

    /// Opens a Stats panel for the test's game. Call this inside the test, because it hears about every game
    private func openStats() -> StatsViewController {
        let window = NSStoryboard.main!.instantiateController(withIdentifier: "Stats") as! NSWindowController
        let stats = window.contentViewController as! StatsViewController
        stats.loadViewIfNeeded()
        scene.gameTimer.delegate = stats
        return stats
    }

    private func clicks(in stats: StatsViewController) -> [Double?] {
        ["Left", "Right", "Middle"].map { stats.stats[$0] }
    }

    @Test(
        .needsChording, arguments: [NSEvent.EventType.leftMouseDown, .rightMouseDown],
        [NSEvent.EventType.leftMouseUp, .rightMouseUp])
    func aChordCountsAsOneClick(first: NSEvent.EventType, firstUp: NSEvent.EventType) {
        let stats = openStats()
        prepareChord()

        send(first, .tile(1, 1))
        send(first == .leftMouseDown ? .rightMouseDown : .leftMouseDown, .tile(1, 1))
        send(firstUp, .tile(1, 1))
        #expect(state(3, 3) == .Uncovered)
        let revealed = scene.board.revealedTiles

        // Letting go of the other button does nothing, even over a covered tile
        send(firstUp == .leftMouseUp ? .rightMouseUp : .leftMouseUp, .tile(7, 7))
        #expect(scene.board.revealedTiles == revealed)
        #expect(clicks(in: stats) == [1, 3, 1])
        #expect(scene.mousePress == .none)
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func flaggingAMineThenSlidingToAChordCountsBoth() {
        let stats = openStats()
        click(.tile(1, 1))
        for c in 0..<2 { scene.toggleFlag(r: 0, c: c) }

        send(.rightMouseDown, .tile(0, 2))
        send(.rightMouseDragged, .tile(1, 1))
        send(.leftMouseDown, .tile(1, 1))
        send(.leftMouseUp, .tile(1, 1))
        #expect(state(3, 3) == .Uncovered)
        #expect(clicks(in: stats) == [1, 3, 1])
        scene.gameTimer.stop()
    }

    @Test func themePreviewsAreKeptOutOfTheStats() {
        let stats = openStats()
        _ = GameScene(
            size: scene.size, scale: 1, rows: 8, cols: 8, mines: 1, minesLayout: [(0, 0)],
            isThemePreview: true)
        #expect(stats.stats.values.allSatisfy { $0 == 0 })
    }

    @Test func aWinSolvesAllOfThe3BV() {
        let stats = openStats()
        click(.tile(3, 3))
        click(.tile(3, 3))  // Wasted, but still a click
        scene.toggleFlag(r: 0, c: 0)
        send(.leftMouseDown, .tile(7, 7))
        send(.leftMouseUp, .tile(7, 7), at: 9.996)

        #expect(scene.gameState == .Won)
        #expect(clicks(in: stats) == [3, 1, 0])
        #expect(stats.stats["3BV"] == 2)
        #expect(stats.total3BV == 2)
        #expect(stats.stats["3BV/s"] == 2 / 9.996)
        #expect(stats.stats["Estimated"] == 9.996)
    }

    @Test func aLossEstimatesTheTimeFromTheSolved3BV() {
        let stats = openStats()
        click(.tile(3, 3))
        scene.toggleFlag(r: 7, c: 7)  // Wrong, but it still counts toward the total
        send(.leftMouseDown, .tile(0, 0))
        send(.leftMouseUp, .tile(0, 0), at: 20)

        #expect(scene.gameState == .Lost)
        #expect(stats.stats["3BV"] == 1)
        #expect(stats.total3BV == 2)
        #expect(stats.stats["3BV/s"] == 1 / 20.0)
        #expect(stats.stats["Estimated"] == 40)
    }
}
