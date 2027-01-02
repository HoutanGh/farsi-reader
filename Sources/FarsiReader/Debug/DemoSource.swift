#if DEBUG
import Foundation
import ReaderCore

/// Made-up messages, for trying the app without Telegram. Used when a debug build is launched with
/// FARSI_READER_DEMO set. Point FARSI_READER_HOME at an empty folder too.
struct DemoSource: MessageSource {
    static let isOn = ProcessInfo.processInfo.environment["FARSI_READER_DEMO"] != nil

    private static let group = Chat(id: 1, title: "گپ دوستانه", kind: .group)
    private static let channel = Chat(id: 2, title: "خبرهای نمونه", kind: .channel)

    static func ifAsked() throws -> DemoSource? {
        guard isOn else { return nil }
        let store = try ReaderStore()
        try store.follow(group)
        try store.follow(channel)
        return DemoSource()
    }

    func messages(in chat: Chat, before number: Int64?, count: Int) async throws -> MessagePage {
        try await Task.sleep(for: .milliseconds(400))
        let all = chat.id == Self.group.id ? Self.groupMessages : Self.channelMessages
        let page = all.filter { $0.number < number ?? .max }.suffix(count)
        return MessagePage(
            messages: Array(page), lowestNumber: page.first?.number, reachesStart: page.first?.number == all.first?.number)
    }

    func newerMessages(in chat: Chat, after number: Int64, count: Int) async throws -> NewerPage {
        try await Task.sleep(for: .milliseconds(400))
        let all = chat.id == Self.group.id ? Self.groupMessages : Self.channelMessages
        let page = all.filter { $0.number > number }.prefix(count)
        return NewerPage(
            messages: Array(page), highestNumber: page.last?.number,
            reachesNewest: page.last.map { $0.number == all.last?.number } ?? true)
    }

    private static let start = Date(timeIntervalSince1970: 1_798_000_000)

    private static let groupMessages: [IncomingMessage] = {
        let people = ["Sara", "کامران", "نگار", "Ali R", "ربات نمونه"]
        let lines: [(Int, String)] = [
            (0, "سلام بچه‌ها، کسی خونه‌ست؟"), (1, "آره من تازه رسیدم، چه خبر؟"), (1, "خیلی خستم"),
            (2, "دیشب بازی رو دیدین؟\nباورم نمیشه مارو بردن"), (3, "نه بابا خواب بودم 😂"),
            (4, "برای دیدن راهنما بنویسید /help"), (0, "فردا ساعت ۸ قرارمون سر جاشه؟"), (3, "رو چی ریپ زدی؟"),
            (2, "من شاید یکم دیر برسم، شما شروع کنین تا من بیام. ترافیک اون سمت شهر همیشه وحشتناکه"), (1, "ok"),
        ]
        return (1...300).map { number in
            let (person, text) = lines[number % lines.count]
            return IncomingMessage(
                chatID: group.id, number: Int64(number), date: start + Double(number) * 900,
                authorID: Int64(person + 1), authorName: people[person], isBot: person == 4,
                replyTo: number % 10 == 3 ? Int64(number - 2) : nil, text: text,
                attachment: number % 17 == 0 ? "Photo" : nil)
        }
    }()

    private static let channelMessages: [IncomingMessage] = (1...60).map { number in
        IncomingMessage(
            chatID: channel.id, number: Int64(number), date: start + Double(number) * 70_000,
            text: """
                کتابخانهٔ مرکزی شهر پس از دو سال بازسازی، صبح امروز درهای خود را به روی مردم گشود.

                به گفتهٔ مدیر کتابخانه، بیش از چهل هزار جلد کتاب تازه به این مجموعه افزوده شده و سالن مطالعهٔ کودکان نیز دو برابر شده است. او از شهروندان خواست تا کتاب‌های قدیمی خود را به این مرکز اهدا کنند.

                ورود برای همه آزاد است. ساعت کار: ۸ تا ۲۰
                """)
    }
}
#endif
