//
//  RootView.swift
//  PhotoSwipe2
//

import SwiftUI

enum Route: Hashable {
    case setup(ReviewMode)
    case clean(ReviewScope, includeReviewed: Bool)
    case sort(ReviewScope, includeReviewed: Bool)
    case pendingDeletion
    case folder(id: String?, title: String)
    case album(id: String, title: String)
    case similar
    case settings
}

struct RootView: View {
    @State private var path: [Route] = []

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(path: $path)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .setup(let mode):
                        ReviewSetupView(mode: mode)
                    case .clean(let scope, let includeReviewed):
                        CleanSwipeView(scope: scope, includeReviewed: includeReviewed)
                    case .sort(let scope, let includeReviewed):
                        SortSwipeView(scope: scope, includeReviewed: includeReviewed)
                    case .pendingDeletion:
                        PendingDeletionView()
                    case .folder(let id, let title):
                        AlbumsView(folderID: id, title: title)
                    case .album(let id, let title):
                        AlbumDetailView(albumID: id, title: title)
                    case .similar:
                        SimilarPhotosView()
                    case .settings:
                        SettingsView()
                    }
                }
        }
    }
}
