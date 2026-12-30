//
//  OllamaService.swift
//  Easydict
//
//  Created by tisfeng on 2024/7/5.
//  Copyright © 2024 izual. All rights reserved.
//

import Alamofire
import Defaults
import Foundation

// MARK: - OllamaService

class OllamaService: BaseOpenAIService {
    // MARK: Public

    public override func name() -> String {
        NSLocalizedString("service.ollama.name", comment: "")
    }

    public override func serviceType() -> ServiceType {
        .ollama
    }

    // MARK: Internal

    override var defaultEndpoint: String {
        "http://localhost:11434/v1/chat/completions"
    }

    override var defaultModels: [String] {
        Self.cachedModels ?? ollamaModels
    }

    override var observeKeys: [Defaults.Key<String>] {
        [supportedModelsKey]
    }

    override func restoreConfiguration(_ info: QueryServiceConfiguration?, windowType: QueryWindowType) {
        super.restoreConfiguration(info, windowType: windowType)
        if enabled {
            refreshLocalModelsIfNeeded()
        }
    }

    override func apiKeyRequirement() -> ServiceAPIKeyRequirement {
        .none
    }

    override func configurationListItems() -> Any {
        refreshLocalModelsIfNeeded()
        return StreamSettings(service: self, credentials: .endpoint)
    }

    override func fetchRemoteModelIDs() async throws -> [String] {
        let models = try await localModels()
        let names = normalizedRemoteModelIDs(models.models.map(\.name))
        Self.cachedModels = names.isEmpty ? nil : names
        if !names.isEmpty {
            ollamaModels = names
        }
        return names
    }

    // MARK: Private

    private static var cachedModels: [String]?
    private static var didAttemptInitialProbe = false

    private var ollamaModels = [""]

    private func refreshLocalModelsIfNeeded() {
        guard Self.cachedModels == nil, !Self.didAttemptInitialProbe else { return }
        Self.didAttemptInitialProbe = true
        Task { [weak self] in
            guard let self else { return }
            do {
                let models = try await localModels()
                let names = models.models.map(\.name).filter { !$0.isEmpty }
                if !names.isEmpty {
                    Self.cachedModels = names
                    ollamaModels = names
                }
                logInfo("ollama models: \(names)")
            } catch {
                logInfo("Ollama local server not reachable: \(error.localizedDescription)")
            }
        }
    }

    /// Get Ollama modles https://github.com/ollama/ollama/blob/main/docs/api.md#list-local-models
    private func localModels() async throws -> OllamaModels {
        // endpoint is http://localhost:11434/v1/chat/completions, we need url http://localhost:11434/api/tags
        let endpointURL = URL(string: endpoint.trim())
        guard let endpointURL, let trueBaseURL = endpointURL.rootURL else {
            throw QueryError(
                type: .parameter, message: "`\(serviceType().rawValue)` endpoint is invalid"
            )
        }

        let modelsURL = trueBaseURL.appending(path: "api/tags", directoryHint: .notDirectory)
        let data = try await fetchRemoteModelData(url: modelsURL)
        return try JSONDecoder().decode(OllamaModels.self, from: data)
    }
}
