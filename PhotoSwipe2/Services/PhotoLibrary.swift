//
//  PhotoLibrary.swift
//  PhotoSwipe2
//
//  Photo library permission and change tracking.
//

import Photos
import PhotosUI
import UIKit

@MainActor
@Observable
final class PhotoLibrary {
    private(set) var status: PHAuthorizationStatus
    /// Goes up whenever anything in the library changes (here or in the Photos app),
    /// so screens that list albums or photos know to refresh.
    private(set) var changeCount = 0

    /// False in UI tests, so the permission prompt never blocks them.
    @ObservationIgnored let isEnabled: Bool
    @ObservationIgnored private var observer: LibraryObserver?

    init(isEnabled: Bool) {
        self.isEnabled = isEnabled
        status = isEnabled ? PHPhotoLibrary.authorizationStatus(for: .readWrite) : .notDetermined
        if hasAccess { startObserving() }
    }

    var hasAccess: Bool { status == .authorized || status == .limited }
    var isLimited: Bool { status == .limited }
    var isDenied: Bool { status == .denied || status == .restricted }

    func requestAccess() async {
        guard isEnabled else { return }
        status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if hasAccess { startObserving() }
    }

    /// Picks up a change made in the Settings app while we were in the background.
    func refreshStatus() {
        guard isEnabled else { return }
        let newStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if newStatus != status {
            status = newStatus
            if hasAccess { startObserving() }
            changeCount += 1
        }
    }

    /// With limited access, lets the person choose more photos to share with the app.
    func presentLimitedLibraryPicker() {
        guard let controller = UIApplication.shared.topViewController else { return }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: controller)
    }

    func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func startObserving() {
        guard observer == nil else { return }
        let observer = LibraryObserver { [weak self] in
            Task { @MainActor in self?.changeCount += 1 }
        }
        PHPhotoLibrary.shared().register(observer)
        self.observer = observer
    }
}

private final class LibraryObserver: NSObject, PHPhotoLibraryChangeObserver {
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
    }

    func photoLibraryDidChange(_ changeInstance: PHChange) {
        onChange()
    }
}

extension UIApplication {
    var topViewController: UIViewController? {
        let window = connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
        var controller = window?.rootViewController
        while let presented = controller?.presentedViewController {
            controller = presented
        }
        return controller
    }
}
