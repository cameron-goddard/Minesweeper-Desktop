//
//  Defaults.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/24/25.
//

import Defaults
import Foundation

extension Defaults.Keys {

    enum Game {
        static let difficulty = Key<String>("difficulty", default: "Beginner")
        static let customDifficulty = Key<[Int]>("customDifficulty", default: [-1, -1, -1])
    }

    enum General {
        static let playerName = Key<String>("playerName", default: "")
        static let showPlayerName = Key<Bool>("showPlayerName", default: false)
        static let appearance = Key<Appearance>("appearance", default: .light)
        static let toolbarDifficulty = Key<Bool>("toolbarDifficulty", default: false)
        static let scale = Key<CGFloat>("scale", default: 1.5)
        static let keepOnTop = Key<Bool>("keepOnTop", default: false)
    }

    enum Gameplay {
        static let safeFirstClick = Key<Bool>("safeFirstClick", default: true)
        static let noGuess = Key<Bool>("noGuess", default: false)
        static let flags = Key<Bool>("flags", default: true)
        static let questions = Key<Bool>("questions", default: false)
        static let chording = Key<Bool>("chording", default: true)
        static let saveReplays = Key<Bool>("saveReplays", default: true)
    }

    enum Themes {
        static let theme = Key<String>("theme", default: "Classic")
        static let favorites = Key<[String]>(
            "favorites",
            default: [
                "Classic",
                "Classic Dark",
                "Classic 95",
            ])
    }

    enum Keyboard {
        static let bindings = Key<KeyBindings>("keyBindings", default: KeyBindings())
    }

    enum BestTimes {
        static let bestTimes = Key<[Double]>("bestTimes", default: [-1, -1, -1, -1, -1, -1, -1, -1, -1])
    }
}
