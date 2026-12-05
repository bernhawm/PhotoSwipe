//
//  LegalView.swift
//  PhotoSwipe2
//
//  Privacy policy and terms shown inside the app. Keep docs/PRIVACY.md in sync
//  if you change the privacy text: that's the public copy for App Store Connect.
//

import SwiftUI

enum LegalDocument: String, CaseIterable, Identifiable {
    case privacy
    case terms

    var id: String { rawValue }

    static let lastUpdated = "December 5, 2026"

    var title: String {
        switch self {
        case .privacy: "Privacy Policy"
        case .terms: "Terms of Use"
        }
    }

    var sections: [(heading: String, body: String)] {
        let app = AppInfo.name
        switch self {
        case .privacy:
            return [
                ("The short version",
                 "\(app) does not collect, store, sell or share any personal information. There are no accounts, ads, analytics, tracking or third-party services."),
                ("Your photos",
                 "\(app) reads your photo library only to show your photos and videos on screen, and changes it only when you ask: favoriting, adding to or removing from albums, creating, renaming, moving or deleting albums and folders, and deleting photos. Every change happens through Apple's Photos framework on your iPhone. Photos are never uploaded, copied off your device, or sent anywhere."),
                ("Similar Photos",
                 "To find look-alike photos, \(app) uses Apple's on-device Vision framework to compare small copies of your photos. The comparison runs on your iPhone and the results are thrown away when you leave the screen."),
                ("What stays on your iPhone",
                 "Your settings, which photos you've already reviewed, the list of photos waiting to be deleted, and your stats are saved only on this device. They're part of your device's normal iCloud or computer backup if you have backups turned on; Apple handles those backups and we never have access to them. Deleting the app deletes this data."),
                ("Network",
                 "\(app) does not send data to any server. If your photos are stored in iCloud Photos, iOS may download a full-size copy from Apple when you view one; that is handled by Apple, not by \(app)."),
                ("Contacting us",
                 "If you send feedback by email, we receive your email address and whatever you write, and use them only to reply. Email is sent from your own mail app."),
                ("Children",
                 "Because the app collects no data from anyone, it collects no data from children."),
                ("Changes",
                 "If this policy changes, the new version will appear here and at the public privacy policy link, with a new date."),
            ]
        case .terms:
            return [
                ("Free to use",
                 "\(app) is free, with no ads or in-app purchases. It's provided \"as is\", without warranties of any kind, to the fullest extent the law allows."),
                ("Deleting photos",
                 "Photos you delete go to the Recently Deleted album in the Photos app, where you can recover them for about 30 days. After that, iOS removes them for good. You're responsible for keeping backups of photos that matter to you. To the extent the law allows, we aren't liable for lost photos or other data."),
                ("Independent app",
                 "\(app) is an independent app. It is not made by, affiliated with or endorsed by Apple. iPhone and iCloud are trademarks of Apple Inc."),
            ]
        }
    }
}

struct LegalDocumentView: View {
    let document: LegalDocument

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Last updated \(LegalDocument.lastUpdated)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                ForEach(document.sections, id: \.heading) { section in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.heading)
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text(section.body)
                            .font(.body)
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
