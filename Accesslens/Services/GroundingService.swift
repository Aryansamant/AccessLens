
import Foundation
import FoundationModels

// MARK: - Structured AI Output

@Generable
struct GroundedEvidence {

    @Guide(description: "The exact excerpt ID from the source")
    var excerptID: Int

    @Guide(description: "A short verbatim supporting quote")
    var quote: String
}

@Generable
struct GroundedDraft {

    @Guide(description: "Whether the source answers the question")
    var hasAnswer: Bool

    @Guide(description: "Exact supporting quotes from the source")
    var evidence: [GroundedEvidence]

    @Guide(description: "Concise answer without page citations")
    var answer: String
}

// MARK: - Document Excerpt

struct GroundingExcerpt {

    let id: Int
    let page: Int
    let text: String
}

// MARK: - Validation Service

@MainActor
enum GroundingService {

    // MARK: - Extract Existing RAG Excerpts

    static func parseExcerpts(
        from document: String
    ) -> [GroundingExcerpt] {

        let pattern =
            #"(?m)^\[Page (\d+), excerpt (\d+)\][ \t]*\r?\n"#

        guard let regex = try? NSRegularExpression(
            pattern: pattern
        ) else {
            return []
        }

        let source = document as NSString

        let matches = regex.matches(
            in: document,
            range: NSRange(
                location: 0,
                length: source.length
            )
        )

        var excerpts: [GroundingExcerpt] = []

        for (index, match) in matches.enumerated() {

            guard let page = Int(
                source.substring(
                    with: match.range(at: 1)
                )
            ),
            let id = Int(
                source.substring(
                    with: match.range(at: 2)
                )
            ) else {
                continue
            }

            let start = NSMaxRange(match.range)

            let end = index + 1 < matches.count
                ? matches[index + 1].range.location
                : source.length

            let text = source.substring(
                with: NSRange(
                    location: start,
                    length: end - start
                )
            )
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )

            guard !text.isEmpty else {
                continue
            }

            excerpts.append(
                GroundingExcerpt(
                    id: id,
                    page: page,
                    text: text
                )
            )
        }

        return excerpts
    }

    // MARK: - Normalize Text

    static func normalize(
        _ text: String
    ) -> String {

        text.lowercased()
            .split(whereSeparator: {
                $0.isWhitespace
            })
            .joined(separator: " ")
    }

    // MARK: - Extract Numeric Values

    static func numericValues(
        in text: String
    ) -> Set<String> {

        let pattern =
            #"\d+(?:,\d{3})*(?:\.\d+)?"#

        guard let regex = try? NSRegularExpression(
            pattern: pattern
        ) else {
            return []
        }

        let source = text as NSString

        let matches = regex.matches(
            in: text,
            range: NSRange(
                location: 0,
                length: source.length
            )
        )

        let values = matches.map { match in

            let value = source.substring(
                with: match.range
            )
            .replacingOccurrences(
                of: ",",
                with: ""
            )

            if let decimal = Decimal(
                string: value,
                locale: Locale(
                    identifier: "en_US_POSIX"
                )
            ) {

                return NSDecimalNumber(
                    decimal: decimal
                ).stringValue
            }

            return value
        }

        return Set(values)
    }

    // MARK: - Remove Leaked Document Markers

    static func cleanAnswer(
        _ text: String
    ) -> String {

        let lines = text.components(
            separatedBy: .newlines
        )

        let cleaned = lines.prefix { line in

            let marker = line
                .trimmingCharacters(
                    in: .whitespacesAndNewlines
                )
                .uppercased()

            return marker != "DOCUMENT START" &&
                   marker != "DOCUMENT END"
        }

        return cleaned
            .joined(separator: "\n")
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )
    }

    // MARK: - Validate Grounded Answer

    static func validate(
        draft: GroundedDraft,
        excerpts: [GroundingExcerpt]
    ) -> String? {

        guard draft.hasAnswer else {
            return nil
        }

        let answer = cleanAnswer(draft.answer)

        guard !answer.isEmpty,
              !draft.evidence.isEmpty,
              draft.evidence.count <= 5 else {
            return nil
        }

        // The model must not invent page citations.
        // Page references are appended by Swift below.

        let citationPattern =
            #"(?i)\b(?:pages?|excerpts?)\s+\d+"#

        if answer.range(
            of: citationPattern,
            options: .regularExpression
        ) != nil {
            return nil
        }

        var verifiedQuotes: [String] = []
        var verifiedPages = Set<Int>()

        // Validate each claimed source independently.

        for evidence in draft.evidence {

            let matchingExcerpts = excerpts.filter {
                $0.id == evidence.excerptID
            }

            guard matchingExcerpts.count == 1,
                  let source = matchingExcerpts.first else {
                return nil
            }

            let quote = normalize(evidence.quote)
            let original = normalize(source.text)

            // Reject empty or extremely short evidence.

            guard quote.count >= 12,
                  original.contains(quote) else {
                return nil
            }

            verifiedQuotes.append(evidence.quote)
            verifiedPages.insert(source.page)
        }

        // Reject new numeric values in factual RAG answers.

        let answerNumbers = numericValues(
            in: answer
        )

        let evidenceNumbers = numericValues(
            in: verifiedQuotes.joined(
                separator: "\n"
            )
        )

        guard answerNumbers.isSubset(
            of: evidenceNumbers
        ) else {
            return nil
        }

        // Construct citations using actual source metadata.

        let pages = verifiedPages
            .sorted()
            .map { String($0) }
            .joined(separator: ", ")

        let sourceLabel = verifiedPages.count == 1
            ? "Source page"
            : "Source pages"

        return """
        \(answer)

        \(sourceLabel): \(pages)
        """
    }
}

