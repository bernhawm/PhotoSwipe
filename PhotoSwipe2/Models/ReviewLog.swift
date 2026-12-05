//
//  ReviewLog.swift
//  PhotoSwipe2
//
//  The record of which photos have already been swiped, so they aren't shown again.
//  Pure value type: ReviewStore saves it to disk.
//

import Foundation

enum ReviewMode: String, Codable, Hashable, Sendable {
    /// Keep / delete / favorite.
    case clean
    /// Sort into albums.
    case sort
}

enum ReviewDecision: String, Codable, Sendable {
    case kept
    case favorited
    /// Swiped to delete, waiting for the person to confirm.
    case pendingDelete
    /// Deleted from the library.
    case deleted
    /// Added to an album in Sort mode.
    case sorted
}

struct ReviewRecord: Codable, Equatable, Sendable {
    var decision: ReviewDecision
    var date: Date
    var albumID: String?
}

struct ReviewStats: Codable, Equatable, Sendable {
    var reviewed = 0
    var deleted = 0
    var bytesFreed: Int64 = 0
    var sorted = 0
}

struct ReviewLog: Codable, Equatable, Sendable {
    var version = 1
    var clean: [String: ReviewRecord] = [:]
    var sort: [String: ReviewRecord] = [:]
    /// Photos swiped to delete, oldest first. Saved so nothing is lost if the app closes.
    var pendingDeletion: [String] = []
    var stats = ReviewStats()

    func records(for mode: ReviewMode) -> [String: ReviewRecord] {
        mode == .clean ? clean : sort
    }

    func reviewedIDs(for mode: ReviewMode) -> Set<String> {
        Set(records(for: mode).keys)
    }

    func isReviewed(_ id: String, in mode: ReviewMode) -> Bool {
        records(for: mode)[id] != nil
    }

    mutating func record(_ id: String, _ decision: ReviewDecision, in mode: ReviewMode, albumID: String? = nil, date: Date = Date()) {
        let entry = ReviewRecord(decision: decision, date: date, albumID: albumID)
        switch mode {
        case .clean:
            let isNew = clean[id] == nil
            clean[id] = entry
            if isNew { stats.reviewed += 1 }
            if decision == .pendingDelete {
                if !pendingDeletion.contains(id) { pendingDeletion.append(id) }
            } else {
                pendingDeletion.removeAll { $0 == id }
            }
        case .sort:
            if sort[id] == nil { stats.sorted += 1 }
            sort[id] = entry
        }
    }

    /// Forgets a decision, as if the photo was never swiped.
    mutating func undo(_ id: String, in mode: ReviewMode) {
        switch mode {
        case .clean:
            if clean.removeValue(forKey: id) != nil { stats.reviewed = max(0, stats.reviewed - 1) }
            pendingDeletion.removeAll { $0 == id }
        case .sort:
            if sort.removeValue(forKey: id) != nil { stats.sorted = max(0, stats.sorted - 1) }
        }
    }

    /// Takes photos out of the delete list and marks them kept.
    mutating func keepInstead(_ ids: some Sequence<String>, date: Date = Date()) {
        for id in ids {
            pendingDeletion.removeAll { $0 == id }
            clean[id] = ReviewRecord(decision: .kept, date: date)
        }
    }

    /// Records photos that were deleted from the library.
    mutating func confirmDeleted(_ ids: some Sequence<String>, bytes: Int64, date: Date = Date()) {
        var count = 0
        for id in ids {
            if clean[id] == nil { stats.reviewed += 1 }
            clean[id] = ReviewRecord(decision: .deleted, date: date)
            pendingDeletion.removeAll { $0 == id }
            count += 1
        }
        stats.deleted += count
        stats.bytesFreed += max(0, bytes)
    }

    /// Forgets every decision for a mode, so all photos show up again. Lifetime stats are kept.
    mutating func reset(_ mode: ReviewMode) {
        switch mode {
        case .clean:
            clean.removeAll()
            pendingDeletion.removeAll()
        case .sort:
            sort.removeAll()
        }
    }

    mutating func resetStats() {
        stats = ReviewStats()
    }

    /// Drops photos that no longer exist in the library (deleted in the Photos app, for example),
    /// so the file doesn't grow forever. Records of photos deleted here are kept for the stats.
    mutating func prune(keeping existing: Set<String>) {
        clean = clean.filter { existing.contains($0.key) || $0.value.decision == .deleted }
        sort = sort.filter { existing.contains($0.key) }
        pendingDeletion.removeAll { !existing.contains($0) }
    }
}
