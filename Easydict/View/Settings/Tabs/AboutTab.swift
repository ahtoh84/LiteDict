//
//  AboutTab.swift
//  Easydict
//
//  Created by Kyle on 2023/10/29.
//  Copyright © 2023 izual. All rights reserved.
//

import AppKit
import SFSafeSymbols
import SwiftUI

// MARK: - AboutInfo

private enum AboutInfo {
    static let copyrightInfo = LocalizedStringResource(
        "NSHumanReadableCopyright",
        defaultValue: "Copyright © 2023-2026 tisfeng. All rights reserved.",
        table: "InfoPlist"
    )

    static var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle.main.infoDictionary?["CFBundleName"] as? String
            ?? "LiteDict"
    }

    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    static var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
    }

    static var versionDisplayText: LocalizedStringResource {
        if !build.isEmpty {
            return "setting.about.version_with_build \(version) \(build)"
        }
        return "setting.about.current_version \(version)"
    }

    static var copyableVersionText: String {
        build.isEmpty ? "\(appName) \(version)" : "\(appName) \(version) (\(build))"
    }
}

// MARK: - AboutTab

struct AboutTab: View {
    // MARK: Internal

    var body: some View {
        Form {
            Section {
                VStack(spacing: 8) {
                    Image(.logo)
                        .resizable()
                        .renderingMode(.original)
                        .frame(width: 104, height: 104)
                        .shadow(color: .black.opacity(0.15), radius: 2, x: 0, y: 1)

                    Text(AboutInfo.appName)
                        .font(.system(size: 26, weight: .semibold))

                    HStack(spacing: 6) {
                        Text(AboutInfo.versionDisplayText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Button {
                            copyVersionInformation()
                        } label: {
                            Image(systemSymbol: didCopyVersion ? .checkmark : .docOnDoc)
                                .font(.system(size: 12))
                                .foregroundStyle(didCopyVersion ? .green : .secondary)
                                .frame(width: 18, height: 18)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("setting.about.copy_version")
                    }
                    .frame(minHeight: 20)

                    Text("setting.about.summary")
                        .font(.system(size: 14))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            } footer: {
                Text(AboutInfo.copyrightInfo)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 12)
            }
        }
        .formStyle(.grouped)
        .onDisappear {
            copyResetTask?.cancel()
            copyResetTask = nil
        }
    }

    // MARK: Private

    @State private var didCopyVersion = false
    @State private var copyResetTask: Task<(), Never>?

    private func copyVersionInformation() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(AboutInfo.copyableVersionText, forType: .string)
        didCopyVersion = true
        copyResetTask?.cancel()
        copyResetTask = Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            didCopyVersion = false
        }
    }
}

// MARK: - AboutPanelView

/// Compact horizontal About view used by the standalone About menu window (`600 × 220`).
struct AboutPanelView: View {
    var body: some View {
        HStack(alignment: .center, spacing: 30) {
            Image(.logo)
                .resizable()
                .renderingMode(.original)
                .frame(width: 100, height: 100)
                .shadow(color: .gray, radius: 1, x: 0, y: 0.8)
                .padding(.bottom, 2)
                .padding(.leading, 16)
                .padding(.trailing, 16)

            VStack(alignment: .leading) {
                Text(AboutInfo.appName)
                    .font(.system(size: 35, weight: .medium))
                    .padding(.bottom, 3)

                Text("setting.about.current_version \(AboutInfo.version)")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 16)

                Text(AboutInfo.copyrightInfo)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

#Preview("Settings About") {
    AboutTab()
}

#Preview("About Panel") {
    AboutPanelView()
}
