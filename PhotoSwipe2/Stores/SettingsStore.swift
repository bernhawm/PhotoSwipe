//
//  SettingsStore.swift
//  PhotoSwipe2
//

import SwiftUI

enum SettingsKeys {
    static let theme = "appTheme"
    static let textSize = "appTextSize"
    static let haptics = "hapticsEnabled"
    static let swapClean = "swapCleanDirections"
    static let showButtons = "showActionButtons"
    static let order = "reviewOrder"
    static let skipInAlbums = "skipPhotosInAlbums"
    static let sortTargets = "sortTargets"
    static let cleanLayout = "cleanLayout"
    /// Album titles saved by version 1.2 for the three swipe groups.
    static let legacyGroupNames = "SavedGroupNames"
}

@MainActor
@Observable
final class SettingsStore {
    @ObservationIgnored private let defaults: UserDefaults

    var theme: AppTheme { didSet { defaults.set(theme.rawValue, forKey: SettingsKeys.theme) } }
    var textSize: AppTextSize { didSet { defaults.set(textSize.rawValue, forKey: SettingsKeys.textSize) } }
    var hapticsEnabled: Bool {
        didSet {
            defaults.set(hapticsEnabled, forKey: SettingsKeys.haptics)
            Haptics.isEnabled = hapticsEnabled
        }
    }
    /// When on, swiping right deletes and swiping left keeps.
    var swapCleanDirections: Bool { didSet { defaults.set(swapCleanDirections, forKey: SettingsKeys.swapClean) } }
    /// On-screen buttons under the card, for anyone who can't or would rather not swipe.
    var showActionButtons: Bool { didSet { defaults.set(showActionButtons, forKey: SettingsKeys.showButtons) } }
    /// How many photos Clean Up shows at once.
    var cleanLayout: CleanLayout { didSet { defaults.set(cleanLayout.rawValue, forKey: SettingsKeys.cleanLayout) } }
    var order: ReviewOrder { didSet { defaults.set(order.rawValue, forKey: SettingsKeys.order) } }
    /// Sort mode skips photos that are already in one of your albums.
    var skipPhotosInAlbums: Bool { didSet { defaults.set(skipPhotosInAlbums, forKey: SettingsKeys.skipInAlbums) } }
    /// The album each direction sorts into, keyed by SwipeDirection.rawValue.
    private(set) var sortTargets: [String: SortTarget] { didSet { saveSortTargets() } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        theme = Self.value(defaults, SettingsKeys.theme, default: .system)
        textSize = Self.value(defaults, SettingsKeys.textSize, default: .system)
        hapticsEnabled = defaults.object(forKey: SettingsKeys.haptics) as? Bool ?? true
        swapCleanDirections = defaults.bool(forKey: SettingsKeys.swapClean)
        showActionButtons = defaults.object(forKey: SettingsKeys.showButtons) as? Bool ?? true
        order = Self.value(defaults, SettingsKeys.order, default: .newestFirst)
        cleanLayout = Self.value(defaults, SettingsKeys.cleanLayout, default: .single)
        skipPhotosInAlbums = defaults.object(forKey: SettingsKeys.skipInAlbums) as? Bool ?? true
        if let data = defaults.data(forKey: SettingsKeys.sortTargets),
           let saved = try? JSONDecoder().decode([String: SortTarget].self, from: data) {
            sortTargets = saved
        } else {
            sortTargets = [:]
        }
        Haptics.isEnabled = hapticsEnabled
    }

    func sortTarget(for direction: SwipeDirection) -> SortTarget? {
        sortTargets[direction.rawValue]
    }

    func setSortTarget(_ target: SortTarget?, for direction: SwipeDirection) {
        sortTargets[direction.rawValue] = target
    }

    /// Album titles from version 1.2, used once to fill in the new direction settings.
    var legacyGroupNames: [String] {
        defaults.stringArray(forKey: SettingsKeys.legacyGroupNames) ?? []
    }

    func clearLegacyGroupNames() {
        defaults.removeObject(forKey: SettingsKeys.legacyGroupNames)
    }

    func resetAppearance() {
        theme = .system
        textSize = .system
    }

    private func saveSortTargets() {
        if let data = try? JSONEncoder().encode(sortTargets) {
            defaults.set(data, forKey: SettingsKeys.sortTargets)
        }
    }

    private static func value<T: RawRepresentable>(_ defaults: UserDefaults, _ key: String, default fallback: T) -> T where T.RawValue == String {
        defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? fallback
    }
}
