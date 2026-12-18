
# AccessLens

### See. Understand. Connect.

AccessLens is an accessibility-focused, on-device AI
assistant for iOS, designed to help users understand
their surroundings and interact with information through
computer vision, document intelligence, and voice assistance.

## Motivation

AccessLens explores how native Apple technologies and
machine learning can make everyday information more
accessible while prioritizing privacy and usability.

## Core Features

- Real-time object recognition using Core ML and Vision.
- Persistent object tracking and spatial scene descriptions.
- Optical Character Recognition (OCR).
- Text-to-speech and read-aloud functionality.
- On-device AI using Apple's Foundation Models framework.
- Image and PDF document processing.
- Retrieval-Augmented Generation (RAG).
- Hybrid document retrieval and grounding validation.
- Conversational memory and follow-up questions.
- Voice-based AI interaction.
- VoiceOver support and haptic feedback.
- High-contrast and simplified navigation modes.
- Adjustable text size.
- Integrated AI evaluation and camera benchmarking.

## Technology Stack

| Technology | Purpose |
|---|---|
| Swift | Application development |
| SwiftUI | Native user interface |
| Vision | Text and image recognition |
| Core ML | Object detection |
| AVFoundation | Camera processing and speech playback |
| Foundation Models | On-device language intelligence |
| Natural Language | Semantic document retrieval |
| PDFKit | PDF processing |
| Speech | Voice recognition |
| Git | Version control |

## System Architecture

AccessLens uses a modular architecture that separates
the interface, application state, AI services, and data models.

- Views: User interface and accessibility controls.
- ViewModels: Application state and feature coordination.
- Services: OCR, speech, vision, RAG, AI and evaluation.
- Models: Detection results, conversation turns and metrics.

## AI Pipeline

Document import
→ Text extraction
→ Document chunking
→ Hybrid retrieval
→ Relevant context selection
→ On-device language generation
→ Grounding validation
→ Accessible response

## Computer Vision Pipeline

Camera input
→ Core ML inference
→ Object tracking
→ Spatial understanding
→ Scene description
→ Speech and haptic feedback

## Privacy

AccessLens is designed around on-device inference
and local document processing for its core functionality.

The project explores ways to minimize reliance on
external AI services when processing user information.

## Evaluation

AccessLens includes an integrated evaluation lab for
measuring:

- Answer accuracy and grounding.
- Retrieval precision and recall.
- Mean reciprocal rank.
- Response and inference latency.
- OCR character error rate.
- Camera performance and memory usage.

Detailed experimental results and limitations will
be documented alongside the evaluation methodology.

## Accessibility

The application includes support for:

- VoiceOver navigation.
- Dynamic Type.
- High-contrast controls.
- Simplified home navigation.
- Haptic feedback.
- Voice input.
- Spoken scene descriptions.

These features represent ongoing accessibility
development and testing.

## Getting Started

1. Clone the repository.
2. Open Accesslens.xcodeproj in Xcode.
3. Configure your development team under Signing & Capabilities.
4. Select a compatible iPhone or iPad.
5. Build and run the application.

The Foundation Models features require an Apple
Intelligence-compatible device with the necessary
system features enabled and available.

The object detection model must be available in the
project with its applicable distribution permissions.

## Limitations

- Object recognition is limited to the supported model classes.
- AI-generated answers may contain inaccuracies.
- Document retrieval quality depends on extracted text.
- Advanced AI features require compatible hardware.
- AccessLens is a prototype and is not a replacement
  for professional or certified assistive equipment.

## Development Status

Functional iOS prototype with integrated computer vision,
document intelligence, conversational AI, accessibility
features, and experimental evaluation tools.

## Author

Aryan Samant

M.S. Data Science
University at Buffalo

Interests: Artificial Intelligence, Machine Learning,
On-device Intelligence, Computer Vision and iOS Development.

## Project Vision

Building accessible, intelligent and privacy-focused
experiences using native Apple technologies.


## Detailed Architecture

[System Architecture and AI Pipelines](docs/ARCHITECTURE.md)

## Evaluation Results

[AI Evaluation and Performance Report](docs/EVALUATION.md)
