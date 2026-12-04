import AVFoundation
import CoreImage
import SwiftUI
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// Real-time 1:N identification. For every camera frame with exactly one face it runs
/// liveness, extracts a template and searches the enrolled faces. Scores are smoothed over a
/// few frames so the result doesn't flicker. In "Stop on match" mode (the default), a live
/// enrolled match stops the analysis and opens [LiveMatchView] with the captured face.
struct LiveIdentifyView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var camera = LiveCamera()
    /// "Done" on the match screen: close the camera too, once that screen is gone.
    @State private var closeAfterMatch = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraPreview(session: camera.session).ignoresSafeArea()
            GeometryReader { geometry in
                if let frame = camera.frame {
                    ForEach(frame.boxes.indices, id: \.self) { index in
                        box(frame.boxes[index], frame: frame, in: geometry.size)
                    }
                }
            }
            .ignoresSafeArea()

            VStack {
                topBar
                Spacer()
                if let hint = camera.frame?.hint {
                    Text(hint)
                        .font(.headline).foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(.black.opacity(0.6), in: Capsule())
                        .padding(.bottom, 24)
                } else if let panel = camera.frame?.panel {
                    panelView(panel, mirrored: camera.frame?.mirrored ?? false)
                }
            }
            .padding()

            if let failure = camera.failure {
                VStack(spacing: 16) {
                    Text(failure).foregroundStyle(.white).multilineTextAlignment(.center)
                    Button("Close") { dismiss() }.buttonStyle(.borderedProminent)
                }
                .padding()
            }
        }
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
        // Presenting the match screen hides this one (onDisappear stops the camera), and onAppear
        // isn't reliably called again when it closes, so restart and resume here.
        .fullScreenCover(item: $camera.match, onDismiss: {
            if closeAfterMatch {
                dismiss()
            } else {
                camera.start()
                camera.resume()
            }
        }) { match in
            LiveMatchView(match: match) { done in
                closeAfterMatch = done
                camera.match = nil
            }
        }
    }

    private var topBar: some View {
        VStack(spacing: 6) {
            HStack {
            Button { dismiss() } label: { circleIcon("xmark") }
                .accessibilityLabel("Close")
            Spacer()
            Text(camera.frame?.stats ?? "")
                .font(.caption.monospacedDigit()).foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(.black.opacity(0.5), in: Capsule())
            Spacer()
            Button { camera.switchCamera() } label: { circleIcon("arrow.triangle.2.circlepath.camera") }
                .accessibilityLabel("Switch camera")
            }
            modePicker
        }
    }

    /// Keep analyzing, or stop and show the result once an enrolled person matches.
    private var modePicker: some View {
        HStack(spacing: 0) {
            modeOption("Real-time", selected: !camera.stopOnMatch) { camera.setStopOnMatch(false) }
            modeOption("Stop on match", selected: camera.stopOnMatch) { camera.setStopOnMatch(true) }
        }
        .padding(3)
        .background(.black.opacity(0.4), in: Capsule())
    }

    private func modeOption(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? Color.brandPrimary : .white)
                .padding(.horizontal, 16)
                .frame(minHeight: 34)
                .background(selected ? Color.white : Color.clear, in: Capsule())
                // The whole pill is tappable, not only the text (a clear background isn't hit).
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func circleIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.headline).foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(.black.opacity(0.5), in: Circle())
    }

    /// Maps a face box from image pixels to the aspect-filled, possibly mirrored preview.
    private func box(_ box: LiveFrame.Box, frame: LiveFrame, in size: CGSize) -> some View {
        let image = frame.imageSize
        let scale = max(size.width / image.width, size.height / image.height)
        let dx = (size.width - image.width * scale) / 2
        let dy = (size.height - image.height * scale) / 2
        let x = frame.mirrored ? image.width - box.rect.maxX : box.rect.minX
        let rect = CGRect(x: x * scale + dx, y: box.rect.minY * scale + dy,
                          width: box.rect.width * scale, height: box.rect.height * scale)
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 10)
                .stroke(box.color, lineWidth: 3)
                .frame(width: rect.width, height: rect.height)
            if let label = box.label {
                Text(label)
                    .font(.caption.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(box.color, in: Capsule())
                    .offset(y: -28)
            }
        }
        .position(x: rect.midX, y: rect.midY)
    }

    private func panelView(_ panel: LiveFrame.Panel, mirrored: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                FaceThumbnail(image: panel.thumbnail, size: 56, symbol: panel.symbol)
                VStack(alignment: .leading, spacing: 2) {
                    Text(panel.title).font(.headline).foregroundStyle(panel.titleColor)
                    Text(panel.detail).font(.subheadline).foregroundStyle(.white.opacity(0.8))
                }
                Spacer()
            }
            HStack(spacing: 8) {
                LivenessPill(score: panel.liveness)
                SharpnessPill(sharpness: panel.sharpness, onDark: true)
            }
            if let attributes = panel.attributes {
                AttributesView(info: attributes, mirrored: mirrored, onDark: true)
            }
        }
        .padding()
        .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 20))
    }
}

/// What the screen shows for one analyzed frame.
struct LiveFrame {
    struct Box {
        let rect: CGRect
        let color: Color
        let label: String?
    }

    struct Panel {
        let title: String
        let titleColor: Color
        let detail: String
        let thumbnail: UIImage?
        let symbol: String
        let liveness: Float
        /// Face sharpness (OFIQ, 0..100) from detection, for this frame.
        let sharpness: Float
        let attributes: AttributeInfo?
    }

    let imageSize: CGSize
    let mirrored: Bool
    let boxes: [Box]
    let hint: String?
    let panel: Panel?
    let stats: String
}

/// Runs the camera and analyzes its frames off the main thread.
final class LiveCamera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    /// Frames that vote on the identity.
    private static let voteWindow = 5
    /// Votes needed before a name (or "unknown") is shown.
    private static let votesNeeded = 3
    /// Weight of the newest liveness score in the running average.
    private static let livenessSmoothing: Float = 0.4
    private static let unknown = ""

    private static let stopOnMatchKey = "stopOnMatch"

    let session = AVCaptureSession()
    @Published private(set) var frame: LiveFrame?
    @Published private(set) var failure: String?
    /// The match shown by "Stop on match"; analysis holds until it is cleared and [resume] runs.
    @Published var match: LiveMatch?
    /// "Stop on match" mode, remembered between launches.
    @Published private(set) var stopOnMatch =
        UserDefaults.standard.object(forKey: LiveCamera.stopOnMatchKey) as? Bool ?? true
    /// Bumped by [resume], so a match found before it is not shown after it. Guarded by the lock.
    private var generation = 0
    private let generationLock = NSLock()

    private var currentGeneration: Int {
        generationLock.lock()
        defer { generationLock.unlock() }
        return generation
    }

    private let sessionQueue = DispatchQueue(label: "LiveCamera.session")
    private let analysisQueue = DispatchQueue(label: "LiveCamera.analysis")
    private let output = AVCaptureVideoDataOutput()
    private let context = CIContext()
    private var useFront = true

    // Used only on analysisQueue.
    private var mirrored = true
    private var analyzeStopOnMatch = true
    /// True while a match is shown; frames are skipped.
    private var holding = false
    /// When the camera last started, or 0 once its frames are bright enough. Right after it
    /// starts, auto exposure is still dark; those frames are skipped (see captureOutput).
    private var warmingUpSince: CFTimeInterval = 0
    private var votes: [String] = []
    private var smoothedLiveness: Float = -1
    private var lastFrameAt: CFTimeInterval = 0
    private var fps: Double = 0

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            guard granted else {
                self.fail("Camera permission is needed for live identification. Allow it in Settings.")
                return
            }
            self.sessionQueue.async {
                guard !self.session.isRunning else { return }
                self.configure()
                self.session.startRunning()
                self.startWarmUp()
            }
        }
        let stop = stopOnMatch
        analysisQueue.async { self.analyzeStopOnMatch = stop }
    }

    func stop() {
        sessionQueue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func switchCamera() {
        sessionQueue.async {
            self.useFront.toggle()
            self.configure()
            self.startWarmUp()
        }
        resume()
    }

    /// Switches mode, remembers it and, when leaving "Stop on match", drops a held result.
    /// Main thread.
    func setStopOnMatch(_ stop: Bool) {
        stopOnMatch = stop
        UserDefaults.standard.set(stop, forKey: Self.stopOnMatchKey)
        analysisQueue.async { self.analyzeStopOnMatch = stop }
        if !stop { resume() }
    }

    /// Clears the shown result and starts analyzing again (earlier votes and liveness are kept).
    /// Main thread.
    func resume() {
        generationLock.lock()
        generation += 1
        generationLock.unlock()
        frame = nil
        analysisQueue.async { self.holding = false }
    }

    /// Runs on sessionQueue after the camera (re)starts.
    private func startWarmUp() {
        let now = CACurrentMediaTime()
        analysisQueue.async { self.warmingUpSince = now }
    }

    /// Runs on sessionQueue.
    private func configure() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.inputs.forEach { session.removeInput($0) }

        let position: AVCaptureDevice.Position = useFront ? .front : .back
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
                ?? AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
            fail("The camera is not available.")
            return
        }
        session.addInput(input)
        // 1280×720, like the Android demo's analysis: faces get enough pixels for a meaningful
        // sharpness score.
        session.sessionPreset = session.canSetSessionPreset(.hd1280x720) ? .hd1280x720 : .vga640x480

        if !session.outputs.contains(output) {
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            output.alwaysDiscardsLateVideoFrames = true  // analyze only the latest frame
            output.setSampleBufferDelegate(self, queue: analysisQueue)
            guard session.canAddOutput(output) else {
                fail("The camera is not available.")
                return
            }
            session.addOutput(output)
        }
        // Upright and unmirrored, as the SDK expects. The preview mirrors the front camera,
        // so boxes are mirrored when drawn.
        if let connection = output.connection(with: .video) {
            if connection.isVideoOrientationSupported { connection.videoOrientation = .portrait }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
        }
        let front = device.position == .front
        analysisQueue.async { self.mirrored = front }
    }

    /// Runs on analysisQueue for every frame.
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard !holding, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let start = CACurrentMediaTime()
        let ciImage = CIImage(cvPixelBuffer: buffer)
        // Just after the camera starts, skip frames until auto exposure has brightened them
        // (at most Config.warmUpSeconds, so a dark room is still analyzed).
        if warmingUpSince != 0 {
            if meanBrightness(ciImage) < Config.darkFrameLevel && start - warmingUpSince < Config.warmUpSeconds {
                publish(start, LiveFrame(imageSize: ciImage.extent.size, mirrored: mirrored, boxes: [],
                                         hint: "Adjusting to the light…", panel: nil, stats: ""))
                return
            }
            warmingUpSince = 0
        }
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else { return }
        let size = CGSize(width: cgImage.width, height: cgImage.height)
        let frameGeneration = currentGeneration
        do {
            let qsv = try DemoEngine.shared.face()
            let store = DemoEngine.shared.store
            let image = try FaceImage(cgImage)
            let faces = try qsv.detect(image)

            guard faces.count == 1, let face = faces.first else {
                publish(start, LiveFrame(
                    imageSize: size, mirrored: mirrored,
                    boxes: faces.map { .init(rect: $0.bounds, color: .brand, label: nil) },
                    hint: faces.isEmpty
                        ? (meanBrightness(ciImage) < 12 ? "The camera image is dark. Is the camera covered?" : "Look at the camera")
                        : "Only one face at a time, please",
                    panel: nil, stats: ""))
                return
            }

            let liveness = try qsv.checkLiveness(image, face: face)
            smoothedLiveness = smoothedLiveness < 0 ? liveness.score
                : (1 - Self.livenessSmoothing) * smoothedLiveness + Self.livenessSmoothing * liveness.score
            let live = smoothedLiveness >= Config.livenessThreshold

            let template = try qsv.extractTemplate(image, face: face)
            let attributes = try Edition.analyzeAttributes(qsv, image: image, face: face)
            let best = store.search(template, maxResults: 1).first
            vote(best.map { $0.score >= Config.matchThreshold ? $0.id : Self.unknown } ?? Self.unknown)
            let decided = decidedIdentity()
            let person = decided.flatMap { $0 == Self.unknown ? nil : store.person($0) }
            // This frame's best score.
            let bestScore = best?.score ?? 0
            let sharpness = face.sharpness

            let label: String
            let color: Color
            let panel: LiveFrame.Panel
            if !live {
                (label, color) = ("Spoof", .spoof)
                panel = .init(title: "Spoof detected", titleColor: .red,
                              detail: "The liveness check failed, so the face was not identified.",
                              thumbnail: nil, symbol: "exclamationmark.triangle",
                              liveness: smoothedLiveness, sharpness: sharpness, attributes: attributes)
            } else if store.count == 0 {
                (label, color) = ("Identifying…", .brand)
                panel = .init(title: "No one is enrolled yet", titleColor: .white,
                              detail: "Enroll a face first, then identify.", thumbnail: nil,
                              symbol: "person.crop.square",
                              liveness: smoothedLiveness, sharpness: sharpness, attributes: attributes)
            } else if let person {
                (label, color) = (person.name, .live)
                panel = .init(title: person.name, titleColor: .green,
                              detail: String(format: "Match score %.2f (threshold %.2f)", bestScore, Config.matchThreshold),
                              thumbnail: store.thumbnail(person.id), symbol: "person.crop.square",
                              liveness: smoothedLiveness, sharpness: sharpness, attributes: attributes)
            } else if decided != nil {
                (label, color) = ("Unknown person", .unknown)
                panel = .init(title: "Unknown person", titleColor: .white,
                              detail: String(format: "Closest score %.2f (threshold %.2f)", bestScore, Config.matchThreshold),
                              thumbnail: nil, symbol: "person.crop.square",
                              liveness: smoothedLiveness, sharpness: sharpness, attributes: attributes)
            } else {
                (label, color) = ("Identifying…", .brand)
                panel = .init(title: "Identifying…", titleColor: .white, detail: "Hold still for a moment.",
                              thumbnail: nil, symbol: "person.crop.square",
                              liveness: smoothedLiveness, sharpness: sharpness, attributes: attributes)
            }
            // In "Stop on match" mode, a live enrolled match ends analysis and opens the result.
            // This frame must match the decided person by itself, so the result shows a frame that
            // was recognized (not one carried by earlier votes, such as a dark frame).
            let frameMatches = best != nil && best?.id == decided && bestScore >= Config.matchThreshold
            if analyzeStopOnMatch && live, let person, frameMatches {
                holding = true
                let match = LiveMatch(
                    faceCrop: ImageTools.cropFace(cgImage, face: face.bounds, size: 320, mirror: mirrored),
                    person: person, thumbnail: store.thumbnail(person.id), score: bestScore,
                    liveness: smoothedLiveness, sharpness: sharpness, attributes: attributes, mirrored: mirrored)
                DispatchQueue.main.async {
                    if frameGeneration == self.currentGeneration { self.match = match }
                }
            }
            publish(start, LiveFrame(imageSize: size, mirrored: mirrored,
                                     boxes: [.init(rect: face.bounds, color: color, label: label)],
                                     hint: nil, panel: panel, stats: ""))
        } catch {
            fail(describe(error))
        }
    }

    /// Publishes a frame with an up-to-date frame-rate readout.
    private func publish(_ frameStart: CFTimeInterval, _ result: LiveFrame) {
        let now = CACurrentMediaTime()
        if lastFrameAt > 0 {
            let instant = 1 / max(0.001, now - lastFrameAt)
            fps = fps == 0 ? instant : 0.8 * fps + 0.2 * instant
        }
        lastFrameAt = now
        let stats = String(format: "%.1f fps · %d ms", fps, Int((now - frameStart) * 1000))
        let frame = LiveFrame(imageSize: result.imageSize, mirrored: result.mirrored, boxes: result.boxes,
                              hint: result.hint, panel: result.panel, stats: stats)
        DispatchQueue.main.async { self.frame = frame }
    }

    private func vote(_ id: String) {
        votes.append(id)
        if votes.count > Self.voteWindow { votes.removeFirst(votes.count - Self.voteWindow) }
    }

    /// The identity with at least `votesNeeded` of the recent votes, or nil while undecided.
    private func decidedIdentity() -> String? {
        var counts: [String: Int] = [:]
        for id in votes {
            counts[id, default: 0] += 1
            if counts[id]! >= Self.votesNeeded { return id }
        }
        return nil
    }

    /// The frame's mean brightness, 0..255.
    private func meanBrightness(_ image: CIImage) -> Int {
        guard let filter = CIFilter(name: "CIAreaAverage", parameters: [
            kCIInputImageKey: image, kCIInputExtentKey: CIVector(cgRect: image.extent)]),
              let average = filter.outputImage else { return 255 }
        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(average, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                       format: .RGBA8, colorSpace: nil)
        return (299 * Int(pixel[0]) + 587 * Int(pixel[1]) + 114 * Int(pixel[2])) / 1000
    }

    private func fail(_ message: String) {
        DispatchQueue.main.async { self.failure = message }
    }
}

/// The live camera image.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}
