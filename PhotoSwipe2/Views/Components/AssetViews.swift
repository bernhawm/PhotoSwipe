//
//  AssetViews.swift
//  PhotoSwipe2
//
//  Thumbnails, the full-size preview and the video player.
//

import AVKit
import Photos
import PhotosUI
import SwiftUI

/// A square thumbnail that fills its frame.
struct AssetThumbnail: View {
    let asset: PHAsset
    var showsBadges = true

    @State private var image: UIImage?

    var body: some View {
        Color(.secondarySystemFill)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if showsBadges && asset.mediaType == .video {
                    Text(AssetText.duration(asset.duration))
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(.black.opacity(0.55), in: Capsule())
                        .padding(4)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if showsBadges && asset.isFavorite {
                    Image(systemName: "heart.fill")
                        .font(.caption)
                        .foregroundStyle(.white)
                        .shadow(radius: 2)
                        .padding(5)
                }
            }
            .clipped()
            .task(id: asset.localIdentifier) {
                image = await AssetImages.image(for: asset, size: AssetImages.thumbnailSize)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AssetText.accessibilityLabel(asset))
            .accessibilityAddTraits(.isImage)
    }
}

/// A photo shown whole (letterboxed), for cards and previews.
struct AssetFullImage: View {
    let asset: PHAsset

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                ProgressView()
                    .accessibilityLabel("Loading photo")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: asset.localIdentifier) {
            image = await AssetImages.image(for: asset, size: AssetImages.cardSize, contentMode: .aspectFit)
        }
    }
}

/// Plays a Live Photo once, with sound, then calls `onFinished`.
/// Shows the still photo while the Live Photo loads.
struct LivePhotoPlayer: View {
    let asset: PHAsset
    let onFinished: () -> Void

    @State private var livePhoto: PHLivePhoto?

    var body: some View {
        ZStack {
            AssetFullImage(asset: asset)
            if let livePhoto {
                LivePhotoRepresentable(livePhoto: livePhoto, onFinished: onFinished)
            }
        }
        .task(id: asset.localIdentifier) {
            livePhoto = await AssetImages.livePhoto(for: asset)
            if livePhoto == nil { onFinished() }
        }
        .accessibilityLabel("Playing Live Photo")
    }
}

private struct LivePhotoRepresentable: UIViewRepresentable {
    let livePhoto: PHLivePhoto
    let onFinished: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinished: onFinished) }

    func makeUIView(context: Context) -> PHLivePhotoView {
        let view = PHLivePhotoView()
        view.contentMode = .scaleAspectFit
        view.isMuted = false
        view.delegate = context.coordinator
        view.livePhoto = livePhoto
        view.startPlayback(with: .full)
        return view
    }

    func updateUIView(_ view: PHLivePhotoView, context: Context) {
        context.coordinator.onFinished = onFinished
    }

    static func dismantleUIView(_ view: PHLivePhotoView, coordinator: Coordinator) {
        view.stopPlayback()
    }

    final class Coordinator: NSObject, PHLivePhotoViewDelegate {
        var onFinished: () -> Void

        init(onFinished: @escaping () -> Void) {
            self.onFinished = onFinished
        }

        func livePhotoView(_ livePhotoView: PHLivePhotoView, didEndPlaybackWith playbackStyle: PHLivePhotoViewPlaybackStyle) {
            onFinished()
        }
    }
}

/// The LIVE badge, as a button that plays the Live Photo.
struct LiveBadgeButton: View {
    let isPlaying: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("LIVE", systemImage: isPlaying ? "livephoto.play" : "livephoto")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.black.opacity(isPlaying ? 0.8 : 0.55), in: Capsule())
                // A bigger hit area than the badge itself, so it's easy to tap.
                .padding(8)
                .contentShape(Rectangle())
                .padding(-8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Play Live Photo")
        .accessibilityIdentifier("playLiveButton")
    }
}

/// Plays a video from the library.
struct VideoPlayerSheet: View {
    let asset: PHAsset

    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if let player {
                    VideoPlayer(player: player)
                        .onAppear { player.play() }
                } else {
                    ProgressView().tint(.white)
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task {
            if let item = await AssetImages.playerItem(for: asset) {
                player = AVPlayer(playerItem: item)
            }
        }
        .onDisappear { player?.pause() }
    }
}

/// Full-screen look at one photo, with pinch to zoom.
struct AssetPreviewSheet: View {
    let asset: PHAsset

    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var showVideo = false
    @State private var playingLive = false

    var body: some View {
        NavigationStack {
            Group {
                if playingLive {
                    LivePhotoPlayer(asset: asset) { playingLive = false }
                } else {
                    AssetFullImage(asset: asset)
                }
            }
                .scaleEffect(scale)
                .gesture(
                    MagnifyGesture()
                        .onChanged { scale = max(1, min(5, $0.magnification)) }
                        .onEnded { _ in withAnimation(.spring) { scale = 1 } }
                )
                .overlay {
                    if asset.mediaType == .video {
                        PlayButton { showVideo = true }
                    }
                }
                .overlay(alignment: .topLeading) {
                    if asset.mediaSubtypes.contains(.photoLive) {
                        LiveBadgeButton(isPlaying: playingLive) { playingLive = true }
                            .padding()
                    }
                }
                .navigationTitle(AssetText.date(asset) ?? AssetText.kind(asset))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(AssetText.accessibilityLabel(asset))
        }
        .fullScreenCover(isPresented: $showVideo) { VideoPlayerSheet(asset: asset) }
    }
}

struct PlayButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "play.fill")
                .font(.title)
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(.black.opacity(0.5), in: Circle())
        }
        .accessibilityLabel("Play video")
        .accessibilityIdentifier("playVideoButton")
    }
}
