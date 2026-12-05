//
//  SortSwipeView.swift
//  PhotoSwipe2
//

import Photos
import SwiftUI

struct SortSwipeView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(ReviewStore.self) private var reviews
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var session: SortSession
    @State private var pendingSwipe: SwipeDirection?
    @State private var showTargets = false
    @State private var showMoreAlbums = false
    @State private var showDetails = false

    init(scope: ReviewScope, includeReviewed: Bool) {
        _session = State(initialValue: SortSession(scope: scope, includeReviewed: includeReviewed))
    }

    private var labels: [SwipeDirection: SwipeLabel] {
        var labels: [SwipeDirection: SwipeLabel] = [.down: CleanAction.skip.swipeLabel]
        for direction in SortSlot.directions {
            if let target = settings.sortTarget(for: direction) {
                labels[direction] = SwipeLabel(title: target.title, systemImage: "rectangle.stack.badge.plus", color: direction.sortColor)
            }
        }
        return labels
    }

    private var hasTargets: Bool {
        SortSlot.directions.contains { settings.sortTarget(for: $0) != nil }
    }

    var body: some View {
        VStack(spacing: 10) {
            switch session.phase {
            case .loading:
                Spacer()
                ProgressView("Loading photos…")
                Spacer()
            case .empty:
                finishedView(nothingToReview: true)
            case .ready:
                if let asset = session.current {
                    directionHints
                    cardStack(asset)
                    if settings.showActionButtons { actionBar }
                } else {
                    finishedView(nothingToReview: false)
                }
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
        .navigationTitle(session.scope.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    Haptics.tap()
                    session.undo(reviews: reviews)
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .disabled(!session.queue.canUndo)
                .accessibilityIdentifier("undoButton")

                Button {
                    showTargets = true
                } label: {
                    Label("Edit Directions", systemImage: "slider.horizontal.3")
                }
                .accessibilityIdentifier("editTargetsButton")
            }
        }
        .task {
            await validateTargets()
            await session.load(reviews: reviews, order: settings.order, skipPhotosInAlbums: settings.skipPhotosInAlbums)
            if !hasTargets { showTargets = true }
        }
        .onDisappear { reviews.flush() }
        .errorAlert($session.errorMessage)
        .sheet(isPresented: $showTargets) { SortTargetsEditor() }
        .sheet(isPresented: $showMoreAlbums) {
            AlbumPickerSheet(title: "Add to Album") { target in
                Haptics.swipe()
                withAnimation(reduceMotion ? nil : .spring(response: 0.3)) {
                    session.sort(into: target, reviews: reviews)
                }
            }
        }
        .sheet(isPresented: $showDetails) {
            if let asset = session.current { AssetPreviewSheet(asset: asset) }
        }
    }

    /// Shows which album each direction goes to, laid out like the swipe itself.
    private var directionHints: some View {
        VStack(spacing: 6) {
            hintChip(.up)
            HStack {
                hintChip(.left)
                Spacer(minLength: 8)
                Text("\(session.queue.remaining.formatted()) left")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                hintChip(.right)
            }
            if !session.currentAlbumTitles.isEmpty {
                Text("Already in: " + session.currentAlbumTitles.joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("directionHints")
    }

    private func hintChip(_ direction: SwipeDirection) -> some View {
        let title = settings.sortTarget(for: direction)?.title ?? "Not set"
        return Label(title, systemImage: direction.arrowSymbol)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(settings.sortTarget(for: direction) == nil ? Color.secondary : Color.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                settings.sortTarget(for: direction) == nil ? AnyShapeStyle(Color(.secondarySystemFill)) : AnyShapeStyle(direction.sortColor),
                in: Capsule()
            )
            .accessibilityLabel("Swipe \(direction.name): \(title)")
    }

    private func cardStack(_ asset: PHAsset) -> some View {
        ZStack {
            if let next = session.next {
                AssetFullImage(asset: next)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(6)
                    .scaleEffect(0.94)
                    .opacity(0.5)
                    .accessibilityHidden(true)
            }
            SwipeCard(asset: asset, labels: labels, pendingSwipe: $pendingSwipe) { direction in
                withAnimation(reduceMotion ? nil : .spring(response: 0.3)) {
                    handle(direction)
                }
            }
            .id(asset.localIdentifier)
            .onTapGesture(count: 2) { showDetails = true }
        }
        .frame(maxHeight: .infinity)
    }

    private func handle(_ direction: SwipeDirection) {
        if direction == .down {
            session.skip()
        } else if let target = settings.sortTarget(for: direction) {
            session.sort(into: target, reviews: reviews)
        }
    }

    private var actionBar: some View {
        VStack(spacing: 10) {
            HStack {
                ForEach([SwipeDirection.left, .up, .right]) { direction in
                    if let target = settings.sortTarget(for: direction) {
                        ActionButton(title: target.title, systemImage: direction.arrowSymbol, color: direction.sortColor) {
                            pendingSwipe = direction
                        }
                        .accessibilityLabel("Add to \(target.title)")
                        .accessibilityIdentifier("sort-\(direction.rawValue)")
                    } else {
                        ActionButton(title: "Set Album", systemImage: "plus", color: .gray) {
                            showTargets = true
                        }
                        .accessibilityLabel("Choose an album for swipe \(direction.name)")
                    }
                    if direction != .right { Spacer(minLength: 4) }
                }
            }
            HStack(spacing: 12) {
                Button {
                    pendingSwipe = .down
                } label: {
                    Label("Skip", systemImage: "forward.fill")
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier("sort-skip")
                Button {
                    showMoreAlbums = true
                } label: {
                    Label("Other Album", systemImage: "rectangle.stack")
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier("moreAlbumsButton")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .padding(.horizontal, 8)
    }

    private func finishedView(nothingToReview: Bool) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: nothingToReview ? "checkmark.seal" : "rectangle.stack.badge.plus")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(nothingToReview ? "Nothing Left to Sort" : "All Sorted!")
                .font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            Text(nothingToReview
                 ? "Every photo here has been sorted or is already in an album. Change the options to see them again."
                 : "You added \(session.addedCount) photos to albums this session.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if session.queue.canUndo {
                Button("Undo Last Swipe") { session.undo(reviews: reviews) }
            }
            Spacer()
        }
        .padding()
        .accessibilityIdentifier("finishedView")
    }

    /// Drops directions whose album was deleted, and brings over the 1.2 album names once.
    private func validateTargets() async {
        let saved = SortSlot.directions.compactMap { direction in settings.sortTarget(for: direction).map { (direction, $0) } }
        let legacy = settings.legacyGroupNames
        let result = await Task.detached(priority: .userInitiated) { () -> ([SwipeDirection], [SortTarget]) in
            let missing = saved.filter { !PhotoKit.albumExists($0.1.albumID) }.map(\.0)
            var migrated: [SortTarget] = []
            if saved.isEmpty && !legacy.isEmpty {
                let albums = PhotoKit.userAlbums()
                for name in legacy {
                    if let album = albums.first(where: { $0.localizedTitle == name }) {
                        migrated.append(SortTarget(albumID: album.localIdentifier, title: name))
                    }
                }
            }
            return (missing, migrated)
        }.value
        for direction in result.0 { settings.setSortTarget(nil, for: direction) }
        // 1.2 used left, middle (up), right.
        for (direction, target) in zip([SwipeDirection.left, .up, .right], result.1) {
            settings.setSortTarget(target, for: direction)
        }
        if !legacy.isEmpty { settings.clearLegacyGroupNames() }
    }
}
