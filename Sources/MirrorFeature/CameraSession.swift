@preconcurrency import AVFoundation
import AppKit
import Diagnostics

@MainActor
@Observable
public final class CameraSession {
    public enum AuthState: Equatable {
        case unknown
        case authorized
        case denied
        case restricted
    }

    public var authState: AuthState = .unknown
    public var isMirrored: Bool = true
    public var captureError: String? = nil
    public var isRunning: Bool = false

    private var session: AVCaptureSession? = nil
    public private(set) var previewLayer: AVCaptureVideoPreviewLayer? = nil
    private let cameraQueue = DispatchQueue(label: "com.dynamicnotch.camera", qos: .userInitiated)
    private let log = AppLogger(category: "MirrorFeature")

    public init() {}

    public func requestAccess() async {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            authState = .authorized
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            authState = granted ? .authorized : .denied
        case .denied:
            authState = .denied
        case .restricted:
            authState = .restricted
        @unknown default:
            authState = .denied
        }
    }

    public func startSession() async {
        guard authState == .authorized else { return }
        guard session == nil else { return }

        let captureSession = AVCaptureSession()
        captureSession.sessionPreset = .high

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
                ?? AVCaptureDevice.default(for: .video) else {
            captureError = "No camera found on this Mac."
            log.error("No camera found")
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: device)
            if captureSession.canAddInput(input) {
                captureSession.addInput(input)
            }
        } catch {
            captureError = "Camera error: \(error.localizedDescription)"
            log.error("Failed to add camera input: \(error.localizedDescription)")
            return
        }

        let layer = AVCaptureVideoPreviewLayer(session: captureSession)
        layer.videoGravity = .resizeAspectFill
        self.previewLayer = layer
        self.session = captureSession
        self.isRunning = true
        self.captureError = nil

        cameraQueue.async { [weak self] in
            guard let self else { return }
            Task { @MainActor [weak self] in
                guard let self, self.session === captureSession else {
                    // Session was cancelled or closed before startRunning executed
                    self?.teardownSession(captureSession)
                    return
                }
                self.cameraQueue.async {
                    if !captureSession.isRunning {
                        captureSession.startRunning()
                    }
                }
            }
        }

        log.info("Camera session started")
    }

    public func stopSession() {
        guard let captureSession = session else {
            isRunning = false
            return
        }
        self.session = nil
        self.previewLayer = nil
        self.isRunning = false

        teardownSession(captureSession)
        log.info("Camera session stopped and resources freed")
    }

    private func teardownSession(_ captureSession: AVCaptureSession) {
        cameraQueue.async {
            captureSession.beginConfiguration()
            for input in captureSession.inputs {
                captureSession.removeInput(input)
            }
            for output in captureSession.outputs {
                captureSession.removeOutput(output)
            }
            captureSession.commitConfiguration()
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
        }
    }

    public func makePreviewView() -> NSView {
        let view = CameraLayerHostingView()
        if let layer = previewLayer {
            view.setPreviewLayer(layer)
        }
        return view
    }
}

final class CameraLayerHostingView: NSView {
    private var previewLayer: AVCaptureVideoPreviewLayer?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setPreviewLayer(_ layer: AVCaptureVideoPreviewLayer) {
        if self.previewLayer === layer { return }
        self.previewLayer?.removeFromSuperlayer()
        self.previewLayer = layer
        layer.frame = bounds
        self.layer?.addSublayer(layer)
    }

    override func layout() {
        super.layout()
        previewLayer?.frame = bounds
    }
}
