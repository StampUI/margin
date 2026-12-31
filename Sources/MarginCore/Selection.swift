import Foundation

/// One row the keyboard can land on, in the order the panel shows it.
public struct SelectionRow: Equatable, Sendable {
    public var id: String
    /// Rows of one section sit next to each other. Tab jumps between sections.
    public var section: String
    /// The row this one belongs to, such as the task of a step. It takes the selection when this row goes away.
    public var parent: String?

    public init(_ id: String, section: String, parent: String? = nil) {
        self.id = id; self.section = section; self.parent = parent
    }
}

/// Which row is selected, and where the arrow keys and Tab take it next.
public struct Selection: Equatable, Sendable {
    public private(set) var rows: [SelectionRow]
    public private(set) var selected: String?
    /// Past the last row comes the first again, and the other way round.
    public var wraps: Bool

    public init(rows: [SelectionRow] = [], selected: String? = nil, wraps: Bool = true) {
        self.rows = rows; self.wraps = wraps
        self.selected = selected.flatMap { id in rows.contains { $0.id == id } ? id : nil }
    }

    public var index: Int? { selected.flatMap { id in rows.firstIndex { $0.id == id } } }
    public var current: SelectionRow? { index.map { rows[$0] } }

    public mutating func select(_ id: String?) { selected = id.flatMap { id in rows.contains { $0.id == id } ? id : nil } }
    public mutating func clear() { selected = nil }

    public mutating func next() { move(1) }
    public mutating func previous() { move(-1) }
    public mutating func first() { selected = rows.first?.id }
    public mutating func last() { selected = rows.last?.id }

    private mutating func move(_ step: Int) {
        guard !rows.isEmpty else { selected = nil; return }
        guard let index else { selected = (step > 0 ? rows.first : rows.last)?.id; return }
        var target = index + step
        if !rows.indices.contains(target) {
            guard wraps else { return }
            target = (target + rows.count) % rows.count
        }
        selected = rows[target].id
    }

    /// The first row of the next section.
    public mutating func nextSection() {
        guard !rows.isEmpty else { selected = nil; return }
        guard let index else { first(); return }
        let section = rows[index].section
        if let found = rows[(index + 1)...].firstIndex(where: { $0.section != section }) { selected = rows[found].id }
        else if wraps { selected = rows[0].id }
    }

    /// The first row of the section before. From inside a section, its first row comes first.
    public mutating func previousSection() {
        guard !rows.isEmpty else { selected = nil; return }
        guard let index else { selected = rows[start(of: rows.count - 1)].id; return }
        let start = start(of: index)
        if start > 0 { selected = rows[self.start(of: start - 1)].id }
        else if wraps { selected = rows[self.start(of: rows.count - 1)].id }
    }

    private func start(of index: Int) -> Int {
        var start = index
        while start > 0, rows[start - 1].section == rows[index].section { start -= 1 }
        return start
    }

    /// New rows in panel order. A selected row that went away hands over to its parent, else the next row that is
    /// still there, else the one before.
    public mutating func update(_ next: [SelectionRow]) {
        let old = rows
        rows = next
        guard let id = selected, !next.contains(where: { $0.id == id }) else { return }
        guard !next.isEmpty else { selected = nil; return }
        let ids = Set(next.map(\.id))
        guard let was = old.firstIndex(where: { $0.id == id }) else { selected = next[0].id; return }
        if let parent = old[was].parent, ids.contains(parent) { selected = parent; return }
        if let after = old[(was + 1)...].first(where: { ids.contains($0.id) }) { selected = after.id; return }
        if let before = old[..<was].last(where: { ids.contains($0.id) }) { selected = before.id; return }
        selected = next[min(was, next.count - 1)].id
    }
}
