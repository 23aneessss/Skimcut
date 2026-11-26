# Product

## Register

product

## Users

Application personnelle pour le propriétaire de l’iPhone, en français, développée sur son Mac. Il souhaite conserver les conversations et la consultation intentionnelle des réseaux sociaux. Les essais de compte et les confirmations système lui appartiennent ; identifiants, cookies et messages restent hors des journaux.

## Product Purpose

Navigateur SwiftUI/WebKit local, sans abonnement ni backend, développé indépendamment de SocialLite. La priorité actuelle est Instagram et YouTube. Sur Instagram, un Reel choisi depuis un message, le fil, la recherche ou une Story peut être regardé seul ; une tentative de passer au suivant doit interrompre le lecteur et ramener à la page d’origine. Les Stories restent normales, choix confirmé par l’utilisateur. Sur YouTube, les Shorts doivent être bloqués entièrement, tout en gardant les vidéos habituelles. Les accueils ordinaires restent accessibles. Snapchat est hors du travail actuel.

## Brand Personality

Le nom « Hors Flux » et la planche visuelle sont des propositions non approuvées. Conserver l’apparence native utilitaire du prototype et une rédaction française claire. Ne pas transformer une correction fonctionnelle en refonte de marque.

## Anti-references

Éviter les flux qui enchaînent automatiquement les vidéos courtes, la navigation qui cache l’endroit d’origine, les accueils vides imposés et les barres de navigateur qui prennent la place du contenu. Ne pas présenter une capacité non vérifiée comme fonctionnelle.

## Design Principles

- Préserver une action intentionnelle sans offrir un enchaînement infini.
- Garder messages, recherche, commandes de lecture, commentaires et Stories utilisables.
- Donner la priorité à la page web, avec des commandes natives compactes et accessibles.
- Expliquer le blocage et fournir un retour déterministe vers le contexte précédent.
- Préserver les sessions et limiter les permissions à l’action demandée, avec confirmation iOS.

## Accessibility & Inclusion

Le handoff demande VoiceOver, Dynamic Type, modes clair/sombre et Reduce Motion. Utiliser les composants et couleurs sémantiques iOS, des cibles tactiles d’au moins 44 points et une disposition adaptée au clavier et à la rotation. Le blocage d’un changement de Reel ne doit pas intercepter le défilement des commentaires, les petits mouvements de doigt ou les carrousels horizontaux.

Sources locales : CONTEXT-HANDOFF.md, HorsFlux/README.md, sociallite-ios-build-plan.md et les choix utilisateur confirmés dans le chat.
