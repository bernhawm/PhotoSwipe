//
//  Common.swift
//  PhotoSwipe2
//
//  Small views and styles shared across screens.
//

import SwiftUI

extension CleanAction {
    var color: Color {
        switch self {
        case .delete: .red
        case .keep: .green
        case .favorite: .pink
        case .skip: .gray
        }
    }

    var swipeLabel: SwipeLabel {
        SwipeLabel(title: title, systemImage: systemImage, color: color)
    }
}

extension SwipeDirection {
    /// Color for an album direction in Sort mode.
    var sortColor: Color {
        switch self {
        case .left: .orange
        case .right: .blue
        case .up: .purple
        case .down: .gray
        }
    }
}

/// A full-width colored button.
struct ProminentButtonStyle: ButtonStyle {
    var color: Color = .accentColor

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal)
            .background(color.opacity(configuration.isPressed ? 0.8 : 1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct StatTile: View {
    let value: String
    let title: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(.tint)
            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(value)")
    }
}

/// Asks for a name: used for new albums, new folders and renaming.
struct NamePrompt: Equatable {
    var title: String
    var message: String
    var actionTitle: String
    var text = ""
}

extension View {
    func namePrompt(_ prompt: Binding<NamePrompt?>, onSubmit: @escaping (String) -> Void) -> some View {
        alert(
            prompt.wrappedValue?.title ?? "",
            isPresented: Binding(get: { prompt.wrappedValue != nil }, set: { if !$0 { prompt.wrappedValue = nil } }),
            presenting: prompt.wrappedValue
        ) { current in
            TextField("Name", text: Binding(
                get: { prompt.wrappedValue?.text ?? current.text },
                set: { prompt.wrappedValue?.text = $0 }
            ))
            .accessibilityIdentifier("namePromptField")
            Button("Cancel", role: .cancel) { prompt.wrappedValue = nil }
            Button(current.actionTitle) {
                let name = (prompt.wrappedValue?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                prompt.wrappedValue = nil
                if !name.isEmpty { onSubmit(name) }
            }
        } message: { current in
            Text(current.message)
        }
    }

    /// Shows an error message in an alert.
    func errorAlert(_ message: Binding<String?>) -> some View {
        alert(
            "Something Went Wrong",
            isPresented: Binding(get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}

/// Shown when the app can't see the photo library yet.
struct PhotoAccessView: View {
    @Environment(PhotoLibrary.self) private var library

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 44))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(library.isDenied ? "Photo Access Is Off" : "Let's Look at Your Photos")
                .font(.title3.weight(.bold))
                .multilineTextAlignment(.center)
            Text(library.isDenied
                 ? "Turn on photo access in Settings so you can review, sort and clean up your library. Nothing ever leaves your iPhone."
                 : "\(AppInfo.name) needs access to your library to show your photos. Everything stays on your iPhone: no uploads, no accounts, no ads.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(library.isDenied ? "Open Settings" : "Allow Photo Access") {
                if library.isDenied {
                    library.openSystemSettings()
                } else {
                    Task { await library.requestAccess() }
                }
            }
            .buttonStyle(ProminentButtonStyle())
            .accessibilityIdentifier("allowAccessButton")
        }
        .padding(20)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
