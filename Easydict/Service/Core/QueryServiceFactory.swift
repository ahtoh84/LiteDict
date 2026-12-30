//
//  QueryServiceFactory.swift
//  Easydict
//
//  Created by tisfeng on 2025/12/16.
//  Copyright © 2025 izual. All rights reserved.
//

import Foundation

// MARK: - ServiceIdentifier

/// A stored service ID is the service type followed by an optional "#instance" suffix.
struct ServiceIdentifier {
    // MARK: Lifecycle

    init(_ value: String) {
        guard let separator = value.firstIndex(of: "#") else {
            self.serviceType = ServiceType(rawValue: value)
            self.uuid = ""
            return
        }
        self.serviceType = ServiceType(rawValue: String(value[..<separator]))
        self.uuid = String(value[value.index(after: separator)...])
    }

    // MARK: Internal

    let serviceType: ServiceType
    let uuid: String
}

// MARK: - QueryServiceMetadata

struct QueryServiceMetadata {
    let serviceType: ServiceType
    let uuid: String
    let title: String
    let apiKeyRequirement: ServiceAPIKeyRequirement
    let isStream: Bool
    let allowsMultipleInstances: Bool
}

// MARK: - ServiceRegistration

private struct ServiceRegistration {
    // MARK: Lifecycle

    init(
        _ serviceType: ServiceType,
        _ serviceClass: QueryService.Type,
        _ titleKey: String,
        apiKeyRequirement: ServiceAPIKeyRequirement = .userProvided,
        allowsMultipleInstances: Bool = false
    ) {
        self.serviceType = serviceType
        self.serviceClass = serviceClass
        self.titleKey = titleKey
        self.apiKeyRequirement = apiKeyRequirement
        self.allowsMultipleInstances = allowsMultipleInstances
    }

    // MARK: Internal

    let serviceType: ServiceType
    let serviceClass: QueryService.Type
    let titleKey: String
    let apiKeyRequirement: ServiceAPIKeyRequirement
    let allowsMultipleInstances: Bool
}

// MARK: - QueryServiceFactory

/// A registry that maps `ServiceType` identifiers to their corresponding `QueryService` subclasses.
final class QueryServiceFactory {
    // MARK: Internal

    /// Shared singleton instance.
    static let shared = QueryServiceFactory()

    var allServiceTypes: [ServiceType] {
        serviceRegistrations.map(\.serviceType)
    }

    var allServiceTypeIDs: [String] {
        allServiceTypes.map(\.rawValue)
    }

    func service(withTypeId typeIdIfHave: String) -> QueryService? {
        let identifier = ServiceIdentifier(typeIdIfHave)

        guard let serviceClass = registration(for: identifier.serviceType)?.serviceClass else {
            return nil
        }

        let service = serviceClass.init()
        service.uuid = identifier.uuid
        return service
    }

    func services(fromTypes types: [String]) -> [QueryService] {
        types.compactMap { service(withTypeId: $0) }
    }

    func isStreamService(typeIdIfHave: String) -> Bool {
        guard let serviceClass = registration(for: ServiceIdentifier(typeIdIfHave).serviceType)?.serviceClass else {
            return false
        }
        return serviceClass is StreamService.Type
    }

    func metadata(withTypeId typeIdIfHave: String) -> QueryServiceMetadata? {
        let identifier = ServiceIdentifier(typeIdIfHave)
        guard let registration = registration(for: identifier.serviceType) else { return nil }

        return QueryServiceMetadata(
            serviceType: registration.serviceType,
            uuid: identifier.uuid,
            title: title(
                for: registration.serviceType,
                uuid: identifier.uuid,
                fallbackKey: registration.titleKey
            ),
            apiKeyRequirement: registration.apiKeyRequirement,
            isStream: registration.serviceClass is StreamService.Type,
            allowsMultipleInstances: registration.allowsMultipleInstances
        )
    }

    // MARK: Private

    private let serviceRegistrations: [ServiceRegistration] = [
        .init(.appleDictionary, AppleDictionaryService.self, "service.apple_dictionary.name", apiKeyRequirement: .none),
        .init(.apple, AppleService.self, "service.apple.name", apiKeyRequirement: .none),
        .init(.google, GoogleService.self, "service.google.name", apiKeyRequirement: .none),
        .init(.deepL, DeepLService.self, "service.deepl.name", apiKeyRequirement: .none),
        .init(.ollama, OllamaService.self, "service.ollama.name", apiKeyRequirement: .none),
        .init(.openCodeGo, OpenCodeGoService.self, "service.opencode_go.name"),
        // Third-party APIs (BYOK)
        .init(.openAI, OpenAIService.self, "service.openai.name"),
        .init(.qianfan, QianfanService.self, "service.qianfan.name"),
        .init(.deepSeek, DeepSeekService.self, "service.deepseek.name"),
        .init(.groq, GroqService.self, "service.groq.name"),
        .init(.zhipu, ZhipuService.self, "service.zhipu.name"),
        .init(.miniMax, MiniMaxService.self, "service.minimax.name"),
        .init(.tokenHub, TokenHubService.self, "service.tokenhub.name"),
        .init(.gemini, GeminiService.self, "service.gemini.name"),
        .init(.claude, ClaudeService.self, "service.claude.name"),
        .init(.customOpenAI, CustomOpenAIService.self, "service.custom_openai.name", allowsMultipleInstances: true),
        .init(.baidu, BaiduService.self, "service.baidu.name"),
        .init(.volcano, VolcanoService.self, "service.volcano.name"),
        .init(.alibaba, AliService.self, "service.ali.name"),
        .init(.doubao, DoubaoService.self, "service.doubao.name"),
        // Local CLI Agents
        .init(.claudeCode, ClaudeCodeService.self, "service.claude_code.name", apiKeyRequirement: .agentCLI),
        .init(.codexCLI, CodexService.self, "service.codex_cli.name", apiKeyRequirement: .agentCLI),
        .init(.gitHubCopilot, GitHubCopilotService.self, "service.github_copilot.name", apiKeyRequirement: .agentCLI),
        .init(
            .antigravityCLI,
            AntigravityCLIService.self,
            "service.antigravity_cli.name",
            apiKeyRequirement: .agentCLI
        ),
    ]

    private func registration(for serviceType: ServiceType) -> ServiceRegistration? {
        serviceRegistrations.first { $0.serviceType == serviceType }
    }

    private func title(for serviceType: ServiceType, uuid: String, fallbackKey: String) -> String {
        if serviceType == .customOpenAI {
            return CustomOpenAIService.displayName(for: uuid)
        }
        return I18nHelper.shared.localizedBundle.localizedString(forKey: fallbackKey, value: nil, table: nil)
    }
}
