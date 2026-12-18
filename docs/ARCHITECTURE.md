
# AccessLens — System Architecture

## 1. Architecture Overview

AccessLens is a modular, native iOS application combining
computer vision, natural language processing, retrieval-augmented
generation, and accessibility technologies.

The architecture separates the presentation, application
state, service, and data-model responsibilities.

```mermaid
flowchart TD
    U["User"] --> UI["SwiftUI Interface"]
    UI --> V["Live Vision"]
    UI --> O["Read Text"]
    UI --> A["Ask AI"]
    UI --> E["Evaluation Lab"]
    V --> C["Core ML and Object Tracking"]
    O --> OCR["Vision OCR"]
    A --> R["RAG and Conversation Memory"]
    R --> F["Apple Foundation Models"]
    F --> G["Grounding Validation"]
    C --> X["Accessible Output"]
    OCR --> X
    G --> X
    X --> S["Speech · VoiceOver · Haptics"]
    E --> M["Accuracy and Performance Metrics"]
```

## 2. Application Layers

| Layer | Responsibility |
|---|---|
| Views | SwiftUI presentation and interaction |
| ViewModels | Application state and workflow coordination |
| Services | AI, computer vision, retrieval, and accessibility |
| Models | Detection results, conversation turns, and metrics |

This separation improves maintainability, supports
independent testing, and reduces coupling between features.

## 3. Computer Vision Pipeline

```mermaid
flowchart LR
    A["Camera"] --> B["CameraService"]
    B --> C["ObjectDetectionService"]
    C --> D["Core ML"]
    D --> E["ObjectTrackingService"]
    E --> F["Spatial Understanding"]
    F --> G["Visual and Spoken Feedback"]
```

The computer vision pipeline processes camera frames using
a Core ML object detection model.

The object tracking layer associates detections across
frames, distinguishes tentative and confirmed objects,
and estimates their relative position within the scene.

The application can present detected objects visually
and communicate scene descriptions through speech.

## 4. Document Intelligence Pipeline

```mermaid
flowchart TD
    D["Photo / PDF / Text"] --> T["Text Extraction"]
    T --> C["Document Chunking"]
    C --> R["Hybrid Retrieval"]
    Q["User Question"] --> M["Conversation Context"]
    M --> R
    R --> P["Relevant Document Excerpts"]
    P --> AI["On-device Foundation Models"]
    AI --> G["Grounding Validation"]
    G --> V{"Validation Passed?"}
    V -->|Yes| A["Answer with Retrieved Sources"]
    V -->|No| B["Insufficient Evidence"]
```

Document intelligence combines text extraction,
hybrid retrieval, conversational context, and
on-device language generation.

### Hybrid Retrieval

The retrieval layer combines lexical matching using
BM25 with semantic representations using Apple's
Natural Language framework.

The combination helps identify relevant document
excerpts based on both keywords and semantic similarity.

### Grounding Validation

Generated responses undergo checks involving
retrieved evidence, source identifiers, and numeric
consistency.

The grounding layer is designed to reduce unsupported
responses. It does not guarantee factual correctness
or relevance in every case.

## 5. Conversational Intelligence

Conversation history supports contextual follow-up
questions and document-based interactions.

The conversation layer helps resolve references to
previous questions before retrieving additional evidence.

## 6. Accessibility Architecture

```mermaid
flowchart LR
    A["Application Events"] --> B["AccessibilityFeedbackService"]
    B --> C["VoiceOver Announcements"]
    B --> D["Haptic Feedback"]
    A --> E["SpeechService"]
    E --> F["Spoken Output"]
    G["Accessibility Preferences"] --> H["Adaptive SwiftUI Interface"]
```

Accessibility features include adjustable text size,
high-contrast presentation, simplified navigation,
voice input, speech output, and haptic feedback.

## 7. Evaluation Architecture

The evaluation tools support analysis of retrieval,
generation quality, grounding, OCR, and camera
performance.

Evaluated metrics include:

- Answer accuracy.
- Unsupported response rate.
- Retrieval precision and recall.
- Mean reciprocal rank.
- Retrieval and generation latency.
- OCR character error rate.
- Camera processing latency.
- Memory usage.

Results are experimental and depend on the hardware,
model, input documents, and test cases.

## 8. Engineering Design Decisions

### Native iOS Development

SwiftUI provides the application interface, while
Apple frameworks support computer vision, document
processing, language intelligence, and accessibility.

### On-device Intelligence

AccessLens prioritizes local processing for its core
AI functionality, subject to device compatibility
and the availability of required system models.

### Modular Architecture

Independent services simplify maintenance,
debugging, and feature development.

### Evidence Grounding

Retrieved document context and validation checks
help reduce unsupported AI-generated answers.

### Accessibility-first Design

Multiple input and output methods accommodate
different interaction preferences.

## 9. Testing Environment

Development hardware:

- MacBook Air with Apple M1 and 8 GB RAM.

Physical testing devices:

- iPhone 16 Plus.
- iPad with A16 chip.

Foundation Models functionality is dependent on
Apple Intelligence availability. Non-AI features
can operate independently of Foundation Models.

## 10. Limitations

- Object detection depends on supported model classes.
- Recognition accuracy varies with lighting and camera quality.
- Retrieval may fail to identify the most relevant evidence.
- Grounding checks cannot guarantee factual correctness.
- Performance measurements require broader validation.
- Accessibility support requires continued user testing.

The diagrams describe the functional architecture and
are not an exhaustive class-level dependency map.

## Author

Aryan Samant

M.S. Data Science
University at Buffalo

