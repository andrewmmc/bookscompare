import AVFoundation
import SwiftUI
import UIKit

/// Scans an ISBN barcode with the back camera and opens its result.
struct BarcodeScannerView: View {
    @Environment(Router.self) private var router
    @Environment(\.openURL) private var openURL
    @State private var authorization = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var hasScanned = false
    @State private var scannedIsbn: String?
    @State private var showsInvalidBarcode = false

    var body: some View {
        content
            .navigationTitle(L("navigation.navigation.barcodeScanner"))
            .navigationBarTitleDisplayMode(.inline)
            .sensoryFeedback(.success, trigger: scannedIsbn)
            .task {
                if authorization == .notDetermined {
                    await requestAccess()
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch authorization {
        case .authorized:
            if AVCaptureDevice.default(for: .video) == nil {
                EmptyStateView(
                    systemImage: "camera",
                    title: L("home.scanner.unavailableTitle"),
                    description: L("home.scanner.unavailableDescription")
                )
                .background(Color(.systemGroupedBackground))
            } else {
                scanner
            }
        case .notDetermined:
            LoadingOverlay(label: L("home.scanner.permissionCheckingLabel"))
        default:
            EmptyStateView(
                systemImage: "camera",
                title: L("home.scanner.permissionRequiredTitle"),
                description: L("home.scanner.permissionRequiredDescription"),
                actionLabel: L("home.scanner.permissionSettingsAction"),
                actionSystemImage: "gearshape",
                action: {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            )
            .background(Color(.systemGroupedBackground))
        }
    }

    private var scanner: some View {
        ZStack {
            CameraScannerView(onCode: handle)
                .ignoresSafeArea(edges: .bottom)
            VStack(spacing: Spacing.xl) {
                Text(showsInvalidBarcode ? L("home.scanner.invalidBarcode") : L("home.scanner.helpText"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.xs)
                    .background(showsInvalidBarcode ? AnyShapeStyle(Color.red.opacity(0.85)) : AnyShapeStyle(.ultraThinMaterial), in: Capsule())
                    .animation(.snappy, value: showsInvalidBarcode)
                    .environment(\.colorScheme, .dark)
                ScanFrame()
                    .frame(width: 280, height: 160)
            }
            .padding(.horizontal, Spacing.lg)
            .allowsHitTesting(false)
        }
        .background(.black)
        .task(id: showsInvalidBarcode) {
            guard showsInvalidBarcode else { return }
            try? await Task.sleep(for: .milliseconds(2500))
            showsInvalidBarcode = false
        }
    }

    private func requestAccess() async {
        _ = await AVCaptureDevice.requestAccess(for: .video)
        authorization = AVCaptureDevice.authorizationStatus(for: .video)
    }

    private func handle(_ code: String) {
        guard !hasScanned else { return }
        let isbn = ISBN.normalize(code)
        guard ISBN.isValid(isbn) else {
            if !showsInvalidBarcode {
                Analytics.track("barcode_scanner_invalid_barcode")
                showsInvalidBarcode = true
            }
            return
        }
        hasScanned = true
        scannedIsbn = isbn
        Analytics.track("barcode_scanner_valid_barcode", ["isbnLength": isbn.count])
        router.showResult(.isbn(isbn), replacingTop: true)
    }
}

private struct ScanFrame: View {
    var body: some View {
        Canvas(renderer: Self.draw)
            .accessibilityHidden(true)
    }

    /// Nonisolated: SwiftUI may render on its async render thread.
    nonisolated private static func draw(in context: inout GraphicsContext, size: CGSize) {
        let corner: CGFloat = 28
        let radius: CGFloat = 8
        var path = Path()
        for (x, y, dx, dy) in [(0.0, 0.0, 1.0, 1.0), (size.width, 0, -1, 1), (0, size.height, 1, -1), (size.width, size.height, -1, -1)] {
            path.move(to: CGPoint(x: x, y: y + dy * corner))
            path.addLine(to: CGPoint(x: x, y: y + dy * radius))
            path.addQuadCurve(to: CGPoint(x: x + dx * radius, y: y), control: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x + dx * corner, y: y))
        }
        context.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: 4, lineCap: .round))
    }
}

private struct CameraScannerView: UIViewControllerRepresentable {
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let controller = ScannerViewController()
        controller.onCode = onCode
        return controller
    }

    func updateUIViewController(_ controller: ScannerViewController, context: Context) {
        controller.onCode = onCode
    }
}

/// Owns the capture session, which starts and stops off the main thread.
nonisolated private final class CaptureSession: @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "com.andrewmmc.BookPriceApp.capture")

    func start() {
        queue.async { [self] in
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }
}

private final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    private let capture = CaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let session = capture.session
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input)
        else {
            return
        }
        session.beginConfiguration()
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        if session.canAddOutput(output) {
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: .main)
            let wanted: [AVMetadataObject.ObjectType] = [.ean13, .code128, .code39]
            output.metadataObjectTypes = wanted.filter(output.availableMetadataObjectTypes.contains)
        }
        session.commitConfiguration()

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)
        previewLayer = preview
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        capture.start()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        capture.stop()
    }

    nonisolated func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        let codes = metadataObjects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
        MainActor.assumeIsolated {
            if let code = codes.first {
                onCode?(code)
            }
        }
    }
}
