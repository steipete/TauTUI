enum WordNavigationDirection {
    case backward
    case forward
}

/// Shared readline-style word classification and cursor movement.
enum WordNavigation {
    private static let punctuation: Set<Character> = Set("(){}[]<>.,;:'\"!?+-=*/\\|&%^$#@~`")

    static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_"
    }

    static func isBoundary(_ character: Character) -> Bool {
        character.isWhitespace || self.punctuation.contains(character)
    }

    static func destination(
        in text: String,
        from cursor: Int,
        direction: WordNavigationDirection,
        isBoundary: (Character) -> Bool = WordNavigation.isBoundary) -> Int
    {
        let characters = Array(text)
        var index = min(max(cursor, 0), characters.count)

        let step = direction == .forward ? 1 : -1
        func adjacent() -> Character? {
            let offset = step > 0 ? index : index - 1
            return characters.indices.contains(offset) ? characters[offset] : nil
        }
        while adjacent()?.isWhitespace == true {
            index += step
        }
        guard let first = adjacent() else { return index }
        let boundary = isBoundary(first)
        while let next = adjacent(), !next.isWhitespace, isBoundary(next) == boundary {
            index += step
        }
        return index
    }
}
