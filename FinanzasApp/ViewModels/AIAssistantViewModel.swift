import Foundation
import Observation

@Observable
@MainActor
final class AIAssistantViewModel {
    var inputText = ""
    var extracted: ExtractedTransaction?
    var isShowingConfirmation = false

    let service      = AITransactionService()
    let speechService = SpeechRecognitionService()

    var isLoading = false           // managed here, not in service
    var error: String?   { service.error }

    // MARK: - Analyze

    func analyze(text: String, categories: [Category], wallets: [Wallet], apiKey: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        print("[VM] analyze() — '\(trimmed.prefix(60))'")

        // isLoading managed here on @MainActor via defer — guaranteed to always reset
        isLoading = true
        defer { isLoading = false }

        // Build prompt HERE on @MainActor — safely reads SwiftData objects
        let systemPrompt = buildSystemPrompt(categories: categories, wallets: wallets)

        // Call service with only Sendable (String) values — no SwiftData crossing actor boundary
        guard let raw = await service.extract(text: trimmed, systemPrompt: systemPrompt, apiKey: apiKey) else {
            print("[VM] extract() returned nil")
            return
        }

        print("[VM] raw result — tipo:\(raw.tipo) monto:\(raw.monto) cat:'\(raw.categoria)' wallet:'\(raw.billetera)'")

        // Resolve SwiftData objects back on @MainActor
        extracted = resolve(raw, categories: categories, wallets: wallets)
        if extracted != nil {
            isShowingConfirmation = true
            print("[VM] isShowingConfirmation = true")
        } else {
            service.error = "No se pudo determinar el monto. Sé más específico."
        }
    }

    func reset() {
        extracted = nil
        isShowingConfirmation = false
        inputText = ""
        speechService.stopRecording()
    }

    // MARK: - Private

    private func buildSystemPrompt(categories: [Category], wallets: [Wallet]) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        let today      = fmt.string(from: Date())
        let catList    = categories.isEmpty ? "Ninguna" : categories.map(\.name).joined(separator: ", ")
        let walletList = wallets.isEmpty    ? "Ninguna" : wallets.map(\.name).joined(separator: ", ")

        return """
        Eres un asistente de finanzas personales para Colombia. Extrae transacciones del texto dado.

        REGLAS:
        1. Responde SOLO JSON válido.
        2. Moneda: Pesos Colombianos (COP). Montos son enteros.
        3. Jerga: "lucas/lukas"=×1000, "palo"=×1000000, "medio palo"=500000, "20 mil"=20000.
        4. Hoy: \(today). Fechas relativas: "ayer"=ayer, "anteayer"=hace 2 días, sin fecha=hoy.
        5. categoria: el más similar de la lista o "".
        6. billetera: el más similar de la lista o "".
        7. confianza: 0.0–1.0.
        8. interpretacion: frase natural en español.

        CATEGORÍAS: \(catList)
        BILLETERAS: \(walletList)
        FECHA OUTPUT: yyyy-MM-dd
        """
    }

    private func resolve(_ raw: RawAIResult, categories: [Category], wallets: [Wallet]) -> ExtractedTransaction? {
        guard raw.monto > 0 else { return nil }

        let tipo: TransactionType = raw.tipo == "ingreso" ? .ingreso : .gasto

        let catStr    = raw.categoria
        let walletStr = raw.billetera

        let categoria: Category? = catStr.isEmpty ? nil : categories.first {
            $0.name.lowercased().contains(catStr) || catStr.contains($0.name.lowercased())
        }
        let billetera: Wallet? = walletStr.isEmpty ? nil : wallets.first {
            $0.name.lowercased().contains(walletStr) || walletStr.contains($0.name.lowercased())
        }

        let dateFmt = DateFormatter()
        dateFmt.dateFormat = "yyyy-MM-dd"
        let fecha = dateFmt.date(from: raw.fecha) ?? Date()

        let desc  = raw.descripcion.isEmpty  ? "Transacción"       : raw.descripcion
        let interp = raw.interpretacion.isEmpty ? "Transacción registrada" : raw.interpretacion

        return ExtractedTransaction(
            tipo: tipo, monto: raw.monto,
            descripcion: desc, categoria: categoria, billetera: billetera,
            fecha: fecha, nota: raw.nota, confianza: raw.confianza,
            interpretacion: interp
        )
    }
}
