import Foundation
import TDLibKit
import Testing

@testable import TelegramSource

struct MessageReaderTests {
    /// Decodes the way Telegram's library does.
    private func rich(_ blocks: String, isFull: Bool = true) throws -> RichMessage {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let json = #"{"@type":"richMessage","blocks":[\#(blocks)],"is_full":\#(isFull),"is_rtl":true}"#
        return try decoder.decode(RichMessage.self, from: Data(json.utf8))
    }

    @Test func `reads headings and paragraphs, joining styled words`() throws {
        let message = try rich(
            """
            {"@type":"pageBlockTitle","title":{"@type":"richTextPlain","text":"عنوان"}},
            {"@type":"pageBlockDivider"},
            {"@type":"pageBlockParagraph","text":{"@type":"richTexts","texts":[
                {"@type":"richTextPlain","text":"سلام "},
                {"@type":"richTextBold","text":{"@type":"richTextPlain","text":"دنیا"}},
                {"@type":"richTextPlain","text":"!"}]}}
            """)
        #expect(MessageReader.plainText(of: message) == "عنوان\nسلام دنیا!")
    }

    @Test func `reads what's inside a quote`() throws {
        let message = try rich(
            """
            {"@type":"pageBlockBlockQuote","blocks":[
                {"@type":"pageBlockParagraph","text":{"@type":"richTextPlain","text":"یک"}},
                {"@type":"pageBlockParagraph","text":{"@type":"richTextPlain","text":"دو"}}],
             "credit":{"@type":"richTextPlain","text":""}}
            """)
        #expect(MessageReader.plainText(of: message) == "یک\nدو")
    }

    @Test func `reads plain messages and leaves out service ones`() throws {
        let text = FormattedText(entities: [], text: "سلام")
        #expect(MessageReader.content(.messageText(.init(linkPreview: nil, linkPreviewOptions: nil, text: text)))?.text == "سلام")
        #expect(MessageReader.content(.messageChatDeletePhoto) == nil)
    }
}
