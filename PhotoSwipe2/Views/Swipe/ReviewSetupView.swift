//
//  ReviewSetupView.swift
//  PhotoSwipe2
//
//  Choose what to swipe through: everything, a kind of photo, or a month.
//  Shows how many are left in each, so you can pick up where you left off.
//

import SwiftUI

struct ReviewSetupView: View {
    let mode: ReviewMode

    /// Months shown before "Show More": the two most recent.
    private static let collapsedMonths = 2

    @Environment(SettingsStore.self) private var settings
    @Environment(ReviewStore.self) private var reviews
    @Environment(PhotoLibrary.self) private var library

    @State private var summary: LibrarySummary?
    @State private var includeReviewed = false
    @State private var showTargets = false
    @State private var confirmReset = false
    @State private var showAllMonths = false

    var body: some View {
        @Bindable var settings = settings
        List {
            if !library.hasAccess {
                Section { PhotoAccessView().listRowBackground(Color.clear) }
            }

            if mode == .sort {
                Section {
                    SortTargetsSummary()
                    Button {
                        showTargets = true
                    } label: {
                        Label("Choose Albums for Each Direction", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                    }
                    .accessibilityIdentifier("chooseAlbumsButton")
                } header: {
                    Text("Swipe Directions")
                } footer: {
                    Text("Swipe down to skip. You can also tap Other Album while sorting to pick any album.")
                }
            }

            Section("Start With") {
                ForEach(ReviewScope.quickScopes) { scope in
                    scopeRow(scope)
                }
            }

            if let summary {
                let more = ReviewScope.moreScopes.filter { summary.count(for: $0).total > 0 }
                if !more.isEmpty {
                    Section {
                        ForEach(more) { scopeRow($0) }
                    } header: {
                        Text("More Categories")
                    } footer: {
                        Text("Only kinds of photo you have are listed. Long Videos are a minute or longer.")
                    }
                }
            }

            Section("By Month") {
                if let summary {
                    let months = summary.sortedMonths
                    if months.isEmpty {
                        Text("No photos yet").foregroundStyle(.secondary)
                    }
                    ForEach(showAllMonths ? months : Array(months.prefix(Self.collapsedMonths))) { month in
                        scopeRow(.month(month))
                    }
                    if months.count > Self.collapsedMonths {
                        Button {
                            withAnimation { showAllMonths.toggle() }
                        } label: {
                            Label(
                                showAllMonths ? "Show Fewer Months" : "Show \(months.count - Self.collapsedMonths) More Months",
                                systemImage: showAllMonths ? "chevron.up" : "ellipsis"
                            )
                        }
                        .accessibilityIdentifier("toggleMonthsButton")
                    }
                } else {
                    HStack {
                        ProgressView()
                        Text("Counting photos…").foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Picker("Order", selection: $settings.order) {
                    ForEach(ReviewOrder.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Include Photos Already Reviewed", isOn: $includeReviewed)
                    .accessibilityIdentifier("includeReviewedToggle")
                if mode == .sort {
                    Toggle("Skip Photos Already in an Album", isOn: $settings.skipPhotosInAlbums)
                }
            } header: {
                Text("Options")
            } footer: {
                Text(mode == .clean
                     ? "Photos you've kept, favorited or deleted are remembered and won't show up again unless you include them."
                     : "Photos you've sorted are remembered and won't show up again unless you include them.")
            }

            Section {
                Button("Start Over (Forget \(mode == .clean ? "Clean Up" : "Sort") Progress)", role: .destructive) {
                    confirmReset = true
                }
            }
        }
        .navigationTitle(mode == .clean ? "Clean Up" : "Sort into Albums")
        .task(id: TaskKey(changeCount: library.changeCount, reviewed: reviewedCount, includeReviewed: includeReviewed, skip: settings.skipPhotosInAlbums)) {
            await loadSummary()
        }
        .sheet(isPresented: $showTargets) { SortTargetsEditor() }
        .confirmationDialog("Start over?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Forget Progress", role: .destructive) {
                reviews.reset(mode)
                Haptics.warning()
            }
        } message: {
            Text(mode == .clean
                 ? "Every photo will show up again. Photos waiting to be deleted go back to unreviewed. Nothing is deleted."
                 : "Every photo will show up again. Photos stay in the albums you sorted them into.")
        }
    }

    private struct TaskKey: Equatable {
        let changeCount: Int
        let reviewed: Int
        let includeReviewed: Bool
        let skip: Bool
    }

    private var reviewedCount: Int {
        mode == .clean ? reviews.log.clean.count : reviews.log.sort.count
    }

    private func route(for scope: ReviewScope) -> Route {
        mode == .clean ? .clean(scope, includeReviewed: includeReviewed) : .sort(scope, includeReviewed: includeReviewed)
    }

    private func scopeRow(_ scope: ReviewScope) -> some View {
        let count = summary?.count(for: scope)
        let shown = includeReviewed ? count?.total : count?.remaining
        return NavigationLink(value: route(for: scope)) {
            HStack {
                Label(scope.title, systemImage: scope.systemImage)
                Spacer()
                if let count, let shown {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(shown.formatted())
                            .font(.body.monospacedDigit())
                            .foregroundStyle(shown == 0 ? .secondary : .primary)
                        if !includeReviewed && count.total != count.remaining {
                            Text("of \(count.total.formatted())")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .disabled(!library.hasAccess || shown == 0)
        .accessibilityLabel(shown.map { "\(scope.title), \($0) left" } ?? scope.title)
        .accessibilityIdentifier("scope-\(scope.id)")
    }

    private func loadSummary() async {
        guard library.hasAccess else { return }
        let reviewedIDs = includeReviewed ? Set<String>() : reviews.reviewedIDs(for: mode)
        let skipInAlbums = mode == .sort && settings.skipPhotosInAlbums
        let result = await Task.detached(priority: .userInitiated) { () -> (LibrarySummary, Set<String>) in
            let infos = PhotoKit.librarySnapshot()
            let hidden = skipInAlbums ? reviewedIDs.union(PhotoKit.idsInUserAlbums()) : reviewedIDs
            return (LibrarySummary.build(from: infos, reviewed: hidden), Set(infos.map(\.id)))
        }.value
        summary = result.0
        // Forget photos that were deleted in the Photos app, so the saved file stays small.
        // Not with limited access: photos we can't see may still exist.
        if !library.isLimited && !result.1.isEmpty { reviews.prune(keeping: result.1) }
    }
}
