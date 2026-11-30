# Île par thème : une finition d'Émail par thème

Date : 2026-11-30
Statut : lots 1 et 2 codés. Les 23 thèmes ont leur décision ; Noctalia détache son île claire, Apple garde son encoche.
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

## Lot 2 (codé)

Les finitions existantes sont réutilisées dès qu'elles conviennent. Deux combinaisons supplémentaires, sans nouveau
paramètre : `strate`, le feuillet sans coin (assise texte, reflet sur toute l'arête), et `relief`, un voile d'accent de
10 %, un reflet texte et une ombre portée d'accent pour distinguer la surface d'un fond presque uniforme.

| Thème | Geste (atlas) | Proposition | Codé | Décision |
| --- | --- | --- | --- | --- |
| Noctalia | Profil d'origine : fondu court | `email` (défaut) | `relief` | décision de Théo du 30/11 : l'île claire se fondait dans le lilas pâle ; voile, assise et ombre d'accent la détachent, sans nouveau paramètre ni changement du reste du thème |
| Apple | Grandit autour de son centre | encoche | `email` | clé explicite ; l'encoche n'a pas de bloc Émail |
| Clair neutre | Apparaît à sa place | `email` | `relief` | voile et ombre pour détacher le clair du fond presque blanc |
| Solarized clair | Plan de coupe : deux repères | équerres fines aux coins | `estampe` | reflet texte partant de la gauche : repère sans ajouter de primitive de dessin |
| Cyberjaune | Chronométrage : rail | `trace` | `trace` | rail d'accent, épaisseur 2 px, effacé à droite ; contour et lueur réservés à l'île ouverte |
| Tokyo Night | Enseigne de ruelle | `velours` | `velours` | lumière et reflet d'accent |
| Vaporwave | Régie vidéo : une ligne s'ouvre | trace centrée | `trace` | réemploi du rail existant ; pas de nouveau paramètre de centrage |
| Synthwave | Point de fuite | `trace` | `trace` | soulignement d'accent ; contour et lueur réservés à l'île ouverte |
| Brut | Béton franc | feuillet sans coin | `strate` | tranche texte et reflet horizontal, sans rabat |
| Pluie verte | Averse typographique | `trace` | `trace` | soulignement vert |
| Rétro terminal | Atelier phosphore : deux paliers | `trace` | `trace` | assise phosphore |
| OLED | Relief nocturne | `email`, assise ombre à essayer | `relief` | l'ombre noire serait invisible sur le noir : voile et ombre d'accent, assise texte |
| Nord | Horizon froid | assise texte | `strate` | horizon sous l'île, sans coin |
| Océan | Ligne de flottaison | `petale` | `petale` | ligne d'eau et ombre d'accent |
| Everforest | Clairière : éventail | `email` | `relief` | le sombre d'origine se détache trop peu du haut des sapins : voile vert, assise texte et ombre d'accent |
| Gruvbox | Atelier minéral | feuillet sans coin | `strate` | tranche minérale, sans rabat |
| Catppuccin | Salon velours | `velours` | `velours` | voile, lumière et reflet d'accent |

## À décider

- **Théo** : Matrice passe de `point` à `pilule` (une ligne au repos). Garder ou revenir au point ?
- **Théo** : Dracula perd le contour dégradé de 2 px et la lueur sur l'île fermée (ils restent à l'île ouverte).
- **Théo / Raphaël** : Kanagawa et Papier gardent leur filet discret de 1 px sur l'île fermée. À couper pour un Émail plus
  pur ?
- **Raphaël** : les variantes Ticket de thé et Deux bourgeons de Sakura ne tiennent pas sur une ligne ; elles restent
  hors de l'île fermée.
- Les propositions du lot 2 sont arbitrées dans la colonne « Codé » ; les équerres et le centrage de trace ne justifient
  pas de nouvelle primitive.

## Preuve

`docs/superpowers/captures/iles-par-theme-lot1.webp` : île au repos, survolée et avec musique pour chaque thème du lot
(clair et sombre pour Sakura, Rose Aube et Papier), rendue hors écran avec `outils/rendu-ile.py --echelle 2`, posée sur le
haut du fond d'écran de départ du thème. Papier survolé sort en RGB du rendu logiciel de Qt : l'outil refait la
transparence d'après le cadre de l'île, donc sans son filet de 1 px sur cette vignette seulement. Rose Aube (finition
`email`) a été rendu avant et après le changement : mêmes pixels au repos, au survol et avec musique, en clair et en sombre.

`docs/superpowers/captures/iles-par-theme-lot2.webp` : les 17 thèmes du tableau avant la décision du 30/11,
chacun en clair et sombre, dans les trois états repos, survol et musique (`outils/rendu-ile.py --echelle 2`).
Les vignettes agrandissent toutes les îles de la même façon, sur le haut de leur fond de départ, sans voile ni correction de contraste ajouté au montage.
Les styles noirs d'Apple, Brut et OLED restent noirs dans les deux modes : c'est leur réglage, pas une palette claire.
Noctalia ne fixe ni palette ni fond : la planche du lot 2 utilisait `Noctalia-default` et un aplat de sa surface,
cas défavorable de référence, avant l'ajout de `ILE_EMAIL=relief`. Le résultat sur un fond personnel extrait
dynamiquement n'est pas vérifié.

`docs/superpowers/captures/iles-par-theme-noctalia.webp` : Noctalia après la décision du 30/11, clair et sombre,
au repos, survol et avec musique, sur l'aplat de sa surface (`Noctalia-default`, échelle 2). Fond, carte et accent
viennent des fonctions de `nc-theme-sync` ; les couleurs secondaires simulées ne sont pas celles du schéma complet.

Les palettes personnalisées viennent du dépôt, les intégrées des schémas Noctalia installés ; leurs couleurs d'île
sont calculées par les fonctions de `nc-theme-sync`, sans exécuter ses écritures ou ses commandes de session.
Les rendus utilisent un HOME temporaire, aucun bus D-Bus, Qt hors écran et la police Material Symbols Rounded dans
un dossier temporaire. Ils ne vérifient pas le compositeur Wayland réel ni les polices personnelles du bureau.
