import SwiftUI

extension EnvironmentValues {
    /// Mueve lo justo el texto de alrededor para que se vea la vista con ese id.
    @Entry var revealInScroll: @MainActor (AnyHashable) -> Void = { _ in }
}

/// Un `ScrollView` en el que algo que se abre dentro puede pedir que se vea: la
/// explicación de una palabra de la última línea saldría escondida.
struct RevealingScrollView<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView { content }
                .environment(\.revealInScroll) { id in
                    withAnimation(.easeOut(duration: 0.18)) { proxy.scrollTo(id) }
                }
        }
    }
}
