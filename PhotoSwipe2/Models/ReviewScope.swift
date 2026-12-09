//
//  ReviewScope.swift
//  PhotoSwipe2
//
//  Which photos a swipe session goes through, and the counts shown before starting.
//

import Foundation

enum ReviewScope: Hashable, Identifiable, Sendable {
    case everything
    case photos
    case videos
    case screenshots
    case selfies
    case livePhotos
    case onThisDay
    case longVideos
    case category(SmartCategory)
    case month(MonthKey)
    case album(id: String, title: String)

    static let quickScopes: [ReviewScope] = [.everything, .photos, .videos, .screenshots, .selfies, .livePhotos, .onThisDay]
    /// Shown under "More Categories", only when the library has some.
    static let moreScopes: [ReviewScope] = [.longVideos] + SmartCategory.allCases.map { .category($0) }
    /// Every scope counted up front for the setup screen (months are counted separately).
    static let countedScopes = quickScopes + moreScopes

    var id: String {
        switch self {
        case .everything: "everything"
        case .photos: "photos"
        case .videos: "videos"
        case .screenshots: "screenshots"
        case .selfies: "selfies"
        case .livePhotos: "livePhotos"
        case .onThisDay: "onThisDay"
        case .longVideos: "longVideos"
        case .category(let category): "category-\(category.rawValue)"
        case .month(let key): "month-\(key.id)"
        case .album(let id, _): "album-\(id)"
        }
    }

    var title: String {
        switch self {
        case .everything: "Everything"
        case .photos: "Photos Only"
        case .videos: "Videos"
        case .screenshots: "Screenshots"
        case .selfies: "Selfies"
        case .livePhotos: "Live Photos"
        case .onThisDay: "On This Day"
        case .longVideos: "Long Videos"
        case .category(let category): category.title
        case .month(let key): key.title()
        case .album(_, let title): title
        }
    }

    var systemImage: String {
        switch self {
        case .everything: "photo.stack"
        case .photos: "photo"
        case .videos: "video"
        case .screenshots: "camera.viewfinder"
        case .selfies: "person.crop.square"
        case .livePhotos: "livephoto"
        case .onThisDay: "calendar.badge.clock"
        case .longVideos: "film"
        case .category(let category): category.systemImage
        case .month: "calendar"
        case .album: "rectangle.stack"
        }
    }
}

/// Kinds of photo that Photos already sorts into its own smart albums.
enum SmartCategory: String, CaseIterable, Hashable, Sendable {
    case portraits, panoramas, bursts, screenRecordings, slowMo, timeLapses, longExposures, animated, raw

    /// Videos at least this long count as Long Videos: usually the biggest files.
    static let longVideoSeconds: TimeInterval = 60

    var title: String {
        switch self {
        case .portraits: "Portraits"
        case .panoramas: "Panoramas"
        case .bursts: "Bursts"
        case .screenRecordings: "Screen Recordings"
        case .slowMo: "Slo-mo"
        case .timeLapses: "Time-lapse"
        case .longExposures: "Long Exposures"
        case .animated: "Animated (GIFs)"
        case .raw: "RAW"
        }
    }

    var systemImage: String {
        switch self {
        case .portraits: "cube"
        case .panoramas: "pano"
        case .bursts: "square.stack.3d.down.right"
        case .screenRecordings: "record.circle"
        case .slowMo: "slowmo"
        case .timeLapses: "timelapse"
        case .longExposures: "plusminus.circle"
        case .animated: "square.stack.3d.forward.dottedline"
        case .raw: "r.square"
        }
    }
}

/// The bits of a photo needed to count what's left to review.
struct AssetInfo: Equatable, Sendable {
    enum Kind: Sendable { case photo, video }

    let id: String
    let date: Date?
    let kind: Kind
    var isScreenshot = false
    var isLivePhoto = false
    var isSelfie = false
    var duration: TimeInterval = 0
    var categories: Set<SmartCategory> = []

    func matches(_ scope: ReviewScope, today: Date = Date(), calendar: Calendar = .current) -> Bool {
        switch scope {
        case .everything: true
        case .photos: kind == .photo
        case .videos: kind == .video
        case .screenshots: isScreenshot
        case .selfies: isSelfie
        case .livePhotos: isLivePhoto
        case .onThisDay: date.map { DateRules.isOnThisDay($0, today: today, calendar: calendar) } ?? false
        case .longVideos: kind == .video && duration >= SmartCategory.longVideoSeconds
        case .category(let category): categories.contains(category)
        case .month(let key): date.map { MonthKey(date: $0, calendar: calendar) == key } ?? false
        case .album: false
        }
    }
}

struct ScopeCount: Equatable, Sendable {
    var total = 0
    var remaining = 0
}

/// How many photos each scope has, and how many of those haven't been reviewed yet.
struct LibrarySummary: Equatable, Sendable {
    var scopes: [ReviewScope: ScopeCount] = [:]
    var months: [MonthKey: ScopeCount] = [:]

    var sortedMonths: [MonthKey] { months.keys.sorted(by: >) }

    func count(for scope: ReviewScope) -> ScopeCount {
        if case .month(let key) = scope { return months[key] ?? ScopeCount() }
        return scopes[scope] ?? ScopeCount()
    }

    static func build(
        from infos: [AssetInfo],
        reviewed: Set<String>,
        today: Date = Date(),
        calendar: Calendar = .current
    ) -> LibrarySummary {
        var summary = LibrarySummary()
        for scope in ReviewScope.countedScopes { summary.scopes[scope] = ScopeCount() }
        for info in infos {
            let isLeft = !reviewed.contains(info.id)
            for scope in ReviewScope.countedScopes where info.matches(scope, today: today, calendar: calendar) {
                summary.scopes[scope, default: ScopeCount()].total += 1
                if isLeft { summary.scopes[scope, default: ScopeCount()].remaining += 1 }
            }
            if let date = info.date {
                let key = MonthKey(date: date, calendar: calendar)
                summary.months[key, default: ScopeCount()].total += 1
                if isLeft { summary.months[key, default: ScopeCount()].remaining += 1 }
            }
        }
        return summary
    }
}
