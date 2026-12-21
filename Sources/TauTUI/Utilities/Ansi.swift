import Foundation

/// Simple helpers for stripping / normalizing ANSI escape sequences so layout
/// calculations can operate on visible characters.
enum Ansi {
    private static let escapeRegex: NSRegularExpression = {
        // Matches CSI sequences and single-character escapes.
        let pattern = "\u{001B}\\[[0-9;?]*[ -/]*[@-~]|\u{001B}[()][0-2AB]|\u{001B}."
        do {
            return try NSRegularExpression(pattern: pattern, options: [])
        } catch {
            preconditionFailure("Failed to compile ANSI regex: \(error)")
        }
    }()

    static func stripCodes(_ text: String) -> String {
        let cleaned = self.stripOscAndKitty(from: text)
        let range = NSRange(location: 0, length: cleaned.utf16.count)
        return self.escapeRegex.stringByReplacingMatches(in: cleaned, options: [], range: range, withTemplate: "")
    }

    static func normalizeTabs(_ text: String, spacesPerTab: Int) -> String {
        guard spacesPerTab > 0 else { return text }
        let replacement = String(repeating: " ", count: spacesPerTab)
        return text.replacingOccurrences(of: "\t", with: replacement)
    }

    static func stripOscAndKitty(from text: String) -> String {
        guard text.contains("\u{001B}") else { return text }

        var result = ""
        result.reserveCapacity(text.count)

        var index = text.startIndex
        while index < text.endIndex {
            if text[index] == "\u{001B}" {
                let marker = text.index(after: index)
                let tail = text[marker...]
                let isOSC = tail.first == "]"
                if isOSC || tail.hasPrefix("_G") {
                    // BEL only terminates OSC. Stop at the first valid terminator.
                    index = text.index(after: marker)
                    while index < text.endIndex {
                        let char = text[index]
                        index = text.index(after: index)
                        if isOSC, char == "\u{0007}" { break }
                        if char == "\u{001B}", index < text.endIndex, text[index] == "\\" {
                            index = text.index(after: index)
                            break
                        }
                    }
                    continue
                }
            }
            result.append(text[index])
            index = text.index(after: index)
        }
        return result
    }
}
