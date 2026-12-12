import Testing
@testable import TauTUI

@Suite("SettingsList")
struct SettingsListTests {
    private final class Submenu: Component {
        private let done: (String?) -> Void
        init(done: @escaping (String?) -> Void) {
            self.done = done
        }

        func render(width: Int) -> [String] {
            ["submenu"]
        }

        func handle(input: TerminalInput) {
            if case .key(.enter, _) = input {
                self.done("chosen")
            }
        }
    }

    @Test
    func `arrow navigation wraps around`() {
        var changes: [(String, String)] = []
        var cancelled = false

        let list = SettingsList(
            items: [
                .init(id: "a", label: "A", currentValue: "1"),
                .init(id: "b", label: "B", currentValue: "2"),
                .init(id: "c", label: "C", currentValue: "3"),
            ],
            onChange: { changes.append(($0, $1)) },
            onCancel: { cancelled = true })

        list.handle(input: .key(.arrowUp))
        let lines = list.render(width: 40)
        let selectedLine = lines.first(where: { $0.contains("›") })
        #expect(selectedLine?.contains("C") == true)

        list.handle(input: .key(.arrowDown))
        let lines2 = list.render(width: 40)
        let selectedLine2 = lines2.first(where: { $0.contains("›") })
        #expect(selectedLine2?.contains("A") == true)

        #expect(changes.isEmpty)
        #expect(cancelled == false)
    }

    @Test
    func `enter cycles values and calls on change`() {
        var changes: [(String, String)] = []

        let list = SettingsList(
            items: [
                .init(id: "mode", label: "Mode", currentValue: "off", values: ["off", "on"]),
            ],
            onChange: { changes.append(($0, $1)) },
            onCancel: {})

        list.handle(input: .key(.enter))
        #expect(changes.count == 1)
        #expect(changes.first?.0 == "mode")
        #expect(changes.first?.1 == "on")

        let rendered = list.render(width: 40).joined(separator: "\n")
        #expect(rendered.contains("on"))
    }

    @Test
    func `submenu delegates input and restores selection`() {
        var changes: [(String, String)] = []

        let list = SettingsList(
            items: [
                .init(id: "x", label: "X", currentValue: "0"),
                .init(
                    id: "pick",
                    label: "Pick",
                    description: "Choose a value",
                    currentValue: "old",
                    submenu: { _, done in
                        Submenu(done: done)
                    }),
            ],
            onChange: { changes.append(($0, $1)) },
            onCancel: {})

        list.handle(input: .key(.arrowDown))
        list.handle(input: .key(.enter))

        let submenuLines = list.render(width: 40)
        #expect(submenuLines.first == "submenu")

        list.handle(input: .key(.enter))
        #expect(changes.count == 1)
        #expect(changes.first?.0 == "pick")
        #expect(changes.first?.1 == "chosen")

        let mainLines = list.render(width: 40)
        let selectedLine = mainLines.first(where: { $0.contains("›") })
        #expect(selectedLine?.contains("Pick") == true)
        #expect(mainLines.joined(separator: "\n").contains("chosen"))
    }

    @Test
    func `narrow width keeps the footer and a long label inside the line`() {
        let list = SettingsList(
            items: [
                .init(
                    id: "mode",
                    label: "A very long setting label",
                    currentValue: "enabled-value"),
            ],
            onChange: { _, _ in },
            onCancel: {})

        let wide = list.render(width: 80)
        #expect(wide.joined(separator: "\n").contains("Esc to cancel"))
        for line in wide {
            #expect(VisibleWidth.measure(line) <= 80)
        }

        for width in [0, 1, 8, 20, 38] {
            let lines = list.render(width: width)
            #expect(!lines.isEmpty)
            for line in lines {
                #expect(VisibleWidth.measure(line) <= width)
            }
        }
    }
}

extension SettingsListTests {
    @Test
    func `wide panes keep long labels that fit`() {
        let label = "A setting label that differs near its ending"
        let list = SettingsList(
            items: [.init(id: "mode", label: label, currentValue: "on")],
            onChange: { _, _ in },
            onCancel: {})
        let lines = list.render(width: 80).map { Ansi.stripCodes($0) }
        #expect(lines.contains { $0.contains(label) && $0.contains("on") })
    }
}

extension SettingsListTests {
    @Test
    func `long labels leave room for short current values`() {
        let list = SettingsList(
            items: [.init(id: "mode", label: String(repeating: "L", count: 60), currentValue: "On")],
            onChange: { _, _ in },
            onCancel: {})
        for width in [14, 40, 80] {
            let lines = list.render(width: width).map { Ansi.stripCodes($0) }
            #expect(lines.contains { $0.contains("On") })
            #expect(lines.allSatisfy { VisibleWidth.measure($0) <= width })
        }
    }
}
