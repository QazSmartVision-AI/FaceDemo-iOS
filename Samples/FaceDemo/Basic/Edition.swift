import QSVFace

/// Face Demo (Face SDK): recognition and liveness.
enum Edition {
    static let appName = "Face Demo"
    static let tagline = "On-device face recognition with liveness detection"
    static let isPro = false

    /// Face SDK has no attribute analysis.
    static func analyzeAttributes(_ qsv: QsvFace, image: FaceImage, face: Face) throws -> AttributeInfo? {
        nil
    }
}
