//
//  LaunchArguments.swift
//  Easydict
//
//  Created by tisfeng on 2026/12/20.
//  Copyright © 2026 izual. All rights reserved.
//

import Foundation

/// The GUI also receives arguments from Launch Services, Xcode and the test host.
struct LaunchArguments {
    var help = false
    var queryText: [String] = []
    var detectText: [String] = []

    static func parseForLaunch(_ arguments: [String]) throws -> Self {
        var result = Self()
        var index = 0
        while index < arguments.count {
            let arg = arguments[index]
            if arg == "--" {
                break
            } else if arg == "-h" || arg == "--help" {
                result.help = true
            } else if arg == "-q" || arg == "--queryText", index + 1 < arguments.count {
                let next = arguments[index + 1]
                if !next.hasPrefix("-") {
                    result.queryText.append(next)
                    index += 1
                }
            } else if arg.hasPrefix("-q=") {
                result.queryText.append(String(arg.dropFirst(3)))
            } else if arg.hasPrefix("--queryText=") {
                result.queryText.append(String(arg.dropFirst(12)))
            } else if arg == "-d" || arg == "--detectText", index + 1 < arguments.count {
                let next = arguments[index + 1]
                if !next.hasPrefix("-") {
                    result.detectText.append(next)
                    index += 1
                }
            } else if arg.hasPrefix("-d=") {
                result.detectText.append(String(arg.dropFirst(3)))
            } else if arg.hasPrefix("--detectText=") {
                result.detectText.append(String(arg.dropFirst(13)))
            }
            index += 1
        }
        return result
    }

    /// A malformed option must never terminate the application.
    @MainActor
    static func handleLaunch() {
        guard let arguments = try? parseForLaunch(Array(CommandLine.arguments.dropFirst())) else { return }
        if arguments.help {
            logInfo("Usage: LiteDict [-q|--queryText <text>] [-d|--detectText <text>] [-h|--help]")
            return
        }
        let query = arguments.queryText.first
        let detection = arguments.detectText.first
        guard query != nil || detection != nil else { return }

        // Let the application delegate finish setting up windows and shortcuts.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if let query {
                QueryWindowManager.shared.showFloating(
                    .fixed,
                    queryText: query.trim(),
                    autoQuery: true,
                    actionType: .invokeQuery
                )
            }
            if let detection {
                QueryWindowManager.shared.background.detect(detection) { language in
                    logInfo(language)
                }
            }
        }
    }
}
