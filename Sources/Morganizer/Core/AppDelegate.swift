import AppKit
import Combine
import SwiftUI

public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore.shared
    private let registry = ModuleRegistry.shared
    private let hotkey = GlobalHotkey()
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private let islandViewModel = IslandViewModel()
    private var islandController: IslandController?
    private var cancellables = Set<AnyCancellable>()

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        islandController = IslandController(
            registry: registry,
            viewModel: islandViewModel,
            settings: settings,
            onOpenSettings: { [weak self] in self?.openSettings() }
        )
        islandController?.show()
        configureMenuBar()
        configureHotkey()
        registry.register(MediaModule())
        registry.register(NotesModule())
        registry.register(ClipboardModule())
        registry.register(FocusModule())
        registry.register(HUDModule())
        registry.register(ShelfModule())
        registry.register(WindowUndoModule())
        registry.register(WindowControlModule())
        registry.register(SystemModule())
        registry.startAll()
        LaunchAtLogin.syncFromSettings(settings)
    }

    public func applicationWillTerminate(_ notification: Notification) {
        islandController?.stop()
        registry.stopAll()
        hotkey.unregister()
    }

    private func configureHotkey() {
        hotkey.onPressed = { [weak self] in
            self?.islandController?.toggleExpanded()
        }
        hotkey.register()
    }

    private func configureMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: "Morganizer")
        }
        updateMenuBarVisibility()
        rebuildMenu()
        settings.$showMenuBarItem
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] visible in
                self?.statusItem?.isVisible = visible
            }
            .store(in: &cancellables)
    }

    private func updateMenuBarVisibility() {
        statusItem?.isVisible = settings.showMenuBarItem
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Toggle Island", action: #selector(toggleIsland), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Morganizer", action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items {
            item.target = self
        }
        statusItem?.menu = menu
    }

    @objc private func toggleIsland() {
        islandController?.toggleExpanded()
    }

    @objc private func openSettings() {
        islandViewModel.openSettings(present: showSettingsWindow)
    }

    private func showSettingsWindow() {
        if settingsWindow == nil {
            let view = SettingsRootView(settings: settings, registry: registry)
            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: SettingsRootView.size),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Morganizer Settings"
            window.contentView = NSHostingView(rootView: view)
            window.center()
            window.isReleasedWhenClosed = false
            settingsWindow = window
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}