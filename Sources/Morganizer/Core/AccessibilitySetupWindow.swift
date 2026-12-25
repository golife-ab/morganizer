import AppKit
import Combine
import SwiftUI

/// Opens the dedicated Accessibility setup window from Settings, the menu, or launch.
public final class AccessibilitySetupCoordinator {
    public static let shared = AccessibilitySetupCoordinator()

    public var presentSetupWindow: ((_ resetDismissal: Bool) -> Void)?

    public init() {}

    public func openFromUserAction() {
        presentSetupWindow?(true)
    }
}

struct AccessibilitySetupWindowView: View {
    @ObservedObject var state: AccessibilitySetupState
    var onNotNow: () -> Void
    var onGrantedDismiss: () -> Void
    var onContentSizeChange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.lg) {
            if !state.isTrusted {
                header
            }

            AccessibilitySetupView(state: state, style: .window)

            if !state.isTrusted {
                HStack {
                    Spacer(minLength: 0)
                    Button("Not Now") {
                        onNotNow()
                    }
                    .keyboardShortcut(.cancelAction)
                }
            }
        }
        .padding(MorganizerTheme.Spacing.xl)
        .frame(width: AccessibilitySetupWindowController.contentWidth)
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: state.isTrusted) { _, trusted in
            onContentSizeChange()
            guard trusted else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + AccessibilitySetupState.grantedDismissDelay) {
                onGrantedDismiss()
            }
        }
        .onAppear {
            onContentSizeChange()
        }
    }

    private var header: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            Image(nsImage: state.appIcon)
                .resizable()
                .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text("Set up Accessibility")
                    .font(.title2.weight(.semibold))
                Text("Two steps, then Morganizer can manage windows and keyboard cleaning.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

final class AccessibilitySetupWindowController: NSObject, NSWindowDelegate {
    static let contentWidth: CGFloat = 460

    private let store: AccessibilitySetupDismissalStoring
    private let state: AccessibilitySetupState
    private var window: NSWindow?
    private var hosting: NSHostingView<AccessibilitySetupWindowView>?
    private var trustObservation: AnyCancellable?

    init(
        store: AccessibilitySetupDismissalStoring,
        state: AccessibilitySetupState = AccessibilitySetupState()
    ) {
        self.store = store
        self.state = state
        super.init()
    }

    func show(resetDismissal: Bool) {
        if resetDismissal {
            store.accessibilitySetupDismissed = false
        }
        if window == nil {
            let root = makeRootView()
            let hostingView = NSHostingView(rootView: root)
            hostingView.sizingOptions = [.intrinsicContentSize]
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: Self.contentWidth, height: 520),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Accessibility Setup"
            window.contentView = hostingView
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.isMovableByWindowBackground = false
            self.hosting = hostingView
            self.window = window
            trustObservation = state.$isTrusted
                .dropFirst()
                .receive(on: RunLoop.main)
                .sink { [weak self] _ in
                    self?.fitWindowToContent()
                }
        }
        state.appear()
        fitWindowToContent()
        window?.center()
        if let window {
            AccessoryAppWindowPresenter.present(window, floating: false)
        }
        DispatchQueue.main.async { [weak self] in
            self?.fitWindowToContent()
        }
    }

    func windowWillClose(_ notification: Notification) {
        state.refreshTrust()
        AccessibilitySetupClosePolicy.applyClose(isTrusted: state.isTrusted, store: store)
        state.disappear()
    }

    private func makeRootView() -> AccessibilitySetupWindowView {
        AccessibilitySetupWindowView(
            state: state,
            onNotNow: { [weak self] in self?.dismissNotNow() },
            onGrantedDismiss: { [weak self] in self?.closeAfterGrant() },
            onContentSizeChange: { [weak self] in self?.fitWindowToContent() }
        )
    }

    private func dismissNotNow() {
        store.accessibilitySetupDismissed = true
        window?.close()
    }

    private func closeAfterGrant() {
        guard state.isTrusted else { return }
        window?.close()
    }

    private func fitWindowToContent() {
        guard let window, let hosting else { return }
        hosting.layoutSubtreeIfNeeded()
        var size = hosting.fittingSize
        if size.width < 1 || size.height < 1 {
            size = hosting.intrinsicContentSize
        }
        size.width = Self.contentWidth
        guard size.height > 1 else { return }

        let previous = window.frame
        window.setContentSize(size)
        var next = window.frame
        next.origin.x = previous.midX - next.width / 2
        next.origin.y = previous.midY - next.height / 2
        window.setFrame(next, display: true)
    }
}
