//
//  GameTimer.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/8/22.
//

import SpriteKit

/// Times a game from its first action to its last
final class GameTimer: NumberDisplay {

    private(set) var timer: Timer?
    private(set) var startTime: TimeInterval?
    var elapsedTime: TimeInterval = 0

    weak var delegate: GameTimerDelegate?

    override func updateScale(sceneSize: CGSize, scale: CGFloat) {
        super.updateScale(sceneSize: sceneSize, scale: scale)
        position.x = sceneSize.width / 2 - 57 * scale
    }

    func start(at time: TimeInterval) {
        startTime = time

        let timer = Timer(
            timeInterval: 1 / 30, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        // Keep the timer running during menus, alerts, etc.
        RunLoop.current.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop(at time: TimeInterval? = nil) {
        timer?.invalidate()
        timer = nil
        if let time { update(at: time) }
    }

    func reset() {
        stop()
        startTime = nil
        elapsedTime = 0

        set(value: 0)
        delegate?.updateTime(0)
    }

    @objc private func tick() {
        update(at: ProcessInfo.processInfo.systemUptime)
    }

    private func update(at time: TimeInterval) {
        guard let startTime else { return }
        let lastSecond = Int(elapsedTime)
        elapsedTime = time - startTime

        // Setting a texture redraws the whole board, so only do it when the digits change
        if Int(elapsedTime) != lastSecond { set(value: Int(elapsedTime)) }

        delegate?.updateTime(elapsedTime)
    }

    /// Formats a time for display
    static func format(_ time: TimeInterval, decimals: Int = 2) -> String {
        let unit = pow(10, Double(decimals))
        return String(format: "%.*f", decimals, (time * unit + 0.000_001).rounded(.down) / unit)
    }

    override func updateTextures(to theme: Theme) {
        super.updateTextures(to: theme)
        set(value: Int(elapsedTime), theme: theme)
    }
}

@MainActor
protocol GameTimerDelegate: AnyObject {
    func updateTime(_ time: TimeInterval)
}
