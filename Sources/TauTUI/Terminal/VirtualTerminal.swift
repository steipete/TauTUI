import Foundation

/// Lightweight terminal implementation for unit tests. It does not attempt to
/// emulate cursor movement; instead it records every write so tests can inspect
/// ANSI sequences and payloads emitted by the renderer.
public final class VirtualTerminal: Terminal {
    public private(set) var columns: Int
    public private(set) var rows: Int
    public private(set) var outputLog: [String] = []

    private var scrollback: [String] = []
    private var pendingLine: String = ""
    private let scrollbackLimit = 4000

    private var inputHandler: ((TerminalInput) -> Void)?
    private var resizeHandler: (() -> Void)?
    private var isRunning = false

    public init(columns: Int = 80, rows: Int = 24) {
        self.columns = max(1, columns)
        self.rows = max(1, rows)
    }

    public func start(
        onInput: @escaping (TerminalInput) -> Void,
        onResize: @escaping () -> Void) throws
    {
        guard !self.isRunning else { throw TerminalError.alreadyRunning }
        self.isRunning = true
        self.inputHandler = onInput
        self.resizeHandler = onResize
    }

    public func stop() {
        self.isRunning = false
        self.inputHandler = nil
        self.resizeHandler = nil
    }

    public func write(_ data: String) {
        self.outputLog.append(data)
        self.captureOutput(data)
    }

    public func moveBy(lines: Int) {
        guard lines != 0 else { return }
        let sequence = lines > 0 ? ANSI.cursorDown(lines) : ANSI.cursorUp(-lines)
        self.outputLog.append(sequence)
    }

    public func hideCursor() {
        self.outputLog.append("\u{001B}[?25l")
    }

    public func showCursor() {
        self.outputLog.append("\u{001B}[?25h")
    }

    public func clearLine() {
        self.outputLog.append(ANSI.clearLine)
    }

    public func clearFromCursor() {
        self.outputLog.append(ANSI.clearToScreenEnd)
    }

    public func clearScreen() {
        self.outputLog.append(ANSI.clearScreen)
    }

    public func flush() {}

    public func flushAndGetViewport() -> [String] {
        self.flush()
        return self.getViewport()
    }

    public func getViewport() -> [String] {
        let tail = self.getScrollBuffer().suffix(self.rows)
        let paddingNeeded = max(0, self.rows - tail.count)
        return Array(repeating: "", count: paddingNeeded) + tail
    }

    public func getScrollBuffer() -> [String] {
        var lines = self.scrollback
        if !self.pendingLine.isEmpty {
            lines.append(self.pendingLine)
        }
        return lines
    }

    public func clear() {
        self.scrollback.removeAll()
        self.pendingLine.removeAll(keepingCapacity: false)
    }

    public func reset() {
        self.clear()
        self.outputLog.removeAll(keepingCapacity: false)
    }

    public func getCursorPosition() -> (x: Int, y: Int) {
        let column = min(self.columns - 1, VisibleWidth.measure(self.pendingLine))
        let totalLines = self.scrollback.count + (self.pendingLine.isEmpty ? 0 : 1)
        return (column, min(self.rows - 1, max(totalLines - 1, 0)))
    }

    /// Simulate user input for tests.
    public func sendInput(_ input: TerminalInput) {
        self.inputHandler?(input)
    }

    /// Change the viewport size and trigger resize callback.
    public func resize(columns: Int, rows: Int) {
        self.columns = max(1, columns)
        self.rows = max(1, rows)
        self.resizeHandler?()
    }

    /// Current rendered lines including pending line (scrollback wide).
    public func snapshotLines() -> [String] {
        self.getScrollBuffer()
    }

    private func captureOutput(_ data: String) {
        var normalized = data
        if normalized.contains(ANSI.clearScrollbackAndScreen) {
            self.clear()
            normalized = normalized.replacingOccurrences(of: ANSI.clearScrollbackAndScreen, with: "")
        }
        if normalized.contains(ANSI.clearScreen) {
            self.clear()
            normalized = normalized.replacingOccurrences(of: ANSI.clearScreen, with: "")
        }
        normalized = normalized
            .replacingOccurrences(of: ANSI.syncStart, with: "")
            .replacingOccurrences(of: ANSI.syncEnd, with: "")

        normalized = self.stripNonSGRControlSequences(from: Ansi.stripOscAndKitty(from: normalized))

        let withoutCarriage = normalized
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        for char in withoutCarriage {
            if char == "\n" {
                self.flushPendingLine()
            } else {
                self.pendingLine.append(char)
            }
        }
    }

    private func stripNonSGRControlSequences(from text: String) -> String {
        guard text.contains("\u{001B}") else { return text }

        var result = ""
        result.reserveCapacity(text.count)

        var index = text.startIndex
        while index < text.endIndex {
            if text[index] == "\u{001B}" {
                let next = text.index(after: index)
                guard next < text.endIndex else { break }
                let introducer = text[next]

                // CSI sequences: keep SGR (m), drop others (cursor moves, clears, etc).
                if introducer == "[" {
                    var current = text.index(after: next)
                    while current < text.endIndex {
                        if let scalar = text[current].asciiValue, (0x40...0x7E).contains(scalar) {
                            let final = text[current]
                            let end = text.index(after: current)
                            if final == "m" {
                                result.append(contentsOf: text[index..<end])
                            }
                            index = end
                            break
                        }
                        current = text.index(after: current)
                    }
                    if current >= text.endIndex { break }
                    continue
                }

                // Any other escape: drop "ESC X" (single-character)
                index = text.index(after: next)
                continue
            }

            result.append(text[index])
            index = text.index(after: index)
        }

        return result
    }

    private func flushPendingLine() {
        self.scrollback.append(self.pendingLine)
        self.pendingLine.removeAll(keepingCapacity: false)
        if self.scrollback.count > self.scrollbackLimit {
            self.scrollback.removeFirst(self.scrollback.count - self.scrollbackLimit)
        }
    }
}
