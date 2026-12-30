//
//  PopButtonWindow.swift
//  Easydict
//
//  Created by tisfeng on 2026/12/14.
//  Copyright © 2026 izual. All rights reserved.
//

import AppKit

// MARK: - PopButtonWindow

/// Shows the selection icon without activating Easydict before the query starts.
final class PopButtonWindow: NSPanel {
    // MARK: Lifecycle

    init(onQuery: @escaping () -> ()) {
        self.onQuery = onQuery
        let frame = NSRect(x: 0, y: 0, width: 26, height: 26)
        super.init(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isOpaque = false
        hasShadow = true
        backgroundColor = .clear

        let button = NSButton(frame: frame.insetBy(dx: 4, dy: 4))
        button.image = NSImage(named: "blue-white-icon")
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.isBordered = false
        button.wantsLayer = true
        button.layer?.cornerRadius = 9
        button.layer?.masksToBounds = true
        button.autoresizingMask = [.width, .height]
        button.target = self
        button.action = #selector(queryOnClick)
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame: frame)
            glass.style = .regular
            glass.cornerRadius = 13
            if #available(macOS 27.0, *) {
                glass.effectIsInteractive = true
            }
            let wrapper = NSView(frame: frame)
            wrapper.addSubview(button)
            glass.contentView = wrapper
            contentView = glass
        } else {
            button.frame = frame
            button.layer?.cornerRadius = 5
            contentView = button
        }

        // Track hover even while the source app is frontmost. Clicks use native button tracking.
        button.addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect, .enabledDuringMouseDrag],
            owner: self,
            userInfo: nil
        ))
    }

    // MARK: Internal

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func mouseEntered(with event: NSEvent) {
        let config = AppConfiguration.shared
        guard !config.hideMainWindow || !config.clickQuery else { return }
        logInfo("Selection icon activated by hover")
        onQuery()
    }

    // MARK: Private

    private let onQuery: () -> ()

    @objc
    private func queryOnClick() {
        guard AppConfiguration.shared.hideMainWindow else { return }
        logInfo("Selection icon activated by click")
        onQuery()
    }
}
