# Porting changes from pi-tui

See the [sync log](pitui-sync.md) for previously reviewed changes and the [runtime specification](spec.md) for current behavior.

## Mapping: TS → Swift
- `tui.ts` → `Core/TUI.swift` (differential renderer) + `Terminal/Terminal.swift` + `VirtualTerminal`.
- `terminal.ts` → `Terminal/Terminal.swift` (ProcessTerminal) with raw mode, bracketed paste, resize.
- Components:
  - `text.ts` → `Components/Text.swift`
  - `markdown.ts` → `Components/MarkdownComponent.swift` (table rendering simplified but wrapping/highlighting retained)
  - `input.ts` → `Components/Input.swift`
  - `select-list.ts` → `Components/SelectList.swift`
  - `loader.ts` → `Components/Loader.swift`
  - `editor.ts` → `Components/Editor.swift` (buffer, autocomplete hooks, paste markers)
- Autocomplete: `autocomplete.ts` → `Autocomplete/Autocomplete.swift` + `Utilities/FileAttachmentFilter.swift`.
- Utils: `utils.ts (visibleWidth)` → `Utilities/VisibleWidth.swift`; ANSI helpers → `Utilities/Ansi.swift`.

## When Upstream Changes: Step-by-Step
1. **Fetch upstream diff:** inspect `packages/tui/src/*.ts` and `components/*.ts` for logic changes, especially in `tui.ts`, `terminal.ts`, `editor.ts`, `autocomplete.ts`, and component renderers.
2. **Classify change:**
   - Rendering/ANSI logic → update `Core/TUI.swift` or ANSI utilities.
   - Key handling/editor buffer → `Components/Editor.swift` (consider buffer/refactor tests first).
   - Autocomplete/file heuristics → `Autocomplete/Autocomplete.swift`, `FileAttachmentFilter.swift`.
   - Markdown layout → `MarkdownComponent.swift`; add/adjust wrapping tests.
3. **Port incrementally:** mirror the upstream change in Swift in a small patch; add/adjust tests first where possible, then code.
4. **Tests to update/add:**
   - Renderer diffs (VirtualTerminal snapshots) for first render, width change, delta render.
   - Component behavior: Markdown (lists/tables), Input (cursor/backspace), SelectList (filter/selection), Loader tick, Editor (shortcuts, paste markers, autocomplete application).
   - Autocomplete: slash commands, file completion (temp dir fixtures), attachment filter behavior.
5. **Run full suite:** `swift test` (expect zero warnings). If demos warn, fix captures or isolate to `@MainActor` helpers.
6. **Docs:** note significant divergences in `docs/spec.md` and update `docs/pi-tui-porting.md` with any intentional deviations.

## Concurrency

`TUI` and the ChatDemo view model use `@MainActor`. Keep buffer mutations in `EditorBuffer` and UI callbacks in `Editor`. Swift 6 language mode already enables complete concurrency checking. See [Concurrency](concurrency.md) for background.
