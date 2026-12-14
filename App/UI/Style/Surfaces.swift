import ParlaCore
import SwiftUI

extension View {
    /// Un recuadro del tema: fondo `tarjeta` y borde de 1 pt `linea`, sin sombra. El relleno de adentro lo pone
    /// quien lo usa.
    func box(radius: CGFloat = ThemeRadius.recuadro, fill: ThemeToken = .tarjeta) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        return background(Color.theme(fill), in: shape)
            .overlay(shape.strokeBorder(Color.theme(.linea), lineWidth: 1))
    }
}

extension View {
    /// El campo de texto del tema: sin marco del sistema, fondo `campo` y borde de 1 pt `linea`.
    func themedField() -> some View {
        let shape = RoundedRectangle(cornerRadius: ThemeRadius.aviso)
        return textFieldStyle(.plain)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.theme(.campo), in: shape)
            .overlay(shape.strokeBorder(Color.theme(.linea), lineWidth: 1))
    }
}

/// Etiqueta de sección: SF Mono pequeña, peso medio, en MAYÚSCULAS, con aire entre letras y en el gris más tenue.
struct SectionLabel: View {
    let text: String
    /// 0,08 em de la letra de `.caption2` (10 pt en la Mac); crece con ella.
    @ScaledMetric(relativeTo: .caption2) private var tracking = 0.8

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text.uppercased())
            .font(.label)
            .tracking(tracking)
            .foregroundStyle(Color.theme(.texto3))
            .accessibilityAddTraits(.isHeader)
    }
}

/// Una franja con borde de 1 pt y texto, sin fondo de color, para avisos arriba de una vista. La de peligro,
/// para errores, lleva la letra y el borde rojos; lo de la derecha (un botón) queda pegado al borde.
struct Banner<Trailing: View>: View {
    enum Tone { case normal, danger }

    let tone: Tone
    let systemImage: String?
    let content: AnyView
    let trailing: Trailing

    init(tone: Tone = .normal, systemImage: String? = nil,
         @ViewBuilder content: () -> some View, @ViewBuilder trailing: () -> Trailing) {
        self.tone = tone
        self.systemImage = systemImage
        self.content = AnyView(content())
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let systemImage {
                Image(systemName: systemImage)
            }
            content
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .font(.callout)
        .foregroundStyle(Color.theme(tone == .danger ? .peligro : .texto))
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .overlay(
            RoundedRectangle(cornerRadius: ThemeRadius.aviso)
                .strokeBorder(Color.theme(tone == .danger ? .bordePeligro : .lineaFuerte), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
    }
}

extension Banner where Trailing == EmptyView {
    init(tone: Tone = .normal, systemImage: String? = nil, @ViewBuilder content: () -> some View) {
        self.init(tone: tone, systemImage: systemImage, content: content) { EmptyView() }
    }
}

/// Un estado vacío: una línea en el gris más tenue, en lugar de `ContentUnavailableView`.
struct EmptyLine: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .foregroundStyle(Color.theme(.texto3))
            .padding(16)
    }
}
