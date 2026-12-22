import Foundation
#if os(Linux)
import Glibc
#else
import Darwin
#endif

package enum ExampleCLI {
    package static func arguments(for name: String, usage: String) -> [String] {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if arguments.contains("--help") || arguments.contains("-h") {
            print(usage)
            exit(0)
        }
        if arguments == ["--version"] {
            print("\(name) 0.2.5")
            exit(0)
        }
        return arguments
    }

    package static func checkInteractiveArguments(for name: String, description: String) {
        let usage = "Usage: \(name) [--help | --version]\n\(description) Press Ctrl+C to exit."
        guard self.arguments(for: name, usage: usage).isEmpty else {
            self.fail(usage)
        }

        // Linux epoll cannot monitor /dev/null. Handle it before changing terminal modes.
        if isatty(STDIN_FILENO) == 0 {
            var input = stat()
            guard fstat(STDIN_FILENO, &input) == 0 else { self.fail("Cannot read standard input.") }
            let kind = input.st_mode & mode_t(S_IFMT)
            if kind == mode_t(S_IFCHR) {
                var nullDevice = stat()
                if fstatat(AT_FDCWD, "/dev/null", &nullDevice, 0) == 0, input.st_rdev == nullDevice.st_rdev {
                    exit(0)
                }
            }
        }
    }

    package static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(1)
    }
}
