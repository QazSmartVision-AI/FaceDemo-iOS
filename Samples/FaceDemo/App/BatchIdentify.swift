import CoreGraphics
import Foundation
import UIKit
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// The result for one face in a photo with several faces.
struct IdentifyOutcome: Identifiable {
    let id = UUID()
    let crop: UIImage?
    /// The liveness score, and whether it passed the liveness threshold.
    let liveness: Float
    let live: Bool
    /// The best enrolled match and its score. The name is set only when the face is live and matches.
    let best: (name: String, score: Float)?
    let known: Bool
    let matchThumbnail: UIImage?
}

/// Identifies every face in a photo with more than one face, against the enrolled people. Nothing is enrolled.
enum BatchIdentify {
    static func run(_ photo: CGImage, mirrored: Bool) throws -> [IdentifyOutcome] {
        let qsv = try DemoEngine.shared.face()
        let store = DemoEngine.shared.store
        let image = try FaceImage(photo)
        return try qsv.detect(image).map { face in
            let liveness = try qsv.checkLiveness(image, face: face)
            let template = try qsv.extractTemplate(image, face: face)
            let crop = ImageTools.cropFace(photo, face: face.bounds, size: 320, mirror: mirrored)
            let live = liveness.score >= Config.livenessThreshold
            let match = store.search(template, maxResults: 1).first
            let known = live && (match?.score ?? 0) >= Config.matchThreshold
            let person = match.flatMap { store.person($0.id) }
            return IdentifyOutcome(
                crop: crop,
                liveness: liveness.score,
                live: live,
                best: match.flatMap { m in person.map { (name: $0.name, score: m.score) } },
                known: known,
                matchThumbnail: known ? match.flatMap { store.thumbnail($0.id) } : nil)
        }
    }
}
