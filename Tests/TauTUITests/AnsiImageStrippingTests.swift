import Testing
@testable import TauTUI

@Suite("Ansi.stripCodes")
struct AnsiImageStrippingTests {
    @Test
    func `strip codes removes kitty and I term 2 image sequences`() {
        let kitty = "\u{001B}_Ga=T,f=100;AAAA\u{001B}\\"
        let iterm = "\u{001B}]1337;File=inline=1:AAAA\u{0007}"

        let input = "ab" + kitty + "cd" + iterm + "ef"
        #expect(Ansi.stripCodes(input) == "abcdef")
    }
}

@Test
func `mixed OSC terminators preserve the link label`() {
    let link = "\u{1B}]8;;https://example.org\u{1B}\\界x\u{1B}]8;;\u{7}"
    let terminal = VirtualTerminal()
    terminal.write(link)
    #expect(terminal.snapshotLines() == ["界x"])
    #expect(VisibleWidth.measure(link) == 3)
    #expect(terminal.getCursorPosition().x == 3)
}

@Test
func `virtual cursor counts columns instead of style codes`() {
    let terminal = VirtualTerminal()
    terminal.write(AnsiStyling.bold("中x"))
    #expect(terminal.getCursorPosition().x == 3)
}
