import Foundation
import TDLibKit

/// Where signing in has got to.
public enum LoginStep: Hashable, Sendable {
    /// The app's own ID from my.telegram.org hasn't been entered yet.
    case appID
    case connecting
    case phoneNumber
    /// A code has been sent. `sentTo` says where to look for it.
    case code(sentTo: String)
    case emailCode(sentTo: String)
    case password(hint: String)
    case signedIn
    case signingOut
    /// Telegram wants something this app can't do.
    case stuck(String)

    init(_ state: AuthorizationState) {
        self = switch state {
        case .authorizationStateWaitTdlibParameters, .authorizationStateClosing, .authorizationStateClosed: .connecting
        case .authorizationStateWaitPhoneNumber: .phoneNumber
        case .authorizationStateWaitCode(let wait): .code(sentTo: Self.place(wait.codeInfo))
        case .authorizationStateWaitEmailCode(let wait): .emailCode(sentTo: wait.codeInfo.emailAddressPattern)
        case .authorizationStateWaitPassword(let wait): .password(hint: wait.passwordHint)
        case .authorizationStateReady: .signedIn
        case .authorizationStateLoggingOut: .signingOut
        case .authorizationStateWaitRegistration:
            .stuck("There's no Telegram account with this phone number. Create one in Telegram first.")
        case .authorizationStateWaitEmailAddress:
            .stuck("Telegram wants an email address for your account. Add one in Telegram's settings, then try again.")
        case .authorizationStateWaitPremiumPurchase:
            .stuck("Telegram won't send a code to this number unless you buy Telegram Premium.")
        case .authorizationStateWaitOtherDeviceConfirmation:
            .stuck("Telegram wants this confirmed on another device.")
        }
    }

    private static func place(_ info: AuthenticationCodeInfo) -> String {
        switch info.type {
        case .authenticationCodeTypeTelegramMessage: "a message in Telegram on your other devices"
        case .authenticationCodeTypeSms, .authenticationCodeTypeSmsWord, .authenticationCodeTypeSmsPhrase: "a text message"
        case .authenticationCodeTypeCall: "a phone call"
        case .authenticationCodeTypeMissedCall(let call):
            "a missed call; the code is the last \(call.length) digits of the number that rang"
        case .authenticationCodeTypeFragment: "your account at fragment.com"
        default: "your phone"
        }
    }
}
