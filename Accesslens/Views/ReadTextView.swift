
import SwiftUI
import PhotosUI

struct ReadTextView: View {

    @State private var selectedPhoto: PhotosPickerItem?

    @State private var viewModel = ReadTextViewModel()

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 20) {

                // MARK: - Header

                Image(systemName: "text.viewfinder")
                    .font(.system(size: 55))
                    .foregroundStyle(.purple)
                    .accessibilityHidden(true)

                Text("Intelligent Text Reader")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)

                Text("Select a photo to extract and listen to text.")
                    .foregroundStyle(.secondary)

                // MARK: - Photo Picker

                PhotosPicker(
                    selection: $selectedPhoto,
                    matching: .images
                ) {
                    Label(
                        "Select Photo",
                        systemImage: "photo.on.rectangle"
                    )
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(8)
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)

                // MARK: - Image Preview

                if let image = viewModel.selectedImage {

                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 280)
                        .frame(maxWidth: .infinity)
                        .clipShape(
                            RoundedRectangle(cornerRadius: 16)
                        )
                        .accessibilityLabel("Selected document")
                }

                // MARK: - Loading Indicator

                if viewModel.isProcessing {

                    ProgressView("Recognizing text...")
                        .frame(maxWidth: .infinity)
                        .padding()
                }

                // MARK: - Error Message

                if !viewModel.errorMessage.isEmpty {

                    Label(
                        viewModel.errorMessage,
                        systemImage: "exclamationmark.circle"
                    )
                    .foregroundStyle(.red)
                }

                // MARK: - Recognized Text

                if !viewModel.recognizedText.isEmpty {

                    Text("Recognized Text")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)

                    Text(viewModel.recognizedText)
                        .font(.body)
                        .textSelection(.enabled)
                        .frame(
                            maxWidth: .infinity,
                            alignment: .leading
                        )
                        .padding()
                        .background(
                            .thinMaterial,
                            in: RoundedRectangle(
                                cornerRadius: 16
                            )
                        )

                    // MARK: - Speech Speed

                    Text("Speech Speed")
                        .font(.headline)

                    Slider(
                        value: $viewModel.speechSpeed,
                        in: 0.3...0.6
                    )
                    .accessibilityLabel("Speech speed")

                    // MARK: - Read Aloud

                    Button {
                        viewModel.readAloud()
                    } label: {

                        Label(
                            "Read Aloud",
                            systemImage: "speaker.wave.2.fill"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(8)
                    }
                    .buttonStyle(.borderedProminent)

                    // MARK: - Stop Reading

                    Button {
                        viewModel.stopReading()
                    } label: {

                        Label(
                            "Stop Reading",
                            systemImage: "stop.fill"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(8)
                    }
                    .buttonStyle(.bordered)

                    // MARK: - Copy Text

                    Button {
                        viewModel.copyText()
                    } label: {

                        Label(
                            "Copy Text",
                            systemImage: "doc.on.doc"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(8)
                    }
                    .buttonStyle(.bordered)
                }

                // MARK: - Privacy

                Label(
                    "Text recognition runs on your device.",
                    systemImage: "lock.shield"
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .navigationTitle("Read Text")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: selectedPhoto) {
            await viewModel.processPhoto(selectedPhoto)
        }
        .onDisappear {
            viewModel.stopReading()
        }
    }
}

#Preview {
    NavigationStack {
        ReadTextView()
    }
}

