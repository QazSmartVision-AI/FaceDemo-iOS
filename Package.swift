// swift-tools-version: 5.9
import PackageDescription

// Face SDK for iOS, as prebuilt binary frameworks. An app links one edition:
//   QSVFace     Face SDK: detection, face sharpness, passive liveness and face recognition
//   QSVFacePro  Face SDK Pro: adds face attribute analysis
let package = Package(
    name: "QSVFace",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "QSVFace", targets: ["QSVFace"]),
        .library(name: "QSVFacePro", targets: ["QSVFacePro"]),
    ],
    targets: [
        .binaryTarget(name: "QSVFace", path: "Frameworks/QSVFace.xcframework"),
        .binaryTarget(name: "QSVFacePro", path: "Frameworks/QSVFacePro.xcframework"),
    ]
)
