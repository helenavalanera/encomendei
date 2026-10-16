import AppKit
import Foundation
import TrackingCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var store: ParcelStore!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        do { store = try ParcelStore() }
        catch { showError("Não foi possível abrir as encomendas salvas: \(error.localizedDescription)"); NSApp.terminate(nil); return }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "shippingbox", accessibilityDescription: "Encomendas")
        statusItem.button?.toolTip = "Encomendas"
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let active = store.parcels.filter { $0.phase != .delivered }
        let heading = NSMenuItem(title: "Encomendas (\(active.count) ativas)", action: nil, keyEquivalent: "")
        heading.isEnabled = false
        menu.addItem(heading)
        menu.addItem(.separator())

        if store.parcels.isEmpty {
            let empty = NSMenuItem(title: "Nenhuma encomenda cadastrada", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            for parcel in store.parcels.sorted(by: sortParcels) {
                let item = NSMenuItem(title: "\(parcel.title) · \(parcel.timingDescription())", action: nil, keyEquivalent: "")
                let detail = NSMenu()
                addInfo("Origem: \(parcel.carrier)", to: detail)
                addInfo("Status: \(parcel.phase.rawValue)", to: detail)
                addInfo("Último evento: \(parcel.lastEvent.isEmpty ? "Não informado" : parcel.lastEvent)", to: detail)
                addInfo("Local: \(parcel.location.isEmpty ? "Não informado" : parcel.location)", to: detail)
                if let date = parcel.estimatedDelivery { addInfo("Previsão: \(date.formatted(date: .abbreviated, time: .omitted))", to: detail) }
                if !parcel.trackingCode.isEmpty { addInfo("Código: \(parcel.trackingCode)", to: detail) }
                addInfo("Atualizado manualmente: \(parcel.updatedAt.formatted(date: .abbreviated, time: .shortened))", to: detail)
                if let url = parcel.trackingURL ?? (parcel.carrier.localizedCaseInsensitiveContains("Correios") ? TrackingLink.correiosURL(for: parcel.trackingCode) : nil) {
                    detail.addItem(.separator())
                    let open = NSMenuItem(title: "Abrir rastreio", action: #selector(openTracking(_:)), keyEquivalent: "")
                    open.target = self
                    open.representedObject = url
                    detail.addItem(open)
                }
                detail.addItem(.separator())
                let edit = NSMenuItem(title: "Editar…", action: #selector(editParcel(_:)), keyEquivalent: "")
                edit.target = self
                edit.representedObject = parcel.id.uuidString
                detail.addItem(edit)
                let remove = NSMenuItem(title: "Excluir…", action: #selector(deleteParcel(_:)), keyEquivalent: "")
                remove.target = self
                remove.representedObject = parcel.id.uuidString
                detail.addItem(remove)
                item.submenu = detail
                menu.addItem(item)
            }
        }
        menu.addItem(.separator())
        let add = NSMenuItem(title: "Adicionar encomenda…", action: #selector(addParcel), keyEquivalent: "n")
        add.target = self
        menu.addItem(add)
        let quit = NSMenuItem(title: "Sair", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    private func sortParcels(_ a: Parcel, _ b: Parcel) -> Bool {
        if a.phase == .delivered && b.phase != .delivered { return false }
        if b.phase == .delivered && a.phase != .delivered { return true }
        switch (a.estimatedDelivery, b.estimatedDelivery) {
        case let (x?, y?): return x < y
        case (.some, .none): return true
        case (.none, .some): return false
        default: return a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
    }

    private func addInfo(_ title: String, to menu: NSMenu) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        menu.addItem(item)
    }

    @objc private func openTracking(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func addParcel() { presentEditor(existing: nil) }

    @objc private func editParcel(_ sender: NSMenuItem) {
        guard let string = sender.representedObject as? String, let id = UUID(uuidString: string), let parcel = store.parcels.first(where: { $0.id == id }) else { return }
        presentEditor(existing: parcel)
    }

    @objc private func deleteParcel(_ sender: NSMenuItem) {
        guard let string = sender.representedObject as? String, let id = UUID(uuidString: string), let parcel = store.parcels.first(where: { $0.id == id }) else { return }
        let alert = NSAlert()
        alert.messageText = "Excluir \(parcel.title)?"
        alert.informativeText = "Esta encomenda será removida do aplicativo."
        alert.addButton(withTitle: "Excluir")
        alert.addButton(withTitle: "Cancelar")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            do { try store.remove(id: id) } catch { showError(error.localizedDescription) }
        }
    }

    private func presentEditor(existing: Parcel?) {
        let form = ParcelForm(existing: existing)
        let alert = NSAlert()
        alert.messageText = existing == nil ? "Adicionar encomenda" : "Editar encomenda"
        alert.informativeText = "Os dados são preenchidos manualmente. Para Correios, o código pode gerar um link de rastreio."
        alert.accessoryView = form.view
        alert.addButton(withTitle: "Salvar")
        alert.addButton(withTitle: "Cancelar")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do { try store.upsert(try form.parcel(existing: existing)) }
        catch { showError(error.localizedDescription); presentEditor(existing: existing) }
    }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Não foi possível salvar"
        alert.informativeText = message
        alert.runModal()
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

enum FormError: LocalizedError {
    case missingTitle, invalidURL, invalidDate
    var errorDescription: String? {
        switch self {
        case .missingTitle: "Informe um nome para a encomenda."
        case .invalidURL: "Informe um link http ou https válido."
        case .invalidDate: "Use a data no formato AAAA-MM-DD."
        }
    }
}

@MainActor
final class ParcelForm {
    let view: NSView
    private let title = NSTextField()
    private let carrier = NSTextField()
    private let code = NSTextField()
    private let link = NSTextField()
    private let phase = NSPopUpButton()
    private let event = NSTextField()
    private let location = NSTextField()
    private let eta = NSTextField()

    init(existing: Parcel?) {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        func row(_ label: String, _ field: NSView) {
            let text = NSTextField(labelWithString: label)
            text.font = .systemFont(ofSize: 11)
            stack.addArrangedSubview(text)
            field.widthAnchor.constraint(equalToConstant: 390).isActive = true
            stack.addArrangedSubview(field)
        }
        title.stringValue = existing?.title ?? ""
        title.placeholderString = "Ex.: Fones de ouvido"
        carrier.stringValue = existing?.carrier ?? ""
        carrier.placeholderString = "Amazon, Mercado Livre, Anjun…"
        code.stringValue = existing?.trackingCode ?? ""
        code.placeholderString = "Opcional"
        link.stringValue = existing?.trackingURL?.absoluteString ?? ""
        link.placeholderString = "https://… (opcional)"
        phase.addItems(withTitles: DeliveryPhase.allCases.map(\.rawValue))
        phase.selectItem(withTitle: existing?.phase.rawValue ?? DeliveryPhase.awaiting.rawValue)
        event.stringValue = existing?.lastEvent ?? ""
        event.placeholderString = "Ex.: Chegou ao centro de distribuição"
        location.stringValue = existing?.location ?? ""
        location.placeholderString = "Ex.: São Paulo, SP"
        eta.stringValue = existing?.estimatedDelivery.map { Self.dateFormatter.string(from: $0) } ?? ""
        eta.placeholderString = "AAAA-MM-DD (opcional)"
        row("Nome", title)
        row("Loja ou transportadora", carrier)
        row("Código de rastreio", code)
        row("Link de rastreio", link)
        row("Status", phase)
        row("Último evento", event)
        row("Local do último evento", location)
        row("Previsão de entrega", eta)
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 390, height: 470))
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            stack.topAnchor.constraint(equalTo: container.topAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor)
        ])
        view = container
    }

    func parcel(existing: Parcel?) throws -> Parcel {
        let name = title.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw FormError.missingTitle }
        let rawURL = link.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = rawURL.isEmpty ? nil : TrackingLink.validated(rawURL)
        if !rawURL.isEmpty && url == nil { throw FormError.invalidURL }
        let rawDate = eta.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let date = rawDate.isEmpty ? nil : Self.dateFormatter.date(from: rawDate)
        if !rawDate.isEmpty && date == nil { throw FormError.invalidDate }
        return Parcel(id: existing?.id ?? UUID(), title: name, carrier: carrier.stringValue.trimmingCharacters(in: .whitespacesAndNewlines), trackingCode: code.stringValue.trimmingCharacters(in: .whitespacesAndNewlines), trackingURL: url, phase: DeliveryPhase(rawValue: phase.titleOfSelectedItem ?? "") ?? .awaiting, lastEvent: event.stringValue.trimmingCharacters(in: .whitespacesAndNewlines), location: location.stringValue.trimmingCharacters(in: .whitespacesAndNewlines), estimatedDelivery: date, updatedAt: .now)
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.isLenient = false
        return formatter
    }()
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
