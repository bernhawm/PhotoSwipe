//
//  SwipeDirection.swift
//  PhotoSwipe2
//
//  Which way a card was swiped. Pure logic, no UI.
//

import CoreGraphics

enum SwipeDirection: String, CaseIterable, Codable, Identifiable, Sendable {
    case left, right, up, down

    var id: String { rawValue }

    /// How far (in points) a card must be dragged before letting go commits the swipe.
    static let defaultThreshold: CGFloat = 110

    /// The direction a drag ended in, or nil if it didn't go far enough.
    ///
    /// The dominant axis wins: a mostly sideways swipe that drifts upward still
    /// counts as sideways, and a mostly upward swipe that drifts sideways counts as up.
    /// A quick flick also counts if its predicted end lands well past the threshold
    /// and the finger already moved a little in that direction.
    static func resolve(
        translation: CGSize,
        predictedEnd: CGSize? = nil,
        threshold: CGFloat = defaultThreshold
    ) -> SwipeDirection? {
        if let direction = dominant(translation, threshold: threshold) {
            return direction
        }
        if let predictedEnd,
           let flick = dominant(predictedEnd, threshold: threshold * 2),
           dominant(translation, threshold: threshold * 0.25) == flick {
            return flick
        }
        return nil
    }

    /// The direction a drag is currently heading and how close it is to committing (0...1).
    static func progress(translation: CGSize, threshold: CGFloat = defaultThreshold) -> (direction: SwipeDirection, amount: Double)? {
        let dx = translation.width
        let dy = translation.height
        guard max(abs(dx), abs(dy)) > 8 else { return nil }
        let direction: SwipeDirection
        let distance: CGFloat
        if abs(dx) >= abs(dy) {
            direction = dx < 0 ? .left : .right
            distance = abs(dx)
        } else {
            direction = dy < 0 ? .up : .down
            distance = abs(dy)
        }
        return (direction, Double(min(1, distance / threshold)))
    }

    private static func dominant(_ translation: CGSize, threshold: CGFloat) -> SwipeDirection? {
        let dx = translation.width
        let dy = translation.height
        if abs(dx) >= abs(dy) {
            if dx <= -threshold { return .left }
            if dx >= threshold { return .right }
        } else {
            if dy <= -threshold { return .up }
            if dy >= threshold { return .down }
        }
        return nil
    }

    var name: String {
        switch self {
        case .left: "Left"
        case .right: "Right"
        case .up: "Up"
        case .down: "Down"
        }
    }

    var arrowSymbol: String {
        switch self {
        case .left: "arrow.left"
        case .right: "arrow.right"
        case .up: "arrow.up"
        case .down: "arrow.down"
        }
    }

    /// Where a card flies to when it's swiped this way.
    func offscreenOffset(for size: CGSize) -> CGSize {
        let x = size.width * 1.6
        let y = size.height * 1.4
        switch self {
        case .left: return CGSize(width: -x, height: 0)
        case .right: return CGSize(width: x, height: 0)
        case .up: return CGSize(width: 0, height: -y)
        case .down: return CGSize(width: 0, height: y)
        }
    }
}

/// What a swipe does in Clean Up mode.
enum CleanAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case delete, keep, favorite, skip

    var id: String { rawValue }

    var title: String {
        switch self {
        case .delete: "Delete"
        case .keep: "Keep"
        case .favorite: "Favorite"
        case .skip: "Skip"
        }
    }

    var systemImage: String {
        switch self {
        case .delete: "trash.fill"
        case .keep: "checkmark"
        case .favorite: "heart.fill"
        case .skip: "forward.fill"
        }
    }

    /// Left deletes and right keeps, unless the person swapped them in Settings.
    /// Up always favorites and down always skips.
    static func forDirection(_ direction: SwipeDirection, swapped: Bool) -> CleanAction {
        switch direction {
        case .left: swapped ? .keep : .delete
        case .right: swapped ? .delete : .keep
        case .up: .favorite
        case .down: .skip
        }
    }

    func direction(swapped: Bool) -> SwipeDirection {
        switch self {
        case .delete: swapped ? .right : .left
        case .keep: swapped ? .left : .right
        case .favorite: .up
        case .skip: .down
        }
    }
}

/// The album a direction sorts into in Sort mode.
struct SortTarget: Codable, Equatable, Hashable, Sendable {
    var albumID: String
    var title: String
}

/// The directions that can be assigned an album in Sort mode. Down is always Skip.
enum SortSlot {
    static let directions: [SwipeDirection] = [.left, .up, .right]
}
