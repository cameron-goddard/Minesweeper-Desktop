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
    @Default(.Gameplay.questions) private var questions
    @Default(.Gameplay.chording) private var chording

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $safeFirstClick) {
                    Text("Guarantee safe first click")
                    Text("The first tile revealed is never a mine")
                }

                // TODO
                Toggle(isOn: .constant(false)) {
                    Text("No guess mode")
                    Text("Every board can be solved without guessing")
                }
                .disabled(true)
            }

            Section {
                Toggle(isOn: $questions) {
                    Text("Use question marks")
                    Text("Right-click a flag to change it to a “?”")
                }

                Toggle(isOn: $chording) {
                    Text("Chording")
                    Text("Middle-click (or ⌘-click) a number to reveal all its neighbors")
                }
            }

            // TODO
            Section {
                Toggle(isOn: .constant(false)) {
                    Text("Save game progress")
                    Text("Resume an unfinished game where you left off")
                }

                Toggle(isOn: .constant(false)) {
                    Text("Keep game history")
                    Text("Keep a record of every finished game")
                }
            }
            .disabled(true)
        }
        .formStyle(.grouped)
    }
}
