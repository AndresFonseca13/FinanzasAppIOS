import Foundation
import Observation

// MARK: - Shared structs

/// Temporary holder used between ViewModel and ConfirmView.
/// Category/Wallet are resolved by the ViewModel on @MainActor.
struct ExtractedTransaction {
    var tipo: TransactionType
    var monto: Double
    var descripcion: String
    var categoria: Category?
    var billetera: Wallet?
    var fecha: Date
    var nota: String
    var confianza: Double
    var interpretacion: String
}

/// Raw primitive result returned by the service (all Sendable — no SwiftData objects).
struct RawAIResult: Sendable {
    var tipo: String
    var monto: Double
    var descripcion: String
    var categoria: String    // raw string from AI — resolved by ViewModel
    var billetera: String    // raw string from AI — resolved by ViewModel
    var fecha: String        // "yyyy-MM-dd"
    var nota: String
    var confianza: Double
    var interpretacion: String
}

// MARK: - AI Transaction Service
// Intentionally NOT @MainActor — the network call runs freely on the
// cooperative thread pool, avoiding iOS 26 simulator URLSession/main-actor hang.

@Observable
final class AITransactionService {
    // State properties — always mutated on main actor via MainActor.run
    @MainActor var error: String?
    @MainActor var lastRawResponse: String = ""

    // Custom URLSession — resource timeout prevents indefinite hangs
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest  = 20
        config.timeoutIntervalForResource = 45
        return URLSession(configuration: config)
    }()

    // MARK: - Main entry point
    // Takes only Sendable types (String) — no SwiftData objects cross actor boundary.
    // systemPrompt is pre-built by the ViewModel on @MainActor.

    func extract(
        text: String,
        systemPrompt: String,
        apiKey: String
    ) async -> RawAIResult? {

        let trimmedKey = apiKey.trimmingCharacters(in: .whitespaces)
        guard !trimmedKey.isEmpty else {
            await MainActor.run { self.error = "No hay API key configurada. Ve a Ajustes → Inteligencia Artificial." }
            return nil
        }

        await MainActor.run { self.error = nil; self.lastRawResponse = "" }

        let urlStr = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(trimmedKey)"
        guard let url = URL(string: urlStr) else {
            await MainActor.run { self.error = "URL de API inválida." }
            return nil
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let body = buildRequestBody(text: text, systemPrompt: systemPrompt)
            let bodyData = try JSONSerialization.data(withJSONObject: body)
            request.httpBody = bodyData

            print("[AI] ▶︎ Sending request (\(bodyData.count) bytes)")
            print("[AI] Body preview: \(String(data: bodyData, encoding: .utf8)?.prefix(200) ?? "?")")

            // Runs on cooperative thread pool — no main actor dependency
            let (data, response) = try await session.data(for: request)

            print("[AI] ◀︎ Response received (\(data.count) bytes)")

            guard let http = response as? HTTPURLResponse else {
                await MainActor.run { self.error = "Error de conexión inesperado." }
                return nil
            }

            let rawStr = String(data: data, encoding: .utf8) ?? ""
            await MainActor.run { self.lastRawResponse = String(rawStr.prefix(1000)) }
            print("[AI] Status: \(http.statusCode)")
            print("[AI] Raw: \(rawStr.prefix(400))")

            guard http.statusCode == 200 else {
                let msg: String
                switch http.statusCode {
                case 400:      msg = "Solicitud inválida (\(http.statusCode))."
                case 401, 403: msg = "API key inválida o sin permisos."
                case 429:      msg = "Límite de solicitudes alcanzado. Espera un momento."
                case 500...:   msg = "Error del servidor (\(http.statusCode))."
                default:       msg = "Error HTTP \(http.statusCode)."
                }
                await MainActor.run { self.error = msg }
                return nil
            }

            // Parse Gemini envelope
            let json      = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let parts     = ((json?["candidates"] as? [[String: Any]])?.first?["content"] as? [String: Any])?["parts"] as? [[String: Any]]
            let textStr   = parts?.first?["text"] as? String

            print("[AI] Extracted text: \(textStr?.prefix(300) ?? "nil")")

            guard
                let textStr,
                let jsonData = textStr.data(using: .utf8),
                let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any]
            else {
                await MainActor.run { self.error = "Respuesta inesperada de la IA. Intenta de nuevo." }
                return nil
            }

            print("[AI] Parsed JSON: \(parsed)")

            return parseRaw(parsed)

        } catch let urlError as URLError {
            print("[AI] URLError: \(urlError.code.rawValue) — \(urlError.localizedDescription)")
            let msg: String
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost:
                msg = "Sin conexión a internet."
            case .timedOut:
                msg = "Tiempo de espera agotado. Intenta de nuevo."
            default:
                msg = "Error de red (\(urlError.code.rawValue))"
            }
            await MainActor.run { self.error = msg }
            return nil
        } catch {
            print("[AI] Unexpected error: \(error)")
            await MainActor.run { self.error = "Error: \(error.localizedDescription)" }
            return nil
        }
    }

    // MARK: - Private Helpers

    private func buildRequestBody(text: String, systemPrompt: String) -> [String: Any] {
        let schema: [String: Any] = [
            "type": "object",
            "properties": [
                "tipo":           ["type": "string", "enum": ["gasto", "ingreso"]],
                "monto":          ["type": "number"],
                "descripcion":    ["type": "string"],
                "categoria":      ["type": "string"],
                "billetera":      ["type": "string"],
                "fecha":          ["type": "string"],
                "nota":           ["type": "string"],
                "confianza":      ["type": "number"],
                "interpretacion": ["type": "string"]
            ],
            "required": ["tipo", "monto", "descripcion", "confianza", "interpretacion"]
        ]
        return [
            "system_instruction": ["parts": [["text": systemPrompt]]],
            "contents": [["role": "user", "parts": [["text": text]]]],
            "generationConfig": [
                "response_mime_type": "application/json",
                "response_schema":    schema,
                "thinkingConfig":     ["thinkingBudget": 0]
            ] as [String: Any]
        ]
    }

    private func parseRaw(_ json: [String: Any]) -> RawAIResult? {
        let monto = json["monto"] as? Double ?? (json["monto"] as? Int).map(Double.init) ?? 0
        guard monto > 0 else { return nil }

        return RawAIResult(
            tipo:          (json["tipo"]          as? String ?? "gasto").lowercased(),
            monto:         monto,
            descripcion:   (json["descripcion"]   as? String ?? "Transacción").trimmingCharacters(in: .whitespaces),
            categoria:     (json["categoria"]     as? String ?? "").lowercased().trimmingCharacters(in: .whitespaces),
            billetera:     (json["billetera"]     as? String ?? "").lowercased().trimmingCharacters(in: .whitespaces),
            fecha:         (json["fecha"]         as? String ?? "").trimmingCharacters(in: .whitespaces),
            nota:          (json["nota"]          as? String ?? "").trimmingCharacters(in: .whitespaces),
            confianza:     max(0, min(1, json["confianza"] as? Double ?? 0.5)),
            interpretacion:(json["interpretacion"] as? String ?? "Transacción registrada").trimmingCharacters(in: .whitespaces)
        )
    }
}
