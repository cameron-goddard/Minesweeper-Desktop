//
//  CustomGameView.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 7/2/25.
//

import SwiftUI

struct CustomGameView: View {

    let onGenerate: (_ rows: Int, _ cols: Int, _ mines: Int) -> Void
    let onDismiss: () -> Void

    @State private var rows = ""
    @State private var columns = ""
    @State private var mines = 0.0

    @State private var rowsError = false
    @State private var colsError = false

    /// The size of the board, or nil if it isn't valid
    private var boardSize: (rows: Int, cols: Int)? {
        guard let rows = Int(rows), let cols = Int(columns), Board.sizes.contains(rows),
            Board.sizes.contains(cols)
        else { return nil }
        return (rows, cols)
    }

    private var tileCount: Int? { boardSize.map { $0.rows * $0.cols } }

    /// Leaves at least one tile without a mine
    private var maxMines: Int { (tileCount ?? 1) - 1 }

    /// The slider keeps its old value when the board gets smaller
    private var mineCount: Int { min(Int(mines), maxMines) }

    private var difficultyLabel: String {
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
                    let (newRows, newCols) = (Int.random(in: 2..<40), Int.random(in: 2..<40))
                    rows = String(newRows)
                    columns = String(newCols)
                    mines = Double(Int.random(in: 1..<newRows * newCols))
                }
                .accessibilityIdentifier("customGame.random")
                Spacer()
                Button("Cancel", action: onDismiss)
                    .accessibilityIdentifier("customGame.cancel")
                Button("Generate") {
                    guard let boardSize else { return }
                    onGenerate(boardSize.rows, boardSize.cols, mineCount)
                    onDismiss()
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
