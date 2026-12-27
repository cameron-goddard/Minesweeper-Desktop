//
//  AppDelegate.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import Cocoa
import Defaults
import SwiftUI
import UniformTypeIdentifiers

#if !APP_STORE
    import Sparkle
#endif

@main
@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {

    @IBOutlet weak var checkForUpdatesItem: NSMenuItem!
    @IBOutlet weak var buyMeACoffeeItem: NSMenuItem!
    #if !APP_STORE
        private var updaterController: SPUStandardUpdaterController!
    #endif
    private var hostingController: NSHostingController<CustomGameView>?

    private lazy var settingsWindowController = SettingsWindowController()

    private var gameWindow: NSWindow? {
        NSApp.windows.first { $0.identifier?.rawValue == "Main" }
    }
    private var gameViewController: ViewController? {
        gameWindow?.contentViewController as? ViewController
    }
    private var gameScene: GameScene? {
        gameViewController?.getScene()
    }

    func applicationWillFinishLaunching(_ aNotification: Notification) {
        // Remove all full screen references
        UserDefaults.standard.register(defaults: ["NSFullScreenMenuItemEverywhere": false])

        // Apply the Appearance setting before any window shows
        NSApp.appearance = Defaults[.General.appearance].appKitAppearance
        Task {
            for await appearance in Defaults.updates(.General.appearance, initial: false) {
                NSApp.appearance = appearance.appKitAppearance
            }
        }

        #if !APP_STORE
            updaterController = SPUStandardUpdaterController(
                startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        #endif

        hostingController = NSHostingController(rootView: CustomGameView(onDismiss: { [weak self] in
            guard let self else { return }
            self.hostingController?.presentingViewController?.dismiss(self.hostingController!)
        }))
    }

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        #if APP_STORE
            checkForUpdatesItem.menu?.removeItem(checkForUpdatesItem)
            buyMeACoffeeItem.menu?.removeItem(buyMeACoffeeItem)
        #else
            checkForUpdatesItem.target = updaterController
            checkForUpdatesItem.action = #selector(SPUStandardUpdaterController.checkForUpdates(_:))

            if #available(macOS 26.0, *) {
                checkForUpdatesItem.image = NSImage(
                    systemSymbolName: "arrow.trianglehead.2.clockwise.rotate.90",
                    accessibilityDescription: nil)
                buyMeACoffeeItem.image = NSImage(
                    systemSymbolName: "cup.and.heat.waves", accessibilityDescription: nil)
            }
        #endif

        NotificationCenter.default.addObserver(
            self, selector: #selector(self.newCustomGame(notification:)), name: .newCustomGame,
            object: nil)

        setupKeepOnTopMenuItem()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    @IBAction func newGame(_ sender: NSMenuItem) {
        let controller = NSStoryboard.main.instantiateController(withIdentifier: "Main") as! ViewController

        if sender.title != "New Game" {
            controller.difficulty = sender.title
            Defaults[.Game.difficulty] = sender.title
        } else {
            controller.difficulty = Defaults[.Game.difficulty]
        }
        (gameWindow?.windowController as? WindowController)?.contentViewController = controller
        gameWindow?.makeKeyAndOrderFront(sender)
    }

    @IBAction func restartGame(_ sender: NSMenuItem) {
        NotificationCenter.default.post(name: .restartGame, object: nil)
    }

    @IBAction func customGame(_ sender: NSMenuItem) {
        if let hostingController {
            gameWindow?.contentViewController?.presentAsSheet(hostingController)
        }
    }

    @IBAction func showBestTimes(_ sender: NSMenuItem) {
        let bestTimes = NSStoryboard.main.instantiateController(withIdentifier: "BestTimes")
        gameWindow?.contentViewController?.presentAsSheet(bestTimes as! BestTimesViewController)
    }

    @objc func newCustomGame(notification: Notification) {
        guard let window = gameWindow,
            let oldController = window.contentViewController as? ViewController,
            let oldScene = oldController.getScene()
        else { return }

        let controller = NSStoryboard.main.instantiateController(withIdentifier: "Main") as! ViewController

        oldScene.gameTimer.reset()

        controller.difficulty = "Custom"
        Defaults[.Game.difficulty] = "Custom"

        Defaults[.Game.customDifficulty][0] = (notification.object as! [Int])[0]
        Defaults[.Game.customDifficulty][1] = (notification.object as! [Int])[1]
        Defaults[.Game.customDifficulty][2] = (notification.object as! [Int])[2]

        window.windowController?.contentViewController = controller
    }

    @IBAction func saveBoard(_ sender: NSMenuItem) {
        guard let window = gameWindow,
            let vc = window.contentViewController as? ViewController,
            let board = vc.getBoard()
        else { return }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.mbf]
        savePanel.nameFieldStringValue = "board.mbf"

        savePanel.beginSheetModal(
            for: window,
            completionHandler: { num in
                if num == .OK, let url = savePanel.url {
                    do {
                        try board.serialize().write(to: url)
                    } catch {
                        let alert = NSAlert()
                        alert.messageText = "Board Save Error"
                        alert.informativeText = "Could not write the board to a file."
                        alert.runModal()
                    }
                }
            })
    }

    @IBAction func saveReplay(_ sender: Any?) {
        guard let window = gameWindow, let replay = gameScene?.replay else { return }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.rawvf]
        savePanel.nameFieldStringValue = replay.fileName

        savePanel.beginSheetModal(for: window) { response in
            guard response == .OK, let url = savePanel.url else { return }
            do {
                try replay.content.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                NSAlert(error: error).runModal()
            }
        }
    }

    @objc func shareReplay(_ sender: Any?) {
        guard let board = gameViewController?.skView, let replay = gameScene?.replay else { return }
        do {
            let picker = NSSharingServicePicker(items: [try replay.temporaryFile()])
            let topEdge = NSRect(x: 0, y: board.bounds.maxY - 1, width: board.bounds.width, height: 1)
            picker.show(relativeTo: topEdge, of: board, preferredEdge: .minY)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @IBAction func watchReplay(_ sender: NSMenuItem) {
        if let replay = gameScene?.replay { watch(replay) }
    }

    @IBAction func openReplay(_ sender: NSMenuItem) {
        guard let window = gameWindow else { return }

        let openPanel = NSOpenPanel()
        openPanel.allowedContentTypes = [.rawvf]
        openPanel.directoryURL = Replay.folder

        openPanel.beginSheetModal(for: window) { response in
            if response == .OK, let url = openPanel.url { self.openFromURL(url) }
        }
    }

    private func watch(_ replay: Replay) {
        do {
            let controller =
                NSStoryboard.main.instantiateController(withIdentifier: "Main") as! ViewController
            controller.replayGame = try replay.read()
            gameWindow?.windowController?.contentViewController = controller
            gameWindow?.makeKeyAndOrderFront(nil)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Invalid Replay File"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc func closeReplay(_ sender: Any?) {
        gameWindow?.windowController?.contentViewController =
            NSStoryboard.main.instantiateController(withIdentifier: "Main") as! ViewController
    }

    @IBAction func openBoard(_ sender: NSMenuItem) {
        guard let window = gameWindow else { return }

        let openPanel = NSOpenPanel()
        openPanel.allowedContentTypes = [.mbf]

        openPanel.beginSheetModal(
            for: window,
            completionHandler: { num in
                if num == .OK, let url = openPanel.url {
                    self.openFromURL(url)
                }
            })
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        openFromURL(urls[0])
    }

    private func openFromURL(_ url: URL) {
        // Handle replay files
        if url.pathExtension.lowercased() == "rawvf" {
            let content = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            watch(Replay(fileName: url.lastPathComponent, content: content))
            return
        }

        // Handle board files
        guard let window = gameWindow,
            let oldController = window.contentViewController as? ViewController,
            let oldScene = oldController.getScene()
        else { return }

        do {
            let loadedBoard = try Board.deserialize(Data(contentsOf: url))

            oldScene.gameTimer.reset()

            let controller =
                NSStoryboard.main.instantiateController(withIdentifier: "Main") as! ViewController

            controller.difficulty = "Loaded Custom"
            controller.loadedBoard = loadedBoard

            window.windowController?.contentViewController = controller
            window.makeKeyAndOrderFront(nil)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Invalid Board File"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @IBAction func showSettings(_ sender: NSMenuItem) {
        settingsWindowController.showWindow(sender)
    }

    @IBAction func showStats(_ sender: NSMenuItem) {
        (gameWindow?.windowController as? WindowController)?.toggleStatsWindow()
    }

    @IBAction func showReleaseNotes(_ sender: NSMenuItem) {
        NSWorkspace.shared.open(URL(string: "https://www.camerongoddard.com/ms-desktop/release_notes.html")!)
    }

    @IBAction func reportProblem(_ sender: NSMenuItem) {
        NSWorkspace.shared.open(URL(string: "https://github.com/cameron-goddard/Minesweeper-Desktop/issues")!)
    }

    #if !APP_STORE
        @IBAction func buyMeACoffee(_ sender: NSMenuItem) {
            NSWorkspace.shared.open(URL(string: "https://ko-fi.com/camerongoddard")!)
        }
    #endif

    private func setupKeepOnTopMenuItem() {
        guard let windowMenu = NSApplication.shared.windowsMenu else { return }

        // Avoid duplicate insertion if called more than once
        if windowMenu.items.contains(where: { $0.action == #selector(toggleKeepOnTop(_:)) }) {
            return
        }

        let item = NSMenuItem(title: "Keep on Top", action: #selector(toggleKeepOnTop(_:)), keyEquivalent: "")

        item.target = self
        item.image = NSImage(systemSymbolName: "rectangle.badge.plus", accessibilityDescription: nil)

        windowMenu.addItem(.separator())
        windowMenu.addItem(item)
    }

    @objc func toggleKeepOnTop(_ sender: NSMenuItem) {
        guard let window = NSApplication.shared.keyWindow else { return }
        let shouldFloat = window.level != .floating
        window.level = shouldFloat ? .floating : .normal
        // Persist preference when toggling the main game window
        if window.identifier?.rawValue == "Main" {
            Defaults[.General.keepOnTop] = shouldFloat
        }
    }
}

extension UTType {
    public static let mbf = UTType(exportedAs: "com.camerongoddard.Minesweeper.mbf")
    public static let rawvf = UTType(exportedAs: "com.camerongoddard.Minesweeper.rawvf")
}

extension NSStoryboard {
    static var main: NSStoryboard {
        return NSStoryboard(name: "Main", bundle: nil)
    }
}

extension AppDelegate: NSMenuItemValidation {

    private static let gameActions: Set<Selector> = [
        #selector(newGame(_:)), #selector(restartGame(_:)), #selector(customGame(_:)),
        #selector(showBestTimes(_:)), #selector(saveBoard(_:)), #selector(openBoard(_:)),
        #selector(watchReplay(_:)), #selector(openReplay(_:)), #selector(saveReplay(_:)),
        #selector(shareReplay(_:)),
    ]

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        // Don't change the game behind a sheet, or open another sheet after it
        if gameWindow?.attachedSheet != nil, let action = menuItem.action, Self.gameActions.contains(action) {
            return false
        }
        if menuItem.action == #selector(toggleKeepOnTop(_:)) {
            if let window = NSApplication.shared.keyWindow {
                menuItem.state = (window.level == .floating) ? .on : .off
                return true
            } else {
                menuItem.state = .off
                return false
            }
        }
        if [#selector(watchReplay(_:)), #selector(saveReplay(_:)), #selector(shareReplay(_:))]
            .contains(menuItem.action)
        {
            return gameScene?.replay != nil
        }
        if menuItem.action == #selector(newGame(_:)) {
            menuItem.state = menuItem.title == gameViewController?.difficulty ? .on : .off
        }
        if menuItem.action == #selector(customGame(_:)) {
            menuItem.state = gameViewController?.difficulty == "Custom" ? .on : .off
        }
        return true
    }
}
