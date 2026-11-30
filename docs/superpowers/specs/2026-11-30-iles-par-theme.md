# Île par thème : une finition d'Émail par thème

Date : 2026-11-30
Statut : lot 1 codé sur `feat/iles-par-theme` (Sakura, Dracula, Rose Aube, Matrice, Papier, Kanagawa). Les autres thèmes
gardent l'Émail d'origine ; leur colonne « proposition » n'est pas codée.
Point de départ : les planches de Raphaël (PR #60, commentaire du 27/11 : 23 thèmes × 3 pistes, états replié,
notifications et musique) et son code de la PR #60 (Sakura en trois variantes, Dracula biseauté sans chauve-souris).
Rien n'est repris tel quel de la PR #60 : elle part de l'ancienne île sur plusieurs lignes. Seules les idées sont portées.

## Règles qui ne bougent pas

Voir `2026-11-25-refonte-ile-lanceur-goutte-decisions.md` (points 2 à 4) :

- surface mate teintée par le thème, arêtes douces, **un seul** reflet fin en haut ;
- ni verre flou, ni gros contour ;
- au repos, une ligne à la hauteur de la barre, avec son contenu actuel (heure, météo, date, indicateurs) ;
- le survol agrandit un peu l'île (loupe, progression) et n'ouvre jamais la recherche ; le clic reste celui de la PR #67.

Chaque thème ne change donc que la **finition** de cet émail. Elle reste dans la famille de son geste d'ouverture de
fenêtre (plugin `nc-gestes`, atlas `docs/superpowers/maquettes/atlas-*.webp`).

## Mécanisme

Une seule clé, `ILE_EMAIL`, posée par le thème (`reglages` du JSON) et réglable dans nc-reglages → Île → « Finition de
l'île fermée ». Absente ou inconnue : `email`, l'allure d'origine, au pixel près.

La table des finitions est dans `nc-ile/Couleurs.qml` (`finitions`), dessinée par le bloc Émail de `Ile.qml` (pilule et
rectangle fermés, survol, bannière, carte ; les pages ouvertes gardent leur fond). Chaque finition règle seulement :

| Champ | Rôle |
| --- | --- |
| `voile` | part de l'accent posée sur la surface (0 : le fond du thème tel quel) |
| `lumiere` | lumière douce du haut : blanche ou teintée d'accent |
| `reflet`, `debut`, `pic`, `fin` | couleur du reflet fin (blanc, accent, texte) et sa course le long de l'arête |
| `assise` | filet d'un pixel sous l'île (accent, ombre, texte) : l'épaisseur de l'émail, pas un contour |
| `trace` | l'assise vive à gauche, effacée à droite, sur 2 px |
| `coin` | coin haut droit replié |
| `portee` | ombre portée d'accent sous l'île fermée : deux aplats décalés de 2 et 4 px, sans flou |

Pas de fichier QML par thème ; aucun flou ; un seul reflet en haut dans tous les cas.

## Lot 1 (codé)

| Thème | Geste (atlas) | Finition | Surface | Arête | Reflet | Accent | Motif | Piste de Raphaël |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Rose Aube | Émail : la goutte | `email` | fond du thème | douce, sans filet | blanc, centré (0 → 0,46 → 0) | aucun au repos | aucun | 01 Arche d'aube : c'est la référence Émail, gardée telle quelle |
| Sakura | Paravent : deux volets | `petale` | voile rosé (accent 10 %), un cran plus soutenu que le fond | assise rose dessous (accent 60 % en clair, 45 % en sombre) et ombre portée rosée (accent 14 % / 22 %, deux aplats) | blanc, large et symétrique (0,35 → 0,5 → 0,35), comme deux volets | voile, assise et ombre | aucun | 01 Pétale (capsule de papier rosé, filet rose) ; ni ticket ni deux bourgeons : l'île reste une ligne. Sur main, l'île de Sakura clair (#fff5f7) se fondait déjà dans son fond d'écran : l'ombre portée corrige ce défaut |
| Dracula | Cour du château : deux vantaux | `velours` | violet fumé (accent 5 %) | biseau : ombre d'un pixel dessous | lavande, centré | lumière et reflet teintés d'accent | aucun (pas de chauve-souris) | 01 Pénombre + le « contour biseauté » du dernier essai, rendu en lumière au lieu d'un trait ; contour et lueur ne restent qu'à l'île ouverte (`ILE_CONTOUR_FERMEE=non`) |
| Kanagawa | Chenal d'encre : le courant des colonnes | `estampe` | encre indigo du thème | douce ; le filet discret d'avant reste (`ILE_CONTOUR_FERMEE=oui`, 1 px) | papier chaud (texte du thème à 85 %), plein à gauche, encore vif au quart, effacé à droite (1 → 0,22 → 0,12) : la lèvre de la vague | filet discret d'avant | aucun | 01 Estampe (« la lèvre de la vague forme le toit ; le reste demeure calme ») |
| Papier | Épreuves : une feuille glisse d'une pile | `feuillet` | crème du thème, coins carrés (`ILE_RAYON=carre`, inchangé) | assise grise (texte 14 %) : la tranche de la feuille | blanc, sur toute l'arête | filet discret d'avant (1 px) | coin haut droit replié | 01 Feuillet plié (« un coin replié donne la profondeur ; rouge réservé aux marques ») |
| Matrice | Console en points : balayage de gauche à droite | `trace` | noir du thème, à peine vert (accent 3 %) | soulignement vert de 2 px, vif à gauche, effacé à droite | blanc, centré (d'origine) | le soulignement seul | aucun | 03 Trace fantôme (« un soulignement vert suffit ») ; la forme passe de `point` à `pilule` pour tenir une ligne au repos, comme Raphaël l'avait fait |

Clair et sombre : chaque finition calcule ses couleurs depuis la palette (`Couleurs.sombre`), sans valeur en dur par thème.

## Autres thèmes (non codés : Émail d'origine)

| Thème | Geste (atlas) | Proposition | Piste de Raphaël à regarder |
| --- | --- | --- | --- |
| Noctalia | Profil d'origine : fondu court | `email` (défaut) | — |
| Apple | Grandit autour de son centre | forme `encoche` : pas de bloc Émail, rien à changer | — |
| Clair neutre | Apparaît à sa place | `email` | — |
| Solarized clair | Plan de coupe : deux repères | nouvelle finition « repères » (deux équerres fines aux coins), à dessiner | cadre de coupe |
| Cyberjaune | Chronométrage : rail | `trace` (le rail) | — |
| Tokyo Night | Enseigne de ruelle | `velours` (reflet d'accent) | — |
| Vaporwave | Régie vidéo : une ligne s'ouvre | `trace` centrée (à ajouter si retenu) | — |
| Synthwave | Point de fuite | `trace` | — |
| Brut | Béton franc | `feuillet` sans coin (assise seule) | Béton franc |
| Pluie verte | Averse typographique | `trace` | — |
| Rétro terminal | Atelier phosphore : deux paliers | `trace` | — |
| OLED | Relief nocturne | `email` (assise ombre à essayer) | — |
| Nord | Horizon froid | assise texte (ligne d'horizon) | — |
| Océan | Ligne de flottaison | `petale` (assise d'accent = ligne d'eau) | — |
| Everforest | Clairière : éventail | `email` | — |
| Gruvbox | Atelier minéral | `feuillet` sans coin | — |
| Catppuccin | Salon velours | `velours` | — |

## À décider

- **Théo** : Matrice passe de `point` à `pilule` (une ligne au repos). Garder ou revenir au point ?
- **Théo** : Dracula perd le contour dégradé de 2 px et la lueur sur l'île fermée (ils restent à l'île ouverte).
- **Théo / Raphaël** : Kanagawa et Papier gardent leur filet discret de 1 px sur l'île fermée. À couper pour un Émail plus
  pur ?
- **Raphaël** : les variantes Ticket de thé et Deux bourgeons de Sakura ne tiennent pas sur une ligne ; elles restent
  hors de l'île fermée.
- **Raphaël** : valider les propositions des autres thèmes avant le lot 2.

## Preuve

`docs/superpowers/captures/iles-par-theme-lot1.webp` : île au repos, survolée et avec musique pour chaque thème du lot
(clair et sombre pour Sakura, Rose Aube et Papier), rendue hors écran avec `outils/rendu-ile.py --echelle 2`, posée sur le
haut du fond d'écran de départ du thème. Papier survolé sort en RGB du rendu logiciel de Qt : l'outil refait la
transparence d'après le cadre de l'île, donc sans son filet de 1 px sur cette vignette seulement. Rose Aube (finition
`email`) a été rendu avant et après le changement : mêmes pixels au repos, au survol et avec musique, en clair et en sombre.
