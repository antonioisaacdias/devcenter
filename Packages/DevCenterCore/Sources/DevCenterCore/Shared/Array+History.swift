extension Array {
    /// Appends `element` and drops the oldest elements so that at most `limit` remain.
    mutating func append(_ element: Element, keepingLast limit: Int) {
        append(element)
        let overflow = count - limit
        if overflow > 0 {
            removeFirst(overflow)
        }
    }
}
