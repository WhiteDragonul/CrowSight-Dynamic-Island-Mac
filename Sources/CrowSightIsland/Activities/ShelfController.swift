import AppKit
import SwiftUI

/// A temporary shelf in the notch: drop files on the island, drag them out later or AirDrop them.
/// Items are kept between launches as long as the files still exist.
@MainActor
final class ShelfController: ObservableObject {
    @Published private(set) var items: [URL] = []

    private let defaultsKey = "shelfItems"

    init() {
        let paths = UserDefaults.standard.stringArray(forKey: defaultsKey) ?? []
        items = paths.map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    func add(_ urls: [URL]) {
        let new = urls.filter { !items.contains($0) }
        guard !new.isEmpty else { return }
        withAnimation(.islandContent) { items.append(contentsOf: new) }
        save()
    }

    func remove(_ url: URL) {
        withAnimation(.islandContent) { items.removeAll { $0 == url } }
        save()
    }

    func clear() {
        withAnimation(.islandContent) { items.removeAll() }
        save()
    }

    func airDrop(_ urls: [URL]? = nil) {
        let targets = urls ?? items
        guard !targets.isEmpty, let service = NSSharingService(named: .sendViaAirDrop) else { return }
        NSApp.activate(ignoringOtherApps: true)
        service.perform(withItems: targets)
    }

    func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    func reveal(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// Reads file URLs from dropped item providers.
    func accept(_ providers: [NSItemProvider]) -> Bool {
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier("public.file-url") }
        guard !fileProviders.isEmpty else { return false }
        for provider in fileProviders {
            _ = provider.loadObject(ofClass: URL.self) { [weak self] url, _ in
                guard let url, url.isFileURL else { return }
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.add([url]) }
                }
            }
        }
        return true
    }

    private func save() {
        UserDefaults.standard.set(items.map(\.path), forKey: defaultsKey)
    }
}
