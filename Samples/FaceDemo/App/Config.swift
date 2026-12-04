import Foundation

/// Decision thresholds. The SDK returns scores only; the app decides.
enum Config {
    /// Live when LivenessResult.score >= this.
    static let livenessThreshold: Float = 0.5
    /// Same person when the FaceTemplate.verify score >= this.
    static let matchThreshold: Float = 0.80
    /// Number of candidates shown on the identify screen.
    static let topMatches = 3
    /// Live camera: right after the camera starts, frames darker than this mean brightness
    /// (0..255) are skipped while auto exposure adjusts...
    static let darkFrameLevel = 40
    /// ...for at most this long, so a dark room is still analyzed.
    static let warmUpSeconds: CFTimeInterval = 2
}

/// Random display names for new enrollments, such as "Aruzhan 47".
enum Names {
    private static let first = [
        "Aruzhan", "Alikhan", "Aigerim", "Nursultan", "Dana", "Timur", "Madina", "Yerlan",
        "Asel", "Daniyar", "Kamila", "Arman", "Zarina", "Bekzat", "Aliya", "Sanzhar",
        "Alex", "Maria", "David", "Emma", "Lucas", "Sofia", "Leo", "Mia",
    ]

    /// A random name that is not in `taken` (ignoring case), so saving it creates a new person
    /// instead of adding a photo to an existing one.
    static func random(excluding taken: [String]) -> String {
        let lowered = Set(taken.map { $0.lowercased() })
        while true {
            let name = "\(first.randomElement()!) \(Int.random(in: 10...99))"
            if !lowered.contains(name.lowercased()) { return name }
        }
    }
}
