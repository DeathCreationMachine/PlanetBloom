import Foundation

/// Fractional ordering for the planner: inserting or moving one task writes one row.
public enum Ordering {
    public static func between(_ before: Double?, _ after: Double?) -> Double {
        switch (before, after) {
        case let (b?, a?): return (b + a) / 2
        case let (b?, nil): return b + 1
        case let (nil, a?): return a - 1
        case (nil, nil): return 0
        }
    }

    /// New order value for the item moved from `source` to `destination` (SwiftUI `onMove` offsets).
    public static func movedOrder(orders: [Double], from source: Int, to destination: Int) -> Double {
        var rest = orders
        let moving = rest.remove(at: source)
        let target = destination > source ? destination - 1 : destination
        guard target >= 0, target <= rest.count else { return moving }
        let before = target > 0 ? rest[target - 1] : nil
        let after = target < rest.count ? rest[target] : nil
        return between(before, after)
    }

    /// True when neighbours are so close that floating point can no longer split them.
    public static func needsRenumber(_ orders: [Double]) -> Bool {
        zip(orders, orders.dropFirst()).contains { abs($1 - $0) < 1e-9 }
    }
}
