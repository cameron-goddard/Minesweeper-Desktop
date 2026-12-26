//
//  ReplayScene.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/26/26.
//

import SpriteKit

/// Plays a replay on the board
@Observable
final class ReplayScene: GameScene {

    let game: Replay.Game

    /// How far into the replay this is
    @ObservationIgnored private(set) var time: TimeInterval

    /// The time for the controls to show
    private(set) var shownTime: TimeInterval
    private(set) var isPlaying = false { didSet { shownTime = time } }
    var playbackSpeed = 1.0

    @ObservationIgnored private var nextEvent = 0
    @ObservationIgnored private var lastUpdate: TimeInterval?
    @ObservationIgnored private let pointer: SKSpriteNode
    @ObservationIgnored private var isMainButtonPressed = false

    override var replay: Replay? {
        get { game.replay }
        set {}
    }

    override var usesQuestionMarks: Bool { game.usesQuestionMarks }

    init(size: CGSize, scale: CGFloat, game: Replay.Game) {
        self.game = game
        time = game.times.lowerBound
        shownTime = time

        let cursor = NSCursor.arrow
        pointer = SKSpriteNode(texture: SKTexture(image: cursor.image))
        pointer.anchorPoint = CGPoint(
            x: cursor.hotSpot.x / cursor.image.size.width, y: 1 - cursor.hotSpot.y / cursor.image.size.height)
        pointer.zPosition = 2

        super.init(
            size: size, scale: scale, rows: game.rows, cols: game.cols, mines: game.minesLayout.count,
            minesLayout: game.minesLayout, difficulty: "Replay")
    }

    override func addNodes() {
        super.addNodes()
        addChild(pointer)
        movePointer()
    }

    override func updateScale(size: CGSize, scale: CGFloat) {
        super.updateScale(size: size, scale: scale)
        movePointer()
    }

    // MARK: - Playback

    func togglePlaying() {
        if time == game.times.upperBound { seek(to: game.times.lowerBound) }
        isPlaying.toggle()
    }

    /// Moves to a time in the replay
    func seek(to newTime: TimeInterval) {
        if newTime < time {
            newGame(restart: true)
            nextEvent = 0
        }
        time = newTime
        let updatesDisplays = !isPlaying || abs(time - shownTime) >= playbackSpeed / 15
        if updatesDisplays { shownTime = time }

        while nextEvent < game.events.count, game.events[nextEvent].time <= time {
            perform(game.events[nextEvent])
            nextEvent += 1
        }

        // Don't let the timer run by itself
        if gameState == .InProgress { gameTimer.stop(at: time) }
        if updatesDisplays, !gameState.isFinished { revealStats() }
        movePointer()
    }

    /// Pauses just after the previous or next click
    func skip(forward: Bool) {
        isPlaying = false
        let releases: [Replay.Action] = [.leftUp, .rightUp, .middleUp]
        let buttons = game.events.filter { $0.action != .move }

        // Letting go of both buttons after a chord counts once
        let clicks = zip(buttons, buttons.dropFirst())
            .filter { releases.contains($0.action) && !releases.contains($1.action) }
            .map(\.0.time)

        if forward {
            seek(to: clicks.first { $0 > time } ?? game.times.upperBound)
        } else {
            seek(to: clicks.last { $0 < time } ?? game.times.lowerBound)
        }
    }

    override func update(_ currentTime: TimeInterval) {
        defer { lastUpdate = currentTime }
        guard isPlaying, let lastUpdate else { return }

        let newTime = min(time + (currentTime - lastUpdate) * playbackSpeed, game.times.upperBound)
        if newTime == game.times.upperBound { isPlaying = false }
        seek(to: newTime)
    }

    override func restartGame(_: Notification) {
        seek(to: game.times.lowerBound)
        isPlaying = true
    }

    /// Does what a mouse event did in the game
    private func perform(_ event: Replay.Event) {
        if gameState.isFinished { return }
        let tile = board.tileAt(r: event.y / 16, c: event.x / 16)

        switch (event.action, mousePress) {
        case (.move, _):
            if pressedTile != nil, let tile, tile != pressedTile { press(tile) }

        case (.leftDown, .middle), (.rightDown, .middle), (.rightDown, .chord):
            break
        case (.leftDown, .right), (.leftDown, .chordReleased),
            (.rightDown, .left), (.rightDown, .chordReleased):
            if mousePress == .right(wasted: true) {
                NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Right": -1])
            }
            mousePress = .chord(bothButtons: true)
            press(tile ?? pressedTile)
        case (.leftDown, _):
            mousePress = .left
            press(tile)
        case (.commandClickDown, _):
            mousePress = .chord(bothButtons: false)
            press(tile)
        case (.middleDown, _):
            mousePress = .middle
            press(tile)
        case (.rightDown, _):
            mousePress = .right(wasted: tile?.state == .Uncovered)
            if let tile { toggleFlag(r: tile.r, c: tile.c) }

        case (.leftUp, .left), (.leftUp, .chord), (.rightUp, .chord(bothButtons: true)), (.middleUp, .middle):
            // Unlike here, a press that starts off the board counts in other programs
            if pressedTile == nil { press(tile) }
            release(on: tile, at: event.time)
        case (.leftUp, .chordReleased), (.rightUp, .chordReleased), (.rightUp, .right):
            mousePress = .none
        default:
            break
        }
    }

    /// Puts the pointer where the last event was
    private func movePointer() {
        let event = game.events[max(nextEvent - 1, 0)]
        let corner = board.tileAt(r: 0, c: 0)!.node.position
        pointer.position = CGPoint(
            x: corner.x + CGFloat(event.x) * scale, y: corner.y - CGFloat(event.y) * scale)
    }

    // MARK: - Input

    override func mouseDown(with event: NSEvent) {
        isMainButtonPressed = mainButton.contains(event.location(in: self))
        if isMainButtonPressed { mainButton.set(state: .HappyPressed) }
    }

    /// Clicking the main button starts a new game, as it does in a normal one
    override func mouseUp(with event: NSEvent) {
        guard isMainButtonPressed else { return }
        if mainButton.contains(event.location(in: self)) {
            NSApp.sendAction(#selector(AppDelegate.closeReplay(_:)), to: nil, from: self)
        } else {
            updateFace()
        }
    }

    override func keyDown(with event: NSEvent) {
        if event.charactersIgnoringModifiers == " " { togglePlaying() }
    }

    override func mouseDragged(with event: NSEvent) {}
    override func mouseMoved(with event: NSEvent) {}
    override func rightMouseDown(with event: NSEvent) {}
    override func rightMouseDragged(with event: NSEvent) {}
    override func rightMouseUp(with event: NSEvent) {}
    override func otherMouseDown(with event: NSEvent) {}
    override func otherMouseDragged(with event: NSEvent) {}
    override func otherMouseUp(with event: NSEvent) {}

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
