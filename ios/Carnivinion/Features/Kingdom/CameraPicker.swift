import SwiftUI
import UIKit

extension View {
    /// The camera over the whole screen; a photo taken arrives as JPEG data (web `<input capture="environment">`).
    func camera(isPresented: Binding<Bool>, taken: @escaping (Data) -> Void) -> some View {
        fullScreenCover(isPresented: isPresented) {
            CameraPicker(shown: isPresented, taken: taken).ignoresSafeArea()
        }
    }
}

/// UIKit's camera screen. Offer it only when `available`: the simulator and some iPads have no camera.
struct CameraPicker: UIViewControllerRepresentable {
    static var available: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    @Binding var shown: Bool
    let taken: (Data) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var parent: CameraPicker
        init(parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let photo = info[.originalImage] as? UIImage, let data = photo.jpegData(compressionQuality: 0.9) {
                parent.taken(data)
            }
            parent.shown = false
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.shown = false
        }
    }
}
