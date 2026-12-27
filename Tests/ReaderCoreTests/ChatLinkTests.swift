import Testing

@testable import ReaderCore

struct ChatLinkTests {
    @Test(arguments: [
        "https://t.me/example_channel", "http://www.t.me/example_channel", "t.me/example_channel/123",
        "https://t.me/s/example_channel?before=5", " @example_channel ", "example_channel",
        "https://telegram.me/example_channel",
    ])
    func `finds a username`(text: String) {
        #expect(ChatLink(text: text).target == .username("example_channel"))
    }

    @Test func `finds a private chat's number`() {
        #expect(ChatLink(text: "https://t.me/c/1234567/89").target == .privateNumber(1_234_567))
        #expect(ChatLink(text: "https://t.me/c/").target == nil)
    }

    @Test func `finds invitations`() {
        #expect(ChatLink(text: "t.me/+AbC-d_1").target == .invitation("https://t.me/+AbC-d_1"))
        #expect(ChatLink(text: "https://t.me/joinchat/AbC").target == .invitation("https://t.me/joinchat/AbC"))
    }

    @Test(arguments: ["", "https://example.com/news", "two words", "سلام", "https://t.me/", "@ab"])
    func `turns down anything else`(text: String) {
        #expect(ChatLink(text: text).target == nil)
    }
}
