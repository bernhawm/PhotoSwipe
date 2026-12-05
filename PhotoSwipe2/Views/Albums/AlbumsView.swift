//
//  AlbumsView.swift
//  PhotoSwipe2
//
//  Your albums and folders, the same ones you see in the Photos app.
//  Changes here (new, rename, move, delete) happen in Photos too.
//

import Photos
import SwiftUI

struct AlbumsView: View {
    /// nil for the top level.
    let folderID: String?
    let title: String

    @Environment(PhotoLibrary.self) private var library

    @State private var items: [CollectionItem] = []
    @State private var loaded = false
    @State private var search = ""
    @State private var prompt: NamePrompt?
    @State private var promptAction: PromptAction = .newAlbum
    @State private var moving: CollectionItem?
    @State private var deleting: CollectionItem?
    @State private var errorMessage: String?

    private enum PromptAction {
        case newAlbum, newFolder
        case rename(CollectionItem)
    }

    private var filtered: [CollectionItem] {
        search.isEmpty ? items : items.filter { $0.title.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        List {
            if !library.hasAccess {
                PhotoAccessView().listRowBackground(Color.clear)
            } else if loaded && items.isEmpty {
                ContentUnavailableView {
                    Label(folderID == nil ? "No Albums Yet" : "Empty Folder", systemImage: "rectangle.stack")
                } description: {
                    Text("Tap + to make an album or a folder.")
                }
                .listRowBackground(Color.clear)
            }
            ForEach(filtered) { item in
                row(item)
            }
        }
        .navigationTitle(title)
        .searchable(text: $search, prompt: "Search")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("New Album", systemImage: "plus.rectangle.on.rectangle") {
                        promptAction = .newAlbum
                        prompt = NamePrompt(title: "New Album", message: "Enter a name for this album.", actionTitle: "Create")
                    }
                    Button("New Folder", systemImage: "folder.badge.plus") {
                        promptAction = .newFolder
                        prompt = NamePrompt(title: "New Folder", message: "Folders hold albums and other folders.", actionTitle: "Create")
                    }
                } label: {
                    Label("Add", systemImage: "plus")
                }
                .disabled(!library.hasAccess)
                .accessibilityIdentifier("addCollectionMenu")
            }
        }
        .task(id: library.changeCount) { await load() }
        .namePrompt($prompt) { name in Task { await submit(name) } }
        .sheet(item: $moving) { item in
            FolderPickerSheet(moving: item) { destination in
                Task { await perform { try await PhotoKit.move(item.collection, to: destination) } }
            }
        }
        .confirmationDialog(
            deleting.map { "Delete “\($0.title)”?" } ?? "",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible,
            presenting: deleting
        ) { item in
            Button(item.kind == .folder ? "Delete Folder" : "Delete Album", role: .destructive) {
                Task { await perform { try await PhotoKit.delete(item.collection) } }
            }
        } message: { item in
            Text(item.kind == .folder
                 ? "The folder and the albums in it are deleted. Your photos stay in your library."
                 : "The album is deleted. Its photos stay in your library.")
        }
        .errorAlert($errorMessage)
    }

    private func row(_ item: CollectionItem) -> some View {
        let route: Route = item.kind == .folder ? .folder(id: item.id, title: item.title) : .album(id: item.id, title: item.title)
        return NavigationLink(value: route) {
            HStack(spacing: 12) {
                CollectionThumbnail(collection: item.collection)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                    Text(item.kind == .folder ? "\(item.count) \(item.count == 1 ? "item" : "items")" : "\(item.count.formatted()) \(item.count == 1 ? "photo" : "photos")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityLabel("\(item.kind == .folder ? "Folder" : "Album") \(item.title), \(item.count) \(item.kind == .folder ? "items" : "photos")")
        .accessibilityIdentifier("collection-\(item.title)")
        .contextMenu { actions(for: item) }
        .swipeActions(edge: .trailing) {
            if item.collection.canPerform(.delete) {
                Button("Delete", systemImage: "trash", role: .destructive) { deleting = item }
            }
            Button("Move", systemImage: "folder") { moving = item }
                .tint(.indigo)
        }
        .swipeActions(edge: .leading) {
            if item.collection.canPerform(.rename) {
                Button("Rename", systemImage: "pencil") { startRename(item) }
                    .tint(.orange)
            }
        }
        .accessibilityActions { actions(for: item) }
    }

    @ViewBuilder
    private func actions(for item: CollectionItem) -> some View {
        if item.collection.canPerform(.rename) {
            Button("Rename", systemImage: "pencil") { startRename(item) }
        }
        Button("Move to Folder", systemImage: "folder") { moving = item }
        if item.collection.canPerform(.delete) {
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = item }
        }
    }

    private func startRename(_ item: CollectionItem) {
        promptAction = .rename(item)
        prompt = NamePrompt(title: "Rename", message: "Enter a new name for “\(item.title)”.", actionTitle: "Rename", text: item.title)
    }

    private func load() async {
        guard library.hasAccess else { return }
        let folderID = folderID
        items = await Task.detached(priority: .userInitiated) {
            PhotoKit.children(of: folderID.flatMap(PhotoKit.folder(withID:)))
        }.value
        loaded = true
    }

    private func submit(_ name: String) async {
        let parent = folderID.flatMap(PhotoKit.folder(withID:))
        switch promptAction {
        case .newAlbum:
            await perform { try await PhotoKit.createAlbum(named: name, in: parent) }
        case .newFolder:
            await perform { try await PhotoKit.createFolder(named: name, in: parent) }
        case .rename(let item):
            await perform { try await PhotoKit.rename(item.collection, to: name) }
        }
    }

    private func perform(_ change: () async throws -> some Any) async {
        do {
            _ = try await change()
            Haptics.success()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Pick a folder to move an album or folder into.
private struct FolderPickerSheet: View {
    let moving: CollectionItem
    let onPick: (PHCollectionList?) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            FolderPickerList(folder: nil, moving: moving, onPick: pick)
                .navigationDestination(for: FolderRef.self) { folder in
                    FolderPickerList(folder: folder, moving: moving, onPick: pick)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
        }
    }

    private func pick(_ folder: PHCollectionList?) {
        onPick(folder)
        dismiss()
    }
}

private struct FolderPickerList: View {
    let folder: FolderRef?
    let moving: CollectionItem
    let onPick: (PHCollectionList?) -> Void

    @State private var folders: [CollectionItem] = []

    var body: some View {
        List {
            Section {
                Button {
                    onPick(folder.flatMap { PhotoKit.folder(withID: $0.id) })
                } label: {
                    Label(folder == nil ? "Move to Top Level" : "Move Here", systemImage: "arrow.down.to.line")
                        .font(.headline)
                }
                .accessibilityIdentifier("moveHereButton")
            } footer: {
                Text("Moving “\(moving.title)”. Open a folder to move it inside.")
            }
            Section("Folders") {
                if folders.isEmpty {
                    Text("No folders here.").foregroundStyle(.secondary)
                }
                ForEach(folders) { item in
                    NavigationLink(value: FolderRef(id: item.id, title: item.title)) {
                        Label(item.title, systemImage: "folder.fill")
                    }
                }
            }
        }
        .navigationTitle(folder?.title ?? "Move To")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let folderID = folder?.id
            let movingID = moving.id
            folders = await Task.detached(priority: .userInitiated) {
                // A folder can't go inside itself, so hide the one being moved.
                PhotoKit.children(of: folderID.flatMap(PhotoKit.folder(withID:)))
                    .filter { $0.kind == .folder && $0.id != movingID }
            }.value
        }
    }
}
