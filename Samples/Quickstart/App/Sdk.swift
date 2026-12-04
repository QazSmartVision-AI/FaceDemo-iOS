import Foundation
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// One QsvFace instance shared by the whole app. Loading the models takes a few hundred
/// milliseconds, so create it once and reuse it; QsvFace is thread-safe.
enum Sdk {
    /// The SDK returns scores; the app decides. Live when LivenessResult.score >= this.
    static let livenessThreshold: Float = 0.5
    /// Same person when FaceTemplate.verify(a, b) >= this.
    static let matchThreshold: Float = 0.80

    private static let lock = NSLock()
    private static var instance: QsvFace?

    /// Loads the models on first use. Call off the main thread.
    static func get() throws -> QsvFace {
        lock.lock()
        defer { lock.unlock() }
        if let instance { return instance }
        guard let license = SampleLicense.current else { throw MissingLicenseError() }
        let qsv = try QsvFace(license: license)
        instance = qsv
        return qsv
    }
}
