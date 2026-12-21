/// Keep at least one content column when a resize leaves less room than the padding.
struct PaddedLines {
    let width: Int
    let horizontal: Int
    let vertical: Int

    init(width: Int, horizontal: Int, vertical: Int) {
        self.width = max(0, width)
        self.horizontal = min(max(0, horizontal), max(0, self.width - 1))
        self.vertical = max(0, vertical)
    }

    var contentWidth: Int {
        max(1, self.width - self.horizontal - self.horizontal)
    }

    func render(_ lines: [String], style: (String) -> String) -> [String] {
        let left = String(repeating: " ", count: self.horizontal)
        let blank = String(repeating: " ", count: self.width)
        let available = self.width - self.horizontal
        var result: [String] = []
        for _ in 0..<self.vertical {
            result.append(style(blank))
        }
        for line in lines {
            let visible = VisibleWidth.measure(line)
            if visible > available {
                let clipped = TruncatedText.truncate(line, toWidth: available, ellipsis: "")
                let remaining = max(0, available - VisibleWidth.measure(clipped))
                result.append(style(left + clipped + String(repeating: " ", count: remaining)))
            } else {
                result.append(style(left + line + String(repeating: " ", count: available - visible)))
            }
        }
        for _ in 0..<self.vertical {
            result.append(style(blank))
        }
        return result
    }
}
