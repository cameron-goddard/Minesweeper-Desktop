//
//  BestTimesViewController.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 7/11/25.
//

import Cocoa
import Defaults

final class BestTimesViewController: NSViewController {

    @IBOutlet weak var beginner1Field: NSTextField!
    @IBOutlet weak var beginner2Field: NSTextField!
    @IBOutlet weak var beginner3Field: NSTextField!

    @IBOutlet weak var intermediate1Field: NSTextField!
    @IBOutlet weak var intermediate2Field: NSTextField!
    @IBOutlet weak var intermediate3Field: NSTextField!

    @IBOutlet weak var hard1Field: NSTextField!
    @IBOutlet weak var hard2Field: NSTextField!
    @IBOutlet weak var hard3Field: NSTextField!

    override func viewDidLoad() {
        super.viewDidLoad()
        showBestTimes()
    }

    private func showBestTimes() {
        let fields = [
            beginner1Field, beginner2Field, beginner3Field,
            intermediate1Field, intermediate2Field, intermediate3Field,
            hard1Field, hard2Field, hard3Field,
        ]
        for (field, time) in zip(fields, Defaults[.BestTimes.bestTimes]) {
            field?.stringValue = time == -1 ? "-" : GameTimer.format(time) + " s"
        }
    }

    @IBAction func okButtonPressed(_ sender: NSButton) {
        dismiss(self)
    }

    @IBAction func resetScoresButtonPressed(_ sender: NSButton) {
        Defaults.reset(.BestTimes.bestTimes)
        showBestTimes()
    }
}
