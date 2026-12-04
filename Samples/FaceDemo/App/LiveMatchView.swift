import SwiftUI
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// One "Stop on match" result from the live camera.
struct LiveMatch: Identifiable {
    let id = UUID()
    /// The face captured from the camera frame that matched.
    let faceCrop: UIImage?
    let person: Person
    /// The enrolled person's photo.
    let thumbnail: UIImage?
    let score: Float
    let liveness: Float
    /// Face sharpness (OFIQ, 0..100) of the captured face.
    let sharpness: Float
    let attributes: AttributeInfo?
    /// Front camera: faceCrop and the attributes are shown mirrored, like the preview.
    let mirrored: Bool
}

/// The live camera's "Stop on match" result: the face captured from the camera beside the
/// enrolled person's photo, with the match score, liveness, face sharpness and (Pro) attributes.
/// "Scan again" returns to the camera; "Done" closes the camera too.
struct LiveMatchView: View {
    let match: LiveMatch
    /// Called with true for "Done", false for "Scan again".
    let onClose: (Bool) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    HStack(alignment: .center, spacing: 8) {
                        face(match.faceCrop, "Camera")
                        Image(systemName: "checkmark.seal.fill")
                            .font(.title2).foregroundStyle(Color.live)
                            .padding(.bottom, 24)
                        face(match.thumbnail, "Enrolled")
                    }
                    Text(match.person.name)
                        .font(.title.bold()).foregroundStyle(Color.live)
                        .multilineTextAlignment(.center).lineLimit(2)
                        .padding(.top, 24)
                    Text(String(format: "Match score %.2f (threshold %.2f)", match.score, Config.matchThreshold))
                        .font(.subheadline).foregroundStyle(.secondary)
                        .padding(.top, 4)
                    HStack(spacing: 8) {
                        LivenessPill(score: match.liveness)
                        SharpnessPill(sharpness: match.sharpness)
                    }
                    .padding(.top, 16)
                    if let attributes = match.attributes {
                        Card { AttributesView(info: attributes, mirrored: match.mirrored) }
                            .padding(.top, 24)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .background(Color.screen)
            // Actions stay visible below the scrolling content.
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 12) {
                    Button { onClose(true) } label: {
                        Text("Done").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    Button { onClose(false) } label: {
                        Text("Scan again").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal, 24).padding(.vertical, 12)
                .background(Color.screen)
            }
            .navigationTitle("Person identified")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { onClose(false) } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Scan again")
                }
            }
        }
    }

    private func face(_ image: UIImage?, _ label: String) -> some View {
        VStack(spacing: 8) {
            FaceThumbnail(image: image, size: 128)
            Text(label).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
