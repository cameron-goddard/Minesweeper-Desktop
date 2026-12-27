//
//  ViewController.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import Cocoa
import Defaults
import SpriteKit

class ViewController: NSViewController {

    @IBOutlet var skView: SKView!
    @IBOutlet var infoBar: NSView!
    @IBOutlet var nameField: NSTextField!

    var difficulty = Defaults[.Game.difficulty]
    let scale = Defaults[.General.scale]

    var loadedBoard: (rows: Int, cols: Int, minesLayout: [(Int, Int)])?
    var replayGame: Replay.Game?
    var rows, cols, mines: Int!

    var difficulties = [
        "Beginner": [8, 8, 10],
        "Intermediate": [16, 16, 40],
        "Hard": [16, 30, 99],
        "Custom": [8, 8, 10],
    ]

    override func viewDidLoad() {
        super.viewDidLoad()

        NotificationCenter.default.addObserver(
            self, selector: #selector(self.setSubtitle(_:)), name: .setSubtitle, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(self.setScale(_:)), name: .setScale, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(self.updateInfoBar), name: .updateInfoBar, object: nil)

        updateInfoBar()

        if let view = self.skView {
            ThemeManager.shared.setCurrent(with: Defaults[.Themes.theme])

            if let replayGame {
                difficulty = "Replay"
                (rows, cols, mines) = (replayGame.rows, replayGame.cols, replayGame.minesLayout.count)
            } else if let loadedBoard {
                (rows, cols, mines) = (loadedBoard.rows, loadedBoard.cols, loadedBoard.minesLayout.count)
            } else {
                if difficulty == "Custom" { difficulties["Custom"] = Defaults[.Game.customDifficulty] }
                rows = difficulties[difficulty]![0]
                cols = difficulties[difficulty]![1]
                mines = difficulties[difficulty]![2]
            }

            // Consider changing fullSizeContentView in the future
            view.setFrameSize(
                NSSize(width: scale * CGFloat(24 + cols * 16), height: scale * CGFloat(67 + rows * 16)))

            let size = skView.frame.size
            let scene =
                replayGame.map { ReplayScene(size: size, scale: scale, game: $0) }
                ?? GameScene(
                    size: size, scale: scale, rows: rows, cols: cols, mines: mines,
                    minesLayout: loadedBoard?.minesLayout, difficulty: difficulty)
            view.presentScene(scene)

            // view.showsFPS = true
            // view.showsNodeCount = true
        }
    }

    override func viewDidAppear() {
        view.window?.makeFirstResponder(skView)
        view.window?.acceptsMouseMovedEvents = true

        if Defaults[.General.toolbarDifficulty] {
            view.window!.subtitle = difficulty
        }
    }

    // SKView passes the left and right buttons onto its scene, but not middle
    override func otherMouseDown(with event: NSEvent) { getScene()?.otherMouseDown(with: event) }
    override func otherMouseDragged(with event: NSEvent) { getScene()?.otherMouseDragged(with: event) }
    override func otherMouseUp(with event: NSEvent) { getScene()?.otherMouseUp(with: event) }

    @objc func setSubtitle(_: Notification) {
        if Defaults[.General.toolbarDifficulty] {
            view.window!.subtitle = difficulty
        } else {
            view.window!.subtitle = ""
        }
    }

    @objc func updateInfoBar() {
        nameField.stringValue = replayGame?.player ?? Defaults[.General.playerName]
        infoBar.isHidden = !Defaults[.General.showPlayerName] || nameField.stringValue.isEmpty
    }

    @objc func setScale(_: Notification) {
        let scale = Defaults[.General.scale]

        let newSize = NSSize(
            width: scale * CGFloat(24 + cols * 16),
            height: scale * CGFloat(67 + rows * 16)
        )
        view.setFrameSize(newSize)
        skView.setFrameSize(newSize)

        if let scene = getScene() {
            scene.size = newSize
            scene.updateScale(size: newSize, scale: scale)
        }
    }

    func getScene() -> GameScene? {
        return skView.scene as? GameScene
    }

    func getBoard() -> Board? {
        return (skView.scene as? GameScene)?.board
    }
}
