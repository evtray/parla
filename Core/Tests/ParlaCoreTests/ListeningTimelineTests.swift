import Foundation
import Testing
@testable import ParlaCore

@Test func lasPalabrasSeTrasladanAlTextoCompleto() {
    var timeline = ListeningTimeline(start: 20)
    timeline.addWord(range: NSRange(location: 2, length: 4), byteOffset: 11440)
    #expect(timeline.words == [.init(range: NSRange(location: 22, length: 4), byteOffset: 11440)])
}
@Test func laPalabraQueSuenaEsLaUltimaQueEmpezo() {
    var timeline = ListeningTimeline(start: 0)
    timeline.addWord(range: NSRange(location: 0, length: 1), byteOffset: 0)
    timeline.addWord(range: NSRange(location: 2, length: 4), byteOffset: 11440)
    timeline.addWord(range: NSRange(location: 7, length: 7), byteOffset: 29920)
    #expect(timeline.word(atByteOffset: 0) == NSRange(location: 0, length: 1))
    #expect(timeline.word(atByteOffset: 20000) == NSRange(location: 2, length: 4))
    #expect(timeline.word(atByteOffset: 29920) == NSRange(location: 7, length: 7))
    #expect(timeline.word(atByteOffset: 999_999) == NSRange(location: 7, length: 7))
}
@Test func antesDeLaPrimeraPalabraNoSuenaNinguna() {
    var timeline = ListeningTimeline(start: 0)
    timeline.addWord(range: NSRange(location: 0, length: 3), byteOffset: 4000)
    #expect(timeline.word(atByteOffset: 100) == nil)
}
@Test func lasMarcasQueLleganDesordenadasSeOrdenan() {
    var timeline = ListeningTimeline(start: 0)
    timeline.addWord(range: NSRange(location: 7, length: 7), byteOffset: 29920)
    timeline.addWord(range: NSRange(location: 2, length: 4), byteOffset: 11440)
    #expect(timeline.word(atByteOffset: 20000) == NSRange(location: 2, length: 4))
}
@Test func laPrimeraPalabraDesdeUnaPosicion() {
    var timeline = ListeningTimeline(start: 0)
    timeline.addWord(range: NSRange(location: 2, length: 4), byteOffset: 11440)
    timeline.addWord(range: NSRange(location: 7, length: 7), byteOffset: 29920)
    #expect(timeline.byteOffset(ofFirstWordFrom: 5) == 29920)
    #expect(timeline.byteOffset(ofFirstWordFrom: 100) == nil)
}
@Test func unaPalabraTrasUnEmojiConservaSuRangoUTF16() {
    // «I love it 😀. Yes.»: sintetizado desde la oración 2 (posición 14).
    var timeline = ListeningTimeline(start: 14)
    timeline.addWord(range: NSRange(location: 0, length: 3), byteOffset: 0)
    #expect(timeline.word(atByteOffset: 10) == NSRange(location: 14, length: 3))
}
