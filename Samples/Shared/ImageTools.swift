import CoreGraphics
import ImageIO
import UIKit

/// Image helpers shared by the sample apps. The SDK needs upright images, so photos are
/// rotated by their EXIF orientation here, the iOS counterpart of the Android samples' Images.kt.
enum ImageTools {
    /// Decodes photo data upright, scaled down so its longest edge is at most `maxEdge`.
    static func decode(_ data: Data, maxEdge: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,  // applies the EXIF orientation
            kCGImageSourceThumbnailMaxPixelSize: maxEdge,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// Draws a camera photo upright, scaled down so its longest edge is at most `maxEdge`.
    static func upright(_ image: UIImage, maxEdge: Int) -> CGImage? {
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let scale = min(1, CGFloat(maxEdge) / max(pixels.width, pixels.height))
        let size = CGSize(width: (pixels.width * scale).rounded(), height: (pixels.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }.cgImage
    }

    /// A square crop around the face, with some margin, scaled to `size` pixels. `mirror` flips
    /// it left-right, as a front camera preview shows the face.
    static func cropFace(_ image: CGImage, face: CGRect, size: Int, mirror: Bool = false) -> UIImage? {
        let side = max(face.width, face.height) * 1.6
        let edge = min(side.rounded(), CGFloat(min(image.width, image.height)))
        let left = max(0, min((face.midX - side / 2).rounded(), CGFloat(image.width) - edge))
        let top = max(0, min((face.midY - side / 2).rounded(), CGFloat(image.height) - edge))
        guard let crop = image.cropping(to: CGRect(x: left, y: top, width: edge, height: edge)) else {
            return nil
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let target = CGSize(width: size, height: size)
        return UIGraphicsImageRenderer(size: target, format: format).image { context in
            if mirror {
                context.cgContext.translateBy(x: target.width, y: 0)
                context.cgContext.scaleBy(x: -1, y: 1)
            }
            UIImage(cgImage: crop).draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// The image with a box drawn around each face.
    static func withFaceBoxes(_ image: CGImage, faces: [CGRect]) -> UIImage {
        let size = CGSize(width: image.width, height: image.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIImage(cgImage: image).draw(in: CGRect(origin: .zero, size: size))
            let line = max(3, min(size.width, size.height) / 150)
            context.cgContext.setLineWidth(line)
            context.cgContext.setStrokeColor(UIColor.systemGreen.cgColor)
            for face in faces {
                context.cgContext.stroke(face.insetBy(dx: line / 2, dy: line / 2))
            }
        }
    }
}

/// Runs blocking SDK work off the main thread.
func offMain<T>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
    try await withCheckedThrowingContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
            continuation.resume(with: Result { try work() })
        }
    }
}
