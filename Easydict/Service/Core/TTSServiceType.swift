//
//  TTSServiceType.swift
//  Easydict
//
//  Created by 戴藏龙 on 2024/1/13.
//  Copyright © 2024 izual. All rights reserved.
//

import Defaults
import Foundation

// MARK: - TTSServiceType

enum TTSServiceType: String, CaseIterable {
    case apple = "Apple"
    case google = "Google"
    case baidu = "Baidu"
}

// MARK: CustomLocalizedStringResourceConvertible

extension TTSServiceType: CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .apple:
            "setting.tts_service.options.apple"
        case .google:
            "setting.tts_service.options.google"
        case .baidu:
            "setting.tts_service.options.baidu"
        }
    }
}

// MARK: Defaults.Serializable

extension TTSServiceType: Defaults.Serializable {}
