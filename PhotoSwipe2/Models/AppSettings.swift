//
//  AppSettings.swift
//  PhotoSwipe2
//
//  Option types shown in Settings.
//

import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Match iPhone"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// App-wide text size override. "Match iPhone" follows the Dynamic Type setting.
enum AppTextSize: String, CaseIterable, Identifiable {
    case system, small, large, extraLarge, huge, maximum

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Match iPhone Settings"
        case .small: "Small"
        case .large: "Default"
        case .extraLarge: "Extra Large"
        case .huge: "Huge"
        case .maximum: "Maximum"
        }
    }

    var range: ClosedRange<DynamicTypeSize> {
        switch self {
        case .system: DynamicTypeSize.xSmall...DynamicTypeSize.accessibility5
        case .small: DynamicTypeSize.small...DynamicTypeSize.small
        case .large: DynamicTypeSize.large...DynamicTypeSize.large
        case .extraLarge: DynamicTypeSize.xxLarge...DynamicTypeSize.xxLarge
        case .huge: DynamicTypeSize.accessibility1...DynamicTypeSize.accessibility1
        case .maximum: DynamicTypeSize.accessibility3...DynamicTypeSize.accessibility3
        }
    }
}

enum ReviewOrder: String, CaseIterable, Identifiable {
    case newestFirst, oldestFirst, random

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newestFirst: "Newest First"
        case .oldestFirst: "Oldest First"
        case .random: "Shuffle"
        }
    }
}
