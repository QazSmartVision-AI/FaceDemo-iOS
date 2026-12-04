import CoreGraphics
import Foundation
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// The Face SDK steps for one photo, in order:
///
/// 1. `QsvFace.detect` finds the faces.
/// 2. `QsvFace.checkLiveness` scores whether the face is a live person.
/// 3. `QsvFace.extractTemplate` computes the face template used for comparison.
/// 4. Face SDK Pro only: `QsvFace.analyzeAttributes` estimates pose and other face attributes
///    (see Edition).
///
/// Two templates are then compared with `FaceTemplate.verify`. Each call is recorded in `log`
/// so the screen can show what the SDK returned.
struct PhotoAnalysis {
    /// Faces found by detect(), largest first.
    let faces: [Face]
    /// Nil unless exactly one face was found.
    let liveness: LivenessResult?
    /// Nil unless exactly one face was found.
    let template: FaceTemplate?
    /// One line per SDK call: what was called and what it returned.
    let log: String

    var isLive: Bool { (liveness?.score ?? 0) >= Sdk.livenessThreshold }

    /// Runs the SDK on one photo. Call off the main thread.
    static func run(_ qsv: QsvFace, photo: CGImage) throws -> PhotoAnalysis {
        let image = try FaceImage(photo)
        var log = ""

        // 1. Detect faces.
        let faces = try qsv.detect(image)
        log += line("detect(photo)", faces.count == 1 ? "1 face" : "\(faces.count) faces")

        // Liveness and the template need exactly one face, so the result is unambiguous.
        guard faces.count == 1, let face = faces.first else {
            log += "→ needs exactly one face; skipped liveness and template"
            return PhotoAnalysis(faces: faces, liveness: nil, template: nil, log: log)
        }

        // 2. Check liveness. The score is from 0 to 1; the app decides the threshold.
        let liveness = try qsv.checkLiveness(image, face: face)
        log += line("checkLiveness(photo, face)", String(format: "score %.2f", liveness.score))

        // 3. Extract the face template (what verify() compares).
        let template = try qsv.extractTemplate(image, face: face)
        log += line("extractTemplate(photo, face)", "template")

        // 4. Face SDK Pro only: face attributes. Nil in Face SDK.
        if let attributes = try Edition.analyzeAttributes(qsv, image: image, face: face) {
            log += attributes + "\n"
        }

        let verdict = liveness.score >= Sdk.livenessThreshold
            ? String(format: "Liveness: LIVE (%.2f ≥ %.2f)", liveness.score, Sdk.livenessThreshold)
            : String(format: "Liveness: SPOOF (%.2f < %.2f)", liveness.score, Sdk.livenessThreshold)
        return PhotoAnalysis(faces: faces, liveness: liveness, template: template, log: log + "\n" + verdict)
    }

    private static func line(_ call: String, _ result: String) -> String { "\(call) → \(result)\n" }
}

/// Text for an SDK or photo error.
func describe(_ error: Error) -> String {
    if let error = error as? FaceError {
        return "FaceError \(error.code): \(error.localizedDescription)"
    }
    return error.localizedDescription
}
