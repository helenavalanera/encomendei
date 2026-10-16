import AppKit
import SwiftUI
import TrackingCore

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var parcels: [Parcel] = []
    @Published var message: String?
    @Published var loading: Set<UUID> = []
    @Published private(set) var hasToken = false
    private let store: ParcelStore
    private let keyStore: APIKeyStore
    private var apiToken: String?
    private var pendingRetries: [UUID: Int] = [:]
    private var deferredRefresh: Set<UUID> = []

    init() throws {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ).appendingPathComponent("EncomendasBar-17TRACK-0.5-Limpo", isDirectory: true)
        store = try ParcelStore(fileURL: support.appendingPathComponent("encomendas.json"))
        keyStore = try APIKeyStore(fileURL: support.appendingPathComponent("17track-api-key.txt"))
        for var parcel in store.parcels where parcel.selectedCarrierCode == 101332 && parcel.carrier == "expresso padrão" {
            parcel.carrier = "Shopee Express Brasil (SPX)"
            try store.upsert(parcel)
        }
        parcels = store.parcels
        apiToken = try keyStore.read()
        hasToken = apiToken != nil
    }

    func add(title: String, code: String, carrier: CarrierInfo?) {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let number = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !name.isEmpty, !number.isEmpty else { message = "Informe nome e código de rastreio."; return }
        guard !parcels.contains(where: { $0.trackingCode == number }) else { message = "Este código já foi cadastrado."; return }
        let guessed = CarrierGuess.from(code: number)
        let choice = carrier ?? (guessed == nil ? nil : CarrierCatalog.find(code: 2151))
        var parcel = Parcel(title: name, carrier: choice?.name ?? "A identificar", trackingCode: number,
                            trackingURL: choice?.code == 2151 ? (TrackingLink.correiosURL(for: number) ?? choice?.websiteURL) : choice?.websiteURL)
        parcel.selectedCarrierCode = choice?.code
        parcel.carrierCode = choice?.code
        parcel.lookupMessage = hasToken ? "Aguardando consulta" : "Configure a chave 17TRACK para buscar atualizações"
        save(parcel)
        if hasToken { refresh(parcel.id) }
    }

    @discardableResult
    func updateParcel(_ id: UUID, title: String, code: String, carrier: CarrierInfo?) -> Bool {
        guard var parcel = parcels.first(where: { $0.id == id }) else { return false }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let number = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !name.isEmpty, !number.isEmpty else { message = "Informe nome e código de rastreio."; return false }
        guard !parcels.contains(where: { $0.id != id && $0.trackingCode == number }) else {
            message = "Este código já foi cadastrado."
            return false
        }
        let changedTracking = number != parcel.trackingCode || carrier?.code != parcel.selectedCarrierCode
        parcel.title = name
        guard changedTracking else { return save(parcel) }
        parcel.trackingCode = number
        parcel.selectedCarrierCode = carrier?.code
        parcel.carrierCode = carrier?.code
        parcel.carrier = carrier?.name ?? "A identificar"
        parcel.trackingURL = carrier?.code == 2151 ? (TrackingLink.correiosURL(for: number) ?? carrier?.websiteURL) : carrier?.websiteURL
        parcel.seventeenTrackRegistered = nil
        parcel.lastCheckedAt = nil
        parcel.phase = .awaiting
        parcel.lastEvent = ""
        parcel.lastEventAt = nil
        parcel.location = ""
        parcel.estimatedDelivery = nil
        parcel.lookupMessage = hasToken ? "Consultando o código atualizado…" : "Configure a chave 17TRACK para buscar atualizações"
        pendingRetries[id] = nil
        guard save(parcel) else { return false }
        if hasToken {
            if loading.contains(id) { deferredRefresh.insert(id) }
            else { refresh(id) }
        }
        return true
    }

    func remove(_ id: UUID) {
        do { try store.remove(id: id); parcels = store.parcels }
        catch { message = error.localizedDescription }
    }

    func setToken(_ token: String) {
        let previous = apiToken
        let cleaned = token.trimmingCharacters(in: .whitespacesAndNewlines)
        do { try keyStore.save(cleaned) }
        catch { message = "Não foi possível salvar a chave: \(error.localizedDescription)"; return }
        apiToken = cleaned.isEmpty ? nil : cleaned
        hasToken = apiToken != nil
        if !cleaned.isEmpty && cleaned != previous {
            for var parcel in parcels {
                parcel.seventeenTrackRegistered = nil
                parcel.carrierCode = parcel.selectedCarrierCode
                save(parcel)
            }
        }
        message = hasToken ? "Chave salva. Consultando as encomendas…" : "Chave removida."
        if hasToken { refreshAll(force: true) }
    }

    func refreshAll(force: Bool = false) {
        guard hasToken else { return }
        if force { pendingRetries.removeAll() }
        for parcel in parcels where !parcel.trackingCode.isEmpty && parcel.phase != .delivered {
            if force || parcel.seventeenTrackRegistered != true || parcel.lastCheckedAt == nil || Date().timeIntervalSince(parcel.lastCheckedAt!) > 10_800 {
                if loading.contains(parcel.id) {
                    if force { deferredRefresh.insert(parcel.id) }
                } else { refresh(parcel.id) }
            }
        }
    }

    func refresh(_ id: UUID) {
        guard hasToken, !loading.contains(id), let parcel = parcels.first(where: { $0.id == id }),
              let token = apiToken else { return }
        loading.insert(id)
        Task {
            do {
                var carrierCode = parcel.selectedCarrierCode ?? parcel.carrierCode
                if parcel.seventeenTrackRegistered != true {
                    carrierCode = try await TrackingClient.register(code: parcel.trackingCode,
                                                                    carrierCode: parcel.selectedCarrierCode,
                                                                    token: token)
                    guard apiToken == token, var registered = parcels.first(where: { $0.id == id }),
                          registered.trackingCode == parcel.trackingCode,
                          registered.selectedCarrierCode == parcel.selectedCarrierCode else { finishRefresh(id); return }
                    registered.seventeenTrackRegistered = true
                    registered.carrierCode = carrierCode
                    registered.lookupMessage = "Código aceito. Buscando movimentações…"
                    save(registered)
                }
                let result = try await TrackingClient.fetch(code: parcel.trackingCode, carrierCode: carrierCode, token: token)
                guard apiToken == token else { finishRefresh(id); return }
                guard var current = parcels.first(where: { $0.id == id }),
                      current.trackingCode == parcel.trackingCode,
                      current.selectedCarrierCode == parcel.selectedCarrierCode else { finishRefresh(id); return }
                current.carrier = result.carrier ?? current.carrier
                current.carrierCode = result.carrierCode ?? current.carrierCode
                if result.hasTrackingData {
                    current.phase = result.phase
                    current.lastEvent = result.lastEvent ?? ""
                    current.lastEventAt = result.lastEventAt
                    current.location = result.location ?? ""
                    current.estimatedDelivery = result.estimatedDelivery
                    pendingRetries[id] = nil
                }
                current.lastCheckedAt = .now
                current.updatedAt = .now
                current.lookupMessage = result.statusMessage
                save(current)
                if !result.hasTrackingData { schedulePendingRetry(id) }
            } catch {
                guard apiToken == token else { finishRefresh(id); return }
                guard var current = parcels.first(where: { $0.id == id }),
                      current.trackingCode == parcel.trackingCode,
                      current.selectedCarrierCode == parcel.selectedCarrierCode else { finishRefresh(id); return }
                current.lookupMessage = error.localizedDescription
                current.lastCheckedAt = .now
                if case TrackingError.notRegistered = error { current.seventeenTrackRegistered = false }
                save(current)
            }
            finishRefresh(id)
            if loading.isEmpty && message == "Chave salva. Consultando as encomendas…" { message = nil }
        }
    }

    private func finishRefresh(_ id: UUID) {
        loading.remove(id)
        if deferredRefresh.remove(id) != nil { refresh(id) }
    }

    private func schedulePendingRetry(_ id: UUID) {
        guard let parcel = parcels.first(where: { $0.id == id }) else { return }
        let trackingCode = parcel.trackingCode
        let selectedCarrierCode = parcel.selectedCarrierCode
        let attempt = pendingRetries[id, default: 0]
        let delays: [TimeInterval] = [25, 90, 240]
        guard attempt < delays.count else { return }
        pendingRetries[id] = attempt + 1
        Task {
            try? await Task.sleep(for: .seconds(delays[attempt]))
            guard parcels.contains(where: { $0.id == id && $0.trackingCode == trackingCode && $0.selectedCarrierCode == selectedCarrierCode }), hasToken else { return }
            refresh(id)
        }
    }

    @discardableResult
    private func save(_ parcel: Parcel) -> Bool {
        do { try store.upsert(parcel); parcels = store.parcels; return true }
        catch { message = error.localizedDescription; return false }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var model: AppModel!
    private var timer: Timer?
    private var outsideMonitor: Any?
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        installEditMenu()
        do { model = try AppModel() }
        catch { NSAlert(error: error).runModal(); NSApp.terminate(nil); return }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let iconURL = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "png"),
           let icon = NSImage(contentsOf: iconURL) {
            icon.size = NSSize(width: 24, height: 16)
            icon.isTemplate = true
            statusItem.button?.image = icon
        } else {
            statusItem.button?.image = NSImage(systemSymbolName: "shippingbox.fill", accessibilityDescription: "Encomendas")
        }
        statusItem.button?.toolTip = "Encomendas"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopover)
        popover = NSPopover()
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 380, height: 530)
        popover.contentViewController = NSHostingController(rootView: DashboardView(model: model))
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            DispatchQueue.main.async { self?.popover?.performClose(nil) }
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.modifierFlags.contains(.control), !event.modifierFlags.contains(.command),
                  let letter = event.charactersIgnoringModifiers?.lowercased() else { return event }
            let action: Selector?
            switch letter {
            case "c": action = #selector(NSText.copy(_:))
            case "v": action = #selector(NSText.paste(_:))
            case "x": action = #selector(NSText.cut(_:))
            case "a": action = #selector(NSText.selectAll(_:))
            default: action = nil
            }
            guard let action, NSApp.sendAction(action, to: nil, from: nil) else { return event }
            return nil
        }
        timer = Timer.scheduledTimer(timeInterval: 10_800, target: self, selector: #selector(refreshTimer), userInfo: nil, repeats: true)
        model.refreshAll()
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown { popover.performClose(nil) }
        else { popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY); model.refreshAll() }
    }

    @objc private func refreshTimer() { model.refreshAll() }

    func applicationWillTerminate(_ notification: Notification) {
        if let outsideMonitor { NSEvent.removeMonitor(outsideMonitor) }
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
    }

    private func installEditMenu() {
        let main = NSMenu()
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Editar")
        edit.addItem(withTitle: "Desfazer", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(NSMenuItem.separator())
        edit.addItem(withTitle: "Recortar", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copiar", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Colar", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Selecionar tudo", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }
}

struct DashboardView: View {
    @ObservedObject var model: AppModel
    @State private var showingAdd = false
    @State private var showingSettings = false
    private let secondary = Color.primary.opacity(0.10)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ENCOMENDAS").font(.system(size: 10, weight: .bold, design: .rounded)).tracking(2).foregroundStyle(.secondary)
                    Text("No caminho").font(.system(size: 23, weight: .bold, design: .rounded)).foregroundStyle(.primary)
                }
                Spacer()
                Text("\(model.parcels.filter { $0.phase != .delivered }.count)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .frame(width: 38, height: 38)
                    .background(Circle().stroke(Color.primary.opacity(0.25), lineWidth: 3))
            }
            HStack(spacing: 8) {
                Button { showingAdd = true } label: { Label("Adicionar", systemImage: "plus") }
                    .buttonStyle(PillButtonStyle(tint: Color(nsColor: .labelColor), foreground: Color(nsColor: .windowBackgroundColor)))
                Button { model.refreshAll(force: true) } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(PillButtonStyle(tint: secondary, foreground: .primary))
                    .help("Consultar encomendas agora")
                Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                    .buttonStyle(PillButtonStyle(tint: secondary, foreground: .primary))
                    .help("Configurar rastreio")
                Spacer()
                Button("Sair") { NSApp.terminate(nil) }
                    .buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            if let message = model.message {
                Text(message).font(.system(size: 11)).foregroundStyle(.orange).lineLimit(3)
                    .onTapGesture { model.message = nil }
            }
            ScrollView {
                LazyVStack(spacing: 9) {
                    if model.parcels.isEmpty {
                        EmptyViewCard(hasToken: model.hasToken)
                    } else {
                        ForEach(model.parcels.sorted(by: parcelSort)) { parcel in
                            ParcelCard(parcel: parcel, loading: model.loading.contains(parcel.id), onRefresh: { model.refresh(parcel.id) }, onRemove: { model.remove(parcel.id) }, onSave: { model.updateParcel(parcel.id, title: $0, code: $1, carrier: $2) })
                        }
                    }
                }
            }
            Text(model.hasToken ? "v0.7.2 · 17TRACK · consultas a cada 3 h" : "v0.7.2 · Configure a chave 17TRACK para receber eventos")
                .font(.system(size: 10)).foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 380, height: 530)
        .modifier(ControlCenterSurface())
        .sheet(isPresented: $showingAdd) { AddParcelView { name, code, carrier in model.add(title: name, code: code, carrier: carrier); showingAdd = false } }
        .sheet(isPresented: $showingSettings) { SettingsView(hasToken: model.hasToken) { model.setToken($0); showingSettings = false } }
    }

    private func parcelSort(_ a: Parcel, _ b: Parcel) -> Bool {
        if a.phase == .delivered { return false }
        if b.phase == .delivered { return true }
        return (a.estimatedDelivery ?? .distantFuture) < (b.estimatedDelivery ?? .distantFuture)
    }
}

private struct ControlCenterSurface: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: .rect(cornerRadius: 22))
        } else {
            content.background(PopoverVisualEffect().clipShape(RoundedRectangle(cornerRadius: 22)))
        }
    }
}

private struct PopoverVisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) { }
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
            Image(systemName: "shippingbox").font(.system(size: 28)).foregroundStyle(.secondary)
            Text("Nenhuma encomenda ainda").font(.headline).foregroundStyle(.primary)
            Text("Adicione só o nome e o código. \(hasToken ? "A consulta começa em seguida." : "Depois, configure a fonte de rastreio.")")
                .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(28)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.primary.opacity(0.06)))
    }
}

struct ParcelCard: View {
    let parcel: Parcel
    let loading: Bool
    let onRefresh: () -> Void
    let onRemove: () -> Void
    let onSave: (String, String, CarrierInfo?) -> Bool
    @State private var showingEdit = false
    @State private var showingDelete = false
    @State private var loadingSince: Date?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.13), lineWidth: 4)
                Circle().trim(from: 0, to: progress).stroke(carrierTint, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
                CarrierIconView(carrier: CarrierCatalog.find(code: parcel.selectedCarrierCode ?? parcel.carrierCode), tint: carrierTint)
            }.frame(width: 35, height: 35)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(parcel.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.primary).lineLimit(1)
                        .onTapGesture(count: 2) { showingEdit = true }
                    Spacer()
                    if canMarkReceived {
                        Button(action: onRemove) {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 16)).foregroundStyle(.green)
                        }.buttonStyle(.plain).help("Recebi. Remover da lista")
                    }
                    Button { showingEdit = true } label: {
                        Image(systemName: "pencil").font(.system(size: 11)).foregroundStyle(.secondary)
                    }.buttonStyle(.plain).help("Editar encomenda")
                    Menu {
                        Button("Editar nome, código e transportadora…") { showingEdit = true }
                        Button("Consultar agora", action: onRefresh)
                        if let url = parcel.trackingURL ?? TrackingLink.correiosURL(for: parcel.trackingCode) {
                            Button("Site da transportadora") { NSWorkspace.shared.open(url) }
                        }
                        if let url = CarrierCatalog.trackingPage(for: parcel.trackingCode) {
                            Button("Rastrear na 17TRACK") { NSWorkspace.shared.open(url) }
                        }
                        if let url = CarrierCatalog.externalTracker(for: parcel.selectedCarrierCode ?? parcel.carrierCode) {
                            Button("Rastrear na 4Tracking") { NSWorkspace.shared.open(url) }
                        }
                        Divider()
                        Button("Excluir…", role: .destructive) { showingDelete = true }
                    } label: { Image(systemName: "ellipsis").foregroundStyle(.secondary) }.menuStyle(.borderlessButton).frame(width: 24)
                }
                Text(statusLine)
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(accent)
                Text(parcel.carrier.isEmpty ? "Transportadora a identificar" : parcel.carrier)
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                if !parcel.lastEvent.isEmpty {
                    Text(parcel.lastEventAt.map { "Último evento · \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "Último evento")
                        .font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                    Text(parcel.lastEvent).font(.system(size: 11)).foregroundStyle(.primary).lineLimit(3)
                }
                if !parcel.location.isEmpty { Label(parcel.location, systemImage: "mappin").font(.system(size: 10)).foregroundStyle(.secondary) }
                if let estimate = parcel.estimatedDelivery {
                    Label("Previsão: \(estimate.formatted(date: .abbreviated, time: .omitted))", systemImage: "calendar")
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                if canMarkReceived {
                    Text(parcel.phase == .delivered ? "Recebeu? Toque no ✓ para remover da lista." : "Chegou? Toque no ✓ para remover da lista.")
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                if loading {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text("Consultando a 17TRACK… \(elapsedSeconds(at: context.date)) s")
                        }
                    }
                    .font(.system(size: 10)).foregroundStyle(.secondary)
                } else if parcel.lookupMessage != "Dados da 17TRACK" {
                    Text(parcel.lookupMessage ?? "Aguardando consulta")
                    .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(3)
                }
                Text(parcel.trackingCode).font(.system(size: 10, design: .monospaced)).foregroundStyle(.tertiary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 15).fill(Color.primary.opacity(0.07)))
        .sheet(isPresented: $showingEdit) { EditParcelView(parcel: parcel, onSave: onSave) }
        .confirmationDialog("Excluir esta encomenda?", isPresented: $showingDelete) {
            Button("Excluir", role: .destructive, action: onRemove)
        }
        .onAppear { if loading && loadingSince == nil { loadingSince = .now } }
        .onChange(of: loading) { isLoading in loadingSince = isLoading ? .now : nil }
    }

    private var statusLine: String {
        switch parcel.phase {
        case .delivered, .outForDelivery, .availableForPickup:
            return parcel.phase.rawValue
        default:
            guard parcel.estimatedDelivery != nil else { return parcel.phase.rawValue }
            return "\(parcel.phase.rawValue) · \(parcel.timingDescription())"
        }
    }

    private var canMarkReceived: Bool {
        parcel.phase == .delivered || parcel.phase == .outForDelivery
    }

    private func elapsedSeconds(at date: Date) -> Int {
        guard let loadingSince else { return 0 }
        return max(0, Int(date.timeIntervalSince(loadingSince)))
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
    private var carrierTint: Color {
        let colors: [Color] = [.cyan, .mint, .blue, .purple, .orange, .pink, .teal]
        guard let code = parcel.selectedCarrierCode ?? parcel.carrierCode else { return accent }
        return colors[abs(code) % colors.count]
    }
}

@MainActor
struct CarrierIconView: View {
    let carrier: CarrierInfo?
    let tint: Color
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image).resizable().scaledToFit().padding(3)
            } else if let carrier {
                Text(String(carrier.name.prefix(1))).font(.system(size: 13, weight: .bold)).foregroundStyle(tint)
            } else {
                Image(systemName: "shippingbox.fill").font(.system(size: 13)).foregroundStyle(tint)
            }
        }
        .frame(width: 27, height: 27)
        .task(id: carrier?.code) {
            image = nil
            guard let url = carrier?.iconURL else { return }
            guard let (data, _) = try? await URLSession.shared.data(from: url), data.count < 500_000 else { return }
            image = NSImage(data: data)
        }
    }
}

struct CarrierSearchPicker: View {
    @Binding var selection: CarrierInfo?
    @State private var query: String
    @State private var showResults = false

    init(selection: Binding<CarrierInfo?>) {
        _selection = selection
        _query = State(initialValue: selection.wrappedValue?.name ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                TextField("Buscar transportadora ou país", text: $query)
                    .onChange(of: query) { value in
                        if value != selection?.name {
                            selection = nil
                            if !value.isEmpty { showResults = true }
                        }
                    }
                    .onSubmit {
                        if let first = CarrierCatalog.search(query).first { choose(first) }
                    }
                Button { showResults.toggle() } label: {
                    Image(systemName: "chevron.down").frame(width: 18)
                }.buttonStyle(.plain)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 9).fill(.quaternary))

            if showResults {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        Button {
                            selection = nil
                            query = ""
                            showResults = false
                        } label: {
                            Label("Detectar automaticamente", systemImage: "sparkle.magnifyingglass")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        ForEach(CarrierCatalog.search(query).prefix(30)) { carrier in
                            Button { choose(carrier) } label: {
                                HStack {
                                    Text(carrier.name)
                                    Spacer()
                                    Text(carrier.country).foregroundStyle(.secondary)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(7)
                }
                .frame(height: 170)
                .background(RoundedRectangle(cornerRadius: 9).fill(.quaternary))
            }
            Text(selection == nil ? "Detecção automática pela 17TRACK" : "A escolha será enviada à API da 17TRACK.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func choose(_ carrier: CarrierInfo) {
        selection = carrier
        query = carrier.name
        showResults = false
    }
}

struct EditParcelView: View {
    let onSave: (String, String, CarrierInfo?) -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var code: String
    @State private var carrier: CarrierInfo?
    @State private var errorMessage: String?

    init(parcel: Parcel, onSave: @escaping (String, String, CarrierInfo?) -> Bool) {
        _name = State(initialValue: parcel.title)
        _code = State(initialValue: parcel.trackingCode)
        _carrier = State(initialValue: CarrierCatalog.find(code: parcel.selectedCarrierCode))
        self.onSave = onSave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Editar encomenda").font(.title2.bold())
            Text("Alterar o código ou a transportadora inicia uma nova consulta na 17TRACK.")
                .font(.caption).foregroundStyle(.secondary)
            TextField("Nome da encomenda", text: $name)
                .onSubmit(save)
            TextField("Código de rastreio", text: $code)
                .onSubmit(save)
            CarrierSearchPicker(selection: $carrier)
            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(.red)
            }
            HStack {
                Button("Cancelar") { dismiss() }
                Spacer()
                Button("Salvar", action: save)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 370)
    }

    private func save() {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let number = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !cleaned.isEmpty, !number.isEmpty else { return }
        if onSave(cleaned, number, carrier) { dismiss() }
        else { errorMessage = "Não foi possível salvar. Confira se o código já está cadastrado." }
    }
}

struct AddParcelView: View {
    let onSave: (String, String, CarrierInfo?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var code = ""
    @State private var carrier: CarrierInfo?
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Nova encomenda").font(.title2.bold())
            Text("Informe nome e código. Se souber a transportadora, selecione para orientar a consulta.")
                .font(.caption).foregroundStyle(.secondary)
            TextField("Nome da encomenda", text: $name)
            TextField("Código de rastreio", text: $code)
            CarrierSearchPicker(selection: $carrier)
            HStack { Button("Cancelar") { dismiss() }; Spacer(); Button("Adicionar") { onSave(name, code, carrier) }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
        }.padding(20).frame(width: 370)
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
            Text("A 17TRACK concede 200 rastreios gratuitos, uma vez, para contas novas. O app registra cada código e depois consulta os eventos sem gastar outra unidade. Alguns códigos exigem dados extras.")
                .font(.caption).foregroundStyle(.secondary)
            Link("Criar conta de API e obter chave 17TRACK ↗", destination: URL(string: "https://api.17track.net/")!)
                .font(.caption)
            SecureField(hasToken ? "Chave já configurada" : "Chave de API 17TRACK", text: $token)
            Text("Cole aqui a chave da API 17TRACK. Ela fica em um arquivo local da sua conta do Mac. Os códigos são enviados à 17TRACK para consulta.")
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
