//
//  SortTargetsEditor.swift
//  PhotoSwipe2
//
//  Choose which album each swipe direction sorts into.
//

import SwiftUI

struct SortTargetsEditor: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var picking: SwipeDirection?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(SortSlot.directions) { direction in
                        Button {
                            picking = direction
                        } label: {
                            HStack {
                                DirectionBadge(direction: direction)
                                VStack(alignment: .leading) {
                                    Text("Swipe \(direction.name)")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                    Text(settings.sortTarget(for: direction)?.title ?? "Choose an album")
                                        .font(.headline)
                                        .foregroundStyle(settings.sortTarget(for: direction) == nil ? .secondary : .primary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .tint(.primary)
                        .swipeActions {
                            if settings.sortTarget(for: direction) != nil {
                                Button("Clear", role: .destructive) { settings.setSortTarget(nil, for: direction) }
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Double-tap to choose the album.")
                        .accessibilityIdentifier("target-\(direction.rawValue)")
                    }
                    HStack {
                        DirectionBadge(direction: .down)
                        VStack(alignment: .leading) {
                            Text("Swipe Down").font(.subheadline).foregroundStyle(.secondary)
                            Text("Skip").font(.headline)
                        }
                    }
                    .accessibilityElement(children: .combine)
                } footer: {
                    Text("Albums can be inside folders. Open a folder to find them, or make a new album right where you want it.")
                }
            }
            .navigationTitle("Swipe Directions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("targetsDoneButton")
                }
            }
            .sheet(item: $picking) { direction in
                AlbumPickerSheet(title: "Swipe \(direction.name)") { target in
                    settings.setSortTarget(target, for: direction)
                }
            }
        }
    }
}

/// One line per direction, shown on the Sort setup screen.
struct SortTargetsSummary: View {
    @Environment(SettingsStore.self) private var settings

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(SortSlot.directions) { direction in
                HStack {
                    DirectionBadge(direction: direction)
                    Text(settings.sortTarget(for: direction)?.title ?? "Not set")
                        .foregroundStyle(settings.sortTarget(for: direction) == nil ? .secondary : .primary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 4)
    }
}

struct DirectionBadge: View {
    let direction: SwipeDirection

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 30

    var body: some View {
        Image(systemName: direction.arrowSymbol)
            .font(.system(size: size * 0.5, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(direction.sortColor, in: Circle())
            .accessibilityLabel("Swipe \(direction.name)")
    }
}
