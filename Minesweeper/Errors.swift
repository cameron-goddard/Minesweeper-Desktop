//
//  Errors.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 7/11/25.
//

import Foundation

enum FileError: LocalizedError {
    case invalidBoard
    case invalidReplay
    case invalidTheme
    case duplicateTheme(name: String)

    var errorDescription: String? {
        switch self {
        case .invalidBoard:
            String(localized: "The selected file is not a valid Minesweeper board, or it’s too large.")
        case .invalidReplay:
            String(localized: "The selected file is not a valid Minesweeper replay.")
        case .invalidTheme:
            String(localized: "The selected file is not a valid theme format.")
        case .duplicateTheme(let name):
            String(localized: "A theme named “\(name)” already exists.")
        }
    }
}
