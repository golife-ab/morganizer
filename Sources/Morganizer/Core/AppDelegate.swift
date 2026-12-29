import AppKit
import Combine
import Sparkle
import SwiftUI

public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore.shared
    private let registry = ModuleRegistry.shared
    private lazy var islandHotkey = IslandHotkeyController(
        settings: settings,
        extraConflictTitle: registry.shortcutConflictTitle(for:)
    ) { [weak self] in
        self?.islandController?.toggleExpanded()
    }
    private let appUpdater = AppUpdater.shared
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var accessibilitySetupWindow: AccessibilitySetupWindowController?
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
        configureMainMenu()
        configureMenuBar()
        islandHotkey.start()
        LifecycleObserver.shared.start()
        registry.register(MediaModule())
        registry.register(NotesModule())
        registry.register(ClipboardModule())
        registry.register(FocusModule())
        registry.register(HUDModule())
        registry.register(ShelfModule())
        registry.register(WindowUndoModule())
        registry.register(WindowControlModule())
        registry.register(SystemModule())
        registry.register(ScrollModule())
        registry.startAll()
        LaunchAtLogin.syncFromSettings(settings)
        configureAccessibilitySetup()
        presentAccessibilitySetupOnLaunchIfNeeded()
    }

    public func applicationWillTerminate(_ notification: Notification) {
        islandController?.stop()
        registry.stopAll()
        LifecycleObserver.shared.stop()
        islandHotkey.stop()
    }

    private func configureMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            button.image = MenuBarIcon.image()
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
        menu.addItem(NSMenuItem(title: "Set Up Accessibility…", action: #selector(openAccessibilitySetup), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(checkForUpdatesMenuItem())
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Morganizer", action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items where item.action != #selector(SPUStandardUpdaterController.checkForUpdates(_:)) {
            item.target = self
        }
        statusItem?.menu = menu
    }

    private func configureMainMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.addItem(checkForUpdatesMenuItem())
        appMenu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ","))
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "Quit Morganizer", action: #selector(quit), keyEquivalent: "q"))
        for item in appMenu.items where item.action != #selector(SPUStandardUpdaterController.checkForUpdates(_:)) {
            item.target = self
        }
        appMenuItem.submenu = appMenu
        NSApp.mainMenu = mainMenu
    }

    private func checkForUpdatesMenuItem() -> NSMenuItem {
        let item = NSMenuItem(
            title: "Check for Updates…",
            action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)),
            keyEquivalent: ""
        )
        item.target = appUpdater.controller
        return item
    }

    @objc private func toggleIsland() {
        islandController?.toggleExpanded()
    }

    @objc private func openSettings() {
        islandViewModel.openSettings(present: showSettingsWindow)
    }

    @objc private func openAccessibilitySetup() {
        showAccessibilitySetupWindow(resetDismissal: true)
    }

    private func configureAccessibilitySetup() {
        AccessibilitySetupCoordinator.shared.presentSetupWindow = { [weak self] resetDismissal in
            self?.showAccessibilitySetupWindow(resetDismissal: resetDismissal)
        }
    }

    private func presentAccessibilitySetupOnLaunchIfNeeded() {
        let trusted = SystemAccessibilityProcessTrust().isProcessTrusted
        guard AccessibilitySetupLaunchPolicy.shouldPresentOnLaunch(
            isTrusted: trusted,
            dismissed: settings.accessibilitySetupDismissed
        ) else { return }
        showAccessibilitySetupWindow(resetDismissal: false)
    }

    private func showAccessibilitySetupWindow(resetDismissal: Bool) {
        if accessibilitySetupWindow == nil {
            accessibilitySetupWindow = AccessibilitySetupWindowController(store: settings)
        }
        accessibilitySetupWindow?.show(resetDismissal: resetDismissal)
    }

    private func showSettingsWindow() {
        if settingsWindow == nil {
            let view = SettingsRootView(
                settings: settings,
                registry: registry,
                appUpdater: appUpdater,
                islandHotkey: islandHotkey
            )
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
            window.hidesOnDeactivate = false
            settingsWindow = window
        }
        if let settingsWindow {
            AccessoryAppWindowPresenter.present(settingsWindow, floating: false)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
