//
//  PendingDeletionView.swift
//  PhotoSwipe2
//
//  Everything swiped to delete, saved across launches. Delete them all in one
//  go, or tap photos to keep them instead.
//

import Photos
import SwiftUI

struct PendingDeletionView: View {
    @Environment(ReviewStore.self) private var reviews
    @Environment(PhotoLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var assets: [PHAsset] = []
    @State private var totalBytes: Int64?
    @State private var selected = Set<String>()
    @State private var isDeleting = false
    @State private var errorMessage: String?
    @State private var preview: PHAsset?
    @State private var loaded = false

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 3)]

    var body: some View {
        Group {
            if loaded && assets.isEmpty {
                ContentUnavailableView(
                    "Nothing to Delete",
                    systemImage: "trash.slash",
                    description: Text("Photos you swipe to delete wait here until you confirm.")
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        summary
                        LazyVGrid(columns: columns, spacing: 3) {
                            ForEach(assets, id: \.localIdentifier) { asset in
                                tile(asset)
                            }
                        }
                    }
                    .padding(.bottom, 100)
                }
                .safeAreaInset(edge: .bottom) { bottomBar }
            }
        }
        .navigationTitle("To Delete")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: TaskKey(ids: reviews.pendingDeletion, changeCount: library.changeCount)) { await load() }
        .errorAlert($errorMessage)
        .sheet(item: Binding(get: { preview.map(PreviewItem.init) }, set: { preview = $0?.asset })) { item in
            AssetPreviewSheet(asset: item.asset)
        }
    }

    private struct TaskKey: Equatable {
        let ids: [String]
        let changeCount: Int
    }

    private struct PreviewItem: Identifiable {
        let asset: PHAsset
        var id: String { asset.localIdentifier }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(assets.count) photos and videos" + (totalBytes.map { ", about \(ByteFormat.string($0))" } ?? ""))
                .font(.headline)
            Text("Tap a photo to keep it instead. Touch and hold to look closer. Deleted items go to Recently Deleted in the Photos app for 30 days.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    private func tile(_ asset: PHAsset) -> some View {
        let isSelected = selected.contains(asset.localIdentifier)
        return AssetThumbnail(asset: asset)
            .aspectRatio(1, contentMode: .fill)
            .overlay {
                if isSelected {
                    ZStack {
                        Color.black.opacity(0.35)
                        Label("Keep", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                Haptics.tap()
                if isSelected { selected.remove(asset.localIdentifier) } else { selected.insert(asset.localIdentifier) }
            }
            .contextMenu {
                Button("Look Closer", systemImage: "arrow.up.left.and.arrow.down.right") { preview = asset }
                Button("Keep Instead", systemImage: "checkmark") { reviews.keepInstead([asset.localIdentifier]) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AssetText.accessibilityLabel(asset))
            .accessibilityValue(isSelected ? "Will be kept" : "Will be deleted")
            .accessibilityHint("Double-tap to switch between keep and delete.")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            if !selected.isEmpty {
                Button("Keep \(selected.count) Selected") {
                    reviews.keepInstead(Array(selected))
                    selected.removeAll()
                    Haptics.success()
                }
                .buttonStyle(ProminentButtonStyle(color: .green))
                .accessibilityIdentifier("keepSelectedButton")
            }
            let deleteCount = assets.count - selected.count
            Button {
                Task { await deleteAll() }
            } label: {
                if isDeleting {
                    ProgressView().tint(.white)
                } else {
                    Label("Delete \(deleteCount) \(deleteCount == 1 ? "Item" : "Items")", systemImage: "trash")
                }
            }
            .buttonStyle(ProminentButtonStyle(color: .red))
            .disabled(deleteCount == 0 || isDeleting)
            .accessibilityIdentifier("deleteAllButton")
        }
        .padding()
        .background(.bar)
    }

    private func load() async {
        let ids = reviews.pendingDeletion
        let found = await Task.detached(priority: .userInitiated) { PhotoKit.assets(withIDs: ids) }.value
        // Photos that were deleted somewhere else (in the Photos app, say) drop off the list.
        let missing = Set(ids).subtracting(found.map(\.localIdentifier))
        if !library.isLimited {
            for id in missing { reviews.undo(id, in: .clean) }
        }
        assets = found
        selected.formIntersection(found.map(\.localIdentifier))
        loaded = true
        totalBytes = await Task.detached(priority: .utility) { PhotoKit.fileSize(of: found) }.value
    }

    private func deleteAll() async {
        let toDelete = assets.filter { !selected.contains($0.localIdentifier) }
        guard !toDelete.isEmpty else { return }
        isDeleting = true
        defer { isDeleting = false }
        let bytes = await Task.detached(priority: .userInitiated) { PhotoKit.fileSize(of: toDelete) }.value
        do {
            // iOS shows its own "Allow PhoFlow to delete…" confirmation here.
            try await PhotoKit.delete(toDelete)
            if !selected.isEmpty {
                reviews.keepInstead(Array(selected))
                selected.removeAll()
            }
            reviews.confirmDeleted(toDelete.map(\.localIdentifier), bytes: bytes)
            Haptics.success()
        } catch let error as NSError where error.domain == PHPhotosErrorDomain && error.code == PHPhotosError.userCancelled.rawValue {
            // The person tapped Don't Allow. Keep everything on the list.
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
