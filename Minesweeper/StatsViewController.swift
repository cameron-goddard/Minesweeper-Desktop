//
//  StatsViewController.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 8/5/22.
//

import Cocoa
import OrderedCollections

final class StatsViewController: NSViewController {

    @IBOutlet private weak var tableView: NSTableView!
    @IBOutlet private weak var timerField: NSTextField!

    private(set) var stats: OrderedDictionary = [
        "3BV": 0.0,
        "3BV/s": 0.0,
        "Left": 0.0,
        "Right": 0.0,
        "Middle": 0.0,
        "Estimated": 0.0,
    ]

    /// Whether to show the stats that would give something away during a game
    private(set) var revealStats = false
    private(set) var total3BV = 0
    private var elapsedTime: TimeInterval = 0

    override func viewDidLoad() {
        super.viewDidLoad()

        view.wantsLayer = true
        // Match the table's background
        view.layer?.backgroundColor = NSColor(white: 30 / 255, alpha: 1).cgColor

        NotificationCenter.default.addObserver(
            self, selector: #selector(updateStat(_:)), name: .updateStat, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(resetStats), name: .resetStats, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(revealStats(_:)), name: .revealStats, object: nil)
    }

    /// Adds to a click count
    @objc private func updateStat(_ notification: Notification) {
        for (name, change) in notification.userInfo as! [String: Int] {
            stats[name]! += Double(change)
        }
        tableView.reloadData()
    }

    @objc private func revealStats(_ notification: Notification) {
        let info = notification.userInfo as! [String: Int]
        let solved3BV = Double(info["Solved3BV"]!)
        total3BV = info["Total3BV"]!

        stats["3BV"] = solved3BV
        stats["3BV/s"] = solved3BV / elapsedTime
        stats["Estimated"] = elapsedTime * Double(total3BV) / solved3BV

        revealStats = true
        tableView.reloadData()
    }

    @objc private func resetStats() {
        for name in stats.keys { stats[name] = 0 }
        revealStats = false
        tableView.reloadData()
    }

    /// The text to show for a stat
    private func text(for name: String, value: Double) -> String {
        switch name {
        case "3BV":
            return revealStats ? "\(Int(value))/\(total3BV)" : "•/•"
        case "3BV/s", "Estimated":
            guard revealStats else { return "•••" }
            guard value.isFinite else { return "–" }
            return name == "Estimated" ? GameTimer.format(value) : String(format: "%.2f", value)
        default:
            return "\(Int(value))"
        }
    }
}

extension StatsViewController: GameTimerDelegate {

    func updateTime(_ time: TimeInterval) {
        elapsedTime = time
        timerField.stringValue = GameTimer.format(time)
    }
}

extension StatsViewController: NSTableViewDataSource, NSTableViewDelegate {

    func numberOfRows(in tableView: NSTableView) -> Int {
        stats.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let (name, value) = stats.elements[row]
        let isLabel = tableColumn == tableView.tableColumns[0]

        let identifier = NSUserInterfaceItemIdentifier(isLabel ? "statsLabelCell" : "statsValueCell")
        let cell = tableView.makeView(withIdentifier: identifier, owner: self) as? NSTableCellView
        cell?.textField?.stringValue = isLabel ? name : text(for: name, value: value)
        return cell
    }
}
