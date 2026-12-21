//
//  WindowController.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/24/22.
//

import Cocoa
import Defaults

class WindowController: NSWindowController {

    @IBOutlet weak var toolbar: NSToolbar!

    // There is a bug in the way macOS handles adding to NSMenu, see updateThemesMenu
    let themesItem: NSMenuToolbarItem = {
        let item = NSMenuToolbarItem(itemIdentifier: .toolbarThemesMenuItem)
        item.label = "Themes"
        item.toolTip = "Themes"
        item.image = .toolbarSymbol("paintbrush", accessibilityDescription: "Themes")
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
        }
    }

    override func windowDidLoad() {
        super.windowDidLoad()

        NotificationCenter.default.addObserver(
            self, selector: #selector(self.updateFavorites(_:)), name: .updateFavorites,
            object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(self.setTheme(notification:)), name: .setTheme, object: nil)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(interfaceThemeChanged), name: .appleInterfaceThemeChanged,
            object: nil)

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

    @objc func interfaceThemeChanged() {
        if Defaults[.General.appearance] != "System" {
            return
        }

        if UserDefaults.standard.string(forKey: "AppleInterfaceStyle") != nil {
            if ThemeManager.shared.current.name == "Classic" {
                ThemeManager.shared.setCurrent(with: "Classic Dark")
                Defaults[.Themes.theme] = "Classic Dark"
            }
        } else {
            if ThemeManager.shared.current.name == "Classic Dark" {
                ThemeManager.shared.setCurrent(with: "Classic")
                Defaults[.Themes.theme] = "Classic"
            }
        }

        if let gameScene = viewController.getScene() {
            gameScene.updateTextures()
        }
        updateThemesMenu()
    }

    @objc func toggleStatsWindow() {
        if let statsVC = statsWC.contentViewController as? StatsViewController {
            if let gameScene = viewController.getScene() {
                gameScene.gameTimer.delegate = statsVC
            }
        }

        if statsWC.window!.isVisible {
            statsWC.window?.close()
            statsWC.dismissController(self)
        } else {
            statsWC.window?.orderFront(self)
            // TODO: Handle edge cases for screen edge
            let x = self.window!.frame.origin.x + self.window!.frame.width + 25
            let y = self.window!.frame.origin.y + self.window!.frame.height
            statsWC.window!.setFrameTopLeftPoint(.init(x: x, y: y))
        }
    }

    @objc func setTheme(sender: NSMenuItem) {
        ThemeManager.shared.setCurrent(with: sender.title)
        Defaults[.Themes.theme] = sender.title

        if let gameScene = viewController.getScene() {
            gameScene.updateTextures()
        }
        updateThemesMenu()
    }

    @objc func setTheme(notification: Notification) {
        ThemeManager.shared.setCurrent(with: notification.object as! String)
        Defaults[.Themes.theme] = notification.object as! String

        if let gameScene = viewController.getScene() {
            gameScene.updateTextures()
        }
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

        let statsItem = NSToolbarItem(itemIdentifier: .toolbarStatsItem)
        statsItem.label = "Stats"
        statsItem.toolTip = "Stats"
        statsItem.image = .toolbarSymbol("chart.bar", accessibilityDescription: "Stats")
        statsItem.target = self
        statsItem.action = #selector(toggleStatsWindow)

        let moreItem = NSMenuToolbarItem(itemIdentifier: .toolbarMoreMenuItem)
        moreItem.label = "More"
        moreItem.toolTip = "More"
        moreItem.image = .toolbarSymbol("ellipsis", accessibilityDescription: "More")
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
        menu.autoenablesItems = false
        return menu
    }
}

extension NSImage {
    fileprivate static func toolbarSymbol(_ name: String, accessibilityDescription: String)
        -> NSImage?
    {
        let image = NSImage(systemSymbolName: name, accessibilityDescription: accessibilityDescription)
        if #available(macOS 26.0, *) {
            return image?.withSymbolConfiguration(.init(scale: .medium))
        }
        return image
    }
}

extension NSToolbar.Identifier {
    static let mainWindowToolbar = NSToolbar.Identifier("MainWindowToolbar")
}

extension NSToolbarItem.Identifier {
    static let toolbarItemGroup = NSToolbarItem.Identifier(rawValue: "ToolbarItemGroup")
    static let toolbarThemesMenuItem = NSToolbarItem.Identifier(rawValue: "ToolbarThemesMenuItem")
    static let toolbarStatsItem = NSToolbarItem.Identifier(rawValue: "ToolbarStatsItem")
    static let toolbarMoreMenuItem = NSToolbarItem.Identifier(rawValue: "ToolbarMoreMenuItem")
}
