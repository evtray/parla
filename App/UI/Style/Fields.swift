import ParlaCore
import SwiftUI

/// El buscador del tema: fondo `campo`, borde `linea` (al escribir, `texto3`) y la lupa a la izquierda.
/// Con texto, una equis lo borra, como el `.searchable` al que reemplaza.
struct SearchField: View {
    let prompt: String
    @Binding var text: String
    @FocusState private var isFocused: Bool

    init(_ prompt: String, text: Binding<String>) {
        self.prompt = prompt
        _text = text
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ThemeRadius.aviso)
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .imageScale(.small)
                .foregroundStyle(Color.theme(.texto3))
                .accessibilityHidden(true)
            TextField(text: $text, prompt: Text(prompt).foregroundStyle(Color.theme(.texto3))) {
                Text(prompt)
            }
            .textFieldStyle(.plain)
            .foregroundStyle(Color.theme(.texto))
            .focused($isFocused)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.theme(.texto3))
                }
                .buttonStyle(.plain)
                .help("Borrar la búsqueda")
                .accessibilityLabel("Borrar la búsqueda")
            }
        }
        .font(.callout)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.theme(.campo), in: shape)
        .overlay(shape.strokeBorder(Color.theme(isFocused ? .texto3 : .linea), lineWidth: 1))
    }
}

/// Filtros en píldoras pequeñas de SF Mono; la elegida va rellena del color del texto. Reemplaza al `Picker`
/// segmentado. Si no caben en un renglón, siguen en el de abajo.
struct FilterPills<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value

    init(_ options: [(value: Value, label: String)], selection: Binding<Value>) {
        self.options = options
        _selection = selection
    }

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                FilterPill(label: option.label, isSelected: option.value == selection) {
                    selection = option.value
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

private struct FilterPill: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.figure(.callout))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .foregroundStyle(Color.theme(ink))
                .background(isSelected ? Color.theme(.texto) : .clear, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.theme(isSelected ? .texto : .lineaFuerte), lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var ink: ThemeToken {
        if isSelected { return .fondo }
        return isHovered ? .texto : .texto2
    }
}
