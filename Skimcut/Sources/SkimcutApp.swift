import SwiftUI

@main
struct SkimcutApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("--hf-reel-fixture") {
                if arguments.contains("--hf-start-on-launcher") {
                    HomeView()
                } else {
                    NavigationStack { BrowserScreen(platform: .instagram) }
                }
            } else {
                LaunchingHomeView()
            }
            #else
            LaunchingHomeView()
            #endif
        }
    }
}

struct HomeView: View {
    var greetingInProgress = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var path: [Platform] = []

    private let paper = Color(red: 245.0 / 255, green: 243.0 / 255, blue: 237.0 / 255)
    private let ink = Color(red: 27.0 / 255, green: 21.0 / 255, blue: 54.0 / 255)

    private var colorScheme: ColorScheme? {
        if greetingInProgress { return .dark }
        return path.isEmpty ? .light : nil
    }

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { geometry in
                let stacks = dynamicTypeSize.isAccessibilitySize || geometry.size.width < 350
                let layout = stacks
                    ? AnyLayout(VStackLayout(spacing: 14))
                    : AnyLayout(HStackLayout(spacing: 14))

                ScrollView {
                    VStack(spacing: 36) {
                        HomeMascot()
                            .opacity(greetingInProgress ? 0 : 1)
                            .background {
                                if greetingInProgress {
                                    GeometryReader { mascot in
                                        Color.clear.preference(
                                            key: HomeMascotFrameKey.self,
                                            value: mascot.frame(in: .global)
                                        )
                                    }
                                }
                            }
                            .accessibilityHidden(true)

                        layout {
                            networkLink(.instagram, mark: "InstagramMark")
                            networkLink(.youtube, mark: "YouTubeMark")
                        }
                    }
                    .frame(maxWidth: 380)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background(paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Platform.self) { platform in
                BrowserScreen(platform: platform)
            }
        }
        .preferredColorScheme(colorScheme)
    }

    private func networkLink(_ platform: Platform, mark: String) -> some View {
        NavigationLink(value: platform) {
            VStack(spacing: 12) {
                Image(mark)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
                Text(platform.title)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(NetworkButtonStyle())
    }
}

struct HomeMascot: View {
    static let markSize: CGFloat = 63
    static let tileSize: CGFloat = 88
    static let radius: CGFloat = 26
    static let ink = Color(red: 27.0 / 255, green: 21.0 / 255, blue: 54.0 / 255)

    var body: some View {
        Image("LaunchMascot")
            .resizable()
            .frame(width: Self.markSize, height: Self.markSize)
            .frame(width: Self.tileSize, height: Self.tileSize)
            .background(Self.ink, in: RoundedRectangle(cornerRadius: Self.radius))
    }
}

struct HomeMascotFrameKey: PreferenceKey {
    static let defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        value = nextValue() ?? value
    }
}

private struct NetworkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let outline = RoundedRectangle(cornerRadius: 24)
        return configuration.label
            .font(.headline)
            .padding(.vertical, 20)
            .padding(.horizontal, 14)
            .frame(minHeight: 126)
            .background {
                outline
                    .fill(configuration.isPressed
                        ? Color(red: 0.93, green: 0.91, blue: 0.86)
                        : Color(red: 1, green: 0.996, blue: 0.98))
                    .overlay {
                        outline.strokeBorder(Color(red: 0.88, green: 0.86, blue: 0.82), lineWidth: 1)
                    }
            }
            .contentShape(outline)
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
        .alert("Skimcut", isPresented: showsNotice, presenting: controller.notice) { notice in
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
                Text("Un seul Reel à la fois")
                    .font(.title2.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, minHeight: max(0, geometry.size.height - 48))
                    .padding(24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemBackground))
        }
    }

}
