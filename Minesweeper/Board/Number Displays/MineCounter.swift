//
//  MineCounter.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/9/22.
//

import SpriteKit

final class MineCounter: NumberDisplay {

    private(set) var mines: Int

    init(sceneSize: CGSize, scale: CGFloat, mines: Int) {
        self.mines = mines
        super.init(sceneSize: sceneSize, scale: scale)
        set(value: mines)
    }

    override func updateScale(sceneSize: CGSize, scale: CGFloat) {
        super.updateScale(sceneSize: sceneSize, scale: scale)
        position.x = 16 * scale - sceneSize.width / 2
    }

    func increment() {
        mines += 1
        set(value: mines)
    }

    func decrement() {
        mines -= 1
        set(value: mines)
    }

    func reset(mines: Int) {
        self.mines = mines
        set(value: mines)
    }

    /// Force update all textures. Called when a theme is changed
    override func updateTextures(to theme: Theme) {
        super.updateTextures(to: theme)
        set(value: mines, theme: theme)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
