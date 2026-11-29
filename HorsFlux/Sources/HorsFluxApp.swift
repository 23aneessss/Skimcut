import SwiftUI

@main
struct HorsFluxApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--hf-reel-fixture") {
                NavigationStack { BrowserScreen(platform: .instagram) }
            } else { HomeView() }
            #else
            HomeView()
            #endif
        }
    }
}

struct HomeView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Ouvrir un réseau") {
                    ForEach(Platform.allCases.filter { $0 != .snapchat }) { platform in
                        NavigationLink {
                            if platform == .snapchat {
                                SnapchatAvailabilityScreen()
                            } else {
                                BrowserScreen(platform: platform)
                            }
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
                Section("Navigation choisie") {
                    Text("Retrouve l’accueil Instagram, tes messages et les vidéos YouTube habituelles. Les boutons Reels et Shorts sont masqués.")
                    Text("Un Reel choisi à la fois : au passage au suivant, retour à ta page précédente. Les Stories restent normales. Les Shorts YouTube sont entièrement bloqués.")
                    Text("Connecte-toi sur les pages officielles. Le nom Hors Flux est provisoire.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .navigationTitle("Hors Flux")
        }
    }
}

struct SnapchatAvailabilityScreen: View {
    var body: some View {
        ContentUnavailableView {
            Label("Connexion Snapchat indisponible", systemImage: "laptopcomputer")
        } description: {
            Text("Snapchat Web demande un navigateur sur ordinateur. Sur ce navigateur iPhone, il affiche une page promotionnelle ou refuse l’accès, même en mode bureau. Les conversations Snapchat ne sont donc pas disponibles dans cette version.")
        } actions: {
            ShareLink(item: Platform.snapchat.home) {
                Label("Partager le lien pour un ordinateur", systemImage: "square.and.arrow.up")
            }
        }
        .navigationTitle("Snapchat")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct BrowserScreen: View {
    @StateObject private var controller: BrowserController
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var keyboardVisible = false

    init(platform: Platform) {
        _controller = StateObject(wrappedValue: BrowserController(platform: platform, settings: FilterSettings()))
    }

    var body: some View {
        VStack(spacing: 0) {
            if let notice = controller.notice {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top, spacing: 8) {
                        Text(notice).font(.callout).frame(maxWidth: .infinity, alignment: .leading)
                        Button { controller.notice = nil } label: {
                            Image(systemName: "xmark").frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel("Fermer le message")
                    }
                    if let external = controller.externalURL {
                        Button("Ouvrir Safari") { openURL(external) }
                    }
                    if controller.microphoneDenied {
                        Button("Réglages du microphone") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Color(uiColor: .secondarySystemBackground))
            }
            ZStack {
                BrowserView(controller: controller)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if controller.reelBlocked { reelBlocker }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !keyboardVisible {
                VStack(spacing: 0) {
                    Divider()
                    HStack(spacing: 8) {
                        browserButton("Réseaux", icon: "square.grid.2x2") { dismiss() }
                        Spacer(minLength: 0)
                        browserButton("Page précédente", icon: "chevron.left") { controller.webView.goBack() }
                            .disabled(!controller.canGoBack)
                        Spacer(minLength: 0)
                        browserButton("Accueil du réseau", icon: "house") { controller.open(controller.platform.home) }
                        Spacer(minLength: 0)
                        browserButton("Recharger", icon: "arrow.clockwise") { controller.reload() }
                        Spacer(minLength: 0)
                        Menu {
                            Text(controller.reelProtectionActive ? "Protection d’un Reel active" : "En attente d’un Reel choisi")
                            Button("Copier l’état de la protection") { controller.copyReelDiagnostics() }
                        } label: {
                            Image(systemName: controller.reelProtectionActive ? "shield.lefthalf.filled" : "shield")
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel("Protection Reel")
                        .accessibilityValue(controller.reelProtectionActive ? "Active" : "En attente")
                        .accessibilityIdentifier("reel-protection")
                    }
                    .padding(.horizontal, 12)
                    .background(Color(uiColor: .secondarySystemBackground))
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar, .bottomBar)
        .navigationBarBackButtonHidden(true)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardVisible = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardVisible = false }
    }

    private var reelBlocker: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: "hand.raised").font(.largeTitle).accessibilityHidden(true)
                    Text("Un seul Reel à la fois").font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("Retour à la page où tu avais choisi ce Reel…")
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    Button("Revenir maintenant") { controller.returnToReelOrigin() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                }
                .frame(maxWidth: .infinity, minHeight: max(0, geometry.size.height - 48))
                .padding(24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemBackground))
        }
    }

    private func browserButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon).frame(minWidth: 44, minHeight: 44) }
            .accessibilityLabel(title)
    }
}
