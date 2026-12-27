import Foundation

public enum PersianText {
    /// Whether there's any Persian to read, rather than only English, links or emoji.
    public static func hasPersian(_ text: some StringProtocol) -> Bool {
        text.unicodeScalars.contains(where: isPersianLetter)
    }

    /// The Persian words and numbers in `text`, in order. Links and @names are left out.
    public static func words(in text: String) -> [Range<String.Index>] {
        text.split(whereSeparator: \.isWhitespace)
            .filter { !isAddress($0) }
            .flatMap(words(inChunk:))
    }

    private static func words(inChunk chunk: Substring) -> [Range<String.Index>] {
        let scalars = chunk.unicodeScalars
        return scalars.split { !isPartOfWord($0) }.compactMap { run in
            // Half-spaces belong inside a word, never at its edges.
            var word = run
            while let first = word.first, isJoiner(first) { word.removeFirst() }
            while let last = word.last, isJoiner(last) { word.removeLast() }
            // English words need no help, but Persian endings on them do.
            let isPersian = word.contains(where: isPersianLetter)
            let isNumber = !word.isEmpty && word.allSatisfy(isDigit)
            return isPersian || isNumber ? word.startIndex..<word.endIndex : nil
        }
    }

    private static func isAddress(_ chunk: Substring) -> Bool {
        chunk.contains("://") || ["@", "www.", "t.me/"].contains { chunk.hasPrefix($0) }
    }

    private static func isPartOfWord(_ scalar: Unicode.Scalar) -> Bool {
        isPersianLetter(scalar) || isDigit(scalar) || isJoiner(scalar) || isVowelMark(scalar) || scalar == "_"
            || (scalar.isASCII && scalar.properties.isAlphabetic)
    }

    /// The stretches of `text` in Persian script, with the spaces inside them, so that they can be
    /// given their own font.
    public static func persianRuns(in text: String) -> [Range<String.Index>] {
        text.unicodeScalars.split { !isInPersianScript($0) && $0 != " " && !isJoiner($0) }.compactMap { run in
            guard let first = run.firstIndex(where: isInPersianScript), let last = run.lastIndex(where: isInPersianScript)
            else { return nil }
            return first..<run.index(after: last)
        }
    }

    /// Letters, digits, vowel marks and punctuation.
    private static func isInPersianScript(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x0600...0x06FF, 0x0750...0x077F, 0xFB50...0xFDFF, 0xFE70...0xFEFC: true
        default: false
        }
    }

    /// The same word however it was typed: Arabic or Persian letters, with or without half-spaces.
    public static func normalised(_ word: some StringProtocol) -> String {
        var result = String.UnicodeScalarView()
        for scalar in word.unicodeScalars {
            switch scalar {
            case "ي", "ى": result.append("ی")
            case "ك": result.append("ک")
            case "أ", "إ", "ٱ": result.append("ا")
            case "ة", "ۀ": result.append("ه")
            case _ where isJoiner(scalar) || isVowelMark(scalar): continue
            default: result.append(scalar)
            }
        }
        return String(result).lowercased()
    }

    /// A stretch of Pinglish: one word's reading, or what stands between two words.
    public struct Piece: Hashable, Sendable {
        public var text: String
        public var isUnsure = false
    }

    /// Puts `readings` where the Persian words were, keeping everything between them.
    public static func pieces(of text: String, with readings: [Reading]) -> [Piece] {
        var result: [Piece] = []
        var position = text.startIndex
        for (range, reading) in zip(words(in: text), readings) {
            result.append(Piece(text: latinPunctuation(text[position..<range.lowerBound])))
            result.append(Piece(text: reading.text, isUnsure: reading.isUnsure))
            position = range.upperBound
        }
        result.append(Piece(text: latinPunctuation(text[position...])))
        return result.filter { !$0.text.isEmpty }
    }

    private static func latinPunctuation(_ text: Substring) -> String {
        var result = ""
        for character in text {
            switch character {
            case "،": result += ","
            case "؛": result += ";"
            case "؟": result += "?"
            case "«": result += "“"
            case "»": result += "”"
            case "ـ", "\u{200c}", "\u{200d}", "\u{200e}", "\u{200f}": continue
            default: result.append(character)
            }
        }
        return result
    }

    private static func isPersianLetter(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x0620...0x063F, 0x0641...0x064A, 0x066E...0x066F, 0x0671...0x06D3, 0x06D5, 0x06EE...0x06EF,
            0x06FA...0x06FF, 0x0750...0x077F, 0xFB50...0xFDFB, 0xFE70...0xFEFC:
            true
        default: false
        }
    }

    private static func isDigit(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x30...0x39, 0x0660...0x0669, 0x06F0...0x06F9: true
        default: false
        }
    }

    /// Half-spaces, and the stretching line people type for effect.
    private static func isJoiner(_ scalar: Unicode.Scalar) -> Bool {
        scalar == "\u{200c}" || scalar == "\u{200d}" || scalar == "ـ"
    }

    private static func isVowelMark(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x064B...0x065F, 0x0670: true
        default: false
        }
    }
}
