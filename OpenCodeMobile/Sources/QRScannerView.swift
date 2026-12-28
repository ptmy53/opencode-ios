import SwiftUI
import AVFoundation

struct ScannerView: UIViewControllerRepresentable {
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let controller = ScannerViewController()
        controller.onCode = onCode
        return controller
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {}
}

final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?

    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            showUnavailable()
            return
        }
        session.addInput(input)

        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else {
            showUnavailable()
            return
        }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.layer.bounds
        view.layer.addSublayer(preview)
        previewLayer = preview

        DispatchQueue.global(qos: .userInitiated).async { [session] in
            session.startRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        session.stopRunning()
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              object.type == .qr,
              let value = object.stringValue else { return }
        session.stopRunning()
        onCode?(value)
    }

    private func showUnavailable() {
        let label = UILabel()
        label.text = "Kamera kullanılamıyor. İzni Ayarlar'dan açın."
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
        ])
    }
}

private struct QRCornerBrackets: Shape {
    let rect: CGRect
    let length: CGFloat
    let radius: CGFloat

    func path(in _: CGRect) -> Path {
        var path = Path()
        let r = radius
        let x0 = rect.minX
        let x1 = rect.maxX
        let y0 = rect.minY
        let y1 = rect.maxY

        // Sol üst
        path.move(to: CGPoint(x: x0, y: y0 + length))
        path.addLine(to: CGPoint(x: x0, y: y0 + r))
        path.addArc(center: CGPoint(x: x0 + r, y: y0 + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.addLine(to: CGPoint(x: x0 + length, y: y0))

        // Sağ üst
        path.move(to: CGPoint(x: x1 - length, y: y0))
        path.addLine(to: CGPoint(x: x1 - r, y: y0))
        path.addArc(center: CGPoint(x: x1 - r, y: y0 + r), radius: r, startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: x1, y: y0 + length))

        // Sağ alt
        path.move(to: CGPoint(x: x1, y: y1 - length))
        path.addLine(to: CGPoint(x: x1, y: y1 - r))
        path.addArc(center: CGPoint(x: x1 - r, y: y1 - r), radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: x1 - length, y: y1))

        // Sol alt
        path.move(to: CGPoint(x: x0 + length, y: y1))
        path.addLine(to: CGPoint(x: x0 + r, y: y1))
        path.addArc(center: CGPoint(x: x0 + r, y: y1 - r), radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.addLine(to: CGPoint(x: x0, y: y1 - length))
        return path
    }
}

struct ScannerSheet: View {
    var onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var scanLine = false

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width - 64, 272)
            let frame = CGRect(
                x: (geo.size.width - side) / 2,
                y: (geo.size.height - side) / 2 - 24,
                width: side,
                height: side
            )
            ZStack {
                ScannerView { code in
                    onCode(code)
                    dismiss()
                }
                .ignoresSafeArea()

                // Çerçeve dışını karart
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: geo.size))
                    path.addRoundedRect(in: frame, cornerSize: CGSize(width: 26, height: 26))
                }
                .fill(Color.black.opacity(0.52), style: FillStyle(eoFill: true))
                .ignoresSafeArea()
                .allowsHitTesting(false)

                QRCornerBrackets(rect: frame, length: 28, radius: 26)
                    .stroke(
                        LinearGradient(
                            colors: [AppTheme.accent, Color.white.opacity(0.9)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                    )
                    .shadow(color: AppTheme.accent.opacity(0.55), radius: 8)
                    .allowsHitTesting(false)

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [AppTheme.accent.opacity(0.0), AppTheme.accent, AppTheme.accent.opacity(0.0)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: frame.width - 36, height: 2)
                    .shadow(color: AppTheme.accent.opacity(0.8), radius: 6)
                    .position(x: frame.midX, y: frame.midY)
                    .offset(y: scanLine ? frame.height / 2 - 24 : -frame.height / 2 + 24)
                    .animation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true), value: scanLine)
                    .allowsHitTesting(false)

                VStack(spacing: 6) {
                    Text("Sunucu QR kodunu çerçeveye hizala")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("QR kod, bilgisayarda sunucu başlatıldığında ekranda görünür.")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.72))
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 24)
                .position(x: geo.size.width / 2, y: min(frame.maxY + 52, geo.size.height - 36))

                VStack {
                    HStack {
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                                .background(.ultraThinMaterial, in: Circle())
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6))
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel("Kapat")
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    Spacer()
                }
            }
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .onAppear { scanLine = true }
    }
}
