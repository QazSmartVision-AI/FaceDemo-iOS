import SwiftUI
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// Analyzes a photo and identifies its face against the enrolled people (1:N).
struct IdentifyView: View {
    let photo: CGImage
    /// A front camera photo: the face crop and attributes are shown mirrored, like the preview.
    var mirrored = false

    /// A search result with the person's details resolved.
    private struct Candidate: Identifiable {
        let person: Person
        let score: Float
        var id: String { person.id }
    }

    private struct Outcome {
        let analysis: FaceAnalysis
        let candidates: [Candidate]
        let matchThumbnail: UIImage?
        let enrolled: Int
        let searchMillis: Double
    }

    @EnvironmentObject private var model: AppModel
    @State private var outcome: Outcome?
    @State private var error: String?
    /// Set when the photo has more than one face: each face is identified and listed.
    @State private var batch: [IdentifyOutcome]?

    var body: some View {
        Group {
            if let batch {
                batchResults(batch)
            } else {
                AnalysisContainer(analyzing: outcome == nil && error == nil, error: error) {
                    if let outcome { content(outcome) }
                }
            }
        }
        .background(Color.screen)
        .navigationTitle("Identify face")
        .navigationBarTitleDisplayMode(.inline)
        .task { await identify() }
    }

    private func content(_ outcome: Outcome) -> some View {
        let analysis = outcome.analysis
        let best = outcome.candidates.first
        let known = analysis.isLive && best.map { $0.score >= Config.matchThreshold } == true
        return ScrollView {
            VStack(spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    labeled("Photo") { FaceThumbnail(image: analysis.faceCrop, size: 130) }
                    labeled("Best match") {
                        FaceThumbnail(image: known ? outcome.matchThumbnail : nil, size: 130,
                                      symbol: analysis.isLive ? "person.crop.square" : "exclamationmark.triangle")
                    }
                }
                HStack(spacing: 8) {
                    if let liveness = analysis.liveness { LivenessPill(score: liveness.score) }
                    if let sharpness = analysis.sharpness { SharpnessPill(sharpness: sharpness) }
                }
                Card { result(outcome, known: known) }
                if let attributes = analysis.attributes {
                    Card { AttributesView(info: attributes, mirrored: mirrored) }
                }
                if analysis.isLive && outcome.enrolled > 0 {
                    Card { candidates(outcome) }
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

    @ViewBuilder private func result(_ outcome: Outcome, known: Bool) -> some View {
        if !outcome.analysis.isLive {
            // Never identify a presentation attack.
            title("Spoof detected", color: .spoof)
            Text("The liveness check failed, so the face was not identified.").foregroundStyle(.secondary)
        } else if outcome.enrolled == 0 {
            title("No one is enrolled yet", color: .primary)
            Text("Enroll a face first, then identify.").foregroundStyle(.secondary)
        } else if known, let best = outcome.candidates.first {
            title(best.person.name, color: .live)
            Text(String(format: "Match score %.2f (threshold %.2f)", best.score, Config.matchThreshold))
                .foregroundStyle(.secondary)
        } else {
            title("Unknown person", color: .primary)
            Text(String(format: "No enrolled person scored above %.2f.", Config.matchThreshold))
                .foregroundStyle(.secondary)
        }
    }

    private func candidates(_ outcome: Outcome) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(String(format: "Top matches · %@ searched in %.1f ms",
                        outcome.enrolled == 1 ? "1 person" : "\(outcome.enrolled) people", outcome.searchMillis))
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(outcome.candidates) { candidate in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(candidate.person.name)
                        Spacer()
                        Text(String(format: "%.2f", candidate.score)).monospacedDigit()
                    }
                    .font(.subheadline)
                    ProgressView(value: Double(max(0, min(1, candidate.score))))
                        .tint(candidate.score >= Config.matchThreshold ? .live : .gray)
                }
            }
        }
    }

    private func title(_ text: String, color: Color) -> some View {
        Text(text).font(.title2.bold()).foregroundStyle(color)
    }

    private func labeled<Content: View>(_ label: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 6) {
            content()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    /// The results of a multi-face identification: each face, its liveness, and its best enrolled match.
    private func batchResults(_ outcomes: [IdentifyOutcome]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(outcomes.count) faces found").font(.headline)
                ForEach(outcomes) { outcome in
                    Card {
                        HStack(alignment: .top, spacing: 12) {
                            FaceThumbnail(image: outcome.known ? outcome.matchThumbnail ?? outcome.crop : outcome.crop, size: 64)
                            VStack(alignment: .leading, spacing: 4) {
                                batchTitle(outcome)
                                batchDetail(outcome)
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

    @ViewBuilder private func batchTitle(_ outcome: IdentifyOutcome) -> some View {
        if !outcome.live {
            Text("Spoof detected").font(.headline).foregroundStyle(.red)
        } else if outcome.known, let best = outcome.best {
            Text(best.name).font(.headline).foregroundStyle(.green)
        } else {
            Text("Unknown person").font(.headline)
        }
    }

    @ViewBuilder private func batchDetail(_ outcome: IdentifyOutcome) -> some View {
        if !outcome.live {
            Text(String(format: "Liveness %.2f, not identified", outcome.liveness))
                .font(.footnote).foregroundStyle(.secondary)
        } else if let best = outcome.best {
            Text(String(format: "Score %.2f · threshold %.2f", best.score, Config.matchThreshold))
                .font(.footnote).foregroundStyle(.secondary)
        } else {
            Text("No one is enrolled yet").font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func identify() async {
        guard outcome == nil, batch == nil else { return }
        let photo = photo
        let mirrored = mirrored
        do {
            let count = try await offMain { try BatchEnroll.faceCount(photo) }
            if count > 1 {
                batch = try await offMain { try BatchIdentify.run(photo, mirrored: mirrored) }
                return
            }
            let result = try await offMain { () -> Outcome in
                let analysis = try FaceAnalysis.run(DemoEngine.shared.face(), photo: photo, mirrorCrop: mirrored)
                let store = DemoEngine.shared.store
                let start = DispatchTime.now()
                let candidates = analysis.template.map { template in
                    store.search(template, maxResults: Config.topMatches).compactMap { match in
                        store.person(match.id).map { Candidate(person: $0, score: match.score) }
                    }
                } ?? []
                let millis = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1e6
                return Outcome(analysis: analysis, candidates: candidates,
                               matchThumbnail: candidates.first.flatMap { store.thumbnail($0.person.id) },
                               enrolled: store.count, searchMillis: millis)
            }
            if let problem = result.analysis.problem {
                error = problem
                return
            }
            outcome = result
        } catch {
            self.error = "Something went wrong: \(describe(error))"
        }
    }
}
