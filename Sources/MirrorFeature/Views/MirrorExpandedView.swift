import SwiftUI
import AppKit
import DesignSystem

public struct MirrorExpandedView: View {
    @Bindable var session: CameraSession

    public init(session: CameraSession) {
        self.session = session
    }

    public var body: some View {
        Group {
            switch session.authState {
            case .unknown:
                VStack(spacing: Spacing.xs) {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Requesting Camera Permission...")
                        .font(.notchCaption)
                        .foregroundStyle(Color.notchSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .denied, .restricted:
                VStack(spacing: Spacing.xs) {
                    Image(systemName: "camera.badge.ellipsis")
                        .font(.system(size: 24))
                        .foregroundStyle(Color.notchDestructive)

                    Text("Camera Access Denied")
                        .font(.notchBody)
                        .foregroundStyle(.white)

                    Button("Open Privacy Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.notchCaption)
                    .foregroundStyle(Color.notchAccent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .authorized:
                if let err = session.captureError {
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 24))
                            .foregroundStyle(.orange)
                        Text(err)
                            .font(.notchCaption)
                            .foregroundStyle(Color.notchSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ZStack(alignment: .bottomTrailing) {
                        CameraPreviewRepresentable(session: session)
                            .scaleEffect(x: session.isMirrored ? -1.0 : 1.0, y: 1.0)
                            .clipShape(RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous)
                                    .stroke(Color.notchDivider, lineWidth: 1)
                            )

                        Button(action: { session.isMirrored.toggle() }) {
                            Image(systemName: "arrow.left.and.right.righttriangle.left.righttriangle.right.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.white)
                                .padding(6)
                                .background(Color.black.opacity(0.6), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .padding(8)
                        .help("Toggle Mirror")
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .onAppear {
            Task {
                await session.requestAccess()
                if session.authState == .authorized {
                    await session.startSession()
                }
            }
        }
        .onDisappear {
            session.stopSession()
        }
    }
}

private struct CameraPreviewRepresentable: NSViewRepresentable {
    let session: CameraSession

    func makeNSView(context: Context) -> NSView {
        session.makePreviewView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let host = nsView as? CameraLayerHostingView, let layer = session.previewLayer {
            host.setPreviewLayer(layer)
        }
    }
}
