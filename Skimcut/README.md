# Skimcut

## Historique du 29 novembre — lecteur Instagram sans changement d’URL

Un essai sur le compte déjà ouvert dans le simulateur a confirmé le défaut signalé : un lecteur de Reels « Suggested » reste sur la route de conversation, avec plusieurs vidéos dans une piste `scroll-snap-type: y mandatory`, sans ancêtre `role=dialog`. Le bouclier restait « En attente ». Les tests précédents ne reproduisaient pas cette entrée sans permalien ; ils ne prouvaient donc pas le bon fonctionnement sur ce lecteur réel.

La version 0.2.2/build 4 reconnaît cette structure après une interaction de confiance, même sans identifiant de Reel. Elle conserve un jeton de session opaque uniquement en mémoire, lie la session au premier média visible et surveille le défilement de sa piste, les changements de média et le geste natif. Un lecteur apparu sans sélection reconnue est fermé par précaution. Les Stories et les commentaires restent exemptés. L’écran de blocage suspend aussi la lecture avec l’API WebKit native, puis rétablit la lecture après le retour.

Un second défaut a été observé pendant l’essai d’une vidéo publique : Instagram utilise aussi `/<profil>/reel/<clip>/`. L’ancien parseur ne reconnaissait pas cette route et restait inactif. La classification Swift, les liens et la surveillance JavaScript acceptent désormais cette forme, avec les mêmes restrictions d’hôte et de session. Des régressions de navigation et WebKit couvrent ce format.

Les fixtures supplémentaires reproduisent une entrée par bouton, sans permalien, sans rôle de dialogue et sans changement d’URL. Elles utilisent toujours un store non persistant. Les observations réelles consignées ici portent uniquement sur la structure du lecteur et l’état du garde : aucune conversation, aucun cookie ni identifiant personnel n’a été exporté. Aucun message envoyé. Cette validation historique concernait la version 0.2.2. Les résultats de la 0.2.3 figurent dans le journal de validation. L’implémentation exacte de SocialLite iOS reste non vérifiée.


Prototype personnel iPhone indépendant, SwiftUI et WebKit, minimum iOS 17. Version actuelle : **0.2.9, build 11**. La mascotte arrondie de l’écran de lancement enchaîne sur un pivot, un petit rebond et un clin d’œil. L’accueil apparaît directement si Réduire les animations est activé.

## Comportement actuel

- **Instagram** conserve son accueil, ses messages et ses Stories normales. Un Reel identifié et choisi explicitement depuis un lien ou une carte peut être ouvert seul. Le garde détecte le passage à un autre identifiant, les gestes verticaux du lecteur, ses commandes suivant/précédent et certains changements de média sans changement d’URL. Il interrompt le lecteur, affiche « Un seul Reel à la fois » et revient automatiquement à la page d’origine après 1,2 seconde, sans action à faire. Les commentaires et carrousels horizontaux gardent leur défilement.
- **YouTube** conserve l’accueil et les vidéos habituelles. Les entrées et rayons Shorts ciblés sont masqués ; toutes les routes `/shorts`, y compris les liens vers un clip partagé, sont bloquées. L’ancienne conversion vers `/watch` a été supprimée.
- **Navigateur compact.** Un chevron permet de revenir depuis les sous-pages. Sur l’accueil d’un réseau, glisser vers la droite depuis le bord gauche ramène à la liste des réseaux. Le contenu occupe la zone disponible et le lecteur Instagram s’adapte à la largeur de son conteneur. Après un blocage, le retour à la page précédente se fait sans bandeau.
- **Vocaux Instagram** : déclaration de l’usage du microphone et gestion des demandes WebKit ajoutées. Seul le microphone demandé par la page Instagram principale sur une route de messages peut afficher une demande d’autorisation. Aucun accord automatique. Si iOS a refusé l’accès, un message propose les réglages. L’enregistrement et l’envoi réels restent à vérifier avec un compte.
- **Snapchat** est conservé dans le code mais retiré du lanceur pour ce travail centré sur Instagram et YouTube. Notre essai de sa connexion a échoué ; son mécanisme dans SocialLite sur iOS reste non vérifié. Il ne faut pas en déduire une impossibilité générale sur iPhone.

Les sessions restent dans le store WebKit persistant. Les anciennes options « masquer le fil Instagram » et « masquer l’accueil YouTube » ne sont pas lues par l’interface actuelle. Aucun backend, abonnement, suivi ou stockage de messages n’a été ajouté.

## Ouvrir et lancer

1. Ouvrir `Skimcut.xcodeproj` avec Xcode et sélectionner le schéma `Skimcut`.
2. Choisir un simulateur iPhone disponible, puis Product → Run ou `⌘R`.
3. Product → Test ou `⌘U` lance les régressions locales.

Le projet généré est fourni. Régénérer avec XcodeGen seulement après modification de `project.yml` ; ce fichier contient la déclaration de confidentialité du microphone et les numéros de version.

```sh
xcodebuild test -project Skimcut.xcodeproj -scheme Skimcut \
  -destination 'platform=iOS Simulator,name=Skimcut Test' \
  -derivedDataPath /tmp/skimcut-single-reel-build \
  CODE_SIGNING_ALLOWED=NO
```

Le nom du simulateur est propre à ce Mac ; sélectionner une destination disponible ailleurs.

## Validation et limites

Le 27 novembre 2026, **25 tests ont réussi**, sans échec ni test ignoré, sur iPhone 16 Pro simulé sous iOS 26.5. Ils couvrent les URL, la session d’un clip, l’isolation des scripts, les gestes, les commentaires, les Stories, les publications vidéo `/p/`, les Shorts et le périmètre de permission du microphone. [Rapport JSON](../validation/2026-11-27-single-reel-tests.json).

Un parcours local interactif sans compte a également vérifié le clic réel, l’autorisation du premier clip, le blocage du suivant et le retour automatique par le contrôleur natif. La disposition en portrait/paysage et le masquage/réaffichage des commandes pendant la saisie ont été contrôlés. Cette fixture ne contient pas de média réel et ne prouve pas le fonctionnement de toutes les variantes Instagram authentifiées.

Restent à vérifier : ouverture réelle depuis les DMs, le fil, la recherche et les Stories, lecture et commentaires sur le site actuel, exactitude du contexte restauré, clavier logiciel de l’iPhone et enregistrement/envoi d’un vocal. Si le site masque l’identité d’un média ou utilise une entrée non reconnue, le garde peut bloquer le premier clip ou nécessiter une adaptation. Une vidéo courte présentée par YouTube comme une vidéo ordinaire `/watch` ne peut pas être classée comme Short à partir de sa seule durée.

Le 29 novembre, sur demande explicite, la version **0.2.0/build 2 a été recompilée, installée et lancée sur l’iPhone 12 Pro Max** sous l’identifiant existant de l’installation d’origine, sans désinstallation. Le processus actif et la déclaration du microphone ont été confirmés. Le profil de signature utilisé expire le 30 novembre 2026 à 14 h 06, heure d’Alger. Les essais de compte, de lecture réelle et de vocaux restent à effectuer ; aucun message n’a été envoyé par l’agent. L’implémentation exacte de SocialLite sur iOS reste non vérifiée.

Le [journal de validation](VALIDATION.md) conserve les résultats et l’historique. Les [rapports précédents](../validation/2026-11-23-v1-tests.json) concernent l’ancienne V1.

## Fixture locale de développement

En Debug uniquement, l’argument `--hf-reel-fixture` affiche une page locale hébergée dans un store WebKit non persistant. Elle exerce le même pont isolé et le même contrôleur de retour, sans charger de données Instagram. Relancer l’application sans cet argument pour utiliser les sites officiels. La fixture est exclue des builds Release.

## Installation personnelle sur iPhone

Cette étape n’est effectuée que sur demande. Dans Signing & Capabilities, sélectionner sa Personal Team et un identifiant unique, puis choisir l’iPhone comme destination. La connexion Apple et les confirmations système sont faites par l’utilisateur. Pour mettre à jour une installation existante et conserver ses données WebKit, réutiliser son identifiant technique lors de la compilation. Le nouveau projet utilise un identifiant Skimcut par défaut.

[Recherche initiale](../skimcut-recherche-et-demarrage.md) · [Plan complet](../sociallite-ios-build-plan.md) · [Identité visuelle](../skimcut-direction-visuelle.md)
