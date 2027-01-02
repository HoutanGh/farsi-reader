import Foundation
import TDLibKit

/// What went wrong, in words for the reader.
public enum TelegramProblem: LocalizedError {
    case notALink, notJoined, noComments, notAGroup, notSignedIn, offline
    case other(String)

    public var errorDescription: String? {
        switch self {
        case .notALink: "That doesn't look like a Telegram link or username."
        case .notJoined: "You need to join this chat in Telegram first."
        case .noComments: "This channel has no comments group."
        case .notAGroup: "That's a person or a bot. Only channels and groups can be added."
        case .notSignedIn: "Sign in to Telegram first."
        case .offline: "Telegram can't be reached."
        case .other(let message): message
        }
    }

    public init(_ error: any Swift.Error) {
        if let problem = error as? TelegramProblem {
            self = problem
            return
        }
        guard let error = error as? TDLibKit.Error else {
            self = .other(error.localizedDescription)
            return
        }
        if let wait = error.message.firstMatch(of: /retry after (\d+)/), let seconds = Int(wait.1) {
            let time = Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
            self = .other("Telegram asks you to wait \(time) before trying again.")
            return
        }
        self = switch error.message {
        case "PHONE_NUMBER_INVALID": .other("Telegram doesn't recognise that phone number. Start with + and the country code.")
        case "PHONE_NUMBER_BANNED": .other("Telegram has blocked this phone number.")
        case "PHONE_CODE_INVALID", "EMAIL_CODE_INVALID", "CODE_INVALID": .other("That code isn't right. Check it and try again.")
        case "PHONE_CODE_EXPIRED": .other("That code has expired. Ask for a new one.")
        case "PASSWORD_HASH_INVALID": .other("That password isn't right.")
        case "API_ID_INVALID", "Valid api_id must be provided. Can be obtained at https://my.telegram.org":
            .other("Telegram doesn't recognise that app ID. Check the ID and hash at my.telegram.org.")
        case "USERNAME_NOT_OCCUPIED", "USERNAME_INVALID", "Chat not found": .other("Telegram couldn't find that chat.")
        case "INVITE_HASH_EXPIRED", "INVITE_HASH_INVALID": .other("That invitation no longer works.")
        case "CHANNEL_PRIVATE": .other("This chat is private, and you're not in it.")
        default: .other("Telegram said: \(error.message)")
        }
    }
}
