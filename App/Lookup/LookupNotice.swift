/// Por qué una consulta no llegó a ser una tarjeta. Nada de esto llama a la API.
enum LookupNotice: Equatable {
    case noPermission
    case nothingSelected
    case tooLong
    case spanish

    var message: String {
        switch self {
        // Con el sandbox, macOS no siempre pone a Parla en la lista: hay que
        // decir que se puede añadir a mano.
        case .noPermission:
            "Parla necesita el permiso de Accesibilidad para leer lo que seleccionas. "
                + "Actívala en la lista; si no está, añádela con «+»."
        case .nothingSelected:
            "No veo texto seleccionado."
        case .tooLong:
            "Es mucho texto para una consulta. Selecciona menos, o captúralo con ⌃⌥C."
        case .spanish:
            "Esto está en español. Para saber cómo se dice en inglés, captúralo con ⌃⌥C."
        }
    }
}
