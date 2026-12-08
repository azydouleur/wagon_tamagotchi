Dépôt GitHub : https://github.com/azydouleur/wagon_tamagotchi

Nous sommes quatre développeurs.

**Règles communes :**

- Analyse le code existant avant de proposer des modifications.
- Respecte strictement le schéma de base de données existant.
- Ne crée aucune migration sans validation collective.
- Respecte les conventions Ruby on Rails et privilégie les fonctionnalités natives.
- Travaille en silo : routes, controller, vue, tests.
- Vérifie les versions des gems installées.
- N'effectue aucun push direct sur master.
- Utilise des noms de méthodes et des commentaires en anglais.
- Respecte le design Figma mobile-first.
- L'application est en anglais.
- La correction, les scores, les XP et les niveaux sont calculés par Ruby, jamais directement par l'IA.
- Chaque challenge comporte cinq questions et quatre propositions par question, avec une seule bonne réponse.
- Une réponse validée ne peut plus être modifiée.
- Aucune fiche de révision n'est prévue.
- Chaque fonctionnalité doit être testée avant de créer une Pull Request.

## Stack

Ruby 3.3.5, Rails 8.1, PostgreSQL, Hotwire (importmap), Bootstrap 5.3, Devise, ruby_llm 1.16.

## Commandes

- `bin/setup` : installer le projet
- `bin/dev` : lancer l'application
- `bin/rails test` : lancer les tests
- `bin/rubocop` : vérifier le style
- `bin/ci` : tout vérifier avant une PR (style, sécurité, tests, seeds)

## Tests

- Les tests ne font aucun appel réel à l'IA : remplacer `client_factory` par un faux client.
