//
//  QueryColors.swift
//  Easydict
//
//  Created by tisfeng on 2026/12/20.
//  Copyright © 2026 izual. All rights reserved.
//

import AppKit
import Defaults

// MARK: - QueryColors

/// AppKit controls and dictionary CSS use the same text and background colors.
struct QueryColors {
    // MARK: Lifecycle

    private init(isDark: Bool, reduceTransparency: Bool, opacity: Double) {
        self.isDark = isDark
        let textHex = isDark ? "#ECECEE" : "#1D1D1F"
        let resultHex = isDark ? "#2C2C2E" : "#F5F5F7"
        self.textHex = textHex
        self.resultHex = resultHex
        self.text = .color(withHexString: textHex)
        if reduceTransparency {
            self.result = .color(withHexString: resultHex)
            self.window = .color(withHexString: isDark ? "#1E1E20" : "#FFFFFF")
            self.input = .color(withHexString: isDark ? resultHex : "#F2F2F7")
            self.header = .color(withHexString: isDark ? "#252527" : "#EBEBF0")
            self.languageBar = header
            self.cardBorder = isDark
                ? NSColor.white.withAlphaComponent(0.12)
                : NSColor.black.withAlphaComponent(0.08)
            self.separator = isDark
                ? NSColor.white.withAlphaComponent(0.08)
                : NSColor.black.withAlphaComponent(0.06)
        } else {
            let ratio = Self.normalizedOpacity(opacity)
            self.result = isDark
                ? NSColor.white.withAlphaComponent(0.04 + 0.12 * ratio)
                : NSColor.white.withAlphaComponent(0.28 + 0.62 * ratio)
            self.window = .clear
            self.input = isDark
                ? NSColor.white.withAlphaComponent(0.05 + 0.14 * ratio)
                : NSColor.white.withAlphaComponent(0.34 + 0.60 * ratio)
            self.header = .clear
            self.languageBar = isDark
                ? NSColor.white.withAlphaComponent(0.03 + 0.09 * ratio)
                : NSColor.white.withAlphaComponent(0.22 + 0.56 * ratio)
            self.cardBorder = isDark
                ? NSColor.white.withAlphaComponent(0.08 + 0.05 * ratio)
                : NSColor.black.withAlphaComponent(0.05 + 0.04 * ratio)
            self.separator = isDark
                ? NSColor.white.withAlphaComponent(0.08 + 0.04 * ratio)
                : NSColor.black.withAlphaComponent(0.05 + 0.03 * ratio)
        }
        self.tint = isDark ? .white : .black
    }

    // MARK: Internal

    static let minGlassOpacity: Double = 0.20
    static let maxGlassOpacity: Double = 1.00
    static let defaultGlassOpacity: Double = 0.70
    static let link = NSColor.color(withHexString: "#007AFF")

    static var light: QueryColors {
        QueryColors(isDark: false, reduceTransparency: false, opacity: Defaults[.windowGlassOpacity])
    }

    static var dark: QueryColors {
        QueryColors(isDark: true, reduceTransparency: false, opacity: Defaults[.windowGlassOpacity])
    }

    let isDark: Bool
    let window: NSColor
    let input: NSColor
    let header: NSColor
    let languageBar: NSColor
    let tint: NSColor
    let text: NSColor
    let result: NSColor
    let cardBorder: NSColor
    let separator: NSColor
    let textHex: String
    let resultHex: String

    static func normalizedOpacity(_ value: Double = Defaults[.windowGlassOpacity]) -> CGFloat {
        let clamped = min(max(value, minGlassOpacity), maxGlassOpacity)
        return CGFloat((clamped - minGlassOpacity) / (maxGlassOpacity - minGlassOpacity))
    }

    static func palette(for appearance: NSAppearance) -> QueryColors {
        let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let reduce = if #available(macOS 26.0, *) {
            NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        } else {
            true
        }
        let opacity = Defaults[.windowGlassOpacity]
        let key = CacheKey(
            isDark: isDark,
            reduceTransparency: reduce,
            opacityPercent: Int((opacity * 100).rounded())
        )
        return cacheLock.withLock {
            if let cached = paletteCache[key] {
                return cached
            }
            let created = QueryColors(isDark: isDark, reduceTransparency: reduce, opacity: opacity)
            if paletteCache.count > 32 {
                paletteCache.removeAll(keepingCapacity: true)
            }
            paletteCache[key] = created
            return created
        }
    }

    @available(macOS 26.0, *)
    static func applyGlassStyle(
        to glass: NSGlassEffectView,
        appearance: NSAppearance,
        opacity: Double = Defaults[.windowGlassOpacity]
    ) {
        let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let ratio = normalizedOpacity(opacity)
        if ratio < 0.25 {
            glass.style = .clear
            glass.tintColor = nil
        } else {
            glass.style = .regular
            let tintStrength = (ratio - 0.25) / 0.75
            if tintStrength <= 0.02 {
                glass.tintColor = nil
            } else {
                glass.tintColor = isDark
                    ? NSColor(white: 0.11, alpha: 0.68 * tintStrength)
                    : NSColor(white: 1.0, alpha: 0.56 * tintStrength)
            }
        }
    }

    // MARK: Private

    private struct CacheKey: Hashable {
        let isDark: Bool
        let reduceTransparency: Bool
        let opacityPercent: Int
    }

    private static let cacheLock = NSLock()
    private static var paletteCache: [CacheKey: QueryColors] = [:]
}

extension NSView {
    var queryColors: QueryColors {
        QueryColors.palette(for: window == nil ? NSApp.effectiveAppearance : effectiveAppearance)
    }
}
