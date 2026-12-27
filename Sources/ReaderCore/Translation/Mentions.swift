import Foundation

/// Hides @usernames from the translator and puts them back in its answer.
struct Mentions {
    private var names: [String] = []

    mutating func hide(in text: String) -> String {
        text.replacing(/@([A-Za-z0-9_]{3,32})/) { match in
            let name = String(match.1)
            let position = names.firstIndex(of: name) ?? names.endIndex
            if position == names.endIndex { names.append(name) }
            return "@user\(position + 1)"
        }
    }

    func restore(in text: String) -> String {
        text.replacing(/@user(\d+)/) { match in
            guard let number = Int(match.1), names.indices.contains(number - 1) else { return String(match.0) }
            return "@\(names[number - 1])"
        }
    }
}
