//
//  Errors.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 7/11/25.
//

import Foundation

extension NSError {
    static func invalidBoardError() -> NSError {
        return NSError(
            domain: "Invalid Board File",
            code: 0,
            userInfo: [NSLocalizedDescriptionKey: "The selected file is not a valid Minesweeper board, or it's too large."]
        )
    }

    static func invalidReplayError() -> NSError {
        return NSError(
            domain: "Invalid Replay File",
            code: 0,
            userInfo: [NSLocalizedDescriptionKey: "The selected file is not a valid Minesweeper replay."]
        )
    }

    static func duplicateThemeError(named name: String) -> NSError {
        return NSError(
            domain: "Duplicate Theme",
            code: 0,
            userInfo: [NSLocalizedDescriptionKey: "A theme named “\(name)” already exists."]
        )
    }

    static func invalidThemeError() -> NSError {
        return NSError(
            domain: "Invalid Theme",
            code: 0,
            userInfo: [
                NSLocalizedDescriptionKey: "The selected file is not a valid theme format."
            ]
        )
    }
}
