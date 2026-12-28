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

    private lazy var settingsWindowController = SettingsWindowController()
    private lazy var customGameController: NSHostingController<CustomGameView> = NSHostingController(
        rootView: CustomGameView(
            onGenerate: { self.startCustomGame(rows: $0, cols: $1, mines: $2) },
            onDismiss: {
                self.customGameController.presentingViewController?.dismiss(self.customGameController)
            }))

    private var gameWindow: NSWindow? {
        NSApp.windows.first { $0.identifier?.rawValue == "Main" }
    }
    private var gameWindowController: WindowController? {
        gameWindow?.windowController as? WindowController
    }
    private var gameViewController: ViewController? {
        gameWindow?.contentViewController as? ViewController
    }
    private var gameScene: GameScene? {
        gameViewController?.scene
    }

    // MARK: - Launch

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
    }

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        #if APP_STORE
            checkForUpdatesItem.menu?.removeItem(checkForUpdatesItem)
            buyMeACoffeeItem.menu?.removeItem(buyMeACoffeeItem)
        #else
            checkForUpdatesItem.target = updaterController
            checkForUpdatesItem.action = #selector(SPUStandardUpdaterController.checkForUpdates(_:))
            buyMeACoffeeItem.target = self
            buyMeACoffeeItem.action = #selector(buyMeACoffee(_:))

            if #available(macOS 26.0, *) {
                checkForUpdatesItem.image = NSImage(
                    systemSymbolName: "arrow.trianglehead.2.clockwise.rotate.90",
                    accessibilityDescription: nil)
                buyMeACoffeeItem.image = NSImage(
                    systemSymbolName: "cup.and.heat.waves", accessibilityDescription: nil)
            }
        #endif

        setupKeepOnTopMenuItem()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        guard let gameWindow, !gameWindow.isVisible, !gameWindow.isMiniaturized else { return true }
        gameWindowController?.showWindow(nil)
        return false
    }

    // MARK: - Games

    private func makeGameController() -> ViewController {
        NSStoryboard.main!.instantiateController(withIdentifier: "Main") as! ViewController
    }

    /// Replaces the game being played with the specified one
    private func replaceGame(with controller: ViewController) {
        gameWindowController?.contentViewController = controller
        gameWindow?.makeKeyAndOrderFront(nil)
    }

    @IBAction func newGame(_ sender: NSMenuItem) {
        if sender.title != "New Game" {
            Defaults[.Game.difficulty] = sender.title
        }
        replaceGame(with: makeGameController())
    }

    @IBAction func restartGame(_ sender: NSMenuItem) {
        gameScene?.restart()
    }

    @IBAction func customGame(_ sender: NSMenuItem) {
        gameViewController?.presentAsSheet(customGameController)
    }

    private func startCustomGame(rows: Int, cols: Int, mines: Int) {
        Defaults[.Game.difficulty] = "Custom"
        Defaults[.Game.customDifficulty] = [rows, cols, mines]
        replaceGame(with: makeGameController())
    }

    @IBAction func showBestTimes(_ sender: NSMenuItem) {
        let bestTimes = NSStoryboard.main!.instantiateController(withIdentifier: "BestTimes")
        gameViewController?.presentAsSheet(bestTimes as! BestTimesViewController)
    }

    // MARK: - Files

    @IBAction func saveBoard(_ sender: NSMenuItem) {
        guard let board = gameScene?.board else { return }
        showSavePanel(for: .mbf, named: "board.mbf") { try board.serialize().write(to: $0) }
    }

    @IBAction func openBoard(_ sender: NSMenuItem) {
        showOpenPanel(for: .mbf)
    }

    @IBAction func saveReplay(_ sender: Any?) {
        guard let replay = gameScene?.replay else { return }
        showSavePanel(for: .rawvf, named: replay.fileName) {
            try replay.content.write(to: $0, atomically: true, encoding: .utf8)
        }
    }

    @IBAction func openReplay(_ sender: NSMenuItem) {
        showOpenPanel(for: .rawvf, startingIn: Replay.folder)
    }

    /// Opens files from outside the app
    func application(_ application: NSApplication, open urls: [URL]) {
        openFile(at: urls[0])
    }

    private func showSavePanel(for type: UTType, named name: String, write: @escaping (URL) throws -> Void) {
        guard let window = gameWindow else { return }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [type]
        savePanel.nameFieldStringValue = name

        savePanel.beginSheetModal(for: window) { response in
            guard response == .OK, let url = savePanel.url else { return }
            do {
                try write(url)
            } catch {
                NSAlert(error: error).runModal()
            }
        }
    }

    /// Asks which file to open, then opens it
    private func showOpenPanel(for type: UTType, startingIn folder: URL? = nil) {
        guard let window = gameWindow else { return }

        let openPanel = NSOpenPanel()
        openPanel.allowedContentTypes = [type]
        openPanel.directoryURL = folder

        openPanel.beginSheetModal(for: window) { response in
            if response == .OK, let url = openPanel.url { self.openFile(at: url) }
        }
    }

    private func openFile(at url: URL) {
        if url.pathExtension.lowercased() == "rawvf" {
            let content = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            watch(Replay(fileName: url.lastPathComponent, content: content))
            return
        }

        do {
            let controller = makeGameController()
            controller.loadedBoard = try Board.deserialize(Data(contentsOf: url))
            replaceGame(with: controller)
        } catch {
            showAlert("Invalid Board File", for: error)
        }
    }

    private func showAlert(_ title: String, for error: any Error) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }

    // MARK: - Replays

    private func watch(_ replay: Replay) {
        do {
            let controller = makeGameController()
            controller.replayGame = try replay.read()
            replaceGame(with: controller)
        } catch {
            showAlert("Invalid Replay File", for: error)
        }
    }

    @IBAction func watchReplay(_ sender: NSMenuItem) {
        if let replay = gameScene?.replay { watch(replay) }
    }

    /// Goes back to normal play
    @objc func closeReplay(_ sender: Any?) {
        replaceGame(with: makeGameController())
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

    // MARK: - Windows and links

    @IBAction func showSettings(_ sender: NSMenuItem) {
        settingsWindowController.showWindow(sender)
    }

    @IBAction func showStats(_ sender: NSMenuItem) {
        gameWindowController?.toggleStatsWindow()
    }

    @IBAction func showReleaseNotes(_ sender: NSMenuItem) {
        NSWorkspace.shared.open(URL(string: "https://www.camerongoddard.com/ms-desktop/release_notes.html")!)
    }

    @IBAction func reportProblem(_ sender: NSMenuItem) {
        NSWorkspace.shared.open(URL(string: "https://github.com/cameron-goddard/Minesweeper-Desktop/issues")!)
    }

    #if !APP_STORE
        @objc func buyMeACoffee(_ sender: NSMenuItem) {
            NSWorkspace.shared.open(URL(string: "https://ko-fi.com/camerongoddard")!)
        }
    #endif

    private func setupKeepOnTopMenuItem() {
        guard let windowMenu = NSApp.windowsMenu else { return }

        let item = NSMenuItem(title: "Keep on Top", action: #selector(toggleKeepOnTop(_:)), keyEquivalent: "")

        item.image = NSImage(systemSymbolName: "rectangle.badge.plus", accessibilityDescription: nil)

        windowMenu.addItem(.separator())
        windowMenu.addItem(item)
    }

    @objc func toggleKeepOnTop(_ sender: NSMenuItem) {
        guard let window = NSApp.keyWindow else { return }
        let shouldFloat = window.level != .floating
        window.level = shouldFloat ? .floating : .normal
        // Persist preference when toggling the main game window
        if window.identifier?.rawValue == "Main" {
            Defaults[.General.keepOnTop] = shouldFloat
        }
    }
}

extension UTType {
    static let mbf = UTType(exportedAs: "com.camerongoddard.Minesweeper.mbf")
    static let rawvf = UTType(exportedAs: "com.camerongoddard.Minesweeper.rawvf")
}

extension AppDelegate: NSMenuItemValidation {

    private static let gameActions: Set<Selector> = [
        #selector(newGame(_:)), #selector(restartGame(_:)), #selector(customGame(_:)),
        #selector(showBestTimes(_:)), #selector(saveBoard(_:)), #selector(openBoard(_:)),
        #selector(watchReplay(_:)), #selector(openReplay(_:)), #selector(saveReplay(_:)),
        #selector(shareReplay(_:)),
    ]

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        guard let action = menuItem.action else { return true }

        switch action {
        case #selector(newGame(_:)):
            menuItem.state = menuItem.title == gameViewController?.difficulty ? .on : .off
        case #selector(customGame(_:)):
            menuItem.state = gameViewController?.difficulty == "Custom" ? .on : .off
        case #selector(watchReplay(_:)), #selector(saveReplay(_:)), #selector(shareReplay(_:)):
            if gameScene?.replay == nil { return false }
        case #selector(toggleKeepOnTop(_:)):
            menuItem.state = NSApp.keyWindow?.level == .floating ? .on : .off
            return NSApp.keyWindow != nil
        default:
            break
        }

        // Don't change the game behind a sheet, or open another sheet after it
        return gameWindow?.attachedSheet == nil || !Self.gameActions.contains(action)
    }
}
