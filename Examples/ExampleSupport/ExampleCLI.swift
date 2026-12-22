import Foundation

package enum ExampleCLI {
    package static func arguments(for name: String, usage: String) -> [String] {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if arguments.contains("--help") || arguments.contains("-h") {
            print(usage)
            exit(0)
        }
        if arguments == ["--version"] {
            print("\(name) 0.2.4")
            exit(0)
        }
        return arguments
    }

    package static func checkInteractiveArguments(for name: String, description: String) {
        let usage = "Usage: \(name) [--help | --version]\n\(description) Press Ctrl+C to exit."
        guard self.arguments(for: name, usage: usage).isEmpty else {
            self.fail(usage)
        }
    }

    package static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(1)
    }
}
