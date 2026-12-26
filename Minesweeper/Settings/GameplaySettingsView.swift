//
//  GameplaySettingsView.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/21/26.
//

import Defaults
import SwiftUI

struct GameplaySettingsView: View {

    @Default(.Gameplay.safeFirstClick) private var safeFirstClick
    @Default(.Gameplay.noGuess) private var noGuess
    @Default(.Gameplay.flags) private var flags
    @Default(.Gameplay.questions) private var questions
    @Default(.Gameplay.chording) private var chording
    @Default(.Gameplay.saveReplays) private var saveReplays

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $safeFirstClick) {
                    Text("Guarantee safe first click")
                    Text("The first tile revealed is never a mine")
                }

                Toggle(isOn: $noGuess) {
                    Text("No-guess mode")
                    Text("Every board can be solved without guessing")
                }
            }

            Section {
                Toggle(isOn: $flags) {
                    Text("Use flags")
                    Text("Right-click a tile to mark it as a mine")
                }

                Toggle(isOn: $questions) {
                    Text("Use question marks")
                    Text("Right-click a flag to change it to a “?”")
                }
                .disabled(!flags)

                Toggle(isOn: $chording) {
                    Text("Chording")
                    Text("Middle-click (or ⌘-click) a number to reveal its neighbors")
                }
                .disabled(!flags)
            }

            Section {
                Toggle(isOn: $saveReplays) {
                    Text("Save replays")
                    Text("Keep a replay of every win that counts toward best times")
                }
            }
        }
        .formStyle(.grouped)
    }
}
