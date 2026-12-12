import Testing
@testable import TauTUI

@Suite("SelectList")
struct SelectListTests {
    @Test
    func `moves selection and selects`() {
        let items = [
            SelectItem(value: "one", label: "One"),
            SelectItem(value: "two", label: "Two"),
            SelectItem(value: "three", label: "Three"),
        ]
        let list = SelectList(items: items, maxVisible: 2)
        var selected: SelectItem?
        list.onSelect = { selected = $0 }
        list.handle(input: .key(.arrowDown))
        list.handle(input: .key(.enter))
        #expect(selected?.value == "two")
    }

    @Test
    func `filters items`() {
        let items = [SelectItem(value: "apple", label: "Apple"), SelectItem(value: "banana", label: "Banana")]
        let list = SelectList(items: items)
        list.setFilter("ba")
        let rendered = list.render(width: 40)
        #expect(rendered.joined().contains("Banana"))
    }

    @Test
    func `long label stays within the terminal width`() {
        let label = String(repeating: "A", count: 200)
        let list = SelectList(items: [SelectItem(value: "a", label: label)], maxVisible: 1)
        let rendered = list.render(width: 80)
        for line in rendered {
            #expect(VisibleWidth.measure(Ansi.stripCodes(line)) <= 80)
        }
    }

    @Test
    func `selected label keeps its letters and sgr sequences`() {
        let label = String(repeating: "A", count: 200)
        let list = SelectList(items: [SelectItem(value: "a", label: label)], maxVisible: 1)

        let wide = list.render(width: 80)[0]
        #expect(Ansi.stripCodes(wide).filter { $0 == "A" }.count == 75)
        #expect(wide.contains("\u{001B}[34m"))
        #expect(wide.contains("\u{001B}[1m"))
        #expect(wide.contains("\u{001B}[0m..."))
        #expect(Ansi.stripCodes(wide).contains("34m") == false)

        let narrow = list.render(width: 10)[0]
        #expect(Ansi.stripCodes(narrow).filter { $0 == "A" }.count == 5)
        #expect(Ansi.stripCodes(narrow).contains("34m") == false)

        let tight = list.render(width: 8)[0]
        #expect(Ansi.stripCodes(tight).filter { $0 == "A" }.count == 3)
        #expect(tight.contains("\u{001B}[0m"))
        #expect(Ansi.stripCodes(tight).contains("34m") == false)
    }

    @Test
    func `prefix footer and empty state fit narrow panes`() {
        let list = SelectList(items: [
            SelectItem(value: "first", label: "日本語", description: String(repeating: "漢", count: 60)),
            SelectItem(value: "second", label: "Second"),
        ], maxVisible: 1)
        for width in [0, 1, 2, 3, 8, 41, 80] {
            #expect(list.render(width: width).allSatisfy { VisibleWidth.measure($0) <= width })
        }
        list.setFilter("missing")
        for width in [0, 1, 8] {
            #expect(list.render(width: width).allSatisfy { VisibleWidth.measure($0) <= width })
        }
    }

    @Test
    func `description alignment consistent between selected and unselected`() {
        let items = [
            SelectItem(value: "a", label: "Alpha", description: "first item"),
            SelectItem(value: "b", label: "Beta", description: "second item"),
            SelectItem(value: "c", label: "Gamma", description: "third item"),
        ]
        let list = SelectList(items: items, maxVisible: 3)
        let rendered = list.render(width: 60)

        let line0 = Ansi.stripCodes(rendered[0])
        let line1 = Ansi.stripCodes(rendered[1])
        let line2 = Ansi.stripCodes(rendered[2])

        guard let descPos0 = line0.range(of: "first")?.lowerBound,
              let descPos1 = line1.range(of: "second")?.lowerBound,
              let descPos2 = line2.range(of: "third")?.lowerBound
        else {
            Issue.record("Expected descriptions in rendered output")
            return
        }

        let col0 = line0.distance(from: line0.startIndex, to: descPos0)
        let col1 = line1.distance(from: line1.startIndex, to: descPos1)
        let col2 = line2.distance(from: line2.startIndex, to: descPos2)

        #expect(col0 == col1, "Description column mismatch: selected=\(col0), unselected=\(col1)")
        #expect(col1 == col2, "Description column mismatch between unselected items: \(col1) vs \(col2)")
    }
}
