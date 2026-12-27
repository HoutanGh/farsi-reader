#if os(macOS)
import Foundation
import Synchronization

/// Translates with Claude, through Claude Code.
public struct ClaudeCodeTranslator: Translator {
    public static let everydayModel = "claude-sonnet-5-6"
    /// A different model looks again when the reader doubts something, for a real second opinion.
    public static let secondOpinionModel = "claude-opus-5-6"

    private let model: String?

    /// `model` replaces the usual choice, for comparing models.
    public init(model: String? = nil) {
        self.model = model
    }

    public func translate(
        _ request: TranslationRequest, onParagraph: @escaping @Sendable (ParagraphHelp) -> Void
    ) async throws -> TranslationResponse {
        let model = model ?? (request.retry == nil ? Self.everydayModel : Self.secondOpinionModel)
        let answer = Mutex(TranslationResponse(paragraphs: [], model: model))
        try await ClaudeCode.ask(
            model: model, instructions: ClaudePrompt.instructions(for: request),
            material: ClaudePrompt.material(for: request)
        ) { line in
            switch ClaudePrompt.read(line, for: request) {
            case .paragraph(let help):
                answer.withLock { $0.paragraphs.append(help) }
                onParagraph(help)
            case .verdict(let verdict): answer.withLock { $0.verdict = verdict }
            case nil: break
            }
        }
        return answer.withLock { $0 }
    }
}
#endif
