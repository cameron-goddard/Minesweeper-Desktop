//
//  StatsViewController.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 8/5/22.
//

import Cocoa
import OrderedCollections

class StatsViewController: NSViewController {

    @IBOutlet weak var tableView: NSTableView!
    @IBOutlet weak var timerField: NSTextField!

    var stats: OrderedDictionary = [
        "3BV": 0,
        "3BV/s": 0.0,
        "Left": 0,
        "Right": 0,
        "Middle": 0,
        "Estimated": 0,
    ]

    var revealStats: Bool = false
    var elapsedTime: TimeInterval = 0
    var total3BV: Int = 0

    override func viewDidLoad() {
        super.viewDidLoad()

        view.wantsLayer = true
        // TODO: Change to default value
        view.layer?.backgroundColor = NSColor(red: 226, green: 226, blue: 226, alpha: 1).cgColor

        NotificationCenter.default.addObserver(
            self, selector: #selector(self.updateStat(_:)), name: .updateStat, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(self.resetStats(_:)), name: .resetStats, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(self.revealStats(_:)), name: .revealStats, object: nil)
    }

    /// Adds to a click count
    @objc func updateStat(_ notification: Notification) {
        for (name, change) in notification.userInfo as! [String: Int] {
            stats[name]! += Double(change)
        }
        tableView.reloadData()
    }

    @objc func revealStats(_ notification: Notification) {
        let info = notification.userInfo as! [String: Int]
        let solved3BV = Double(info["Solved3BV"]!)
        total3BV = info["Total3BV"]!

        stats["3BV"] = solved3BV
        stats["3BV/s"] = solved3BV / elapsedTime
        stats["Estimated"] = elapsedTime * Double(total3BV) / solved3BV

        revealStats = true
        tableView.reloadData()
    }

    @objc func resetStats(_: Notification) {
        for i in 0..<stats.values.count {
            stats.values[i] = 0
        }

        revealStats = false
        tableView.reloadData()
    }
}

extension StatsViewController: GameTimerDelegate {

    func updateTime(_ time: TimeInterval) {
        elapsedTime = time
        timerField.stringValue = GameTimer.format(elapsedTime)

        //        TODO: Add back in
        //        if (elapsedTime.magnitude == 0) {
        //             stats["IOS"] = 0
        //             stats["RQP"] = 0
        //        } else {
        //             stats["IOS"] = Double(round(1000 * log(stats["3BV"]!) / log(elapsedTime.magnitude)) / 1000)
        //             stats["RQP"] = Double(round(1000 * elapsedTime.magnitude / stats["3BV/s"]!) / 1000)
        //        }
    }

}

extension StatsViewController: NSTableViewDataSource {
    func numberOfRows(in tableView: NSTableView) -> Int {
        return stats.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        if tableColumn == tableView.tableColumns[0] {
            guard
                let statsLabelCell = tableView.makeView(
                    withIdentifier: .init(rawValue: "statsLabelCell"),
                    owner: self) as? NSTableCellView
            else { return nil }
            statsLabelCell.textField!.stringValue = stats.elements[row].key
            return statsLabelCell
        } else {
            guard
                let statsValueCell = tableView.makeView(
                    withIdentifier: .init(rawValue: "statsValueCell"),
                    owner: self) as? NSTableCellView
            else { return nil }

            switch stats.elements[row].key {
            case "3BV":
                if revealStats {
                    statsValueCell.textField!.stringValue =
                        "\(Int(stats.elements[row].value))/\(total3BV)"
                } else {
                    statsValueCell.textField!.stringValue = "•/•"
                }
            case "3BV/s", "Estimated":
                if revealStats {
                    let (name, value) = stats.elements[row]
                    let text = name == "Estimated" ? GameTimer.format(value) : String(format: "%.2f", value)
                    // A game that took no time or solved nothing has no speed to show
                    statsValueCell.textField!.stringValue = value.isFinite ? text : "–"
                } else {
                    statsValueCell.textField!.stringValue = "•••"
                }
            case "Left", "Middle", "Right":
                statsValueCell.textField!.stringValue = "\(Int(stats.elements[row].value))"
            default: break
            }

            return statsValueCell
        }
    }
}

extension StatsViewController: NSTableViewDelegate {

}
