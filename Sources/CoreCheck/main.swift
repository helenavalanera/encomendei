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
print("Verificações concluídas.")

let sample = """
{"code":0,"data":{"accepted":[{"number":"AA123456789BR","carrier":190012,"track_info":{"latest_status":{"status":"OutForDelivery"},"latest_event":{"description":"Saiu para entrega","location":"São Paulo, SP"},"time_metrics":{"estimated_delivery_date":{"to":"2026-10-17T18:00:00Z"}},"tracking":{"providers":[{"provider":{"name":"Correios"}}]}}}],"rejected":[]}}
"""
let result = try TrackingResult.parse17Track(Data(sample.utf8))
precondition(result.carrier == "Correios")
precondition(result.phase == .outForDelivery)
precondition(result.lastEvent == "Saiu para entrega")
precondition(result.location == "São Paulo, SP")
precondition(result.estimatedDelivery != nil)
