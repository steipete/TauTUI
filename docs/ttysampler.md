# TTYSampler & TTY Replayer

A small harness to replay scripted terminal events against TauTUI for debugging and regression tests.

## What it is
- **TTY script format:** JSON (or any Decodable payload) describing a viewport size and an ordered list of events (key, paste, raw escape, resize, sleep).
- **Replayer API:** `replayTTY(script:buildTUI:)` (in `Sources/TauTUI/Utilities/TTYReplayer.swift`) runs a script against a `VirtualTerminal`, builds a TUI via your closure, and returns a `TTYReplayResult` containing the final snapshot lines and the raw output log (ANSI included).
- **CLI sampler:** `TTYSampler` executable target (`Examples/TTYSampler`). It loads a script and prints or saves the final snapshot. The default scenario is `editor`.

## Script schema (JSON)
```jsonc
{
  "columns": 80,           // optional, default 80
  "rows": 24,              // optional, default 24
  "events": [
    { "type": "key",    "data": "H" },
    { "type": "key",    "data": "i" },
    { "type": "key",    "data": "enter" },
    { "type": "paste",  "data": "pasted text" },
    { "type": "sleep",  "ms": 10 },
    { "type": "resize", "columns": 60, "rows": 20 },
    { "type": "theme",  "data": "dark" }
  ]
}
```

Supported event types:
- `key`: `data` is a key token (`enter`, `tab`, `backspace`, `delete`, `left`, `right`, `up`, `down`, `home`, `end`, `space`, or a single character). Optional `modifiers`: `["shift"|"ctrl"|"alt"|"option"|"cmd"|"command"|"meta"]`.
- `paste`: `data` string is inserted via `.paste` event.
- `raw`: `data` is injected as raw input (escape sequences, etc.).
- `resize`: `columns`/`rows` adjust viewport and trigger resize.
- `sleep`: wait `ms` milliseconds.
- `theme`: swap the global `ThemePalette` (`data` is `"dark"` or `"light"`).

## CLI usage

Run the bundled scripts from the package root.

```bash
swift run TTYSampler --script Examples/TTYSampler/sample.json
swift run TTYSampler --script Examples/TTYSampler/select.json --scenario select
swift run TTYSampler --script Examples/TTYSampler/markdown.json --scenario markdown
swift run TTYSampler --script Examples/TTYSampler/markdown-table.json --scenario markdownTable
```

Run `swift run TTYSampler --help` for usage or `swift run TTYSampler --version` for the package version. The script path may also be the sole positional argument. Use `./` before a path that starts with a dash.

Omit `--scenario` to select the editor. Invalid scenarios, blank values, repeated options and missing values fail before replay. Omit `--output` to print to stdout. The output must be a different file from the script.

Use `--output snapshot.txt` to save the result with ANSI styling. The `select`, `markdown` and `markdownTable` fixtures have golden snapshots in `Tests/Fixtures/TTY`.

## Replaying a script

Decode the JSON with `JSONDecoder`. The virtual terminal records scrollback, including the pending line. The replay calls `renderNow()` after each event. A sleep above 4,294,967 milliseconds throws an error before replay. A scripted Ctrl+C returns the snapshot up to that event. A caller's custom Ctrl+C handler or disabled interception still takes precedence.

```swift
import Foundation
import TauTUI

@MainActor
func replay(_ data: Data) throws -> TTYReplayResult {
    let script = try JSONDecoder().decode(TTYScript.self, from: data)
    return try replayTTY(script: script) { terminal in
        let tui = TUI(terminal: terminal)
        let editor = Editor()
        tui.addChild(editor)
        tui.setFocus(editor)
        return tui
    }
}
```
