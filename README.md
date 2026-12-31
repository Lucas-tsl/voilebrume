# Voilebrume

Un jeu de blocs original, gratuit et open source, pensé pour Mac. Des îles dérivent au-dessus d'une mer de brume. Tu creuses, tu bâtis, tu planes d'une île à l'autre et tu ravives cinq phares endormis.

*An original, free and open source block-building game for Mac: floating islands, gliding, digging, building, and five sleeping beacons to relight. The game is in French.*

![Orgues d'ambre](docs/orgues.jpg)

| | |
| --- | --- |
| ![Jardin de corail](docs/corail.jpg) | ![Aurore après le réveil des phares](docs/nuit.jpg) |

## Jouer sur Mac

1. Télécharge l'archive `Apple-Silicon` (puces M1 et suivantes) ou `Intel` dans les Releases, puis décompresse-la.
2. Glisse `Voilebrume.app` dans Applications et ouvre-la.
3. L'application n'est pas signée par un compte développeur Apple. macOS la bloque donc au premier lancement : va dans Réglages Système, Confidentialité et sécurité, puis clique sur « Ouvrir quand même ».

## Commandes

Les touches suivent la position physique du clavier : Z Q S D sur AZERTY, W A S D sur QWERTY.

| Action | Commande |
| --- | --- |
| Se déplacer, courir | Z Q S D, Maj |
| Sauter, puis planer | Espace, maintenu en l'air |
| Creuser | Clic gauche maintenu |
| Poser | Clic droit ou R |
| Raviver un phare, saluer une créature | F |
| Besace et façonnage | E |
| Choisir une matière | 1 à 7 ou molette |
| Rentrer au dernier phare | H |
| Mesures techniques | F3 |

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

`node scripts/essai.mjs gestes` et `node scripts/essai.mjs monde` jouent une partie automatique dans Chrome (variable `CHROME` pour son chemin).

## Comment ça marche

- `src/worldgen.ts` crée les îles, la végétation et les phares à partir d'une graine.
- `src/mesher.ts` calcule la lumière et la géométrie dans des Web Workers.
- `src/rendu.ts` peint les textures et dessine le ciel, la brume et les arêtes polies.
- `src/joueur.ts` gère la marche et le vol plané.
- `src/audio.ts` synthétise les sons et une musique qui s'enrichit à chaque phare.

Les parties sont enregistrées sur l'ordinateur. Le jeu fonctionne sans connexion et n'envoie aucune donnée.

## Licence

Code sous licence [MIT](LICENSE). Voir aussi les [crédits](CREDITS.md).
