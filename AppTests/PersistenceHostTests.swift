import Testing
@testable import Parla

/// La app anfitriona de `make test-app` es la app de verdad: si abriera la base
/// real, los tests correrían sobre los datos del usuario.
@Test func laAppAnfitrionaDeLosTestsNoAbreLaBaseReal() {
    #expect(Persistence.isRunningTests)
    #expect(Persistence.container.configurations.allSatisfy { $0.isStoredInMemoryOnly })
}
