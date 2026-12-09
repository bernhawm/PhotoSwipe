//
//  PhotoKit.swift
//  PhotoSwipe2
//
//  Every read and write against the iPhone photo library goes through here.
//  Reads are synchronous; call them off the main thread for big libraries.
//

import Photos

enum PhotoKitError: LocalizedError {
    case albumNotFound
    case folderNotFound
    case notAllowed

    var errorDescription: String? {
        switch self {
        case .albumNotFound: "That album no longer exists."
        case .folderNotFound: "That folder no longer exists."
        case .notAllowed: "Photos doesn't allow changing this item."
        }
    }
}

/// An album or folder in the person's library.
struct CollectionItem: Identifiable, Hashable {
    enum Kind: Hashable { case folder, album }

    let id: String
    let title: String
    let kind: Kind
    /// Photos in an album, or albums and folders in a folder.
    let count: Int
    let collection: PHCollection
}

enum PhotoKit {
    // MARK: - Fetching photos

    static func assets(for scope: ReviewScope, order: ReviewOrder) -> [PHAsset] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: order == .oldestFirst)]
        let image = PHAssetMediaType.image.rawValue
        let video = PHAssetMediaType.video.rawValue

        let result: PHFetchResult<PHAsset>
        switch scope {
        case .everything, .onThisDay, .month:
            var predicate = NSPredicate(format: "mediaType == %d OR mediaType == %d", image, video)
            if case .month(let key) = scope {
                let range = key.dateRange()
                predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                    predicate,
                    NSPredicate(format: "creationDate >= %@ AND creationDate < %@", range.lowerBound as NSDate, range.upperBound as NSDate),
                ])
            }
            options.predicate = predicate
            result = PHAsset.fetchAssets(with: options)
        case .photos:
            options.predicate = NSPredicate(format: "mediaType == %d", image)
            result = PHAsset.fetchAssets(with: options)
        case .videos:
            options.predicate = NSPredicate(format: "mediaType == %d", video)
            result = PHAsset.fetchAssets(with: options)
        case .screenshots:
            options.predicate = NSPredicate(format: "mediaType == %d AND (mediaSubtypes & %d) != 0", image, PHAssetMediaSubtype.photoScreenshot.rawValue)
            result = PHAsset.fetchAssets(with: options)
        case .livePhotos:
            options.predicate = NSPredicate(format: "mediaType == %d AND (mediaSubtypes & %d) != 0", image, PHAssetMediaSubtype.photoLive.rawValue)
            result = PHAsset.fetchAssets(with: options)
        case .selfies:
            guard let album = smartAlbum(.smartAlbumSelfPortraits) else { return [] }
            result = PHAsset.fetchAssets(in: album, options: options)
        case .longVideos:
            options.predicate = NSPredicate(format: "mediaType == %d AND duration >= %f", video, SmartCategory.longVideoSeconds)
            result = PHAsset.fetchAssets(with: options)
        case .category(let category):
            guard let album = smartAlbum(category.albumSubtype) else { return [] }
            result = PHAsset.fetchAssets(in: album, options: options)
        case .album(let id, _):
            guard let album = album(withID: id) else { return [] }
            result = PHAsset.fetchAssets(in: album, options: options)
        }

        var assets: [PHAsset] = []
        assets.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in assets.append(asset) }

        if case .onThisDay = scope {
            let today = Date()
            assets = assets.filter { $0.creationDate.map { DateRules.isOnThisDay($0, today: today) } ?? false }
        }
        if order == .random { assets.shuffle() }
        return assets
    }

    /// Photos by ID, in the order given. IDs that no longer exist are skipped.
    static func assets(withIDs ids: [String]) -> [PHAsset] {
        guard !ids.isEmpty else { return [] }
        let result = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        var byID: [String: PHAsset] = [:]
        result.enumerateObjects { asset, _, _ in byID[asset.localIdentifier] = asset }
        return ids.compactMap { byID[$0] }
    }

    /// A light record of every photo and video, for counting what's left to review.
    static func librarySnapshot() -> [AssetInfo] {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "mediaType == %d OR mediaType == %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
        let result = PHAsset.fetchAssets(with: options)
        let selfies = selfieIDs()
        let categoryIDs = SmartCategory.allCases.map { category in
            (category, smartAlbum(category.albumSubtype).map(ids(in:)) ?? [])
        }.filter { !$0.1.isEmpty }
        var infos: [AssetInfo] = []
        infos.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            infos.append(AssetInfo(
                id: asset.localIdentifier,
                date: asset.creationDate,
                kind: asset.mediaType == .video ? .video : .photo,
                isScreenshot: asset.mediaSubtypes.contains(.photoScreenshot),
                isLivePhoto: asset.mediaSubtypes.contains(.photoLive),
                isSelfie: selfies.contains(asset.localIdentifier),
                duration: asset.duration,
                categories: Set(categoryIDs.filter { $0.1.contains(asset.localIdentifier) }.map(\.0))
            ))
        }
        return infos
    }

    static func selfieIDs() -> Set<String> {
        guard let album = smartAlbum(.smartAlbumSelfPortraits) else { return [] }
        return ids(in: album)
    }

    /// IDs of every photo that's in at least one of the person's own albums.
    /// One pass over each album, instead of checking every album for every photo.
    static func idsInUserAlbums() -> Set<String> {
        var ids = Set<String>()
        let albums = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: nil)
        albums.enumerateObjects { album, _, _ in
            PHAsset.fetchAssets(in: album, options: nil).enumerateObjects { asset, _, _ in
                ids.insert(asset.localIdentifier)
            }
        }
        return ids
    }

    /// Titles of the person's albums that contain a photo.
    static func albumTitles(containing asset: PHAsset) -> [String] {
        var titles: [String] = []
        PHAssetCollection.fetchAssetCollectionsContaining(asset, with: .album, options: nil).enumerateObjects { album, _, _ in
            if let title = album.localizedTitle { titles.append(title) }
        }
        return titles
    }

    static func allExistingIDs() -> Set<String> {
        var ids = Set<String>()
        PHAsset.fetchAssets(with: nil).enumerateObjects { asset, _, _ in ids.insert(asset.localIdentifier) }
        return ids
    }

    /// How much space a photo or video takes, including Live Photo videos and edits.
    static func fileSize(of asset: PHAsset) -> Int64 {
        PHAssetResource.assetResources(for: asset).reduce(Int64(0)) { total, resource in
            total + ((resource.value(forKey: "fileSize") as? NSNumber)?.int64Value ?? 0)
        }
    }

    static func fileSize(of assets: [PHAsset]) -> Int64 {
        assets.reduce(Int64(0)) { $0 + fileSize(of: $1) }
    }

    private static func smartAlbum(_ subtype: PHAssetCollectionSubtype) -> PHAssetCollection? {
        PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: subtype, options: nil).firstObject
    }

    private static func ids(in collection: PHAssetCollection) -> Set<String> {
        var ids = Set<String>()
        PHAsset.fetchAssets(in: collection, options: nil).enumerateObjects { asset, _, _ in ids.insert(asset.localIdentifier) }
        return ids
    }

    // MARK: - Changing photos

    /// Moves photos to Recently Deleted. iOS asks the person to confirm first;
    /// if they cancel, this throws and nothing is deleted.
    static func delete(_ assets: [PHAsset]) async throws {
        guard !assets.isEmpty else { return }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        }
    }

    static func setFavorite(_ asset: PHAsset, _ isFavorite: Bool) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest(for: asset).isFavorite = isFavorite
        }
    }

    static func add(_ assets: [PHAsset], toAlbumID id: String) async throws {
        guard let album = album(withID: id) else { throw PhotoKitError.albumNotFound }
        guard album.canPerform(.addContent) else { throw PhotoKitError.notAllowed }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCollectionChangeRequest(for: album)?.addAssets(assets as NSArray)
        }
    }

    static func remove(_ assets: [PHAsset], fromAlbumID id: String) async throws {
        guard let album = album(withID: id) else { throw PhotoKitError.albumNotFound }
        guard album.canPerform(.removeContent) else { throw PhotoKitError.notAllowed }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCollectionChangeRequest(for: album)?.removeAssets(assets as NSArray)
        }
    }

    // MARK: - Albums and folders

    static func album(withID id: String) -> PHAssetCollection? {
        PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [id], options: nil).firstObject
    }

    static func folder(withID id: String) -> PHCollectionList? {
        PHCollectionList.fetchCollectionLists(withLocalIdentifiers: [id], options: nil).firstObject
    }

    static func albumExists(_ id: String) -> Bool { album(withID: id) != nil }

    /// Every album the person can add photos to, by title.
    static func userAlbums() -> [PHAssetCollection] {
        var albums: [PHAssetCollection] = []
        PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: nil).enumerateObjects { album, _, _ in
            albums.append(album)
        }
        return albums
    }

    /// The folders and albums inside a folder, or at the top level when `folder` is nil.
    /// Folders come first, then albums, each sorted by title the way Finder does.
    static func children(of folder: PHCollectionList?) -> [CollectionItem] {
        let result = folder.map { PHCollection.fetchCollections(in: $0, options: nil) }
            ?? PHCollectionList.fetchTopLevelUserCollections(with: nil)
        var folders: [CollectionItem] = []
        var albums: [CollectionItem] = []
        result.enumerateObjects { collection, _, _ in
            if let list = collection as? PHCollectionList {
                folders.append(CollectionItem(
                    id: list.localIdentifier,
                    title: list.localizedTitle ?? "Untitled Folder",
                    kind: .folder,
                    count: PHCollection.fetchCollections(in: list, options: nil).count,
                    collection: list
                ))
            } else if let album = collection as? PHAssetCollection, album.assetCollectionType == .album {
                albums.append(CollectionItem(
                    id: album.localIdentifier,
                    title: album.localizedTitle ?? "Untitled Album",
                    kind: .album,
                    count: PHAsset.fetchAssets(in: album, options: nil).count,
                    collection: album
                ))
            }
        }
        let byTitle: (CollectionItem, CollectionItem) -> Bool = {
            $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
        return folders.sorted(by: byTitle) + albums.sorted(by: byTitle)
    }

    /// The folder a collection is in, or nil at the top level.
    static func parentFolder(of collection: PHCollection) -> PHCollectionList? {
        PHCollectionList.fetchCollectionListsContaining(collection, options: nil).firstObject
    }

    /// True if `folder` is `collection` itself or anywhere inside it. A folder can't be moved into itself.
    static func isFolder(_ folder: PHCollectionList, inside collection: PHCollection) -> Bool {
        var current: PHCollectionList? = folder
        while let item = current {
            if item.localIdentifier == collection.localIdentifier { return true }
            current = parentFolder(of: item)
        }
        return false
    }

    /// The newest photo in an album, for its thumbnail.
    static func keyAsset(in album: PHAssetCollection) -> PHAsset? {
        if let key = PHAsset.fetchKeyAssets(in: album, options: nil)?.firstObject { return key }
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.fetchLimit = 1
        return PHAsset.fetchAssets(in: album, options: options).firstObject
    }

    /// Creates an album, inside a folder if one is given, and returns its ID.
    @discardableResult
    static func createAlbum(named title: String, in folder: PHCollectionList?) async throws -> String {
        let placeholderID = IDBox()
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: title)
            let placeholder = request.placeholderForCreatedAssetCollection
            placeholderID.value = placeholder.localIdentifier
            if let folder {
                PHCollectionListChangeRequest(for: folder)?.addChildCollections([placeholder] as NSArray)
            }
        }
        guard let id = placeholderID.value else { throw PhotoKitError.albumNotFound }
        return id
    }

    @discardableResult
    static func createFolder(named title: String, in parent: PHCollectionList?) async throws -> String {
        let placeholderID = IDBox()
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHCollectionListChangeRequest.creationRequestForCollectionList(withTitle: title)
            let placeholder = request.placeholderForCreatedCollectionList
            placeholderID.value = placeholder.localIdentifier
            if let parent {
                PHCollectionListChangeRequest(for: parent)?.addChildCollections([placeholder] as NSArray)
            }
        }
        guard let id = placeholderID.value else { throw PhotoKitError.folderNotFound }
        return id
    }

    static func rename(_ collection: PHCollection, to title: String) async throws {
        guard collection.canPerform(.rename) else { throw PhotoKitError.notAllowed }
        try await PHPhotoLibrary.shared().performChanges {
            if let album = collection as? PHAssetCollection {
                PHAssetCollectionChangeRequest(for: album)?.title = title
            } else if let folder = collection as? PHCollectionList {
                PHCollectionListChangeRequest(for: folder)?.title = title
            }
        }
    }

    /// Deletes an album or folder. The photos stay in the library.
    /// Deleting a folder also deletes the albums inside it, as in the Photos app.
    static func delete(_ collection: PHCollection) async throws {
        guard collection.canPerform(.delete) else { throw PhotoKitError.notAllowed }
        try await PHPhotoLibrary.shared().performChanges {
            if let album = collection as? PHAssetCollection {
                PHAssetCollectionChangeRequest.deleteAssetCollections([album] as NSArray)
            } else if let folder = collection as? PHCollectionList {
                PHCollectionListChangeRequest.deleteCollectionLists([folder] as NSArray)
            }
        }
    }

    /// Moves an album or folder into another folder, or to the top level when `destination` is nil.
    static func move(_ collection: PHCollection, to destination: PHCollectionList?) async throws {
        let source = parentFolder(of: collection)
        guard source?.localIdentifier != destination?.localIdentifier else { return }
        if let destination, isFolder(destination, inside: collection) { throw PhotoKitError.notAllowed }
        let topLevel = PHCollectionList.fetchTopLevelUserCollections(with: nil)
        try await PHPhotoLibrary.shared().performChanges {
            let items = [collection] as NSArray
            if let source {
                PHCollectionListChangeRequest(for: source)?.removeChildCollections(items)
            } else {
                PHCollectionListChangeRequest(forTopLevelCollectionListUserCollections: topLevel)?.removeChildCollections(items)
            }
            if let destination {
                PHCollectionListChangeRequest(for: destination)?.addChildCollections(items)
            } else {
                PHCollectionListChangeRequest(forTopLevelCollectionListUserCollections: topLevel)?.addChildCollections(items)
            }
        }
    }
}

/// Carries a new item's ID out of a PhotoKit change block.
private final class IDBox: @unchecked Sendable {
    var value: String?
}

extension SmartCategory {
    /// The Photos smart album this category comes from.
    var albumSubtype: PHAssetCollectionSubtype {
        switch self {
        case .portraits: .smartAlbumDepthEffect
        case .panoramas: .smartAlbumPanoramas
        case .bursts: .smartAlbumBursts
        case .screenRecordings: .smartAlbumScreenRecordings
        case .slowMo: .smartAlbumSlomoVideos
        case .timeLapses: .smartAlbumTimelapses
        case .longExposures: .smartAlbumLongExposures
        case .animated: .smartAlbumAnimated
        case .raw: .smartAlbumRAW
        }
    }
}
