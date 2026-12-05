//
//  SimilarScanner.swift
//  PhotoSwipe2
//
//  Finds groups of look-alike photos (bursts, retakes, duplicates) using
//  Apple's on-device Vision framework. Nothing leaves the phone.
//

import Photos
import Vision

struct SimilarGroup: Identifiable {
    let id = UUID()
    let assets: [PHAsset]
    /// Photos marked to delete. Everything else in the group is kept.
    var toDelete: Set<String>
}

enum ScanRange: String, CaseIterable, Identifiable {
    case recent500, recent2000, everything

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recent500: "Last 500 Photos"
        case .recent2000: "Last 2,000 Photos"
        case .everything: "All Photos"
        }
    }

    var limit: Int? {
        switch self {
        case .recent500: 500
        case .recent2000: 2000
        case .everything: nil
        }
    }
}

@MainActor
@Observable
final class SimilarScanner {
    enum Phase: Equatable {
        case idle
        case scanning(progress: Double)
        case done
    }

    /// Photos taken more than this many seconds apart are never grouped.
    static let timeWindow: TimeInterval = 90
    /// Vision feature-print distance below which two photos count as look-alikes.
    static let distanceThreshold: Float = 0.5

    private(set) var phase: Phase = .idle
    var groups: [SimilarGroup] = []
    @ObservationIgnored private var task: Task<Void, Never>?

    var selectedCount: Int { groups.reduce(0) { $0 + $1.toDelete.count } }

    var selectedAssets: [PHAsset] {
        groups.flatMap { group in group.assets.filter { group.toDelete.contains($0.localIdentifier) } }
    }

    func scan(range: ScanRange) {
        task?.cancel()
        groups = []
        phase = .scanning(progress: 0)
        task = Task { [weak self] in
            let assets = await Task.detached(priority: .userInitiated) {
                var all = PhotoKit.assets(for: .photos, order: .newestFirst)
                    .filter { !$0.mediaSubtypes.contains(.photoScreenshot) }
                if let limit = range.limit { all = Array(all.prefix(limit)) }
                // Oldest first so each photo is compared with the one taken just before it.
                return Array(all.reversed())
            }.value
            let clusters = SimilarityGrouper.timeClusters(assets, date: \.creationDate, window: Self.timeWindow)
            let total = max(1, clusters.count)
            var found: [SimilarGroup] = []
            for (index, cluster) in clusters.enumerated() {
                if Task.isCancelled { return }
                let prints = await Self.featurePrints(for: cluster)
                let groups = SimilarityGrouper.split(Array(cluster.indices)) { a, b in
                    guard let pa = prints[a], let pb = prints[b] else { return false }
                    var distance: Float = 0
                    guard (try? pa.computeDistance(&distance, to: pb)) != nil else { return false }
                    return distance < Self.distanceThreshold
                }
                for indices in groups {
                    found.append(Self.makeGroup(indices.map { cluster[$0] }))
                }
                self?.phase = .scanning(progress: Double(index + 1) / Double(total))
            }
            self?.groups = found
            self?.phase = .done
        }
    }

    func cancel() {
        task?.cancel()
        phase = groups.isEmpty ? .idle : .done
    }

    func toggle(_ asset: PHAsset, in groupID: SimilarGroup.ID) {
        guard let index = groups.firstIndex(where: { $0.id == groupID }) else { return }
        let id = asset.localIdentifier
        if groups[index].toDelete.contains(id) {
            groups[index].toDelete.remove(id)
        } else if groups[index].toDelete.count < groups[index].assets.count - 1 {
            // Always leave at least one photo in a group.
            groups[index].toDelete.insert(id)
        }
    }

    /// Drops photos that were just deleted, and groups that have nothing left to choose.
    func removeDeleted(_ ids: Set<String>) {
        groups = groups.compactMap { group in
            let remaining = group.assets.filter { !ids.contains($0.localIdentifier) }
            guard remaining.count > 1 else { return nil }
            return SimilarGroup(assets: remaining, toDelete: [])
        }
    }

    private static func makeGroup(_ assets: [PHAsset]) -> SimilarGroup {
        let keeper = SimilarityGrouper.suggestedKeeper(assets.map {
            .init(isFavorite: $0.isFavorite, pixelCount: $0.pixelWidth * $0.pixelHeight)
        })
        let toDelete = assets.enumerated().filter { $0.offset != keeper }.map(\.element.localIdentifier)
        return SimilarGroup(assets: assets, toDelete: Set(toDelete))
    }

    private static func featurePrints(for assets: [PHAsset]) async -> [Int: VNFeaturePrintObservation] {
        var prints: [Int: VNFeaturePrintObservation] = [:]
        for (index, asset) in assets.enumerated() {
            guard let image = await AssetImages.image(for: asset, size: CGSize(width: 320, height: 320), contentMode: .aspectFit),
                  let cgImage = image.cgImage else { continue }
            let observation = await Task.detached(priority: .userInitiated) { () -> VNFeaturePrintObservation? in
                let request = VNGenerateImageFeaturePrintRequest()
                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                try? handler.perform([request])
                return request.results?.first
            }.value
            prints[index] = observation
        }
        return prints
    }
}
