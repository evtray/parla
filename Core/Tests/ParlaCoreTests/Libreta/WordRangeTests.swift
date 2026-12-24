import Foundation
import Testing
@testable import ParlaCore

@Test func cuentaEnUTF16() {
    #expect(WordRange.utf16(of: "quiereo", in: "quiereo ir") == NSRange(location: 0, length: 7))
    #expect(WordRange.utf16(of: "quiereo", in: "😀😀 quiereo") == NSRange(location: 5, length: 7))
}

@Test func soloPalabraCompleta() {
    #expect(WordRange.utf16(of: "quiereo", in: "jajaquiereo") == nil)
    #expect(WordRange.utf16(of: "quiereo", in: "quiereo,") == NSRange(location: 0, length: 7))
}

@Test func tildesDescompuestas() {
    #expect(WordRange.utf16(of: "quiereo", in: "e\u{301}l quiereo") == NSRange(location: 4, length: 7))
}

