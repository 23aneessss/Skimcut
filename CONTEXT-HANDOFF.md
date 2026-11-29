# Hors Flux — complete project handoff

## Diagnostic du 29 novembre — lecteur Instagram sans changement d’URL

Un essai sur le compte déjà ouvert dans le simulateur a confirmé le défaut signalé : un lecteur de Reels « Suggested » reste sur la route de conversation, avec plusieurs vidéos dans une piste `scroll-snap-type: y mandatory`, sans ancêtre `role=dialog`. Le bouclier restait « En attente ». Les tests précédents ne reproduisaient pas cette entrée sans permalien ; ils ne prouvaient donc pas le bon fonctionnement sur ce lecteur réel.

La version 0.2.2/build 4 reconnaît cette structure après une interaction de confiance, même sans identifiant de Reel. Elle conserve un jeton de session opaque uniquement en mémoire, lie la session au premier média visible et surveille le défilement de sa piste, les changements de média et le geste natif. Un lecteur apparu sans sélection reconnue est fermé par précaution. Les Stories et les commentaires restent exemptés. L’écran de blocage suspend aussi la lecture avec l’API WebKit native, puis rétablit la lecture après le retour.

Un second défaut a été observé pendant l’essai d’une vidéo publique : Instagram utilise aussi `/<profil>/reel/<clip>/`. L’ancien parseur ne reconnaissait pas cette route et restait inactif. La classification Swift, les liens et la surveillance JavaScript acceptent désormais cette forme, avec les mêmes restrictions d’hôte et de session. Des régressions de navigation et WebKit couvrent ce format.

Les fixtures supplémentaires reproduisent une entrée par bouton, sans permalien, sans rôle de dialogue et sans changement d’URL. Elles utilisent toujours un store non persistant. Les observations réelles consignées ici portent uniquement sur la structure du lecteur et l’état du garde : aucune conversation, aucun cookie ni identifiant personnel n’a été exporté. Aucun message envoyé. La validation finale du correctif sur le site connecté est en cours ; ne pas annoncer les trois parcours réels ni l’iPhone comme vérifiés. L’implémentation exacte de SocialLite iOS reste non vérifiée.


## Déploiement demandé le 29 novembre — version 0.2 sur l’iPhone

La version actuelle 0.2.0/build 2 a été recompilée, signée, installée sans désinstallation et lancée avec succès sur l’iPhone 12 Pro Max, sous `personal.horsflux.pbfncnvlal`. Le processus actif et la déclaration du microphone ont été confirmés. Le profil Xcode utilisé expire le 30 novembre à 14 h 06, heure d’Alger. Le produit est dans `/tmp/horsflux-v02-device-build/Build/Products/Debug-iphoneos/HorsFlux.app`. Aucun essai de compte, envoi de vocal ou nouvelle suite de tests n’a été effectué. Les validations fonctionnelles sur site connecté restent ouvertes. Les mentions suivantes d’absence d’installation décrivent l’état du 27 novembre avant ce déploiement.

## Version 0.2 du 27 novembre — un Reel choisi, aucun Short, navigateur compact

La dernière demande recentre le travail sur Instagram et YouTube. L’utilisateur veut regarder un premier Reel choisi depuis un message, le fil, la recherche ou une Story, puis être bloqué au passage au suivant et revenir au contexte précédent. Il a confirmé **« Stories normales, Reels limités à un seul clip »**. YouTube doit bloquer tous les Shorts, sans les convertir en vidéos ordinaires. Il a aussi signalé la place occupée par la barre supérieure et l’échec des vocaux Instagram.

Le code 0.2.0/build 2 implémente une session native d’un seul identifiant, un garde dans `Rules/reel-guard.js` injecté dans `WKContentWorld.defaultClient`, un petit hook de routes en page-world, un pont isolé vérifiant origine et frame principale, et un retour natif vers l’élément d’historique ou l’URL d’origine stockés en mémoire. Seul un clic de confiance peut créer l’intention de sélection ; une navigation JavaScript seule ne peut pas autoriser un clip. Les URLs `/reel`, `/reels`, `/tv` et les publications vidéo `/p/` explicitement identifiées sont couvertes. Les commentaires et mouvements horizontaux sont exemptés ; un changement d’identifiant, un média différent détecté ou une tentative de défilement du lecteur déclenche l’écran puis le retour après 1,2 seconde. Les Stories ne sont pas limitées.

Les routes Shorts sont désormais toutes bloquées dans Swift et JavaScript. La barre portant le nom du réseau a été supprimée ; quatre commandes compactes restent en bas et disparaissent pendant la saisie. `NSMicrophoneUsageDescription` et le delegate WebKit ont été ajoutés : demande de permission uniquement pour le microphone de la page principale Instagram sur `/direct/`, jamais d’accord automatique. L’enregistrement/envoi réels n’ont pas été vérifiés.

**25 tests réussis** dans le simulateur iPhone 16 Pro/iOS 26.5, rapport `validation/2026-11-27-single-reel-tests.json`. Une fixture interactive locale a vérifié le clic réel, le premier clip autorisé, le blocage du suivant et le retour automatique natif, sans compte ni média réel. Portrait/paysage et commandes pendant la saisie ont été contrôlés. Les variantes authentifiées Instagram, le rétablissement exact de la position, le clavier logiciel et les vocaux sur iPhone restent à vérifier. La version 0.2 est compilée pour le simulateur, pas installée sur le téléphone. Aucun compte, cookie ou message n’a été collecté. Ne pas transformer ces tests en promesse de parité SocialLite. Le nom et la planche restent provisoires.

Snapchat et ses recherches sont conservés mais son entrée est retirée du lanceur courant. Son refus dans notre configuration n’établit pas une impossibilité générale sur iPhone ; le mécanisme précis de SocialLite iOS reste inconnu. La fixture Debug `--hf-reel-fixture` utilise un store non persistant et est exclue de Release. Les sections ci-dessous sont l’historique antérieur.

## Problème Snapchat du 26 novembre — accès indisponible confirmé

Après le retour utilisateur signalant une page avec un lien vers Snapchat Web et aucune connexion utilisable, l’ouverture a été reproduite sans compte dans le WKWebView du simulateur. Le mode par défaut charge la page officielle `mobile-landing.html`. Un essai avec le mode bureau standard `WKWebpagePreferences.preferredContentMode = .desktop` atteint une page Snapchat « Browser not supported », qui précise que le service est prévu pour les ordinateurs et non les téléphones/tablettes. L’essai a été retiré du code final ; aucun user-agent personnalisé ni contournement d’authentification n’a été introduit.

Snapchat est maintenant marqué « Connexion indisponible sur iPhone ». Son entrée ouvre un écran natif expliquant la limite et proposant le partage du lien officiel pour un ordinateur, sans instancier BrowserController. Les règles expérimentales sont conservées pour une future solution compatible. **La connexion et les conversations Snapchat ne sont pas résolues.** Le code final a compilé et son écran a été vérifié dans le simulateur. Aucune installation physique, connexion à un compte ou suite de tests n’a été effectuée pendant ce diagnostic. Instagram et YouTube conservent leurs réglages. Les sections suivantes sont l’historique.

## Ajout Snapchat du 25 novembre 2026 — compilé et installé, comportement non vérifié

L’utilisateur a demandé d’arrêter les essais en cours et de travailler sur Snapchat. Il a choisi explicitement **« uniquement les conversations »**. L’énumération des plateformes, le lanceur et les filtres incluent maintenant Snapchat, avec une indication expérimentale. Le point d’entrée est `https://www.snapchat.com/web/`, avec authentification sur le domaine exact `accounts.snapchat.com`. Les filtres sont désormais sélectionnés explicitement par plateforme, au lieu de traiter tout service non Instagram comme YouTube. Les routes et entrées Spotlight, Stories, Discover, Lenses et Map sont couvertes par une première politique de blocage et un écran de retour vers les conversations pour les transitions internes.

L’utilisateur a ensuite explicitement demandé de recompiler sur son téléphone. La version incluant Snapchat a été compilée, signée, installée et lancée avec succès sur l’iPhone 12 Pro Max le 25 novembre, sous le même identifiant `personal.horsflux.pbfncnvlal`, sans désinstallation. Le processus de l’app a été confirmé après lancement. Le produit signé est dans `/tmp/horsflux-current-device-build/Build/Products/Debug-iphoneos/HorsFlux.app`.

Aucun test automatisé, essai connecté ni création de compte n’a été exécuté pour l’ajout Snapchat. Ne pas annoncer Snapchat comme fonctionnel ni reprendre les essais sans une nouvelle demande. Les quatorze tests du 23 novembre concernent le code précédent. La connexion Snapchat dans WKWebView, ses variantes DOM et les appels/captures ne sont pas vérifiés ; aucun support natif de ces médias n’a été ajouté. Les éléments ci-dessous restent l’historique antérieur.

## Reprise du 23 novembre 2026 — état actuel

**Contrainte actuelle de test : simulateur iOS sur macOS uniquement.** L’utilisateur a explicitement demandé d’arrêter toute détection/recherche de son iPhone. Ne plus rechercher, connecter ou installer sur un appareil physique sans nouvelle demande explicite. La V1 compilée et ses 14 tests réussis sont disponibles dans le simulateur « Hors Flux Test ».

**Correction produit V1 demandée après essai sur iPhone :** l’utilisateur souhaite conserver les accueils ordinaires Instagram et YouTube et commencer par supprimer les entrées Reels/Shorts. Les modes messages seuls et recherche seule du prototype ne correspondent pas à cette V1. Le code ouvre désormais Instagram sur `/`, conserve l’accueil YouTube, retire les deux interrupteurs de filtrage des accueils et ignore leurs anciennes valeurs stockées. Les règles Reels/Shorts et le store WebKit persistant sont conservés. Le masquage Instagram couvre aussi les liens de découverte hors des balises de navigation. La V1 passe 14 tests ; son accueil YouTube a été vérifié sur site réel avec des vidéos visibles et sans bouton Shorts. La version signée est prête dans `/tmp/horsflux-v1-device-build/Build/Products/Debug-iphoneos/HorsFlux.app`, sous le même identifiant physique `personal.horsflux.pbfncnvlal` pour mettre à jour sans désinstallation. Les paragraphes suivants retracent les étapes précédentes.

Le projet actif est maintenant dans `/Users/mac/Desktop/CODE/Mobile/Anti-Scroll/HorsFlux`. Le dossier de l’ancien espace de travail a été copié avec ses documents voisins ; les originaux sont conservés. Les sections datées du 22 novembre ci-dessous restent l’historique de départ.

Deux défauts ont été reproduits sur YouTube mobile dans notre WKWebView : l’onglet actuel utilise `.pivot-shorts` sans les attributs attendus, et les rayons de résultats utilisent `grid-shelf-view-model`. Deux sélecteurs CSS ciblés ont été ajoutés. Les treize tests passent, dont les sept d’origine. La recherche, la lecture publique, l’ouverture des commentaires, Retour, Recharger, les liens Shorts et les nouvelles fenêtres ont fait l’objet de contrôles sur site réel. Instagram atteint sa page officielle de connexion. Une version signée a ensuite été installée et lancée sur l’iPhone 12 Pro Max sous iOS 26.6.1 après approbation du profil développeur par l’utilisateur. Aucune connexion à un réseau social n’a été effectuée par l’agent.

Lire le [journal de validation actuel](HorsFlux/VALIDATION.md) et le [README actualisé](HorsFlux/README.md) pour les résultats précis et leurs limites. Les Reels Instagram restent tous bloqués. L’implémentation exacte de SocialLite sur iOS reste non vérifiée ; le nom et la planche visuelle restent provisoires.

Prepared November 22, 2026. This document transfers the research, decisions, prototype and outstanding work from the original chat to a new Codex project.

## User objective and working preferences

The user owns an iPhone and wants a free personal application with SocialLite-like functionality. The main purpose is to keep useful social features, particularly Instagram messages and intentional YouTube viewing, while removing Reels, Shorts and endless short-video scrolling.

The user originally requested thorough research and reverse engineering, explicitly mentioning the GitHub Reverse Engineer Anything skill, also called REA. They wanted confidence that our proposed architecture matches the mechanism used in SocialLite. They then requested a complete feature inventory, architecture, technology choices, build guide, restrictions and coding-agent instructions.

SocialLite is installed on the user's iPhone, but the paywall prevents them from trying its browsing features. The user cannot provide access to those paid screens. They became frustrated when development was made dependent on inspecting the installed app. Their latest direction is to proceed with an independent implementation using the available evidence, find an immediate practical solution, and propose an original name and visual identity.

**Continue developing the independent app. Access to paid SocialLite features is supplementary research and must not become a prerequisite again.** Keep the exact SocialLite iOS implementation marked unverified. Aim for the same useful behavior with our own code and public APIs.

The user has used both French and English, with the substantive latest discussion in French. Clear French explanations are appropriate. They prefer concrete progress and do not want repeated confirmation requests for ordinary implementation work.

## Conversation decisions and their current status

1. The target is iPhone first. Android was researched as evidence, not as the user's intended deployment platform.
2. The core personal app uses SwiftUI, WebKit, original JavaScript/CSS filters and local settings. There is no custom backend or subscription in the prototype.
3. Start with Instagram and YouTube. Other platforms and advanced controls are later milestones.
4. Native official-app shielding is a separate capability from filtering websites inside our app. Its Apple entitlements and account requirements remain a separate workstream.
5. The proposed name is **Hors Flux**. The user requested a name but has not explicitly approved this choice. Commercial name availability was not established.
6. The proposed visual board is also unapproved. The technical prototype currently uses standard native SwiftUI components and does not implement the board.
7. The initial prototype uses strict blocking for Instagram Reel routes, including Reel links received through DMs. Allowing one selected Reel while preventing the next is planned, not implemented.
8. Earlier documents briefly required direct iOS verification before coding. The assistant revised that sequencing on November 22 in response to the request for an immediate practical solution. The current build plan and agent guide were updated accordingly. This does not establish that the original exact-clone requirement has been met.

## What research actually established

### Direct Android package evidence

A SocialLite Android APK was retrieved from a public mirror. The inspected base package identifies itself as version 3.0.0, version code 256, package `com.sociallite.android`.

Its signing certificate matched the SHA-256 fingerprint published in SocialLite's own Android association file. Google's APK signature verifier reported a valid v3 signature. REA's signature reader separately reported signing and digest observations.

The base APK SHA-256 is `e4d31703d95a3a8bce82a184fae310a0a70402fc9586f71cfd530439da7097d2`.

The signer SHA-256 is `83:5C:32:7B:BF:BE:6F:4C:C5:6C:9F:63:44:30:2E:56:A3:03:C4:FF:48:EE:F4:B0:A8:71:81:2D:12:C6:65:2D`.

REA CLI 6.8.0 and headless JADX 0.7.1 were used for static inspection. There was no execution of the SocialLite APK.

Important findings include the following.

- Method `qe.a1.p` reads the Instagram setting `ig_blockReels`, conditionally builds JavaScript that hides Reels navigation with CSS and DOM styles, and injects assembled scripts through `WebView.evaluateJavascript`.
- DEX string index 139 contains the relevant Reels navigation script. It is referenced at code-unit offset `0x86f` in that method. These identifiers apply only to the inspected build.
- `assets/youtube/personal.js` hides YouTube Shorts tabs and shelves and can redirect certain Shorts URLs to regular `/watch?v=...` URLs.
- The package includes scripts explicitly described as ports of iOS Instagram or YouTube injectors, including comments, navigation, video icons and page polish.
- The Android app also declares a separate `NativeReelsBlockerService`. This service uses accessibility events, viewer resource IDs, scroll deltas and item indices, with Back actions. This is the Android native-app blocking mechanism, distinct from its embedded website filters.

The core conclusion is precise. **SocialLite actually uses CSS and JavaScript filtering inside its Android embedded browser.** This was traced in shipped code, rather than inferred from marketing.

Useful REA evidence IDs are retained in the research documents.

- Package inspection `ev_9e55d96762cb9e244b3f3923eff699b97646be07a775b1f0825a20ef815c9ffe`.
- Native accessibility event handler `ev_a74ad4ba1762d31305048d074f66cacf853ae3515bc234c1682f054981042307`.
- Embedded Instagram injector `ev_d17e9a84685f86b607f54c23c319447fc0ca3c604ef84dcaefa3b385708d9d69`.

REA was genuinely used. Installing the skill by itself would not supply the binary-analysis engines. In this chat, its CLI was used with the required JADX provider. An npm invocation supplied a compatible Node 24 runtime. The ordinary shell environment used Node 25 and displayed engine warnings during package resolution.

### iPhone evidence and its limit

Apple's metadata checked in the earlier investigation identified SocialLite iOS 3.1.5, bundle ID `social.Social-lite`, minimum iOS 17. This is a recorded research target and should not be presented as a fresh latest-version check.

The vendor describes filtered websites inside an embedded browser on iPhone, locally retained social login sessions, and a separate layer of Screen Time shielding or redirection for the official apps.

The Android package's iOS-port comments strongly support a shared architectural approach. They do not establish the exact code, selectors, native navigation treatment or settings in the current shipped iOS app.

The iPhone was locked during an attempted metadata inspection, and the user later said they could not make the app available. No inspectable iOS bundle or live SocialLite DOM was obtained. No direct iOS binary analysis succeeded.

Do not claim that our own passing WebKit tests prove SocialLite's iOS internals. Distinguish vendor documentation, Android package observations, live vendor demonstrations and our own implementation tests.

### Official social accounts checked

The links were found on SocialLite's own website.

- Instagram `@getsociallite`. The public verified profile was accessible. Opening a publication required login, so detailed post content was not inspected. [Profile](https://www.instagram.com/getsociallite/)
- YouTube `@getsociallite`. The public channel and a video titled “This App Removes YouTube Shorts” were viewed. The video demonstrated the intended iPhone behavior and described search-only mode and ad filtering. It was not source-code evidence. [Channel](https://www.youtube.com/@getsociallite) · [Video](https://www.youtube.com/shorts/S9_y89O3J5Y)
- LinkedIn `socialliteapp`. The company description and launch posts were read for product context. [Company](https://www.linkedin.com/company/socialliteapp/)
- X `@getsociallite`. The official link was confirmed, but reading content returned an authorization error. [Account](https://x.com/getsociallite)
- An official TikTok account was not confirmed.

The FAQ and pricing pages checked on November 22 explicitly say that new signups need a subscription. Earlier references to free default access are historical and superseded for this decision. [FAQ](https://sociallite.app/faq/) · [Pricing](https://sociallite.app/pricing/) · [Embedded-browser description](https://sociallite.app/terms/)

## Product inventory and eventual roadmap

The research describes Instagram, YouTube, Snapchat, TikTok, Facebook, X, LinkedIn and Reddit. A later parent-platform catalog also lists Pinterest. Platform availability and beta labels vary across vendor pages, so verify a feature against its platform and mode before treating it as universal.

Documented capabilities span Reels/Shorts/Spotlight suppression, feed and recommendation filtering, messages-only views, comments and stories controls, ad or promoted-post filtering, profile switching, usage limits, short-video allowances, Focus, Sleep, recurring schedules, native-app shields, temporary Post Mode, Live Activities, media features, remote family linking, usage summaries and notifications.

Many are documented capabilities rather than verified behavior. AI post filtering, repost filtering and third-party push need further investigation. Parent settings must not automatically be treated as adult-plan settings. The complete inventory and sources are in `sociallite-ios-evidence.md` and `sociallite-ios-build-plan.md`.

Native shields and scheduled unlocking require appropriate Apple capabilities and physical-device testing. Remote parent management requires service design. Reliable Instagram or Snapchat background push cannot be promised merely because a website loads in a WebView. Google may reject embedded authorization, and Safari login state must not be assumed to transfer to our WebKit store.

## Existing implementation

The `HorsFlux/` directory contains a generated Xcode project, its XcodeGen specification, source code, tests, README and local AGENTS.md.

| File | Responsibility |
| --- | --- |
| `Sources/HorsFluxApp.swift` | SwiftUI launcher, local AppStorage switches, browser screen, recovery notice and Back/Home/Reload controls. |
| `Sources/Platform.swift` | Platform hosts, initial URLs, filter settings and structural URL policy. |
| `Sources/BrowserController.swift` | Persistent WKWebView, document-start injection, navigation and popup handling, external-link notice and errors. |
| `Rules/filters.js` | Host-scoped CSS, login-route exclusion, same-document route handling and blocked-viewer UI. |
| `Tests/NavigationPolicyTests.swift` | Four Swift tests for normal and blocked routes, settings, lookalike hosts and unsupported URL forms. |
| `Tests/WebKitFilterTests.swift` | Three WebKit fixture tests for hiding targeted elements, retaining ordinary content and excluding login pages. |
| `project.yml` | XcodeGen source specification, app and unit-test targets, deployment and bundle settings. |

Current behavior and implementation details follow.

- Instagram initially opens `https://www.instagram.com/direct/inbox/`.
- The `hideInstagramFeed` and `hideYouTubeHome` preferences both default to true.
- Reels routes `/reel`, `/reels` and `/tv` are blocked. Instagram Home redirects to the inbox when its setting is enabled.
- YouTube initially opens `https://m.youtube.com/`. Shorts navigation and shelves are hidden through known selectors. Home recommendation elements are hidden when enabled.
- A direct Short with an 11-character video ID attempts `https://m.youtube.com/watch?v=ID`. There is loop protection.
- Direct top-frame navigation is checked in Swift. Page-history transitions are also monitored in JavaScript, including a 350 ms URL-change check and history hooks.
- Scripts are injected at document start, into the main frame, in the page content world. Unlike the longer-term architectural plan, the prototype has not separated all DOM logic into an isolated content world.
- WebKit's default persistent data store is used. Multiple isolated profiles are not implemented.
- The debug web view is inspectable. No native JavaScript message bridge is currently used.
- Unsupported external HTTPS links offer a user action to open Safari. Our filters do not apply to Safari.
- No paid SDK, backend, analytics or account system was added.

This is a starting technical prototype. The selected CSS is not established as comprehensive across live website versions. In particular, verify what happens when the Instagram Home filter is disabled. The current rule set is chiefly a navigation filter and viewer-route blocker, not a verified classifier for all inline Reel cards. Verify redirects, new-window navigation, same-document transitions and app lifecycle on real sites.

## Validation already completed

On November 22, the project compiled and all **seven tests passed** with no failures on an iPhone 16 Pro simulator using iOS 26.5 and Xcode 26.5. These were four navigation-policy tests and three WebKit fixture tests.

The app binary was installed and launched successfully in the simulator. A subsequent interactive visual check through the computer-use tool timed out. No visual approval or real-account end-to-end verification succeeded. The simulator created for this work was shut down afterward.

The following remain unverified.

- Real Instagram and Google sign-in, two-factor and account challenges.
- Sending and receiving real DMs.
- Real-site video playback, fullscreen, Picture in Picture and session retention.
- Current live-site selectors, language variants, accessibility and layout.
- Physical iPhone installation and behavior.
- Any claim of complete SocialLite feature or UI parity.

Allowing Picture in Picture in WebKit configuration does not prove that a particular site's media supports it.

## Environment and commands

The original workspace is `/Users/mac/Documents/Codex/2026-11-07/the`.

The app source is under `outputs/HorsFlux`. A working Xcode project is already included, so XcodeGen is optional unless `project.yml` changes.

Observed tools were Xcode 26.5, XcodeGen at `/opt/homebrew/bin/xcodegen`, and an iOS 26.5 simulator runtime. A paired iPhone 12 Pro Max was detected earlier. Device availability, lock state and installed app versions must be checked when needed.

The created simulator was named `Hors Flux Test`, with ID `0A35625A-DBA2-4FA2-85BB-0BBB36AA8621`. These are local convenience values, not portable assumptions.

From the app directory, run the following with an available simulator destination.

```sh
xcodebuild test -project HorsFlux.xcodeproj -scheme HorsFlux \
  -destination 'platform=iOS Simulator,name=Hors Flux Test' \
  CODE_SIGNING_ALLOWED=NO
```

For a physical device, select the user's Personal Team, choose a unique bundle ID instead of `personal.horsflux.app`, and let the user perform Apple sign-in and device confirmations. Free provisioning normally expires after seven days. No developer membership, signing identity or privileged capability has been established for this project.

The original build artifacts and test log are in `work/horsflux-build`, `work/horsflux-tests.xcresult` and `work/horsflux-build.log`. REA data is in `work/sociallite-analysis` and `work/sociallite-ios-analysis`. These directories are not in the portable kit. The original files remain available on the same Mac. Avoid copying the APK, decompiled vendor code or tool caches into the app repository.

## Visual proposal

The working name is **Hors Flux**.

The generated concept board uses ivory `#F4F1E8`, pine `#1C3B32`, terracotta `#B65B40` and sage `#69776E`. It explores an interrupted-feed icon, a serif wordmark, system iOS UI typography and understated launcher/settings screens.

The board was generated with the built-in ImageGen tool. Its prompt is saved in `hors-flux-direction-visuelle.md`. The file is `hors-flux-direction-artistique.png`.

The user has not approved the name or visual direction. The prototype has not implemented that design. Consider it an option to refine or confirm while continuing functional work. Check contrast, Dynamic Type, dark mode, VoiceOver and Reduce Motion during integration.

## Documents to carry into the new project

- `CONTEXT-HANDOFF.md` — this context transfer.
- `HorsFlux/` — application, project, tests, local agent instructions and README.
- `hors-flux-recherche-et-demarrage.md` — current French research and practical next steps.
- `hors-flux-direction-visuelle.md` and PNG — proposed identity, palette and generation prompt.
- `sociallite-ios-evidence.md` — evidence levels, inventory and iOS investigation limits.
- `sociallite-ios-build-plan.md` — larger architecture, milestones, platform restrictions and acceptance checks.
- `sociallite-agent-guide.md` — general handoff, updated to permit independent implementation.
- `sociallite-research.md` and `sociallite-ios-guide.md` — earlier research and setup context. Prefer the November 22 update where historical pricing or sequencing conflicts.

Preserve the kit's layout when extracting it. The app folder stays next to the research documents so relative links in its README resolve. Read `HorsFlux/AGENTS.md` before editing code. It is the applicable local instruction file.

## Recommended next work

1. Locate the imported project and read the local agent instructions, README, this handoff and current build plan. Inspect the implementation before changing it.
2. Run the seven existing tests with a valid local simulator destination. Keep build products outside source files.
3. Launch the app and inspect its actual UI and live public pages. Prioritize real Instagram login/inbox and YouTube search/playback, then blocked URLs and navigation. Account entry and device confirmations belong to the user.
4. Fix observed navigation, login or filter failures with focused changes and relevant regression cases. Do not label every planned feature as delivered.
5. Develop selected-clip viewing, preserving comments and blocking the next clip, after the strict baseline works.
6. Confirm or refine the proposed name and visual direction and apply it to native screens. Keep branding independent from site rules.
7. Add the remaining personal controls and services in milestones. Keep Screen Time capabilities, family backend, push and AI explicitly tracked as separate unimplemented work.

## Boundaries to preserve

Continue from the existing working prototype instead of restarting research or rebuilding it from scratch. Ask for missing account access or a high-impact product decision only when the next operation actually depends on it. Direct iOS reverse engineering may improve our reference evidence, but the user's paid-access problem does not block independent implementation.

Use independently written code and public APIs. Keep credentials, cookies and messages on their normal platform/WebKit paths and out of logs. Treat the original prototype's choices, including strict Reel blocking, as documented starting choices rather than user-approved final product behavior.
