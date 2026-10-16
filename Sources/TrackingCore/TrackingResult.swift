import Foundation

public struct TrackingResult: Sendable {
    public let carrier: String?
    public let carrierCode: Int?
    public let phase: DeliveryPhase
    public let lastEvent: String?
    public let location: String?
    public let estimatedDelivery: Date?
    public let statusMessage: String

    public static func parse17Track(_ data: Data) throws -> TrackingResult {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw TrackingError.invalidResponse }
        if let code = root["code"] as? Int, code != 0 { throw TrackingError.provider("Erro \(code) do 17TRACK") }
        guard let payload = root["data"] as? [String: Any] else { throw TrackingError.invalidResponse }
        if let rejected = payload["rejected"] as? [[String: Any]], let first = rejected.first {
            let error = first["error"] as? [String: Any]
            throw TrackingError.provider(error?["message"] as? String ?? "Código não aceito pela fonte de rastreio")
        }
        guard let accepted = payload["accepted"] as? [[String: Any]], let first = accepted.first,
              let info = first["track_info"] as? [String: Any] else { throw TrackingError.invalidResponse }
        let status = ((info["latest_status"] as? [String: Any])?["status"] as? String) ?? "NotFound"
        let event = info["latest_event"] as? [String: Any]
        let metrics = info["time_metrics"] as? [String: Any]
        let estimate = metrics?["estimated_delivery_date"] as? [String: Any]
        let provider = (((info["tracking"] as? [String: Any])?["providers"] as? [[String: Any]])?.first?["provider"] as? [String: Any])
        let carrier = provider?["name"] as? String
        let phase: DeliveryPhase
        switch status.lowercased() {
        case "delivered": phase = .delivered
        case "outfordelivery": phase = .outForDelivery
        case "exception", "failedattempt", "expired", "returned", "returning": phase = .attention
        case "notfound", "inforeceived": phase = .awaiting
        default: phase = .inTransit
        }
        let dateString = (estimate?["to"] as? String) ?? (estimate?["from"] as? String)
        let date = dateString.flatMap { ISO8601DateFormatter().date(from: $0) }
        let message = status == "NotFound" ? "Ainda sem eventos; confira o código mais tarde" : "Atualizado pelo 17TRACK"
        return TrackingResult(carrier: carrier, carrierCode: first["carrier"] as? Int, phase: phase,
                              lastEvent: event?["description"] as? String,
                              location: event?["location"] as? String,
                              estimatedDelivery: date, statusMessage: message)
    }
}

public enum TrackingError: LocalizedError {
    case invalidResponse
    case provider(String)
    public var errorDescription: String? {
        switch self {
        case .invalidResponse: "Resposta de rastreio inválida"
        case .provider(let message): message
        }
    }
}

public enum CarrierGuess {
    public static func from(code: String) -> String? {
        TrackingLink.correiosURL(for: code) == nil ? nil : "Correios (formato do código)"
    }
}
