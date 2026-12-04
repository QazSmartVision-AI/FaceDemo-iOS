import CoreGraphics
import Foundation
import UIKit
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// Owns the SDK instance and the enrolled-face store, like FaceDemoApp on Android.
final class DemoEngine: @unchecked Sendable {
    static let shared = DemoEngine()

    private let lock = NSLock()
    private var qsv: QsvFace?

    /// Enrolled faces, kept in Application Support.
    let store: FaceStore = {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return FaceStore(directory: support.appendingPathComponent("faces", isDirectory: true))
    }()

    /// The shared SDK instance, loading the models on first use. Call off the main thread.
    /// QsvFace is thread-safe, so the camera and the photo screens can share it.
    func face() throws -> QsvFace {
        lock.lock()
        defer { lock.unlock() }
        if let qsv { return qsv }
        guard let license = SampleLicense.current else { throw MissingLicenseError() }
        let created = try QsvFace(license: license)
        qsv = created
        return created
    }
}

/// Face attribute estimates displayed by Face Demo Pro.
struct AttributeInfo: Sendable {
    let yaw: Float
    let pitch: Float
    let roll: Float
    let ageYears: Float
    let female: Bool
    let mask: Bool
    let glasses: Bool
    let leftEyeOpen: Bool
    let rightEyeOpen: Bool
    let emotion: String
}

/// Detection, liveness, template and face attributes for one photo.
struct FaceAnalysis: Sendable {
    enum Status: Sendable { case ok, noFace, multipleFaces(Int) }

    let status: Status
    var faceCrop: UIImage?
    /// Face sharpness (OFIQ, 0..100) from detection.
    var sharpness: Float?
    var liveness: LivenessResult?
    var template: FaceTemplate?
    /// Face attributes (Face Demo Pro only; nil in Face Demo).
    var attributes: AttributeInfo?

    var isLive: Bool { (liveness?.score ?? 0) >= Config.livenessThreshold }

    /// Runs off the main thread. The photo must contain exactly one face to be analyzed.
    /// mirrorCrop flips the face crop left-right (a front camera photo, shown like the preview).
    static func run(_ qsv: QsvFace, photo: CGImage, mirrorCrop: Bool = false) throws -> FaceAnalysis {
        let image = try FaceImage(photo)
        let faces = try qsv.detect(image)
        guard let face = faces.first else { return FaceAnalysis(status: .noFace) }
        guard faces.count == 1 else { return FaceAnalysis(status: .multipleFaces(faces.count)) }
        return FaceAnalysis(
            status: .ok,
            faceCrop: ImageTools.cropFace(photo, face: face.bounds, size: 320, mirror: mirrorCrop),
            sharpness: face.sharpness,
            liveness: try qsv.checkLiveness(image, face: face),
            template: try qsv.extractTemplate(image, face: face),
            attributes: try Edition.analyzeAttributes(qsv, image: image, face: face))
    }

    /// The message for a photo that can't be used, or nil when it has one face.
    var problem: String? {
        switch status {
        case .ok: return nil
        case .noFace: return "No face was found in this photo."
        case .multipleFaces(let count): return "\(count) faces were found. Use a photo with exactly one face."
        }
    }
}

/// Text for an SDK or photo error.
func describe(_ error: Error) -> String {
    error.localizedDescription
}
