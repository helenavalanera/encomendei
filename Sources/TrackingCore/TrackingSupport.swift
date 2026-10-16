import Foundation

public enum TrackingError: LocalizedError {
    case invalidResponse
    case provider(String)
    case notRegistered

    public var errorDescription: String? {
        switch self {
        case .invalidResponse: "Resposta de rastreio inválida"
        case .provider(let message): message
        case .notRegistered: "Código ainda não registrado na 17TRACK; tente atualizar novamente."
        }
    }
}

public enum CarrierGuess {
    public static func from(code: String) -> String? {
        TrackingLink.correiosURL(for: code) == nil ? nil : "Correios (formato do código)"
    }
}
