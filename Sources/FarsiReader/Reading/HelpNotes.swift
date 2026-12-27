import ReaderCore
import SwiftUI

/// Problems and corrections for the help that's open.
struct HelpNotes: View {
    let message: MessageModel

    var body: some View {
        ForEach(HelpKind.allCases.filter { message[$0].isShown }, id: \.self) { kind in
            if let problem = message[kind].problem {
                ProblemLabel(problem: problem) { Task { await message.fill(kind) } }
            }
            CorrectionLabel(kind: kind, message: message)
        }
    }
}
