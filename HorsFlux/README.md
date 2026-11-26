# Hors Flux

V1 iPhone indépendante pour Instagram et YouTube. L’accès aux conversations Snapchat est actuellement indisponible dans notre navigateur iPhone. SwiftUI, WebKit, filtres locaux JavaScript et CSS. Minimum iOS 17. Le nom reste provisoire.

**État du 26 novembre : problème Snapchat reproduit.** En mode mobile, le site charge `mobile-landing.html`. Le mode bureau standard de WebKit atteint une page Snapchat « Browser not supported » indiquant que le service est réservé aux ordinateurs, pas aux téléphones ou tablettes. Le lanceur ouvre maintenant une explication native au lieu de présenter les conversations comme accessibles. Cette modification a compilé et a été vérifiée dans le simulateur ; elle n’a pas été installée sur l’iPhone physique. Aucun compte n’a été utilisé et aucune identité de navigateur n’a été falsifiée. La connexion Snapchat reste non résolue.

**État du 25 novembre : compilation et installation effectuées sur demande explicite.** La version incluant Snapchat a été recompilée, installée sur l’iPhone 12 Pro Max et relancée avec succès. Aucun test automatisé ni essai de compte Snapchat n’a été exécuté ; son comportement reste expérimental et non vérifié.

## Ouvrir

1. Ouvrir `HorsFlux.xcodeproj` dans Xcode.
2. Choisir le schéma `HorsFlux` et un simulateur iPhone.
3. Lancer avec Product → Run. Tester avec Product → Test.

Pour ton iPhone, connecter le téléphone et accepter la confiance sur celui-ci si nécessaire. Dans Signing & Capabilities, sélectionner ta Personal Team et remplacer `personal.horsflux.app` par un identifiant unique. Sélectionner l’iPhone comme destination puis lancer. La connexion Apple et les confirmations de Developer Mode se font par toi. Une Personal Team gratuite nécessite le renouvellement de l’installation après expiration du profil.

Le projet Xcode généré est fourni. Ne le régénérer avec XcodeGen que si `project.yml` change.

```sh
xcodebuild test -project HorsFlux.xcodeproj -scheme HorsFlux \
  -destination 'platform=iOS Simulator,name=Hors Flux Test' \
  CODE_SIGNING_ALLOWED=NO
```

Le nom du simulateur ci-dessus correspond à celui créé pour les tests dans cet environnement. Choisir un simulateur installé dans Xcode sur un autre Mac.

## Fonctionnement

- Instagram commence sur son **accueil normal**. Les messages, la recherche et les publications habituelles restent accessibles ; les boutons d’entrée Reels sont masqués et le lecteur Reels reste bloqué, y compris pour les liens reçus.
- YouTube conserve son **accueil et ses vidéos habituelles**. Les boutons et rayons Shorts sont masqués ; un lien Shorts précis tente de s’ouvrir dans le lecteur classique.
- Snapchat affiche **« Connexion indisponible sur iPhone »**, avec une explication et une action de partage du lien officiel pour un ordinateur. Les règles expérimentales de conversations uniquement restent dans le code pour une éventuelle solution compatible, mais le lanceur n’ouvre plus ce navigateur bloqué.
- La V1 ne propose plus les options « Masquer le fil Instagram » et « Masquer l’accueil YouTube ». Les anciennes valeurs enregistrées sont ignorées, même après mise à jour d’une installation existante. Le store WebKit n’est pas effacé.
- Les pages sont les sites officiels, avec leur propre connexion. Les sessions sont gérées par WebKit.
- Les liens externes demandent une action explicite pour ouvrir Safari. Le filtrage s’applique dans le navigateur de l’application.

## Vérification et limites

Le 23 novembre 2026, la V1 **avant l’ajout Snapchat** a compilé pour le simulateur et l’iPhone ; les **14 tests ont réussi** sur un simulateur iPhone 16 Pro sous iOS 26.5. Ils vérifient nos règles sur des fixtures WebKit et la politique de navigation, notamment les accueils conservés par défaut et les boutons Reels hors d’une balise `nav`. Ces résultats ne valident pas les modifications Snapchat du 25 novembre. L’implémentation exacte de SocialLite sur iOS reste non vérifiée.

L’accueil YouTube de la V1 a été contrôlé sur le site réel : les vidéos ordinaires sont visibles et le bouton Shorts est absent. Les corrections précédentes des variantes `.pivot-shorts` et `grid-shelf-view-model` sont conservées. Les contrôles antérieurs de recherche, lecture, commentaires, Retour, Recharger et liens sont détaillés dans le journal. Le masquage Instagram élargi utilise les routes exactes des liens, sans dépendre de leur libellé ; sa vérification sur le compte réel de l’utilisateur reste à faire après mise à jour.

La connexion réelle à Instagram, Google et Snapchat, les messages, la persistance des sessions, le plein écran, Picture in Picture, le défilement des commentaires et les interruptions réseau restent à vérifier. Les contrôles publics ci-dessus portent sur la variante mobile anglaise observée, sans compte connecté. Les recommandations sous une vidéo YouTube et les cartes Reels intégrées au fil Instagram ne sont pas couvertes par cette correction. Certains services peuvent refuser une connexion dans un navigateur intégré. Ce prototype ne comprend pas les shields système, le mode famille, les notifications de réseaux sociaux, les appels et captures Snapchat ni la lecture d’un unique Reel partagé.

Snapchat décrit officiellement les conversations sur le web et Spotlight dans sa version web. Ces descriptions concernent son produit et ne prouvent pas la compatibilité de notre navigateur iOS. [Conversations web](https://help.snapchat.com/hc/en-us/articles/7121575005332-How-to-Call-Snap-and-Chat-from-Snapchat-for-Web) · [Spotlight](https://help.snapchat.com/hc/en-us/articles/7012271311892-What-is-Spotlight).

Le [journal de validation](VALIDATION.md) distingue les résultats automatisés, les observations sur site réel et les étapes qui nécessitent ton intervention. Le [rapport V1](../validation/2026-11-23-v1-tests.json) et le [rapport précédent](../validation/2026-11-23-tests.json) sont conservés avec le projet.

Le 23 novembre, une version signée a également été installée et lancée sur l’iPhone 12 Pro Max sous iOS 26.6.1, après approbation du profil développeur par l’utilisateur. L’installation utilise `personal.horsflux.pbfncnvlal` et son profil actuel expire le 30 novembre 2026 à 14 h 06, heure d’Alger. Les essais de connexion et de messages sur l’iPhone restent à effectuer.

Le nom est provisoire. La [planche visuelle](../hors-flux-direction-visuelle.md) est un concept distinct de l’interface technique actuelle, fondée sur les composants natifs standard.

[Recherche actualisée](../hors-flux-recherche-et-demarrage.md) · [Plan complet](../sociallite-ios-build-plan.md)
