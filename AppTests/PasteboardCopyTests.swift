import Testing
import Foundation
@testable import Parla

/// Un portapapeles en memoria: ítems con sus tipos y un contador de cambios,
/// como `NSPasteboard`.
private final class FakePasteboard: PasteboardAccess, @unchecked Sendable {
    var items: [[PasteboardEntry]]
    private(set) var changeCount = 0

    init(items: [[PasteboardEntry]]) { self.items = items }

    func snapshot() -> [[PasteboardEntry]] { items }

    func restore(_ items: [[PasteboardEntry]]) {
        self.items = items
        changeCount += 1
    }

    func string() -> String? {
        items.first?.first { $0.type == "public.utf8-plain-text" }
            .flatMap { String(data: $0.data, encoding: .utf8) }
    }

    /// Lo que hace la app de delante al recibir ⌘C.
    func copy(_ text: String) {
        items = [[PasteboardEntry(type: "public.utf8-plain-text", data: Data(text.utf8))]]
        changeCount += 1
    }
}

private let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A])
/// Una imagen con dos tipos en su orden, y un texto aparte: el orden también
/// tiene que volver igual.
private let before: [[PasteboardEntry]] = [
    [PasteboardEntry(type: "public.png", data: png),
     PasteboardEntry(type: "public.tiff", data: Data([0x4D, 0x4D]))],
    [PasteboardEntry(type: "public.utf8-plain-text", data: Data("lo que Edwin tenía copiado".utf8))],
]

@Test func devuelveLoCopiadoYRestauraElPortapapeles() async {
    let pasteboard = FakePasteboard(items: before)
    let copied = await PasteboardCopy.copySelection(from: pasteboard) { pasteboard.copy("went") }
    #expect(copied == "went")
    #expect(pasteboard.items == before)
}

@Test func siNoLlegaNadaDevuelveNilYNoTocaElPortapapeles() async {
    let pasteboard = FakePasteboard(items: before)
    let clock = ContinuousClock()
    let start = clock.now
    let copied = await PasteboardCopy.copySelection(from: pasteboard,
                                                    sendCopy: {},
                                                    timeout: .milliseconds(150))
    let waited = clock.now - start
    #expect(copied == nil)
    #expect(pasteboard.items == before)
    #expect(pasteboard.changeCount == 0)
    #expect(waited < .milliseconds(400))
}
