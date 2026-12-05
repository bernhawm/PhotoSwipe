//
//  SettingsView.swift
//  PhotoSwipe2
//

import SwiftUI

struct SettingsView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(ReviewStore.self) private var reviews
    @Environment(PhotoLibrary.self) private var library

    @State private var confirm: ResetKind?

    private enum ResetKind: Identifiable {
        case clean, sort, stats
        var id: Self { self }

        var title: String {
            switch self {
            case .clean: "Forget Clean Up progress?"
            case .sort: "Forget Sort progress?"
            case .stats: "Reset stats?"
            }
        }

        var message: String {
            switch self {
            case .clean: "Every photo shows up in Clean Up again, and the To Delete list is cleared. Nothing is deleted."
            case .sort: "Every photo shows up in Sort again. Photos stay in the albums you sorted them into."
            case .stats: "Reviewed, deleted, space freed and sorted counts go back to zero."
            }
        }
    }

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $settings.theme) {
                    ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
                }
                .accessibilityIdentifier("themePicker")
                Picker("Text Size", selection: $settings.textSize) {
                    ForEach(AppTextSize.allCases) { Text($0.title).tag($0) }
                }
                .accessibilityIdentifier("textSizePicker")
            }

            Section {
                Toggle("Swipe Right to Delete", isOn: $settings.swapCleanDirections)
                    .accessibilityIdentifier("swapToggle")
                Toggle("Show Buttons Under Photos", isOn: $settings.showActionButtons)
                    .accessibilityIdentifier("buttonsToggle")
                Toggle("Vibration", isOn: $settings.hapticsEnabled)
                    .accessibilityIdentifier("hapticsToggle")
                Picker("Order", selection: $settings.order) {
                    ForEach(ReviewOrder.allCases) { Text($0.title).tag($0) }
                }
            } header: {
                Text("Swiping")
            } footer: {
                Text((settings.swapCleanDirections
                      ? "Clean Up: right deletes, left keeps, up favorites, down skips."
                      : "Clean Up: left deletes, right keeps, up favorites, down skips.")
                     + " With VoiceOver, swipe up or down on a photo to choose an action.")
            }

            Section("Photo Library") {
                if library.isLimited {
                    Button("Choose More Photos") { library.presentLimitedLibraryPicker() }
                }
                Button("Photo Access in Settings") { library.openSystemSettings() }
            }

            Section {
                LabeledContent("Reviewed", value: reviews.stats.reviewed.formatted())
                LabeledContent("Deleted", value: reviews.stats.deleted.formatted())
                LabeledContent("Space Freed", value: ByteFormat.string(reviews.stats.bytesFreed))
                LabeledContent("Sorted into Albums", value: reviews.stats.sorted.formatted())
                Button("Forget Clean Up Progress", role: .destructive) { confirm = .clean }
                    .accessibilityIdentifier("resetCleanButton")
                Button("Forget Sort Progress", role: .destructive) { confirm = .sort }
                Button("Reset Stats", role: .destructive) { confirm = .stats }
            } header: {
                Text("Progress")
            } footer: {
                Text("Your progress is saved on this iPhone as you swipe, so you can stop any time and pick up where you left off.")
            }

            Section("About") {
                LabeledContent("Version", value: AppInfo.version)
                ForEach(LegalDocument.allCases) { document in
                    NavigationLink(document.title) { LegalDocumentView(document: document) }
                }
                if !AppInfo.supportEmail.isEmpty,
                   let url = URL(string: "mailto:\(AppInfo.supportEmail)?subject=\(AppInfo.name)%20Feedback") {
                    Link(destination: url) {
                        Label("Send Feedback", systemImage: "envelope")
                    }
                }
                if let url = URL(string: AppInfo.privacyPolicyURL), !AppInfo.privacyPolicyURL.isEmpty {
                    Link(destination: url) {
                        Label("Privacy Policy Online", systemImage: "safari")
                    }
                }
            }

            Section {
                Text("\(AppInfo.name) is free, with no ads, no subscriptions, no accounts and no tracking. Your photos never leave your iPhone.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
        .confirmationDialog(confirm?.title ?? "", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }), titleVisibility: .visible, presenting: confirm) { kind in
            Button(kind == .stats ? "Reset" : "Forget", role: .destructive) {
                switch kind {
                case .clean: reviews.reset(.clean)
                case .sort: reviews.reset(.sort)
                case .stats: reviews.resetStats()
                }
                Haptics.warning()
            }
        } message: { kind in
            Text(kind.message)
        }
    }
}
