import PhotosUI
import SwiftUI
import UIKit

/// Largest edge, in pixels, of the photos the samples analyze.
let maxImageEdge = 1600

/// Gallery and Camera buttons that deliver an upright photo.
struct PhotoButtons: View {
    let onPhoto: (CGImage) -> Void
    var onError: (String) -> Void = { _ in }

    @State private var item: PhotosPickerItem?
    @State private var showCamera = false

    var body: some View {
        HStack(spacing: 12) {
            PhotosPicker(selection: $item, matching: .images) {
                Label("Gallery", systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity)
            }
            Button {
                showCamera = true
            } label: {
                Label("Camera", systemImage: "camera")
                    .frame(maxWidth: .infinity)
            }
            .disabled(!CameraPicker.isAvailable)
        }
        .buttonStyle(.bordered)
        .onChange(of: item) { selected in
            guard let selected else { return }
            item = nil
            Task {
                if let data = try? await selected.loadTransferable(type: Data.self),
                   let image = ImageTools.decode(data, maxEdge: maxImageEdge) {
                    onPhoto(image)
                } else {
                    onError("The photo could not be opened.")
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { photo, _ in
                showCamera = false
                if let photo, let image = ImageTools.upright(photo, maxEdge: maxImageEdge) {
                    onPhoto(image)
                }
            }
            .ignoresSafeArea()
        }
    }
}

/// The system camera, for taking one photo. Opens the front camera when there is one.
/// onFinish gets the photo (nil when cancelled) and whether the front camera took it: the photo
/// is unmirrored, while the camera's preview was mirrored.
struct CameraPicker: UIViewControllerRepresentable {
    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    let onFinish: (UIImage?, _ front: Bool) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        if UIImagePickerController.isCameraDeviceAvailable(.front) {
            picker.cameraDevice = .front
        }
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?, Bool) -> Void

        init(onFinish: @escaping (UIImage?, Bool) -> Void) {
            self.onFinish = onFinish
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage, picker.cameraDevice == .front)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil, false)
        }
    }
}
