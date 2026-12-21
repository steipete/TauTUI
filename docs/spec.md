# TauTUI rendering and input

TauTUI is a Swift 6.2 port of [pi-tui](https://github.com/badlogic/pi-mono/tree/main/packages/tui) for macOS 13 and later and Linux. See the [README](../README.md) for public examples, the [sync log](pitui-sync.md) for upstream differences and [TTYSampler](ttysampler.md) for scripted replay.

## Runtime

`TUI` runs on the main actor. Its `Container` superclass renders children in insertion order. `setFocus(_:)` selects the recipient of keyboard and paste events. Ctrl+C stops the terminal and exits unless the caller installs an `onControlC` handler or disables interception. Cell size responses update the shared image metrics and invalidate cached layouts.

`requestRender()` coalesces requests through a scheduler. A session generation prevents work queued before `stop()` from writing into a restarted terminal. `renderNow()` renders synchronously for replay.

- The first frame writes all rows without clearing scrollback.
- A width or height change, or a change above the viewport, clears scrollback and redraws the screen.
- Otherwise the renderer moves to the first changed row, clears and redraws the tail and erases surplus rows. An identical frame writes nothing.

Frame writes use CSI 2026 synchronized output. Each non-image row must fit the terminal width. A precondition checks this before writing.

## Terminal

`ProcessTerminal` uses Swift System file descriptors, raw mode, bracketed paste and Kitty keyboard events. Dispatch sources handle input and SIGWINCH on the main queue. A descriptor read can end inside a UTF-8 scalar, an escape sequence or a paste delimiter. The parser keeps the incomplete suffix for the next read. A bare Escape waits 30 ms locally or 100 ms over SSH. Incomplete escape sequences have a separate 50 ms timeout.

`VirtualTerminal` is public. It records writes, accepts synthetic input and resize events, and provides viewport and scrollback snapshots. It retains SGR styling, strips image and OSC payloads and reports the current display column. It does not emulate arbitrary cursor movement.

## Layout and editing

`VisibleWidth` expands tabs to three spaces by default and removes terminal controls before measuring with `swift-displaywidth`. `PaddedLines` reserves at least one content column in a nonempty viewport. `Text` wraps prose, `TruncatedText` clips the first line, and `Box` lays out child components. `MarkdownComponent` renders the `swift-markdown` syntax tree and shares column widths and alignment between table headers and body rows.

`Input` has one line with horizontal scrolling. `EditorBuffer` stores logical lines and a grapheme-based cursor. `EditorLayoutEngine` maps those lines to visible rows for cursor movement. An insertion can join neighboring Unicode scalars into one grapheme. The resulting cursor position comes from the edited string.

`Editor` stores pastes longer than 1,000 characters or ten lines behind markers until submission. Editing away a marker discards its payload. The autocomplete overlay uses `SelectList`. Tab accepts the current suggestion or requests a completion. `CombinedAutocompleteProvider` supports slash commands, arguments, file paths and `@` attachments. The attachment filter uses extension lists on both platforms and also consults Uniform Type Identifiers when available.

## Verification

CI runs the pinned linters on `xcode-27` and exercises Swift builds and tests on that runner and Ubuntu 24.04 with Swift 6.2 and 6.3.3. `TauTUIExternalClientTests` checks public access without `@testable`. For local commands see [Development](../README.md#development).
