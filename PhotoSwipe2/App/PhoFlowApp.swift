//
//  PhoFlowApp.swift
//  PhotoSwipe2
//

import SwiftUI

@main
struct PhoFlowApp: App {
    @State private var settings: SettingsStore
    @State private var reviews: ReviewStore
    @State private var library: PhotoLibrary

    @Environment(\.scenePhase) private var scenePhase

    init() {
        let config = LaunchConfiguration.current
        _settings = State(initialValue: SettingsStore(defaults: config.defaults))
        _reviews = State(initialValue: ReviewStore(directory: config.directory, legacyDefaults: config.defaults))
        _library = State(initialValue: PhotoLibrary(isEnabled: !config.isUITesting))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(reviews)
                .environment(library)
                .preferredColorScheme(settings.theme.colorScheme)
                .dynamicTypeSize(settings.textSize.range)
        }
        .onChange(of: scenePhase) { _, phase in
            // Make sure every swipe is on disk before iOS can suspend the app.
            if phase != .active { reviews.flush() }
            if phase == .active { library.refreshStatus() }
        }
    }
}
