//
//  DisabledAppSettingsSheet.swift
//  Easydict
//
//  Created by phlpsong on 2024/1/15.
//  Copyright © 2024 izual. All rights reserved.
//

import Combine
import SFSafeSymbols
import SwiftUI

// MARK: - DisabledAppDisplayInfo

private struct DisabledAppDisplayInfo {
    let icon: NSImage
    let name: String
}

// MARK: - DisabledAppViewModel

@MainActor
private class DisabledAppViewModel: ObservableObject {
    // MARK: Internal

    @Published var appModelList: [AppTriggerConfig] = []
    @Published var appInfoByBundleID: [String: DisabledAppDisplayInfo] = [:]
    @Published var selectedAppModels: Set<AppTriggerConfig> = []
    @Published var isShowImportErrorAlert = false

    @Published var isImporting = false {
        didSet {
            // https://github.com/tisfeng/Easydict/issues/346
            AppConfiguration.shared.disabledAutoSelect = isImporting
        }
    }

    func fetchDisabledApps() async {
        let allAppModelList = AppTriggerStore.rules
        let resolved = await Task.detached(priority: .userInitiated) {
            Self.resolveApps(allAppModelList)
        }.value
        guard !Task.isCancelled else { return }
        appModelList = resolved.models
        appInfoByBundleID = resolved.info
    }

    func saveDisabledApps() {
        AppTriggerStore.rules = appModelList
    }

    func removeDisabledApp() {
        appModelList = appModelList.filter { !selectedAppModels.contains($0) }
        saveDisabledApps()
        selectedAppModels = []
    }

    func newAppURLsSelected(from urls: [URL]) {
        urls.forEach { url in
            let gotAccess = url.startAccessingSecurityScopedResource()
            if !gotAccess { return }
            appendNewDisabledApp(for: url)
            url.stopAccessingSecurityScopedResource()
        }
    }

    func appendNewDisabledApp(for url: URL) {
        guard let selectAppModel = disabledAppModel(from: url) else { return }
        guard !appModelList.contains(selectAppModel) else { return }
        appModelList.append(selectAppModel)
        if let info = Self.displayInfo(for: url) {
            appInfoByBundleID[selectAppModel.appBundleID] = info
        }
        saveDisabledApps()
    }

    func disabledAppModel(from url: URL) -> AppTriggerConfig? {
        let appModel = AppTriggerConfig()
        guard let bundle = Bundle(url: url) else { return nil }
        appModel.appBundleID = bundle.bundleIdentifier ?? ""
        appModel.triggerType = []
        return appModel
    }

    // MARK: Private

    private nonisolated static func resolveApps(
        _ rules: [AppTriggerConfig]
    )
        -> (models: [AppTriggerConfig], info: [String: DisabledAppDisplayInfo]) {
        let workspace = NSWorkspace.shared
        var models: [AppTriggerConfig] = []
        var info: [String: DisabledAppDisplayInfo] = [:]
        for appModel in rules {
            guard let appURL = workspace.urlForApplication(withBundleIdentifier: appModel.appBundleID) else {
                continue
            }
            models.append(appModel)
            if let display = displayInfo(for: appURL) {
                info[appModel.appBundleID] = display
            }
        }
        return (models, info)
    }

    private nonisolated static func displayInfo(for appURL: URL) -> DisabledAppDisplayInfo? {
        let icon = NSWorkspace.shared.icon(forFile: appURL.path(percentEncoded: false))
        let name = Bundle(url: appURL)?.applicationName
            ?? appURL.deletingPathExtension().lastPathComponent
        return DisabledAppDisplayInfo(icon: icon, name: name)
    }
}

// MARK: - DisabledAppSettingsSheet

struct DisabledAppSettingsSheet: View {
    // MARK: Internal

    var listToolbar: some View {
        ListToolbar()
            .fileImporter(
                isPresented: $disabledAppViewModel.isImporting,
                allowedContentTypes: [.application],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case let .success(urls):
                    disabledAppViewModel.newAppURLsSelected(from: urls)
                case let .failure(error):
                    logError("fileImporter error: \(error)")
                    disabledAppViewModel.isShowImportErrorAlert.toggle()
                }
            }
            .alert(isPresented: $disabledAppViewModel.isShowImportErrorAlert) {
                Alert(
                    title: Text(verbatim: ""),
                    message: Text(verbatim: I18nHelper.localizedString("setting.disabled.import_app_error.message")),
                    dismissButton: .default(Text(verbatim: I18nHelper.localizedString("common.ok")))
                )
            }
    }

    var appListView: some View {
        List(selection: $disabledAppViewModel.selectedAppModels) {
            ForEach(disabledAppViewModel.appModelList, id: \.self) { app in
                BlockAppItemView(with: app)
                    .tag(app)
            }
            .listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollIndicators(.never)
    }

    var appListViewWithToolbar: some View {
        VStack(spacing: 0) {
            appListView

            listToolbar
        }
        .borderedCard()
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .onTapGesture {
            disabledAppViewModel.selectedAppModels = []
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("setting.selection.disabled_apps.description")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
                .padding(.top, 16)

            appListViewWithToolbar
        }
        .environmentObject(disabledAppViewModel)
        .task {
            await disabledAppViewModel.fetchDisabledApps()
        }
    }

    // MARK: Private

    @StateObject private var disabledAppViewModel = DisabledAppViewModel()
}

// MARK: - ListToolbar

private struct ListToolbar: View {
    // MARK: Internal

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 0) {
                ListButton(symbol: .plus) {
                    disabledAppViewModel.isImporting.toggle()
                }
                .disabled(false)
                Divider()
                    .padding(.vertical, 1)
                ListButton(symbol: .minus) {
                    disabledAppViewModel.removeDisabledApp()
                }
                .disabled(disabledAppViewModel.selectedAppModels.isEmpty)
                Spacer()
            }
            .padding(2)
        }
        .frame(height: 28)
        .background(Color("add_minus_bg_color"))
    }

    // MARK: Private

    @EnvironmentObject private var disabledAppViewModel: DisabledAppViewModel
}

// MARK: - ListButton

private struct ListButton: View {
    // MARK: Internal

    var symbol: SFSymbol
    var action: () -> ()

    var body: some View {
        Button(action: {
            action()
        }) {
            Image(systemSymbol: symbol)
                .resizable()
                .scaledToFit()
                .frame(width: 10, height: 10)
                .padding(.horizontal, 8)
                .contentShape(Rectangle())
                .foregroundStyle(isEnabled ? Color(.secondaryLabelColor) : Color(.tertiaryLabelColor))
                .font(.system(size: 14, weight: .semibold))
        }
        .buttonStyle(BorderlessButtonStyle())
    }

    // MARK: Private

    @Environment(\.isEnabled) private var isEnabled: Bool
}

// MARK: - BlockAppItemView

private struct BlockAppItemView: View {
    // MARK: Lifecycle

    init(with appModel: AppTriggerConfig) {
        self.appModel = appModel
    }

    // MARK: Internal

    @EnvironmentObject var disabledAppViewModel: DisabledAppViewModel

    var body: some View {
        let info = disabledAppViewModel.appInfoByBundleID[appModel.appBundleID]
        HStack(alignment: .center) {
            if let icon = info?.icon {
                Image(nsImage: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
            } else {
                Image(systemSymbol: .appDashed)
                    .frame(width: 24, height: 24)
                    .foregroundStyle(.secondary)
            }

            Text(info?.name ?? appModel.appBundleID)

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .padding(.vertical, 4)
        .padding(.leading, 6)
    }

    // MARK: Private

    private let appModel: AppTriggerConfig
}

#Preview {
    DisabledAppSettingsSheet()
}
