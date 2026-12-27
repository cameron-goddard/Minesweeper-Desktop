//
//  ViewController.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import Cocoa
import Defaults
import SpriteKit

final class ViewController: NSViewController {

    @IBOutlet var skView: SKView!
    @IBOutlet private var infoBar: NSView!
    @IBOutlet private var nameField: NSTextField!

    var loadedBoard: (rows: Int, cols: Int, minesLayout: [(Int, Int)])?
    var replayGame: Replay.Game?

    private(set) var difficulty = Defaults[.Game.difficulty]
    private var rows = 0
    private var cols = 0

    var scene: GameScene? { skView.scene as? GameScene }

    override func viewDidLoad() {
        super.viewDidLoad()

        NotificationCenter.default.addObserver(
            self, selector: #selector(setSubtitle), name: .setSubtitle, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(setScale), name: .setScale, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(updateInfoBar), name: .updateInfoBar, object: nil)

        updateInfoBar()
        ThemeManager.shared.setCurrent(with: Defaults[.Themes.theme])
        presentGame()
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(skView)
        view.window?.acceptsMouseMovedEvents = true
        setSubtitle()
    }

    private func presentGame() {
        let mines: Int
        if let replayGame {
            difficulty = "Replay"
            (rows, cols, mines) = (replayGame.rows, replayGame.cols, replayGame.minesLayout.count)
        } else if let loadedBoard {
            difficulty = "Loaded Custom"
            (rows, cols, mines) = (loadedBoard.rows, loadedBoard.cols, loadedBoard.minesLayout.count)
        } else {
            (rows, cols, mines) = boardLayout(for: difficulty)
        }

        let scale = Defaults[.General.scale]
        let size = boardSize(scale: scale)
        skView.setFrameSize(size)

        let scene =
            replayGame.map { ReplayScene(size: size, scale: scale, game: $0) }
            ?? GameScene(
                size: size, scale: scale, rows: rows, cols: cols, mines: mines,
                minesLayout: loadedBoard?.minesLayout, difficulty: difficulty)
        skView.presentScene(scene)

        // view.showsFPS = true
        // view.showsNodeCount = true
    }

    /// The size of the board at a difficulty, and its number of mines
    private func boardLayout(for difficulty: String) -> (rows: Int, cols: Int, mines: Int) {
        switch difficulty {
        case "Intermediate": return (16, 16, 40)
        case "Hard": return (16, 30, 99)
        case "Custom":
            let custom = Defaults[.Game.customDifficulty]
            return (custom[0], custom[1], custom[2])
        default: return (8, 8, 10)
        }
    }

    /// The size of full board, including borders
    private func boardSize(scale: CGFloat) -> NSSize {
        NSSize(width: scale * CGFloat(24 + cols * 16), height: scale * CGFloat(67 + rows * 16))
    }

    // SKView passes the left and right buttons onto its scene, but not the middle one
    override func otherMouseDown(with event: NSEvent) { scene?.otherMouseDown(with: event) }
    override func otherMouseDragged(with event: NSEvent) { scene?.otherMouseDragged(with: event) }
    override func otherMouseUp(with event: NSEvent) { scene?.otherMouseUp(with: event) }

    // MARK: - Settings

    @objc private func setSubtitle() {
        view.window?.subtitle = Defaults[.General.toolbarDifficulty] ? difficulty : ""
    }

    @objc private func updateInfoBar() {
        nameField.stringValue = replayGame?.player ?? Defaults[.General.playerName]
        infoBar.isHidden = !Defaults[.General.showPlayerName] || nameField.stringValue.isEmpty
    }

    @objc private func setScale() {
        let scale = Defaults[.General.scale]
        let size = boardSize(scale: scale)
        skView.setFrameSize(size)

        scene?.size = size
        scene?.updateScale(size: size, scale: scale)
    }
}
