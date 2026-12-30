//
//  ResultHeaderView.swift
//  Easydict
//
//  Created by tisfeng on 2026/12/20.
//  Copyright © 2026 izual. All rights reserved.
//

import AppKit
import Combine
import SFSafeSymbols

/// The header stays visible when the body is collapsed or still loading.
final class ResultHeaderView: NSView {
    // MARK: Lifecycle

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        for view in [icon, name, model, error, loading, arrow, retry, stop, separator] { addSubview(view) }
        separator.wantsLayer = true
        separator.isHidden = true
        name.isEditable = false
        name.isBordered = false
        name.backgroundColor = .clear
        name.maximumNumberOfLines = 1
        name.lineBreakMode = .byTruncatingTail
        name.cell?.truncatesLastVisibleLine = true
        name.alignment = .center
        name.font = .systemFont(ofSize: 13, weight: .medium)
        arrowIconLayer.bounds = CGRect(x: 0, y: 0, width: 22, height: 22)
        arrowIconLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        arrowIconLayer.contentsGravity = .center
        arrow.layer?.addSublayer(arrowIconLayer)
        model.clickBlock = { [weak self] _ in self?.showModels() }
        arrow.clickBlock = { [weak self] _ in self?.row?.toggle() }
        stop.clickBlock = { [weak self] _ in self?.row?.stop() }
        retry.clickBlock = { [weak self] _ in self?.row?.onRetry?() }
        stop.image = NSImage.querySymbol(.stopCircle)?.imageWithTintColor(.color(withHexString: "#707070"))
        stop.toolTip = NSLocalizedString("common.stop", comment: "")
        retry.toolTip = NSLocalizedString("common.retry", comment: "")
        self.modelSubscription = NotificationCenter.default.publisher(for: .cliModelsDidChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in self?.modelsChanged(notification) }
        updateColors()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    // MARK: Internal

    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { row?.toggle() }
    }

    override func mouseDown(with event: NSEvent) {}

    override func layout() {
        super.layout()
        guard row != nil else { return }
        let minimum = QueryWindowMetrics.shared.minimum.width
        let ratio = bounds.width / max(1, minimum - 20)
        let center = bounds.midY
        icon.frame = NSRect(x: 10, y: center - 8, width: 16, height: 16)
        let size = name.intrinsicContentSize
        let titleWidth = min(size.width, 127 * ratio)
        let nameSpacing: CGFloat = 6
        name.frame = NSRect(
            x: icon.frame.maxX + nameSpacing, y: center - size.height / 2, width: titleWidth, height: size.height
        )
        let arrowFrame = NSRect(x: bounds.width - 30, y: center - 11, width: 22, height: 22)
        let modelX = name.frame.maxX + (model.isHidden ? 0 : nameSpacing)
        let controlsX = arrowFrame.minX - (stop.isHidden && retry.isHidden ? 0 : 24)
        let dotsWidth = loading.intrinsicContentSize.width
        let statusWidth: CGFloat = if !loading.isHidden { dotsWidth + 3 } else { error.isHidden ? 0 : 21 }
        let available = max(0, controlsX - statusWidth - modelX - 4)
        let modelSize = model.intrinsicContentSize
        let width = model.isHidden ? 0 : min(modelSize.width, available)
        model.frame = NSRect(x: modelX, y: center - modelSize.height / 2, width: width, height: modelSize.height)
        error.frame = NSRect(x: model.frame.maxX + 5, y: center - 8, width: 16, height: 16)
        loading.frame = NSRect(x: model.frame.maxX + 3, y: 0, width: dotsWidth, height: bounds.height)
        arrow.frame = arrowFrame
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        arrowIconLayer.position = CGPoint(x: arrowFrame.width / 2, y: arrowFrame.height / 2)
        CATransaction.commit()
        retry.frame = arrowFrame.offsetBy(dx: -24, dy: 0)
        stop.frame = retry.frame
        separator.frame = NSRect(x: 10, y: 0, width: max(0, bounds.width - 20), height: 0.5)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateArrowImage()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    func display(_ row: ResultRowState) {
        self.row = row
        let service = row.service
        icon.image = NSImage(named: service.iconName())
        name.stringValue = service.name()
        name.toolTip = name.stringValue
        updateModel()
        updateStatus()
    }

    func updateStatus() {
        guard let row else { return }
        let result = row.result
        let streaming = row.service.isStream()
        let busy = result.isLoading || row.awaitingDictionary
        let kind = result.error?.type
        let warning = kind == .unsupportedLanguage || kind == .unsupportedQueryType || (kind == .noResult && !streaming)
        loading.startLoading(busy)
        error.isHidden = busy || result.isCombinedOCRFailure || result.hasTranslatedResult || !warning
        error.image = NSImage(named: result.isWarningErrorType ? "disabled" : "error")
        stop
            .isHidden =
            !(streaming && (result.isCombinedOCRInProgress || result.hasTranslatedResult && !result.isStreamFinished))
        retry.isHidden = !stop.isHidden || (!row.dictionaryFailed && (result.error == nil || result.isWarningErrorType))
        needsLayout = true
        let expanded = row.showsContent
        separator.isHidden = !expanded
        arrow.toolTip = expanded ? NSLocalizedString("common.hide", comment: "") : NSLocalizedString(
            "common.show",
            comment: ""
        )
        updateArrow(expanded: expanded, rowID: ObjectIdentifier(row))
    }

    // MARK: Private

    private struct ModelSelection {
        let service: StreamService
        let id: String
    }

    private weak var row: ResultRowState?
    private let icon = NSImageView()
    private let name = NSTextField(frame: .zero)
    private let model = ServiceModelButton(frame: .zero)
    private let error = NSImageView()
    private let loading = LoadingDotsView(frame: .zero)
    private let arrow = QueryButton(frame: .zero)
    private let arrowIconLayer = CALayer()
    private var arrowDarkMode: Bool?
    private var arrowState: (rowID: ObjectIdentifier, expanded: Bool)?
    private let stop = QueryButton(frame: .zero)
    private let retry = QueryButton(frame: .zero)
    private let separator = NSView(frame: .zero)
    private var modelSubscription: AnyCancellable?

    private func updateColors() {
        layer?.backgroundColor = queryColors.header.cgColor
        separator.layer?.backgroundColor = queryColors.separator.cgColor
        name.textColor = queryColors.text.withAlphaComponent(0.9)
        retry.image = NSImage.querySymbol(.arrowClockwiseCircle)?
            .imageWithTintColor(queryColors.tint)
        arrowDarkMode = nil
        updateArrowImage()
    }

    private func updateArrowImage() {
        let dark = queryColors.isDark
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        guard arrowDarkMode != dark || arrowIconLayer.contents == nil || arrowIconLayer.contentsScale != scale else {
            return
        }
        arrowDarkMode = dark
        let tint = queryColors.tint.withAlphaComponent(0.65)
        let config = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        let image = NSImage(systemSymbol: .chevronLeft, accessibilityDescription: nil)
            .withSymbolConfiguration(config)
            .map { $0.imageWithTintColor(tint) }
            ?? NSImage(named: "arrow-left")?.queryImage(size: NSSize(width: 22, height: 22))
            .imageWithTintColor(tint)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        arrowIconLayer.contentsScale = scale
        arrowIconLayer.contents = image?.layerContents(forContentsScale: scale)
        CATransaction.commit()
    }

    private func updateArrow(expanded: Bool, rowID: ObjectIdentifier) {
        updateArrowImage()
        let previous = arrowState
        let shouldAnimate = previous?.rowID == rowID
            && previous?.expanded != expanded
            && window != nil
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if previous?.rowID == rowID, previous?.expanded == expanded { return }
        arrowState = (rowID, expanded)

        let isFlipped = arrow.layer?.isGeometryFlipped ?? true
        let expandedAngle: CGFloat = isFlipped ? -.pi / 2 : .pi / 2
        let targetAngle: CGFloat = expanded ? expandedAngle : 0
        let currentAngle = (arrowIconLayer.presentation()?.value(forKeyPath: "transform.rotation.z") as? CGFloat)
            ?? (previous?.expanded == true ? expandedAngle : 0)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        arrowIconLayer.removeAnimation(forKey: "arrowRotation")
        arrowIconLayer.transform = CATransform3DMakeRotation(targetAngle, 0, 0, 1)
        CATransaction.commit()

        guard shouldAnimate else { return }
        let animation = CABasicAnimation(keyPath: "transform.rotation.z")
        animation.fromValue = currentAngle
        animation.toValue = targetAngle
        animation.duration = 0.2
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        arrowIconLayer.add(animation, forKey: "arrowRotation")
    }

    private func modelsChanged(_ notification: Notification) {
        guard let service = row?.service as? CLIService else { return }
        if let type = notification.userInfo?[UserInfoKey.serviceType] as? String,
           type != service.serviceType().rawValue { return }
        updateModel()
    }

    private func updateModel() {
        needsLayout = true
        let service = row?.service as? StreamService
        model.isHidden = service == nil
        model.title = service?.modelDisplayName ?? ""
        model.toolTip = service.map { $0.modelSelectionTitle(for: $0.model) }
    }

    private func showModels() {
        guard let service = row?.service as? StreamService else { return }
        let menu = NSMenu()
        for id in service.selectableModels {
            let item = menu.addItem(
                withTitle: service.modelSelectionTitle(for: id),
                action: #selector(selectModel),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = ModelSelection(service: service, id: id)
            item.state = id == service.model ? .on : .off
            item.toolTip = id.isEmpty ? item.title : id
        }
        if let hint = service.modelSelectionHint, !hint.isEmpty {
            menu.addItem(.separator())
            menu.addItem(withTitle: hint, action: nil, keyEquivalent: "")
        }
        menu.popUp(belowView: model)
    }

    @objc
    private func selectModel(_ item: NSMenuItem) {
        guard let selection = item.representedObject as? ModelSelection,
              row?.service === selection.service else { return }
        selection.service.selectModel(selection.id)
        updateModel()
    }
}
