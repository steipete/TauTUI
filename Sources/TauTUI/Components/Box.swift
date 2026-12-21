/// Container that applies padding and optional background to all children.
/// Mirrors `packages/tui/src/components/box.ts` in pi-mono.
public final class Box: Container {
    public var paddingX: Int {
        didSet { self.invalidateCache() }
    }

    public var paddingY: Int {
        didSet { self.invalidateCache() }
    }

    public var background: AnsiStyling.Background? {
        didSet { self.invalidateCache() }
    }

    private var cachedWidth: Int?
    private var cachedChildLines: [String]?
    private var cachedLines: [String]?

    public init(
        paddingX: Int = 1,
        paddingY: Int = 1,
        background: AnsiStyling.Background? = nil,
        children: [Component] = [])
    {
        self.paddingX = paddingX
        self.paddingY = paddingY
        self.background = background
        super.init(children: children)
    }

    override public func addChild(_ child: Component) {
        super.addChild(child)
        self.invalidateCache()
    }

    override public func removeChild(_ child: Component) {
        super.removeChild(child)
        self.invalidateCache()
    }

    override public func clear() {
        super.clear()
        self.invalidateCache()
    }

    override public func invalidate() {
        self.invalidateCache()
        super.invalidate()
    }

    override public func render(width: Int) -> [String] {
        guard width > 0 else { return [] }
        let layout = PaddedLines(width: width, horizontal: self.paddingX, vertical: self.paddingY)
        let lines = super.render(width: layout.contentWidth)
        guard !lines.isEmpty else { return [] }
        if let cachedLines, self.cachedWidth == width, self.cachedChildLines == lines {
            return cachedLines
        }
        let result = layout.render(lines) { self.background?.apply($0) ?? $0 }
        self.cachedWidth = width
        self.cachedChildLines = lines
        self.cachedLines = result
        return result
    }

    private func invalidateCache() {
        self.cachedWidth = nil
        self.cachedChildLines = nil
        self.cachedLines = nil
    }
}
