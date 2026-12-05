//
//  SimilarityGrouper.swift
//  PhotoSwipe2
//
//  Groups look-alike photos (bursts, retakes, duplicates). Pure logic: the
//  "do these look alike" test is passed in, so it can be tested without Vision.
//

import Foundation

enum SimilarityGrouper {
    /// Splits items (already sorted by date) into runs where each item was taken
    /// within `window` seconds of the one before it. Runs of one are dropped.
    static func timeClusters<Item>(_ items: [Item], date: (Item) -> Date?, window: TimeInterval) -> [[Item]] {
        var clusters: [[Item]] = []
        var current: [Item] = []
        var lastDate: Date?
        for item in items {
            let itemDate = date(item)
            if let itemDate, let lastDate, abs(itemDate.timeIntervalSince(lastDate)) <= window {
                current.append(item)
            } else {
                if current.count > 1 { clusters.append(current) }
                current = [item]
            }
            lastDate = itemDate
        }
        if current.count > 1 { clusters.append(current) }
        return clusters
    }

    /// Splits a run into groups where each item looks like the one before it. Groups of one are dropped.
    static func split<Item>(_ cluster: [Item], isSimilar: (Item, Item) -> Bool) -> [[Item]] {
        var groups: [[Item]] = []
        var current: [Item] = []
        for item in cluster {
            if let previous = current.last, isSimilar(previous, item) {
                current.append(item)
            } else {
                if current.count > 1 { groups.append(current) }
                current = [item]
            }
        }
        if current.count > 1 { groups.append(current) }
        return groups
    }

    struct Candidate: Equatable {
        var isFavorite: Bool
        var pixelCount: Int
    }

    /// Which photo in a group to keep by default: a favorite first, then the
    /// highest resolution, then the earliest.
    static func suggestedKeeper(_ candidates: [Candidate]) -> Int {
        guard !candidates.isEmpty else { return 0 }
        var best = 0
        for index in candidates.indices.dropFirst() {
            let a = candidates[index]
            let b = candidates[best]
            if (a.isFavorite && !b.isFavorite) || (a.isFavorite == b.isFavorite && a.pixelCount > b.pixelCount) {
                best = index
            }
        }
        return best
    }
}
