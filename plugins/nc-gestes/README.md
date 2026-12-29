# nc-gestes

Plugin Hyprland 0.57.2 des gestes d'ouverture de fenêtres de noctalia-config : seize gestes de thème dessinés
sur la vraie texture de la fenêtre, par un seul programme GL. La signature d'Émail (Rose Aube) est **la goutte** :
une goutte de l'émail de l'île (la couleur de sa pilule) gonfle dessous, pend à un col en sablier qui s'amincit jusqu'au
fil, se pince (une gouttelette suit), tombe en s'étirant un peu, puis s'ouvre en fenêtre à sa place sur un ressort
amorti. Le vrai contenu de la fenêtre y entre en fondu dès que l'appli l'a dessiné (voir plus bas) : la goutte n'est
jamais un aplat vide.

| Geste | Thème | Durée | Ce qu'on voit |
|---|---|---:|---|
| `goutte` | rose-aube | 680 ms | gonfle sous l'île (56 % du temps), col en sablier, pincement, chute, s'ouvre |
| `paravent` | sakura | 360 ms | un paravent de quatre panneaux, replié en zigzag, se déplie à plat |
| `coupe` | solarized-clair | 320 ms | deux repères de coupe en L tracent le cadre, puis le contenu le remplit en diagonale |
| `horizon` | nord | 340 ms | une ligne d'horizon s'étend au bord bas, la fenêtre remonte de derrière elle |
| `maree` | ocean | 380 ms | une ligne d'eau ondulante, ourlée d'écume, monte et découvre le contenu |
| `eventail` | everforest | 360 ms | cinq lames refermées au milieu pivotent depuis le bas jusqu'à leur place |
| `rideau` | catppuccin | 320 ms | deux pans de velours plissé, teints de l'accent, s'ouvrent depuis le milieu |
| `cathodique` | vaporwave | 300 ms | un trait de l'accent s'étire, puis s'ouvre en écran, sans éclair blanc |
| `fuite` | synthwave | 360 ms | avance depuis une ligne d'horizon, en perspective qui se redresse |
| `vantaux` | dracula | 320 ms | deux battants moulurés pivotent sur leurs gonds extérieurs |
| `balayage` | matrice | 280 ms | front tramé (Bayer 4 × 4) de gauche à droite, cellules neuves qui luisent |
| `averse` | pluie-verte | 300 ms | lignes de haut en bas par colonnes décalées, tête de colonne qui luit |
| `paliers` | retro | 290 ms | une bande s'élargit, puis s'étend en hauteur, par crans, dans un cadre |
| `contour` | oled | 300 ms | le filet du contour fait le tour depuis le haut, puis le contenu apparaît |
| `feuille` | papier | 420 ms | la feuille du dessus d'une pile, soulevée, tournée et coin corné, se pose à plat et le coin se déplie |
| `rail` | cyberjaune | 380 ms | file depuis la gauche entre deux glissières balisées, cogne, recule d'un cran ; quatre butées l'enclenchent |

Tous les gestes ont la finition de la goutte : couleurs de l'île (surface de la pilule et accent, passées par
`anchor`), bords lissés sur un pixel physique, lisibles en clair comme en sombre. Tant que l'appli n'a rien dessiné,
un geste montre une carte d'émail du thème à la place de la fenêtre, jamais une surface vide ; le contenu y entre
ensuite en fondu. « Rien dessiné » se lit sur la texture même : à chaque image, cinq points intérieurs de la surface
(centre et quarts, loin des coins, de la bordure et de l'ombre) sont relus de façon asynchrone (tampon de pixels et
barrière, sans attendre le GPU) ; tous transparents, le tampon est vide. Seule la passe du contenu est sondée, une fois
par image : avec le flou, Hyprland rappelle le geste pour le masque du flou (opaque), qui suit le geste sans être lu.
Un tampon de travail FP16 (`render:use_fp16`, sorties HDR ou 10 bits) se lit en `GL_FLOAT`, les autres en octets ; une
lecture ratée est refaite à l'image suivante et ne vaut jamais « contenu prêt ». Une appli qui s'ouvre déjà dessinée
a donc son contenu dès le premier fondu ; une appli qui garde un tampon vide (même en en attachant un second, ou en
changeant sa région d'entrée) garde la carte, aussi après la fin du mouvement, jusqu'à son vrai contenu. Repli : 1,5 s
après le premier rendu, un tampon toujours vide (ou jamais lisible) entre tel quel, **donc une surface vide**. Une
appli dont ces cinq points restent transparents (fond entièrement transparent) garde aussi la carte jusque-là. Tous
les gestes finissent en fondu sur la vraie fenêtre, au pixel près.

L'animation est seulement visuelle : la fenêtre est posée, focalisable et à sa géométrie finale dès l'ouverture.
Le plugin s'appuie sur les « transformers » de fenêtre d'Hyprland (`Render::IWindowTransformer`), sans aucun
crochet en mémoire. Seule la goutte dessine loin du cadre de la fenêtre (son col), grâce à `transformedExtents` ; les
autres gestes ont une petite marge autour du cadre (repères de coupe, battants, glissières), l'éventail aussi la
hauteur que balaient ses lames au-dessus du cadre, la marée l'écume qui part sous le bord bas, la feuille la place
de la pile et de son ombre, le rail sa course (45 % de la largeur, à gauche).

## Transitions de bureau

Cinq thèmes changent aussi de bureau à leur façon, dessinée par le plugin (réglage `BUREAUX_TRANSITION`) :

| Transition | Thème | Durée | Ce qu'on voit |
|---|---|---:|---|
| `page` | papier | 760 ms | le coin bas-droit se soulève, la feuille s'enroule et passe à gauche en montrant son dos ; en arrière, la page revient se poser |
| `pluie` | matrice | 560 ms | l'ancien bureau tombe par colonnes décalées, une traîne de l'accent s'éteint derrière chacune |
| `paravent` | au choix | 520 ms | l'ancien bureau se replie en accordéon de quatre panneaux, en perspective, puis s'efface |
| `noren` | sakura | 380 ms | l'ancien bureau est un rideau fendu en cinq pans, qui se lèvent l'un après l'autre ; en arrière, le rideau retombe |
| `rail` | cyberjaune | 590 ms | le bureau devient une plaque à coins coupés, file entre deux glissières balisées, et quatre butées verrouillent la suivante |
| `vhs` | vaporwave | 380 ms | l'écran se bombe et l'image défile en hauteur, la barre noire passe avec ses lignes décalées |

Au changement de bureau (`workspace.active`), l'ancien bureau reste rendu une image, le nouveau caché ; un élément de
la passe de rendu (`RENDER_POST_WINDOWS`, après les fenêtres, avant la barre et l'île) en copie l'image. Ensuite le
nouveau bureau est rendu en direct et l'élément dessine la transition entre les deux images, plein écran. Sans image
rendue en 250 ms, à la fin, à la mise en veille de l'écran ou au déchargement, tout est rendu à Hyprland. Laissés à
l'animation native : bureaux spéciaux, écrans en veille ou tournés, bureau déplacé d'un écran à l'autre. Détails et risques :
`docs/superpowers/specs/2026-11-30-transitions-bureau.md`.

Au pavé tactile, `noren`, `rail` et `vhs` suivent le doigt : la place de la transition est le décalage qu'Hyprland donne
au bureau quitté. Lâchée, elle va au bout ou revient, depuis l'endroit où elle était. `page`, `pluie` et `paravent`
laissent le glissé à Hyprland. Avec les six, un glissé commencé dans les deux images qui suivent un changement au clavier
est annulé, et la transition continue.

## Dans la session

Tout est automatique, sans root :

- `install.sh` copie `Makefile` et `src/` dans `~/.local/share/nc/plugins/nc-gestes`, puis lance `nc-plugin-sync`
  s'il y a les en-têtes (pas en `--files-only`).
- `nc-plugin-sync`, lancé aussi en arrière-plan au démarrage de la session (`nc/session.lua`), compile vers
  `~/.local/lib/noctalia-config/nc-gestes.so` seulement quand le commit d'Hyprland ou les sources changent
  (`nc-gestes.abi`), puis charge le plugin. Sans session, sans en-têtes, sans compilateur, ou avec les en-têtes
  d'un autre commit qu'Hyprland en cours : il ne fait rien et sort avec 0.
- `nc.gestes_sync()` (`nc/energie.lua`, à chaque chargement de la config) envoie `set enabled/mode/speed` puis
  `set bureau` : le geste et la transition du thème, ou `natif` pour un geste ou une transition native ou `auto` ;
  coupés avec les animations (réglage, caractère `aucun`, Économie, « Aucun effet », mode jeu, « Aucune sur batterie »
  de l'île) ; durée suivant la vitesse des animations et le caractère, un peu plus courte sur batterie en « Douces ».
- L'île (`Ile.qml`) envoie `anchor` (avec la surface de sa pilule et l'accent du thème) quand la pilule au repos ou le
  thème change, jamais pendant un ressort ; `nc-plugin-sync` la redemande après un chargement
  (`qs -c nc-ile ipc call ile gestesAncre`).

## Compiler

Il faut les en-têtes d'Hyprland (`pkg-config --exists hyprland`) et `g++`.

```sh
make -C plugins/nc-gestes          # produit plugins/nc-gestes/nc-gestes.so
```

Le `.so` ne vaut que pour l'Hyprland contre lequel il a été compilé : un `.so` d'une autre version est refusé au
chargement, avec une notification, sans rien enregistrer.

## Charger à la main

```sh
hyprctl plugin load "$PWD/plugins/nc-gestes/nc-gestes.so"
hyprctl plugin unload "$PWD/plugins/nc-gestes/nc-gestes.so"
```

Au déchargement, les gestes sont retirés de toutes les fenêtres et les transitions de bureau rendues à Hyprland, même
au milieu d'une animation, et les programmes GL sont libérés.

## Commandes

```sh
hyprctl nc-gestes status                       # état en JSON
hyprctl nc-gestes anchor <écran> <x> <y> <l> <h> [<#surface> <#accent>]  # pilule de l'île au repos (logique,
                                               # locale à l'écran) et ses couleurs, dont la goutte est faite
hyprctl nc-gestes set enabled 0                # ou 1
hyprctl nc-gestes set mode natif               # un geste du tableau, ou « natif » (aucun)
hyprctl nc-gestes set bureau page              # une transition de bureau du tableau, ou « natif »
hyprctl nc-gestes set speed 1.25               # 0.1 à 10 ; divise la durée de base
```

Sans ancre envoyée, la pilule est supposée centrée en haut de l'écran (184 × 34 à 10 px du bord) ; sans couleurs, la
goutte prend l'émail vert sombre de la maquette.

Fenêtres laissées à l'animation native : plein écran, espace spécial (terminal déroulant), fenêtres de moins de
80 × 80, cachées ou « override-redirect ».

## Repli

Si le plugin n'est pas chargé (pas d'en-têtes, version d'Hyprland différente, moteur de rendu autre que GL), ou si
le programme GL ne compile pas, rien ne change : l'animation `windowsIn` d'Hyprland reste celle du thème. Pour
chaque geste, `nc/apparence.lua` (réglage `FENETRES_GESTE`) garde une animation native proche. Le plugin ne remplace
l'animation native que pour les fenêtres auxquelles il attache réellement un geste.
Les transitions de bureau du plugin ont de même un repli natif dans `nc/apparence.lua` (réglage `BUREAUX_TRANSITION`).
Une version plus ancienne du plugin restée chargée (nc-plugin-sync n'a pas pu la remplacer) refuse un geste qu'elle ne
connaît pas et rejette toute la commande : `nc.gestes_sync` (`nc/energie.lua`) renvoie alors la même configuration en
`mode natif`, ce qui garde le repli natif et respecte `enabled 0`.
