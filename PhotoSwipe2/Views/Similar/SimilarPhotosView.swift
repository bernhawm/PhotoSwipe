//
//  SimilarPhotosView.swift
//  PhotoSwipe2
//

import Photos
import SwiftUI

struct SimilarPhotosView: View {
    @Environment(PhotoLibrary.self) private var library
    @Environment(ReviewStore.self) private var reviews

    @State private var scanner = SimilarScanner()
    @State private var range: ScanRange = .recent500
    @State private var isDeleting = false
    @State private var errorMessage: String?
    @State private var preview: PHAsset?

    var body: some View {
        List {
            if !library.hasAccess {
                PhotoAccessView().listRowBackground(Color.clear)
            } else {
                scanSection
                ForEach(scanner.groups) { group in
                    groupSection(group)
                }
            }
        }
        .navigationTitle("Similar Photos")
        .safeAreaInset(edge: .bottom) {
            if scanner.selectedCount > 0 { deleteBar }
        }
        .onDisappear { scanner.cancel() }
        .errorAlert($errorMessage)
        .sheet(item: Binding(get: { preview.map(PreviewItem.init) }, set: { preview = $0?.asset })) { item in
            AssetPreviewSheet(asset: item.asset)
        }
    }

    private struct PreviewItem: Identifiable {
        let asset: PHAsset
        var id: String { asset.localIdentifier }
    }

    @ViewBuilder
    private var scanSection: some View {
        Section {
            Picker("Look Through", selection: $range) {
                ForEach(ScanRange.allCases) { Text($0.title).tag($0) }
            }
            .disabled(isScanning)
            switch scanner.phase {
            case .scanning(let progress):
                VStack(alignment: .leading, spacing: 8) {
                    ProgressView(value: progress) {
                        Text("Comparing photos…")
                    } currentValueLabel: {
                        Text(progress.formatted(.percent.precision(.fractionLength(0))))
                    }
                    Button("Stop", role: .cancel) { scanner.cancel() }
                }
                .accessibilityElement(children: .combine)
            default:
                Button {
                    scanner.scan(range: range)
                } label: {
                    Label(scanner.phase == .done ? "Scan Again" : "Find Similar Photos", systemImage: "sparkle.magnifyingglass")
                }
                .accessibilityIdentifier("scanButton")
            }
        } footer: {
            if scanner.phase == .done {
                Text(scanner.groups.isEmpty
                     ? "No look-alike photos found. Nice and tidy!"
                     : "Found \(scanner.groups.count) groups. The best shot in each is kept (favorites first, then the sharpest). Tap a photo to change what's kept.")
            } else {
                Text("Finds bursts, retakes and duplicates taken close together. Photos are compared on your iPhone and never uploaded.")
            }
        }
    }

    private var isScanning: Bool {
        if case .scanning = scanner.phase { return true }
        return false
    }

    private func groupSection(_ group: SimilarGroup) -> some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(group.assets, id: \.localIdentifier) { asset in
                        let willDelete = group.toDelete.contains(asset.localIdentifier)
                        AssetThumbnail(asset: asset)
                            .frame(width: 110, height: 110)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(willDelete ? Color.red : Color.green, lineWidth: 3)
                            }
                            .overlay(alignment: .bottom) {
                                Label(willDelete ? "Delete" : "Keep", systemImage: willDelete ? "trash.fill" : "checkmark")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(willDelete ? Color.red : Color.green, in: Capsule())
                                    .padding(5)
                            }
                            .onTapGesture {
                                Haptics.tap()
                                scanner.toggle(asset, in: group.id)
                            }
                            .contextMenu {
                                Button("Look Closer", systemImage: "arrow.up.left.and.arrow.down.right") { preview = asset }
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(AssetText.accessibilityLabel(asset))
                            .accessibilityValue(willDelete ? "Will be deleted" : "Will be kept")
                            .accessibilityHint("Double-tap to switch between keep and delete.")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction(named: "Look closer") { preview = asset }
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text(group.assets.first.flatMap(AssetText.date) ?? "Group")
        }
    }

    private var deleteBar: some View {
        Button {
            Task { await deleteSelected() }
        } label: {
            if isDeleting {
                ProgressView().tint(.white)
            } else {
                Label("Delete \(scanner.selectedCount) Look-Alikes", systemImage: "trash")
            }
        }
        .buttonStyle(ProminentButtonStyle(color: .red))
        .disabled(isDeleting)
        .padding()
        .background(.bar)
        .accessibilityIdentifier("deleteSimilarButton")
    }

    private func deleteSelected() async {
        let assets = scanner.selectedAssets
        guard !assets.isEmpty else { return }
        isDeleting = true
        defer { isDeleting = false }
        let bytes = await Task.detached(priority: .userInitiated) { PhotoKit.fileSize(of: assets) }.value
        do {
            try await PhotoKit.delete(assets)
            let ids = assets.map(\.localIdentifier)
            reviews.confirmDeleted(ids, bytes: bytes)
            scanner.removeDeleted(Set(ids))
            Haptics.success()
        } catch let error as NSError where error.domain == PHPhotosErrorDomain && error.code == PHPhotosError.userCancelled.rawValue {
            // Cancelled in the system prompt.
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
