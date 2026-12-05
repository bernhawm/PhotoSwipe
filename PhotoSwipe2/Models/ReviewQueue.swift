//
//  ReviewQueue.swift
//  PhotoSwipe2
//
//  An ordered list of things to swipe through, with unlimited undo.
//

struct ReviewQueue<Item, Outcome> {
    struct Step {
        let index: Int
        let outcome: Outcome
    }

    private(set) var items: [Item]
    private(set) var position = 0
    private(set) var history: [Step] = []

    init(_ items: [Item] = []) {
        self.items = items
    }

    var current: Item? { items.indices.contains(position) ? items[position] : nil }
    var isEmpty: Bool { items.isEmpty }
    var isFinished: Bool { position >= items.count }
    var remaining: Int { max(0, items.count - position) }
    var reviewedCount: Int { history.count }
    var canUndo: Bool { !history.isEmpty }

    /// The items after the current one, for preloading.
    func upcoming(_ count: Int) -> ArraySlice<Item> {
        let start = min(position + 1, items.count)
        let end = min(start + count, items.count)
        return items[start..<end]
    }

    /// Records what happened to the current item and moves to the next one.
    mutating func advance(with outcome: Outcome) {
        guard !isFinished else { return }
        history.append(Step(index: position, outcome: outcome))
        position += 1
    }

    /// Steps back to the last item and returns it with what had happened to it.
    @discardableResult
    mutating func undo() -> (item: Item, outcome: Outcome)? {
        guard let last = history.popLast() else { return nil }
        position = last.index
        return (items[last.index], last.outcome)
    }

    /// Starts from a given item. Clears the undo history.
    mutating func jump(to index: Int) {
        position = min(max(0, index), items.count)
        history.removeAll()
    }
}
