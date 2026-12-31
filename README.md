# Voilebrume

Un jeu de blocs original, gratuit et open source, pensé pour Mac. Des îles dérivent au-dessus d'une mer de brume. Tu récoltes, tu façonnes tes outils et tes armes, tu descends dans les grottes, tu te défends contre ce qui y rôde, et tu planes d'île en île pour raviver cinq phares endormis.

*An original, free and open source block-building game for Mac: floating islands, caves, crafting, original creatures to fight, gliding, building, and five sleeping beacons to relight. The game is in French.*

![Orgues d'ambre](docs/orgues.jpg)

| | |
| --- | --- |
| ![Jardin de corail](docs/corail.jpg) | ![Aurore après le réveil des phares](docs/nuit.jpg) |
| ![Rongelueur](docs/rongelueur.jpg) | ![Grande salle sous une île](docs/grotte.jpg) |

## Jouer sur Mac

1. Récupère l'archive `Apple-Silicon` (puces M1 et suivantes) ou `Intel` dans les Releases quand une version y est publiée, ou fabrique-la avec `npm run mac`. Décompresse-la.
2. Glisse `Voilebrume.app` dans Applications et ouvre-la.
3. L'application n'est pas signée par un compte développeur Apple. macOS la bloque donc au premier lancement : va dans Réglages Système, Confidentialité et sécurité, puis clique sur « Ouvrir quand même ».

## Commandes

Les touches suivent la position physique du clavier : Z Q S D sur AZERTY, W A S D sur QWERTY.

| Action | Commande |
| --- | --- |
| Se déplacer, courir | Z Q S D, Maj |
| Sauter, puis planer | Espace, maintenu en l'air |
| Frapper, ou creuser en maintenant | Clic gauche |
| Poser, parer, manger, bâtir un plan | Clic droit ou R |
| Raviver un phare, saluer une créature, dormir | F |
| Besace et façonnage | E |
| Choisir une matière | 1 à 7 ou molette |
| Rentrer au dernier phare | H |
| Mesures techniques | F3 |

## Premiers pas

1. Récolte du bois-ruban sur un tronc, puis de la roche feuilletée sous le terreau.
2. Façonne un diapason pour creuser plus vite et un éventail pour te défendre.
3. Descends dans le puits de l'île. Le cuivre-chant est à mi-profondeur, l'étoilite tout au fond.
4. Fabrique des lanternes : elles tiennent les échassiers à distance et empêchent les menaces d'apparaître autour.
5. Rassemble des éclats de lueur et vole jusqu'à un phare.

| Menace | Où | Comment la battre |
| --- | --- | --- |
| Rongelueur | Grottes | Son anneau s'élargit avant de mordre : pare ou recule |
| Échassier de brume | Dehors, la nuit | Lent, il fuit la lumière des lanternes |
| Crachesel | Grottes et nuit | Immobile, il crache du sel : approche en biais ou tire à la fronde |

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

- `src/worldgen.ts` crée les îles, la végétation et les phares à partir d'une graine.
- `src/mesher.ts` calcule la lumière et la géométrie dans des Web Workers.
- `src/rendu.ts` peint les textures et dessine le ciel, la brume et les arêtes polies.
- `src/joueur.ts` gère la marche et le vol plané.
- `src/menaces.ts` anime les créatures hostiles, `src/outils.ts` les objets tenus et les plans de construction.
- `src/audio.ts` synthétise les sons et une musique qui s'enrichit à chaque phare.

Les parties sont enregistrées sur l'ordinateur. Le jeu fonctionne sans connexion et n'envoie aucune donnée.

## Licence

Code sous licence [MIT](LICENSE). Voir aussi les [crédits](CREDITS.md).
