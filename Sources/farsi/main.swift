import Foundation
import ReaderCore

// For Claude, or anyone in a terminal, to look at saved messages and put translations right.
// It opens the same saved library as the app. It can't reach Telegram or its sign-in.

let usage = """
    farsi: look at saved messages and correct their Pinglish and English

      farsi open                              The message last used in the app, with everything about it
      farsi show <number>                     The same for another message
      farsi recent [chat] [--count 20]        The newest saved messages, from all chats or one
      farsi search <Persian text>             Saved messages containing some text

      farsi translate <number> <english|pinglish> [paragraph]    Make whatever translations are missing
      farsi retry <number> <english|pinglish> <paragraph> [note]  Ask a second model to look again
      farsi fix <number> english <paragraph> <text> --why <reason>
      farsi fix <number> pinglish <paragraph> <reading for each word, separated by spaces> --why <reason>
      farsi use <number> <english|pinglish> <paragraph> <version>  Go back, or forward, to another version

      farsi notes                             Words to treat specially from now on
      farsi remember <word> <note>            Add or change one
      farsi forget <word>                     Remove one

      farsi chats                             Chats in the app, and any still being looked for
      farsi follow <link or @name> [--comments]   Ask the app to add a chat, or the group behind its comments

      farsi check [--model <name>]            Redo every corrected message without its corrections,
                                              to see what a change of model or prompt would get wrong

    Paragraph numbers start at 0, as `farsi show` lists them. In Pinglish, end an uncertain word with ?.
    """

struct Failure: Error {
    let message: String
}

var arguments = Array(CommandLine.arguments.dropFirst())

/// Takes `--name value` out of the arguments.
func option(_ name: String) throws -> String? {
    guard let position = arguments.firstIndex(of: name) else { return nil }
    guard arguments.indices.contains(position + 1) else { throw Failure(message: "\(name) needs a value.") }
    defer { arguments.removeSubrange(position...position + 1) }
    return arguments[position + 1]
}

func flag(_ name: String) -> Bool {
    guard let position = arguments.firstIndex(of: name) else { return false }
    arguments.remove(at: position)
    return true
}

func next(_ what: String) throws -> String {
    guard !arguments.isEmpty else { throw Failure(message: "Missing \(what). Run `farsi help` for how to use this.") }
    return arguments.removeFirst()
}

func rest() -> String? {
    defer { arguments = [] }
    return arguments.isEmpty ? nil : arguments.joined(separator: " ")
}

func nextKind() throws -> HelpKind {
    let word = try next("english or pinglish")
    guard let kind = HelpKind(rawValue: word) else { throw Failure(message: "Expected english or pinglish, not \(word).") }
    return kind
}

do {
    let command = arguments.isEmpty ? "help" : arguments.removeFirst()
    if ["help", "--help", "-h"].contains(command) {
        print(usage)
        exit(0)
    }
    let store = try ReaderStore()
    let desk = TranslationDesk(store: store, translator: ClaudeCodeTranslator(model: try option("--model")))
    let report = Report(store: store)

    func nextMessage() throws -> Message {
        let word = try next("message number")
        guard let id = Int64(word.trimmingPrefix("#")), let message = try store.message(id) else {
            throw Failure(message: "There's no saved message \(word).")
        }
        return message
    }

    func nextParagraph(of message: Message) throws -> Paragraph {
        let word = try next("paragraph number")
        guard let paragraph = message.paragraphs.first(where: { String($0.id) == word }) else {
            throw Failure(message: "Message \(message.id) has no paragraph \(word). They're numbered from 0.")
        }
        guard paragraph.hasPersian else { throw Failure(message: "Paragraph \(word) has no Persian in it.") }
        return paragraph
    }

    switch command {
    case "open":
        guard let place = try store.openPlace(), let message = try store.message(place.messageID) else {
            throw Failure(message: "No message has been used in the app yet.")
        }
        try report.show(message, lastUsed: place.paragraph)
    case "show":
        try report.show(nextMessage())
    case "recent":
        let count = Int(try option("--count") ?? "") ?? 20
        try report.recent(chat: rest(), count: count)
    case "search":
        try report.list(store.search(rest() ?? next("text to look for"), limit: 30))

    case "translate":
        let message = try nextMessage()
        let kind = try nextKind()
        let wanted = arguments.isEmpty ? message.paragraphs.filter(\.hasPersian) : [try nextParagraph(of: message)]
        let missing = try wanted.filter { try store.currentTranslation(of: $0, in: message, kind: kind) == nil }
        if !missing.isEmpty { try await desk.translate(missing, of: message, into: kind) }
        try report.show(message)
    case "retry":
        let message = try nextMessage()
        let kind = try nextKind()
        let paragraph = try nextParagraph(of: message)
        guard let current = try store.currentTranslation(of: paragraph, in: message, kind: kind) else {
            throw Failure(message: "This paragraph has no \(kind.rawValue) yet. Use `farsi translate` first.")
        }
        try await desk.retry(current, of: paragraph, in: message, readerNote: rest())
        try report.show(message)
    case "fix":
        let message = try nextMessage()
        let kind = try nextKind()
        let why = try option("--why")
        let paragraph = try nextParagraph(of: message)
        let text = try rest() ?? next("the corrected text")
        guard let why else { throw Failure(message: "Say what was wrong with --why, so the reader can learn from it.") }
        try fix(paragraph, of: message, kind: kind, text: text, why: why, in: store)
        try report.show(message)
    case "use":
        let message = try nextMessage()
        let kind = try nextKind()
        let paragraph = try nextParagraph(of: message)
        let word = try next("version number")
        let versions = try store.versions(of: paragraph, in: message, kind: kind)
        guard let number = Int(word), versions.indices.contains(number - 1) else {
            throw Failure(message: "There's no version \(word). There are \(versions.count).")
        }
        try store.use(versions[number - 1])
        try report.show(message)

    case "notes":
        try report.notes()
    case "remember":
        let word = try next("word")
        try store.remember(word: word, note: rest() ?? next("note"))
        try report.notes()
    case "forget":
        try store.forget(word: rest() ?? next("word"))
        try report.notes()

    case "chats":
        try report.chats()
    case "follow":
        let comments = flag("--comments")
        let link = ChatLink(text: try next("link or @name"), wantsComments: comments)
        guard link.target != nil else { throw Failure(message: "That isn't a Telegram link or username.") }
        try store.requestChat(link)
        print("The app will look for it when it's next open and signed in. Check with `farsi chats`.")

    case "check":
        try await report.check(desk)
    default:
        throw Failure(message: "There's no command called \(command). Run `farsi help` for the list.")
    }
} catch {
    let message = (error as? Failure)?.message ?? error.localizedDescription
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

/// Saves a correction to one paragraph as a new version.
func fix(
    _ paragraph: Paragraph, of message: Message, kind: HelpKind, text: String, why: String, in store: ReaderStore
) throws {
    var help = ParagraphHelp(id: paragraph.id, text: text)
    if kind == .pinglish {
        let readings = text.split(separator: " ").map { word in
            word.count > 1 && word.hasSuffix("?")
                ? Reading(text: String(word.dropLast()), isUnsure: true) : Reading(text: String(word))
        }
        guard readings.count == paragraph.words.count else {
            let words = paragraph.words.joined(separator: " | ")
            throw Failure(message: "That's \(readings.count) readings for \(paragraph.words.count) words: \(words)")
        }
        help = paragraph.pinglish(readings)
    }
    try store.addTranslation(
        for: paragraph, in: message, kind: kind, text: help.text, readings: help.readings, maker: .chat, explanation: why)
}
