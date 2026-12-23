import CoreGraphics
import Foundation
import UIKit
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// The result for one face in a photo with several faces.
struct EnrollOutcome: Identifiable {
    let id = UUID()
    let crop: UIImage?
    let name: String
    /// True when the face matched an enrolled person and was added to them; false for a new person.
    let added: Bool
    /// The match score against that person, when the face was added to them.
    let score: Float?
    let photoCount: Int
}

/// Enrolls every face in a photo with more than one face, with no name prompt. A face that matches an enrolled
/// person (score at or above Config.matchThreshold) is added to that person; any other face becomes a new person with
/// a random name. Faces are handled in order, so two faces of the same person in one photo end up as one person.
enum BatchEnroll {
    static func faceCount(_ photo: CGImage) throws -> Int {
        try DemoEngine.shared.face().detect(FaceImage(photo)).count
    }

    static func run(_ photo: CGImage, mirrored: Bool) throws -> [EnrollOutcome] {
        let qsv = try DemoEngine.shared.face()
        let store = DemoEngine.shared.store
        let image = try FaceImage(photo)
        var taken = store.people.map(\.name)
        var outcomes: [EnrollOutcome] = []
        for face in try qsv.detect(image) {
            let template = try qsv.extractTemplate(image, face: face)
            let crop = ImageTools.cropFace(photo, face: face.bounds, size: 320, mirror: mirrored)
            if let match = store.search(template, maxResults: 1).first,
               match.score >= Config.matchThreshold,
               let existing = store.person(match.id) {
                let person = try store.enroll(name: existing.name, template: template, faceCrop: crop ?? UIImage())
                outcomes.append(EnrollOutcome(crop: crop, name: person.name, added: true,
                                              score: match.score, photoCount: person.photoCount))
            } else {
                let name = Names.random(excluding: taken)
                taken.append(name)
                let person = try store.enroll(name: name, template: template, faceCrop: crop ?? UIImage())
                outcomes.append(EnrollOutcome(crop: crop, name: person.name, added: false,
                                              score: nil, photoCount: person.photoCount))
            }
        }
        return outcomes
    }
}
