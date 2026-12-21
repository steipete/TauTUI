import Foundation

struct EditorLayoutLine {
    let text: String
    let cursorPos: Int?
}

struct EditorVisualLine {
    let logicalLine: Int
    let startCol: Int
    let length: Int
}

enum EditorLayoutEngine {
    static func renderContent(lines: [String], cursorLine: Int, cursorCol: Int, width: Int) -> [String] {
        let layout = self.layoutText(lines: lines, cursorLine: cursorLine, cursorCol: cursorCol, contentWidth: width)
        return layout.map { self.renderLayoutLine($0, width: width) }
    }

    static func layoutText(
        lines: [String],
        cursorLine: Int,
        cursorCol: Int,
        contentWidth: Int) -> [EditorLayoutLine]
    {
        guard contentWidth > 0 else { return [] }

        if lines.isEmpty || (lines.count == 1 && lines[0].isEmpty) {
            return [
                EditorLayoutLine(text: "", cursorPos: 0),
            ]
        }

        var layoutLines: [EditorLayoutLine] = []
        for logicalLineIndex in 0..<lines.count {
            let line = lines[logicalLineIndex]
            let isCurrentLine = logicalLineIndex == cursorLine

            let chunks = self.chunkLogicalLine(line, width: contentWidth)
            for (chunkIndex, chunk) in chunks.enumerated() {
                let isLastChunk = chunkIndex == chunks.count - 1
                let hasCursorInChunk = isCurrentLine
                    && cursorCol >= chunk.startCol
                    && (isLastChunk ? cursorCol <= chunk.endCol : cursorCol < chunk.endCol)

                layoutLines.append(EditorLayoutLine(
                    text: chunk.text,
                    cursorPos: hasCursorInChunk ? cursorCol - chunk.startCol : nil))
            }
        }
        return layoutLines
    }

    static func buildVisualLineMap(lines: [String], width: Int) -> [EditorVisualLine] {
        guard width > 0 else { return [] }
        var visualLines: [EditorVisualLine] = []

        for logicalLineIndex in 0..<lines.count {
            let line = lines[logicalLineIndex]
            let chunks = self.chunkLogicalLine(line, width: width)
            for chunk in chunks {
                visualLines.append(.init(
                    logicalLine: logicalLineIndex,
                    startCol: chunk.startCol,
                    length: max(0, chunk.endCol - chunk.startCol)))
            }
        }

        return visualLines
    }

    static func findCurrentVisualLine(visualLines: [EditorVisualLine], cursorLine: Int, cursorCol: Int) -> Int {
        guard !visualLines.isEmpty else { return 0 }
        for i in 0..<visualLines.count {
            let vl = visualLines[i]
            guard vl.logicalLine == cursorLine else { continue }

            let colInSegment = cursorCol - vl.startCol
            let isLastSegmentOfLine = (i == visualLines.count - 1) || (visualLines[i + 1].logicalLine != vl.logicalLine)

            if colInSegment >= 0, colInSegment < vl.length || (isLastSegmentOfLine && colInSegment <= vl.length) {
                return i
            }
        }
        return visualLines.count - 1
    }

    static func isOnFirstVisualLine(lines: [String], width: Int, cursorLine: Int, cursorCol: Int) -> Bool {
        let visualLines = self.buildVisualLineMap(lines: lines, width: width)
        let current = self.findCurrentVisualLine(visualLines: visualLines, cursorLine: cursorLine, cursorCol: cursorCol)
        return current == 0
    }

    static func isOnLastVisualLine(lines: [String], width: Int, cursorLine: Int, cursorCol: Int) -> Bool {
        let visualLines = self.buildVisualLineMap(lines: lines, width: width)
        let current = self.findCurrentVisualLine(visualLines: visualLines, cursorLine: cursorLine, cursorCol: cursorCol)
        return current == max(visualLines.count - 1, 0)
    }

    static func moveCursorVertically(
        lines: [String],
        width: Int,
        cursorLine: Int,
        cursorCol: Int,
        deltaLine: Int) -> (line: Int, col: Int)
    {
        guard deltaLine != 0 else { return (cursorLine, cursorCol) }

        let visualLines = self.buildVisualLineMap(lines: lines, width: width)
        if visualLines.isEmpty { return (cursorLine, cursorCol) }

        let currentVisualLine = self.findCurrentVisualLine(
            visualLines: visualLines,
            cursorLine: cursorLine,
            cursorCol: cursorCol)
        let currentVL = visualLines[currentVisualLine]
        let visualCol = cursorCol - currentVL.startCol

        let targetVisualLine = currentVisualLine + deltaLine
        guard targetVisualLine >= 0, targetVisualLine < visualLines.count else { return (cursorLine, cursorCol) }

        let targetVL = visualLines[targetVisualLine]
        let logicalLine = lines[targetVL.logicalLine]
        let targetCol = targetVL.startCol + min(max(visualCol, 0), targetVL.length)
        return (line: targetVL.logicalLine, col: min(targetCol, logicalLine.count))
    }

    static func moveCursorHorizontally(
        lines: [String],
        cursorLine: Int,
        cursorCol: Int,
        deltaCol: Int) -> (line: Int, col: Int)
    {
        guard deltaCol != 0 else { return (cursorLine, cursorCol) }
        guard !lines.isEmpty else { return (0, 0) }

        var line = cursorLine
        var col = cursorCol

        if deltaCol > 0 {
            let current = lines[line]
            if col < current.count {
                col += 1
            } else if line < lines.count - 1 {
                line += 1
                col = 0
            }
        } else if col > 0 {
            col -= 1
        } else if line > 0 {
            line -= 1
            col = lines[line].count
        }

        return (line: line, col: col)
    }

    // MARK: - Helpers

    private struct Chunk {
        let text: String
        let startCol: Int
        let endCol: Int
    }

    private static func chunkLogicalLine(_ line: String, width: Int) -> [Chunk] {
        guard width > 0 else { return [] }

        if VisibleWidth.measure(line) <= width {
            return [Chunk(text: line, startCol: 0, endCol: line.count)]
        }

        var chunks: [Chunk] = []
        var current = ""
        var currentWidth = 0
        var chunkStartCol = 0
        var currentIndex = 0

        for ch in line {
            let chWidth = VisibleWidth.measure(String(ch))
            if currentWidth + chWidth > width, !current.isEmpty {
                chunks.append(.init(text: current, startCol: chunkStartCol, endCol: currentIndex))
                current = String(ch)
                currentWidth = chWidth
                chunkStartCol = currentIndex
            } else {
                current.append(ch)
                currentWidth += chWidth
            }
            currentIndex += 1
        }

        if !current.isEmpty {
            chunks.append(.init(text: current, startCol: chunkStartCol, endCol: currentIndex))
        }

        return chunks
    }

    private static func renderLayoutLine(_ layoutLine: EditorLayoutLine, width: Int) -> String {
        var displayText = layoutLine.text
        if let cursorPos = layoutLine.cursorPos {
            let before = displayText.prefix(cursorPos)
            let after = displayText.dropFirst(cursorPos)
            if let first = after.first {
                displayText = String(before) + "\u{001B}[7m\(first)\u{001B}[0m" + after.dropFirst()
            } else if VisibleWidth.measure(displayText) < width {
                displayText += "\u{001B}[7m \u{001B}[0m"
            } else if let last = before.last {
                displayText = before.dropLast() + "\u{001B}[7m\(last)\u{001B}[0m"
            }
        }

        let visible = VisibleWidth.measure(displayText)
        if visible > width {
            // A single wide grapheme can exceed the whole viewport.
            return String(repeating: " ", count: width)
        }
        return displayText + String(repeating: " ", count: width - visible)
    }
}
