//
//  QueryWindow.swift
//  Easydict
//
//  Created by tisfeng on 2026/12/20.
//  Copyright © 2026 izual. All rights reserved.
//

import AppKit
import Combine
import Defaults

// MARK: - QueryWindow

/// Main windows activate Easydict. The two floating panels can receive keyboard input without
/// taking the source application's place in the macOS window cycle.
final class QueryWindow: NSPanel, NSWindowDelegate {
    // MARK: Lifecycle

    init(type: QueryWindowType) {
        self.windowType = type
        let frame = QueryWindowMetrics.shared.frame(for: type)
        self.controller = QueryViewController(windowType: type)
        self.titleBar = QueryTitleBar(frame: NSRect(x: 0, y: 0, width: frame.width, height: 30))
        var style: NSWindow.StyleMask = [.titled, .resizable, .miniaturizable, .closable]
        if type != .main { style.insert(.nonactivatingPanel) }
        super.init(contentRect: frame, styleMask: style, backing: .buffered, defer: true)
        controller.baseQueryWindow = self
        contentViewController = controller
        isReleasedWhenClosed = false
        isFloatingPanel = type != .main
        hidesOnDeactivate = false
        if type != .main {
            collectionBehavior.formUnion([.transient, .ignoresCycle])
            for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                standardWindowButton(button)?.isHidden = true
            }
        }
        isMovableByWindowBackground = true
        level = .normal
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        delegate = self
        isOpaque = false
        hasShadow = true
        backgroundColor = NSColor(name: nil) { appearance in
            QueryColors.palette(for: appearance).window
        }
        titleBar.pinButton.isHidden = type == .main
        titleBar.menuActionBlock = { [weak controller] action in controller?.receiveTitlebarAction(action) }
        installGlassBackground()
        installTitleBar()
        observeGlassPreferences()
    }

    deinit {
        if let accessibilityObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(accessibilityObserver)
        }
    }

    // MARK: Internal

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { windowType == .main }

    let windowType: QueryWindowType
    let controller: QueryViewController
    let titleBar: QueryTitleBar
    var resultGrowthAnchor: CGPoint?

    var isPinned = false {
        didSet {
            if isPinned { resultGrowthAnchor = nil }
            level = isPinned ? NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.utilityWindow))) : .normal
            titleBar.pin = isPinned
        }
    }

    override func animationResizeTime(_ newFrame: NSRect) -> TimeInterval { 0.2 }

    func windowDidBecomeKey(_ notification: Notification) {
        discardTask?.cancel()
        QueryWindowManager.shared.becameKey(self)
    }

    func windowDidResignKey(_ notification: Notification) {
        QueryWindowManager.shared.dismissIfUnpinned(self)
    }

    func windowWillClose(_ notification: Notification) {
        resultGrowthAnchor = nil
        controller.cancelAutoQuery()
    }

    func windowDidResize(_ notification: Notification) {
        QueryWindowMetrics.shared.save(self)
        controller.windowDidResize()
    }

    func windowDidMove(_ notification: Notification) {
        QueryWindowMetrics.shared.save(self)
    }

    func scheduleDocumentDiscard() {
        discardTask?.cancel()
        discardTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(60)) } catch { return }
            guard let self, !isVisible, !isPinned, !AppConfiguration.shared.keepPrevResultWhenEmpty else { return }
            controller.discardDictionaryWebViews()
        }
    }

    // MARK: Private

    private var discardTask: Task<(), Never>?
    private var glassBackgroundView: NSView?
    private var accessibilityObserver: NSObjectProtocol?
    private var opacitySubscription: AnyCancellable?
    private var appearanceObservation: NSKeyValueObservation?

    private func installGlassBackground() {
        guard #available(macOS 26.0, *),
              let themeFrame = contentView?.superview
        else { return }
        let glass = NSGlassEffectView(frame: themeFrame.bounds)
        glass.cornerRadius = 16
        glass.autoresizingMask = [.width, .height]
        glass.wantsLayer = true
        glass.layer?.zPosition = -1000
        QueryColors.applyGlassStyle(to: glass, appearance: effectiveAppearance)
        glass.isHidden = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        themeFrame.addSubview(glass, positioned: .below, relativeTo: nil)
        glassBackgroundView = glass
    }

    private func observeGlassPreferences() {
        accessibilityObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshGlassAppearance()
            }
        }
        opacitySubscription = Defaults.publisher(.windowGlassOpacity, options: [])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshGlassAppearance()
            }
        appearanceObservation = observe(\.effectiveAppearance, options: []) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.refreshGlassAppearance()
            }
        }
    }

    private func refreshGlassAppearance() {
        let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        if #available(macOS 26.0, *), let glass = glassBackgroundView as? NSGlassEffectView {
            glass.isHidden = reduce
            QueryColors.applyGlassStyle(to: glass, appearance: effectiveAppearance)
        }
        controller.table.refreshAppearanceColors()
        invalidateShadow()
    }

    private func installTitleBar() {
        guard let themeFrame = contentView?.superview else { return }
        titleBar.frame = themeFrame.bounds
        titleBar.autoresizingMask = [.width, .height]
        titleBar.wantsLayer = true
        titleBar.layer?.zPosition = 1000
        themeFrame.addSubview(titleBar, positioned: .above, relativeTo: nil)
    }
}
