//
//  SortSession.swift
//  PhotoSwipe2
//
//  One run of Sort into Albums. Each swipe adds the photo to its album right
//  away, so nothing is lost if the app closes, and Undo takes it back out.
//

import Photos

@MainActor
@Observable
final class SortSession {
    enum Phase: Equatable { case loading, ready, empty }

    enum Outcome: Equatable {
        case added(SortTarget)
        case skipped
    }

    let scope: ReviewScope
    let includeReviewed: Bool
    private(set) var phase: Phase = .loading
    private(set) var queue = ReviewQueue<PHAsset, Outcome>()
    /// Album names for the current photo, so you can see where it already is.
    private(set) var currentAlbumTitles: [String] = []
    var errorMessage: String?

    init(scope: ReviewScope, includeReviewed: Bool) {
        self.scope = scope
        self.includeReviewed = includeReviewed
    }

    var current: PHAsset? { queue.current }
    var next: PHAsset? { queue.upcoming(1).first }

    var addedCount: Int {
        queue.history.filter { if case .added = $0.outcome { true } else { false } }.count
    }

    func load(reviews: ReviewStore, order: ReviewOrder, skipPhotosInAlbums: Bool) async {
        phase = .loading
        let scope = scope
        let reviewed = includeReviewed ? Set<String>() : reviews.reviewedIDs(for: .sort)
        let assets = await Task.detached(priority: .userInitiated) {
            let inAlbums = skipPhotosInAlbums ? PhotoKit.idsInUserAlbums() : []
            return PhotoKit.assets(for: scope, order: order).filter {
                !reviewed.contains($0.localIdentifier) && !inAlbums.contains($0.localIdentifier)
            }
        }.value
        queue = ReviewQueue(assets)
        phase = assets.isEmpty ? .empty : .ready
        refreshCurrent()
    }

    func sort(into target: SortTarget, reviews: ReviewStore) {
        guard let asset = queue.current else { return }
        reviews.record(asset.localIdentifier, .sorted, in: .sort, albumID: target.albumID)
        queue.advance(with: .added(target))
        refreshCurrent()
        Task { [weak self] in
            do {
                try await PhotoKit.add([asset], toAlbumID: target.albumID)
            } catch {
                self?.errorMessage = "Couldn't add the photo to \(target.title). \(error.localizedDescription)"
                self?.undoIfLast(asset, reviews: reviews)
            }
        }
    }

    func skip() {
        queue.advance(with: .skipped)
        refreshCurrent()
    }

    func undo(reviews: ReviewStore) {
        guard let (asset, outcome) = queue.undo() else { return }
        if case .added(let target) = outcome {
            reviews.undo(asset.localIdentifier, in: .sort)
            Task { try? await PhotoKit.remove([asset], fromAlbumID: target.albumID) }
        }
        refreshCurrent()
    }

    /// Rolls back a swipe whose album add failed, if it's still the last one.
    private func undoIfLast(_ asset: PHAsset, reviews: ReviewStore) {
        guard let last = queue.history.last, queue.items[last.index].localIdentifier == asset.localIdentifier else { return }
        queue.undo()
        reviews.undo(asset.localIdentifier, in: .sort)
        refreshCurrent()
    }

    private func refreshCurrent() {
        AssetImages.preload(Array(queue.upcoming(3)))
        guard let asset = queue.current else {
            currentAlbumTitles = []
            return
        }
        let id = asset.localIdentifier
        Task { [weak self] in
            let titles = await Task.detached(priority: .utility) { PhotoKit.albumTitles(containing: asset) }.value
            guard let self, self.queue.current?.localIdentifier == id else { return }
            self.currentAlbumTitles = titles
        }
    }
}
