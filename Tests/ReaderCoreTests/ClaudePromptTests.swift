import Foundation
import Testing

@testable import ReaderCore

struct ClaudePromptTests {
    private func request(_ kind: HelpKind, _ text: String = "سلام خوبی؟") -> TranslationRequest {
        TranslationRequest(kind: kind, paragraphs: Paragraph.split(text))
    }

    private func paragraph(_ line: String, _ kind: HelpKind) -> ParagraphHelp? {
        guard case .paragraph(let help) = ClaudePrompt.read(line, for: request(kind)) else { return nil }
        return help
    }

    @Test func `reads English`() {
        #expect(paragraph(#"{"id":0,"en":"Hi, how are you?"}"#, .english)?.text == "Hi, how are you?")
    }

    @Test func `reads Pinglish and its doubts`() {
        let help = paragraph(#"{"id":0,"w":["salâm","khubi?"]}"#, .pinglish)
        #expect(help?.text == "salâm khubi?")
        #expect(help?.readings == [Reading(text: "salâm"), Reading(text: "khubi", isUnsure: true)])
    }

    @Test(arguments: ["", "```json", "Here you go:", #"{"id":9,"en":"Hi"}"#, #"{"id":0}"#, #"{"id":0,"w":["a"]}"#])
    func `skips lines that aren't part of the answer`(line: String) {
        #expect(ClaudePrompt.read(line, for: request(.english)) == nil)
    }

    @Test func `reads what a second look found`() throws {
        let line = #"{"changed":true,"why":"It means reply.","word_notes":[{"word":"ریپ","note":"reply"}]}"#
        guard case .verdict(let verdict) = ClaudePrompt.read(line, for: request(.english)) else {
            Issue.record("Not read as a verdict")
            return
        }
        #expect(verdict.changed)
        #expect(verdict.explanation == "It means reply.")
        #expect(verdict.lessons.map(\.word) == ["ریپ"])
    }

    @Test func `sends words only for Pinglish, and nothing that isn't there`() throws {
        func sent(_ kind: HelpKind) throws -> [String: Any] {
            let data = try ClaudePrompt.material(for: request(kind))
            return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        }
        #expect(try sent(.english).keys.sorted() == ["paragraphs"])
        let paragraph = try #require((try sent(.pinglish)["paragraphs"] as? [[String: Any]])?.first)
        #expect(paragraph["words"] as? [String] == ["سلام", "خوبی"])
    }
}

extension ClaudePrompt.Line: Equatable {
    public static func == (left: Self, right: Self) -> Bool { "\(left)" == "\(right)" }
}
