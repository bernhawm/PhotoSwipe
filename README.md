# PhoFlow

A free, ad-free, privacy-first photo cleaner and organizer for iPhone. No accounts, subscriptions, paywalls or tracking. Your photos never leave the phone.

(The Xcode project and folders are named `PhotoSwipe2` internally.)

## Features
- **Clean Up**: swipe left to delete, right to keep, up to favorite (in the Photos app), down to skip. Swap left/right in Settings.
  - Review everything, or only photos, videos, screenshots, selfies, Live Photos, "On This Day", or a single month, newest/oldest first or shuffled
  - Every swipe is saved immediately, so you can stop any time (even force-quit) and continue where you left off. Reviewed photos don't come back unless you ask.
  - Deletions wait in a **To Delete** list until you confirm, so you can change your mind. They go to Recently Deleted in Photos.
  - Unlimited undo, video playback, double-tap to look closer
- **Sort into Albums**: assign an album to swipe left, up and right (down skips). Albums can be anywhere in your folders. Make new albums on the spot, or tap **Other Album** to send a photo to any album. Optionally skips photos already in an album, and shows which albums the current photo is in.
- **Albums & Folders**: the same albums and folders as the Photos app. Create, rename, move between folders, and delete; select photos to remove from an album or delete; swipe through any album.
- **Similar Photos**: finds bursts, retakes and duplicates using on-device Vision and suggests the best shot to keep.
- **Stats**: photos reviewed, deleted, space freed, photos sorted.
- Works with **Limited Photos access** and stays in sync with changes made in the Photos app.
- **Accessibility**: VoiceOver labels and custom actions on every photo (swipe up/down to pick Delete, Keep, etc.), on-screen buttons as an alternative to swiping, app-wide text size, Dynamic Type, Reduce Motion, Increase Contrast, Differentiate Without Color, and a vibration toggle.

Upgrading from 1.2 keeps your history: previously kept/deleted photos and your three album groups are brought over automatically.

## Project layout
| Folder | What's in it |
|---|---|
| `PhotoSwipe2/App` | App entry, `AppInfo`, `LaunchConfiguration` (UI-test mode) |
| `PhotoSwipe2/Models` | Pure logic, no PhotoKit: `SwipeDirection`, `ReviewQueue`, `ReviewLog`, `ReviewScope`/`LibrarySummary`, `MonthKey`, `SimilarityGrouper`, settings enums |
| `PhotoSwipe2/Stores` | `SettingsStore`, `ReviewStore` (JSON in Application Support), `CleanSession`, `SortSession`, `SimilarScanner` |
| `PhotoSwipe2/Services` | `PhotoKit` (every library read/write), `PhotoLibrary` (permission + change observer), `AssetImages`, `Haptics` |
| `PhotoSwipe2/Views` | SwiftUI screens |
| `PhotoSwipe2Tests` | Unit tests (Swift Testing) |
| `PhotoSwipe2UITests` | UI tests. They launch with `-uiTesting`: clean settings, and the photo library is never touched. |
| `docs` | Public privacy policy and App Store checklist |

## Running tests
In Xcode: **Product → Test** (⌘U). Or from the command line:

```sh
xcodebuild test -project PhotoSwipe2.xcodeproj -scheme PhotoSwipe2 \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

To try the swipe screens in the Simulator, drag a few images onto it (or run `xcrun simctl addmedia booted *.jpg`) so the library isn't empty.

See [docs/APP_STORE.md](docs/APP_STORE.md) before submitting.
