//
//  MainButton.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/23/25.
//

import SpriteKit

final class MainButton: SKSpriteNode {

    enum State {
        case happy
        case happyPressed
        case cautious
        case cool
        case dead
    }

    private(set) var state = State.happy

    init(sceneSize: CGSize, scale: CGFloat) {
        let texture = ThemeManager.shared.current.mainButton.happy
        super.init(texture: texture, color: .clear, size: texture.size())

        anchorPoint = CGPoint(x: 0, y: 1)
        name = "Main Button"
        updateScale(sceneSize: sceneSize, scale: scale)
    }

    func set(state: State) {
        self.state = state
        updateTextures(to: ThemeManager.shared.current)
    }

    /// Force update the node's texture. Called when a theme is changed
    /// - Parameter theme: The theme to update to
    func updateTextures(to theme: Theme) {
        texture =
            switch state {
            case .happy: theme.mainButton.happy
            case .happyPressed: theme.mainButton.happyPressed
            case .cautious: theme.mainButton.cautious
            case .cool: theme.mainButton.cool
            case .dead: theme.mainButton.dead
            }
    }

    /// Force update the size of the node. Called when the scale setting is changed, or the Zoom button is pressed
    /// - Parameters:
    ///   - sceneSize: The size of the parent scene. Needed for positioning
    ///   - scale: The scale to update to
    func updateScale(sceneSize: CGSize, scale: CGFloat) {
        setScale(scale)

        // The button is 26 pixels wide
        position = CGPoint(x: -13 * scale, y: sceneSize.height / 2 - 15 * scale)
    }

    /// Required method
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
