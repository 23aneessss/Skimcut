# Hors Flux — recherche et démarrage

Mise à jour du 22 novembre 2026. Le projet est une application personnelle pour iPhone. Le nom Hors Flux et la direction visuelle sont des propositions de travail.

## Ce qui est établi sur SocialLite

**Oui, le filtrage du HTML par CSS et JavaScript est réellement utilisé par SocialLite dans son navigateur intégré Android.** L’analyse REA de son APK signé a permis de suivre le réglage `ig_blockReels` jusqu’à une fonction qui construit le script puis appelle `WebView.evaluateJavascript`. Le script masque les liens de navigation vers Reels et réapplique le masquage lorsque la page évolue. L’APK contient aussi des scripts désignés comme des adaptations des injecteurs iOS d’Instagram et de YouTube. Les références et les identifiants de preuve sont conservés dans le [rapport technique](sociallite-ios-evidence.md).

Sur iPhone, SocialLite confirme publiquement l’utilisation d’un navigateur intégré, de versions filtrées des sites et de sessions conservées sur l’appareil. L’architecture « application native + navigateur WebKit + filtres de page » correspond donc aux informations publiées par l’éditeur et aux composants analysés. Le code précis de la version iOS, les sélecteurs qu’elle utilise et sa répartition entre navigation native et navigation web restent non vérifiés. Une vidéo de démonstration permet de constater le résultat visible, pas le code qui le produit. [Conditions du service](https://sociallite.app/terms/) · [Présentation iPhone](https://sociallite.app/for-apple/) · [FAQ](https://sociallite.app/faq/)

Cette incertitude concerne l’identité exacte de l’implémentation. Nous pouvons construire notre propre application avec les API publiques d’Apple et vérifier directement son fonctionnement. Apple fournit précisément `WKWebView` pour afficher les sites et `WKUserScript` pour leur appliquer nos scripts. La réussite de nos tests prouve notre solution et ne transforme pas une hypothèse sur SocialLite en observation de son code iOS. [WebKit](https://developer.apple.com/documentation/webkit/wkwebview) · [Scripts WebKit](https://developer.apple.com/documentation/webkit/wkuserscript)

## Comptes publics consultés

J’ai retrouvé les comptes à partir des liens du site officiel, afin d’éviter les comptes homonymes.

| Compte | Consultation et apport |
| --- | --- |
| Instagram `@getsociallite` | Le profil public était accessible. J’ai vérifié son nom, sa présentation et ses liens. L’ouverture d’une publication demandait de se connecter, donc son contenu détaillé n’a pas été analysé. [Profil](https://www.instagram.com/getsociallite/) |
| YouTube `@getsociallite` | La chaîne et une démonstration officielle étaient accessibles. La vidéo montre un iPhone avec l’accès à YouTube sans l’entrée Shorts visible et présente aussi le mode recherche seule et le filtrage publicitaire. Elle décrit le résultat fonctionnel. [Chaîne](https://www.youtube.com/@getsociallite) · [Démonstration consultée](https://www.youtube.com/shorts/S9_y89O3J5Y) |
| LinkedIn `socialliteapp` | La présentation et les publications de lancement décrivent la suppression des flux courts tout en conservant messagerie, stories et publications choisies. Elles apportent du contexte produit. [Page de l’entreprise](https://www.linkedin.com/company/socialliteapp/) |
| X `@getsociallite` | Le lien existe sur le site officiel, mais l’accès au contenu a renvoyé une erreur d’autorisation. [Compte référencé](https://x.com/getsociallite) |
| TikTok | Aucun lien officiel TikTok n’a été confirmé à partir des pages officielles consultées. |

La FAQ actuelle indique explicitement que les nouveaux comptes ont besoin d’un abonnement. La page tarifaire précise que le téléchargement est gratuit et que l’utilisation nécessite une souscription. Les anciennes mentions d’une version gratuite dans la recherche du 8 novembre doivent être lues comme des informations historiques. Il n’y a aucune raison de te demander de payer SocialLite pour commencer ton propre projet. [FAQ actuelle](https://sociallite.app/faq/) · [Tarifs actuels](https://sociallite.app/pricing/)

## Fonctionnement à reproduire

1. L’utilisateur choisit Instagram ou YouTube dans notre application.
2. Une vue WebKit charge le vrai site du réseau. Le site gère sa propre connexion, et WebKit conserve la session.
3. Nos règles locales masquent les éléments ciblés. Pour les éléments qui arrivent plus tard, CSS continue de s’appliquer. Les changements de route sont également surveillés.
4. Un contrôle de navigation traite les liens directs. Masquer un bouton ne suffit pas lorsqu’un favori, une recherche ou un message contient un lien vers le lecteur.
5. Les écrans ordinaires continuent à fonctionner selon les possibilités du site mobile. Chaque service nécessite ses propres règles et ses propres tests.
6. Le blocage des applications officielles sur iPhone constitue une fonction distincte, fondée sur les capacités Screen Time et leurs autorisations. Il peut être ajouté ensuite si les prérequis Apple sont disponibles. [FAQ iOS](https://sociallite.app/faq/) · [Family Controls](https://developer.apple.com/documentation/xcode/configuring-family-controls)

## Solution disponible dans ce dossier

J’ai créé un premier projet Xcode indépendant dans [HorsFlux](HorsFlux/README.md). Il utilise SwiftUI pour l’interface, WebKit pour les sites et un fichier JavaScript local pour les filtres. Il propose Instagram et YouTube, les filtres de navigation Reels et Shorts, une redirection des liens Shorts valides vers le lecteur vidéo classique, et deux réglages pour masquer les fils d’accueil.

Par défaut, Instagram ouvre la boîte de réception. Ce premier prototype bloque tous les liens vers le lecteur Reels, y compris les liens reçus en message. La lecture d’un seul Reel partagé avec blocage du suivant reste une étape de développement distincte. Les contrôles sont locaux et ne nécessitent pas de compte Hors Flux.

Les tests WebKit fournis utilisent des pages de test pour vérifier les filtres et des contre-exemples, ainsi que des tests Swift pour les URL. Les sessions réelles, les variantes actuelles des sites, l’envoi de messages et la lecture multimédia doivent ensuite être vérifiés sur ton iPhone. Les règles peuvent nécessiter des ajustements selon le site reçu. Le prototype ne constitue pas une reproduction complète de SocialLite.

## Ordre de travail

| Étape | Résultat attendu |
| --- | --- |
| 1. Ouvrir et tester le projet | Compiler dans Xcode puis charger Instagram et YouTube sur le simulateur ou l’iPhone. |
| 2. Vérifier les comptes réels | Tester manuellement la connexion et la double authentification. Google peut refuser une authentification dans un navigateur intégré. La connexion Google doit donc être vérifiée tôt, sans supposer qu’une connexion Safari se transfère à WebKit. [Politique Google](https://developers.google.com/identity/protocols/oauth2/policies#secure-browsers) |
| 3. Stabiliser les deux réseaux | Vérifier recherche, profils, messages, retour arrière, liens directs, clavier et lecture vidéo. Adapter les sélecteurs aux pages réellement reçues. |
| 4. Lecture d’un clip partagé | Autoriser explicitement un identifiant de clip et fermer l’accès au suivant, tout en conservant les commentaires utilisables. |
| 5. Appliquer la direction visuelle | Valider le nom et la planche, puis appliquer les couleurs, la hiérarchie et les composants aux écrans natifs. La planche reste une proposition séparée du prototype technique. |
| 6. Étendre le produit | Ajouter Focus, horaires locaux, profils, autres réseaux, puis les fonctions nécessitant des capacités Apple ou un service distant. |

Le blocage de démarrage de l’ancien plan a été levé à ta demande. L’inspection exacte de SocialLite iOS devient une piste de recherche complémentaire. Le critère de livraison de notre version est son fonctionnement observé et testé, avec des limites décrites.

## Installation personnelle

Ouvre le projet Xcode, choisis ta Personal Team et un identifiant d’application unique, puis lance le projet sur ton iPhone. L’installation personnelle gratuite doit être renouvelée lorsque le profil expire, normalement après sept jours. Pour commencer dans le simulateur, aucune connexion à un compte de réseau social n’est nécessaire. Les étapes détaillées figurent dans le README du projet. [Compte développeur Apple](https://developer.apple.com/help/account/basics/about-your-developer-account/)
