import Foundation

/// Single-line text that truncates with an ellipsis and pads to the viewport width.
public final class TruncatedText: Component {
    public var text: String
    public var paddingX: Int
    public var paddingY: Int
    public var background: AnsiStyling.Background?

    public init(text: String, paddingX: Int = 1, paddingY: Int = 0, background: AnsiStyling.Background? = nil) {
        self.text = text
        self.paddingX = max(0, paddingX)
        self.paddingY = max(0, paddingY)
        self.background = background
    }

    public func render(width: Int) -> [String] {
        guard width > 0 else { return [] }

        let layout = PaddedLines(width: width, horizontal: self.paddingX, vertical: self.paddingY)
        let line = Self.truncateLine(self.text, width: layout.contentWidth, ellipsis: "...", resetShortMarker: true)
        return layout.render([line]) { self.background?.apply($0) ?? $0 }
    }

    public static func truncate(_ text: String, toWidth maxWidth: Int, ellipsis: String = "...") -> String {
        self.truncateLine(text, width: maxWidth, ellipsis: ellipsis, resetShortMarker: false)
    }

    private static func truncateLine(_ text: String, width: Int, ellipsis: String, resetShortMarker: Bool) -> String {
        guard width > 0 else { return "" }
        let firstLine = String(text.prefix { $0 != "\n" })
        guard VisibleWidth.measure(firstLine) > width else { return firstLine }
        let target = width - VisibleWidth.measure(ellipsis)
        if target <= 0 {
            return (resetShortMarker ? "\u{001B}[0m" : "") + String(ellipsis.prefix(width))
        }

        var currentWidth = 0
        var truncateAt = firstLine.startIndex
        var index = firstLine.startIndex

        while index < firstLine.endIndex {
            if let ansi = Self.extractAnsi(in: firstLine, from: index) {
                index = ansi.next
                truncateAt = index
                continue
            }

            let char = firstLine[index]
            let charWidth = VisibleWidth.measure(String(char))
            if currentWidth + charWidth > target {
                break
            }
            currentWidth += charWidth
            truncateAt = firstLine.index(after: index)
            index = truncateAt
        }

        let prefix = String(firstLine[..<truncateAt])
        return prefix + "\u{001B}[0m" + ellipsis
    }

    private static func extractAnsi(in text: String, from index: String.Index) -> (code: String, next: String.Index)? {
        if let csi = AnsiWrapping.extractAnsi(from: text, startingAt: index) {
            return csi
        }
        guard text[index] == "\u{001B}" else { return nil }
        let afterEscape = text.index(after: index)
        guard afterEscape < text.endIndex else { return nil }
        let introducer = text[afterEscape]
        if introducer == "[" {
            return nil
        }
        if introducer == "(" || introducer == ")" {
            let designator = text.index(after: afterEscape)
            guard designator < text.endIndex else { return nil }
            if "012AB".contains(text[designator]) {
                let next = text.index(after: designator)
                return (String(text[index..<next]), next)
            }
        }
        let next = text.index(after: afterEscape)
        return (String(text[index..<next]), next)
    }

    public func invalidate() {}

    @MainActor public func apply(theme: ThemePalette) {
        self.background = theme.truncatedBackground
    }
}
