import SwiftUI

@main
struct HorsFluxApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("--hf-reel-fixture") && !arguments.contains("--hf-start-on-launcher") {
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
                    Text("Depuis l’accueil d’un réseau, glisse depuis le bord gauche pour revenir ici.")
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
        ZStack {
            BrowserView(controller: controller)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(!controller.reelBlocked)
                .accessibilityHidden(controller.reelBlocked)
                .accessibilityAction(named: Text("Revenir")) { controller.goBack() }

            if controller.reelBlocked { reelBlocker }
        }
        .overlay(alignment: .topLeading) {
            if controller.showsBackButton && !keyboardVisible && !controller.reelBlocked {
                Button { controller.goBack() } label: {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(uiColor: .label))
                        .frame(width: 32, height: 32)
                        .background(Color(uiColor: .secondarySystemBackground), in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Revenir")
                .accessibilityIdentifier("browser-back")
                .padding(.leading, 4)
                .padding(.top, 2)
            }
        }
        .toolbar(.hidden, for: .navigationBar, .bottomBar)
        .navigationBarBackButtonHidden(true)
        .onAppear { controller.onExit = { [dismiss] in dismiss() } }
        .onDisappear { controller.onExit = nil }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardVisible = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardVisible = false }
        .alert("Hors Flux", isPresented: showsNotice, presenting: controller.notice) { notice in
            switch notice.action {
            case .retry: Button("Réessayer") { controller.reload() }
            case .safari(let url): Button("Ouvrir Safari") { openURL(url) }
            case .settings:
                Button("Ouvrir les réglages") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            case nil: EmptyView()
            }
            Button("Fermer", role: .cancel) {}
        } message: { notice in
            Text(notice.message)
        }
    }

    private var showsNotice: Binding<Bool> {
        Binding(get: { controller.notice != nil }, set: { if !$0 { controller.notice = nil } })
    }

    private var reelBlocker: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 16) {
                    Text("Un seul Reel à la fois").font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Button("Revenir") { controller.returnToReelOrigin() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                }
                .frame(maxWidth: .infinity, minHeight: max(0, geometry.size.height - 48))
                .padding(24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemBackground))
        }
    }

}
