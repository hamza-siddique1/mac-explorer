/// The zoom levels of a file list. 1 is normal size.
public enum Zoom {
    public static let levels: [Double] = [0.75, 0.9, 1, 1.15, 1.3, 1.5, 1.75, 2, 2.5]

    /// The level `steps` away from `current`, stopping at both ends.
    public static func step(_ current: Double, by steps: Int) -> Double {
        let nearest = levels.indices.min { abs(levels[$0] - current) < abs(levels[$1] - current) }!
        return levels[min(max(nearest + steps, 0), levels.count - 1)]
    }
}
