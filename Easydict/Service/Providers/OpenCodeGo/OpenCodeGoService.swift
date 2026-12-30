//
//  OpenCodeGoService.swift
//  Easydict
//
//  Created by Custom Fork on 2026/12/30.
//  Copyright © 2026 izual. All rights reserved.
//

import Defaults
import Foundation

// MARK: - OpenCodeGoService

/// OpenCode Go OpenAI-compatible translation service.
/// Automatically injects a stable `x-opencode-session` header required by OpenCode Go
/// inference endpoints and defaults to DeepSeek V4.1 Flash.
class OpenCodeGoService: OpenAIService {
    // MARK: Public

    public override func name() -> String {
        NSLocalizedString("service.opencode_go.name", comment: "")
    }

    public override func serviceType() -> ServiceType {
        .openCodeGo
    }

    public override func link() -> String? {
        "https://opencode.ai/docs/go/"
    }

    // MARK: Internal

    override var supportsStreamingToggle: Bool { true }

    override var streamUpdateInterval: TimeInterval { 0.08 }

    override var defaultModels: [String] {
        OpenCodeGoModel.allCases.map(\.rawValue)
    }

    override var defaultModel: String {
        OpenCodeGoModel.deepseekV41Flash.rawValue
    }

    override var defaultEndpoint: String {
        "https://opencode.ai/inference/go/openai/v1/chat/completions"
    }

    override var observeKeys: [Defaults.Key<String>] {
        [apiKeyKey, supportedModelsKey]
    }

    override var sendsAzureAPIKeyHeader: Bool { false }

    override var additionalHeaders: [String: String] {
        ["x-opencode-session": resolvedSessionID()]
    }

    // MARK: Private

    private static let sessionLock = NSLock()

    private func resolvedSessionID() -> String {
        Self.sessionLock.lock()
        defer { Self.sessionLock.unlock() }

        let existing = Defaults[.openCodeGoSessionID].trim()
        if !existing.isEmpty {
            return existing
        }
        let generated = "ses_\(UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased())"
        Defaults[.openCodeGoSessionID] = generated
        return generated
    }
}

// MARK: - OpenCodeGoModel

enum OpenCodeGoModel: String, CaseIterable {
    case deepseekV41Flash = "deepseek-v4.1-flash"
    case deepseekV41FlashFast = "deepseek-v4.1-flash-fast"
}
