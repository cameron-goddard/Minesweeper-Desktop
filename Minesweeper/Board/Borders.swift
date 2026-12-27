//
//  Borders.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/21/25.
//

import SpriteKit

final class Borders: SKNode {

    typealias Texture = KeyPath<Theme.Borders, SKTexture>

    private var nodes: [(node: SKSpriteNode, texture: Texture)] = []

    init(sceneSize: CGSize, scale: CGFloat) {
        super.init()
        updateScale(sceneSize: sceneSize, scale: scale)
    }

    /// Force update border textures. Called when a theme is changed
    /// - Parameter theme: The theme to update to
    func updateTextures(to theme: Theme) {
        for (node, texture) in nodes { node.texture = theme.borders[keyPath: texture] }
    }

    /// Force update the size of all nodes. Called when the scale setting is changed, or the Zoom button is pressed
    /// - Parameters:
    ///   - sceneSize: The size of the parent scene. Needed for positioning
    ///   - scale: The scale to update to
    func updateScale(sceneSize: CGSize, scale: CGFloat) {
        removeAllChildren()
        nodes = []

        let (width, height) = (sceneSize.width, sceneSize.height)
        let (left, right) = (-width / 2, width / 2)
        let (top, bottom) = (height / 2, -height / 2)

        // The tops of the middle and bottom borders
        let middle = top - 44 * scale
        let base = bottom + 12 * scale

        /// Adds a node with its top left corner at a point
        func add(
            _ texture: Texture, x: CGFloat, y: CGFloat, width: CGFloat? = nil, height: CGFloat? = nil,
            zPosition: CGFloat = 0
        ) {
            let node = SKSpriteNode(texture: ThemeManager.shared.current.borders[keyPath: texture])
            node.anchorPoint = CGPoint(x: 0, y: 1)
            node.position = CGPoint(x: x, y: y)
            node.size = CGSize(
                width: width ?? node.size.width * scale, height: height ?? node.size.height * scale)
            node.zPosition = zPosition
            addChild(node)
            nodes.append((node, texture))
        }

        // Behind the displays
        add(\.filler, x: left, y: top, width: width, height: 66 * scale)

        add(\.cornerTopLeft, x: left, y: top, zPosition: 2)
        add(\.cornerTopRight, x: right - 12 * scale, y: top, zPosition: 2)

        add(\.borderTop, x: left, y: top, width: width)
        add(\.borderMiddle, x: left, y: middle, width: width, zPosition: 2)
        add(\.borderBottom, x: left, y: base, width: width)

        add(\.cornerMiddleLeft, x: left, y: middle, zPosition: 3)
        add(\.cornerMiddleRight, x: right - 11 * scale, y: middle, zPosition: 3)

        add(\.borderTopLeft, x: left, y: top, height: top - middle)
        add(\.borderTopRight, x: right - 12 * scale, y: top, height: top - middle)
        add(\.borderLeft, x: left, y: middle, height: middle - bottom)
        add(\.borderRight, x: right - 12 * scale, y: middle, height: middle - bottom)

        add(\.cornerBottomLeft, x: left, y: base)
        add(\.cornerBottomRight, x: right - 12 * scale, y: base)

        // The pixel where the middle right corner meets the right border
        add(\.filler, x: right - 12 * scale, y: middle - 10 * scale, zPosition: 4)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
