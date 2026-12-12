import Testing
@testable import TauTUI

@Suite("Markdown component")
struct MarkdownTests {
    @Test
    func `nested blockquotes stay within the terminal width`() {
        let cases = [(width: 80, depth: 40), (width: 40, depth: 20), (width: 20, depth: 10)]
        for sample in cases {
            let source = String(repeating: "> ", count: sample.depth) + "x"
            let lines = MarkdownComponent(text: source).render(width: sample.width)
            #expect(TUI.firstRenderWidthViolation(in: lines, width: sample.width) == nil)
            #expect(lines.allSatisfy { VisibleWidth.measure($0) <= sample.width })
        }

        let shallow = MarkdownComponent(text: "> hello", padding: .init(horizontal: 0, vertical: 0))
        let plain = shallow.render(width: 40).map { Ansi.stripCodes($0) }
        #expect(plain.contains { $0.contains("│") && $0.contains("hello") })

        let narrow = MarkdownComponent(text: "> x", padding: .init(horizontal: 0, vertical: 0)).render(width: 2)
        let border = narrow.first { $0.contains("\u{001B}[90m") } ?? ""
        #expect(border.contains("\u{001B}[90m"))
        #expect(border.contains("│"))
        #expect(VisibleWidth.measure(border) <= 2)
        #expect(!border.contains("\u{001B}[90\u{001B}"))
    }

    @Test
    func `nested lists`() {
        let source = """
        - Item 1
          - Nested 1.1
          - Nested 1.2
        - Item 2
        """
        let component = MarkdownComponent(text: source, padding: .init(horizontal: 0, vertical: 0))
        let plain = component.render(width: 60).map { Ansi.stripCodes($0) }
        #expect(plain.contains(where: { $0.contains("- Item 1") }))
        #expect(plain.contains(where: { $0.contains("  - Nested 1.1") }))
        #expect(plain.contains(where: { $0.contains("  - Nested 1.2") }))
        #expect(plain.contains(where: { $0.contains("- Item 2") }))
    }

    @Test
    func `ordered list`() {
        let source = """
        1. First
           1. Nested first
           2. Nested second
        2. Second
        """
        let component = MarkdownComponent(text: source, padding: .init(horizontal: 0, vertical: 0))
        let plain = component.render(width: 60).map { Ansi.stripCodes($0) }
        #expect(plain.contains(where: { $0.contains("1. First") }))
        #expect(plain.contains(where: { $0.contains("2. Second") }))
    }

    @Test
    func tables() {
        let source = """
        | Name | Age |
        | --- | --- |
        | Alice | 30 |
        | Bob | 25 |
        """
        let component = MarkdownComponent(text: source, padding: .init(horizontal: 0, vertical: 0))
        let plain = component.render(width: 60).map { Ansi.stripCodes($0) }
        #expect(plain.contains(where: { $0.contains("Name") }))
        #expect(plain.contains(where: { $0.contains("Alice") }))
        #expect(plain.contains(where: { $0.contains("Bob") }))
    }

    @Test
    func `table alignment baseline`() {
        let source = """
        | Left | Center | Right |
        | :--- | :---: | ---: |
        | a | b | c |
        | longer | mid | 123 |
        """
        let component = MarkdownComponent(text: source, padding: .init(horizontal: 0, vertical: 0))
        let plain = component.render(width: 80).map { Ansi.stripCodes($0) }
        // Baseline snapshot of current spacing; update if we change alignment logic.
        #expect(plain.contains(where: { $0.contains("│ Left   │ Center │ Right │") }))
        #expect(plain.contains(where: { $0.contains("│ a      │   b    │     c │") }))
        #expect(plain.contains(where: { $0.contains("│ longer │  mid   │   123 │") }))
    }

    @Test
    func `combined features`() {
        let source = """
        # Test Document

        - Item 1
          - Nested item
        - Item 2

        | Col1 | Col2 |
        | --- | --- |
        | A | B |
        """
        let component = MarkdownComponent(text: source, padding: .init(horizontal: 0, vertical: 0))
        let plain = component.render(width: 60).map { Ansi.stripCodes($0) }
        #expect(plain.contains(where: { $0.contains("Test Document") }))
        #expect(plain.contains(where: { $0.contains("- Item 1") }))
        #expect(plain.contains(where: { $0.contains("Col1") }))
        #expect(plain.contains(where: { $0.contains("│") }))
    }

    @Test
    func `foreground color is applied`() {
        let component = MarkdownComponent(
            text: "colored",
            padding: .init(horizontal: 0, vertical: 0),
            theme: .default,
            defaultTextStyle: .init(color: AnsiStyling.rgb(10, 20, 30)))
        let rendered = component.render(width: 20)
        #expect(rendered.contains(where: { $0.contains("\u{001B}[38;2;10;20;30m") }))
    }

    @Test
    func `wraps long unbroken tokens inside table cells`() {
        let url = "https://example.com/this/is/a/very/long/url/that/should/wrap"
        let source = """
        | Value |
        | --- |
        | prefix \(url) |
        """
        let width = 30
        let component = MarkdownComponent(text: source, padding: .init(horizontal: 0, vertical: 0))
        let lines = component.render(width: width)
        let plain = lines.map { Ansi.stripCodes($0).trimmingCharacters(in: .whitespaces) }

        for line in plain {
            #expect(VisibleWidth.measure(line) <= width)
        }

        let tableLines = plain.filter { $0.hasPrefix("│") }
        for line in tableLines {
            let borderCount = line.count(where: { $0 == "│" })
            #expect(borderCount == 2)
        }

        let extracted = plain.joined().replacingOccurrences(of: "│", with: "")
            .replacingOccurrences(of: "─", with: "")
            .replacingOccurrences(of: " ", with: "")
        #expect(extracted.contains("prefix"))
        #expect(extracted.contains(url))
    }

    @Test
    func `wraps styled inline code inside table cells`() {
        let source = """
        | Code |
        | --- |
        | `averyveryveryverylongidentifier` |
        """
        let width = 20
        let component = MarkdownComponent(text: source, padding: .init(horizontal: 0, vertical: 0))
        let lines = component.render(width: width)
        #expect(lines.joined(separator: "\n").contains("\u{001B}[33m"))

        let plain = lines.map { Ansi.stripCodes($0).trimmingCharacters(in: .whitespaces) }
        for line in plain {
            #expect(VisibleWidth.measure(line) <= width)
        }
    }

    @Test
    func `shrunk table columns stay inside the terminal width`() {
        let huge = String(repeating: "H", count: 1000)
        let source = """
        | A | B | C | D |
        | --- | --- | --- | --- |
        | 1 | 2 | 3 | \(huge) |
        """
        let width = 80
        let component = MarkdownComponent(text: source, padding: .init(horizontal: 1, vertical: 0))
        let plain = component.render(width: width).map { Ansi.stripCodes($0) }
        #expect(!plain.isEmpty)
        for line in plain {
            #expect(VisibleWidth.measure(line) <= width)
        }
    }

    @Test
    func `extremely narrow table does not crash`() {
        let source = """
        | A | B | C |
        | --- | --- | --- |
        | 1 | 2 | 3 |
        """
        let width = 15
        let component = MarkdownComponent(text: source, padding: .init(horizontal: 0, vertical: 0))
        let plain = component.render(width: width).map { Ansi.stripCodes($0).trimmingCharacters(in: .whitespaces) }
        #expect(!plain.isEmpty)
        for line in plain {
            #expect(VisibleWidth.measure(line) <= width)
        }
    }
}

extension MarkdownTests {
    @Test
    func `narrow quotes preserve their text`() {
        for width in [1, 2, 3, 20] {
            let source = String(repeating: "> ", count: 10) + "x"
            let lines = MarkdownComponent(text: source, padding: .init(horizontal: 0, vertical: 0))
                .render(width: width).map { Ansi.stripCodes($0) }
            #expect(lines.contains { $0.contains("x") })
            #expect(lines.allSatisfy { VisibleWidth.measure($0) <= width })
        }
    }
}
