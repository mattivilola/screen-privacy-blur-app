import AppKit
import OverlayUI

/// Owns the status item's popover: opening, closing and keeping it above the privacy covers.
@MainActor
final class ControlPanelController: NSObject, NSPopoverDelegate {
    private let popover = NSPopover()
    private let statusItem: NSStatusItem
    private let view: ControlPanelView
    private var state = ControlPanelState()
    /// System uptime when the popover last started closing.
    private var closedAt: TimeInterval?
    /// True from just before the panel opens until it starts closing.
    private(set) var isShown = false
    /// Refreshes state that is only read while the panel is visible.
    var onOpen: (() -> Void)?

    init(statusItem: NSStatusItem, view: ControlPanelView) {
        self.statusItem = statusItem
        self.view = view
        super.init()
        let content = NSViewController()
        content.view = view
        popover.contentViewController = content
        popover.behavior = .transient
        popover.appearance = NSAppearance(named: .darkAqua)
        popover.hasFullSizeContent = true
        popover.delegate = self
        view.onSizeChange = { [weak self] size in self?.popover.contentSize = size }
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggle)
        // On mouse-down, like a menu, so the click that dismisses the panel is recognisable.
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
    }

    /// A closed panel only remembers the state, so live frames cost no view work.
    func update(_ newState: ControlPanelState) {
        state = newState
        if isShown { view.update(newState) }
    }

    @objc private func toggle() {
        // `isShown`, not the popover's flag, which stays true while a close is still animating.
        if isShown { popover.performClose(nil); return }
        // The transient popover may already have closed itself on this very click.
        if let event = NSApp.currentEvent, [.leftMouseDown, .rightMouseDown].contains(event.type),
           event.window === statusItem.button?.window,
           Self.isClosingClick(clickedAt: event.timestamp, closedAt: closedAt) { return }
        open()
    }

    /// A close that happened no earlier than the click was caused by it. Both times are system uptime.
    static func isClosingClick(clickedAt: TimeInterval, closedAt: TimeInterval?) -> Bool {
        closedAt.map { $0 >= clickedAt } ?? false
    }

    func open(page: ControlPanelView.Page = .main) {
        guard let button = statusItem.button else { return }
        isShown = true
        onOpen?()
        view.maximumHeight = (button.window?.screen ?? NSScreen.main).map { $0.visibleFrame.height - 24 }
            ?? .greatestFiniteMagnitude
        view.showPage(page)
        view.update(state)
        popover.animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        popover.contentSize = view.frame.size
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        guard let window = view.window else {
            isShown = false
            return
        }
        // Privacy covers sit just below the menu bar; Alarm mode must stay disarmable from here.
        window.level = .popUpMenu
        window.collectionBehavior.remove(.moveToActiveSpace)
        window.collectionBehavior.insert([.canJoinAllSpaces, .fullScreenAuxiliary])
        window.makeKey()
        window.makeFirstResponder(view)
        window.recalculateKeyViewLoop()
    }

    /// Closes at once, so nothing modal or full-screen starts behind a fading panel.
    func close() {
        guard popover.isShown else { return }
        popover.animates = false
        popover.close()
    }

    func popoverWillClose(_ notification: Notification) {
        isShown = false
        closedAt = ProcessInfo.processInfo.systemUptime
    }
}
