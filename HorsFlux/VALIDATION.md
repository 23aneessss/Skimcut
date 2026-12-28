# Validation du 23 novembre 2026

## Navigateur compact et cadrage des Reels

À la demande de l’utilisateur, la version 0.2.4 (build 6) a été réinstallée par-dessus la 0.2.5 et lancée sur l’iPhone 12 Pro Max. Elle rétablit l’interface Instagram précédente et conserve l’écran de blocage unique suivi du retour automatique.

Hors Flux 0.2.4 retire la barre du bas et le bandeau après retour. Le chevron s’affiche dans les pages de détail et le glissement depuis le bord gauche permet de quitter l’accueil. Les problèmes de connexion conservent leurs actions de récupération sans déplacer le contenu web.

Le test WebKit reproduit une commande qui dépasse à droite d’un lecteur trop large. La commande reste dans le cadre après la correction. Le simulateur affiche aussi l’accueil Instagram connecté sans barre Hors Flux et un Reel public dont les commandes restent visibles. Le cas exact de la capture sur iPhone reste à confirmer sur cet appareil. La suite de 45 tests couvre notamment le cadrage, le Retour, le geste depuis le bord gauche et le blocage des Reels. [Rapport de tests](../validation/browser-layout-0.2.4.json).


## Correctif du défilement Instagram — 0.2.3 build 5

Deux cas reproduits sur l’ancienne version échappaient au garde. Quand le site remplaçait l’URL du deuxième Reel dans la même image, la vérification différée pouvait manquer le nouvel identifiant. Quand un lecteur réutilisait la même vidéo sans fournir de liens pour ses cartes, son déplacement pouvait passer inaperçu. Le garde contrôle désormais l’identifiant au moment du changement d’historique et verrouille le défilement vertical de la piste identifiée. Il garde une surveillance des déplacements programmés.

Les deux régressions ajoutées ont échoué avant le correctif. La suite finale compte **42 tests réussis** sur le simulateur iPhone 16 Pro, iOS 26.5. Les tests incluent le glissement natif et le retour depuis une fixture de lecteur sans changement d’URL. [Rapport de tests](../validation/reel-scroll-0.2.3.json).

Sur le site Instagram connecté dans le simulateur, un Reel public a été choisi depuis Explorer. Un changement local d’identifiant via l’inspecteur WebKit a déclenché le blocage et le retour visible à la grille Explorer. La variante réelle intégrée aux messages reste à vérifier par un glissement de bout en bout. La version 0.2.3 a été lancée dans le simulateur.


## Diagnostic du 29 novembre — lecteur Instagram sans changement d’URL

Un essai sur le compte déjà ouvert dans le simulateur a confirmé le défaut signalé : un lecteur de Reels « Suggested » reste sur la route de conversation, avec plusieurs vidéos dans une piste `scroll-snap-type: y mandatory`, sans ancêtre `role=dialog`. Le bouclier restait « En attente ». Les tests précédents ne reproduisaient pas cette entrée sans permalien ; ils ne prouvaient donc pas le bon fonctionnement sur ce lecteur réel.

La version 0.2.2/build 4 reconnaît cette structure après une interaction de confiance, même sans identifiant de Reel. Elle conserve un jeton de session opaque uniquement en mémoire, lie la session au premier média visible et surveille le défilement de sa piste, les changements de média et le geste natif. Un lecteur apparu sans sélection reconnue est fermé par précaution. Les Stories et les commentaires restent exemptés. L’écran de blocage suspend aussi la lecture avec l’API WebKit native, puis rétablit la lecture après le retour.

Un second défaut a été observé pendant l’essai d’une vidéo publique : Instagram utilise aussi `/<profil>/reel/<clip>/`. L’ancien parseur ne reconnaissait pas cette route et restait inactif. La classification Swift, les liens et la surveillance JavaScript acceptent désormais cette forme, avec les mêmes restrictions d’hôte et de session. Des régressions de navigation et WebKit couvrent ce format.

Les fixtures supplémentaires reproduisent une entrée par bouton, sans permalien, sans rôle de dialogue et sans changement d’URL. Elles utilisent toujours un store non persistant. Les observations réelles consignées ici portent uniquement sur la structure du lecteur et l’état du garde : aucune conversation, aucun cookie ni identifiant personnel n’a été exporté. Aucun message envoyé. La validation finale du correctif sur le site connecté est en cours ; ne pas annoncer les trois parcours réels ni l’iPhone comme vérifiés. L’implémentation exacte de SocialLite iOS reste non vérifiée.


## Installation de la version 0.2 sur iPhone le 29 novembre

À la demande explicite de l’utilisateur, la version 0.2.0/build 2 a été compilée et signée avec succès, puis installée et lancée sur l’iPhone 12 Pro Max. L’identifiant existant `personal.horsflux.pbfncnvlal` a été conservé pour une mise à jour sans désinstallation. Le lancement puis la présence du processus `HorsFlux` ont été confirmés. La déclaration `NSMicrophoneUsageDescription` est présente dans l’Info.plist signé. Le profil fourni par Xcode expire le 30 novembre 2026 à 14 h 06, heure d’Alger.

Aucun test fonctionnel de compte ou envoi de message n’a été réalisé pendant cette installation. Les résultats de 25 tests ci-dessous restent ceux du 27 novembre ; ils n’ont pas été relancés pour ce simple rebuild. Produit signé : `/tmp/horsflux-v02-device-build/Build/Products/Debug-iphoneos/HorsFlux.app`. Journaux : `/tmp/horsflux-v02-device-build.log`, `/tmp/horsflux-v02-device-install.log`, `/tmp/horsflux-v02-device-launch.log`.

## Version 0.2 du 27 novembre — vérification actuelle

**25 tests réussis, 0 échec, 0 ignoré** sur le simulateur iPhone 16 Pro sous iOS 26.5 : six tests de navigation/session et dix-neuf tests WebKit, dont le périmètre du microphone. [Rapport courant](../validation/2026-11-27-single-reel-tests.json). La compilation du build final pour simulateur a également réussi après les ajustements de présentation.

| Capacité | Vérification effectuée | Limite |
| --- | --- | --- |
| Premier Reel choisi | Session native et identifiant exact couverts ; clic réel sur une fixture locale accepté par le pont isolé | Les liens/cartes du site Instagram connecté restent à vérifier |
| Passage au suivant | Changement de route/identifiant, média différent sans changement d’URL, gestes tactiles synthétiques, molette et commandes vérifiés dans WebKit | Un geste réel dans les variantes Instagram sur iPhone n’a pas été testé |
| Origine/restauration | Écran natif puis retour automatique observés après un clic réel sur « suivant » dans la fixture locale ; contexte choisi dans Swift | La fixture ne fournit pas la pile réelle d’un compte ; position exacte/DM/Story à contrôler sur le site |
| Commentaires/carrousels/Stories | Le garde laisse les scrollers imbriqués, gestes horizontaux et champs de saisie ; Stories non limitées | Sélecteurs et variantes authentifiées non exhaustifs |
| Publications `/p/` | Un identifiant autorisé bénéficie du garde ; une photo ordinaire sans session reste autorisée | Les badges/cartes d’entrée doivent être identifiables sur la variante réelle |
| YouTube Shorts | Toutes les familles `/shorts` testées sont bloquées ; aucune conversion vers `/watch` ; rayons/entrées masqués | Un lien ordinaire `/watch` n’identifie pas nécessairement un Short |
| Interface compacte | Pas de barre supérieure avec le nom du réseau ; une rangée de commandes ; portrait/paysage et masquage/réaffichage pendant saisie observés | Le contrôle a utilisé le clavier/accessoire du simulateur, pas le clavier physique de l’iPhone |
| Vocaux Instagram | Clé de confidentialité présente dans l’app ; origine HTTPS exacte, page de DM et frame principale contrôlées ; demandes hors périmètre refusées ; consentement WebKit/iOS conservé | Aucun audio enregistré ni envoyé. Ne pas annoncer les vocaux comme validés de bout en bout |

Les contrôles DOM tournent dans un monde WebKit isolé. Le site ne voit ni le getter d’intention ni le handler de ce monde ; le petit hook page-world ne transporte aucune donnée, il demande seulement une nouvelle vérification de route. Le pont ne reçoit que des types d’événement et l’identifiant du clip. L’origine de retour est déterminée et conservée par Swift, jamais fournie comme cible par la page. Les sessions/cookies restent dans leur store normal et ne sont pas exportés.

Une fixture Debug cachée, lancée par `--hf-reel-fixture`, utilise un store non persistant et des identifiants fictifs. Elle ne charge ni compte ni média réel ; les images de son lecteur ne doivent pas être présentées comme un test de lecture Instagram. La version normale doit être relancée sans cet argument. La fixture ne compile pas en Release.

Le premier essai de toucher synthétique en page-world ne transmettait pas ses propriétés ajoutées au monde isolé ; le test tactile a été corrigé pour utiliser le monde du garde et des TouchEvents natifs lorsqu’ils sont disponibles. La suite finale complète a ensuite réussi. Les tableaux suivants sont l’historique, y compris les anciennes règles de blocage total et de conversion des Shorts qui ont été remplacées.

Après la vérification locale, l’app a été relancée sans argument de fixture. La page publique Instagram non connectée a chargé correctement dans l’interface compacte, sans barre native de titre au-dessus et avec les commandes en bas. Le simulateur reste sur cette version normale. Aucun identifiant n’a été saisi.

Résultats détaillés finaux : `/tmp/horsflux-v02-checked.xcresult` et `/tmp/horsflux-v02-checked.log`. Build simulateur : `/tmp/horsflux-single-reel-build/Build/Products/Debug-iphonesimulator/HorsFlux.app`, version 0.2.0/build 2, avec déclaration du microphone confirmée dans l’Info.plist produit. La suite couvre aussi l’absence de hook page-world sur les pages de connexion et la conservation de la touche Espace sur les commandes de lecture. Le parcours interactif local a été revérifié avec ce dernier build après les contrôles d’origine du pont. Aucun iPhone physique n’avait été utilisé pendant cette vérification du 27 novembre ; l’installation demandée le 29 novembre est consignée ci-dessus. Aucun compte créé et aucun message envoyé.

## Diagnostic Snapchat du 26 novembre — connexion non résolue

Le signalement utilisateur a été reproduit dans le simulateur iPhone 16 Pro sous iOS 26.5, sans compte :

| Étape | Résultat observé |
| --- | --- |
| Code du 25 novembre, affichage WebKit par défaut | Snapchat charge `mobile-landing.html`, une page promotionnelle mobile et non un formulaire de connexion aux conversations |
| Essai du mode bureau standard de WebKit, uniquement pour Snapchat | Page Snapchat « Browser not supported » ; le texte indique Chrome, Edge ou Safari sur ordinateur, pas téléphone ou tablette |
| Code final de présentation | L’entrée Snapchat porte la mention « Connexion indisponible sur iPhone » et ouvre une explication native avec une action de partage du lien pour un ordinateur |

Le mode bureau d’essai a été retiré car il ne rétablit pas l’accès. Aucun user-agent personnalisé, export de session, contournement d’authentification ou effacement de données WebKit n’a été utilisé. La compilation finale pour simulateur a réussi et l’écran natif a été vérifié visuellement. L’accès Snapchat aux conversations reste indisponible dans ce build ; ce changement corrige la présentation trompeuse, pas la connexion au service. Instagram et YouTube n’ont pas changé de configuration.

Aucune suite de tests n’a été relancée, aucun identifiant n’a été saisi et aucun iPhone physique n’a été recherché ou mis à jour pour ce diagnostic. Les 14 tests historiques ne constituent pas une validation du service Snapchat.

Journaux locaux : `/tmp/horsflux-snapchat-baseline-build.log`, `/tmp/horsflux-snapchat-desktop-build.log`, `/tmp/horsflux-snapchat-availability-build.log`. Produit final : `/tmp/horsflux-snapchat-fix-build/Build/Products/Debug-iphonesimulator/HorsFlux.app`.

## Ajout Snapchat du 25 novembre — validation suspendue

Le code inclut désormais Snapchat en mode conversations uniquement : entrée dans le lanceur, URL de chat officielle, domaine d’authentification exact, règles CSS dédiées et protections de routes natives et internes contre Spotlight, Stories et les autres surfaces de découverte ciblées. Les liens vers un contenu de découverte précis restent visibles dans les messages, mais leur lecteur est bloqué dans cette première intégration.

L’ajout est marqué expérimental dans l’interface. Les règles reposent sur les familles de routes et les attributs sémantiques de navigation ; les variantes DOM authentifiées ne sont pas établies. Une surface contrôlée uniquement par l’état interne du site, sans route ou attribut ciblé, n’est pas encore couverte de façon vérifiée.

**Mise à jour du 25 novembre, après demande explicite de rebuild sur iPhone :** la compilation iOS a réussi, puis l’application a été installée et lancée sur l’iPhone 12 Pro Max sous le même identifiant `personal.horsflux.pbfncnvlal`, sans désinstallation. `devicectl` confirme le lancement et le processus actif. Le profil de signature utilisé expire le 30 novembre à 14 h 06, heure d’Alger.

Aucun test automatisé ni essai fonctionnel Snapchat n’a été lancé. Aucun compte Snapchat n’a été créé ou connecté et aucune autorisation caméra/microphone n’a été demandée. Les résultats de 14 tests ci-dessous concernent exclusivement la V1 antérieure à Snapchat. La compilation réussie ne valide pas les sélecteurs JavaScript ou la connexion au service.

Produit : `/tmp/horsflux-current-device-build/Build/Products/Debug-iphoneos/HorsFlux.app`. Journaux locaux : `/tmp/horsflux-current-device-build.log`, `/tmp/horsflux-current-device-install.log`, `/tmp/horsflux-current-device-launch.log`.

À reprendre seulement sur demande : compilation, régressions de navigation et de portée des filtres, authentification réelle, visibilité des conversations et masquage des commandes de découverte dans les variantes du site. Snapchat documente les conversations sur navigateur de bureau ; la compatibilité avec notre WKWebView iOS reste à vérifier.

## V1 après retour utilisateur — accueils conservés

L’utilisateur a testé l’ancienne version sur son iPhone et signalé que l’entrée Instagram ouvrait uniquement les messages et que YouTube ne montrait que la recherche. Ces comportements venaient des deux réglages activés par défaut, pas d’un besoin confirmé pour cette V1.

La V1 ouvre Instagram sur son accueil et conserve les vidéos de l’accueil YouTube. Les deux interrupteurs ont été retirés de l’interface et leurs anciennes valeurs ne sont plus lues. Le code des restrictions optionnelles reste couvert par les tests pour un éventuel mode futur. Les boutons Reels sont également masqués lorsqu’ils sont des liens de découverte dans un simple `div`, avec URL relative ou absolue, paramètres ou fragment. Un lien de clip précis dans une conversation reste visible, mais sa lecture Reels demeure bloquée ; sa lecture individuelle n’est pas livrée dans cette V1.

**14 tests réussis, 0 échec, 0 ignoré**, dont un nouveau test WebKit de l’accueil Instagram : pas de redirection vers les messages, boutons de découverte masqués, publications/messages/recherche conservés, domaines ressemblants non filtrés et blocage du lecteur avec retour vers l’accueil. Les tests existants vérifient désormais explicitement que les restrictions des accueils sont optionnelles et désactivées par défaut. [Rapport V1](../validation/2026-11-23-v1-tests.json).

L’accueil YouTube de la V1 a été vérifié visuellement dans le simulateur, sur le site réel : des vidéos ordinaires sont présentes et l’onglet Shorts est absent. La nouvelle barre native ne comporte plus les deux options qui produisaient les accueils restreints. Les contrôles sur fixtures ne prouvent pas encore le masquage sur toutes les variantes authentifiées d’Instagram : l’essai sur le compte réel de l’utilisateur reste nécessaire.

Une version physique V1 avait été compilée et signée, mais sa mise à jour n’a pas abouti. L’utilisateur a ensuite explicitement demandé d’arrêter la recherche de l’iPhone : **les tests et le développement se poursuivent uniquement dans le simulateur iOS sur macOS**. Aucune installation physique ne doit être retentée sans nouvelle demande. Le store WebKit n’a pas été effacé.

Résultats détaillés locaux : `/tmp/horsflux-v1-tests.xcresult`, `/tmp/horsflux-v1-tests.log` et `/tmp/horsflux-v1-device-build.log`. Les sections suivantes décrivent les vérifications de l’ancienne version et l’installation initiale.

Cette validation concerne notre application indépendante. L’implémentation exacte de SocialLite sur iOS demeure **non vérifiée**. Le nom « Hors Flux » et la planche visuelle restent des propositions.

## Environnement et conservation

- Projet actif : `/Users/mac/Desktop/CODE/Mobile/Anti-Scroll/HorsFlux`.
- Originaux conservés dans `/Users/mac/Documents/Codex/2026-11-07/the/outputs`. Le projet, les documents et la planche ont été copiés en conservant leurs liens relatifs. Les archives, APK, décompilations et caches n’ont pas été importés.
- Xcode 26.5 ; simulateur iPhone 16 Pro, iOS 26.5. Binaire final compilé, installé par les tests et relancé pour les derniers contrôles publics.
- Aucun changement du projet Xcode, du minimum iOS 17, des réglages, de la signature ou des contrôleurs natifs. Aucun backend ajouté.

## Défauts reproduits et correction

| Surface observée sans compte | Avant | Correction | Après sur site réel |
| --- | --- | --- | --- |
| Navigation mobile YouTube | Onglet Shorts visible et cliquable ; le composant n’a ni `href` ni `tab-identifier` | Masquer `ytm-pivot-bar-item-renderer:has(.pivot-shorts)` | Onglet absent visuellement ; `display: none` confirmé dans le DOM |
| Résultats YouTube | Les cartes Shorts sont masquées mais leurs conteneurs restent visibles, hauteur mesurée 36 px | Masquer `grid-shelf-view-model:has(ytm-shorts-lockup-view-model)` | Quatre conteneurs mesurés à `display: none`, hauteur 0 ; 35 composants de résultats ordinaires toujours présents |

L’inspection utilise uniquement les pages publiques dans le WKWebView de l’application via l’inspecteur Safari. Les fixtures sont des extraits structurels réduits, sans chemins SVG, données de compte, cookies ou messages. Les sélecteurs ne dépendent pas du libellé traduit.

## Tests automatisés

**13 tests réussis, 0 échec, 0 test ignoré** : quatre tests Swift de politique de navigation et neuf tests WebKit. Les sept tests initiaux sont conservés.

Les six nouveaux tests vérifient l’onglet mobile inséré après le chargement, le rayon actuel et la conservation d’une grille ordinaire, les changements internes de route, l’effet du réglage YouTube, le blocage des lecteurs et la sortie vers une page autorisée ou d’authentification.

Le nouveau test de l’onglet a échoué avant la correction : le composant restait visible. Les fixtures WebKit sont maintenant hébergées dans une fenêtre de test, car une vue détachée suspend `requestAnimationFrame`. `loadHTMLString` ne fournit pas ici de véritable pile Retour : les fixtures vérifient les changements de route et événements `popstate`, et le bouton Retour est contrôlé séparément sur le site réel.

Commande depuis le dossier `HorsFlux` :

```sh
xcodebuild test -project HorsFlux.xcodeproj -scheme HorsFlux \
  -destination 'platform=iOS Simulator,name=Hors Flux Test' \
  -derivedDataPath /tmp/horsflux-implementation-build \
  CODE_SIGNING_ALLOWED=NO
```

Le [rapport JSON final](../validation/2026-11-23-tests.json) est conservé dans le projet. Les résultats détaillés locaux sont dans `/tmp/horsflux-validated-tests.xcresult` et `/tmp/horsflux-validated-tests.log` ; ces fichiers temporaires peuvent être nettoyés par macOS.

## Parcours publics

Tous les résultats ci-dessous concernent un simulateur, sans compte connecté, le 23 novembre 2026.

| Parcours | Statut | Observation et limite |
| --- | --- | --- |
| YouTube, accueil filtré | Réussi sur la variante observée | Navigation restante accessible ; onglet Shorts retiré |
| Recherche depuis l’interface | Réussi | Recherche publique « Big Buck Bunny Blender » et résultats chargés |
| Lecture classique | Réussi | Film public Blender lancé ; images en mouvement et `video.currentTime > 0` avec `paused == false` confirmés |
| Commentaires | Partiel | Panneau ouvert et contenu chargé, puis fermé. Défilement et rédaction non validés ; aucun commentaire envoyé |
| Retour | Réussi | Bouton natif du navigateur : lecteur classique vers les résultats chargés |
| Recharger | Réussi | Recherche rechargée, résultats et navigation disponibles |
| Lien Shorts choisi | Réussi | `https://m.youtube.com/shorts/S9_y89O3J5Y` devient `/watch` avec le même identifiant ; `shorts-player == false` |
| Flux `/shorts/` sans identifiant | Réussi | Navigation annulée avec le message natif « Le flux Shorts est bloqué. » ; la page précédente reste visible |
| Nouvelle fenêtre prise en charge | Réussi | `window.open` vers une recherche publique, avec geste simulé dans l’inspecteur, charge la recherche dans le WKWebView existant |
| Instagram, entrée par la boîte de réception | Partiel | Redirection vers la page officielle de connexion ; formulaire visible. Aucun identifiant saisi |
| Seconde langue réelle | Non vérifié | Une navigation avec `hl=fr` a conservé `lang="en-GB"` ; elle ne valide pas une variante française |
| Connexion Instagram/Google, challenges et messagerie | Non vérifié | Intervention de l’utilisateur nécessaire |
| Session après fermeture et relancement | Non vérifié | Aucun compte connecté ; la persistance nominale du store WebKit ne suffit pas à conclure |
| Plein écran, Picture in Picture, interruptions réseau, boucle de redirection réelle | Non vérifié | À contrôler sur iPhone ; ne pas déduire leur fonctionnement de la configuration WebKit |

Les liens Reels Instagram restent strictement bloqués, y compris ceux reçus dans les DMs. Les routes sont couvertes par les tests, mais aucun échange réel ni clic sur un message privé n’a été testé. Les recommandations sous une vidéo YouTube et la classification des cartes Reels intégrées au fil Instagram restent hors de cette correction.

## Intervention nécessaire sur l’iPhone

1. Ouvrir le projet fourni dans Xcode, connecter et déverrouiller l’iPhone. Accepter les confirmations de confiance et de Developer Mode si elles apparaissent.
2. Dans Signing & Capabilities, sélectionner sa Personal Team et un identifiant de bundle unique. La connexion Apple et les confirmations restent effectuées par l’utilisateur.
3. Lancer l’application sur l’iPhone puis saisir les identifiants et codes de confirmation uniquement dans les pages officielles Instagram/Google. Ne pas les copier dans le chat ou les journaux.
4. Vérifier la boîte de réception, effectuer soi-même un échange de test, ouvrir les liens reçus, contrôler Retour et relancer l’application pour vérifier la session. Un Reel reçu doit rester bloqué dans cette version.
5. Vérifier une vidéo classique, le plein écran, les commentaires et la reprise après une interruption réseau. Si Google refuse le navigateur intégré, consigner le refus sans contournement.

## Installation physique effectuée le 23 novembre 2026

La version iPhone a ensuite été compilée, signée, installée et lancée sur l’iPhone 12 Pro Max sous iOS 26.6.1. L’utilisateur a rétabli la connexion USB puis approuvé son profil développeur sur le téléphone. `devicectl` confirme le lancement et la présence du processus `HorsFlux`.

L’identifiant de cette installation est `personal.horsflux.pbfncnvlal`. L’équipe et cet identifiant ont été fournis comme paramètres de compilation, sans changer les réglages partagés du projet. Le profil actuel expire le **30 novembre 2026 à 14 h 06, heure d’Alger**. Le produit signé est dans `/tmp/horsflux-device-build/Build/Products/Debug-iphoneos/HorsFlux.app` ; il pourra être reconstruit pour renouveler l’installation.

Cette étape confirme l’installation et le lancement, pas la connexion aux réseaux. Les essais de compte, messages, session et lecture sur appareil physique restent à effectuer par l’utilisateur. Aucun identifiant ou code de connexion n’a été collecté.
