//
//  GameTimer.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/8/22.
//

import Cocoa
import SpriteKit

/// Times a game from its first action to its last.
class GameTimer: NumberDisplay {

    var gameTimer = Timer()
    var startTime: TimeInterval?
    var elapsedTime: TimeInterval = 0

    weak var delegate: GameTimerDelegate?

    override init(sceneSize: CGSize, scale: CGFloat) {
        super.init(sceneSize: sceneSize, scale: scale)
        self.position = CGPoint(
            x: sceneSize.width / 2 - 57 * scale, y: sceneSize.height / 2 - (scale * 15))
    }

    func start(at time: TimeInterval) {
        startTime = time
        gameTimer = Timer.scheduledTimer(
            timeInterval: 1 / 30, target: self, selector: #selector(fire), userInfo: nil,
            repeats: true)
        RunLoop.current.add(gameTimer, forMode: .common)
        self.set(value: 0)
    }

    func stop(at time: TimeInterval? = nil) {
        gameTimer.invalidate()
        if let time { update(at: time) }
    }

    func reset() {
        gameTimer.invalidate()
        startTime = nil
        elapsedTime = 0

        self.set(value: 0)
        delegate?.updateTime(0)
    }

    @objc func fire() {
        update(at: ProcessInfo.processInfo.systemUptime)
    }

    private func update(at time: TimeInterval) {
        guard let startTime else { return }
        let lastSecond = Int(elapsedTime)
        elapsedTime = time - startTime

        // Setting a texture redraws the whole board, so only do it when the digits change
        if Int(elapsedTime) != lastSecond {
            self.set(value: Int(elapsedTime))
        }

        delegate?.updateTime(elapsedTime)
    }

    /// Formats a time for display.
    static func format(_ time: TimeInterval, decimals: Int = 2) -> String {
        let unit = pow(10, Double(decimals))
        return String(format: "%.*f", decimals, (time * unit + 0.000_001).rounded(.down) / unit)
    }

    /// Force update all textures. Called when a theme is changed
    /// - Parameter theme: The theme to update to
    override func updateTextures(to theme: Theme) {
        super.updateTextures(to: theme)
        self.set(value: Int(elapsedTime), theme: theme)
    }

    /// Force update the size of all nodes. Called when the scale setting is changed, or the Zoom button is pressed
    /// - Parameters:
    ///   - sceneSize: The size of the parent scene. Needed for positioning
    ///   - scale: The scale to update to
    override func updateScale(sceneSize: CGSize, scale: CGFloat) {
        super.updateScale(sceneSize: sceneSize, scale: scale)
        self.position = CGPoint(
            x: sceneSize.width / 2 - 57 * scale, y: sceneSize.height / 2 - (scale * 15))
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

@MainActor
protocol GameTimerDelegate: AnyObject {
    func updateTime(_ time: TimeInterval)
}
