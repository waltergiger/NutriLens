import SwiftUI
import PhotosUI
import AVFoundation

struct CameraView: View {
    @StateObject private var vm = CameraViewModel()
    @State private var showResults = false
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var shutterScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            // Full-bleed camera preview
            if vm.permissionDenied {
                permissionDeniedView
            } else {
                CameraPreviewView(session: vm.session)
                    .ignoresSafeArea()

                // Detection overlay frame
                detectionOverlay

                // Controls overlay
                VStack {
                    topControls
                    Spacer()
                    bottomControls
                }
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .onAppear {
            vm.requestPermissionAndSetup()
            vm.startSession()
        }
        .onDisappear { vm.stopSession() }
        .onChange(of: vm.capturedImage) { _, image in
            if image != nil { showResults = true }
        }
        .onChange(of: photoPickerItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    vm.capturedImage = image
                }
            }
        }
        .sheet(isPresented: $showResults, onDismiss: { vm.capturedImage = nil }) {
            if let image = vm.capturedImage {
                ResultsView(capturedImage: image)
            }
        }
        .alert("Camera Error", isPresented: .constant(vm.error != nil)) {
            Button("OK") { vm.error = nil }
        } message: {
            Text(vm.error ?? "")
        }
    }

    // MARK: - Sub-views

    private var detectionOverlay: some View {
        RoundedRectangle(cornerRadius: 20)
            .stroke(Color.white.opacity(0.6), lineWidth: 2)
            .frame(width: 260, height: 260)
            .overlay(
                // Corner accent marks
                Group {
                    cornerMark().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    cornerMark().rotationEffect(.degrees(90)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    cornerMark().rotationEffect(.degrees(180)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    cornerMark().rotationEffect(.degrees(270)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
            )
    }

    private func cornerMark() -> some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 24))
            path.addLine(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: 24, y: 0))
        }
        .stroke(Color(red: 0.18, green: 0.80, blue: 0.44), lineWidth: 3)
    }

    private var topControls: some View {
        HStack {
            // Torch toggle
            Button(action: vm.toggleTorch) {
                Image(systemName: vm.isTorchOn ? "bolt.fill" : "bolt.slash.fill")
                    .font(.title2)
                    .foregroundColor(.white)
                    .padding(12)
                    .background(Color.black.opacity(0.35))
                    .clipShape(Circle())
            }
            Spacer()
            // Camera flip
            Button(action: vm.flipCamera) {
                Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                    .font(.title2)
                    .foregroundColor(.white)
                    .padding(12)
                    .background(Color.black.opacity(0.35))
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 60)
    }

    private var bottomControls: some View {
        HStack(alignment: .center, spacing: 0) {
            // Photo library
            PhotosPicker(selection: $photoPickerItem, matching: .images) {
                Image(systemName: "photo.on.rectangle")
                    .font(.title2)
                    .foregroundColor(.white)
                    .frame(width: 60, height: 60)
                    .background(Color.black.opacity(0.35))
                    .clipShape(Circle())
            }

            Spacer()

            // Shutter button
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(.easeInOut(duration: 0.1)) { shutterScale = 0.88 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation(.easeInOut(duration: 0.1)) { shutterScale = 1.0 }
                }
                vm.capturePhoto()
            } label: {
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 80, height: 80)
                    Circle()
                        .stroke(Color.white.opacity(0.5), lineWidth: 4)
                        .frame(width: 92, height: 92)
                }
            }
            .scaleEffect(shutterScale)
            .disabled(vm.isCapturing)

            Spacer()

            // Placeholder to balance layout
            Color.clear.frame(width: 60, height: 60)
        }
        .padding(.horizontal, 40)
        .padding(.bottom, 52)
        .background(
            LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }

    private var permissionDeniedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.slash.fill")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            Text("Camera Access Required")
                .font(.title2.bold())
            Text("Please enable camera access in Settings to use NutriLens.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.18, green: 0.80, blue: 0.44))
        }
        .padding()
    }
}
