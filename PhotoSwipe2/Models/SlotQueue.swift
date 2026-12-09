//
//  SlotQueue.swift
//  PhotoSwipe2
//
//  A queue shown a few items at a time, each in its own slot. Deciding on one
//  slot refills just that slot from the queue. Unlimited undo, even after the
//  number of slots changes. Pure logic, no UI.
//

struct SlotQueue<Item: Equatable, Outcome> {
    struct Step {
        let item: Item
        let outcome: Outcome
        let slot: Int
        /// What took the item's place, if the queue still had something.
        let replacement: Item?
    }

    /// What's on screen. `nil` is a slot with nothing left to fill it.
    private(set) var slots: [Item?]
    private(set) var history: [Step] = []
    /// Items not yet shown, stored last-first so taking the next one is cheap.
    private var waiting: [Item]
    /// How many items the queue started with.
    let total: Int

    init(_ items: [Item] = [], slotCount: Int = 1) {
        total = items.count
        waiting = items.reversed()
        slots = []
        resize(to: slotCount)
    }

    var slotCount: Int { slots.count }
    var shown: [Item] { slots.compactMap { $0 } }
    var isEmpty: Bool { total == 0 }
    var isFinished: Bool { shown.isEmpty && waiting.isEmpty }
    var remaining: Int { waiting.count + shown.count }
    var reviewedCount: Int { history.count }
    var canUndo: Bool { !history.isEmpty }

    /// The items that will be shown next, for preloading.
    func upcoming(_ count: Int) -> [Item] {
        Array(waiting.suffix(count).reversed())
    }

    /// Changes how many slots there are. Items in removed slots go back to the
    /// front of the queue, in order; new slots are filled from it.
    mutating func resize(to count: Int) {
        let count = max(1, count)
        var visible = shown
        while visible.count > count {
            waiting.append(visible.removeLast())
        }
        while visible.count < count, let next = waiting.popLast() {
            visible.append(next)
        }
        slots = visible.map(Optional.some) + Array(repeating: nil, count: count - visible.count)
    }

    /// Records what happened to the item in a slot and refills the slot from the queue.
    @discardableResult
    mutating func resolve(slot: Int, with outcome: Outcome) -> Item? {
        guard slots.indices.contains(slot), let item = slots[slot] else { return nil }
        let replacement = waiting.popLast()
        slots[slot] = replacement
        history.append(Step(item: item, outcome: outcome, slot: slot, replacement: replacement))
        return item
    }

    /// Puts the last decided item back on screen and returns it with what had happened to it.
    @discardableResult
    mutating func undo() -> (item: Item, outcome: Outcome)? {
        guard let step = history.popLast() else { return nil }
        // Best: the slot its replacement is in now, so the screen looks as it did.
        if let replacement = step.replacement, let index = slots.firstIndex(of: replacement) {
            waiting.append(replacement)
            slots[index] = step.item
        } else {
            if let replacement = step.replacement, let index = waiting.lastIndex(of: replacement) {
                // The replacement was moved off screen by a resize: make it next in line again.
                waiting.remove(at: index)
                waiting.append(replacement)
            }
            if slots.indices.contains(step.slot), slots[step.slot] == nil {
                slots[step.slot] = step.item
            } else if let empty = slots.firstIndex(where: { $0 == nil }) {
                slots[empty] = step.item
            } else if let displaced = slots[0] {
                waiting.append(displaced)
                slots[0] = step.item
            }
        }
        return (step.item, step.outcome)
    }
}
