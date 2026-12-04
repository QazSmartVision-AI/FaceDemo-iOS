import SwiftUI
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// 1:N identification: who, among the enrolled people, is in this photo?
///
/// The SDK provides 1:1 verification; 1:N is built on it. Enrolling stores the face template
/// from `PhotoAnalysis`. Identifying compares the new template with every enrolled one using
/// `FaceTemplate.verify` and picks the highest score (see `identify`). In a real app, save
/// templates with `FaceTemplate.serialized()` and load them with `FaceTemplate(serialized:)`;
/// here they are kept in memory.
struct IdentifyView: View {
    /// An enrolled person.
    private struct Person: Identifiable {
        let id = UUID()
        let name: String
        let template: FaceTemplate
        let face: UIImage?
    }

    /// One 1:N result.
    private struct Match {
        let person: Person
        let score: Float
    }

    private static let topResults = 3

    @State private var enrolled: [Person] = []
    @State private var enrollStatus = "Add photos with one face each. Their templates are kept for the search."
    @State private var probe: UIImage?
    @State private var identifyStatus = "Choose a photo to identify."
    @State private var probeTemplate: FaceTemplate?
    @State private var identified = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("1:N is built on 1:1: the new face's template is compared with every enrolled template using FaceTemplate.verify, and the highest score wins.")
                    .foregroundStyle(.secondary)

                Text("1. Enroll faces").font(.headline)
                PhotoButtons { analyze($0, enroll: true) } onError: { enrollStatus = $0 }
                CallLog(text: enrollStatus)
                Text(enrolled.count == 1 ? "1 person enrolled" : "\(enrolled.count) people enrolled")
                    .font(.subheadline.weight(.semibold))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(enrolled) { person in
                            VStack(spacing: 4) {
                                faceImage(person.face).frame(width: 64, height: 64)
                                Text(person.name).font(.caption)
                            }
                        }
                    }
                }

                Text("2. Identify a photo").font(.headline)
                PhotoButtons { analyze($0, enroll: false) } onError: { identifyStatus = $0 }
                if let probe {
                    Image(uiImage: probe)
                        .resizable().scaledToFit()
                        .frame(maxHeight: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                CallLog(text: identifyStatus)
                identification
            }
            .padding()
        }
        .navigationTitle("1:N Identification")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func faceImage(_ image: UIImage?) -> some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "person.crop.square").resizable().scaledToFit().foregroundStyle(.secondary)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    /// Runs the SDK on the photo, then enrolls it or identifies it.
    private func analyze(_ photo: CGImage, enroll: Bool) {
        if enroll { enrollStatus = "Analyzing…" } else { identifyStatus = "Analyzing…" }
        Task {
            do {
                let analysis = try await offMain { try PhotoAnalysis.run(try Sdk.get(), photo: photo) }
                if enroll {
                    enrollStatus = analysis.log
                    if let template = analysis.template {
                        // Enrolling = keeping the template (and a name) for later searches.
                        let person = Person(name: "Person \(enrolled.count + 1)", template: template,
                                            face: ImageTools.cropFace(photo, face: analysis.faces[0].bounds, size: 160))
                        enrolled.append(person)
                        enrollStatus += "\n→ enrolled as \(person.name)"
                    }
                } else {
                    identifyStatus = analysis.log
                    probe = ImageTools.withFaceBoxes(photo, faces: analysis.faces.map(\.bounds))
                    probeTemplate = analysis.template
                    identified = true
                }
            } catch {
                if enroll { enrollStatus = describe(error) } else { identifyStatus = describe(error) }
            }
        }
    }

    /// 1:N identification: FaceTemplate.verify(probe, each enrolled template), highest score
    /// first. This is the whole search.
    private func identify(_ probe: FaceTemplate) -> [Match] {
        enrolled.map { Match(person: $0, score: FaceTemplate.verify(probe, $0.template)) }
            .sorted { $0.score > $1.score }
    }

    @ViewBuilder private var identification: some View {
        ResultCard(title: "1:N IDENTIFICATION") {
            if !identified {
                Text("Waiting for a photo").font(.title2.bold()).foregroundStyle(.secondary)
            } else if let probeTemplate {
                if enrolled.isEmpty {
                    Text("No one enrolled yet").font(.title2.bold()).foregroundStyle(.secondary)
                    Text("Enroll at least one face in step 1.").font(.footnote).foregroundStyle(.secondary)
                } else {
                    let matches = identify(probeTemplate)
                    let best = matches[0]
                    let known = best.score >= Sdk.matchThreshold
                    Text(known ? best.person.name : "Unknown person")
                        .font(.title2.bold())
                        .foregroundStyle(known ? .green : .red)
                    CallLog(text: matches.prefix(Self.topResults)
                        .map { String(format: "verify(probe, %@) → %.2f", $0.person.name, $0.score) }
                        .joined(separator: "\n")
                        + (matches.count > Self.topResults ? "\n… and \(matches.count - Self.topResults) more" : "")
                        + String(format: "\nbest %.2f %@ threshold %.2f (set by the app)\n%d templates compared",
                                 best.score, known ? "≥" : "<", Sdk.matchThreshold, matches.count))
                }
            } else {
                Text("No single face to identify").font(.title2.bold()).foregroundStyle(.secondary)
            }
        }
    }
}
