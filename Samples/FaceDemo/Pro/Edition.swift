import QSVFacePro

/// Face Demo Pro (Face SDK Pro): adds face attributes.
enum Edition {
    static let appName = "Face Demo Pro"
    static let tagline = "On-device face recognition, liveness detection and face attributes"
    static let isPro = true

    /// Face attributes from QsvFace.analyzeAttributes.
    static func analyzeAttributes(_ qsv: QsvFace, image: FaceImage, face: Face) throws -> AttributeInfo? {
        let a = try qsv.analyzeAttributes(image, face: face)
        return AttributeInfo(yaw: a.yaw, pitch: a.pitch, roll: a.roll, ageYears: a.ageYears,
                             female: a.gender == .female, mask: a.hasMask, glasses: a.hasGlasses,
                             leftEyeOpen: a.isImageLeftEyeOpen, rightEyeOpen: a.isImageRightEyeOpen,
                             emotion: String(describing: a.emotion).capitalized)
    }
}
