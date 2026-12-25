//
//  GameScene.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import Defaults
import GameplayKit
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

class GameScene: SKScene {

    var gameState: GameState = .Unstarted

    var board: Board
    var borders: Borders
    var gameTimer: GameTimer
    var mineCounter: MineCounter
    var mainButton: MainButton

    var rows, cols, mines: Int
    var scale: CGFloat

    let isThemePreview: Bool

    var currentTile: String? = nil
    var isChord = false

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

    init(
        size: CGSize, scale: CGFloat, rows: Int, cols: Int, mines: Int, minesLayout: [(Int, Int)]?,
        isThemePreview: Bool = false
    ) {
        self.rows = rows
        self.cols = cols
        self.mines = mines
        self.scale = scale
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
            // Add a transparent blocker to prevent user interaction in the themes settings window
            let blocker = SKSpriteNode(color: .clear, size: self.size)
            blocker.position = .zero
            blocker.zPosition = 1000
            self.addChild(blocker)

            mineCounter.mines = 7
            gameTimer.elapsedTime = 42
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

    /// Handle game ending logic for the board, main button, and stats
    /// - Parameter won: Whether the player won the game
    func finishGame(won: Bool) {
        NotificationCenter.default.post(name: .revealStats, object: nil)
        selection = .none

        if won {
            gameState = .Won
            board.flagMines()
            mainButton.set(state: .Cool)

            updateBestTimes()
        } else {
            gameState = .Lost
            board.lostGame()
            mainButton.set(state: .Dead)
        }
        gameTimer.stop()
    }

    /// Reveals a tile, or chords on it. Starts the game if it hasn't started, and ends it if this reveal wins or loses
    /// - Parameters:
    ///   - r: The row of the target tile
    ///   - c: The column of the target tile
    ///   - isChord: Whether to chord on the tile instead of revealing it
    func revealTile(r: Int, c: Int, isChord: Bool) {
        if gameState == .Unstarted {
            gameTimer.start()
            gameState = .InProgress
        }

        if board.tileAt(r: r, c: c)?.state == .Flagged {
            mineCounter.increment()
        }

        if board.revealAt(r: r, c: c, isChord: isChord) {
            finishGame(won: false)
        } else if board.revealedTiles == rows * cols - mines {
            finishGame(won: true)
        }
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
            board.setAt(r: r, c: c, state: Defaults[.Gameplay.questions] ? .Question : .Covered)
            mineCounter.increment()
        case .Question:
            board.setAt(r: r, c: c, state: .Covered)
        case .Uncovered:
            break
        }

        NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Effective": 0])
        NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Right": 0])
    }

    /// Update the list of best game times across all difficulties
    private func updateBestTimes() {
        let offset: Int
        switch Defaults[.Game.difficulty] {
        case "Beginner":
            offset = 0
        case "Intermediate":
            offset = 2
        case "Hard":
            offset = 5
        default:
            return
        }

        if gameTimer.elapsedTime < Defaults[.BestTimes.bestTimes][offset]
            || Defaults[.BestTimes.bestTimes][offset] == -1
        {
            Defaults[.BestTimes.bestTimes][offset + 2] = Defaults[.BestTimes.bestTimes][offset + 1]
            Defaults[.BestTimes.bestTimes][offset + 1] = Defaults[.BestTimes.bestTimes][offset]
            Defaults[.BestTimes.bestTimes][offset] = gameTimer.elapsedTime
        } else if gameTimer.elapsedTime < Defaults[.BestTimes.bestTimes][offset + 1]
            || Defaults[.BestTimes.bestTimes][offset + 1] == -1
        {
            Defaults[.BestTimes.bestTimes][offset + 2] = Defaults[.BestTimes.bestTimes][offset + 1]
            Defaults[.BestTimes.bestTimes][offset + 1] = gameTimer.elapsedTime
        } else if gameTimer.elapsedTime < Defaults[.BestTimes.bestTimes][offset + 2]
            || Defaults[.BestTimes.bestTimes][offset + 2] == -1
        {
            Defaults[.BestTimes.bestTimes][offset + 2] = gameTimer.elapsedTime
        }
    }

    /// Handles game reset logic for the board, stats, and number displays
    /// - Parameter restart: Whether the previous board is being replayed
    func newGame(restart: Bool = false) {
        gameState = .Unstarted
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
    override func update(_ currentTime: TimeInterval) {
        // Called before each frame is rendered
    }

    /// Required method
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
