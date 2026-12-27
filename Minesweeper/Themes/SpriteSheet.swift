//
//  SpriteSheet.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import SpriteKit

struct SpriteSheet {

    let atlas: SKTexture

    func textureAt(x: Int, y: Int, w: Int, h: Int) -> SKTexture {
        let size = atlas.size()
        let rect = CGRect(
            x: CGFloat(x) / size.width, y: CGFloat(y) / size.height,
            width: CGFloat(w) / size.width, height: CGFloat(h) / size.height)

        let texture = SKTexture(rect: rect, in: atlas)
        texture.filteringMode = .nearest
        return texture
    }
}
