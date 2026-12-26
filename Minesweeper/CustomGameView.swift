//
//  CustomGameView.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 7/2/25.
//

import SwiftUI

struct CustomGameView: View {

    var onDismiss: (@Sendable @MainActor () -> Void)?

    @State private var rows: String = ""
    @State private var columns: String = ""
    @State private var mines: Double = 0

    @State private var rowsError: Bool = false
    @State private var colsError: Bool = false

    /// The number of tiles on the board, or nil if its size isn't valid
    var tileCount: Int? {
        guard let r = Int(rows), let c = Int(columns), Board.sizes.contains(r), Board.sizes.contains(c) else {
            return nil
        }
        return r * c
    }

    /// Leaves at least one tile without a mine
    var maxMines: Int { (tileCount ?? 1) - 1 }

    /// The slider keeps its old value when the board gets smaller
    var mineCount: Int { min(Int(mines), maxMines) }

    var difficultyLabel: String {
        guard let tileCount else { return "Unknown" }

        let ratio = Double(tileCount) / Double(mineCount)

        if ratio < 5 {
            return "Hard"
        } else if ratio < 8 {
            return "Intermediate"
        } else {
            return "Easy"
        }
    }

    var body: some View {
        VStack {
            Form {
                Section {
                    VStack(alignment: .leading) {
                        TextField("Rows", text: $rows, prompt: Text("Rows"))
                            .accessibilityIdentifier("customGame.rows")
                        if rowsError {
                            Text("Rows must be from 1 to \(Board.sizes.upperBound)")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }

                    VStack(alignment: .leading) {
                        TextField("Columns", text: $columns, prompt: Text("Columns"))
                            .accessibilityIdentifier("customGame.columns")
                        if colsError {
                            Text("Columns must be from 1 to \(Board.sizes.upperBound)")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }

                    Slider(value: $mines, in: 0...Double(maxMines)) {
                        Text("\(mineCount) Mines")
                    }
                    .accessibilityIdentifier("customGame.mines")
                } header: {
                    VStack(alignment: .leading) {
                        Text("Custom Game")
                        Text("Difficulty: \(difficultyLabel)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("customGame.difficultyLabel")
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .scrollDisabled(true)

            Divider()

            HStack {
                Button("Random") {
                    rows = String(Int.random(in: 2..<40))
                    columns = String(Int.random(in: 2..<40))
                    mines = Double(Int.random(in: 1...maxMines))
                }
                .accessibilityIdentifier("customGame.random")
                Spacer()
                Button("Cancel") {
                    self.onDismiss?()
                }
                .accessibilityIdentifier("customGame.cancel")
                Button("Generate") {
                    guard tileCount != nil else { return }

                    NotificationCenter.default.post(
                        name: .newCustomGame,
                        object: [
                            Int(rows), Int(columns), mineCount,
                        ], userInfo: nil)

                    self.onDismiss?()
                }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("customGame.generate")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .padding(.top, 12)
            .onChange(of: rows) {
                rowsError = !Board.sizes.contains(Int(rows) ?? 0)
            }
            .onChange(of: columns) {
                colsError = !Board.sizes.contains(Int(columns) ?? 0)
            }
        }
        .frame(width: 350)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("customGameSheet")
    }
}
