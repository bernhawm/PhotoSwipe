//
//  AlbumDetailView.swift
//  PhotoSwipe2
//

import Photos
import SwiftUI

struct AlbumDetailView: View {
    let albumID: String
    let title: String

    @Environment(PhotoLibrary.self) private var library
    @Environment(ReviewStore.self) private var reviews

    @State private var assets: [PHAsset] = []
    @State private var loaded = false
    @State private var isSelecting = false
    @State private var selected = Set<String>()
    @State private var confirm: Confirmation?
    @State private var preview: PHAsset?
    @State private var errorMessage: String?

    private enum Confirmation: Identifiable {
        case remove, delete
        var id: Self { self }
    }

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 3)]

    var body: some View {
        ScrollView {
            if loaded && assets.isEmpty {
                ContentUnavailableView("Empty Album", systemImage: "photo.on.rectangle", description: Text("Add photos with Sort into Albums."))
                    .padding(.top, 60)
            }
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(assets, id: \.localIdentifier) { asset in
                    tile(asset)
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !assets.isEmpty && !isSelecting {
                    NavigationLink(value: Route.clean(.album(id: albumID, title: title), includeReviewed: true)) {
                        Label("Swipe Through", systemImage: "hand.draw")
                    }
                    .accessibilityIdentifier("swipeAlbumButton")
                }
                Button(isSelecting ? "Done" : "Select") {
                    isSelecting.toggle()
                    selected.removeAll()
                }
                .disabled(assets.isEmpty)
                .accessibilityIdentifier("selectButton")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if isSelecting { selectionBar }
        }
        .task(id: library.changeCount) { await load() }
        .confirmationDialog(confirmTitle, isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }), titleVisibility: .visible, presenting: confirm) { kind in
            switch kind {
            case .remove:
                Button("Remove from Album", role: .destructive) { Task { await removeSelected() } }
            case .delete:
                Button("Delete from Library", role: .destructive) { Task { await deleteSelected() } }
            }
        } message: { kind in
            Text(kind == .remove
                 ? "The photos stay in your library and any other albums."
                 : "The photos are removed from every album and moved to Recently Deleted.")
        }
        .sheet(item: Binding(get: { preview.map(PreviewItem.init) }, set: { preview = $0?.asset })) { item in
            AssetPreviewSheet(asset: item.asset)
        }
        .errorAlert($errorMessage)
    }

    private struct PreviewItem: Identifiable {
        let asset: PHAsset
        var id: String { asset.localIdentifier }
    }

    private var confirmTitle: String {
        "\(selected.count) \(selected.count == 1 ? "photo" : "photos") selected"
    }

    private func tile(_ asset: PHAsset) -> some View {
        let isSelected = selected.contains(asset.localIdentifier)
        return AssetThumbnail(asset: asset)
            .aspectRatio(1, contentMode: .fill)
            .overlay(alignment: .topTrailing) {
                if isSelecting {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? Color.accentColor : .white)
                        .background(Circle().fill(isSelected ? .white : .black.opacity(0.2)))
                        .padding(6)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if isSelecting {
                    if isSelected { selected.remove(asset.localIdentifier) } else { selected.insert(asset.localIdentifier) }
                } else {
                    preview = asset
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AssetText.accessibilityLabel(asset))
            .accessibilityAddTraits(isSelecting && isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityHint(isSelecting ? "Double-tap to select." : "Double-tap to view.")
    }

    private var selectionBar: some View {
        HStack {
            Button("Remove from Album", systemImage: "minus.circle") { confirm = .remove }
            Spacer()
            Button("Delete", systemImage: "trash", role: .destructive) { confirm = .delete }
                .tint(.red)
        }
        .disabled(selected.isEmpty)
        .padding()
        .background(.bar)
    }

    private var selectedAssets: [PHAsset] {
        assets.filter { selected.contains($0.localIdentifier) }
    }

    private func load() async {
        let albumID = albumID
        assets = await Task.detached(priority: .userInitiated) {
            PhotoKit.assets(for: .album(id: albumID, title: ""), order: .newestFirst)
        }.value
        selected.formIntersection(assets.map(\.localIdentifier))
        loaded = true
    }

    private func removeSelected() async {
        do {
            try await PhotoKit.remove(selectedAssets, fromAlbumID: albumID)
            for id in selected { reviews.undo(id, in: .sort) }
            selected.removeAll()
            isSelecting = false
            Haptics.success()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteSelected() async {
        let toDelete = selectedAssets
        let bytes = await Task.detached(priority: .userInitiated) { PhotoKit.fileSize(of: toDelete) }.value
        do {
            try await PhotoKit.delete(toDelete)
            reviews.confirmDeleted(toDelete.map(\.localIdentifier), bytes: bytes)
            selected.removeAll()
            isSelecting = false
            Haptics.success()
        } catch let error as NSError where error.domain == PHPhotosErrorDomain && error.code == PHPhotosError.userCancelled.rawValue {
            // Cancelled in the system prompt.
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
