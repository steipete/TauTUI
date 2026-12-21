import Foundation

extension Editor {
    func triggerAutocomplete(explicit: Bool) {
        guard let provider = self.autocompleteProvider else { return }
        if explicit, !provider.shouldTriggerFileCompletion(
            lines: self.buffer.lines,
            cursorLine: self.buffer.cursorLine,
            cursorCol: self.buffer.cursorCol)
        {
            return
        }

        let suggestion = provider.getSuggestions(
            lines: self.buffer.lines,
            cursorLine: self.buffer.cursorLine,
            cursorCol: self.buffer.cursorCol)

        if let suggestion {
            self.presentAutocomplete(suggestion)
        } else {
            self.cancelAutocomplete()
        }
    }

    func updateAutocomplete() {
        guard self.autocompleteList != nil else { return }
        self.triggerAutocomplete(explicit: false)
    }

    func cancelAutocomplete() {
        self.autocompleteList = nil
        self.autocompletePrefix = ""
    }

    func applySelectedAutocompleteItem() {
        guard let provider = self.autocompleteProvider,
              let list = self.autocompleteList,
              let selected = list.selectedItem()
        else {
            self.cancelAutocomplete()
            return
        }

        let autocompleteItem = AutocompleteItem(
            value: selected.value,
            label: selected.label,
            description: selected.description)

        let result = provider.applyCompletion(
            lines: self.buffer.lines,
            cursorLine: self.buffer.cursorLine,
            cursorCol: self.buffer.cursorCol,
            item: autocompleteItem,
            prefix: self.autocompletePrefix)

        self.buffer.lines = result.lines
        self.buffer.cursorLine = result.cursorLine
        self.buffer.cursorCol = result.cursorCol
        self.cancelAutocomplete()
        self.onChange?(self.getText())
    }

    func handleTabCompletion() {
        guard self.autocompleteProvider != nil else { return }
        let currentLine = self.buffer.lines[self.buffer.cursorLine]
        let cursorIndex = currentLine.index(
            currentLine.startIndex,
            offsetBy: min(self.buffer.cursorCol, currentLine.count))
        let beforeCursor = String(currentLine[..<cursorIndex])

        if beforeCursor.trimmingCharacters(in: .whitespaces).hasPrefix("/") {
            self.triggerAutocomplete(explicit: true)
        } else {
            self.forceFileAutocomplete()
        }
    }

    func forceFileAutocomplete() {
        guard let provider = self.autocompleteProvider else { return }
        if let suggestion = provider.forceFileSuggestions(
            lines: self.buffer.lines,
            cursorLine: self.buffer.cursorLine,
            cursorCol: self.buffer.cursorCol)
        {
            self.presentAutocomplete(suggestion)
        } else {
            self.triggerAutocomplete(explicit: true)
        }
    }

    private func presentAutocomplete(_ suggestion: AutocompleteSuggestion) {
        self.autocompletePrefix = suggestion.prefix
        self.autocompleteList = SelectList(
            items: suggestion.items
                .map { SelectItem(value: $0.value, label: $0.label, description: $0.description) },
            maxVisible: 5,
            theme: self.theme.selectList)
    }
}
