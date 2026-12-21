/// Pure, Sendable text buffer backing the `Editor` component.
/// Encapsulates cursor state and text mutations so UI/render logic can stay
/// in `Editor` while logic is exhaustively testable.
public struct EditorBuffer: Sendable {
    public internal(set) var lines: [String]
    public internal(set) var cursorLine: Int
    public internal(set) var cursorCol: Int

    public init() {
        self.lines = [""]
        self.cursorLine = 0
        self.cursorCol = 0
    }

    // MARK: - Accessors

    public var text: String {
        self.lines.joined(separator: "\n")
    }

    public mutating func setText(_ text: String) {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        self.lines = normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if self.lines.isEmpty { self.lines = [""] }
        self.cursorLine = self.lines.count - 1
        self.cursorCol = self.lines[self.cursorLine].count
    }

    // MARK: - Mutations

    public mutating func insertCharacter(_ character: String) {
        var line = self.lines[self.cursorLine]
        let index = line.index(line.startIndex, offsetBy: self.cursorCol)
        self.cursorCol = line.insertText(character, at: index)
        self.lines[self.cursorLine] = line
    }

    public mutating func insertNewLine() {
        let line = self.lines[self.cursorLine]
        let index = line.index(line.startIndex, offsetBy: self.cursorCol)
        let before = String(line[..<index])
        let after = String(line[index...])
        self.lines[self.cursorLine] = before
        self.lines.insert(after, at: self.cursorLine + 1)
        self.cursorLine += 1
        self.cursorCol = 0
    }

    public mutating func backspace() {
        if self.cursorCol > 0 {
            var line = self.lines[self.cursorLine]
            let index = line.index(line.startIndex, offsetBy: self.cursorCol - 1)
            line.remove(at: index)
            self.lines[self.cursorLine] = line
            self.cursorCol -= 1
        } else if self.cursorLine > 0 {
            let current = self.lines.remove(at: self.cursorLine)
            self.cursorLine -= 1
            self.cursorCol = self.lines[self.cursorLine].count
            self.lines[self.cursorLine] += current
        }
    }

    public mutating func deleteForward() {
        var line = self.lines[self.cursorLine]
        guard self.cursorCol < line.count else {
            if self.cursorLine < self.lines.count - 1 {
                line += self.lines.remove(at: self.cursorLine + 1)
                self.lines[self.cursorLine] = line
            }
            return
        }
        let index = line.index(line.startIndex, offsetBy: self.cursorCol)
        line.remove(at: index)
        self.lines[self.cursorLine] = line
    }

    public mutating func deleteWordForward(isBoundary: (Character) -> Bool) {
        var line = self.lines[self.cursorLine]
        guard self.cursorCol < line.count else {
            self.deleteForward()
            return
        }
        let deleteTo = WordNavigation.destination(
            in: line, from: self.cursorCol, direction: .forward, isBoundary: isBoundary)
        let start = line.index(line.startIndex, offsetBy: self.cursorCol)
        let end = line.index(line.startIndex, offsetBy: deleteTo)
        line.removeSubrange(start..<end)
        self.lines[self.cursorLine] = line
    }

    public mutating func deleteToStartOfLine() {
        let line = self.lines[self.cursorLine]
        let index = line.index(line.startIndex, offsetBy: self.cursorCol)
        self.lines[self.cursorLine] = String(line[index...])
        self.cursorCol = 0
    }

    public mutating func deleteToEndOfLine() {
        let line = self.lines[self.cursorLine]
        let index = line.index(line.startIndex, offsetBy: self.cursorCol)
        self.lines[self.cursorLine] = String(line[..<index])
    }

    public mutating func moveToLineStart() {
        self.cursorCol = 0
    }

    public mutating func moveToLineEnd() {
        self.cursorCol = self.lines[self.cursorLine].count
    }

    public mutating func deleteWordBackwards(isBoundary: (Character) -> Bool) {
        var line = self.lines[self.cursorLine]
        guard !line.isEmpty, self.cursorCol > 0 else {
            self.backspace()
            return
        }

        let oldCursorCol = self.cursorCol
        let deleteFrom = WordNavigation.destination(
            in: line, from: oldCursorCol, direction: .backward, isBoundary: isBoundary)
        let start = line.index(line.startIndex, offsetBy: deleteFrom)
        let end = line.index(line.startIndex, offsetBy: oldCursorCol)
        line.removeSubrange(start..<end)
        self.lines[self.cursorLine] = line
        self.cursorCol = deleteFrom
    }

    public mutating func moveCursor(lineDelta: Int, columnDelta: Int) {
        let newLine = min(max(cursorLine + lineDelta, 0), self.lines.count - 1)
        let targetLine = self.lines[newLine]
        let newCol = min(max(cursorCol + columnDelta, 0), targetLine.count)
        self.cursorLine = newLine
        self.cursorCol = newCol
    }

    public mutating func moveByWord(_ direction: Int, isBoundary: (Character) -> Bool) {
        guard direction != 0 else { return }

        if direction < 0, self.cursorCol == 0 {
            if self.cursorLine > 0 {
                self.cursorLine -= 1
                self.cursorCol = self.lines[self.cursorLine].count
            }
            return
        }

        let currentLine = self.lines[self.cursorLine]

        if direction > 0, self.cursorCol >= currentLine.count {
            if self.cursorLine < self.lines.count - 1 {
                self.cursorLine += 1
                self.cursorCol = 0
            }
            return
        }

        let navigationDirection: WordNavigationDirection = direction > 0 ? .forward : .backward
        self.cursorCol = WordNavigation.destination(
            in: currentLine,
            from: self.cursorCol,
            direction: navigationDirection,
            isBoundary: isBoundary)
    }
}

extension String {
    /// Swift can merge the inserted scalars with the graphemes on either side.
    mutating func insertText(_ text: String, at index: Index) -> Int {
        let endOffset = self.utf8.distance(from: self.startIndex, to: index) + text.utf8.count
        self.insert(contentsOf: text, at: index)
        let end = self.utf8.index(self.startIndex, offsetBy: endOffset)
        return self[..<end].count
    }
}
