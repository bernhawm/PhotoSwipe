//
//  AssetImages.swift
//  PhotoSwipe2
//
//  Loads pictures for photos, with one shared cache.
//

import AVFoundation
import Photos
import UIKit

enum AssetImages {
    static let manager = PHCachingImageManager()

    /// Card-sized images, in pixels.
    static let cardSize = CGSize(width: 1400, height: 1400)
    static let thumbnailSize = CGSize(width: 300, height: 300)

    /// Loads one image. Downloads from iCloud if the original isn't on the phone.
    static func image(
        for asset: PHAsset,
        size: CGSize,
        contentMode: PHImageContentMode = .aspectFill
    ) async -> UIImage? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        let once = ResumeOnce()
        return await withCheckedContinuation { continuation in
            manager.requestImage(for: asset, targetSize: size, contentMode: contentMode, options: options) { image, _ in
                if once.claim() { continuation.resume(returning: image) }
            }
        }
    }

    /// Starts loading images for photos that are about to be shown.
    static func preload(_ assets: [PHAsset], size: CGSize = cardSize) {
        guard !assets.isEmpty else { return }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        manager.startCachingImages(for: assets, targetSize: size, contentMode: .aspectFit, options: options)
    }

    static func stopPreloading() {
        manager.stopCachingImagesForAllAssets()
    }

    static func playerItem(for asset: PHAsset) async -> AVPlayerItem? {
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .automatic
        let once = ResumeOnce()
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { item, _ in
                if once.claim() { continuation.resume(returning: item) }
            }
        }
    }
}

extension AssetImages {
    /// Loads the moving part of a Live Photo. Downloads from iCloud if needed.
    static func livePhoto(for asset: PHAsset, size: CGSize = cardSize) async -> PHLivePhoto? {
        let options = PHLivePhotoRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        let once = ResumeOnce()
        return await withCheckedContinuation { continuation in
            manager.requestLivePhoto(for: asset, targetSize: size, contentMode: .aspectFit, options: options) { livePhoto, info in
                // PhotoKit may first hand back a low-quality version; wait for the final one.
                if (info?[PHImageResultIsDegradedKey] as? Bool) == true { return }
                if once.claim() { continuation.resume(returning: livePhoto) }
            }
        }
    }
}

/// Makes sure a continuation is resumed only once, even if PhotoKit calls back twice.
private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false

    func claim() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if done { return false }
        done = true
        return true
    }
}

enum AssetText {
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    static func date(_ asset: PHAsset) -> String? {
        asset.creationDate.map { dateFormatter.string(from: $0) }
    }

    /// Just the day, for small cards: "Jun 3, 2025".
    static func shortDate(_ asset: PHAsset) -> String? {
        asset.creationDate?.formatted(date: .abbreviated, time: .omitted)
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func kind(_ asset: PHAsset) -> String {
        if asset.mediaType == .video { return "Video" }
        if asset.mediaSubtypes.contains(.photoScreenshot) { return "Screenshot" }
        if asset.mediaSubtypes.contains(.photoLive) { return "Live Photo" }
        return "Photo"
    }

    /// What VoiceOver reads for a photo: "Photo, June 3, 2025 at 4:12 PM, favorite".
    static func accessibilityLabel(_ asset: PHAsset) -> String {
        var parts = [kind(asset)]
        if asset.mediaType == .video { parts.append(duration(asset.duration)) }
        if let date = date(asset) { parts.append(date) }
        if asset.isFavorite { parts.append("favorite") }
        return parts.joined(separator: ", ")
    }
}
