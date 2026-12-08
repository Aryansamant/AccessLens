
import SwiftUI

struct ObjectDetectionView: View {

    @State private var camera = CameraService()

    @Environment(\.scenePhase)
    private var scenePhase

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 22) {

                // MARK: - Header

                Image(systemName: "viewfinder")
                    .font(.system(size: 52))
                    .foregroundStyle(.blue)
                    .accessibilityHidden(true)

                Text("Live Camera")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)

                Text("Explore your surroundings using AccessLens.")
                    .foregroundStyle(.secondary)

                // MARK: - Camera Preview

                ZStack {

                    Color.black

                    CameraPreview(
                        session: camera.session
                    )
                    .accessibilityHidden(true)

                    if !camera.isRunning {

                        VStack(spacing: 12) {

                            Image(systemName: "camera")
                                .font(.system(size: 40))

                            Text(camera.statusMessage)
                                .font(.subheadline)
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(.white)
                        .padding()
                    }
                }
                .frame(height: 360)
                .clipShape(
                    RoundedRectangle(cornerRadius: 24)
                )

                // MARK: - Camera Status

                HStack(spacing: 10) {

                    Circle()
                        .fill(
                            camera.isRunning
                            ? Color.green
                            : Color.orange
                        )
                        .frame(width: 10, height: 10)
                        .accessibilityHidden(true)

                    Text(camera.statusMessage)
                        .font(.headline)

                    Spacer()
                }
                .padding()
                .background(
                    .thinMaterial,
                    in: RoundedRectangle(cornerRadius: 16)
                )

                // MARK: - Privacy

                Label(
                    "Camera preview stays on your device.",
                    systemImage: "lock.shield"
                )
                .font(.footnote)
                .foregroundStyle(.secondary)

                // MARK: - Upcoming Features

                VStack(alignment: .leading, spacing: 10) {

                    Label(
                        "Object Intelligence",
                        systemImage: "brain"
                    )
                    .font(.headline)

                    Text(
                        "Object recognition will be available after Core ML integration."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                .padding()
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )
                .background(
                    .regularMaterial,
                    in: RoundedRectangle(cornerRadius: 20)
                )
            }
            .padding(24)
        }
        .navigationTitle("Detect Objects")
        .navigationBarTitleDisplayMode(.inline)

        // MARK: - Camera Lifecycle

        .task(id: scenePhase) {

            if scenePhase == .active {
                await camera.start()
            } else {
                camera.stop()
            }
        }
        .onDisappear {
            camera.stop()
        }
    }
}
