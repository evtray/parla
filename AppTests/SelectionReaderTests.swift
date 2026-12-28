import Testing
import Foundation
import Synchronization
@testable import Parla

/// Cuenta las llamadas a cada camino, para ver cuáles se probaron.
private final class Calls: Sendable {
    let ask = Atomic<Int>(0)
    let accessibility = Atomic<Int>(0)
    let copy = Atomic<Int>(0)
    let screen = Atomic<Int>(0)
}

private func reader(trusted: Bool = true,
                    accessibility: SelectedText? = nil,
                    copy: SelectedText? = nil,
                    screen: String? = nil,
                    calls: Calls) -> SelectionReader {
    SelectionReader(
        isTrusted: { trusted },
        askForTrust: { calls.ask.add(1, ordering: .relaxed) },
        accessibility: { calls.accessibility.add(1, ordering: .relaxed); return accessibility },
        copy: { calls.copy.add(1, ordering: .relaxed); return copy },
        screenContext: { _ in calls.screen.add(1, ordering: .relaxed); return screen })
}

@Test func sinPermisoLoPideYNoLee() async {
    let calls = Calls()
    let outcome = await reader(trusted: false, calls: calls).read()
    #expect(outcome == .noPermission)
    #expect(calls.ask.load(ordering: .relaxed) == 1)
    #expect(calls.accessibility.load(ordering: .relaxed) == 0)
    #expect(calls.copy.load(ordering: .relaxed) == 0)
}

@Test func siAccesibilidadDaTextoNoCopia() async {
    let calls = Calls()
    let found = SelectedText(text: "issue", context: "We fixed the issue yesterday.",
                             appName: "Safari", path: .accessibility)
    let outcome = await reader(accessibility: found, calls: calls).read()
    #expect(outcome == .text(found))
    #expect(calls.copy.load(ordering: .relaxed) == 0)
    #expect(calls.screen.load(ordering: .relaxed) == 0)
}

@Test func sinTextoPorAccesibilidadCopia() async {
    let calls = Calls()
    let copied = SelectedText(text: "went", context: nil, appName: "Orca", path: .copy)
    let outcome = await reader(copy: copied, calls: calls).read()
    guard case .text(let selected) = outcome else {
        Issue.record("esperaba texto, llegó \(outcome)")
        return
    }
    #expect(selected.text == "went")
    #expect(selected.path == .copy)
    #expect(calls.accessibility.load(ordering: .relaxed) == 1)
}

@Test func sinContextoLoBuscaEnLaPantalla() async {
    let calls = Calls()
    let copied = SelectedText(text: "went", context: nil, appName: "Orca", path: .copy)
    let outcome = await reader(copy: copied, screen: "She went home early.", calls: calls).read()
    #expect(outcome == .text(SelectedText(text: "went", context: "She went home early.",
                                          appName: "Orca", path: .copy,
                                          contextFromScreen: true)))
}

@Test func sinNadaSeleccionadoEsNothing() async {
    let calls = Calls()
    let blank = SelectedText(text: "  \n ", context: nil, appName: "Orca", path: .copy)
    #expect(await reader(calls: calls).read() == .nothing)
    #expect(await reader(copy: blank, calls: Calls()).read() == .nothing)
}
