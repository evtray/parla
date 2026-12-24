/// Elige la sugerencia que más probablemente quería Edwin.
public enum Suggestion {
    /// La primera que sale de **quitar una letra** o de **cambiar dos letras
    /// seguidas de sitio**; si ninguna, la primera del sistema. Así «quiereo» da
    /// «quiero» aunque el sistema ponga antes «quieres» (visto el 2-dic-2026).
    public static func best(for word: String, guesses: [String]) -> String? {
        let typed = Array(word.lowercased())
        return guesses.first { guess in
            let g = Array(guess.lowercased())
            return isOneDeletion(of: typed, giving: g) || isAdjacentSwap(of: typed, giving: g)
        } ?? guesses.first
    }

    private static func isOneDeletion(of typed: [Character], giving guess: [Character]) -> Bool {
        guard typed.count == guess.count + 1 else { return false }
        return typed.indices.contains { i in
            var t = typed
            t.remove(at: i)
            return t == guess
        }
    }

    private static func isAdjacentSwap(of typed: [Character], giving guess: [Character]) -> Bool {
        guard typed.count == guess.count, typed.count >= 2 else { return false }
        return (0..<(typed.count - 1)).contains { i in
            var t = typed
            t.swapAt(i, i + 1)
            return t == guess
        }
    }
}
