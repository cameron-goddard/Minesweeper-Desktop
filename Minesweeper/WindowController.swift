//
//  WindowController.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/24/22.
//

import Cocoa
import Defaults
import SwiftUI

class WindowController: NSWindowController {

    // There is a bug in the way macOS handles adding to NSMenu, see updateThemesMenu
    let themesItem: NSMenuToolbarItem = {
        let item = NSMenuToolbarItem(.toolbarThemesMenuItem, label: "Themes", symbol: "paintbrush")
        item.showsIndicator = false
        return item
    }()

    private var statsWC: NSWindowController = {
        let controller =
            NSStoryboard.main.instantiateController(withIdentifier: "Stats") as! NSWindowController
        let panel = controller.window as! NSPanel
        panel.becomesKeyOnlyIfNeeded = true
        return controller
    }()

    /// The controls for the replay being watched, if any
    private var replayPanel: NSPanel?

    private var appearanceObservation: NSKeyValueObservation?

    var viewController: ViewController {
        self.contentViewController as! ViewController
    }

    override var contentViewController: NSViewController? {
        willSet {
            // Invalidate the game timer before the view controller is killed
            if let gameScene = viewController.getScene() {
                gameScene.gameTimer.stop()
            }
        }
        didSet {
            // Reset the game timer and all stats when a new view controller is created
            if let statsVC = statsWC.contentViewController as? StatsViewController {
                if let gameScene = viewController.getScene() {
                    gameScene.gameTimer.delegate = statsVC
                    gameScene.gameTimer.reset()
                    NotificationCenter.default.post(name: .resetStats, object: nil)
                }
            }
            updateReplayPanel()
        }
    }

    override func windowDidLoad() {
        super.windowDidLoad()

        viewController.getScene()?.gameTimer.delegate = statsWC.contentViewController as? StatsViewController

        NotificationCenter.default.addObserver(
            self, selector: #selector(self.updateFavorites(_:)), name: .updateFavorites,
            object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(self.setTheme(notification:)), name: .setTheme, object: nil)

        appearanceObservation = NSApp.observe(\.effectiveAppearance, options: .initial) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.appearanceChanged() }
        }

        if let zoomButton = window?.standardWindowButton(.zoomButton) {
            zoomButton.target = self
            zoomButton.action = #selector(zoomButtonClicked(_:))
        }

        // Apply persisted "Keep on Top" preference
        if Defaults[.General.keepOnTop] {
            window?.level = .floating
        } else {
            window?.level = .normal
        }
    }

    @objc func zoomButtonClicked(_ sender: Any?) {
        if Defaults[.General.scale] != 2 {
            Defaults[.General.scale] = 2
        } else {
            Defaults[.General.scale] = 1.5
        }
        NotificationCenter.default.post(name: .setScale, object: nil)
    }

    /// Switches between the light and dark Classic themes to match the app's appearance
    private func appearanceChanged() {
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        switch (isDark, ThemeManager.shared.current.name) {
        case (true, "Classic"): applyTheme(named: "Classic Dark")
        case (false, "Classic Dark"): applyTheme(named: "Classic")
        default: break
        }
    }

    @objc func toggleStatsWindow() {
        guard let window, let panel = statsWC.window else { return }

        if panel.isVisible {
            panel.close()
        } else {
            // Open from the right, or to the left if there's no room
            if let screen = (window.screen ?? .main)?.visibleFrame {
                let rightmost = screen.maxX - panel.frame.width
                var x = window.frame.maxX + 25
                if x > rightmost { x = window.frame.minX - 25 - panel.frame.width }
                if x < screen.minX { x = rightmost }
                panel.setFrameTopLeftPoint(NSPoint(x: x, y: window.frame.maxY))
            }
            panel.orderFront(self)
        }
    }

    /// Shows the controls under the window while watching a replay
    private func updateReplayPanel() {
        replayPanel?.close()
        replayPanel = nil
        guard let scene = viewController.getScene() as? ReplayScene, let window else { return }

        let controls = NSHostingController(rootView: ReplayControlsView(scene: scene))
        controls.safeAreaRegions = []
        let panel = NSPanel(contentViewController: controls)
        // The title bar is invisible, but the panel can still be dragged by it
        panel.styleMask = [.titled, .utilityWindow, .fullSizeContentView]
        panel.title = scene.game.replay.fileName
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false

        // Both windows get their sizes from their contents, so lay those out first
        window.layoutIfNeeded()
        panel.setContentSize(panel.contentView!.fittingSize)
        let lowestTop = (window.screen?.visibleFrame.minY ?? 0) + panel.frame.height
        panel.setFrameTopLeftPoint(
            NSPoint(x: window.frame.minX, y: max(window.frame.minY - 10, lowestTop)))

        panel.orderFront(self)
        replayPanel = panel
        scene.togglePlaying()
    }

    @objc func setTheme(sender: NSMenuItem) {
        applyTheme(named: sender.title)
    }

    @objc func setTheme(notification: Notification) {
        applyTheme(named: notification.object as! String)
    }

    private func applyTheme(named name: String) {
        ThemeManager.shared.setCurrent(with: name)
        Defaults[.Themes.theme] = name
        viewController.getScene()?.updateTextures()
        updateThemesMenu()
    }

    @objc func updateFavorites(_: Notification) {
        updateThemesMenu()
    }

    func updateThemesMenu() {
        // There is a bug in the way macOS handles menu updates. When it is fixed,
        // this method should probably just modify the existing menu instead of copying it
        let tempMenu = NSMenu()
        tempMenu.autoenablesItems = false

        let titleItem = tempMenu.addItem(withTitle: "Themes", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        let font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        titleItem.attributedTitle = NSAttributedString(string: "Themes", attributes: [.font: font])

        for theme in ThemeManager.shared.themes {
            if Defaults[.Themes.favorites].contains(theme.name) {
                let menuItem = tempMenu.addItem(
                    withTitle: theme.name, action: #selector(setTheme(sender:)), keyEquivalent: "")
                if ThemeManager.shared.current == ThemeManager.shared.theme(with: theme.name) {
                    menuItem.state = .on
                }
            }
        }
        if !ThemeManager.shared.current.isFavorite {
            tempMenu.addItem(.separator())
            let menuItem = tempMenu.addItem(
                withTitle: ThemeManager.shared.current.name, action: #selector(setTheme(sender:)),
                keyEquivalent: "")
            menuItem.state = .on
        }
        //themesMenu.addItem(.init(title: "Show All...", action: nil, keyEquivalent: ""))
        themesItem.menu = tempMenu
    }
}

extension WindowController: NSToolbarDelegate {
    func toolbar(
        _ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        guard itemIdentifier == .toolbarItemGroup else { return nil }

        updateThemesMenu()

        let statsItem = NSToolbarItem(.toolbarStatsItem, label: "Stats", symbol: "chart.bar")
        statsItem.target = self
        statsItem.action = #selector(toggleStatsWindow)

        let moreItem = NSMenuToolbarItem(.toolbarMoreMenuItem, label: "More", symbol: "ellipsis")
        moreItem.showsIndicator = false
        moreItem.menu = makeMoreMenu()

        let group = NSToolbarItemGroup(itemIdentifier: itemIdentifier)
        group.subitems = [themesItem, statsItem, moreItem]
        return group
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toolbarItemGroup]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toolbarItemGroup]
    }

    private func makeMoreMenu() -> NSMenu {
        let menu = NSMenu()

        func add(_ title: String, _ action: Selector, symbol: String? = nil) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
        }

        menu.addItem(.sectionHeader(title: "Difficulty"))
        for difficulty in ["Beginner", "Intermediate", "Hard"] {
            add(difficulty, #selector(AppDelegate.newGame(_:)))
        }
        add("Custom…", #selector(AppDelegate.customGame(_:)))
        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: "Replays"))
        add("Watch Replay", #selector(AppDelegate.watchReplay(_:)), symbol: "play")
        add("Share Replay…", #selector(AppDelegate.shareReplay(_:)), symbol: "square.and.arrow.up")
        return menu
    }
}

extension NSToolbarItem {
    fileprivate convenience init(_ identifier: Identifier, label: String, symbol: String) {
        self.init(itemIdentifier: identifier)
        self.label = label
        toolTip = label
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        if #available(macOS 26.0, *) {
            self.image = image?.withSymbolConfiguration(.init(scale: .medium))
        } else {
            self.image = image
        }
    }
}

extension NSToolbarItem.Identifier {
    static let toolbarItemGroup = NSToolbarItem.Identifier(rawValue: "ToolbarItemGroup")
    static let toolbarThemesMenuItem = NSToolbarItem.Identifier(rawValue: "ToolbarThemesMenuItem")
    static let toolbarStatsItem = NSToolbarItem.Identifier(rawValue: "ToolbarStatsItem")
    static let toolbarMoreMenuItem = NSToolbarItem.Identifier(rawValue: "ToolbarMoreMenuItem")
}
