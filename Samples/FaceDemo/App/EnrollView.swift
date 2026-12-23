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
    /// Set when the photo has more than one face: those faces are enrolled automatically.
    @State private var batch: [EnrollOutcome]?

    var body: some View {
        Group {
            if let batch {
                batchResults(batch)
            } else {
                AnalysisContainer(analyzing: analysis == nil && error == nil, error: error) {
                    if let analysis { content(analysis) }
                }
            }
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

    /// The results of a multi-face enrollment: each face and whether it made a new person or joined one.
    private func batchResults(_ outcomes: [EnrollOutcome]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(outcomes.count) faces found and enrolled").font(.headline)
                ForEach(outcomes) { outcome in
                    Card {
                        HStack(spacing: 12) {
                            FaceThumbnail(image: outcome.crop, size: 64)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(outcome.name).font(.headline)
                                Text(outcomeText(outcome)).font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                Button {
                    model.path.removeAll()
                } label: {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }

    private func outcomeText(_ outcome: EnrollOutcome) -> String {
        if outcome.added, let score = outcome.score {
            return String(format: "Added to this person · score %.2f · %d photos", score, outcome.photoCount)
        }
        return "New person enrolled"
    }

    private func analyze() async {
        guard analysis == nil, batch == nil else { return }
        let photo = photo
        let mirrored = mirrored
        do {
            let count = try await offMain { try BatchEnroll.faceCount(photo) }
            if count > 1 {
                let outcomes = try await offMain { try BatchEnroll.run(photo, mirrored: mirrored) }
                batch = outcomes
                return
            }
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
