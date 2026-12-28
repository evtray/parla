import Foundation
import SwiftData

/// Contenedor único de la app.
///
/// Vive aquí y no colgado de una vista: cuando `AppState.store` se asignaba
/// desde un `.task` del menú de la barra, quedaba en `nil` y `store?.save(...)`
/// se convertía en un no-op silencioso — la tarjeta se pintaba y se perdía.
enum Persistence {
    static let container: ModelContainer = {
        do {
            // Un test alojado arranca la app de verdad: jamás debe abrir los
            // datos reales del usuario.
            if isRunningTests {
                return try makeContainer(ModelConfiguration(isStoredInMemoryOnly: true))
            }
            return try makeContainer()
        } catch {
            fatalError("No se pudo abrir la base de datos local: \(error)")
        }
    }()

    /// Verdadero cuando la app corre como anfitriona de `make test-app`.
    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// La única forma de abrir la base. Los tests de migración pasan por aquí
    /// para probar el mismo camino que la app.
    static func makeContainer(_ configuration: ModelConfiguration = ModelConfiguration())
        throws -> ModelContainer {
        try ModelContainer(for: StoredCard.self, Notebook.self, NotebookLine.self, StoredExpression.self,
                           NoteRecord.self, ErrorRecord.self, DictionaryWord.self,
                           StudyItem.self, StudyExample.self, StudyReview.self,
                           configurations: configuration)
    }
}
