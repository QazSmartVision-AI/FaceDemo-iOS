import SwiftUI
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

extension Color {
    /// A color from a hex value such as 0x0A2A5C, with a separate value for dark mode.
    init(hex light: UInt32, dark: UInt32? = nil) {
        func color(_ hex: UInt32) -> UIColor {
            UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        self.init(UIColor { $0.userInterfaceStyle == .dark ? color(dark ?? light) : color(light) })
    }

    // QazSmartVision.ai brand, from the logo: navy to sky blue (same as the Android demo).
    static let brandPrimary = Color(hex: 0x0A2A5C)
    static let brandBright = Color(hex: 0x2F74E0)
    static let brandAccent = Color(hex: 0xA9D0F5)
    static let brand = Color(hex: 0x1F5FC9, dark: 0xADC6FF)
    static let primaryContainer = Color(hex: 0xD8E2FF, dark: 0x00458F)
    static let onPrimaryContainer = Color(hex: 0x001A42, dark: 0xD8E2FF)
    static let screen = Color(hex: 0xF8F9FF, dark: 0x111318)
    static let surface = Color(hex: 0xFFFFFF, dark: 0x1D2024)

    static let live = Color(hex: 0x1B7F3B, dark: 0x6DD58C)
    static let liveContainer = Color(hex: 0xD3F5DC, dark: 0x0F5223)
    static let spoof = Color(hex: 0xBA1A1A, dark: 0xFFB4AB)
    static let spoofContainer = Color(hex: 0xFFDAD6, dark: 0x93000A)
    static let unknown = Color(hex: 0xE39B00)
}

/// The QazSmartVision mark, drawn from the same vector paths as the Android demo's ic_logo.
struct BrandLogo: View {
    var size: CGFloat = 40

    var body: some View {
        Canvas { context, canvas in
            let s = canvas.width / 40
            context.scaleBy(x: s, y: s)
            let tile = Path(roundedRect: CGRect(x: 0, y: 0, width: 40, height: 40), cornerRadius: 12)
            context.fill(tile, with: .linearGradient(
                Gradient(stops: [.init(color: .brandAccent, location: 0), .init(color: .brandBright, location: 0.5),
                                 .init(color: .brandPrimary, location: 1)]),
                startPoint: CGPoint(x: 6, y: 0), endPoint: CGPoint(x: 34, y: 40)))
            // Gloss on the top half.
            var gloss = Path()
            gloss.move(to: CGPoint(x: 12, y: 0))
            gloss.addLine(to: CGPoint(x: 28, y: 0))
            gloss.addArc(center: CGPoint(x: 28, y: 12), radius: 12, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
            gloss.addLine(to: CGPoint(x: 40, y: 15))
            gloss.addCurve(to: CGPoint(x: 0, y: 15), control1: CGPoint(x: 28, y: 19), control2: CGPoint(x: 12, y: 19))
            gloss.addLine(to: CGPoint(x: 0, y: 12))
            gloss.addArc(center: CGPoint(x: 12, y: 12), radius: 12, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
            context.fill(gloss, with: .linearGradient(Gradient(colors: [.white.opacity(0.45), .white.opacity(0)]),
                                                      startPoint: .zero, endPoint: CGPoint(x: 0, y: 18)))
            // Magnifier with a sparkle.
            let stroke = StrokeStyle(lineWidth: 3.6, lineCap: .round)
            context.stroke(Path(ellipseIn: CGRect(x: 9.5, y: 9.5, width: 18, height: 18)), with: .color(.white), style: stroke)
            var handle = Path()
            handle.move(to: CGPoint(x: 21.8, y: 21.8))
            handle.addLine(to: CGPoint(x: 29.4, y: 29.4))
            context.stroke(handle, with: .color(.white), style: stroke)
            var sparkle = Path()
            sparkle.move(to: CGPoint(x: 18.5, y: 13.6))
            sparkle.addCurve(to: CGPoint(x: 23.4, y: 18.5), control1: CGPoint(x: 18.95, y: 16.9), control2: CGPoint(x: 20.1, y: 18.05))
            sparkle.addCurve(to: CGPoint(x: 18.5, y: 23.4), control1: CGPoint(x: 20.1, y: 18.95), control2: CGPoint(x: 18.95, y: 20.1))
            sparkle.addCurve(to: CGPoint(x: 13.6, y: 18.5), control1: CGPoint(x: 18.05, y: 20.1), control2: CGPoint(x: 16.9, y: 18.95))
            sparkle.addCurve(to: CGPoint(x: 18.5, y: 13.6), control1: CGPoint(x: 16.9, y: 18.05), control2: CGPoint(x: 18.05, y: 16.9))
            context.fill(sparkle, with: .color(.white))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// "Live · 0.95" or "Spoof · 0.31" in green or red.
struct LivenessPill: View {
    let score: Float

    var body: some View {
        let live = score >= Config.livenessThreshold
        Label(String(format: "%@ · %.2f", live ? "Live" : "Spoof", score),
              systemImage: live ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(live ? Color.live : Color.spoof)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(live ? Color.liveContainer : Color.spoofContainer, in: Capsule())
    }
}

/// "Sharpness · 85": the face's OFIQ sharpness (0..100, higher is sharper).
struct SharpnessPill: View {
    let sharpness: Float
    var onDark = false

    var body: some View {
        Text(String(format: "Sharpness · %.0f", sharpness))
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(onDark ? Color.white : Color.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(onDark ? Color.white.opacity(0.18) : Color(.secondarySystemFill), in: Capsule())
    }
}

/// Face attributes (Face Demo Pro).
struct AttributesView: View {
    let info: AttributeInfo
    /// Whether the image is shown mirrored (front camera preview), so left/right and the
    /// signs of yaw and roll match what the user sees.
    var mirrored = false
    var onDark = false

    var body: some View {
        let leftOpen = mirrored ? info.rightEyeOpen : info.leftEyeOpen
        let rightOpen = mirrored ? info.leftEyeOpen : info.rightEyeOpen
        let yaw = mirrored ? -info.yaw : info.yaw
        let roll = mirrored ? -info.roll : info.roll
        let eyes = leftOpen && rightOpen ? "Open" : !leftOpen && !rightOpen ? "Closed"
            : leftOpen ? "Right closed" : "Left closed"

        VStack(alignment: .leading, spacing: 8) {
            Text("Face attributes").font(.caption.weight(.semibold)).foregroundStyle(secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                      alignment: .leading, spacing: 8) {
                item("Est. age", "\(Int(info.ageYears.rounded()))")
                item("Gender", info.female ? "Female" : "Male")
                item("Expression", info.emotion)
                item("Mask", info.mask ? "Worn" : "None")
                item("Glasses", info.glasses ? "Glasses" : "None")
                item("Eyes", eyes)
            }
            HStack {
                item("Head pose", Self.describePose(yaw: yaw, pitch: info.pitch, roll: roll))
                Spacer()
                Text(Self.formatPose(yaw: yaw, pitch: info.pitch, roll: roll))
                    .font(.caption.monospacedDigit()).foregroundStyle(secondary)
            }
        }
    }

    private var secondary: Color { onDark ? .white.opacity(0.7) : .secondary }

    private func item(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.caption2).foregroundStyle(secondary)
            Text(value).font(.subheadline.weight(.medium)).foregroundStyle(onDark ? .white : .primary)
        }
    }

    /// "Y +6°  P −8°  R +12°" (yaw, pitch, roll).
    static func formatPose(yaw: Float, pitch: Float, roll: Float) -> String {
        String(format: "Y %+d°  P %+d°  R %+d°", Int(yaw.rounded()), Int(pitch.rounded()), Int(roll.rounded()))
            .replacingOccurrences(of: "-", with: "−")
    }

    /// A short description, such as "Facing the camera" or "Turned right, looking up".
    static func describePose(yaw: Float, pitch: Float, roll: Float) -> String {
        var parts: [String] = []
        if abs(yaw) >= 15 { parts.append(yaw > 0 ? "turned right" : "turned left") }
        if abs(pitch) >= 15 { parts.append(pitch > 0 ? "looking up" : "looking down") }
        if abs(roll) >= 15 { parts.append("head tilted") }
        guard !parts.isEmpty else { return "Facing the camera" }
        let text = parts.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}

/// A face photo in a rounded square, or a placeholder.
struct FaceThumbnail: View {
    let image: UIImage?
    var size: CGFloat = 120
    var symbol = "person.crop.square"

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: symbol).resizable().scaledToFit().padding(size / 5)
                    .foregroundStyle(.secondary)
                    .background(Color(.secondarySystemBackground))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size / 6))
    }
}

/// A white card on the grouped background.
struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}

/// Progress, error or content for a screen that analyzes a photo.
struct AnalysisContainer<Content: View>: View {
    let analyzing: Bool
    let error: String?
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if analyzing {
            VStack(spacing: 12) {
                ProgressView()
                Text("Analyzing face…").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error {
            VStack(spacing: 16) {
                Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(Color.spoof)
                Text(error).multilineTextAlignment(.center)
                Button("Choose another photo") { dismiss() }.buttonStyle(.borderedProminent)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            content
        }
    }
}
