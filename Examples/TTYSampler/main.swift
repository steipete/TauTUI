import ExampleSupport
import Foundation
import TauTUI

enum Scenario: String {
    case editor
    case select
    case markdown
    case markdownTable
}

private let usage = """
Usage: TTYSampler --script <path> [--scenario editor|select|markdown|markdownTable] [--output <path>]
       TTYSampler <path> [--scenario <name>] [--output <path>]
       TTYSampler --help | --version
Defaults to the editor scenario and standard output. Prefix paths starting with '-' with './'.
"""

private struct CLIConfig {
    let script: URL
    let scenario: Scenario
    let output: URL?

    init(arguments: [String]) {
        var args = arguments.makeIterator()
        var values: [String: String] = [:]
        while let arg = args.next() {
            let option: String
            let value: String?
            switch arg {
            case "--script", "--output", "--scenario":
                option = arg
                value = args.next()
            default:
                guard !arg.hasPrefix("-") else {
                    ExampleCLI.fail("Unknown option: \(arg)\n\(usage)")
                }
                option = "--script"
                value = arg
            }
            guard let value, !value.hasPrefix("-"),
                  !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else {
                ExampleCLI.fail("\(option) requires a nonblank value.\n\(usage)")
            }
            guard values[option] == nil else {
                ExampleCLI.fail("Specify \(option) only once.")
            }
            values[option] = value
        }
        guard let path = values["--script"] else { ExampleCLI.fail("Missing --script path.\n\(usage)") }
        guard let scenario = Scenario(rawValue: values["--scenario"] ?? "editor") else {
            ExampleCLI.fail("Invalid --scenario. Choose editor, select, markdown or markdownTable.")
        }
        self.script = URL(fileURLWithPath: path)
        self.scenario = scenario
        self.output = values["--output"].map { URL(fileURLWithPath: $0) }
        if let output, Self.sameFile(self.script, output) {
            ExampleCLI.fail("--output must be different from the input script.")
        }
    }

    private static func sameFile(_ input: URL, _ output: URL) -> Bool {
        let source = input.resolvingSymlinksInPath()
        let destination = output.resolvingSymlinksInPath()
        if source == destination { return true }
        let manager = FileManager.default
        guard let a = try? manager.attributesOfItem(atPath: source.path),
              let b = try? manager.attributesOfItem(atPath: destination.path),
              let inode = a[.systemFileNumber] as? NSNumber,
              let device = a[.systemNumber] as? NSNumber else { return false }
        return inode == b[.systemFileNumber] as? NSNumber && device == b[.systemNumber] as? NSNumber
    }
}

@MainActor
private func run(_ config: CLIConfig) throws {
    let data = try Data(contentsOf: config.script)
    let script = try JSONDecoder().decode(TTYScript.self, from: data)
    let result = try replayTTY(script: script) { terminal in
        makeTUI(terminal: terminal, scenario: config.scenario)
    }
    let joined = result.snapshot.joined(separator: "\n")
    if let output = config.output {
        try joined.write(to: output, atomically: true, encoding: .utf8)
    } else {
        print(joined)
    }
}

@MainActor
private func makeTUI(terminal vt: VirtualTerminal, scenario: Scenario) -> TUI {
    switch scenario {
    case .editor:
        let tui = TUI(terminal: vt)
        let editor = Editor()
        tui.addChild(editor)
        tui.setFocus(editor)
        return tui
    case .select:
        let tui = TUI(terminal: vt)
        let list = SelectList(items: [
            SelectItem(value: "clear", label: "Clear", description: "Remove messages"),
            SelectItem(value: "delete", label: "Delete", description: "Delete last item"),
            SelectItem(value: "theme", label: "Toggle Theme", description: "Flip between dark/light"),
        ])
        tui.addChild(list)
        tui.setFocus(list)
        return tui
    case .markdown:
        let tui = TUI(terminal: vt)
        let md = MarkdownComponent(text: """
        # TauTUI Sampler
        - Supports **bold**, _italic_, and `code`.
        - Resize + theme events show wrapping + palette.
        """.trimmingCharacters(in: .whitespacesAndNewlines))
        tui.addChild(md)
        return tui
    case .markdownTable:
        let tui = TUI(terminal: vt)
        let md = MarkdownComponent(text: """
        | Col A | Col B |
        | ----- | ----- |
        | Long cell value that wraps | Short |
        | αβγδεζηθ | 😃 emoji cell |
        """.trimmingCharacters(in: .whitespacesAndNewlines))
        tui.addChild(md)
        return tui
    }
}

let arguments = ExampleCLI.arguments(for: "TTYSampler", usage: usage)
if arguments.isEmpty {
    print(usage)
    exit(1)
}

do {
    try run(CLIConfig(arguments: arguments))
} catch is DecodingError {
    ExampleCLI.fail("TTYSampler: invalid JSON replay script. Check the events and field types.")
} catch {
    ExampleCLI.fail("TTYSampler: \(error.localizedDescription)")
}
