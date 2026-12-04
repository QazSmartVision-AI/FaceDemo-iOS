import SwiftUI
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// Analyzes a photo and enrolls its face under a name.
struct EnrollView: View {
    let photo: CGImage
    /// A front camera photo: the face crop and attributes are shown mirrored, like the preview.
    var mirrored = false

    @EnvironmentObject private var model: AppModel
    @State private var analysis: FaceAnalysis?
    @State private var error: String?
    @State private var similar: (person: Person, score: Float)?
    @State private var name = ""
    @State private var saving = false

    var body: some View {
        AnalysisContainer(analyzing: analysis == nil && error == nil, error: error) {
            if let analysis { content(analysis) }
        }
        .background(Color.screen)
        .navigationTitle("Enroll face")
        .navigationBarTitleDisplayMode(.inline)
        .task { await analyze() }
    }

    private func content(_ analysis: FaceAnalysis) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                FaceThumbnail(image: analysis.faceCrop, size: 180)
                HStack(spacing: 8) {
                    if let liveness = analysis.liveness { LivenessPill(score: liveness.score) }
                    if let sharpness = analysis.sharpness { SharpnessPill(sharpness: sharpness) }
                }
                if let attributes = analysis.attributes {
                    Card { AttributesView(info: attributes, mirrored: mirrored) }
                }
                Card {
                    if let similar {
                        // Probably someone already enrolled: suggest adding this photo to them.
                        Label(String(format: "This looks like %@ (score %.2f). Saving under the same name adds this photo to them.",
                                     similar.person.name, similar.score), systemImage: "person.fill.questionmark")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Text("Name").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    TextField("Name", text: $name)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                    Button {
                        enroll(analysis)
                    } label: {
                        Text("Enroll").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(name.trimmed.isEmpty || saving)
                }
            }
            .padding()
        }
    }

    private func analyze() async {
        guard analysis == nil else { return }
        let photo = photo
        let mirrored = mirrored
        do {
            let (result, best, names) = try await offMain { () -> (FaceAnalysis, (Person, Float)?, [String]) in
                let result = try FaceAnalysis.run(DemoEngine.shared.face(), photo: photo, mirrorCrop: mirrored)
                let store = DemoEngine.shared.store
                let best = result.template
                    .flatMap { store.search($0, maxResults: 1).first }
                    .flatMap { match in
                        match.score >= Config.matchThreshold ? store.person(match.id).map { ($0, match.score) } : nil
                    }
                return (result, best, store.people.map(\.name))
            }
            if let problem = result.problem {
                error = problem
                return
            }
            similar = best
            name = best?.0.name ?? Names.random(excluding: names)
            analysis = result
        } catch {
            self.error = "Something went wrong: \(describe(error))"
        }
    }

    private func enroll(_ analysis: FaceAnalysis) {
        guard let template = analysis.template, let crop = analysis.faceCrop else { return }
        saving = true
        let name = name.trimmed
        Task {
            do {
                let (person, existed) = try await offMain { () -> (Person, Bool) in
                    let store = DemoEngine.shared.store
                    let existed = store.person(named: name) != nil
                    return (try store.enroll(name: name, template: template, faceCrop: crop), existed)
                }
                model.show(existed ? "Added photo \(person.photoCount) for \(person.name)" : "\(person.name) enrolled")
                model.path.removeAll()
            } catch {
                saving = false
                model.show("Something went wrong: \(describe(error))")
            }
        }
    }
}
