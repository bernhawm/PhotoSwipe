//
//  AppInfo.swift
//  PhotoSwipe2
//

import Foundation

enum AppInfo {
    /// The name under the icon (Display Name in the target's General tab).
    static var name: String {
        let info = Bundle.main.infoDictionary
        return (info?["CFBundleDisplayName"] as? String)
            ?? (info?["CFBundleName"] as? String)
            ?? "PhoFlow"
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    /// App Store Connect needs a support contact and a privacy policy URL.
    /// Empty values are hidden in the app.
    static let supportEmail = "wadembernhardt@gmail.com"
    static let privacyPolicyURL = ""
}

/// Lets UI tests start from a clean slate without touching real data or the photo library.
struct LaunchConfiguration {
    static let uiTestingArgument = "-uiTesting"

    let isUITesting: Bool
    let defaults: UserDefaults
    let directory: URL

    static var current: LaunchConfiguration {
        guard ProcessInfo.processInfo.arguments.contains(uiTestingArgument) else {
            return LaunchConfiguration(isUITesting: false, defaults: .standard, directory: ReviewStore.defaultDirectory)
        }
        let suite = "PhoFlowUITests"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("PhoFlowUITests-\(UUID().uuidString)", isDirectory: true)
        return LaunchConfiguration(isUITesting: true, defaults: defaults, directory: directory)
    }
}
