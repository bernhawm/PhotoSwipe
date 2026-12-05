# App Store submission checklist

Already handled in the project:

- **Privacy manifest**: `PhotoSwipe2/PrivacyInfo.xcprivacy` declares no tracking and no collected data, plus the UserDefaults reason (CA92.1).
- **Export compliance**: `ITSAppUsesNonExemptEncryption = NO`, so you won't be asked on every upload.
- **Photo permission text**: both usage descriptions say what the access is for and that nothing is uploaded (Guideline 5.1.1).
- **iOS 17.0+** deployment target. iPhone and iPad.
- **Version 2.0 (8)**.
- **In-app legal pages**: Settings → About (Privacy Policy, Terms of Use), plus a Send Feedback email link.

## Before you submit

1. **Privacy policy URL.** Turn on GitHub Pages for this repo (Settings → Pages → `main` / `/docs`). The URL will be `https://<user>.github.io/<repo>/PRIVACY`. Put it in `AppInfo.privacyPolicyURL` (`PhotoSwipe2/App/AppInfo.swift`) and App Store Connect.
2. **Build with Xcode 26 or later** (App Store Connect rejects older SDKs).
3. **App icon**: `Assets.xcassets/AppIcon` has two images named `Untitled_Artwork`. Make sure the 1024×1024 one is the final icon and has no transparency.
4. **iPad**: the target includes iPad (`TARGETED_DEVICE_FAMILY = 1,2`), so App Store Connect needs iPad screenshots. To skip that, set the target to iPhone only.

## App Store Connect answers

| Question | Answer |
|---|---|
| App Privacy → Data collection | **No, we do not collect data from this app** |
| Privacy Policy URL | your GitHub Pages URL |
| Age rating | 4+ |
| Category | Photo & Video (secondary: Productivity) |
| Price | Free, no in-app purchases |
| Sign-in required for review | No |

**Review notes suggestion:** "Allow photo access when asked. Clean Up: swipe left to delete, right to keep (deletions wait in a To Delete list and are confirmed by the iOS deletion prompt). Sort into Albums: choose an album for each direction first. All processing is on-device; the app has no network features."

**Keywords idea:** photo cleaner, swipe, declutter, duplicates, albums, organize, storage, free up space, gallery, no ads

## Screenshots
Required: 6.9" iPhone (1320×2868). Use the Simulator (iPhone 16 Pro Max) with your own or royalty-free photos: home, Clean Up mid-swipe with the DELETE label showing, To Delete list, Sort with direction chips, Similar Photos.
