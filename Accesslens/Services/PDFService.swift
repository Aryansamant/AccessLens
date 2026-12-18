
import Foundation
import PDFKit
import UIKit

struct PDFImportResult {
    let fileName: String
    let pages: [String]
}

@MainActor
struct PDFService {

    static func extractText(
        from url: URL
    ) async throws -> PDFImportResult {

        // Access the selected file securely
        let hasAccess = url.startAccessingSecurityScopedResource()

        defer {
            if hasAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let values = try url.resourceValues(
            forKeys: [.fileSizeKey]
        )

        if let size = values.fileSize,
           size > 25 * 1024 * 1024 {
            throw PDFImportError.message(
                "Please select a PDF smaller than 25 MB."
            )
        }

        guard let document = PDFDocument(url: url) else {
            throw PDFImportError.message(
                "Unable to open this PDF."
            )
        }

        guard !document.isLocked else {
            throw PDFImportError.message(
                "This PDF is password protected."
            )
        }

        guard document.pageCount > 0 else {
            throw PDFImportError.message(
                "The PDF contains no pages."
            )
        }

        guard document.pageCount <= 30 else {
            throw PDFImportError.message(
                "Please select a PDF with 30 pages or fewer."
            )
        }

        var extractedPages: [String] = []

        for index in 0..<document.pageCount {

            try Task.checkCancellation()

            guard let page = document.page(at: index) else {
                extractedPages.append("")
                continue
            }

            // First attempt native PDF text extraction
            let nativeText = (page.string ?? "")
                .trimmingCharacters(
                    in: .whitespacesAndNewlines
                )

            if !nativeText.isEmpty {

                extractedPages.append(nativeText)

            } else {

                // Fallback to Vision OCR for scanned pages
                let image = page.thumbnail(
                    of: CGSize(
                        width: 1800,
                        height: 2400
                    ),
                    for: .mediaBox
                )

                guard let imageData = image.jpegData(
                    compressionQuality: 0.9
                ) else {
                    extractedPages.append("")
                    continue
                }

                let recognizedText =
                    try await OCRService.recognizeText(
                        from: imageData
                    )

                extractedPages.append(
                    recognizedText.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    )
                )
            }

            await Task.yield()
        }

        try Task.checkCancellation()

        guard extractedPages.contains(
            where: { !$0.isEmpty }
        ) else {
            throw PDFImportError.message(
                "No readable text was found in this PDF."
            )
        }

        return PDFImportResult(
            fileName: url.lastPathComponent,
            pages: extractedPages
        )
    }
}

enum PDFImportError: LocalizedError {

    case message(String)

    var errorDescription: String? {
        switch self {
        case .message(let text):
            return text
        }
    }
}


