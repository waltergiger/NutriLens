import SwiftUI
import AVFoundation

struct QRView: View {
    @StateObject private var vm = QRViewModel()
    @State private var showMealLogger = false

    var body: some View {
        NavigationStack {
            ZStack {
                if vm.permissionDenied {
                    permissionDeniedView
                } else {
                    BarcodeScannerView(
                        scannedCode: $vm.scannedCode,
                        isRunning: vm.shouldScan
                    )
                    .ignoresSafeArea()

                    scannerOverlay
                }
            }
            .navigationTitle("QR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .task { await vm.requestCameraAccess() }
            .onChange(of: vm.scannedCode) { _, code in
                guard let code else { return }
                Task { await vm.lookup(code: code) }
            }
            .sheet(isPresented: $showMealLogger) {
                if let nutrition = vm.nutrition {
                    MealLoggerSheet(nutrition: nutrition, capturedImage: nil)
                }
            }
        }
    }

    private var scannerOverlay: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                Text("Scan packaged food")
                    .font(.title2.bold())
                    .foregroundColor(.white)
                Text("Point at a barcode or QR code to fetch calories and nutrition from Open Food Facts.")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.78))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }
            .padding(.top, 76)

            Spacer()

            RoundedRectangle(cornerRadius: 28)
                .stroke(Color.white.opacity(0.78), lineWidth: 2)
                .frame(width: 270, height: 190)
                .overlay(alignment: .topLeading) { cornerMark }
                .overlay(alignment: .topTrailing) { cornerMark.rotationEffect(.degrees(90)) }
                .overlay(alignment: .bottomTrailing) { cornerMark.rotationEffect(.degrees(180)) }
                .overlay(alignment: .bottomLeading) { cornerMark.rotationEffect(.degrees(270)) }
                .overlay {
                    if vm.isLoading {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(1.4)
                    }
                }

            Spacer()

            bottomPanel
        }
        .background(
            LinearGradient(
                colors: [.black.opacity(0.62), .clear, .black.opacity(0.78)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
    }

    private var bottomPanel: some View {
        VStack(spacing: 14) {
            if let nutrition = vm.nutrition {
                nutritionCard(nutrition)
            } else if let errorMessage = vm.errorMessage {
                errorCard(errorMessage)
            } else {
                Label("Ready to scan", systemImage: "barcode.viewfinder")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: Capsule())
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 34)
    }

    private func nutritionCard(_ nutrition: NutritionData) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(nutrition.foodName)
                        .font(.headline)
                        .foregroundColor(.primary)
                    if let code = vm.lastLookupCode {
                        Text(code)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                Text("\(Int(nutrition.kcalPer100g)) kcal")
                    .font(.headline.bold())
                    .foregroundColor(Color(red: 0.18, green: 0.80, blue: 0.44))
            }

            HStack(spacing: 12) {
                MacroPill(title: "Protein", value: nutrition.proteinPer100g, tint: Color(red: 0.35, green: 0.55, blue: 0.96))
                MacroPill(title: "Carbs", value: nutrition.carbsPer100g, tint: Color(red: 0.98, green: 0.76, blue: 0.0))
                MacroPill(title: "Fat", value: nutrition.fatPer100g, tint: Color(red: 0.91, green: 0.30, blue: 0.24))
            }

            HStack(spacing: 12) {
                Button {
                    showMealLogger = true
                } label: {
                    Label("Log food", systemImage: "plus.circle.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.18, green: 0.80, blue: 0.44))

                Button("Scan again") {
                    vm.resetForNextScan()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
    }

    private func errorCard(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundColor(.orange)
            Text(message)
                .font(.subheadline)
                .multilineTextAlignment(.center)
            Button("Scan again") {
                vm.resetForNextScan()
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.18, green: 0.80, blue: 0.44))
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
    }

    private var permissionDeniedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.slash.fill")
                .font(.system(size: 58))
                .foregroundColor(.secondary)
            Text("Camera Access Required")
                .font(.title2.bold())
            Text("Enable camera access in Settings to scan product barcodes.")
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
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

    private var cornerMark: some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 34))
            path.addLine(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: 34, y: 0))
        }
        .stroke(Color(red: 0.18, green: 0.80, blue: 0.44), lineWidth: 4)
        .frame(width: 42, height: 42)
        .padding(14)
    }
}

@MainActor
private final class QRViewModel: ObservableObject {
    @Published var scannedCode: String?
    @Published var lastLookupCode: String?
    @Published var nutrition: NutritionData?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var permissionDenied = false

    var shouldScan: Bool {
        !isLoading && nutrition == nil && errorMessage == nil && !permissionDenied
    }

    func requestCameraAccess() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            permissionDenied = false
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            permissionDenied = !granted
        default:
            permissionDenied = true
        }
    }

    func lookup(code rawCode: String) async {
        guard !isLoading else { return }
        let code = normalizedBarcode(from: rawCode)
        guard !code.isEmpty else {
            errorMessage = "That QR code does not contain a usable food barcode."
            return
        }

        isLoading = true
        errorMessage = nil
        lastLookupCode = code

        do {
            nutrition = try await NutritionService.shared.fetchNutrition(barcode: code)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            errorMessage = error.localizedDescription
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }

        isLoading = false
    }

    func resetForNextScan() {
        scannedCode = nil
        lastLookupCode = nil
        nutrition = nil
        errorMessage = nil
        isLoading = false
    }

    private func normalizedBarcode(from rawCode: String) -> String {
        let digits = rawCode.filter(\.isNumber)
        if digits.count >= 8 { return digits }
        return rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct MacroPill: View {
    let title: String
    let value: Double
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2.bold())
                .foregroundColor(.secondary)
            Text("\(value, specifier: "%.1f") g")
                .font(.caption.bold())
                .foregroundColor(tint)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct BarcodeScannerView: UIViewRepresentable {
    @Binding var scannedCode: String?
    let isRunning: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(scannedCode: $scannedCode)
    }

    func makeUIView(context: Context) -> ScannerPreviewView {
        let view = ScannerPreviewView()
        view.previewLayer.videoGravity = .resizeAspectFill
        context.coordinator.configureSession(for: view)
        return view
    }

    func updateUIView(_ uiView: ScannerPreviewView, context: Context) {
        context.coordinator.setRunning(isRunning)
    }

    final class ScannerPreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        private let session = AVCaptureSession()
        private let sessionQueue = DispatchQueue(label: "com.nutrilens.qr-scanner")
        private var scannedCode: Binding<String?>
        private var configured = false

        init(scannedCode: Binding<String?>) {
            self.scannedCode = scannedCode
        }

        func configureSession(for view: ScannerPreviewView) {
            guard !configured else { return }
            configured = true
            view.previewLayer.session = session

            sessionQueue.async { [weak self] in
                guard let self else { return }
                self.session.beginConfiguration()

                guard let device = AVCaptureDevice.default(for: .video),
                      let input = try? AVCaptureDeviceInput(device: device),
                      self.session.canAddInput(input) else {
                    self.session.commitConfiguration()
                    return
                }
                self.session.addInput(input)

                let output = AVCaptureMetadataOutput()
                guard self.session.canAddOutput(output) else {
                    self.session.commitConfiguration()
                    return
                }
                self.session.addOutput(output)
                output.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)

                let requestedTypes: [AVMetadataObject.ObjectType] = [
                    .ean8,
                    .ean13,
                    .upce,
                    .code39,
                    .code93,
                    .code128,
                    .qr,
                    .dataMatrix,
                    .pdf417
                ]
                output.metadataObjectTypes = requestedTypes.filter { output.availableMetadataObjectTypes.contains($0) }
                self.session.commitConfiguration()
                self.session.startRunning()
            }
        }

        func setRunning(_ running: Bool) {
            sessionQueue.async { [weak self] in
                guard let self else { return }
                if running, !self.session.isRunning {
                    self.session.startRunning()
                } else if !running, self.session.isRunning {
                    self.session.stopRunning()
                }
            }
        }

        func metadataOutput(
            _ output: AVCaptureMetadataOutput,
            didOutput metadataObjects: [AVMetadataObject],
            from connection: AVCaptureConnection
        ) {
            guard scannedCode.wrappedValue == nil,
                  let object = metadataObjects.compactMap({ $0 as? AVMetadataMachineReadableCodeObject }).first,
                  let value = object.stringValue else {
                return
            }
            scannedCode.wrappedValue = value
        }
    }
}

#Preview {
    QRView()
}
