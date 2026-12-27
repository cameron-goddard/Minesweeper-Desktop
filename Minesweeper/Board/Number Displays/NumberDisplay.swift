//
//  NumberDisplay.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 5/28/22.
//

import SpriteKit

class NumberDisplay: SKNode {

    private let border = SKSpriteNode(texture: ThemeManager.shared.current.borders.borderNumbers)
    let nodeHundreds = SKSpriteNode(texture: ThemeManager.shared.current.numbers.digits[0])
    let nodeTens = SKSpriteNode(texture: ThemeManager.shared.current.numbers.digits[0])
    let nodeOnes = SKSpriteNode(texture: ThemeManager.shared.current.numbers.digits[0])

    init(sceneSize: CGSize, scale: CGFloat) {
        super.init()

        for node in [border, nodeHundreds, nodeTens, nodeOnes] {
            node.anchorPoint = CGPoint(x: 0, y: 1)
            addChild(node)
        }
        updateScale(sceneSize: sceneSize, scale: scale)
    }

    /// Shows a number, stopping at -99 and 999
    func set(value: Int, theme: Theme = ThemeManager.shared.current) {
        let digits = theme.numbers.digits
        let value = min(max(value, -99), 999)

        nodeHundreds.texture = value < 0 ? digits.last : digits[value / 100]
        nodeTens.texture = digits[abs(value) / 10 % 10]
        nodeOnes.texture = digits[abs(value) % 10]
    }

    /// Force update all textures. Called when a theme is changed
    /// - Parameter theme: The theme to update to
    func updateTextures(to theme: Theme) {
        border.texture = theme.borders.borderNumbers
    }

    /// Force update the size of all nodes. Called when the scale setting is changed, or the Zoom button is pressed
    /// - Parameters:
    ///   - sceneSize: The size of the parent scene. Needed for positioning
    ///   - scale: The scale to update to
    func updateScale(sceneSize: CGSize, scale: CGFloat) {
        border.setScale(scale)

        // The digits are 11 pixels wide, with 2 between them
        for (index, node) in [nodeHundreds, nodeTens, nodeOnes].enumerated() {
            node.setScale(scale)
            node.position = CGPoint(x: CGFloat(2 + 13 * index) * scale, y: -2 * scale)
        }
        position.y = sceneSize.height / 2 - 15 * scale
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
