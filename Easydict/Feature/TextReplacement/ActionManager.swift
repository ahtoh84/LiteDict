//
//  ActionManager.swift
//  Easydict
//
//  Created by tisfeng on 2025/8/29.
//  Copyright © 2025 izual. All rights reserved.
//

import AppKit
import Defaults
import Foundation
import SelectedTextKit

// MARK: - ActionManager

/// Singleton class responsible for handling various application actions
class ActionManager {
    // MARK: Internal

    // MARK: - Singleton

    static let shared = ActionManager()

    var translateService: StreamService = OpenCodeGoService()
    var polishService: StreamService = OpenCodeGoService()

    // MARK: - Text Field Detection and Access

    // MARK: - Public Methods

    /// Translate selected text and replace it with the translation result
    func translateAndReplace() async {
        logInfo("Translate and Replace")
        await executeTextReplacementAction(.translate)
    }

    /// Polish selected text and replace it with the polished result
    func polishAndReplace() async {
        logInfo("Polish and Replace")
        await executeTextReplacementAction(.polish)
    }

    // MARK: Private

    /// Type of text processing action
    private enum ProcessingType {
        case translate
        case polish
    }

    private let systemUtility = SystemUtility.shared

    // swiftlint:disable line_length
    private static func polishingChatMessages(_ chatQuery: ChatQueryParam) -> [ChatMessage] {
        let (text, sourceLanguage, _, _, _) = chatQuery.unpack()
        let systemPrompt = """
        You are a text polishing expert skilled in refining and enhancing written content. Your task is to improve the clarity, coherence, grammar, and overall quality of the text while maintaining the original meaning and intent. Focus on correcting grammatical errors, improving sentence structure, and enhancing readability. Ensure the polished text is natural and fluent. Only return the polished text, without including redundant quotes or additional notes.
        """
        let prompt = "Polish the following \(sourceLanguage.queryLanguageName) text to improve its clarity, coherence, grammar, and overall quality while maintaining the original meaning and intent: \"\"\"\(text)\"\"\""
        return [
            .init(role: .system, content: systemPrompt),
            .init(
                role: .user,
                content: "Polish the following English text to improve its clarity and coherence: \"\"\"The book was wrote by an unknown author but it was very popular among readers.\"\"\""
            ),
            .init(
                role: .assistant,
                content: "The book was written by an unknown author, but it was very popular among readers."
            ),
            .init(
                role: .user,
                content: "Polish the following English text to improve its grammar and readability: \"\"\"She don’t like the weather today, it makes her feel bad.\"\"\""
            ),
            .init(
                role: .assistant,
                content: "She doesn't like the weather today; it makes her feel bad."
            ),
            .init(
                role: .user,
                content: "Polish the following English text to enhance its overall quality: \"\"\"The project was successful although we faced many problems in the beginning.\"\"\""
            ),
            .init(
                role: .assistant,
                content: "The project was successful despite facing many problems in the beginning."
            ),
            .init(role: .user, content: prompt),
        ]
    }

    // MARK: - Core Action Methods

    /// Common method to execute text replacement actions
    private func executeTextReplacementAction(_ type: ProcessingType) async {
        let enableSelectAll = Defaults[.autoSelectAllTextFieldText]
        let elementInfo = await systemUtility.focusedElementInfo(enableSelectAll: enableSelectAll)

        // Prepare translation request
        var queryText = elementInfo.focusedText
        if queryText?.isEmpty ?? true {
            queryText = await systemUtility.getSelectedText()
        }

        guard let queryText, !queryText.isEmpty else {
            logInfo("No text selected or focused for \(type), skipping action")
            return
        }

        // Prepare replacement parameters
        guard let params = await prepareReplacement(queryText: queryText, type: type) else {
            return
        }

        // Execute the streaming service
        await performStreamingService(params: params, type: type, elementInfo: elementInfo)
    }

    // MARK: - Helper Methods

    /// Prepare replacement parameters from text field information
    private func prepareReplacement(
        queryText: String,
        type: ProcessingType
    ) async
        -> (text: String, from: TranslationLanguage, to: TranslationLanguage, serviceType: String)? {
        // Detect language and target
        let queryModel = try? await LanguageDetector().detectText(queryText)
        guard let detectedLanguage = queryModel?.detectedLanguage,
              let targetLanguage = queryModel?.queryTargetLanguage
        else {
            logError("Failed to detect target language, skipping \(type) and replace")
            return nil
        }

        let serviceType: String = switch type {
        case .translate:
            translateService.serviceType().rawValue
        case .polish:
            polishService.serviceType().rawValue
        }

        return (queryText, detectedLanguage, targetLanguage, serviceType)
    }

    // MARK: - Streaming Service Methods

    /// Perform translation or polishing using a streaming service
    private func performStreamingService(
        params: (text: String, from: TranslationLanguage, to: TranslationLanguage, serviceType: String),
        type: ProcessingType,
        elementInfo: FocusedElementInfo
    ) async {
        guard let service = QueryServiceFactory.shared.service(withTypeId: params.serviceType)
        else {
            logError("Service type \(params.serviceType) not found")
            return
        }

        guard let streamService = service as? StreamService else {
            logError("\(service.name()) does not support streaming")
            return
        }

        streamService.queryType = .translation
        if type == .polish {
            streamService.overrideChatMessageBuilder = Self.polishingChatMessages
        }

        logInfo("Using model: \(streamService.model)")

        do {
            try Task.checkCancellation()
            let (prehandled, prehandledResult) = try await streamService.prehandleQueryText(
                params.text,
                from: params.from,
                to: params.to
            )
            if prehandled, let error = prehandledResult.error {
                throw error
            }
            let chatStream = streamService.chatStreamTranslate(
                params.text,
                from: params.from,
                to: params.to
            )
            let contentStream = AsyncThrowingStream<String, Error> { continuation in
                Task {
                    do {
                        for try await chatResult in chatStream {
                            if let content = chatResult.content {
                                continuation.yield(content)
                            }
                        }
                        continuation.finish()
                    } catch {
                        continuation.finish(throwing: error)
                    }
                }
            }
            try Task.checkCancellation()
            await replaceTextWithStream(contentStream, elementInfo: elementInfo)
        } catch {
            if Task.isCancelled {
                logInfo("Streaming task cancelled")
            } else {
                logError("stream failed: \(error.localizedDescription)")
            }
        }
    }

    // swiftlint:enable line_length

    /// Replace text with streaming data
    @MainActor
    private func replaceTextWithStream(
        _ contentStream: AsyncThrowingStream<String, Error>,
        elementInfo: FocusedElementInfo
    ) async {
        logInfo("Replacing text with streaming content")

        // For avoding polluting user pasteboard content, we need to save and restore it when AX is not supported.
        let pasteboard = NSPasteboard.general
        var snapshotItems: [NSPasteboardItem]?

        let isSupportedAX = elementInfo.isSupportedAXElement
        if !isSupportedAX {
            snapshotItems = pasteboard.backupItems()
        }

        do {
            let textStrategy = systemUtility.textStrategies(for: elementInfo)

            /**
             - Note:
             For GitHub web text area, if select all and insert empty string,
             it will clear the text area and lose focus.
             So we do not insert empty string.
             */

            var result = ""
            var pendingText = ""
            var insertTask: Task<(), Never>?

            func flushPendingIfNeeded() {
                guard insertTask == nil, !pendingText.isEmpty else { return }
                let chunk = pendingText
                pendingText = ""
                insertTask = Task { @MainActor in
                    await systemUtility.insertText(chunk, using: textStrategy)
                    insertTask = nil
                    flushPendingIfNeeded()
                }
            }

            do {
                for try await content in contentStream where !content.isEmpty {
                    result += content
                    pendingText += content
                    flushPendingIfNeeded()
                }
                while let running = insertTask {
                    await running.value
                }
            } catch {
                if error is CancellationError || Task.isCancelled {
                    pendingText = ""
                } else {
                    flushPendingIfNeeded()
                }
                while let running = insertTask {
                    await running.value
                }
                throw error
            }
            logInfo("Final replacement result: \(result.prettyJSONString)")
        } catch {
            logError("Streaming replacement failed: \(error)")
        }

        if let snapshotItems, !isSupportedAX {
            pasteboard.restoreItems(snapshotItems)
        }
    }
}
