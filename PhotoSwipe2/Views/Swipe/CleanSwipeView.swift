//
//  CleanSwipeView.swift
//  PhotoSwipe2
//

import Photos
import SwiftUI

struct CleanSwipeView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(ReviewStore.self) private var reviews
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var session: CleanSession
    @State private var pendingSwipe: SwipeDirection?
    @State private var detailsAsset: PHAsset?
    /// The grid card being dragged, drawn above its neighbours.
    @State private var activeSlot: Int?

    init(scope: ReviewScope, includeReviewed: Bool) {
        _session = State(initialValue: CleanSession(scope: scope, includeReviewed: includeReviewed))
    }

    private var swapped: Bool { settings.swapCleanDirections }
    private var layout: CleanLayout { settings.cleanLayout }

    private var labels: [SwipeDirection: SwipeLabel] {
        Dictionary(uniqueKeysWithValues: SwipeDirection.allCases.map {
            ($0, CleanAction.forDirection($0, swapped: swapped).swipeLabel)
        })
    }

    var body: some View {
        VStack(spacing: 12) {
            switch session.phase {
            case .loading:
                Spacer()
                ProgressView("Loading photos…")
                Spacer()
            case .empty:
                finishedView(nothingToReview: true)
            case .ready:
                if session.queue.isFinished {
                    finishedView(nothingToReview: false)
                } else if layout == .single, let asset = session.current {
                    progressHeader
                    cardStack(asset)
                    if settings.showActionButtons { actionBar }
                } else {
                    progressHeader
                    cardGrid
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

                layoutMenu

                NavigationLink(value: Route.pendingDeletion) {
                    Label("To Delete: \(reviews.pendingDeletion.count)", systemImage: "trash")
                        .labelStyle(.titleAndIcon)
                }
                .accessibilityLabel("\(reviews.pendingDeletion.count) photos to delete. Review them.")
                .accessibilityIdentifier("pendingButton")
            }
        }
        .task {
            session.setSlotCount(layout.count)
            await session.load(reviews: reviews, order: settings.order)
        }
        .onChange(of: layout) { _, layout in
            activeSlot = nil
            withAnimation(reduceMotion ? nil : .spring(response: 0.3)) {
                session.setSlotCount(layout.count)
            }
        }
        .onDisappear { reviews.flush() }
        .errorAlert($session.errorMessage)
        .sheet(isPresented: Binding(get: { detailsAsset != nil }, set: { if !$0 { detailsAsset = nil } })) {
            if let detailsAsset { AssetPreviewSheet(asset: detailsAsset) }
        }
    }

    // MARK: Layout

    private var layoutMenu: some View {
        Menu {
            Picker("Photos on Screen", selection: Binding(get: { settings.cleanLayout }, set: { settings.cleanLayout = $0 })) {
                ForEach(CleanLayout.allCases) { option in
                    Label(option.title, systemImage: option.systemImage).tag(option)
                }
            }
        } label: {
            Label("Photos on Screen", systemImage: layout.systemImage)
        }
        .accessibilityLabel("Photos on screen: \(layout.title)")
        .accessibilityIdentifier("layoutButton")
    }

    /// Two or four photos, each swiped on its own. A swiped photo's spot is
    /// refilled from the queue while the others stay put.
    private var cardGrid: some View {
        let rows: [[Int]] = layout == .four ? [[0, 1], [2, 3]] : [[0], [1]]
        return VStack(spacing: 10) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { index in
                        slotCell(index)
                            .zIndex(activeSlot == index ? 1 : 0)
                    }
                }
                .zIndex(row.contains { $0 == activeSlot } ? 1 : 0)
            }
        }
        .frame(maxHeight: .infinity)
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private func slotCell(_ index: Int) -> some View {
        if session.queue.slots.indices.contains(index), let asset = session.queue.slots[index] {
            SwipeCard(
                asset: asset,
                labels: labels,
                pendingSwipe: .constant(nil),
                isCompact: true,
                onDragging: { dragging in
                    if dragging { activeSlot = index } else if activeSlot == index { activeSlot = nil }
                }
            ) { direction in
                if activeSlot == index { activeSlot = nil }
                withAnimation(reduceMotion ? nil : .spring(response: 0.3)) {
                    session.apply(CleanAction.forDirection(direction, swapped: swapped), slot: index, reviews: reviews)
                }
            }
            .id(asset.localIdentifier)
            .onTapGesture(count: 2) { detailsAsset = asset }
            .overlay(alignment: .bottom) {
                if let date = AssetText.shortDate(asset) {
                    Text(date)
                        .font(.caption2.weight(.medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.bottom, 10)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        } else {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                .overlay {
                    Text("Nothing left")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(6)
                .accessibilityHidden(true)
        }
    }

    private var progressHeader: some View {
        VStack(spacing: 6) {
            HStack {
                Text("\(session.queue.remaining.formatted()) left")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                Spacer()
                HStack(spacing: 12) {
                    countLabel(.delete)
                    countLabel(.keep)
                    countLabel(.favorite)
                }
            }
            ProgressView(value: Double(session.queue.reviewedCount), total: Double(max(1, session.queue.total)))
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("progressHeader")
    }

    private func countLabel(_ action: CleanAction) -> some View {
        Label("\(session.count(of: action))", systemImage: action.systemImage)
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(action.color)
            .accessibilityLabel("\(session.count(of: action)) \(action.title.lowercased())")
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
                    session.apply(CleanAction.forDirection(direction, swapped: swapped), reviews: reviews)
                }
            }
            .id(asset.localIdentifier)
            .onTapGesture(count: 2) { detailsAsset = asset }
        }
        .frame(maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            if let date = AssetText.date(asset) {
                Text(date)
                    .font(.footnote.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 14)
                    .accessibilityHidden(true)
            }
        }
    }

    private var actionBar: some View {
        let order: [CleanAction] = swapped ? [.keep, .skip, .favorite, .delete] : [.delete, .skip, .favorite, .keep]
        return HStack {
            ForEach(order) { action in
                ActionButton(
                    title: action.title,
                    systemImage: action.systemImage,
                    color: action.color,
                    isProminent: action == .delete || action == .keep
                ) {
                    pendingSwipe = action.direction(swapped: swapped)
                }
                .accessibilityIdentifier("action-\(action.rawValue)")
                if action != order.last { Spacer(minLength: 4) }
            }
        }
        .padding(.horizontal, 8)
    }

    private func finishedView(nothingToReview: Bool) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: nothingToReview ? "checkmark.seal" : "party.popper")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(nothingToReview ? "Nothing Left to Review" : "All Done!")
                .font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            if nothingToReview {
                Text("You've already been through every photo here. Turn on Include Photos Already Reviewed to see them again.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            } else {
                Text("This session: \(session.count(of: .keep)) kept, \(session.count(of: .delete)) to delete, \(session.count(of: .favorite)) favorited.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            if !reviews.pendingDeletion.isEmpty {
                NavigationLink(value: Route.pendingDeletion) {
                    Label("Review \(reviews.pendingDeletion.count) to Delete", systemImage: "trash")
                }
                .buttonStyle(ProminentButtonStyle(color: .red))
                .accessibilityIdentifier("reviewDeletionsButton")
            }
            if session.queue.canUndo {
                Button("Undo Last Swipe") { session.undo(reviews: reviews) }
            }
            Spacer()
        }
        .padding()
        .accessibilityIdentifier("finishedView")
    }
}
