import Foundation
import SwiftData
import Testing
import ParlaCore
@testable import Parla

/// Responde siempre lo mismo y apunta lo que le mandan.
private final class RecordingClient: HTTPClient, @unchecked Sendable {
    private let lock = NSLock()
    private var sent: [URLRequest] = []
    let reply: Data

    init(reply: Data) { self.reply = reply }

    var requests: [URLRequest] { lock.withLock { sent } }

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        lock.withLock { sent.append(request) }
        return (reply, 200)
    }
}

@MainActor
private final class FakeEditor: PadEditor {
    var currentText = ""
    func applyAll(_ edits: [(range: NSRange, replacement: String)]) {}
    func paint(local: [NSRange], marks: [(range: NSRange, category: ErrorCategory, selected: Bool)]) {}
    func clear() { currentText = "" }
    func focus() {}
}

/// La respuesta de la API con un error en «tambien».
private let oneError: Data = {
    let inner = #"{"errores":[{"fragmento":"tambien","ocurrencia":1,"correccion":"también","pista":"falta una tilde","categoria":"ortografia","tema":"tilde_general","porque":"Es aguda terminada en n."}]}"#
    let envelope: [String: Any] = ["content": [["type": "text", "text": inner]], "stop_reason": "end_turn"]
    return try! JSONSerialization.data(withJSONObject: envelope)
}()

@MainActor
private struct Fixture {
    let libreta: Libreta
    let client: RecordingClient
    let editor = FakeEditor()
    let container: ModelContainer
    let defaults: UserDefaults

    init(apiKey: String?) throws {
        container = try Persistence.makeContainer(ModelConfiguration(isStoredInMemoryOnly: true))
        defaults = UserDefaults(suiteName: "parla-tests-\(UUID().uuidString)")!
        client = RecordingClient(reply: oneError)
        libreta = Libreta(store: NoteStore(container: container), preferences: Preferences(defaults: defaults),
                          apiKey: { apiKey }, client: client, openStudio: { _ in })
        libreta.pad.editor = editor
    }

    func type(_ text: String) {
        editor.currentText = text
        libreta.pad.didEdit(hints: [])
    }
}

@MainActor @Test func sinClaveNoMandaNadaYLoDice() async throws {
    let f = try Fixture(apiKey: nil)
    f.type("tu tambien vienes")
    await f.libreta.pad.review()
    guard case .failed(let message) = f.libreta.pad.status else {
        Issue.record("esperaba un fallo, llegó \(f.libreta.pad.status)")
        return
    }
    #expect(message.contains("clave"))
    #expect(f.client.requests.isEmpty)
}

@MainActor @Test func revisarMarcaYGuarda() async throws {
    let f = try Fixture(apiKey: "k")
    f.type("tu tambien vienes")
    await f.libreta.pad.review()
    #expect(f.libreta.pad.status == .idle)
    #expect(f.libreta.pad.session.errors.count == 1)
    #expect(f.libreta.pad.session.errors.first?.state == .pending)
    #expect(try f.container.mainContext.fetch(FetchDescriptor<NoteRecord>()).count == 1)
}

@MainActor @Test func elModeloEsElDeLaLibreta() async throws {
    let f = try Fixture(apiKey: "k")
    // Lo que hace el selector de Ajustes › Libreta; el modelo de traducir es otro.
    Preferences(defaults: f.defaults).model = .haiku55
    f.libreta.reviewModel = .sonnet55
    #expect(Preferences(defaults: f.defaults).libretaModel == .sonnet55)
    f.type("tu tambien vienes")
    await f.libreta.pad.review()
    let body = try #require(f.client.requests.first?.httpBody)
    let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    #expect(json["model"] as? String == "claude-sonnet-5-5")
}

/// El contexto viaja con el texto, tapado como él, y «Nueva» lo vacía.
@MainActor @Test func elContextoSeMandaTapadoYSeBorraConNueva() async throws {
    let f = try Fixture(apiKey: "k")
    f.type("tu tambien vienes")
    f.libreta.pad.context = "a un cliente, escribele a ana@x.com"
    await f.libreta.pad.review()
    let sent = String(data: try #require(f.client.requests.first?.httpBody), encoding: .utf8) ?? ""
    #expect(sent.contains("a un cliente"))
    #expect(!sent.contains("ana@x.com"))
    f.libreta.pad.newNote()
    #expect(f.libreta.pad.context == "")
}
