import QSVFace

/// Face SDK Quickstart: recognition and liveness.
enum Edition {
    static let appName = "Face SDK Quickstart"
    static let api = """
        qsv   = try QsvFace(license: license)
        faces = try qsv.detect(photo)
        live  = try qsv.checkLiveness(photo, face: face)
        t     = try qsv.extractTemplate(photo, face: face)
        score = FaceTemplate.verify(t1, t2)
        """

    /// Face SDK has no attribute analysis, so there is nothing to log.
    static func analyzeAttributes(_ qsv: QsvFace, image: FaceImage, face: Face) throws -> String? {
        nil
    }
}
