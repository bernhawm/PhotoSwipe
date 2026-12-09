//
//  PhotoSwipe2Tests.swift
//  PhotoSwipe2Tests
//
//  Unit tests for the logic that doesn't need a photo library.
//

import CoreGraphics
import Foundation
import Testing
@testable import PhotoSwipe2

// MARK: - Swipe directions

struct SwipeDirectionTests {
    @Test(arguments: [
        (CGSize(width: -150, height: 0), SwipeDirection.left),
        (CGSize(width: 150, height: 0), .right),
        (CGSize(width: 0, height: -150), .up),
        (CGSize(width: 0, height: 150), .down),
    ])
    func straightSwipes(translation: CGSize, expected: SwipeDirection) {
        #expect(SwipeDirection.resolve(translation: translation) == expected)
    }

    @Test func shortDragDoesNothing() {
        #expect(SwipeDirection.resolve(translation: CGSize(width: 60, height: -40)) == nil)
    }

    @Test func dominantAxisWins() {
        // Mostly sideways with some upward drift is still a sideways swipe (1.2 sent this to "up" or "right" inconsistently).
        #expect(SwipeDirection.resolve(translation: CGSize(width: 160, height: -120)) == .right)
        // Mostly upward with some sideways drift is up, even though it's past the sideways threshold.
        #expect(SwipeDirection.resolve(translation: CGSize(width: 115, height: -200)) == .up)
    }

    @Test func quickFlickCounts() {
        let flick = SwipeDirection.resolve(translation: CGSize(width: -40, height: 5), predictedEnd: CGSize(width: -400, height: 10))
        #expect(flick == .left)
    }

    @Test func flickAgainstTheDragDoesNotCount() {
        let flick = SwipeDirection.resolve(translation: CGSize(width: 40, height: 0), predictedEnd: CGSize(width: -400, height: 0))
        #expect(flick == nil)
    }

    @Test func progressReportsDirectionAndAmount() throws {
        let result = try #require(SwipeDirection.progress(translation: CGSize(width: -55, height: 0)))
        #expect(result.direction == .left)
        #expect(abs(result.amount - 0.5) < 0.001)
        #expect(SwipeDirection.progress(translation: CGSize(width: 3, height: 2)) == nil)
    }

    @Test func offscreenOffsetsLeaveTheScreen() {
        let size = CGSize(width: 300, height: 500)
        #expect(SwipeDirection.left.offscreenOffset(for: size).width < -300)
        #expect(SwipeDirection.up.offscreenOffset(for: size).height < -500)
    }
}

struct CleanActionTests {
    @Test func defaultMapping() {
        #expect(CleanAction.forDirection(.left, swapped: false) == .delete)
        #expect(CleanAction.forDirection(.right, swapped: false) == .keep)
        #expect(CleanAction.forDirection(.up, swapped: false) == .favorite)
        #expect(CleanAction.forDirection(.down, swapped: false) == .skip)
    }

    @Test func swappedMapping() {
        #expect(CleanAction.forDirection(.left, swapped: true) == .keep)
        #expect(CleanAction.forDirection(.right, swapped: true) == .delete)
        #expect(CleanAction.forDirection(.up, swapped: true) == .favorite)
    }

    @Test(arguments: [false, true])
    func directionRoundTrips(swapped: Bool) {
        for action in CleanAction.allCases {
            #expect(CleanAction.forDirection(action.direction(swapped: swapped), swapped: swapped) == action)
        }
    }
}

// MARK: - Queue

struct ReviewQueueTests {
    @Test func advancesAndFinishes() {
        var queue = ReviewQueue<String, Int>(["a", "b"])
        #expect(queue.current == "a")
        #expect(queue.remaining == 2)
        queue.advance(with: 1)
        #expect(queue.current == "b")
        queue.advance(with: 2)
        #expect(queue.isFinished)
        #expect(queue.current == nil)
        queue.advance(with: 3) // ignored past the end
        #expect(queue.history.count == 2)
    }

    @Test func undoIsUnlimited() throws {
        var queue = ReviewQueue<String, Int>(["a", "b", "c"])
        queue.advance(with: 1)
        queue.advance(with: 2)
        queue.advance(with: 3)
        let undoneLast = queue.undo()
        let last = try #require(undoneLast)
        #expect(last.item == "c" && last.outcome == 3)
        _ = queue.undo()
        let undoneFirst = queue.undo()
        let first = try #require(undoneFirst)
        #expect(first.item == "a" && first.outcome == 1)
        #expect(queue.current == "a")
        #expect(queue.undo() == nil)
        #expect(!queue.canUndo)
    }

    @Test func upcomingForPreloading() {
        var queue = ReviewQueue<Int, Bool>([1, 2, 3, 4, 5])
        #expect(Array(queue.upcoming(2)) == [2, 3])
        queue.jump(to: 4)
        #expect(queue.upcoming(3).isEmpty)
        queue.jump(to: 99)
        #expect(queue.isFinished)
    }

    @Test func emptyQueue() {
        let queue = ReviewQueue<String, Int>()
        #expect(queue.isEmpty && queue.isFinished && queue.current == nil)
    }
}

// MARK: - Slot queue (several photos on screen)

struct SlotQueueTests {
    @Test func fillsSlotsAndRefillsOnlyTheOneDecided() {
        var queue = SlotQueue<String, Int>(["a", "b", "c", "d", "e"], slotCount: 2)
        #expect(queue.slots == ["a", "b"])
        #expect(queue.remaining == 5)
        #expect(queue.upcoming(2) == ["c", "d"])
        queue.resolve(slot: 1, with: 1)
        #expect(queue.slots == ["a", "c"])
        queue.resolve(slot: 0, with: 2)
        #expect(queue.slots == ["d", "c"])
        #expect(queue.reviewedCount == 2)
        #expect(queue.remaining == 3)
    }

    @Test func emptySlotsWhenQueueRunsOut() {
        var queue = SlotQueue<String, Int>(["a", "b", "c"], slotCount: 4)
        #expect(queue.slots == ["a", "b", "c", nil])
        queue.resolve(slot: 1, with: 1)
        #expect(queue.slots == ["a", nil, "c", nil])
        #expect(queue.resolve(slot: 1, with: 1) == nil) // nothing there
        queue.resolve(slot: 0, with: 1)
        queue.resolve(slot: 2, with: 1)
        #expect(queue.isFinished)
    }

    @Test func undoPutsPhotoBackWhereItWas() throws {
        var queue = SlotQueue<String, Int>(["a", "b", "c", "d"], slotCount: 2)
        queue.resolve(slot: 1, with: 7) // b -> c
        queue.resolve(slot: 0, with: 8) // a -> d
        let undoneLast = queue.undo()
        let undone = try #require(undoneLast)
        #expect(undone.item == "a" && undone.outcome == 8)
        #expect(queue.slots == ["a", "c"])
        #expect(queue.upcoming(1) == ["d"])
        _ = queue.undo()
        #expect(queue.slots == ["a", "b"])
        #expect(queue.upcoming(2) == ["c", "d"])
        #expect(!queue.canUndo)
    }

    @Test func singleSlotBehavesLikeAPlainQueue() {
        var queue = SlotQueue<Int, Bool>([1, 2, 3])
        queue.resolve(slot: 0, with: true)
        queue.resolve(slot: 0, with: false)
        #expect(queue.slots == [3])
        _ = queue.undo()
        #expect(queue.slots == [2])
        #expect(queue.upcoming(1) == [3])
    }

    @Test func resizeKeepsOrderAndUndoStillWorks() throws {
        var queue = SlotQueue<String, Int>(["a", "b", "c", "d", "e", "f"], slotCount: 4)
        queue.resolve(slot: 3, with: 1) // d -> e
        queue.resize(to: 1)
        #expect(queue.slots == ["a"])
        #expect(queue.upcoming(4) == ["b", "c", "e", "f"])
        // e (d's replacement) is off screen now; d still comes back.
        let undoneLast = queue.undo()
        let undone = try #require(undoneLast)
        #expect(undone.item == "d")
        #expect(queue.slots == ["d"])
        #expect(queue.upcoming(5) == ["a", "e", "b", "c", "f"])
        #expect(queue.remaining == 6)
        queue.resize(to: 4)
        #expect(queue.slots.compactMap { $0 }.count == 4)
        #expect(queue.remaining == 6)
    }

    @Test func emptyQueue() {
        let queue = SlotQueue<String, Int>(slotCount: 2)
        #expect(queue.isEmpty && queue.isFinished)
        #expect(queue.slots == [nil, nil])
    }
}

// MARK: - Review log

struct ReviewLogTests {
    @Test func recordsAreRememberedPerMode() {
        var log = ReviewLog()
        log.record("a", .kept, in: .clean)
        #expect(log.isReviewed("a", in: .clean))
        #expect(!log.isReviewed("a", in: .sort))
        log.record("a", .sorted, in: .sort, albumID: "album1")
        #expect(log.sort["a"]?.albumID == "album1")
        #expect(log.stats.reviewed == 1)
        #expect(log.stats.sorted == 1)
    }

    @Test func swipingAgainDoesNotDoubleCount() {
        var log = ReviewLog()
        log.record("a", .kept, in: .clean)
        log.record("a", .favorited, in: .clean)
        #expect(log.stats.reviewed == 1)
        #expect(log.clean["a"]?.decision == .favorited)
    }

    @Test func pendingDeletionListFollowsDecisions() {
        var log = ReviewLog()
        log.record("a", .pendingDelete, in: .clean)
        log.record("b", .pendingDelete, in: .clean)
        log.record("a", .pendingDelete, in: .clean)
        #expect(log.pendingDeletion == ["a", "b"])
        log.record("a", .kept, in: .clean)
        #expect(log.pendingDeletion == ["b"])
    }

    @Test func undoForgetsEverything() {
        var log = ReviewLog()
        log.record("a", .pendingDelete, in: .clean)
        log.undo("a", in: .clean)
        #expect(!log.isReviewed("a", in: .clean))
        #expect(log.pendingDeletion.isEmpty)
        #expect(log.stats.reviewed == 0)
        log.undo("missing", in: .clean)
        #expect(log.stats.reviewed == 0)
    }

    @Test func keepInsteadMovesOffDeleteList() {
        var log = ReviewLog()
        log.record("a", .pendingDelete, in: .clean)
        log.record("b", .pendingDelete, in: .clean)
        log.keepInstead(["a"])
        #expect(log.pendingDeletion == ["b"])
        #expect(log.clean["a"]?.decision == .kept)
    }

    @Test func confirmDeletedUpdatesStats() {
        var log = ReviewLog()
        log.record("a", .pendingDelete, in: .clean)
        log.confirmDeleted(["a", "b"], bytes: 5_000_000)
        #expect(log.pendingDeletion.isEmpty)
        #expect(log.stats.deleted == 2)
        #expect(log.stats.bytesFreed == 5_000_000)
        #expect(log.stats.reviewed == 2)
        #expect(log.clean["b"]?.decision == .deleted)
    }

    @Test func resetKeepsLifetimeStats() {
        var log = ReviewLog()
        log.record("a", .pendingDelete, in: .clean)
        log.record("b", .sorted, in: .sort)
        log.reset(.clean)
        #expect(log.clean.isEmpty && log.pendingDeletion.isEmpty)
        #expect(!log.sort.isEmpty)
        #expect(log.stats.reviewed == 1)
        log.resetStats()
        #expect(log.stats == ReviewStats())
    }

    @Test func pruneDropsPhotosThatNoLongerExist() {
        var log = ReviewLog()
        log.record("gone", .kept, in: .clean)
        log.record("here", .kept, in: .clean)
        log.record("goneSorted", .sorted, in: .sort)
        log.record("gonePending", .pendingDelete, in: .clean)
        log.confirmDeleted(["deletedHere"], bytes: 1)
        log.prune(keeping: ["here"])
        #expect(Set(log.clean.keys) == ["here", "deletedHere"])
        #expect(log.sort.isEmpty)
        #expect(log.pendingDeletion.isEmpty)
    }

    @Test func encodesAndDecodes() throws {
        var log = ReviewLog()
        log.record("a", .pendingDelete, in: .clean)
        log.record("b", .sorted, in: .sort, albumID: "x")
        let data = try JSONEncoder().encode(log)
        #expect(try JSONDecoder().decode(ReviewLog.self, from: data) == log)
    }
}

// MARK: - Review store (saving to disk)

@MainActor
struct ReviewStoreTests {
    private func tempDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("PhoFlowTests-\(UUID().uuidString)", isDirectory: true)
    }

    @Test func progressSurvivesRelaunch() {
        let directory = tempDirectory()
        let store = ReviewStore(directory: directory)
        store.record("a", .kept, in: .clean)
        store.record("b", .pendingDelete, in: .clean)
        store.record("c", .sorted, in: .sort, albumID: "album")
        store.flush()

        let reopened = ReviewStore(directory: directory)
        #expect(reopened.isReviewed("a", in: .clean))
        #expect(reopened.pendingDeletion == ["b"])
        #expect(reopened.reviewedIDs(for: .sort) == ["c"])
        #expect(reopened.stats.reviewed == 2)
    }

    @Test func savesAutomaticallyAfterAShortDelay() async throws {
        let directory = tempDirectory()
        let store = ReviewStore(directory: directory)
        store.record("a", .kept, in: .clean)
        try await Task.sleep(for: .milliseconds(1200))
        #expect(ReviewStore(directory: directory).isReviewed("a", in: .clean))
    }

    @Test func migratesVersion12Data() throws {
        let suite = "PhoFlowTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(["k1", "k2"], forKey: ReviewStore.legacyKeptKey)
        defaults.set(["d1"], forKey: ReviewStore.legacyDeletedKey)
        defaults.set(7, forKey: ReviewStore.legacyIndexKey)

        let directory = tempDirectory()
        let store = ReviewStore(directory: directory, legacyDefaults: defaults)
        #expect(store.reviewedIDs(for: .clean) == ["k1", "k2", "d1"])
        #expect(store.log.clean["d1"]?.decision == .deleted)
        #expect(defaults.stringArray(forKey: ReviewStore.legacyKeptKey) == nil)
        #expect(defaults.object(forKey: ReviewStore.legacyIndexKey) == nil)

        // Migrating twice doesn't duplicate anything.
        let again = ReviewStore(directory: directory, legacyDefaults: defaults)
        #expect(again.stats.reviewed == 3)
    }

    @Test func inMemoryStoreWorksWithoutADirectory() {
        let store = ReviewStore(directory: nil)
        store.record("a", .kept, in: .clean)
        store.flush()
        #expect(store.isReviewed("a", in: .clean))
    }
}

// MARK: - Settings

@MainActor
struct SettingsStoreTests {
    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "PhoFlowSettingsTests-\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }

    @Test func defaults() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsStore(defaults: defaults)
        #expect(settings.theme == .system)
        #expect(settings.textSize == .system)
        #expect(settings.hapticsEnabled)
        #expect(settings.showActionButtons)
        #expect(!settings.swapCleanDirections)
        #expect(settings.skipPhotosInAlbums)
        #expect(settings.order == .newestFirst)
    }

    @Test func persistsChanges() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsStore(defaults: defaults)
        settings.theme = .dark
        settings.textSize = .huge
        settings.hapticsEnabled = false
        settings.swapCleanDirections = true
        settings.order = .random
        settings.setSortTarget(SortTarget(albumID: "1", title: "Family"), for: .left)

        let reopened = SettingsStore(defaults: defaults)
        #expect(reopened.theme == .dark)
        #expect(reopened.textSize == .huge)
        #expect(!reopened.hapticsEnabled)
        #expect(reopened.swapCleanDirections)
        #expect(reopened.order == .random)
        #expect(reopened.sortTarget(for: .left) == SortTarget(albumID: "1", title: "Family"))
        #expect(reopened.sortTarget(for: .right) == nil)
        #expect(!Haptics.isEnabled)
        reopened.hapticsEnabled = true
    }

    @Test func readsLegacyThemeKey() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("light", forKey: "appTheme")
        defaults.set(["A", "B", "C"], forKey: "SavedGroupNames")
        let settings = SettingsStore(defaults: defaults)
        #expect(settings.theme == .light)
        #expect(settings.legacyGroupNames == ["A", "B", "C"])
        settings.clearLegacyGroupNames()
        #expect(settings.legacyGroupNames.isEmpty)
    }

    @Test func textSizeRanges() {
        #expect(AppTextSize.system.range.contains(.accessibility5))
        #expect(AppTextSize.maximum.range.lowerBound == .accessibility3)
        #expect(AppTheme.dark.colorScheme == .dark)
        #expect(AppTheme.system.colorScheme == nil)
    }
}

// MARK: - Months, dates and counts

struct MonthKeyTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    @Test func rangeCoversTheWholeMonth() {
        let key = MonthKey(year: 2024, month: 2)
        let range = key.dateRange(calendar: calendar)
        #expect(range.contains(date(2024, 2, 29)))
        #expect(!range.contains(date(2024, 3, 1)))
        #expect(!range.contains(date(2024, 1, 31)))
    }

    @Test func decemberRollsIntoNextYear() {
        let range = MonthKey(year: 2024, month: 12).dateRange(calendar: calendar)
        #expect(range.contains(date(2024, 12, 31)))
        #expect(!range.contains(date(2025, 1, 1)))
    }

    @Test func orderingAndTitles() {
        #expect(MonthKey(year: 2023, month: 12) < MonthKey(year: 2024, month: 1))
        #expect(MonthKey(year: 2024, month: 6).id == "2024-06")
        let title = MonthKey(year: 2025, month: 6).title(calendar: calendar, locale: Locale(identifier: "en_US"))
        #expect(title == "June 2025")
    }

    @Test func onThisDay() {
        let today = date(2026, 12, 5)
        #expect(DateRules.isOnThisDay(date(2020, 12, 5), today: today, calendar: calendar))
        #expect(!DateRules.isOnThisDay(date(2026, 12, 5), today: today, calendar: calendar))
        #expect(!DateRules.isOnThisDay(date(2020, 12, 6), today: today, calendar: calendar))
    }

    @Test func librarySummaryCounts() {
        let today = date(2026, 12, 5)
        let infos = [
            AssetInfo(id: "1", date: date(2026, 11, 1), kind: .photo, isScreenshot: true),
            AssetInfo(id: "2", date: date(2026, 11, 2), kind: .video),
            AssetInfo(id: "3", date: date(2020, 12, 5), kind: .photo, isLivePhoto: true, isSelfie: true),
            AssetInfo(id: "4", date: nil, kind: .photo),
            AssetInfo(id: "5", date: nil, kind: .video, duration: 95, categories: [.slowMo]),
            AssetInfo(id: "6", date: nil, kind: .photo, categories: [.portraits, .bursts]),
        ]
        let summary = LibrarySummary.build(from: infos, reviewed: ["1"], today: today, calendar: calendar)
        #expect(summary.count(for: .everything) == ScopeCount(total: 6, remaining: 5))
        #expect(summary.count(for: .photos) == ScopeCount(total: 4, remaining: 3))
        #expect(summary.count(for: .videos) == ScopeCount(total: 2, remaining: 2))
        #expect(summary.count(for: .longVideos).total == 1)
        #expect(summary.count(for: .category(.slowMo)).total == 1)
        #expect(summary.count(for: .category(.portraits)).total == 1)
        #expect(summary.count(for: .category(.bursts)).total == 1)
        #expect(summary.count(for: .category(.panoramas)).total == 0)
        #expect(summary.count(for: .screenshots) == ScopeCount(total: 1, remaining: 0))
        #expect(summary.count(for: .selfies).total == 1)
        #expect(summary.count(for: .livePhotos).total == 1)
        #expect(summary.count(for: .onThisDay).total == 1)
        #expect(summary.count(for: .month(MonthKey(year: 2026, month: 11))) == ScopeCount(total: 2, remaining: 1))
        #expect(summary.sortedMonths == [MonthKey(year: 2026, month: 11), MonthKey(year: 2020, month: 12)])
    }

    @Test func scopeIdentifiersAreUnique() {
        let scopes = ReviewScope.countedScopes + [.month(MonthKey(year: 2024, month: 1)), .album(id: "x", title: "X")]
        #expect(Set(scopes.map(\.id)).count == scopes.count)
    }

    @Test func byteFormatting() {
        #expect(!ByteFormat.string(1_500_000).isEmpty)
        #expect(ByteFormat.string(-5) == ByteFormat.string(0))
    }
}

// MARK: - Similar photos

struct SimilarityGrouperTests {
    private struct Shot {
        let id: Int
        let seconds: TimeInterval
        let look: Int
        var date: Date? { Date(timeIntervalSince1970: seconds) }
    }

    @Test func clustersByTime() {
        let shots = [Shot(id: 1, seconds: 0, look: 0), Shot(id: 2, seconds: 30, look: 0), Shot(id: 3, seconds: 500, look: 0), Shot(id: 4, seconds: 520, look: 0), Shot(id: 5, seconds: 2000, look: 0)]
        let clusters = SimilarityGrouper.timeClusters(shots, date: \.date, window: 60)
        #expect(clusters.map { $0.map(\.id) } == [[1, 2], [3, 4]])
    }

    @Test func undatedPhotosAreNeverClustered() {
        let shots: [Date?] = [nil, nil, Date(timeIntervalSince1970: 0)]
        #expect(SimilarityGrouper.timeClusters(shots, date: { $0 }, window: 60).isEmpty)
    }

    @Test func splitsByLook() {
        let cluster = [Shot(id: 1, seconds: 0, look: 1), Shot(id: 2, seconds: 1, look: 1), Shot(id: 3, seconds: 2, look: 2), Shot(id: 4, seconds: 3, look: 3), Shot(id: 5, seconds: 4, look: 3)]
        let groups = SimilarityGrouper.split(cluster) { $0.look == $1.look }
        #expect(groups.map { $0.map(\.id) } == [[1, 2], [4, 5]])
    }

    @Test func suggestedKeeperPrefersFavoritesThenResolution() {
        typealias C = SimilarityGrouper.Candidate
        #expect(SimilarityGrouper.suggestedKeeper([C(isFavorite: false, pixelCount: 10), C(isFavorite: false, pixelCount: 20)]) == 1)
        #expect(SimilarityGrouper.suggestedKeeper([C(isFavorite: false, pixelCount: 50), C(isFavorite: true, pixelCount: 20)]) == 1)
        #expect(SimilarityGrouper.suggestedKeeper([C(isFavorite: false, pixelCount: 20), C(isFavorite: false, pixelCount: 20)]) == 0)
        #expect(SimilarityGrouper.suggestedKeeper([]) == 0)
    }
}
