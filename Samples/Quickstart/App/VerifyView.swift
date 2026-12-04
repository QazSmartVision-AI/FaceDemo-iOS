import SwiftUI
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// 1:1 verification: are the people in two photos the same person?
///
/// For each photo the app runs detect(), checkLiveness() and extractTemplate()
/// (`PhotoAnalysis`), then compares the two templates with `FaceTemplate.verify`.
struct VerifyView: View {
    /// One of the two photos being compared.
    private struct Slot {
        var preview: UIImage?
        var status: String
        /// Nil until the photo has exactly one face.
        var template: FaceTemplate?
        var live = false
        var generation = 0
    }

    @State private var slots = [Slot(status: "Choose photo 1."), Slot(status: "Choose photo 2.")]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Choose a photo for each side. The app detects the face, checks liveness, extracts a template, and compares the two templates.")
                    .foregroundStyle(.secondary)
                ForEach(0..<2, id: \.self) { index in
                    photoSection(index)
                }
                comparison
            }
            .padding()
        }
        .navigationTitle("1:1 Verification")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func photoSection(_ index: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Photo \(index + 1)").font(.headline)
            if let preview = slots[index].preview {
                Image(uiImage: preview)
                    .resizable().scaledToFit()
                    .frame(maxHeight: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            PhotoButtons { analyze(index, $0) } onError: { slots[index].status = $0 }
            CallLog(text: slots[index].status)
        }
    }

    /// Runs the SDK off the main thread, then shows the result.
    private func analyze(_ index: Int, _ photo: CGImage) {
        slots[index].generation += 1
        let generation = slots[index].generation
        slots[index].template = nil
        slots[index].status = "Analyzing…"
        Task {
            var slot = slots[index]
            do {
                let analysis = try await offMain { try PhotoAnalysis.run(try Sdk.get(), photo: photo) }
                slot.preview = ImageTools.withFaceBoxes(photo, faces: analysis.faces.map(\.bounds))
                slot.status = analysis.log
                slot.template = analysis.template
                slot.live = analysis.isLive
            } catch {
                slot.status = describe(error)
            }
            guard generation == slots[index].generation else { return }
            slots[index] = slot
        }
    }

    /// 1:1 verification: compares the two templates once both photos are analyzed.
    @ViewBuilder private var comparison: some View {
        ResultCard(title: "1:1 VERIFICATION") {
            if let first = slots[0].template, let second = slots[1].template {
                let score = FaceTemplate.verify(first, second)
                let same = score >= Sdk.matchThreshold
                Text(same ? "Same person" : "Different people")
                    .font(.title2.bold())
                    .foregroundStyle(same ? .green : .red)
                CallLog(text: String(format: "FaceTemplate.verify(template1, template2) → %.2f\n%.2f %@ threshold %.2f (set by the app)",
                                     score, score, same ? "≥" : "<", Sdk.matchThreshold)
                        + (slots[0].live && slots[1].live ? "" : "\nNote: at least one photo failed the liveness check."))
            } else {
                Text("Waiting for two faces").font(.title2.bold()).foregroundStyle(.secondary)
                Text("Both photos need exactly one face. Then FaceTemplate.verify(template1, template2) compares them.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}
