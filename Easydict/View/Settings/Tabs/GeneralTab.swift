//
//  GeneralTab.swift
//  Easydict
//
//  Created by Kyle on 2023/12/29.
//  Copyright © 2023 izual. All rights reserved.
//

import AppKit
import Defaults
import LaunchAtLogin
import SFSafeSymbols
import SwiftUI

// MARK: - GeneralTab

struct GeneralTab: View {
    // MARK: Internal

    var body: some View {
        Form {
            Section {
                Picker("setting.general.language", selection: $appLanguage) {
                    ForEach(AppLanguage.allCases, id: \.rawValue) { language in
                        Text(language.name)
                            .tag(language)
                    }
                }
                .onChange(of: appLanguage) {
                    NotificationCenter.default.post(name: .languagePreferenceChanged, object: nil)
                }

                Picker(
                    "setting.general.appearance.light_dark_appearance",
                    selection: $appearanceType
                ) {
                    ForEach(AppearanceType.allCases, id: \.rawValue) { option in
                        Text(option.localizedStringResource)
                            .tag(option)
                    }
                }

                fontSizeSlider

                windowOpacitySlider

                Toggle(isOn: launchAtLoginBinding) {
                    Text("setting.general.startup_and_update.launch_at_startup")
                }
            } header: {
                Text("setting.general.app_setting.header")
            }

            Section {
                Toggle(
                    isOn: $hideMenuBarIcon.didSet(execute: { state in
                        if state {
                            if !shortcutsHaveSetuped {
                                Defaults[.hideMenuBarIcon] = false
                                showRefuseAlert = true
                            } else {
                                showHideMenuBarIconAlert = true
                            }
                        }
                    })
                ) {
                    Text("setting.general.menu_bar.hide_icon")
                }

                Picker("setting.general.menu_bar.change_icon", selection: $selectedMenuBarIcon) {
                    ForEach(MenuBarIconType.allCases) { option in
                        Label {
                            EmptyView()
                        } icon: {
                            Image(option.rawValue)
                                .renderingMode(.template)
                        }
                        .labelStyle(.iconOnly)
                    }
                }
            } header: {
                Text("setting.general.menu_bar")
            }

            Section {
                Toggle(isOn: $enableQueryRecords) {
                    SettingRowLabel(
                        titleKey: "setting.general.query_records",
                        subtitleKey: "setting.general.query_records.description"
                    )
                }

                if enableQueryRecords {
                    SheetChevronRow(
                        "setting.general.query_records.view",
                        sheetTitle: "setting.general.query_records",
                        width: .wide,
                        height: 540
                    ) {
                        QueryRecordsSheet()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .task {
            let status = await Task.detached(priority: .userInitiated) {
                LaunchAtLogin.isEnabled
            }.value
            Self.cachedLaunchAtLogin = status
            launchAtLoginEnabled = status
        }
        .onReceive(
            NSWorkspace.shared.notificationCenter.publisher(
                for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification
            )
        ) { _ in
            reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        }
        .alert(I18nHelper.localizedString("setting.general.menu_bar.hide_icon"), isPresented: $showRefuseAlert) {
            Button(I18nHelper.localizedString("common.ok")) {
                showRefuseAlert = false
            }
        } message: {
            Text(verbatim: I18nHelper.localizedString("setting.general.menu_bar.hide_icon.refused"))
        }
        .alert(
            I18nHelper.localizedString("setting.general.menu_bar.hide_icon"),
            isPresented: $showHideMenuBarIconAlert
        ) {
            HStack {
                Button(I18nHelper.localizedString("common.ok")) {
                    showHideMenuBarIconAlert = false
                }
                Button(I18nHelper.localizedString("common.cancel")) {
                    Defaults[.hideMenuBarIcon] = false
                }
            }
        } message: {
            Text(verbatim: I18nHelper.localizedString("setting.general.menu_bar.hide_icon.message"))
        }
    }

    // MARK: Private

    @MainActor private static var cachedLaunchAtLogin = false

    @AppStorage(AppLanguage.preferenceKey) private var appLanguage = AppLanguage.current

    @State private var launchAtLoginEnabled = GeneralTab.cachedLaunchAtLogin
    @State private var reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    @State private var showRefuseAlert = false
    @State private var showHideMenuBarIconAlert = false

    @Default(.appearanceType) private var appearanceType
    @Default(.fontSizeOptionIndex) private var fontSizeOptionIndex
    @Default(.windowGlassOpacity) private var windowGlassOpacity
    @Default(.enableQueryRecords) private var enableQueryRecords
    @Default(.hideMenuBarIcon) private var hideMenuBarIcon
    @Default(.selectedMenuBarIcon) private var selectedMenuBarIcon

    private var shortcutsHaveSetuped: Bool {
        Defaults[.inputShortcut] != nil || Defaults[.selectionShortcut] != nil
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLoginEnabled },
            set: { newValue in
                launchAtLoginEnabled = newValue
                Self.cachedLaunchAtLogin = newValue
                Task.detached(priority: .userInitiated) {
                    LaunchAtLogin.isEnabled = newValue
                    let actual = LaunchAtLogin.isEnabled
                    await MainActor.run {
                        Self.cachedLaunchAtLogin = actual
                        launchAtLoginEnabled = actual
                    }
                }
            }
        )
    }

    private var windowOpacitySlider: some View {
        let percent = Int((windowGlassOpacity * 100).rounded())

        return VStack(alignment: .leading, spacing: 6) {
            Slider(
                value: $windowGlassOpacity,
                in: QueryColors.minGlassOpacity ... QueryColors.maxGlassOpacity,
                step: 0.05
            ) {
                HStack(spacing: 6) {
                    Text("setting.general.window_opacity.label")
                    Text(verbatim: "\(percent)%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            } minimumValueLabel: {
                Text("setting.general.window_opacity.clear")
                    .font(.system(size: 10))
            } maximumValueLabel: {
                Text("setting.general.window_opacity.solid")
                    .font(.system(size: 10))
            }
            .disabled(reduceTransparency)

            if reduceTransparency {
                Text("setting.general.window_opacity.reduced_hint")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var fontSizeSlider: some View {
        let bindingFontSize = Binding<Double>(
            get: { Double(fontSizeOptionIndex) },
            set: { newValue in fontSizeOptionIndex = UInt(newValue) }
        )

        return VStack(alignment: .leading, spacing: 6) {
            Slider(value: bindingFontSize, in: 0.0 ... 4.0, step: 1) {
                Text("setting.general.font.font_size.label")
            } minimumValueLabel: {
                Text("setting.general.font.small")
                    .font(.system(size: 10))
            } maximumValueLabel: {
                Text("setting.general.font.large")
                    .font(.system(size: 14))
            }

            Text("setting.general.font.shortcut_hint")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    GeneralTab()
}
