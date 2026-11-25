import SwiftUI

@main
struct HorsFluxApp: App {
    var body: some Scene {
        WindowGroup { HomeView() }
    }
}

struct HomeView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Ouvrir un réseau") {
                    ForEach(Platform.allCases) { platform in
                        NavigationLink {
                            BrowserScreen(platform: platform)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(platform.title)
                                    if let subtitle = platform.subtitle {
                                        Text(subtitle).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            } icon: {
                                Image(systemName: platform.icon)
                            }
                        }
                    }
                }
                Section("V1 · Navigation filtrée") {
                    Text("Retrouve l’accueil Instagram, tes messages et les vidéos YouTube habituelles. Les boutons Reels et Shorts sont masqués.")
                    Text("Le flux Reels est bloqué. Un lien Shorts précis s’ouvre dans le lecteur vidéo classique.")
                    Text("Snapchat : conversations uniquement, sans Spotlight, Stories ni découverte. La connexion dans ce navigateur reste à vérifier.")
                    Text("Connecte-toi sur les pages officielles. Le nom Hors Flux est provisoire.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .navigationTitle("Hors Flux")
        }
    }
}

struct BrowserScreen: View {
    @StateObject private var controller: BrowserController
    @Environment(\.openURL) private var openURL

    init(platform: Platform) {
        // Ignore the prototype's saved feed-off switches, including existing true values.
        // Keep the same persistent WebKit store and app identifier when updating the device.
        _controller = StateObject(wrappedValue: BrowserController(platform: platform, settings: FilterSettings()))
    }

    var body: some View {
        VStack(spacing: 0) {
            if let notice = controller.notice {
                VStack(alignment: .leading, spacing: 10) {
                    Text(notice).font(.callout)
                    HStack {
                        Button("Retour au réseau") { controller.open(controller.platform.home) }
                        if let external = controller.externalURL {
                            Button("Ouvrir Safari") { openURL(external) }
                        }
                    }
                    .font(.callout.weight(.medium))
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.regularMaterial)
            }
            BrowserView(controller: controller)
        }
        .navigationTitle(controller.platform.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                Button { controller.webView.goBack() } label: {
                    Label("Page précédente", systemImage: "chevron.left")
                }
                Spacer()
                Button { controller.open(controller.platform.home) } label: {
                    Label("Accueil du réseau", systemImage: "house")
                }
                Spacer()
                Button { controller.notice = nil; controller.webView.reload() } label: {
                    Label("Recharger", systemImage: "arrow.clockwise")
                }
            }
        }
    }
}
