import Foundation
import Observation
import ParlaCore

/// El campo de la clave, compartido por la bienvenida y Ajustes: los dos
/// comprueban y guardan igual.
@MainActor
@Observable
final class APIKeyEntry {
    var text = ""
    /// Lo que respondió la última comprobación; `nil` si no hay nada que decir.
    private(set) var outcome: KeyCheck?
    var message: String? { outcome?.message }
    private(set) var isChecking = false

    @ObservationIgnored private let validator: APIKeyValidator
    @ObservationIgnored private let save: @MainActor (String) -> Void

    init(validator: APIKeyValidator = APIKeyValidator(),
         save: @escaping @MainActor (String) -> Void = { KeychainStore.shared.apiKey = $0 }) {
        self.validator = validator
        self.save = save
    }

    /// `nil` si el campo estaba vacío: no hay nada que comprobar, y guardar una
    /// cadena vacía borraría la clave que ya hay.
    @discardableResult
    func submit() async -> KeyCheck? {
        let key = APIKeyValidator.normalize(text)
        guard !key.isEmpty else {
            outcome = nil
            return nil
        }
        isChecking = true
        let check = await validator.check(key)
        isChecking = false
        outcome = check
        if check.shouldSave {
            save(key)
            text = ""
        }
        return check
    }
}

extension KeyCheck {
    var message: String {
        switch self {
        case .valid: "Clave guardada."
        case .unverified: "No se pudo comprobar la clave; se guardó igualmente."
        case .invalid: "Esa clave no funciona. Revisa que esté completa."
        }
    }

    /// El color de su mensaje, como en la bienvenida: lo que salió mal (rechazada o sin comprobar) en `peligro`;
    /// guardada, en `texto2`.
    var messageTone: ThemeToken { self == .valid ? .texto2 : .peligro }
}
