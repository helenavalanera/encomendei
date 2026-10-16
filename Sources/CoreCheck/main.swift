import Foundation
import TrackingCore

let calendar = Calendar(identifier: .gregorian)
let today = calendar.startOfDay(for: .now)
let parcel = Parcel(title: "Livro", carrier: "Correios", estimatedDelivery: today)
precondition(parcel.timingDescription(relativeTo: today, calendar: calendar) == "Prevista para hoje")
precondition(TrackingLink.validated("javascript:alert(1)") == nil)
precondition(TrackingLink.correiosURL(for: "AA123456789BR")?.host == "rastreamento.correios.com.br")
precondition(TrackingLink.correiosURL(for: "123") == nil)
let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("encomendas.json")
let store = try ParcelStore(fileURL: file)
try store.upsert(parcel)
let reloaded = try ParcelStore(fileURL: file)
precondition(reloaded.parcels == [parcel])
try store.remove(id: parcel.id)
let emptied = try ParcelStore(fileURL: file)
precondition(emptied.parcels.isEmpty)
let keyFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("17track-api-key.txt")
let keyStore = try APIKeyStore(fileURL: keyFile)
let initialKey = try keyStore.read()
precondition(initialKey == nil)
try keyStore.save("example-api-key")
let savedKey = try keyStore.read()
precondition(savedKey == "example-api-key")
let attributes = try FileManager.default.attributesOfItem(atPath: keyFile.path)
precondition((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
try keyStore.save("")
let removedKey = try keyStore.read()
precondition(removedKey == nil)
let registration = """
{"code":0,"data":{"accepted":[{"number":"AA123456789BR","carrier":190012}],"rejected":[]}}
"""
let carrierCode = try TrackingResult.parseRegistration(Data(registration.utf8))
precondition(carrierCode == 190012)
let details = """
{"code":0,"data":{"accepted":[{"number":"AA123456789BR","carrier":190012,"track_info":{"latest_status":{"status":"OutForDelivery"},"latest_event":{"description":"Saiu para entrega","location":"São Paulo, SP"},"time_metrics":{"estimated_delivery_date":{"to":"2026-10-17T18:00:00Z"}},"tracking":{"providers":[{"provider":{"name":"Correios"}}]}}}],"rejected":[]}}
"""
let result = try TrackingResult.parseDetails(Data(details.utf8))
precondition(result.carrier == "Correios")
precondition(result.carrierCode == 190012)
precondition(result.phase == .outForDelivery)
precondition(result.lastEvent == "Saiu para entrega")
precondition(result.location == "São Paulo, SP")
precondition(result.estimatedDelivery != nil)
precondition(CarrierCatalog.featured.count == 30)
precondition(Set(CarrierCatalog.featured.map(\.code)).count == 30)
precondition(CarrierCatalog.find(code: 2151)?.name == "Correios Brazil")
precondition(CarrierCatalog.search("jadlog").first?.code == 101052)
precondition(CarrierCatalog.search("Shopee Express").first?.code == 101332)
precondition(CarrierCatalog.externalTracker(for: 101332)?.host == "www.4tracking.net")
precondition(CarrierCatalog.externalTracker(for: 2151) == nil)
precondition(CarrierCatalog.featured.allSatisfy { $0.websiteURL != nil })
precondition(CarrierCatalog.trackingPage(for: "AA123456789BR")?.query?.contains("AA123456789BR") == true)
let eventWithDate = """
{"code":0,"data":{"accepted":[{"number":"AA123456789BR","carrier":2151,"track_info":{"latest_status":{"status":"InTransit"},"latest_event":{"time_iso":"2026-10-16T09:45:00-03:00","description":"Objeto em trânsito","location":"São Paulo, SP"}}}],"rejected":[]}}
"""
let dated = try TrackingResult.parseDetails(Data(eventWithDate.utf8))
precondition(dated.hasTrackingData)
precondition(dated.lastEventAt != nil)
precondition(dated.lastEvent == "Objeto em trânsito")
let providerFallback = """
{"code":0,"data":{"accepted":[{"number":"AA123456789BR","carrier":2151,"track_info":{"latest_status":{"status":"InTransit"},"tracking":{"providers":[{"provider":{"name":"Correios"},"events":[{"time_utc":"2026-10-15T12:00:00Z","description":"Evento anterior"},{"time_utc":"2026-10-16T12:00:00Z","description":"Evento mais recente"}]}]}}}],"rejected":[]}}
"""
let fallback = try TrackingResult.parseDetails(Data(providerFallback.utf8))
precondition(fallback.lastEvent == "Evento mais recente")
var legacy = try JSONSerialization.jsonObject(with: JSONEncoder().encode(parcel)) as! [String: Any]
legacy.removeValue(forKey: "lastEventAt")
legacy.removeValue(forKey: "selectedCarrierCode")
let migrated = try JSONDecoder().decode(Parcel.self, from: JSONSerialization.data(withJSONObject: legacy))
precondition(migrated.lastEventAt == nil && migrated.selectedCarrierCode == nil)
var renamed = migrated
renamed.title = "Nome atualizado"
try store.upsert(renamed)
let renamedStore = try ParcelStore(fileURL: file)
precondition(renamedStore.parcels.first?.title == "Nome atualizado")
let pickup = """
{"code":0,"data":{"accepted":[{"number":"AA123456789BR","carrier":190012,"track_info":{"latest_status":{"status":"AvailableForPickup"}}}],"rejected":[]}}
"""
let pickupResult = try TrackingResult.parseDetails(Data(pickup.utf8))
precondition(pickupResult.phase == .availableForPickup)
let error = """
{"code":0,"data":{"accepted":[],"rejected":[{"number":"1234","carrier":0,"error":{"code":-18010012,"message":"The format of '1234' is invalid."}}]}}
"""
do {
    _ = try TrackingResult.parseRegistration(Data(error.utf8))
    preconditionFailure("Erro de API não identificado")
} catch TrackingError.provider(let message) {
    precondition(message == "The format of '1234' is invalid.")
}
print("Verificações concluídas.")
