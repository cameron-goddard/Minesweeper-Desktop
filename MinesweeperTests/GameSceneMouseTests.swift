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
    // These skip a test if the owner has turned a setting off, because tests can't change settings
    fileprivate static var needsFlags: Self {
        .enabled("Needs the flags setting on") { Defaults[.Gameplay.flags] }
    }
    fileprivate static var needsChording: Self {
        .enabled("Needs the flags and chording settings on") {
            Defaults[.Gameplay.flags] && Defaults[.Gameplay.chording]
        }
    }
}

@MainActor
@Suite final class GameSceneMouseTests {

    /// Places the mouse can be
    enum Location {
        case tile(Int, Int)
        case mainButton
        case leftBorder
    }

    /// A window that can fake where the pointer is
    private final class PointerWindow: NSWindow {
        var pointer = CGPoint.zero
        override var mouseLocationOutsideOfEventStream: CGPoint { pointer }
    }

    /// A middle or side button event
    private final class OtherMouseEvent: NSEvent {
        var button = 2, location = CGPoint.zero, time: TimeInterval = 0
        override var buttonNumber: Int { button }
        override var locationInWindow: CGPoint { location }
        override var timestamp: TimeInterval { time }
    }

    private let window: PointerWindow
    private let view: SKView
    private let scene: GameScene

    /// An 8×8 game with mines along the top row, where (1, 1) is a 3 and the middle is blank. Three more mines
    /// wall off the safe tile at (7, 7), so opening the blank area can't win
    init() {
        let size = CGSize(width: 24 + 8 * 16, height: 67 + 8 * 16)
        let frame = CGRect(origin: .zero, size: size)

        window = PointerWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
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
        button: Int = 2, at time: TimeInterval = 0
    ) {
        var event = NSEvent.mouseEvent(
            with: type, location: windowPoint(for: location), modifierFlags: modifiers, timestamp: time,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!

        if [.otherMouseDown, .otherMouseUp].contains(type) {
            let other = OtherMouseEvent()
            (other.button, other.location, other.time) = (button, event.locationInWindow, time)
            event = other
        }

        switch type {
        case .mouseMoved: scene.mouseMoved(with: event)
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

    private func windowPoint(for location: Location) -> CGPoint {
        let point: CGPoint
        switch location {
        case .tile(let r, let c):
            let frame = scene.board.tileAt(r: r, c: c)!.node.frame
            point = CGPoint(x: frame.midX, y: frame.midY)
        case .mainButton:
            point = CGPoint(x: scene.mainButton.frame.midX, y: scene.mainButton.frame.midY)
        case .leftBorder:
            point = CGPoint(x: -scene.size.width / 2 + 3, y: 0)
        }

        return view.convert(scene.convertPoint(toView: point), to: nil)
    }

    /// Presses the key for an action, which the owner may have changed
    private func press(_ action: KeyAction) {
        let shortcut = Defaults[.Keyboard.bindings][action]
        scene.keyDown(
            with: NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: shortcut.modifierFlags, timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: "",
                charactersIgnoringModifiers: "", isARepeat: false, keyCode: shortcut.keyCode)!)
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

    @Test(arguments: [Location.mainButton, .leftBorder])
    func draggingOntoTheBoardDoesNothing(from start: Location) {
        send(.leftMouseDown, start)
        send(.leftMouseDragged, .tile(3, 3))
        send(.leftMouseDragged, .tile(3, 3))
        send(.leftMouseDragged, .tile(3, 4))
        #expect(pressedTiles.isEmpty)

        send(.leftMouseUp, .tile(3, 4))
        #expect(scene.gameState == .unstarted)
        #expect(scene.board.revealedTiles == 0)
        #expect(scene.mainButton.state == .happy)
    }

    @Test func lettingGoOfTheMainButtonElsewhereDoesNotLeaveItPressed() {
        send(.leftMouseDown, .mainButton)
        #expect(scene.mainButton.state == .happyPressed)
        send(.leftMouseUp, .leftBorder)
        #expect(scene.mainButton.state == .happy)

        // After a loss, the face goes back to showing the loss
        click(.tile(0, 0))
        #expect(scene.gameState == .lost)
        send(.leftMouseDown, .mainButton)
        send(.leftMouseUp, .tile(3, 3))
        #expect(scene.mainButton.state == .dead)
    }

    @Test func clickingTheMainButtonStartsANewGame() {
        click(.tile(1, 1))
        click(.mainButton)
        #expect(scene.gameState == .unstarted)
    }

    @Test(arguments: [Location.tile(3, 3), .leftBorder])
    func lettingGoOnTheMainButtonDoesNothingIfThePressStartedElsewhere(from start: Location) {
        click(.tile(1, 1))

        send(.leftMouseDown, start)
        send(.leftMouseDragged, .mainButton)
        send(.leftMouseUp, .mainButton)
        #expect(scene.gameState == .inProgress)
        #expect(scene.board.revealedTiles == 1)
        #expect(scene.mainButton.state == .happy)
        #expect(pressedTiles.isEmpty)
        scene.gameTimer.stop()
    }

    @Test func startingOverResetsEverything() {
        let stats = openStats()
        scene.toggleFlag(r: 0, c: 1)
        click(.tile(3, 3))
        send(.leftMouseDown, .tile(0, 0))
        send(.leftMouseUp, .tile(0, 0), at: 73)
        #expect(scene.mainButton.state == .dead)

        scene.newGame(restart: true)
        #expect(scene.gameState == .unstarted)
        #expect(scene.mainButton.state == .happy)
        #expect(scene.gameTimer.elapsedTime == 0)
        #expect(scene.mineCounter.mines == scene.mines)
        #expect(clicks(in: stats) == [0, 0, 0])
    }

    @Test func onlyNewRandomBoardsCountForBestTimes() {
        // The test board counts as a loaded one
        #expect(scene.bestTimeEligible == false)
        scene.newGame()
        #expect(scene.bestTimeEligible == true)
        // Restarting before anything is revealed gives nothing away
        scene.restart()
        #expect(scene.bestTimeEligible == true)
        _ = scene.board.generateNoGuess(r: 0, c: 0)
        #expect(scene.bestTimeEligible == false)
        scene.newGame(restart: true)
        #expect(scene.bestTimeEligible == false)
    }

    /// The real time these tests take is nothing like 12.345 seconds, so only the events' own times can match
    @Test func gamesAreTimedFromTheFirstActionToTheLast() {
        send(.leftMouseDown, .tile(1, 1), at: 99)
        send(.leftMouseUp, .tile(1, 1), at: 100)
        send(.leftMouseDown, .tile(0, 0), at: 112)
        send(.leftMouseUp, .tile(0, 0), at: 112.345)

        #expect(scene.gameState == .lost)
        #expect(abs(scene.gameTimer.elapsedTime - 12.345) < 0.000_001)
        #expect(scene.gameTimer.timer == nil)
    }

    @Test(.needsFlags) func aFinishedGameHasAReplay() throws {
        send(.leftMouseDown, .leftBorder, at: 98)
        // The game ignores this release, so the replay puts it off the board
        send(.leftMouseUp, .tile(2, 2), at: 98.5)
        send(.leftMouseDown, .tile(1, 1), at: 99)
        send(.leftMouseUp, .tile(1, 1), at: 100)
        send(.rightMouseDown, .tile(0, 1), at: 101)
        send(.rightMouseUp, .tile(0, 1), at: 101)
        send(.leftMouseDown, .tile(0, 0), at: 112)
        send(.leftMouseUp, .tile(0, 0), at: 112.3456)

        let replay = try #require(scene.replay)
        #expect(replay.fileName == "Custom 8x8 11 mines 12.34s 3BV 2.rawvf")
        #expect(replay.content.contains("\nTime: 12.345\n"))
        #expect(
            replay.content.hasSuffix(
                """
                Board:
                ********
                00000000
                00000000
                00000000
                00000000
                00000000
                000000**
                000000*0
                Events:
                -2.000 lc 0 3 (-16 42)
                -1.500 lr 0 3 (-16 39)
                -1.000 lc 2 2 (23 23)
                0.000 lr 2 2 (23 23)
                1.000 rc 2 1 (23 7)
                1.000 rr 2 1 (23 7)
                12.000 lc 1 1 (7 7)
                12.345 lr 1 1 (7 7)

                """))

        // Watching it ends the same way, and going back undoes that
        let playback = ReplayScene(size: scene.size, scale: 1, game: try replay.read())
        playback.seek(to: 12.345)
        #expect(playback.gameState == .lost)
        #expect(playback.gameTimer.elapsedTime == 12.345)
        let stats = openStats()
        playback.gameTimer.delegate = stats
        playback.seek(to: 5)
        #expect(stats.revealStats)
        #expect(stats.total3BV == 2)
        #expect(playback.gameState == .inProgress)
        #expect(playback.board.revealedTiles == 1)
        #expect(playback.board.tileAt(r: 0, c: 1)?.state == .flagged)

        // The clicks ended at -1.5, 0, 1 and 12.345
        playback.skip(forward: false)
        playback.skip(forward: false)
        #expect(playback.time == 0)
        playback.skip(forward: true)
        #expect(playback.time == 1)
        playback.skip(forward: true)
        #expect(playback.time == 12.345)
    }

    @Test(.needsFlags) func keysUseThePointerUntilATileIsHighlighted() {
        window.pointer = windowPoint(for: .leftBorder)
        press(.reveal)
        #expect(scene.replayEvents.isEmpty)

        window.pointer = windowPoint(for: .tile(1, 1))
        press(.reveal)
        #expect(state(1, 1) == .uncovered)

        // The arrow keys select the middle tile first
        press(.moveUp)
        press(.flag)
        #expect(state(4, 4) == .flagged)

        // Moving the pointer hides the highlight, which doesn't get in the way of the tile below it
        press(.moveUp)
        window.pointer = windowPoint(for: .tile(3, 4))
        send(.mouseMoved, .tile(3, 4))
        press(.flag)
        #expect(state(3, 4) == .flagged)

        let positions = scene.replayEvents.map { [$0.y / 16, $0.x / 16] }
        #expect(positions == [[1, 1], [1, 1], [4, 4], [4, 4], [3, 4], [3, 4], [3, 4]])
        #expect(scene.usedKeyboard)
        scene.gameTimer.stop()
    }

    @Test(arguments: [(0.29, "0.29"), (9.996, "9.99")])
    func timesAreCutOffAfterHundredths(time: TimeInterval, text: String) {
        #expect(GameTimer.format(time) == text)
    }

    @Test(.needsFlags) func controlClickingFlags() {
        send(.leftMouseDown, .tile(0, 0), modifiers: .control)
        send(.leftMouseUp, .tile(0, 0), modifiers: .control)
        #expect(state(0, 0) == .flagged)
        #expect(scene.mousePress == .none)
        #expect(scene.replayEvents.map(\.action) == [.rightDown, .rightUp])
    }

    // MARK: - Drags that start on the board

    @Test func draggingBetweenTilesRevealsOnlyTheLast() {
        send(.leftMouseDown, .tile(1, 1))
        #expect(pressedTiles == [[1, 1]])
        #expect(scene.mainButton.state == .cautious)

        send(.leftMouseDragged, .tile(1, 2))
        send(.leftMouseDragged, .tile(1, 2))
        #expect(pressedTiles == [[1, 2]])

        send(.leftMouseUp, .tile(1, 2))
        #expect(state(1, 1) == .covered)
        #expect(state(1, 2) == .uncovered)
        #expect(scene.board.revealedTiles == 1)
        #expect(scene.gameState == .inProgress)
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func draggingAChordMovesThePressedTiles() {
        prepareChord()

        // Start on a covered tile, then jump to the revealed 3, whose mines are all flagged
        send(.leftMouseDown, .tile(4, 4), modifiers: .command)
        #expect(pressedTiles == Set((3...5).flatMap { r in (3...5).map { [r, $0] } }))
        send(.leftMouseDragged, .tile(1, 1), modifiers: .command)
        #expect(pressedTiles == [[1, 0], [1, 2], [2, 0], [2, 1], [2, 2]])

        // The chord opens the blank area
        send(.leftMouseUp, .tile(1, 1), modifiers: .command)
        #expect(state(3, 3) == .uncovered)
        #expect(scene.gameState == .inProgress)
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
        #expect(state(1, 1) == .flagged)
        #expect(scene.gameState == .unstarted)
        #expect(scene.mineCounter.mines == scene.mines - 1)

        // It's still a click, just a wasted one
        #expect(clicks(in: stats) == [1, 1, 0])
    }

    @Test func openingABlankAreaKeepsItsFlags() {
        // A number and a blank, both safe
        let flags = [(1, 2), (3, 3)]
        for (r, c) in flags { scene.toggleFlag(r: r, c: c) }
        scene.board.setAt(r: 5, c: 3, state: .question)
        click(.tile(4, 1))
        for (r, c) in flags { #expect(state(r, c) == .flagged) }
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
        #expect(state(3, 3) == .uncovered)
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func aButtonThatStaysDownCanChordAgain() {
        // One flag isn't enough to chord on a 3
        click(.tile(1, 1))
        scene.toggleFlag(r: 0, c: 0)

        send(.leftMouseDown, .tile(4, 4))
        for _ in 0..<2 {
            send(.rightMouseDown, .tile(4, 4))
            send(.rightMouseDragged, .tile(1, 1))
            #expect(pressedTiles == [[0, 1], [0, 2], [1, 0], [1, 2], [2, 0], [2, 1], [2, 2]])
            send(.rightMouseUp, .tile(1, 1))
            #expect(pressedTiles.isEmpty)
        }
        send(.leftMouseUp, .tile(1, 1))
        #expect(scene.board.revealedTiles == 1)
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func theMiddleButtonChords() {
        prepareChord()
        send(.otherMouseDown, .tile(1, 1))
        #expect(pressedTiles == [[1, 0], [1, 2], [2, 0], [2, 1], [2, 2]])
        click(.tile(7, 7))  // The other buttons do nothing until it's let go
        send(.otherMouseUp, .tile(1, 1))
        #expect(state(7, 7) == .covered)
        #expect(state(3, 3) == .uncovered)
        #expect(scene.mousePress == .none)
        scene.gameTimer.stop()
    }

    @Test(.needsChording, arguments: [NSEvent.EventType.otherMouseUp, .rightMouseUp])
    func theRightButtonDoesNothingDuringAMiddleClick(firstUp: NSEvent.EventType) {
        send(.otherMouseDown, .tile(3, 3))
        send(.rightMouseDown, .tile(3, 3))
        send(firstUp, .tile(3, 3))
        send(firstUp == .rightMouseUp ? .otherMouseUp : .rightMouseUp, .tile(3, 3))
        #expect(state(3, 3) == .covered)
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
        #expect(scene.gameState == .lost)
        #expect(scene.mainButton.state == .dead)
    }

    @Test(.needsChording) func chordingOnACoveredTileDoesNothing() {
        for c in 0..<3 { scene.toggleFlag(r: 0, c: c) }
        for location in [Location.tile(1, 1), .tile(0, 0)] {
            send(.leftMouseDown, location, modifiers: .command)
            send(.leftMouseUp, location, modifiers: .command)
        }
        #expect(state(1, 1) == .covered)
        #expect(scene.board.revealedTiles == 0)
        #expect(scene.mineCounter.mines == scene.mines - 3)
        #expect(pressedTiles.isEmpty)
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func aChordOpensQuestionMarks() {
        click(.tile(1, 1))
        for (r, c) in [(0, 0), (0, 1), (1, 0)] { scene.toggleFlag(r: r, c: c) }

        // This is the third mine, so opening it loses
        scene.board.setAt(r: 0, c: 2, state: .question)
        send(.otherMouseDown, .tile(1, 1))
        send(.otherMouseUp, .tile(1, 1))
        #expect(state(0, 2) == .uncovered)
        #expect(scene.gameState == .lost)
        scene.gameTimer.stop()
    }

    @Test(.needsChording) func aChordCannotStartTheGame() {
        let stats = openStats()
        send(.otherMouseDown, .tile(1, 1))
        send(.otherMouseUp, .tile(1, 1))
        #expect(scene.gameState == .unstarted)
        #expect(clicks(in: stats) == [0, 0, 1])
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
        #expect(state(3, 3) == .uncovered)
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
        #expect(state(3, 3) == .uncovered)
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
        click(.tile(7, 7))

        #expect(scene.gameState == .won)
        #expect(scene.mainButton.state == .cool)
        #expect(scene.mineCounter.mines == 0)
        #expect(clicks(in: stats) == [3, 1, 0])
        #expect(stats.stats["3BV"] == 2)
    }

    @Test func aLossEstimatesTheTimeFromTheSolved3BV() {
        let stats = openStats()
        click(.tile(3, 3))
        scene.toggleFlag(r: 7, c: 7)  // Wrong, but it still counts toward the total
        send(.leftMouseDown, .tile(0, 0))
        send(.leftMouseUp, .tile(0, 0), at: 20)

        #expect(scene.gameState == .lost)
        #expect(stats.stats["3BV"] == 1)
        #expect(stats.total3BV == 2)
        #expect(stats.stats["3BV/s"] == 1 / 20.0)
        #expect(stats.stats["Estimated"] == 40)
        #expect(scene.replay?.content.contains("BBBV: 2") == true)
    }
}
