import SwiftUI

/// In-app quickstart: how to add the Face SDK, a first detection, liveness and comparison, the options and the usual
/// problems. The same steps as the Android demo, with the iOS calls.
struct QuickstartView: View {
    private enum Part {
        case text(String)
        case code(String)
        case bullets([String])
    }

    private struct Step: Identifiable {
        let id: Int
        let title: String
        let parts: [Part]
    }

    private static let steps: [Step] = [
        Step(id: 1, title: "Add the SDK", parts: [
            .text("Add QSVFace.xcframework (or QSVFacePro.xcframework for Face SDK Pro) to your app target, and choose Embed & Sign. The models are inside the framework."),
            .text("Set your license in the app (Edition.swift in the demo). The SDK checks it when the engine is created, for this app's bundle identifier."),
        ]),
        Step(id: 2, title: "Create the engine", parts: [
            .text("Create one QsvFace, reuse it, and call it off the main thread."),
            .code("""
            let qsv = try QsvFace(license: licenseText)   // checks the license, loads the models
            """),
        ]),
        Step(id: 3, title: "Detect and check a face", parts: [
            .text("detect returns the faces, largest first. An empty list means no face was found."),
            .code("""
            let image = try FaceImage(photo)
            let faces = try qsv.detect(image)
            guard let face = faces.first else { return }

            let liveness = try qsv.checkLiveness(image, face: face)   // a live face scores high
            let sharpness = face.sharpness                             // 0..100, higher is sharper
            """),
        ]),
        Step(id: 4, title: "Extract a template and compare", parts: [
            .text("A template is the face's features. Compare two templates for a 1:1 verification."),
            .code("""
            let template = try qsv.extractTemplate(image, face: face)
            let score = FaceTemplate.verify(enrolled, template)   // same person when score >= 0.80
            """),
        ]),
        Step(id: 5, title: "Store a template", parts: [
            .text("Save a template as bytes and keep them on the device. Templates never leave the device."),
            .code("""
            let bytes = template.serialized()
            """),
        ]),
        Step(id: 6, title: "Face attributes (Face SDK Pro)", parts: [
            .text("The Pro edition adds head pose, age, gender, mask, glasses, eye state and expression."),
            .code("""
            let attributes = try qsv.analyzeAttributes(image, face: face)
            """),
        ]),
        Step(id: 7, title: "Thresholds", parts: [
            .bullets([
                "Liveness (0.5): a live face scores at least this. Lower it only with care.",
                "Match (0.80): two templates of the same person score at least this.",
                "Sharpness (0..100): higher is sharper. Blurred photos match less reliably.",
            ]),
        ]),
        Step(id: 8, title: "Troubleshooting", parts: [
            .bullets([
                "License error: the license is missing, is for another bundle identifier, or has expired. The message says which.",
                "No face found: use a photo where the face is larger and well lit.",
                "Low liveness: the face may be a photo or a screen, or the light is poor.",
                "The simulator's camera is a virtual scene; use a device for real faces.",
            ]),
        ]),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Detect, check and compare faces on the device, in a photo or a camera frame.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                ForEach(Self.steps) { step in
                    stepCard(step)
                }
            }
            .padding(20)
        }
        .background(Color.screen)
        .navigationTitle("Quickstart")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func stepCard(_ step: Step) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text("\(step.id)")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.brandBright))
                Text(step.title).font(.headline)
            }
            ForEach(Array(step.parts.enumerated()), id: \.offset) { _, part in
                switch part {
                case .text(let text):
                    Text(text).font(.subheadline)
                case .code(let code):
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(code)
                            .font(.system(.footnote, design: .monospaced))
                            .padding(12)
                    }
                    .background(Color.surface, in: RoundedRectangle(cornerRadius: 10))
                case .bullets(let items):
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(items, id: \.self) { item in
                            Text("•  " + item).font(.subheadline)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xE0E2EC, dark: 0x2A2D34), in: RoundedRectangle(cornerRadius: 16))
    }
}
