//
//  CleanSession.swift
//  PhotoSwipe2
//
//  One run of Clean Up: swipe to keep, delete, favorite or skip.
//

import Photos

@MainActor
@Observable
final class CleanSession {
    enum Phase: Equatable { case loading, ready, empty }

    let scope: ReviewScope
    let includeReviewed: Bool
    private(set) var phase: Phase = .loading
    private(set) var queue = ReviewQueue<PHAsset, CleanAction>()
    var errorMessage: String?

    init(scope: ReviewScope, includeReviewed: Bool) {
        self.scope = scope
        self.includeReviewed = includeReviewed
    }

    var current: PHAsset? { queue.current }
    var next: PHAsset? { queue.upcoming(1).first }

    func count(of action: CleanAction) -> Int {
        queue.history.filter { $0.outcome == action }.count
    }

    func load(reviews: ReviewStore, order: ReviewOrder) async {
        phase = .loading
        let scope = scope
        let skip = includeReviewed ? Set<String>() : reviews.reviewedIDs(for: .clean)
        let assets = await Task.detached(priority: .userInitiated) {
            PhotoKit.assets(for: scope, order: order).filter { !skip.contains($0.localIdentifier) }
        }.value
        queue = ReviewQueue(assets)
        phase = assets.isEmpty ? .empty : .ready
        preloadUpcoming()
    }

    func apply(_ action: CleanAction, reviews: ReviewStore) {
        guard let asset = queue.current else { return }
        let id = asset.localIdentifier
        switch action {
        case .keep:
            reviews.record(id, .kept, in: .clean)
        case .delete:
            reviews.record(id, .pendingDelete, in: .clean)
        case .favorite:
            reviews.record(id, .favorited, in: .clean)
            if !asset.isFavorite {
                Task { [weak self] in
                    do { try await PhotoKit.setFavorite(asset, true) } catch { self?.errorMessage = error.localizedDescription }
                }
            }
        case .skip:
            break
        }
        queue.advance(with: action)
        preloadUpcoming()
    }

    func undo(reviews: ReviewStore) {
        guard let (asset, action) = queue.undo() else { return }
        if action != .skip {
            reviews.undo(asset.localIdentifier, in: .clean)
        }
        // `asset` is the snapshot from before the swipe, so it tells us whether it was a favorite already.
        if action == .favorite && !asset.isFavorite {
            Task { try? await PhotoKit.setFavorite(asset, false) }
        }
    }

    private func preloadUpcoming() {
        AssetImages.preload(Array(queue.upcoming(3)))
    }
}
