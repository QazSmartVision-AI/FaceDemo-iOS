import PhotosUI
import SwiftUI
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

@main
struct FaceDemoApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            HomeView().environmentObject(model)
        }
    }
}

/// A photo chosen for enrolling or identifying.
final class Photo: Hashable {
    let image: CGImage
    /// Taken with the front camera: its face crop is shown mirrored, like the camera preview.
    let mirrored: Bool
    init(_ image: CGImage, mirrored: Bool = false) {
        self.image = image
        self.mirrored = mirrored
    }
    static func == (lhs: Photo, rhs: Photo) -> Bool { lhs === rhs }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

enum Route: Hashable {
    case enroll(Photo), identify(Photo), enrolled, quickstart
}

/// App-wide state shown on the home screen.
@MainActor
final class AppModel: ObservableObject {
    enum LicenseState {
        case checking, active, missing, failed(String)
    }

    @Published var license = LicenseState.checking
    @Published var enrolledCount = 0
    @Published var path: [Route] = []
    @Published var toast: String?

    var isActive: Bool {
        if case .active = license { return true }
        return false
    }

    /// Creates the SDK (checking the license and loading the models) and counts the enrolled
    /// faces, off the main thread.
    func refresh() async {
        enrolledCount = (try? await offMain { DemoEngine.shared.store.count }) ?? 0
        guard SampleLicense.current != nil else {
            license = .missing
            return
        }
        if !isActive { license = .checking }
        do {
            _ = try await offMain { try DemoEngine.shared.face() }
            license = .active
        } catch {
            license = .failed(describe(error))
        }
    }

    func show(_ message: String) {
        toast = message
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if toast == message { toast = nil }
        }
    }
}

/// Home: Enroll, Identify, the enrolled faces and the license.
struct HomeView: View {
    /// What the chosen photo is for.
    private enum Action { case enroll, identify }

    @EnvironmentObject private var model: AppModel
    @State private var pending = Action.enroll
    @State private var showGallery = false
    @State private var galleryItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showLive = false

    var body: some View {
        NavigationStack(path: $model.path) {
            GeometryReader { geometry in
            ScrollView {
                header(topInset: geometry.safeAreaInsets.top,
                       tall: geometry.size.height + geometry.safeAreaInsets.top + geometry.safeAreaInsets.bottom >= 720)
                VStack(alignment: .leading, spacing: 8) {
                    Menu {
                        sourceButtons(for: .enroll)
                    } label: {
                        card("Enroll face", "From a photo or the camera", symbol: "person.badge.plus")
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .disabled(!model.isActive)
                    .opacity(model.isActive ? 1 : 0.5)
                    Menu {
                        Button { showLive = true } label: { Label("Live camera", systemImage: "video") }
                            .disabled(!CameraPicker.isAvailable)
                        sourceButtons(for: .identify)
                    } label: {
                        card("Identify face", "Live camera or a photo", symbol: "person.crop.rectangle")
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .disabled(!model.isActive)
                    .opacity(model.isActive ? 1 : 0.5)
                    NavigationLink(value: Route.enrolled) {
                        card("Enrolled faces", model.enrolledCount == 1 ? "1 person" : "\(model.enrolledCount) people",
                             symbol: "person.3")
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: Route.quickstart) {
                        card("Quickstart", "Add the SDK, read a first result", symbol: "book")
                    }
                    .buttonStyle(.plain)
                    licenseCard
                }
                .padding(20)
            }
            .background(Color.screen)
            // Like the Android demo, the brand header runs up under the status bar.
            .ignoresSafeArea(.container, edges: .top)
            }
            .toolbar(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .enroll(let photo): EnrollView(photo: photo.image, mirrored: photo.mirrored)
                case .identify(let photo): IdentifyView(photo: photo.image, mirrored: photo.mirrored)
                case .enrolled: EnrolledView()
                case .quickstart: QuickstartView()
                }
            }
        }
        .overlay(alignment: .bottom) { toast }
        .task { await model.refresh() }
        .onChange(of: model.path) { path in
            if path.isEmpty { Task { await model.refresh() } }
        }
        .photosPicker(isPresented: $showGallery, selection: $galleryItem, matching: .images)
        .onChange(of: galleryItem) { item in
            guard let item else { return }
            galleryItem = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = ImageTools.decode(data, maxEdge: maxImageEdge) {
                    open(image)
                } else {
                    model.show("The photo could not be opened.")
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { photo, front in
                showCamera = false
                if let photo, let image = ImageTools.upright(photo, maxEdge: maxImageEdge) {
                    open(image, mirrored: front)
                }
            }
            .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showLive, onDismiss: { Task { await model.refresh() } }) {
            LiveIdentifyView()
        }
    }

    /// Brand header: logo, brand name, app name and tagline on the brand gradient. Sizes match
    /// the Android demo: roomier on phones at least 720 pt tall, compact on shorter ones.
    private func header(topInset: CGFloat, tall: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                BrandLogo(size: 40)
                Text("QazSmartVision.AI").font(.system(size: 18, weight: .bold))
            }
            Text(Edition.appName)
                .font(.system(size: tall ? 36 : 28, weight: .bold))
                .padding(.top, 12)
            Text(Edition.tagline)
                .font(.system(size: tall ? 16 : 14))
                .lineSpacing(6)  // line height 22 / 20, as on Android
                .opacity(0.85)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 22)
        .padding(.top, topInset + (tall ? 14 : 12))
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack(alignment: .topTrailing) {
                LinearGradient(colors: [.brandPrimary, .brandBright], startPoint: .topLeading, endPoint: .bottomTrailing)
                // Soft rings for depth.
                Circle().stroke(.white.opacity(0.08), lineWidth: 26)
                    .frame(width: 220, height: 220)
                    .offset(x: 70, y: topInset - 40)
                Circle().fill(.white.opacity(0.06))
                    .frame(width: 120, height: 120)
                    .offset(x: 30, y: topInset + 80)
            }
            .clipShape(UnevenRoundedCorners(radius: 24)))
    }

    @ViewBuilder private func sourceButtons(for action: Action) -> some View {
        Button {
            pending = action
            showCamera = true
        } label: { Label("Take a photo", systemImage: "camera") }
            .disabled(!CameraPicker.isAvailable)
        Button {
            pending = action
            showGallery = true
        } label: { Label("Choose from gallery", systemImage: "photo.on.rectangle") }
    }

    private func open(_ image: CGImage, mirrored: Bool = false) {
        let photo = Photo(image, mirrored: mirrored)
        model.path.append(pending == .enroll ? .enroll(photo) : .identify(photo))
    }

    private func card(_ title: String, _ subtitle: String, symbol: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Color.onPrimaryContainer)
                .frame(width: 52, height: 52)
                .background(Color.primaryContainer, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(.primary)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: 16))
    }

    private var licenseCard: some View {
        let (symbol, color, container, text): (String, Color, Color, String) = {
            switch model.license {
            case .checking: return ("hourglass", .secondary, .primaryContainer, "Checking…")
            case .active: return ("checkmark.shield.fill", .live, .liveContainer, "Activated")
            case .missing: return ("key.fill", .unknown, .unknown.opacity(0.15), "No license · add one to Licenses.plist")
            case .failed(let message): return ("xmark.shield.fill", .spoof, .spoofContainer, "Not activated · \(message)")
            }
        }()
        return HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: 52, height: 52)
                .background(container, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("License").font(.headline).foregroundStyle(.primary)
                Text(text).font(.subheadline).foregroundStyle(color).multilineTextAlignment(.leading)
            }
            Spacer()
        }
        .padding()
        .background(Color.surface, in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder private var toast: some View {
        if let message = model.toast {
            Text(message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.black.opacity(0.8), in: Capsule())
                .padding(.bottom, 24)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .onTapGesture { model.toast = nil }
        }
    }
}

/// A rectangle with rounded bottom corners (UnevenRoundedRectangle needs iOS 17).
struct UnevenRoundedCorners: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(roundedRect: rect, byRoundingCorners: [.bottomLeft, .bottomRight],
                          cornerRadii: CGSize(width: radius, height: radius)).cgPath)
    }
}
