//
//  ReviewStore.swift
//  PhotoSwipe2
//
//  Remembers every swipe in a JSON file in Application Support. Each swipe is
//  recorded the moment it happens and written to disk shortly after (and right
//  away when the app goes to the background), so leaving a session any way at
//  all, even force-quitting, keeps your progress.
//

import Foundation

@MainActor
@Observable
final class ReviewStore {
    private(set) var log: ReviewLog

    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    nonisolated static var defaultDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("PhoFlow", isDirectory: true)
    }

    /// - Parameters:
    ///   - directory: Where to keep the file. Pass nil to keep everything in memory (previews).
    ///   - legacyDefaults: Where version 1.2 kept its lists of kept and deleted photo IDs.
    init(directory: URL?, legacyDefaults: UserDefaults? = nil) {
        fileURL = directory?.appendingPathComponent("review-log.json")
        log = fileURL.flatMap(Self.load) ?? ReviewLog()
        if let legacyDefaults { migrateLegacy(from: legacyDefaults) }
    }

    // MARK: Reading

    var stats: ReviewStats { log.stats }
    var pendingDeletion: [String] { log.pendingDeletion }

    func reviewedIDs(for mode: ReviewMode) -> Set<String> { log.reviewedIDs(for: mode) }

    func isReviewed(_ id: String, in mode: ReviewMode) -> Bool { log.isReviewed(id, in: mode) }

    // MARK: Writing

    func record(_ id: String, _ decision: ReviewDecision, in mode: ReviewMode, albumID: String? = nil) {
        log.record(id, decision, in: mode, albumID: albumID)
        scheduleSave()
    }

    func undo(_ id: String, in mode: ReviewMode) {
        log.undo(id, in: mode)
        scheduleSave()
    }

    func keepInstead(_ ids: [String]) {
        log.keepInstead(ids)
        scheduleSave()
    }

    func confirmDeleted(_ ids: [String], bytes: Int64) {
        log.confirmDeleted(ids, bytes: bytes)
        flush()
    }

    func reset(_ mode: ReviewMode) {
        log.reset(mode)
        flush()
    }

    func resetStats() {
        log.resetStats()
        flush()
    }

    func prune(keeping existing: Set<String>) {
        let before = log
        log.prune(keeping: existing)
        if log != before { scheduleSave() }
    }

    // MARK: Saving

    /// Writes soon, so a fast run of swipes becomes one write.
    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.flush()
        }
    }

    /// Writes now.
    func flush() {
        saveTask?.cancel()
        saveTask = nil
        guard let fileURL else { return }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(log)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            assertionFailure("Couldn't save review log: \(error)")
        }
    }

    private static func load(_ url: URL) -> ReviewLog? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ReviewLog.self, from: data)
    }

    // MARK: Version 1.2 data

    static let legacyKeptKey = "keptPhotoIDs"
    static let legacyDeletedKey = "deletedPhotoIDs"
    static let legacyIndexKey = "lastSwipeIndex"

    /// Version 1.2 saved kept and deleted IDs in UserDefaults. Bring them over once.
    private func migrateLegacy(from defaults: UserDefaults) {
        let kept = defaults.stringArray(forKey: Self.legacyKeptKey) ?? []
        let deleted = defaults.stringArray(forKey: Self.legacyDeletedKey) ?? []
        guard !kept.isEmpty || !deleted.isEmpty else { return }
        for id in kept where !log.isReviewed(id, in: .clean) {
            log.record(id, .kept, in: .clean)
        }
        // Those were deleted from the library already, so they only count as reviewed.
        for id in deleted where !log.isReviewed(id, in: .clean) {
            log.record(id, .deleted, in: .clean)
        }
        defaults.removeObject(forKey: Self.legacyKeptKey)
        defaults.removeObject(forKey: Self.legacyDeletedKey)
        defaults.removeObject(forKey: Self.legacyIndexKey)
        flush()
    }
}
