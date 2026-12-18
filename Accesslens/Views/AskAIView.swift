import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit

struct AskAIView: View {

    @State private var viewModel = AskAIViewModel()

    @State private var voice = VoiceInputService()

    @State private var selectedPhoto: PhotosPickerItem?

    @State private var showPDFImporter = false

    @State private var autoVoice = false

    @State private var operation: Task<Void, Never>?

    @State private var voiceStartTask: Task<Void, Never>?

    @AppStorage("accesslens.highContrast")
    private var highContrast = false

    @Environment(\.scenePhase)
    private var scenePhase

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    var body: some View {

        ScrollViewReader { proxy in

            ScrollView {

                VStack(alignment: .leading, spacing: 20) {

                    header

                    availabilitySection

                    importSection

                    if !viewModel.pdfPages.isEmpty {

                        pdfScopeSection
                    }

                    documentSection

                    conversationSettings

                    questionSection

                    voiceSection

                    if busy {

                        progressSection
                    }

                    if let error =
                        nonEmpty(viewModel.errorMessage) {

                        errorSection(error)
                    }

                    if let error =
                        nonEmpty(voice.errorMessage) {

                        errorSection(error)
                    }

                    conversationSection

                    Color.clear
                        .frame(height: 1)
                        .id("conversationBottom")
                        .accessibilityHidden(true)
                }
                .padding()
            }
            .onChange(
                of: viewModel.turns.last?.id
            ) { _, newID in

                guard newID != nil else {
                    return
                }

                AccessibilityFeedbackService.success()

                if reduceMotion {

                    proxy.scrollTo(
                        "conversationBottom",
                        anchor: .bottom
                    )

                } else {

                    withAnimation {

                        proxy.scrollTo(
                            "conversationBottom",
                            anchor: .bottom
                        )
                    }
                }
            }
        }
        .background(
            Color(uiColor: .systemGroupedBackground)
        )
        .navigationTitle("Ask AI")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $showPDFImporter,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in

            switch result {

            case .success(let urls):

                guard let url = urls.first else {
                    return
                }

                runOperation {

                    await viewModel.processPDF(
                        from: url
                    )
                }

            case .failure(let error):

                viewModel.errorMessage =
                    error.localizedDescription
            }
        }
        .onChange(of: selectedPhoto) { _, photo in

            guard let photo else {
                return
            }

            runOperation {

                await viewModel.processPhoto(photo)
            }
        }
        .onChange(of: voice.transcript) { _, text in

            let cleaned = text.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

            guard !cleaned.isEmpty else {
                return
            }

            viewModel.question = cleaned

            if autoVoice {

                submit(speak: true)
            }
        }
        .task {

            viewModel.checkAvailability()
        }
        .onChange(of: scenePhase) { _, phase in

            if phase == .active {

                viewModel.checkAvailability()
            }
        }
        .onDisappear {

            operation?.cancel()

            voiceStartTask?.cancel()

            voice.cancel()

            viewModel.stopSpeaking()
        }
    }

    // MARK: - Header

    private var header: some View {

        VStack(alignment: .leading, spacing: 8) {

            Label(
                "Intelligent Assistant",
                systemImage: "sparkles"
            )
            .font(.title2.bold())
            .accessibilityAddTraits(.isHeader)

            Text(
                "Understand documents, ask questions and continue conversations with private, on-device AI."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - AI Availability

    private var availabilitySection: some View {

        panel {

            HStack(alignment: .top, spacing: 12) {

                Image(
                    systemName: viewModel.isAIAvailable
                        ? "checkmark.shield.fill"
                        : "exclamationmark.shield"
                )
                .font(.title2)
                .foregroundStyle(
                    viewModel.isAIAvailable
                        ? Color.green
                        : Color.orange
                )
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 5) {

                    Text(
                        viewModel.isAIAvailable
                            ? "On-device AI ready"
                            : "AI unavailable"
                    )
                    .font(.headline)

                    Text(viewModel.aiStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            Button {

                viewModel.checkAvailability()

            } label: {

                Label(
                    "Refresh AI Status",
                    systemImage: "arrow.clockwise"
                )
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: - Document Import

    private var importSection: some View {

        panel {

            heading("Import Document")

            ViewThatFits(in: .horizontal) {

                HStack {

                    photoButton

                    pdfButton
                }

                VStack {

                    photoButton

                    pdfButton
                }
            }
            .disabled(busy || voice.isBusy)

            if !viewModel.pdfFileName.isEmpty {

                Label(
                    viewModel.pdfFileName,
                    systemImage: "doc.fill"
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }

            if let image = viewModel.selectedImage {

                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 220)
                    .frame(maxWidth: .infinity)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 14)
                    )
                    .accessibilityLabel(
                        "Selected document image"
                    )
            }
        }
    }

    private var photoButton: some View {

        PhotosPicker(
            selection: $selectedPhoto,
            matching: .images
        ) {

            Label(
                "Photo",
                systemImage: "photo.on.rectangle"
            )
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel("Import photo")
        .accessibilityHint(
            "Choose an image and recognize its text."
        )
    }

    private var pdfButton: some View {

        Button {

            showPDFImporter = true

        } label: {

            Label(
                "PDF",
                systemImage: "doc.text"
            )
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel("Import PDF")
        .accessibilityHint(
            "Choose a PDF document from Files."
        )
    }

    // MARK: - PDF Page Scope

    private var pdfScopeSection: some View {

        panel {

            heading("PDF Scope")

            Text(
                "\(viewModel.pdfPages.count) pages available"
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            Picker(
                "Document scope",
                selection: Binding(
                    get: {
                        viewModel.selectedPage
                    },
                    set: {
                        viewModel.selectPDFPage($0)
                    }
                )
            ) {

                Text("Search Entire PDF")
                    .tag(0)

                ForEach(
                    viewModel.pdfPages.indices,
                    id: \.self
                ) { index in

                    Text("Page \(index + 1)")
                        .tag(index + 1)
                }
            }
            .pickerStyle(.menu)
            .disabled(busy)
            .accessibilityHint(
                "Choose one page or search the entire PDF."
            )
        }
    }

    // MARK: - Document Text

    private var documentSection: some View {

        panel {

            heading("Document Text")

            TextEditor(
                text: Binding(
                    get: {
                        viewModel.documentText
                    },
                    set: {
                        viewModel.updateDocumentText($0)
                    }
                )
            )
            .frame(minHeight: 140)
            .scrollContentBackground(.hidden)
            .padding(8)
            .background(
                Color(uiColor: .tertiarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 12)
            )
            .disabled(busy)
            .accessibilityLabel("Document text")
            .accessibilityHint(
                "Edit the imported text or paste your own text here."
            )

            Text(
                "\(viewModel.documentText.count) characters"
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            Button(role: .destructive) {

                selectedPhoto = nil

                viewModel.clearDocument()

            } label: {

                Label(
                    "Clear Document",
                    systemImage: "trash"
                )
            }
            .disabled(
                busy || viewModel.documentText.isEmpty
            )
        }
    }

    // MARK: - Conversation Settings

    private var conversationSettings: some View {

        panel {

            heading("Conversation Settings")

            Toggle(
                "Remember Conversation",
                isOn: $viewModel.rememberContext
            )
            .accessibilityHint(
                "Use previous questions and answers to understand follow-up questions."
            )

            Toggle(
                "Automatic Voice Assistant",
                isOn: $autoVoice
            )
            .accessibilityHint(
                "Automatically submits recognized speech and reads the AI answer aloud."
            )

            Text(
                "Conversation memory helps AccessLens understand follow-up questions."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .disabled(busy)
    }

    // MARK: - Question Input

    private var questionSection: some View {

        panel {

            heading("Ask a Question")

            TextField(
                "What would you like to know?",
                text: $viewModel.question,
                axis: .vertical
            )
            .textFieldStyle(.roundedBorder)
            .lineLimit(2...6)
            .disabled(busy)
            .accessibilityLabel("Your question")
            .accessibilityHint(
                "Type a question about the loaded document."
            )

            Button {

                submit(speak: false)

            } label: {

                Label(
                    "Ask AccessLens",
                    systemImage: "sparkles"
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(
                busy ||
                voice.isBusy ||
                !viewModel.isAIAvailable ||
                viewModel.documentText.isEmpty ||
                viewModel.question
                    .trimmingCharacters(
                        in: .whitespacesAndNewlines
                    )
                    .isEmpty
            )
            .accessibilityHint(
                "Generates an answer grounded in your document."
            )

            Button {

                runOperation {

                    await viewModel.generate(
                        overview: true,
                        speakAutomatically: false
                    )
                }

            } label: {

                Label(
                    "Document Overview",
                    systemImage: "list.bullet.rectangle"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(
                busy ||
                voice.isBusy ||
                !viewModel.isAIAvailable ||
                viewModel.documentText.isEmpty
            )
        }
    }

    // MARK: - Voice Assistant

    private var voiceSection: some View {

        panel {

            heading("Voice Assistant")

            if voice.isPreparing {

                ProgressView("Preparing microphone...")

            } else if voice.isRecording {

                Label(
                    "Listening...",
                    systemImage: "waveform"
                )
                .foregroundStyle(.red)
                .font(.headline)

            } else if voice.isTranscribing {

                ProgressView("Transcribing speech...")

            } else {

                Text(
                    "Speak your question instead of typing."
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }

            Button {

                toggleRecording()

            } label: {

                Label(
                    voice.isRecording
                        ? "Stop Recording"
                        : "Start Recording",
                    systemImage: voice.isRecording
                        ? "stop.circle.fill"
                        : "mic.fill"
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
            }
            .buttonStyle(.borderedProminent)
            .tint(
                voice.isRecording
                    ? .red
                    : .purple
            )
            .disabled(
                busy ||
                voice.isPreparing ||
                voice.isTranscribing
            )
            .accessibilityHint(
                voice.isRecording
                    ? "Stops recording and converts speech to text."
                    : "Starts recording your question."
            )

            if voice.isBusy {

                Button("Cancel Voice Input") {

                    voiceStartTask?.cancel()

                    voice.cancel()
                }
                .buttonStyle(.bordered)
            }

            if !voice.transcript.isEmpty {

                Text(voice.transcript)
                    .font(.subheadline)
                    .accessibilityLabel(
                        "Recognized speech: \(voice.transcript)"
                    )
            }

            Button {

                viewModel.stopSpeaking()

            } label: {

                Label(
                    "Stop Speaking",
                    systemImage: "speaker.slash"
                )
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: - Conversation History

    private var conversationSection: some View {

        VStack(alignment: .leading, spacing: 16) {

            HStack {

                Text("Conversation")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)

                Spacer()

                if !viewModel.turns.isEmpty {

                    Button(
                        role: .destructive
                    ) {

                        viewModel.clearConversation()

                    } label: {

                        Image(systemName: "trash")
                    }
                    .disabled(busy)
                    .accessibilityLabel("Clear conversation")
                }
            }

            if viewModel.turns.isEmpty {

                ContentUnavailableView(
                    "No Conversation Yet",
                    systemImage: "bubble.left.and.bubble.right",
                    description: Text(
                        "Import a document and ask your first question."
                    )
                )

            } else {

                ForEach(
                    viewModel.turns,
                    id: \.id
                ) { turn in

                    conversationCard(turn)
                }
            }
        }
    }

    // MARK: - Conversation Card

    private func conversationCard(
        _ turn: ConversationTurn
    ) -> some View {

        panel {

            Label(
                "You",
                systemImage: "person.circle.fill"
            )
            .font(.headline)

            Text(turn.question)
                .font(.body)
                .textSelection(.enabled)

            Divider()

            Label(
                "AccessLens",
                systemImage: "sparkles"
            )
            .font(.headline)
            .foregroundStyle(
                highContrast
                    ? Color.primary
                    : Color.purple
            )

            Text(turn.answer)
                .font(.body)
                .textSelection(.enabled)
                .fixedSize(
                    horizontal: false,
                    vertical: true
                )

            if turn.usedConversationContext {

                Label(
                    "Conversation context used",
                    systemImage: "brain"
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                DisclosureGroup("Resolved question") {

                    Text(turn.resolvedQuestion)
                        .font(.subheadline)
                }
            }

            ViewThatFits(in: .horizontal) {

                HStack {

                    readButton(turn)

                    copyButton(turn)
                }

                VStack {

                    readButton(turn)

                    copyButton(turn)
                }
            }

            if !turn.sources.isEmpty {

                sourcesSection(turn)
            }

            Divider()

            performanceSection(turn)
        }
    }

    // MARK: - Answer Actions

    private func readButton(
        _ turn: ConversationTurn
    ) -> some View {

        Button {

            viewModel.readAnswer(turn.answer)

        } label: {

            Label(
                "Read Aloud",
                systemImage: "speaker.wave.2.fill"
            )
        }
        .buttonStyle(.bordered)
        .accessibilityHint(
            "Reads this AI response aloud."
        )
    }

    private func copyButton(
        _ turn: ConversationTurn
    ) -> some View {

        Button {

            viewModel.copyAnswer(turn.answer)

            AccessibilityFeedbackService.success()

        } label: {

            Label(
                "Copy",
                systemImage: "doc.on.doc"
            )
        }
        .buttonStyle(.bordered)
        .accessibilityLabel("Copy answer")
    }

    // MARK: - Retrieved Sources

    private func sourcesSection(
        _ turn: ConversationTurn
    ) -> some View {

        DisclosureGroup(
            "Retrieved Sources (\(turn.sources.count))"
        ) {

            VStack(alignment: .leading, spacing: 12) {

                Text(
                    "These excerpts were retrieved from your document. They are not independently verified citations."
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                ForEach(
                    turn.sources,
                    id: \.id
                ) { source in

                    VStack(alignment: .leading, spacing: 8) {

                        Text(
                            "Page \(source.page) · Excerpt \(source.id)"
                        )
                        .font(.caption.bold())

                        Text(source.text)
                            .font(.subheadline)
                            .textSelection(.enabled)
                    }
                    .frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )
                    .padding(12)
                    .background(
                        Color(
                            uiColor: .tertiarySystemGroupedBackground
                        ),
                        in: RoundedRectangle(
                            cornerRadius: 12
                        )
                    )
                }
            }
            .padding(.top, 10)
        }
    }

    // MARK: - Performance Metrics

    private func performanceSection(
        _ turn: ConversationTurn
    ) -> some View {

        DisclosureGroup("Performance Metrics") {

            VStack(alignment: .leading, spacing: 10) {

                metricRow(
                    "Context processing",
                    milliseconds(turn.contextTime)
                )

                metricRow(
                    "Retrieval",
                    milliseconds(turn.retrievalTime)
                )

                metricRow(
                    "Generation",
                    milliseconds(turn.generationTime)
                )

                metricRow(
                    "Total",
                    milliseconds(turn.totalTime)
                )
            }
            .padding(.vertical, 8)
        }
        .font(.subheadline)
    }

    private func metricRow(
        _ title: String,
        _ value: String
    ) -> some View {

        HStack {

            Text(title)

            Spacer()

            Text(value)
                .monospacedDigit()
                .fontWeight(.semibold)
        }
        .accessibilityElement(children: .combine)
    }

    private func milliseconds(
        _ seconds: Double
    ) -> String {

        String(
            format: "%.1f ms",
            seconds * 1000
        )
    }

    // MARK: - Progress

    private var progressSection: some View {

        panel {

            HStack(spacing: 12) {

                ProgressView()

                Text(
                    viewModel.status.isEmpty
                        ? "Processing..."
                        : viewModel.status
                )
                .font(.subheadline)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Errors

    private func errorSection(
        _ message: String
    ) -> some View {

        Label(
            message,
            systemImage: "exclamationmark.triangle.fill"
        )
        .font(.subheadline)
        .foregroundStyle(.red)
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .padding()
        .background(
            Color.red.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 12)
        )
        .accessibilityLabel("Error: \(message)")
    }

    // MARK: - Submit Question

    private func submit(speak: Bool) {

        guard !busy else {
            return
        }

        guard !viewModel.documentText.isEmpty else {

            viewModel.errorMessage =
                "Please import a document first."

            return
        }

        guard !viewModel.question
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            .isEmpty else {

            return
        }

        runOperation {

            await viewModel.generate(
                speakAutomatically: speak
            )
        }
    }

    // MARK: - Voice Recording

    private func toggleRecording() {

        if voice.isRecording {

            voice.stopAndTranscribe()

        } else {

            viewModel.stopSpeaking()

            voiceStartTask?.cancel()

            voiceStartTask = Task {

                await voice.start()
            }
        }
    }

    // MARK: - Async Operation

    private func runOperation(
        _ action: @escaping @MainActor () async -> Void
    ) {

        guard operation == nil else {
            return
        }

        operation = Task { @MainActor in

            defer {
                operation = nil
            }

            await action()
        }
    }

    private var busy: Bool {

        operation != nil ||
        viewModel.isScanning ||
        viewModel.isGenerating
    }

    // MARK: - Shared UI

    private func heading(
        _ title: String
    ) -> some View {

        Text(title)
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
    }

    private func panel<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {

        VStack(alignment: .leading, spacing: 14) {

            content()
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .padding(16)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 20)
        )
        .overlay {

            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(
                    highContrast
                        ? Color.primary
                        : Color.primary.opacity(0.06),
                    lineWidth: highContrast ? 2 : 1
                )
        }
    }

    private func nonEmpty(
        _ value: String?
    ) -> String? {

        guard let value,
              !value.isEmpty else {

            return nil
        }

        return value
    }
}

#Preview {
    NavigationStack {
        AskAIView()
    }
}
