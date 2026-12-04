/// Shared settings for metric history buffers.
public enum History {
    /// Number of samples kept for every history chart.
    public static let length = 60
}

extension Array {
    /// Appends `element` and drops the oldest elements so that at most `limit` remain.
    public mutating func append(_ element: Element, keepingLast limit: Int) {
        append(element)
        let overflow = count - limit
        if overflow > 0 {
            removeFirst(overflow)
        }
    }
}
