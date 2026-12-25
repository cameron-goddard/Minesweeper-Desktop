//
//  SettingsWindowController.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 12/21/26.
//

import Cocoa
import SwiftUI

final class SettingsWindowController: NSWindowController {

    convenience init() {
        let tabViewController = SettingsTabViewController()
        tabViewController.tabStyle = .toolbar

        let window = NSWindow(contentViewController: tabViewController)
        window.identifier = NSUserInterfaceItemIdentifier("Settings")
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.toolbarStyle = .preference
        window.collectionBehavior = .fullScreenNone
        window.isReleasedWhenClosed = false
        window.center()
        window.setFrameAutosaveName("Settings")

        self.init(window: window)
    }
}

private final class SettingsTabViewController: NSTabViewController {

    override func viewDidLoad() {
        super.viewDidLoad()

        addView("General", symbol: "gearshape", GeneralSettingsView())
        addView("Gameplay", symbol: "gamecontroller", GameplaySettingsView())
        addView("Themes", symbol: "paintbrush", ThemesSettingsView().frame(height: 460))
        addView("Key Bindings", symbol: "keyboard", KeyBindingsSettingsView())
    }

    private func addView(_ title: LocalizedStringResource, symbol: String, _ view: some View) {
        let controller = NSHostingController(rootView: view.frame(width: 450))
        controller.sizingOptions = .preferredContentSize
        controller.title = String(localized: title)

        let item = NSTabViewItem(viewController: controller)
        item.label = String(localized: title)
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        addTabViewItem(item)
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(nil)
    }

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        view.window?.makeFirstResponder(nil)
    }
}
