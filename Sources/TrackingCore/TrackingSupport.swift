import Foundation

public enum TrackingError: LocalizedError {
    case invalidResponse
    case provider(String)
    case subscriptionRequired

    public var errorDescription: String? {
        switch self {
        case .invalidResponse: "Resposta de rastreio inválida"
        case .provider(let message): message
        case .subscriptionRequired: "Ative o plano Ship24 Tracking API e Webhook (por encomenda) para consultar."
        }
    }
}

public enum CarrierGuess {
    public static func from(code: String) -> String? {
        TrackingLink.correiosURL(for: code) == nil ? nil : "Correios (formato do código)"
    }
}
