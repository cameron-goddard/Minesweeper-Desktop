//
//  GameScene.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import Defaults
import SpriteKit

enum GameState {
    case Unstarted
    case InProgress
    case Won
    case Lost

    var isFinished: Bool { self == .Won || self == .Lost }
}

enum TileSelection {
    case none
    case at(r: Int, c: Int)
}

/// What the mouse buttons being held down on the board are doing
enum MousePress: Equatable {
    case none
    case left
    /// A right click is wasted if it was on an uncovered tile, where it does nothing
    case right(wasted: Bool)
    /// A chord uses the left and right buttons, or just the left if it's a Command-click
    case chord(bothButtons: Bool)
    /// A chord with the middle button, which ignores the others until it's let go
    case middle
    /// One button of a chord was let go, so letting go of the other does nothing
    case chordReleased
}

class GameScene: SKScene {

    var gameState: GameState = .Unstarted

    var board: Board
    var borders: Borders
    var gameTimer: GameTimer
    var mineCounter: MineCounter
    var mainButton: MainButton

    var rows, cols, mines: Int
    var scale: CGFloat

    /// The name of the difficulty being played
    let difficulty: String

    /// Whether a win is eligible for a best time
    var bestTimeEligible: Bool { !board.loadedBoard && !board.isNoGuess }

    var mousePress: MousePress = .none

    /// The replay of this game, once it's finished
    var replay: Replay?
    
    /// The clicks and pointer movements in this game
    var replayEvents: [Replay.Event] = []
    var usedKeyboard = false

    var enableMarks: Bool { Defaults[.Gameplay.flags] && Defaults[.Gameplay.questions] }
    var enableChords: Bool { Defaults[.Gameplay.flags] && Defaults[.Gameplay.chording] }

    /// The tile drawn as pressed, or nil if nothing is pressed or the press started off the board
    var pressedTile: Tile?

    /// The tile chosen with the keyboard
    var selection: TileSelection = .none {
        didSet {
            switch selection {
            case .none:
                board.selectedPosition = nil
            case .at(let r, let c):
                board.selectedPosition = (r, c)
                lastSelectedPosition = (r, c)
            }
        }
    }

    /// Where the selection last was, so it can come back there after the mouse hides it
    private(set) var lastSelectedPosition: (r: Int, c: Int)?
    
    /// Whether this scene is being used for a theme preview.
    let isThemePreview: Bool

    init(
        size: CGSize, scale: CGFloat, rows: Int, cols: Int, mines: Int, minesLayout: [(Int, Int)]?,
        difficulty: String = "Custom", isThemePreview: Bool = false
    ) {
        self.rows = rows
        self.cols = cols
        self.mines = mines
        self.scale = scale
        self.difficulty = difficulty
        self.isThemePreview = isThemePreview

        borders = Borders(sceneSize: size, scale: scale)
        board = Board(
            scale: scale, rows: rows, cols: cols, mines: mines, minesLayout: minesLayout,
            isThemePreview: isThemePreview)
        mainButton = MainButton(sceneSize: size, scale: scale)
        gameTimer = GameTimer(sceneSize: size, scale: scale)
        mineCounter = MineCounter(sceneSize: size, scale: scale, mines: mines)

        super.init(size: size)

        if !isThemePreview {
            NotificationCenter.default.addObserver(
                self, selector: #selector(self.restartGame(_:)), name: .restartGame, object: nil)
        }
    }

    /// Called when the scene is presented by a view
    /// - Parameter view: The view that is presenting this scene
    override func didMove(to view: SKView) {
        self.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        addNodes()
    }

    /// Creates the game board, number displays, and borders with the current theme. Adds all to this game scene
    func addNodes() {
        self.addChild(borders)
        self.addChild(mainButton)
        self.addChild(mineCounter)
        self.addChild(gameTimer)
        self.addChild(board.node)

        if isThemePreview {
            // Add a transparent blocker to prevent user interaction
            let blocker = SKSpriteNode(color: .clear, size: self.size)
            blocker.position = .zero
            blocker.zPosition = 1000
            self.addChild(blocker)

            mineCounter.mines = 7
            gameTimer.elapsedTime = 42
            gameTimer.set(value: 42)
        }
    }

    /// Force update all game textures. Called when a theme is changed
    /// - Parameter theme: The theme to update to
    func updateTextures(to theme: Theme = ThemeManager.shared.current) {
        borders.updateTextures(to: theme)
        mainButton.updateTextures(to: theme)
        board.updateTextures(to: theme)
        gameTimer.updateTextures(to: theme)
        mineCounter.updateTextures(to: theme)
    }

    /// Force update the size of all nodes. Called when the scale setting is changed, or the Zoom button is pressed
    /// - Parameters:
    ///   - size: The new scene size to adapt to
    ///   - scale: The new scaling for each node
    func updateScale(size: CGSize, scale: CGFloat) {
        self.scale = scale

        borders.updateScale(sceneSize: size, scale: scale)
        mainButton.updateScale(sceneSize: size, scale: scale)
        board.updateScale(scale: scale)
        gameTimer.updateScale(sceneSize: size, scale: scale)
        mineCounter.updateScale(sceneSize: size, scale: scale)
    }

    /// Handle game ending logic for the board, stats, and replay
    /// - Parameters:
    ///   - won: Whether the player won the game
    ///   - time: When the action that ended the game happened
    func finishGame(won: Bool, at time: TimeInterval) {
        gameState = won ? .Won : .Lost
        gameTimer.stop(at: time)
        selection = .none

        revealStats()
        replay = makeReplay()

        if won {
            board.flagMines()
            mineCounter.reset(mines: 0)
            mainButton.set(state: .Cool)

            if bestTimeEligible {
                Defaults[.BestTimes.bestTimes] = Self.addBestTime(
                    gameTimer.elapsedTime, for: difficulty, to: Defaults[.BestTimes.bestTimes])
            }
        } else {
            board.lostGame()
            mainButton.set(state: .Dead)
        }

        // Automatically save the replay if appropriate
        if won, bestTimeEligible, !difficulty.hasSuffix("Custom"), Defaults[.Gameplay.saveReplays] {
            do {
                try replay?.save()
            } catch {
                NSAlert(error: error).runModal()
            }
        }
    }

    /// Shows the stats that a normal game hides until it's finished
    func revealStats() {
        NotificationCenter.default.post(
            name: .revealStats, object: nil,
            userInfo: ["Solved3BV": board.calculate3BV(solvedOnly: true), "Total3BV": board.calculate3BV()])
    }

    /// Reveals a tile unless it's flagged, or chords on it. Starts the game if it hasn't started, and ends it if this
    /// reveal wins or loses
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    ///   - isChord: Whether to chord on the tile instead of revealing it
    ///   - time: When the click or key press happened, from its event
    func revealTile(r: Int, c: Int, isChord: Bool, at time: TimeInterval) {
        var time = time

        if !isChord {
            NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Left": 1])
            if board.tileAt(r: r, c: c)?.state == .Flagged { return }
        }

        if Defaults[.Gameplay.noGuess], board.revealedTiles == 0, !isChord, !board.loadedBoard,
            !board.generateNoGuess(r: r, c: c)
        {
            let alert = NSAlert()
            alert.messageText = "This Board May Need Guessing"
            alert.informativeText = "It has too many mines for no-guess mode."
            alert.runModal()

            // Don't count the time spent reading the alert
            time = ProcessInfo.processInfo.systemUptime
        }

        // A chord can't open anything until something is revealed
        if gameState == .Unstarted, !isChord {
            gameTimer.start(at: time)
            gameState = .InProgress
        }

        if board.revealAt(r: r, c: c, isChord: isChord) {
            finishGame(won: false, at: time)
        } else if board.revealedTiles == rows * cols - mines {
            finishGame(won: true, at: time)
        }
    }

    /// Whether the player can flag this tile. If flags were turned off during a game, the ones on the board can
    /// still be removed
    func canFlag(_ tile: Tile?) -> Bool {
        Defaults[.Gameplay.flags] || tile?.state == .Flagged
    }

    /// Moves a covered tile to flagged, then to a question mark if those are on, then back to covered
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    func toggleFlag(r: Int, c: Int) {
        guard let tile = board.tileAt(r: r, c: c) else { return }

        switch tile.state {
        case .Covered:
            board.setAt(r: r, c: c, state: .Flagged)
            mineCounter.decrement()
        case .Flagged:
            board.setAt(r: r, c: c, state: enableMarks ? .Question : .Covered)
            mineCounter.increment()
        case .Question:
            board.setAt(r: r, c: c, state: .Covered)
        case .Uncovered:
            break
        }

        NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Right": 1])
    }

    /// Adds a winning time to the saved best times, if it's in the top three for its difficulty
    /// - Parameters:
    ///   - time: The winning time in seconds
    ///   - difficulty: The difficulty that was won. Only the three standard ones have best times
    ///   - times: Three times each for Beginner, Intermediate and Hard, fastest first, with -1 for empty places
    /// - Returns: The updated list
    static func addBestTime(_ time: Double, for difficulty: String, to times: [Double]) -> [Double] {
        guard let index = ["Beginner", "Intermediate", "Hard"].firstIndex(of: difficulty) else {
            return times
        }

        var times = times
        let places = index * 3..<index * 3 + 3
        let best = (times[places].filter { $0 != -1 } + [time]).sorted() + [-1, -1]
        times.replaceSubrange(places, with: best.prefix(3))
        return times
    }

    /// Handles game reset logic for the board, stats, and number displays
    /// - Parameter restart: Whether the previous board is being replayed
    func newGame(restart: Bool = false) {
        gameState = .Unstarted
        mousePress = .none
        pressedTile = nil
        replayEvents = []
        usedKeyboard = false
        replay = nil
        updateFace()
        NotificationCenter.default.post(name: .resetStats, object: nil)

        board.reset(restart: restart)
        gameTimer.reset()
        mineCounter.reset(mines: mines)
    }

    /// Called when the previous board should be replayed
    @objc func restartGame(_: Notification) {
        newGame(restart: true)
    }

    /// Required method
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
