//
//  SwipeCard.swift
//  PhotoSwipe2
//
//  The draggable photo card used by Clean Up and Sort.
//

import Photos
import SwiftUI

/// What swiping a direction does, shown on the card while dragging.
struct SwipeLabel: Equatable {
    let title: String
    let systemImage: String
    let color: Color
}

struct SwipeCard: View {
    let asset: PHAsset
    /// Directions without a label can't be swiped.
    let labels: [SwipeDirection: SwipeLabel]
    /// Set by the on-screen buttons to play the same fly-away animation as a swipe.
    @Binding var pendingSwipe: SwipeDirection?
    let onSwipe: (SwipeDirection) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @State private var offset: CGSize = .zero
    @State private var isLeaving = false
    @State private var showVideo = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
                AssetFullImage(asset: asset)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(6)
                if asset.mediaType == .video {
                    PlayButton { showVideo = true }
                }
                badges
                stamp
            }
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            .offset(offset)
            .rotationEffect(reduceMotion ? .zero : .degrees(Double(offset.width / 22)), anchor: .bottom)
            .gesture(dragGesture(size: geometry.size))
            .onChange(of: pendingSwipe) { _, direction in
                guard let direction else { return }
                pendingSwipe = nil
                commit(direction, size: geometry.size)
            }
        }
        .fullScreenCover(isPresented: $showVideo) { VideoPlayerSheet(asset: asset) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AssetText.accessibilityLabel(asset))
        .accessibilityHint(accessibilityHint)
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("swipeCard")
        .accessibilityActions {
            ForEach(SwipeDirection.allCases) { direction in
                if let label = labels[direction] {
                    Button(label.title) { onSwipe(direction) }
                }
            }
            if asset.mediaType == .video {
                Button("Play video") { showVideo = true }
            }
        }
    }

    private var accessibilityHint: String {
        let names = SwipeDirection.allCases.compactMap { labels[$0]?.title }
        return "Swipe up or down with one finger to choose an action: " + names.joined(separator: ", ")
    }

    // MARK: Overlays

    private var badges: some View {
        VStack {
            HStack(spacing: 6) {
                if asset.mediaSubtypes.contains(.photoLive) {
                    badge("LIVE", systemImage: "livephoto")
                }
                if asset.isFavorite {
                    badge("Favorite", systemImage: "heart.fill")
                }
                Spacer()
                if asset.mediaType == .video {
                    badge(AssetText.duration(asset.duration), systemImage: "video.fill")
                }
            }
            Spacer()
        }
        .padding(16)
        .accessibilityHidden(true)
    }

    private func badge(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.black.opacity(0.55), in: Capsule())
    }

    /// The big "DELETE" / "KEEP" label that fades in as you drag.
    @ViewBuilder
    private var stamp: some View {
        if let (direction, amount) = SwipeDirection.progress(translation: offset),
           let label = labels[direction] {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(label.color.opacity(0.25 * amount))
                Label(label.title.uppercased(), systemImage: label.systemImage)
                    .font(.title.weight(.heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(label.color, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay {
                        if differentiateWithoutColor {
                            RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white, lineWidth: 3)
                        }
                    }
                    .scaleEffect(reduceMotion ? 1 : 0.8 + 0.2 * amount)
                    .opacity(amount)
            }
            .allowsHitTesting(false)
        }
    }

    // MARK: Gestures

    private func dragGesture(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                guard !isLeaving else { return }
                offset = value.translation
            }
            .onEnded { value in
                guard !isLeaving else { return }
                if let direction = SwipeDirection.resolve(translation: value.translation, predictedEnd: value.predictedEndTranslation),
                   labels[direction] != nil {
                    commit(direction, size: size)
                } else {
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.35, dampingFraction: 0.7)) {
                        offset = .zero
                    }
                }
            }
    }

    private func commit(_ direction: SwipeDirection, size: CGSize) {
        guard !isLeaving, labels[direction] != nil else { return }
        Haptics.swipe()
        if reduceMotion {
            onSwipe(direction)
            return
        }
        isLeaving = true
        withAnimation(.easeIn(duration: 0.22)) {
            offset = direction.offscreenOffset(for: size)
        } completion: {
            onSwipe(direction)
        }
    }
}

/// A round button with a caption, used under the card.
struct ActionButton: View {
    let title: String
    let systemImage: String
    let color: Color
    var isProminent = false
    let action: () -> Void

    @ScaledMetric(relativeTo: .title3) private var size: CGFloat = 56

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: size * (isProminent ? 0.42 : 0.36), weight: .bold))
                    .foregroundStyle(isProminent ? .white : color)
                    .frame(width: size * (isProminent ? 1.15 : 1), height: size * (isProminent ? 1.15 : 1))
                    .background {
                        Circle().fill(isProminent ? AnyShapeStyle(color) : AnyShapeStyle(color.opacity(0.15)))
                    }
                    .overlay { Circle().strokeBorder(color.opacity(0.5), lineWidth: 1) }
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(minWidth: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
