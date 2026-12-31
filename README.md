# Voilebrume

Un jeu de blocs original, gratuit et open source, pensé pour Mac. Un vaste pays de forêts, de landes, de crêtes enneigées et de rivières. Tu récoltes, tu façonnes tes outils et tes armes, tu descends dans les grottes, tu te défends contre ce qui y rôde, et tu traverses le pays pour raviver cinq phares endormis.

*An original, free and open source block-building game for Mac: a continuous land of forests, ridges, rivers and caves, crafting, original creatures to fight, gliding, building, and five sleeping beacons to relight. The game is in French.*

![Bocage](docs/bocage.jpg)

| | |
| --- | --- |
| ![Lande rousse](docs/lande.jpg) | ![Rivière](docs/rive.jpg) |
| ![Rongelueur](docs/rongelueur.jpg) | ![Grotte](docs/grotte.jpg) |

## Jouer sur Mac

1. Récupère l'archive `Apple-Silicon` (puces M1 et suivantes) ou `Intel` dans les Releases quand une version y est publiée, ou fabrique-la avec `npm run mac`. Décompresse-la.
2. Glisse `Voilebrume.app` dans Applications et ouvre-la.
3. L'application n'est pas signée par un compte développeur Apple. macOS la bloque donc au premier lancement : va dans Réglages Système, Confidentialité et sécurité, puis clique sur « Ouvrir quand même ».

## Version native Apple

Le dossier `natif/` contient le même jeu écrit en Swift, avec un moteur graphique Metal. Un seul code produit l'application Mac (macOS 14 et plus, Apple Silicon et Intel) et l'application iPhone et iPad (iOS 17 et plus).

- `natif/Coeur` : le monde, la physique, les créatures, le combat, les sauvegardes et le son, sans dépendance à l'écran. `swift test` y vérifie notamment que le pays est identique à celui de la version web.
- `natif/App` : le moteur Metal (`Moteur.swift`, `Nuanceurs.metal`), l'interface SwiftUI, le clavier, la souris, le tactile et les manettes.

Pour l'ouvrir dans Xcode : `brew install xcodegen`, puis `cd natif && xcodegen && open Voilebrume.xcodeproj`. Pour un iPhone, choisis la cible `Voilebrume-iOS` et ton compte Apple dans Signing & Capabilities.

`Voilebrume --captures dossier` dessine une série de vues sans ouvrir de fenêtre. GitHub s'en sert pour contrôler le rendu à chaque envoi.

## Commandes

Les touches suivent la position physique du clavier : Z Q S D sur AZERTY, W A S D sur QWERTY.

| Action | Commande |
| --- | --- |
| Se déplacer, courir | Z Q S D, Maj |
| Sauter, puis planer | Espace, maintenu en l'air |
| Remonter dans l'eau | Espace |
| Frapper, ou creuser en maintenant | Clic gauche |
| Poser, parer, manger, bâtir un plan | Clic droit ou R |
| Raviver un phare, saluer une créature, dormir | F |
| Besace et façonnage | E |
| Choisir une matière | 1 à 7 ou molette |
| Rentrer au dernier phare | H |
| Mesures techniques | F3 |

## Armes (version native)

Toutes les armes sont propres à Voilebrume. Chacune a son geste, son coup spécial et son palier supérieur en étoilite.

| Arme | Rôle | Coup spécial |
| --- | --- | --- |
| Éventail (roche, cuivre, étoilite) | Lame rapide, pare les coups | Le troisième coup d'affilée balaie tout ce qui est devant |
| Pique-lune, pique-aurore | Allonge, repousse | Frapper en retombant d'un saut ou d'un vol double le coup |
| Maillet-cloche, maillet-carillon | Arme lourde | S'abat après un élan : l'onde frappe tout autour du point d'impact |
| Harpe de brume, harpe d'aurore | Tir chargé, sans munition | À pleine tension, la note traverse les menaces |
| Fronde à ambre | Tir rapide | Consomme un ambre par tir |
| Pavois-lanterne | Défense, porté à l'autre main | Paré au dernier instant, l'assaillant est étourdi et les tirs repartent |


1. Récolte du bois-ruban sur un tronc, puis de la roche feuilletée sous le terreau.
2. Façonne un diapason pour creuser plus vite et un éventail pour te défendre.
3. Cherche un gouffre ou une grotte à flanc de colline. Le cuivre-chant est à mi-profondeur, l'étoilite tout au fond.
4. Fabrique des lanternes : elles tiennent les échassiers à distance et empêchent les menaces d'apparaître autour.
5. Rassemble des éclats de lueur et rejoins un phare. Les souffleurs te lancent en vol plané.

| Menace | Où | Comment la battre |
| --- | --- | --- |
| Rongelueur | Grottes | Son anneau s'élargit avant de mordre : pare ou recule |
| Échassier de brume | Dehors, la nuit | Lent, il fuit la lumière des lanternes |
| Crachesel | Grottes et nuit | Immobile, il crache des éclats : approche en biais ou tire à la fronde |

Trois modes sont proposés : voyage, voyage paisible (sans menaces) et atelier libre (tout est illimité).

## Développer

Il faut Node.js 22 ou plus récent.

```sh
npm install
npm run dev      # dans le navigateur
npm start        # dans l'application
npm test         # tests unitaires
npm run mac      # fabrique les archives Mac dans release/
```

`npm run mac` signe l'application localement avec `codesign` sur Mac. Sous Linux, indique le chemin de [rcodesign](https://github.com/indygreg/apple-platform-rs) dans la variable `RCODESIGN`.

`node scripts/essai.mjs gestes`, `monde` ou `combat` jouent une partie automatique dans Chrome (variable `CHROME` pour son chemin).

## Comment ça marche

- `src/worldgen.ts` crée le relief, les rivières, les grottes, la végétation et les phares à partir d'une graine.
- `src/mesher.ts` calcule la lumière et la géométrie dans des Web Workers.
- `src/rendu.ts` peint les textures et dessine le ciel, la brume et les arêtes polies.
- `src/joueur.ts` gère la marche, la nage et le vol plané.
- `src/menaces.ts` anime les créatures hostiles, `src/outils.ts` les objets tenus et les plans de construction.
- `src/audio.ts` synthétise les sons et une musique qui s'enrichit à chaque phare.

Les parties sont enregistrées sur l'ordinateur. Celles de la version 0.2 et avant (les îles) restent listées mais ne s'ouvrent plus. Le jeu fonctionne sans connexion et n'envoie aucune donnée.

## Licence

Code sous licence [MIT](LICENSE). Voir aussi les [crédits](CREDITS.md).
