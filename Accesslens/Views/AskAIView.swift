
import SwiftUI
import PhotosUI

struct AskAIView: View {

    @State private var viewModel = AskAIViewModel()

    @State private var selectedPhoto: PhotosPickerItem?

    @State private var generationTask: Task<Void, Never>?

    @Environment(\.scenePhase)
    private var scenePhase

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 24) {

                // MARK: - Header

                VStack(alignment: .leading, spacing: 10) {

                    Image(systemName: "sparkles")
                        .font(.system(size: 55))
                        .foregroundStyle(.purple)
                        .accessibilityHidden(true)

                    Text("Ask AccessLens")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)

                    Text(
                        "Your private document intelligence assistant."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }

                // MARK: - AI Status

                HStack(spacing: 10) {

                    Circle()
                        .fill(
                            viewModel.isAIAvailable
                            ? Color.green
                            : Color.orange
                        )
                        .frame(width: 10, height: 10)
                        .accessibilityHidden(true)

                    Text(viewModel.aiStatus)
                        .font(.subheadline.bold())

                    Spacer()

                    Button {
                        viewModel.checkAvailability()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Refresh AI status")
                }
                .padding()
                .background(
                    .thinMaterial,
                    in: RoundedRectangle(cornerRadius: 16)
                )

                // MARK: - Import Document

                Text("Your Document")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)

                PhotosPicker(
                    selection: $selectedPhoto,
                    matching: .images
                ) {

                    Label(
                        "Import Document",
                        systemImage: "doc.viewfinder"
                    )
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(10)
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
                .disabled(viewModel.isBusy)

                // MARK: - Document Preview

                if let image = viewModel.selectedImage {

                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 240)
                        .frame(maxWidth: .infinity)
                        .clipShape(
                            RoundedRectangle(cornerRadius: 20)
                        )
                        .accessibilityLabel("Imported document")
                }

                if viewModel.isScanning {

                    ProgressView("Reading document...")
                        .frame(maxWidth: .infinity)
                        .padding()
                }

                // MARK: - Document Text

                Text("Document Text")
                    .font(.headline)

                TextEditor(text: $viewModel.documentText)
                    .font(.body)
                    .frame(minHeight: 150)
                    .padding(8)
                    .scrollContentBackground(.hidden)
                    .background(
                        .thinMaterial,
                        in: RoundedRectangle(cornerRadius: 16)
                    )
                    .accessibilityLabel("Document text")
                    .disabled(viewModel.isBusy)

                Text(
                    "Import a photo or paste text directly."
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                // MARK: - Quick Actions

                Text("Quick Actions")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: 10) {

                    quickAction(
                        title: "Summarize Document",
                        icon: "text.alignleft",
                        prompt: "Summarize this document."
                    )

                    quickAction(
                        title: "Explain Simply",
                        icon: "lightbulb",
                        prompt:
                            "Explain this document in simple language."
                    )

                    quickAction(
                        title: "Extract Key Points",
                        icon: "list.bullet",
                        prompt:
                            "List the most important points in this document."
                    )
                }

                // MARK: - Ask Question

                Text("Ask a Question")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)

                TextField(
                    "What would you like to know?",
                    text: $viewModel.question,
                    axis: .vertical
                )
                .lineLimit(2...4)
                .padding()
                .background(
                    .thinMaterial,
                    in: RoundedRectangle(cornerRadius: 16)
                )
                .disabled(viewModel.isBusy)

                Button {

                    generateAnswer()

                } label: {

                    Label(
                        "Ask AccessLens",
                        systemImage: "sparkles"
                    )
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
                .disabled(
                    viewModel.isBusy ||
                    !viewModel.isAIAvailable ||
                    viewModel.documentText
                        .trimmingCharacters(
                            in: .whitespacesAndNewlines
                        ).isEmpty ||
                    viewModel.question
                        .trimmingCharacters(
                            in: .whitespacesAndNewlines
                        ).isEmpty
                )

                // MARK: - Generation Progress

                if viewModel.isGenerating {

                    VStack(spacing: 12) {

                        ProgressView()
                            .tint(.purple)

                        Text("AccessLens is thinking...")
                            .font(.headline)

                        Text("Processing on your device")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Button("Cancel") {
                            generationTask?.cancel()
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                }

                // MARK: - Errors

                if !viewModel.errorMessage.isEmpty {

                    Label(
                        viewModel.errorMessage,
                        systemImage: "exclamationmark.circle"
                    )
                    .foregroundStyle(.red)
                    .font(.subheadline)
                }

                // MARK: - AI Response

                if !viewModel.answer.isEmpty {

                    VStack(alignment: .leading, spacing: 16) {

                        Label(
                            "AccessLens AI",
                            systemImage: "sparkles"
                        )
                        .font(.title2.bold())
                        .foregroundStyle(.purple)

                        Text(viewModel.answer)
                            .font(.body)
                            .textSelection(.enabled)

                        Divider()

                        Label(
                            String(
                                format: "Generated in %.2f seconds",
                                viewModel.generationTime
                            ),
                            systemImage: "timer"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        Text(
                            "AI can make mistakes. Verify important information against the document."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        Button {

                            viewModel.readAnswer()

                        } label: {

                            Label(
                                "Read Answer Aloud",
                                systemImage: "speaker.wave.2.fill"
                            )
                            .frame(maxWidth: .infinity)
                            .padding(8)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {

                            viewModel.stopSpeaking()

                        } label: {

                            Label(
                                "Stop Speaking",
                                systemImage: "stop.fill"
                            )
                            .frame(maxWidth: .infinity)
                            .padding(8)
                        }
                        .buttonStyle(.bordered)

                        Button {

                            viewModel.copyAnswer()

                        } label: {

                            Label(
                                "Copy Answer",
                                systemImage: "doc.on.doc"
                            )
                            .frame(maxWidth: .infinity)
                            .padding(8)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(20)
                    .frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )
                    .background(
                        Color.purple.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 24)
                    )
                }

                // MARK: - Clear Document

                Button(role: .destructive) {

                    selectedPhoto = nil
                    viewModel.clearDocument()

                } label: {

                    Label(
                        "Clear Document",
                        systemImage: "trash"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isBusy)

                // MARK: - Privacy

                Label(
                    "Powered by on-device Apple Intelligence.",
                    systemImage: "lock.shield"
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .navigationTitle("Ask AI")
        .navigationBarTitleDisplayMode(.inline)

        .task {
            viewModel.checkAvailability()
        }

        .task(id: selectedPhoto) {

            await viewModel.processPhoto(selectedPhoto)
        }

        .onChange(of: scenePhase) { _, phase in

            if phase == .active {
                viewModel.checkAvailability()
            }
        }

        .onChange(of: viewModel.documentText) { _, _ in

            viewModel.answer = ""
        }

        .onDisappear {

            generationTask?.cancel()
            viewModel.stopSpeaking()
        }
    }

    // MARK: - Generate Answer

    private func generateAnswer() {

        guard !viewModel.isBusy else { return }

        generationTask?.cancel()

        generationTask = Task {

            await viewModel.generate()
        }
    }

    // MARK: - Quick Action Button

    private func quickAction(
        title: String,
        icon: String,
        prompt: String
    ) -> some View {

        Button {

            viewModel.question = prompt
            generateAnswer()

        } label: {

            HStack {

                Image(systemName: icon)
                    .foregroundStyle(.purple)
                    .accessibilityHidden(true)

                Text(title)
                    .foregroundStyle(.primary)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding()
            .background(
                .regularMaterial,
                in: RoundedRectangle(cornerRadius: 16)
            )
        }
        .buttonStyle(.plain)
        .disabled(
            viewModel.isBusy ||
            !viewModel.isAIAvailable ||
            viewModel.documentText
                .trimmingCharacters(
                    in: .whitespacesAndNewlines
                ).isEmpty
        )
    }
}

#Preview {

    NavigationStack {

        AskAIView()
    }
}
