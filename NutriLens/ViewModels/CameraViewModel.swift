import AVFoundation
import UIKit
import SwiftUI
import Combine

@MainActor
final class CameraViewModel: NSObject, ObservableObject {
    // MARK: - Published state

    @Published var capturedImage: UIImage?
    @Published var isCapturing = false
    @Published var isTorchOn = false
    @Published var isUsingFrontCamera = false
    @Published var permissionDenied = false
    @Published var error: String?

    // MARK: - AVFoundation session

    let session = AVCaptureSession()
    private var photoOutput = AVCapturePhotoOutput()
    private var currentInput: AVCaptureDeviceInput?

    // MARK: - Setup

    func requestPermissionAndSetup() {
        Task { await setup() }
    }

    private func setup() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureSession()
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if granted { configureSession() } else { permissionDenied = true }
        default:
            permissionDenied = true
        }
    }

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .photo
        defer { session.commitConfiguration() }

        guard let device = camera(position: isUsingFrontCamera ? .front : .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input)
        else {
            error = "Unable to access camera."
            return
        }
        session.addInput(input)
        currentInput = input

        guard session.canAddOutput(photoOutput) else { return }
        session.addOutput(photoOutput)
    }

    func startSession() {
        guard !session.isRunning else { return }
        Task.detached(priority: .userInitiated) { [weak self] in
            self?.session.startRunning()
        }
    }

    func stopSession() {
        guard session.isRunning else { return }
        Task.detached(priority: .background) { [weak self] in
            self?.session.stopRunning()
        }
    }

    // MARK: - Capture

    func capturePhoto() {
        isCapturing = true
        let settings = AVCapturePhotoSettings()
        if isTorchOn, let device = currentInput?.device, device.hasTorch {
            settings.flashMode = .on
        }
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    // MARK: - Controls

    func toggleTorch() {
        guard let device = currentInput?.device, device.hasTorch else { return }
        try? device.lockForConfiguration()
        device.torchMode = device.torchMode == .on ? .off : .on
        device.unlockForConfiguration()
        isTorchOn = device.torchMode == .on
    }

    func flipCamera() {
        isUsingFrontCamera.toggle()
        guard let current = currentInput else { return }
        session.beginConfiguration()
        session.removeInput(current)

        if let device = camera(position: isUsingFrontCamera ? .front : .back),
           let newInput = try? AVCaptureDeviceInput(device: device),
           session.canAddInput(newInput) {
            session.addInput(newInput)
            currentInput = newInput
        }
        session.commitConfiguration()
    }

    // MARK: - Helpers

    private func camera(position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
    }
}

// MARK: - AVCapturePhotoCaptureDelegate

extension CameraViewModel: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        Task { @MainActor in
            self.isCapturing = false
            if let fileData = photo.fileDataRepresentation(),
               let image = UIImage(data: fileData) {
                self.capturedImage = image
            } else if let err = error {
                self.error = err.localizedDescription
            }
        }
    }
}
