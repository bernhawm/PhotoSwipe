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
    @State private var showDetails = false

    init(scope: ReviewScope, includeReviewed: Bool) {
        _session = State(initialValue: CleanSession(scope: scope, includeReviewed: includeReviewed))
    }

    private var swapped: Bool { settings.swapCleanDirections }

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
                if let asset = session.current {
                    progressHeader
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

                NavigationLink(value: Route.pendingDeletion) {
                    Label("To Delete: \(reviews.pendingDeletion.count)", systemImage: "trash")
                        .labelStyle(.titleAndIcon)
                }
                .accessibilityLabel("\(reviews.pendingDeletion.count) photos to delete. Review them.")
                .accessibilityIdentifier("pendingButton")
            }
        }
        .task { await session.load(reviews: reviews, order: settings.order) }
        .onDisappear { reviews.flush() }
        .errorAlert($session.errorMessage)
        .sheet(isPresented: $showDetails) {
            if let asset = session.current { AssetPreviewSheet(asset: asset) }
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
            ProgressView(value: Double(session.queue.position), total: Double(max(1, session.queue.items.count)))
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
            .onTapGesture(count: 2) { showDetails = true }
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
