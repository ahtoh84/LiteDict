//
//  QueryEditor.swift
//  Easydict
//
//  Created by tisfeng on 2026/12/20.
//  Copyright © 2026 izual. All rights reserved.
//

import AppKit

/// Handles native text editing, including input methods and the plain-text paste policy.
final class QueryEditor: QueryMenuTextView {
    // MARK: Lifecycle

    override convenience init(frame frameRect: NSRect) {
        self.init(usingTextLayoutManager: true)
        frame = frameRect
    }

    override init(frame frameRect: NSRect, textContainer: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: textContainer)
        alignment = .natural
        self.textContainerInset = .zero
        font = .systemFont(ofSize: 14)
        isAutomaticLinkDetectionEnabled = true
        let checks: NSTextCheckingResult.CheckingType = [
            .orthography, .grammar, .date, .address, .link, .quote, .replacement,
            .correction, .phoneNumber, .transitInformation,
        ]
        enabledTextCheckingTypes = checks.rawValue
        configurePlaceholderLabel()
        updateParagraphStyle()
        updateColors()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    // MARK: Internal

    override var string: String {
        didSet { updatePlaceholderVisibility() }
    }

    override var textContainerInset: NSSize {
        didSet { needsLayout = true }
    }

    var pasteTextBlock: ((String) -> ())?
    var updateTextBlock: ((String) -> ())?

    var placeholder: String = "" {
        didSet { updatePlaceholderContent() }
    }

    var customParagraphSpacing: CGFloat = 0 {
        didSet { updateParagraphStyle() }
    }

    override func paste(_ sender: Any?) {
        pasteAsPlainText(sender)
        pasteTextBlock?(string)
    }

    override func pasteAsPlainText(_ sender: Any?) {
        let board = NSPasteboard.general
        let plainText = board.string(forType: .string)
            ?? (board.readObjects(forClasses: [NSAttributedString.self])?.first as? NSAttributedString)?.string
        guard let content = plainText?.trim() else { return }
        let range = selectedRange()
        let replacesAll = range.length == string.utf16.count
        insertText(content, replacementRange: range)
        if replacesAll {
            updateParagraphStyle()
            updateTextBlock?(string)
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    override func layout() {
        super.layout()
        let linePadding = textContainer?.lineFragmentPadding ?? 5
        let x = textContainerOrigin.x + linePadding - 2
        let y = textContainerOrigin.y
        let width = max(0, bounds.width - x - textContainerOrigin.x - linePadding + 2)
        placeholderLabel.frame = NSRect(x: x, y: y, width: width, height: max(0, bounds.height - y))
    }

    override func didChangeText() {
        super.didChangeText()
        updatePlaceholderVisibility()
    }

    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        updatePlaceholderVisibility()
    }

    override func unmarkText() {
        super.unmarkText()
        updatePlaceholderVisibility()
    }

    /// Explicitly clearing or replacing the editor ends any active input method composition.
    func replaceInput(_ text: String) {
        if hasMarkedText() {
            unmarkText()
            inputContext?.discardMarkedText()
        }
        string = text
        updatePlaceholderVisibility()
    }

    func updateFont(_ newFont: NSFont) {
        font = newFont
        updateParagraphStyle()
    }

    func updateTextAndParagraphStyle(_ text: String) {
        replaceInput(text)
        updateParagraphStyle()
        updateTextBlock?(text)
    }

    // MARK: Private

    private final class PlaceholderLabel: NSTextField {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    private let placeholderLabel = PlaceholderLabel(frame: .zero)

    private func configurePlaceholderLabel() {
        placeholderLabel.isEditable = false
        placeholderLabel.isSelectable = false
        placeholderLabel.isBordered = false
        placeholderLabel.isBezeled = false
        placeholderLabel.drawsBackground = false
        placeholderLabel.refusesFirstResponder = true
        placeholderLabel.maximumNumberOfLines = 0
        placeholderLabel.lineBreakMode = .byWordWrapping
        placeholderLabel.usesSingleLineMode = false
        placeholderLabel.alignment = .natural
        addSubview(placeholderLabel)
        updatePlaceholderContent()
    }

    private func updatePlaceholderContent() {
        placeholderLabel.attributedStringValue = NSAttributedString(
            string: placeholder,
            attributes: [
                .foregroundColor: NSColor.placeholderTextColor,
                .font: font ?? .systemFont(ofSize: 14),
                .paragraphStyle: defaultParagraphStyle ?? .default,
            ]
        )
        updatePlaceholderVisibility()
        needsLayout = true
    }

    private func updatePlaceholderVisibility() {
        placeholderLabel.isHidden = !string.isEmpty || placeholder.isEmpty || hasMarkedText()
    }

    private func updateColors() {
        backgroundColor = .clear
        textColor = queryColors.text
        updatePlaceholderContent()
    }

    private func updateParagraphStyle() {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = lineSpacing
        style.lineHeightMultiple = 1
        style.lineBreakMode = .byWordWrapping
        style.paragraphSpacing = customParagraphSpacing
        defaultParagraphStyle = style
        if let storage = textStorage, storage.length > 0 {
            storage.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: storage.length))
        }
        updatePlaceholderContent()
    }
}
