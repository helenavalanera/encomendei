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
let keyFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("ship24-api-key.txt")
let keyStore = try APIKeyStore(fileURL: keyFile)
let initialKey = try keyStore.read()
precondition(initialKey == nil)
try keyStore.save("apik_example")
let savedKey = try keyStore.read()
precondition(savedKey == "apik_example")
let attributes = try FileManager.default.attributesOfItem(atPath: keyFile.path)
precondition((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
try keyStore.save("")
let removedKey = try keyStore.read()
precondition(removedKey == nil)
let sample = """
{"data":{"trackings":[{"tracker":{"trackerId":"26148317-7502-d3ac-44a9-546d240ac0dd","trackingNumber":"AA123456789BR","courierCode":["correios"]},"shipment":{"statusMilestone":"out_for_delivery","delivery":{"estimatedDeliveryDate":"2026-10-17T18:00:00"}},"events":[{"status":"Saiu para entrega","location":"São Paulo, SP","courierCode":"correios","statusMilestone":"out_for_delivery"}]}]}}
"""
let result = try Ship24Result.parse(Data(sample.utf8))
precondition(result.trackerId == "26148317-7502-d3ac-44a9-546d240ac0dd")
precondition(result.carrier == "Correios")
precondition(result.phase == .outForDelivery)
precondition(result.lastEvent == "Saiu para entrega")
precondition(result.location == "São Paulo, SP")
precondition(result.estimatedDelivery != nil)
let pickup = """
{"data":{"trackings":[{"tracker":{"trackerId":"pickup-id"},"shipment":{"statusMilestone":"available_for_pickup"},"events":[]}]}}
"""
let pickupResult = try Ship24Result.parse(Data(pickup.utf8))
precondition(pickupResult.phase == .availableForPickup)
let error = """
{"errors":[{"code":"invalid_tracking_number","message":"Invalid tracking number"}],"data":null}
"""
do {
    _ = try Ship24Result.parse(Data(error.utf8))
    preconditionFailure("Erro de API não identificado")
} catch TrackingError.provider(let message) {
    precondition(message == "Invalid tracking number")
}
print("Verificações concluídas.")
