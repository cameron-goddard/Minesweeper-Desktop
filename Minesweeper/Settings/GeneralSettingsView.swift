//
//  GeneralSettingsView.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/21/26.
//

import Defaults
import SwiftUI

struct GeneralSettingsView: View {

    @Default(.General.playerName) private var playerName
    @Default(.General.showPlayerName) private var showPlayerName
    @Default(.General.appearance) private var appearance
    @Default(.General.scale) private var scale
    @Default(.General.toolbarDifficulty) private var toolbarDifficulty

    var body: some View {
        Form {
            Section {
                HStack(alignment: .top) {
                    Text("Appearance")
                    Spacer()
                    AppearancePicker(selection: $appearance)
                        .accessibilityLabel("Appearance")
                }

                Picker("Scale size", selection: $scale) {
                    Text("Small").tag(CGFloat(1))
                    Text("Medium").tag(CGFloat(1.5))
                    Text("Large").tag(CGFloat(2))
                }
                .onChange(of: scale) {
                    NotificationCenter.default.post(name: .setScale, object: nil)
                }

                Toggle("Show difficulty in toolbar", isOn: $toolbarDifficulty)
                    .onChange(of: toolbarDifficulty) {
                        NotificationCenter.default.post(name: .setSubtitle, object: nil)
                    }
            }
            
            Section {
                TextField("Name", text: $playerName, prompt: Text("Your name"))
                    .onChange(of: playerName) {
                        NotificationCenter.default.post(name: .updateInfoBar, object: nil)
                    }

                Toggle("Show name under board", isOn: $showPlayerName)
                    .disabled(playerName.isEmpty)
                    .onChange(of: showPlayerName) {
                        NotificationCenter.default.post(name: .updateInfoBar, object: nil)
                    }
            }
        }
        .formStyle(.grouped)
    }
}
