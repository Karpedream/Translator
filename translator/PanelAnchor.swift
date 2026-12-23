//
//  PanelAnchor.swift
//  translator
//

import AppKit

/// An invisible window placed over the menu bar icon, which the popover points at.
///
/// Menu bar managers such as Ice hide icons by moving them off screen. Showing the popover from the
/// icon itself would then pin it to the left edge of the screen. It would also make macOS report the
/// hidden icon as visible, so Ice would click it off screen (opening the Apple menu) instead of
/// revealing it first.
@MainActor
final class PanelAnchor {

    private static let distanceKey = "iconDistanceFromRightEdge"

    private let defaults: UserDefaults
    private let window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.setAccessibilityElement(false)
    }

    func show(_ popover: NSPopover, below button: NSStatusBarButton) {
        guard let content = window.contentView else { return }
        // Right after launch the icon can have no window or no size yet, but the shortcut must still work.
        var icon = button.window?.frame ?? .zero
        if icon.isEmpty { icon.size = NSSize(width: NSStatusBar.system.thickness, height: NSStatusBar.system.thickness) }
        let screens = NSScreen.screens.map(\.frame)
        let active = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        guard let activeFrame = active?.frame else { return }

        if let screen = Self.screen(showing: icon, in: screens) {
            defaults.set(Double(screen.maxX - icon.midX), forKey: Self.distanceKey)
        }
        let frame = Self.frame(icon: icon, screens: screens, activeScreen: activeFrame,
                               lastDistance: defaults.double(forKey: Self.distanceKey))
        window.setFrame(frame, display: false)
        window.orderFrontRegardless()
        popover.show(relativeTo: content.bounds, of: content, preferredEdge: .minY)
    }

    func hide() { window.orderOut(nil) }

    /// The icon's own frame, or the place it was last seen if it is hidden now.
    static func frame(icon: NSRect, screens: [NSRect], activeScreen: NSRect, lastDistance: CGFloat) -> NSRect {
        if screen(showing: icon, in: screens) != nil { return icon }
        let midX = min(max(activeScreen.maxX - lastDistance, activeScreen.minX + icon.width / 2), activeScreen.maxX - icon.width / 2)
        return NSRect(x: midX - icon.width / 2, y: activeScreen.maxY - icon.height, width: icon.width, height: icon.height)
    }

    /// The icon must be at the top of the screen: until macOS places it, it sits at the bottom left.
    private static func screen(showing icon: NSRect, in screens: [NSRect]) -> NSRect? {
        screens.first { NSMouseInRect(NSPoint(x: icon.midX, y: icon.midY), $0, false) && $0.maxY - icon.maxY < icon.height }
    }
}
