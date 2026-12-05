//
//  HomeView.swift
//  PhotoSwipe2
//

import Photos
import SwiftUI

struct HomeView: View {
    @Binding var path: [Route]

    @Environment(PhotoLibrary.self) private var library
    @Environment(ReviewStore.self) private var reviews
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var wallImages: [UIImage] = []

    var body: some View {
        ZStack {
            background
            ScrollView {
                VStack(spacing: 18) {
                    header
                    if library.hasAccess {
                        if library.isLimited { limitedBanner }
                        if !reviews.pendingDeletion.isEmpty { pendingBanner }
                        modeButtons
                        statsCard
                    } else {
                        PhotoAccessView()
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.settings) {
                    Image(systemName: "gearshape.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(8)
                        .background(.black.opacity(0.45), in: Circle())
                }
                .accessibilityLabel("Settings")
                .accessibilityIdentifier("settingsButton")
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .task(id: library.hasAccess) { await loadWall() }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 6) {
            Text(AppInfo.name)
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("appTitle")
            Text("Clean up and organize your photos.\nFree, no ads, nothing leaves your iPhone.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.center)
        }
        .shadow(color: .black.opacity(0.4), radius: 6)
        .padding(.top, 8)
    }

    // MARK: Banners

    private var limitedBanner: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "photo.badge.exclamationmark")
                .font(.title3)
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text("You've shared only some photos.")
                    .font(.subheadline.weight(.semibold))
                Text("Only those photos can be reviewed.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Choose More") { library.presentLimitedLibraryPicker() }
                    Button("Allow All") { library.openSystemSettings() }
                }
                .font(.footnote.weight(.semibold))
                .buttonStyle(.bordered)
            }
            Spacer(minLength: 0)
        }
        .padding()
        .background(cardBackground)
    }

    private var pendingBanner: some View {
        NavigationLink(value: Route.pendingDeletion) {
            HStack(spacing: 12) {
                Image(systemName: "trash.circle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.red)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(reviews.pendingDeletion.count) waiting to be deleted")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("Review and delete them in one go")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding()
            .background(cardBackground)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("pendingBanner")
    }

    // MARK: Modes

    private var modeButtons: some View {
        VStack(spacing: 12) {
            ModeCard(title: "Clean Up", subtitle: "Swipe to keep, delete or favorite", systemImage: "hand.draw.fill", color: .blue)
                .navigationLinkValue(.setup(.clean), identifier: "cleanUpButton")
            ModeCard(title: "Sort into Albums", subtitle: "Swipe photos into the albums you choose", systemImage: "rectangle.stack.badge.plus", color: .purple)
                .navigationLinkValue(.setup(.sort), identifier: "sortButton")
            ModeCard(title: "Albums & Folders", subtitle: "Create, rename, move and tidy albums", systemImage: "folder.fill", color: .green)
                .navigationLinkValue(.folder(id: nil, title: "Albums"), identifier: "albumsButton")
            ModeCard(title: "Similar Photos", subtitle: "Find bursts, retakes and duplicates", systemImage: "square.on.square.dashed", color: .orange)
                .navigationLinkValue(.similar, identifier: "similarButton")
        }
    }

    private var statsCard: some View {
        let stats = reviews.stats
        return HStack(spacing: 0) {
            StatTile(value: stats.reviewed.formatted(), title: "Reviewed", systemImage: "eye")
            StatTile(value: stats.deleted.formatted(), title: "Deleted", systemImage: "trash")
            StatTile(value: ByteFormat.string(stats.bytesFreed), title: "Space Freed", systemImage: "internaldrive")
            StatTile(value: stats.sorted.formatted(), title: "Sorted", systemImage: "rectangle.stack")
        }
        .padding(.horizontal, 4)
        .background(cardBackground)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("statsCard")
    }

    private var cardBackground: some ShapeStyle {
        contrast == .increased ? AnyShapeStyle(Color(.systemBackground)) : AnyShapeStyle(.regularMaterial)
    }

    // MARK: Background

    private var background: some View {
        ZStack {
            if wallImages.isEmpty {
                LinearGradient(colors: [.indigo, .purple, .blue], startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                PhotoWall(images: wallImages, animate: !reduceMotion)
            }
            LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.25), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func loadWall() async {
        guard library.hasAccess, wallImages.isEmpty else { return }
        let assets = await Task.detached(priority: .utility) {
            Array(PhotoKit.assets(for: .photos, order: .newestFirst).prefix(18))
        }.value
        var images: [UIImage] = []
        for asset in assets {
            if let image = await AssetImages.image(for: asset, size: CGSize(width: 240, height: 240)) {
                images.append(image)
            }
        }
        wallImages = images
    }
}

private struct ModeCard: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    func navigationLinkValue(_ route: Route, identifier: String) -> some View {
        NavigationLink(value: route) { self }
            .buttonStyle(.plain)
            .accessibilityIdentifier(identifier)
    }
}

/// A slowly drifting grid of recent photos behind the home screen.
private struct PhotoWall: View {
    let images: [UIImage]
    let animate: Bool

    private let columns = 3
    private let pointsPerSecond = 14.0

    var body: some View {
        GeometryReader { geometry in
            let tile = geometry.size.width / CGFloat(columns)
            let rows = Int(ceil(Double(images.count) / Double(columns)))
            let blockHeight = max(1, CGFloat(rows) * tile)
            let copies = Int(ceil(geometry.size.height / blockHeight)) + 1
            TimelineView(.animation(paused: !animate)) { context in
                let elapsed = context.date.timeIntervalSinceReferenceDate * pointsPerSecond
                let offset = animate ? -CGFloat(elapsed.truncatingRemainder(dividingBy: Double(blockHeight))) : 0
                VStack(spacing: 0) {
                    ForEach(0..<copies, id: \.self) { _ in
                        grid(tile: tile)
                    }
                }
                .offset(y: offset)
            }
        }
        .clipped()
    }

    private func grid(tile: CGFloat) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(tile), spacing: 0), count: columns), spacing: 0) {
            ForEach(images.indices, id: \.self) { index in
                Image(uiImage: images[index])
                    .resizable()
                    .scaledToFill()
                    .frame(width: tile, height: tile)
                    .clipped()
            }
        }
    }
}
