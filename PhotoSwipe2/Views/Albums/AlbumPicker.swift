//
//  AlbumPicker.swift
//  PhotoSwipe2
//
//  Pick an album anywhere in your folders, or make a new one (in any folder) on the spot.
//

import Photos
import SwiftUI

struct FolderRef: Hashable {
    let id: String
    let title: String
}

struct AlbumPickerSheet: View {
    let title: String
    let onPick: (SortTarget) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AlbumPickerList(folder: nil, onPick: pick)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(for: FolderRef.self) { folder in
                    AlbumPickerList(folder: folder, onPick: pick)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
        }
    }

    private func pick(_ target: SortTarget) {
        onPick(target)
        dismiss()
    }
}

private struct AlbumPickerList: View {
    let folder: FolderRef?
    let onPick: (SortTarget) -> Void

    @Environment(PhotoLibrary.self) private var library
    @State private var items: [CollectionItem] = []
    @State private var allAlbums: [CollectionItem] = []
    @State private var search = ""
    @State private var prompt: NamePrompt?
    @State private var creatingFolder = false
    @State private var errorMessage: String?
    @State private var loaded = false

    var body: some View {
        List {
            if !search.isEmpty {
                let matches = allAlbums.filter { $0.title.localizedCaseInsensitiveContains(search) }
                if matches.isEmpty {
                    Text("No albums match “\(search)”").foregroundStyle(.secondary)
                }
                ForEach(matches) { albumButton($0) }
            } else {
                Section {
                    Button {
                        creatingFolder = false
                        prompt = NamePrompt(title: "New Album", message: folder.map { "The album will be created in “\($0.title)”." } ?? "Enter a name for this album.", actionTitle: "Create")
                    } label: {
                        Label("New Album\(folder == nil ? "" : " Here")", systemImage: "plus.rectangle.on.rectangle")
                    }
                    .accessibilityIdentifier("newAlbumButton")
                    Button {
                        creatingFolder = true
                        prompt = NamePrompt(title: "New Folder", message: "Folders hold albums and other folders.", actionTitle: "Create")
                    } label: {
                        Label("New Folder\(folder == nil ? "" : " Here")", systemImage: "folder.badge.plus")
                    }
                }
                Section(folder == nil ? "Your Albums" : "In This Folder") {
                    if loaded && items.isEmpty {
                        Text("This folder is empty.").foregroundStyle(.secondary)
                    }
                    ForEach(items) { item in
                        switch item.kind {
                        case .folder:
                            NavigationLink(value: FolderRef(id: item.id, title: item.title)) {
                                Label {
                                    Text(item.title)
                                } icon: {
                                    Image(systemName: "folder.fill").foregroundStyle(.tint)
                                }
                            }
                        case .album:
                            albumButton(item)
                        }
                    }
                }
            }
        }
        .navigationTitle(folder?.title ?? "Choose Album")
        .searchable(text: $search, prompt: "Search all albums")
        .task(id: library.changeCount) { await load() }
        .namePrompt($prompt) { name in Task { await create(name) } }
        .errorAlert($errorMessage)
    }

    private func albumButton(_ item: CollectionItem) -> some View {
        Button {
            Haptics.tap()
            onPick(SortTarget(albumID: item.id, title: item.title))
        } label: {
            HStack {
                CollectionThumbnail(collection: item.collection)
                Text(item.title).foregroundStyle(.primary)
                Spacer()
                Text(item.count.formatted())
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .accessibilityLabel("\(item.title), \(item.count) photos")
        .accessibilityIdentifier("pickAlbum-\(item.title)")
    }

    private func load() async {
        let folderID = folder?.id
        let result = await Task.detached(priority: .userInitiated) { () -> ([CollectionItem], [CollectionItem]) in
            let parent = folderID.flatMap(PhotoKit.folder(withID:))
            let children = PhotoKit.children(of: parent)
            let albums = PhotoKit.userAlbums()
                .map { CollectionItem(id: $0.localIdentifier, title: $0.localizedTitle ?? "Untitled Album", kind: .album, count: $0.estimatedAssetCount == NSNotFound ? 0 : $0.estimatedAssetCount, collection: $0) }
                .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
            return (children, albums)
        }.value
        items = result.0
        allAlbums = result.1
        loaded = true
    }

    private func create(_ name: String) async {
        let parent = folder.flatMap { PhotoKit.folder(withID: $0.id) }
        do {
            if creatingFolder {
                try await PhotoKit.createFolder(named: name, in: parent)
            } else {
                let id = try await PhotoKit.createAlbum(named: name, in: parent)
                onPick(SortTarget(albumID: id, title: name))
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// The small square picture next to an album or folder name.
struct CollectionThumbnail: View {
    let collection: PHCollection

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 44
    @State private var asset: PHAsset?

    var body: some View {
        Group {
            if collection is PHCollectionList {
                Image(systemName: "folder.fill")
                    .font(.system(size: size * 0.5))
                    .foregroundStyle(.tint)
                    .frame(width: size, height: size)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else if let asset {
                AssetThumbnail(asset: asset, showsBadges: false)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                Image(systemName: "photo.on.rectangle")
                    .foregroundStyle(.secondary)
                    .frame(width: size, height: size)
                    .background(Color(.secondarySystemFill), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .accessibilityHidden(true)
        .task(id: collection.localIdentifier) {
            guard let album = collection as? PHAssetCollection else { return }
            asset = await Task.detached(priority: .utility) { PhotoKit.keyAsset(in: album) }.value
        }
    }
}
