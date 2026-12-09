# Graph Report - PhotoSwipe2  (2026-12-09)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 748 nodes · 1585 edges · 37 communities (33 shown, 4 thin omitted)
- Extraction: 88% EXTRACTED · 12% INFERRED · 0% AMBIGUOUS · INFERRED: 195 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `d11b78c4`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- PhotoKit
- View
- ReviewStore
- Identifiable
- ReviewLog
- SimilarScanner
- PhotoLibrary
- Foundation
- AlbumDetailView
- SettingsStore
- PhotoSwipe2UITests
- ReviewQueue
- SwipeCard
- .resolve
- SortSession
- AssetInfo
- SortSwipeView
- MonthKey
- Route
- MonthKeyTests
- ReviewScope
- SwiftUI
- PhotoSwipe2Tests.swift
- CleanAction
- .forDirection
- SwipeDirection
- .setSortTarget
- PhotoWall
- Common.swift
- ReviewSetupView
- .string
- DirectionBadge
- HomeView
- StatTile
- Phase
- ModeCard
- Kind

## God Nodes (most connected - your core abstractions)
1. `ReviewStore` - 38 edges
2. `SwipeDirection` - 37 edges
3. `ReviewScope` - 31 edges
4. `ReviewLog` - 28 edges
5. `SettingsStore` - 28 edges
6. `PhotoKit` - 26 edges
7. `CleanAction` - 23 edges
8. `SortSession` - 20 edges
9. `MonthKey` - 20 edges
10. `ReviewMode` - 20 edges

## Surprising Connections (you probably didn't know these)
- `.body` --calls--> `AlbumPickerSheet`  [INFERRED]
  PhotoSwipe2/Views/Swipe/SortSwipeView.swift → PhotoSwipe2/Views/Albums/AlbumPicker.swift
- `.body` --calls--> `AlbumPickerSheet`  [INFERRED]
  PhotoSwipe2/Views/Swipe/SortTargetsEditor.swift → PhotoSwipe2/Views/Albums/AlbumPicker.swift
- `.body` --calls--> `AlbumsView`  [INFERRED]
  PhotoSwipe2/Views/Home/RootView.swift → PhotoSwipe2/Views/Albums/AlbumsView.swift
- `.body` --calls--> `AssetFullImage`  [INFERRED]
  PhotoSwipe2/Views/Components/SwipeCard.swift → PhotoSwipe2/Views/Components/AssetViews.swift
- `.body` --calls--> `AssetPreviewSheet`  [INFERRED]
  PhotoSwipe2/Views/Albums/AlbumDetailView.swift → PhotoSwipe2/Views/Components/AssetViews.swift

## Import Cycles
- None detected.

## Communities (37 total, 4 thin omitted)

### Community 0 - "PhotoKit"
Cohesion: 0.05
Nodes (29): CollectionItem, Kind, album, folder, IDBox, PhotoKit, PhotoKitError, albumNotFound (+21 more)

### Community 1 - "View"
Cohesion: 0.06
Nodes (25): AVFoundation, AVKit, AssetImages, AssetText, ResumeOnce, AssetFullImage, .body, AssetPreviewSheet (+17 more)

### Community 2 - "ReviewStore"
Cohesion: 0.07
Nodes (13): CleanSession, .current, .next, Phase, empty, loading, ready, ReviewStore (+5 more)

### Community 3 - "Identifiable"
Cohesion: 0.05
Nodes (40): AppTextSize, extraLarge, huge, .id, large, maximum, .range, small (+32 more)

### Community 4 - "ReviewLog"
Cohesion: 0.12
Nodes (17): ReviewDecision, deleted, favorited, kept, pendingDelete, sorted, ReviewLog, ReviewMode (+9 more)

### Community 5 - "SimilarScanner"
Cohesion: 0.07
Nodes (21): ScanRange, everything, .id, .limit, recent2000, recent500, .title, SimilarGroup (+13 more)

### Community 6 - "PhotoLibrary"
Cohesion: 0.07
Nodes (14): PhotosUI, PhoFlowApp, .body, Haptics, LibraryObserver, PhotoLibrary, .hasAccess, .isDenied (+6 more)

### Community 7 - "Foundation"
Cohesion: 0.08
Nodes (11): Foundation, AppInfo, .name, .version, LaunchConfiguration, .current, SimilarityGrouper, Candidate (+3 more)

### Community 8 - "AlbumDetailView"
Cohesion: 0.11
Nodes (14): AlbumDetailView, .body, Confirmation, delete, .id, remove, .confirmTitle, PreviewItem (+6 more)

### Community 9 - "SettingsStore"
Cohesion: 0.13
Nodes (11): SettingsKeys, SettingsStore, .hapticsEnabled, .legacyGroupNames, .order, .showActionButtons, .skipPhotosInAlbums, .sortTargets (+3 more)

### Community 10 - "PhotoSwipe2UITests"
Cohesion: 0.12
Nodes (4): PhotoSwipe2UITests, PhotoSwipe2UITestsLaunchTests, .runsForEachTargetApplicationUIConfiguration, XCTest

### Community 11 - "ReviewQueue"
Cohesion: 0.16
Nodes (8): ReviewQueue, .canUndo, .current, .isEmpty, .isFinished, .remaining, .reviewedCount, Step

### Community 12 - "SwipeCard"
Cohesion: 0.21
Nodes (6): ActionButton, .body, SwipeCard, .badges, .body, SwipeLabel

### Community 14 - "SortSession"
Cohesion: 0.18
Nodes (4): SortSession, .addedCount, .current, .next

### Community 15 - "AssetInfo"
Cohesion: 0.26
Nodes (3): AssetInfo, LibrarySummary, ScopeCount

### Community 16 - "SortSwipeView"
Cohesion: 0.26
Nodes (7): SortSlot, SortSwipeView, .actionBar, .body, .directionHints, .hasTargets, .labels

### Community 17 - "MonthKey"
Cohesion: 0.22
Nodes (4): MonthKey, .id, .sortedMonths, .title

### Community 18 - "Route"
Cohesion: 0.17
Nodes (10): RootView, Route, album, clean, folder, pendingDeletion, settings, setup (+2 more)

### Community 20 - "ReviewScope"
Cohesion: 0.17
Nodes (12): ReviewScope, album, everything, .id, livePhotos, month, onThisDay, photos (+4 more)

### Community 22 - "PhotoSwipe2Tests.swift"
Cohesion: 0.20
Nodes (4): CoreGraphics, PhotoSwipe2, ReviewQueueTests, Testing

### Community 23 - "CleanAction"
Cohesion: 0.20
Nodes (10): CleanAction, delete, favorite, .id, keep, skip, .systemImage, .title (+2 more)

### Community 24 - ".forDirection"
Cohesion: 0.24
Nodes (3): .actionBar, .labels, CleanActionTests

### Community 25 - "SwipeDirection"
Cohesion: 0.20
Nodes (10): SwipeDirection, .arrowSymbol, down, .id, left, .name, right, up (+2 more)

### Community 27 - "PhotoWall"
Cohesion: 0.24
Nodes (4): .background, PhotoWall, .body, View

### Community 28 - "Common.swift"
Cohesion: 0.36
Nodes (3): NamePrompt, PhotoAccessView, View

### Community 29 - "ReviewSetupView"
Cohesion: 0.36
Nodes (4): ReviewSetupView, .body, .reviewedCount, TaskKey

### Community 30 - ".string"
Cohesion: 0.25
Nodes (3): ByteFormat, DateRules, .summary

### Community 31 - "DirectionBadge"
Cohesion: 0.32
Nodes (6): DirectionBadge, .body, SortTargetsEditor, .body, SortTargetsSummary, .body

### Community 32 - "HomeView"
Cohesion: 0.33
Nodes (5): HomeView, .body, .cardBackground, .header, .pendingBanner

### Community 33 - "StatTile"
Cohesion: 0.33
Nodes (3): StatTile, .body, .statsCard

### Community 34 - "Phase"
Cohesion: 0.50
Nodes (4): Phase, empty, loading, ready

### Community 35 - "ModeCard"
Cohesion: 0.50
Nodes (3): .modeButtons, ModeCard, .body

### Community 36 - "Kind"
Cohesion: 0.67
Nodes (3): Kind, photo, video

## Knowledge Gaps
- **161 isolated node(s):** `album`, `folder`, `albumNotFound`, `.errorDescription`, `folderNotFound` (+156 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 269 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **4 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `SwipeDirection` connect `SwipeDirection` to `View`, `Identifiable`, `ReviewLog`, `AlbumDetailView`, `SwipeCard`, `.resolve`, `SortSession`, `SortSwipeView`, `PhotoSwipe2Tests.swift`, `.forDirection`, `.setSortTarget`, `Common.swift`, `DirectionBadge`?**
  _High betweenness centrality (0.110) - this node is a cross-community bridge._
- **Are the 5 inferred relationships involving `ReviewStore` (e.g. with `.inMemoryStoreWorksWithoutADirectory()` and `.migratesVersion12Data()`) actually correct?**
  _`ReviewStore` has 5 INFERRED edges - model-reasoned connections that need verification._
- **What connects `album`, `folder`, `albumNotFound` to the rest of the system?**
  _161 weakly-connected nodes found - possible missing edges._
- **Should `PhotoKit` be split into smaller, more focused modules?**
  _Cohesion score 0.05378151260504202 - nodes in this community are weakly interconnected._
- **Why does `ReviewScope` connect `ReviewScope` to `PhotoKit`, `View`, `ReviewStore`, `Identifiable`, `ReviewLog`, `SortSession`, `AssetInfo`, `SortSwipeView`, `MonthKey`, `Route`, `ReviewSetupView`?**
  _High betweenness centrality (0.093) - this node is a cross-community bridge._
- **Are the 9 inferred relationships involving `ReviewLog` (e.g. with `.confirmDeletedUpdatesStats()` and `.encodesAndDecodes()`) actually correct?**
  _`ReviewLog` has 9 INFERRED edges - model-reasoned connections that need verification._
- **Should `View` be split into smaller, more focused modules?**
  _Cohesion score 0.05789235639981909 - nodes in this community are weakly interconnected._