import Testing

@testable import ReaderCore

struct PersianTextTests {
    private func words(_ text: String) -> [String] {
        PersianText.words(in: text).map { String(text[$0]) }
    }

    @Test func `splits words and leaves out punctuation`() {
        #expect(words("سلام، خوبی؟ «آره»!") == ["سلام", "خوبی", "آره"])
    }

    @Test func `keeps half-spaces inside words but not at their edges`() {
        #expect(words("می‌خواهم ‌برم‌") == ["می‌خواهم", "برم"])
    }

    @Test func `counts numbers but not links, names or English`() {
        #expect(words("ساعت ۸ تا 10 @someone https://t.me/abc/12 hello") == ["ساعت", "۸", "تا", "10"])
    }

    @Test func `keeps a Persian ending on an English word`() {
        #expect(words("linkو بده") == ["linkو", "بده"])
    }

    @Test func `knows which text has Persian in it`() {
        #expect(PersianText.hasPersian("ok باشه"))
        #expect(!PersianText.hasPersian("ok 👍 ۱۲"))
        #expect(!PersianText.hasPersian("؟"))
    }

    @Test func `finds the Persian in mixed text`() {
        func runs(_ text: String) -> [String] { PersianText.persianRuns(in: text).map { String(text[$0]) } }
        #expect(runs("News | خبر روز، ۱۲ (live)") == ["خبر روز، ۱۲"])
        #expect(runs("ریپ is short for می‌روم.") == ["ریپ", "می‌روم"])
        #expect(runs("  hello 😂 ").isEmpty)
    }

    @Test func `treats different spellings of a word as the same`() {
        #expect(PersianText.normalised("كتابي") == PersianText.normalised("کتابی"))
        #expect(PersianText.normalised("می‌شود") == PersianText.normalised("میشود"))
        #expect(PersianText.normalised("سـلام") == "سلام")
    }

    @Test func `puts readings back among the original punctuation`() {
        let paragraph = Paragraph(id: 0, text: "سلام، «علی»! خوبی؟ 😂")
        let help = paragraph.pinglish([Reading(text: "salâm"), Reading(text: "Ali", isUnsure: true), Reading(text: "khubi")])
        #expect(help.text == "salâm, “Ali”! khubi? 😂")
        #expect(help.readings?.map(\.isUnsure) == [false, true, false])
    }

    @Test func `lists readings that can't be matched to words`() {
        let help = Paragraph(id: 3, text: "سلام خوبی؟").pinglish([Reading(text: "salâm")])
        #expect(help.id == 3)
        #expect(help.text == "salâm")
        #expect(help.readings == nil)
    }

    @Test func `splits a message into the lines with something in them`() {
        let paragraphs = Paragraph.split("یک\n\n  دو  \r\n \nthree")
        #expect(paragraphs.map(\.text) == ["یک", "دو", "three"])
        #expect(paragraphs.map(\.id) == [0, 1, 2])
        #expect(paragraphs.map(\.hasPersian) == [true, true, false])
    }
}
