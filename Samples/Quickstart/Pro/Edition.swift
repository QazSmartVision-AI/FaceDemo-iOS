import Foundation
import QSVFacePro

/// Face SDK Pro Quickstart: adds QsvFace.analyzeAttributes.
enum Edition {
    static let appName = "Face SDK Pro Quickstart"
    static let api = """
        qsv   = try QsvFace(license: license)
        faces = try qsv.detect(photo)
        live  = try qsv.checkLiveness(photo, face: face)
        t     = try qsv.extractTemplate(photo, face: face)
        attrs = try qsv.analyzeAttributes(photo, face: face)
        score = FaceTemplate.verify(t1, t2)
        """

    /// 4. (Pro) Analyze face attributes. Returns the results for the screen.
    /// Head pose in degrees: yaw positive when the face turns toward the image's right,
    /// pitch positive when looking up, roll positive when tilted counterclockwise.
    static func analyzeAttributes(_ qsv: QsvFace, image: FaceImage, face: Face) throws -> String? {
        let a = try qsv.analyzeAttributes(image, face: face)
        return String(format: "analyzeAttributes(photo, face) → yaw %+.0f°, pitch %+.0f°, roll %+.0f°", a.yaw, a.pitch, a.roll)
            + "\nEstimated age \(Int(a.ageYears.rounded())) · \(a.gender == .female ? "Female" : "Male")"
            + "\n\(a.hasMask ? "Mask" : "No mask") · \(a.hasGlasses ? "Glasses" : "No glasses")"
            + "\nEyes: image-left \(a.isImageLeftEyeOpen ? "open" : "closed") · image-right \(a.isImageRightEyeOpen ? "open" : "closed")"
            + "\nExpression: \(String(describing: a.emotion).capitalized)"
    }
}
