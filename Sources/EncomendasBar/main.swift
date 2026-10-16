import AppKit
import SwiftUI
import TrackingCore

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var parcels: [Parcel] = []
    @Published var message: String?
    @Published var needsSubscription = false
    @Published var loading: Set<UUID> = []
    @Published private(set) var hasToken = false
    private let store: ParcelStore
    private let keyStore: APIKeyStore
    private var apiToken: String?

    init() throws {
        store = try ParcelStore()
        keyStore = try APIKeyStore()
        parcels = store.parcels
        apiToken = try keyStore.read()
        hasToken = apiToken != nil
    }

    func add(title: String, code: String) {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let number = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !name.isEmpty, !number.isEmpty else { message = "Informe nome e código de rastreio."; return }
        guard !parcels.contains(where: { $0.trackingCode == number }) else { message = "Este código já foi cadastrado."; return }
        var parcel = Parcel(title: name, carrier: CarrierGuess.from(code: number) ?? "A identificar", trackingCode: number)
        parcel.lookupMessage = hasToken ? "Aguardando consulta" : "Configure a chave Ship24 para buscar atualizações"
        save(parcel)
        if hasToken { refresh(parcel.id) }
    }

    func rename(_ id: UUID, to title: String) {
        guard var parcel = parcels.first(where: { $0.id == id }) else { return }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        parcel.title = name
        save(parcel)
    }

    func remove(_ id: UUID) {
        do { try store.remove(id: id); parcels = store.parcels }
        catch { message = error.localizedDescription }
    }

    func setToken(_ token: String) {
        let previous = apiToken
        let cleaned = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.isEmpty || cleaned.hasPrefix("apik_") else {
            message = "Cole a chave de API Ship24, que começa com apik_. A senha da conta não funciona aqui."
            return
        }
        do { try keyStore.save(cleaned) }
        catch { message = "Não foi possível salvar a chave: \(error.localizedDescription)"; return }
        apiToken = cleaned.isEmpty ? nil : cleaned
        hasToken = apiToken != nil
        needsSubscription = false
        if !cleaned.isEmpty && cleaned != previous {
            for var parcel in parcels { parcel.ship24TrackerId = nil; save(parcel) }
        }
        message = hasToken ? "Chave salva. Consultando as encomendas…" : "Chave removida."
        if hasToken { refreshAll(force: true) }
    }

    func refreshAll(force: Bool = false) {
        guard hasToken else { return }
        for parcel in parcels where !parcel.trackingCode.isEmpty && parcel.phase != .delivered {
            if force || parcel.ship24TrackerId == nil || parcel.lastCheckedAt == nil || Date().timeIntervalSince(parcel.lastCheckedAt!) > 10_800 {
                refresh(parcel.id)
            }
        }
    }

    func refresh(_ id: UUID) {
        guard hasToken, !loading.contains(id), let parcel = parcels.first(where: { $0.id == id }),
              let token = apiToken else { return }
        loading.insert(id)
        Task {
            do {
                let result = try await TrackingClient.fetch(code: parcel.trackingCode, trackerId: parcel.ship24TrackerId, token: token)
                guard apiToken == token else { loading.remove(id); return }
                guard var current = parcels.first(where: { $0.id == id }), current.trackingCode == parcel.trackingCode else { loading.remove(id); return }
                current.carrier = result.carrier ?? current.carrier
                current.ship24TrackerId = result.trackerId
                current.phase = result.phase
                current.lastEvent = result.lastEvent ?? ""
                current.location = result.location ?? ""
                current.estimatedDelivery = result.estimatedDelivery
                current.lastCheckedAt = .now
                current.updatedAt = .now
                current.lookupMessage = result.statusMessage
                needsSubscription = false
                save(current)
            } catch {
                guard apiToken == token else { loading.remove(id); return }
                guard var current = parcels.first(where: { $0.id == id }) else { loading.remove(id); return }
                current.lookupMessage = error.localizedDescription
                current.lastCheckedAt = .now
                save(current)
                if case TrackingError.subscriptionRequired = error {
                    needsSubscription = true
                    message = "Falta ativar o plano Ship24 para esta API."
                }
            }
            loading.remove(id)
        }
    }

    private func save(_ parcel: Parcel) {
        do { try store.upsert(parcel); parcels = store.parcels }
        catch { message = error.localizedDescription }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var model: AppModel!
    private var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        do { model = try AppModel() }
        catch { NSAlert(error: error).runModal(); NSApp.terminate(nil); return }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "shippingbox.fill", accessibilityDescription: "Encomendas")
        statusItem.button?.toolTip = "Encomendas"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopover)
        popover = NSPopover()
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 380, height: 530)
        popover.contentViewController = NSHostingController(rootView: DashboardView(model: model))
        timer = Timer.scheduledTimer(timeInterval: 10_800, target: self, selector: #selector(refreshTimer), userInfo: nil, repeats: true)
        model.refreshAll()
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown { popover.performClose(nil) }
        else { popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY); model.refreshAll() }
    }

    @objc private func refreshTimer() { model.refreshAll() }
}

struct DashboardView: View {
    @ObservedObject var model: AppModel
    @State private var showingAdd = false
    @State private var showingSettings = false
    private let panel = Color(red: 0.08, green: 0.09, blue: 0.11)
    private let secondary = Color(red: 0.14, green: 0.15, blue: 0.18)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ENCOMENDAS").font(.system(size: 10, weight: .bold, design: .rounded)).tracking(2).foregroundStyle(.white.opacity(0.52))
                    Text("No caminho").font(.system(size: 23, weight: .bold, design: .rounded)).foregroundStyle(.white)
                }
                Spacer()
                Text("\(model.parcels.filter { $0.phase != .delivered }.count)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().stroke(.white.opacity(0.28), lineWidth: 3))
            }
            HStack(spacing: 8) {
                Button { showingAdd = true } label: { Label("Adicionar", systemImage: "plus") }
                    .buttonStyle(PillButtonStyle(tint: .white, foreground: panel))
                Button { model.refreshAll(force: true) } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(PillButtonStyle(tint: secondary, foreground: .white))
                    .help("Consultar encomendas agora")
                Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                    .buttonStyle(PillButtonStyle(tint: secondary, foreground: .white))
                    .help("Configurar rastreio")
                Spacer()
                Button("Sair") { NSApp.terminate(nil) }
                    .buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(.white.opacity(0.55))
            }
            if let message = model.message {
                Text(message).font(.system(size: 11)).foregroundStyle(.orange).lineLimit(3)
                    .onTapGesture { model.message = nil }
            }
            if model.needsSubscription {
                Link("Ativar plano gratuito da API Ship24 ↗", destination: URL(string: "https://dashboard.ship24.com/general/subscriptions")!)
                    .font(.system(size: 11, weight: .semibold))
            }
            ScrollView {
                LazyVStack(spacing: 9) {
                    if model.parcels.isEmpty {
                        EmptyViewCard(hasToken: model.hasToken)
                    } else {
                        ForEach(model.parcels.sorted(by: parcelSort)) { parcel in
                            ParcelCard(parcel: parcel, loading: model.loading.contains(parcel.id), onRefresh: { model.refresh(parcel.id) }, onRemove: { model.remove(parcel.id) }, onRename: { model.rename(parcel.id, to: $0) })
                        }
                    }
                }
            }
            Text(model.hasToken ? "v0.4 · Ship24 · consultas a cada 3 h" : "v0.4 · Configure a chave Ship24 para receber eventos")
                .font(.system(size: 10)).foregroundStyle(.white.opacity(0.45))
        }
        .padding(16)
        .frame(width: 380, height: 530)
        .background(panel)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingAdd) { AddParcelView { name, code in model.add(title: name, code: code); showingAdd = false } }
        .sheet(isPresented: $showingSettings) { SettingsView(hasToken: model.hasToken) { model.setToken($0); showingSettings = false } }
    }

    private func parcelSort(_ a: Parcel, _ b: Parcel) -> Bool {
        if a.phase == .delivered { return false }
        if b.phase == .delivered { return true }
        return (a.estimatedDelivery ?? .distantFuture) < (b.estimatedDelivery ?? .distantFuture)
    }
}

struct PillButtonStyle: ButtonStyle {
    let tint: Color
    let foreground: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 12, weight: .semibold))
            .foregroundStyle(foreground).padding(.horizontal, 12).frame(height: 29)
            .background(Capsule().fill(tint.opacity(configuration.isPressed ? 0.7 : 1)))
    }
}

struct EmptyViewCard: View {
    let hasToken: Bool
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "shippingbox").font(.system(size: 28)).foregroundStyle(.white.opacity(0.55))
            Text("Nenhuma encomenda ainda").font(.headline).foregroundStyle(.white)
            Text("Adicione só o nome e o código. \(hasToken ? "A consulta começa em seguida." : "Depois, configure a fonte de rastreio.")")
                .font(.caption).foregroundStyle(.white.opacity(0.55)).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(28)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.06)))
    }
}

struct ParcelCard: View {
    let parcel: Parcel
    let loading: Bool
    let onRefresh: () -> Void
    let onRemove: () -> Void
    let onRename: (String) -> Void
    @State private var showingRename = false
    @State private var showingDelete = false
    @State private var name = ""

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().stroke(.white.opacity(0.12), lineWidth: 4)
                Circle().trim(from: 0, to: progress).stroke(accent, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
                Image(systemName: parcel.phase == .delivered ? "checkmark" : "shippingbox.fill").font(.system(size: 13)).foregroundStyle(accent)
            }.frame(width: 35, height: 35)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(parcel.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                    Spacer()
                    Menu {
                        Button("Renomear…") { name = parcel.title; showingRename = true }
                        Button("Consultar agora", action: onRefresh)
                        if let url = parcel.trackingURL ?? TrackingLink.correiosURL(for: parcel.trackingCode) {
                            Button("Abrir rastreio") { NSWorkspace.shared.open(url) }
                        }
                        Divider()
                        Button("Excluir…", role: .destructive) { showingDelete = true }
                    } label: { Image(systemName: "ellipsis").foregroundStyle(.white.opacity(0.55)) }.menuStyle(.borderlessButton).frame(width: 24)
                }
                Text("\(parcel.phase.rawValue) · \(parcel.timingDescription())")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(accent)
                Text(parcel.carrier.isEmpty ? "Transportadora a identificar" : parcel.carrier)
                    .font(.system(size: 11)).foregroundStyle(.white.opacity(0.62))
                if !parcel.lastEvent.isEmpty { Text(parcel.lastEvent).font(.system(size: 11)).foregroundStyle(.white.opacity(0.82)).lineLimit(2) }
                if !parcel.location.isEmpty { Label(parcel.location, systemImage: "mappin").font(.system(size: 10)).foregroundStyle(.white.opacity(0.55)) }
                Text(loading ? "Consultando…" : (parcel.lookupMessage ?? "Aguardando consulta"))
                    .font(.system(size: 10)).foregroundStyle(.white.opacity(0.4)).lineLimit(3)
                Text(parcel.trackingCode).font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.35))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 15).fill(Color.white.opacity(0.07)))
        .alert("Renomear encomenda", isPresented: $showingRename) {
            TextField("Nome", text: $name)
            Button("Salvar") { onRename(name) }
            Button("Cancelar", role: .cancel) { }
        }
        .confirmationDialog("Excluir esta encomenda?", isPresented: $showingDelete) {
            Button("Excluir", role: .destructive, action: onRemove)
        }
    }

    private var accent: Color {
        switch parcel.phase {
        case .delivered: .green
        case .outForDelivery: .mint
        case .availableForPickup: .mint
        case .attention: .orange
        case .inTransit: .cyan
        case .awaiting: .gray
        }
    }
    private var progress: CGFloat {
        switch parcel.phase {
        case .awaiting: 0.18
        case .inTransit: 0.55
        case .outForDelivery: 0.85
        case .availableForPickup: 0.85
        case .delivered: 1
        case .attention: 0.55
        }
    }
}

struct AddParcelView: View {
    let onSave: (String, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var code = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Nova encomenda").font(.title2.bold())
            Text("Só precisamos do nome e do código. A transportadora e os eventos serão buscados quando a fonte estiver conectada.")
                .font(.caption).foregroundStyle(.secondary)
            TextField("Nome da encomenda", text: $name)
            TextField("Código de rastreio", text: $code)
            HStack { Button("Cancelar") { dismiss() }; Spacer(); Button("Adicionar") { onSave(name, code) }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
        }.padding(20).frame(width: 340)
    }
}

struct SettingsView: View {
    let hasToken: Bool
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var token = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Fonte de rastreio").font(.title2.bold())
            Text("Ative o plano gratuito Tracking API e Webhook (por encomenda), com até 10 novas encomendas por mês. A chave sozinha não ativa o plano. Algumas transportadoras podem exigir dados extras.")
                .font(.caption).foregroundStyle(.secondary)
            Link("Ativar plano na Ship24 ↗", destination: URL(string: "https://dashboard.ship24.com/general/subscriptions")!)
                .font(.caption)
            Link("Obter chave da API ↗", destination: URL(string: "https://dashboard.ship24.com/integrations/api-keys")!)
                .font(.caption)
            SecureField(hasToken ? "Chave já configurada" : "Chave de API Ship24", text: $token)
            Text("Cole aqui a chave que começa com apik_. Ela fica em um arquivo local acessível só pela sua conta do Mac. O código da encomenda é enviado à Ship24 para consulta.")
                .font(.caption2).foregroundStyle(.secondary)
            HStack {
                if hasToken { Button("Remover chave", role: .destructive) { onSave("") } }
                Spacer()
                Button("Cancelar") { dismiss() }
                Button("Salvar") { onSave(token) }.disabled(token.isEmpty)
            }
        }.padding(20).frame(width: 370)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
