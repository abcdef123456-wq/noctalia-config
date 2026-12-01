# Transitions de bureau par thème (30 novembre 2026)

Demande de Théo : « avancer les thèmes : s'il faut créer des transitions, par exemple Papier : tu changes de bureau
comme une feuille ». Chaque thème a maintenant son passage d'un bureau à l'autre, accordé à son geste d'ouverture des
fenêtres et à son atlas. Papier tourne une vraie page ; Matrice et Sakura ont aussi une transition dessinée.

## Comment Hyprland 0.57.2 anime un changement de bureau

Lu dans les sources de la 0.57.2 (`src/output/Monitor.cpp`, `src/animation/WorkspaceAnimationController.cpp`,
`src/render/Renderer.cpp`) :

- `CMonitor::changeWorkspace` rend l'ancien bureau invisible, le nouveau visible, puis lance
  `Animation::Workspace::startAnimation` sur l'ancien (sortie) et le nouveau (entrée). Le sens (`left`) suit les numéros
  des bureaux. L'événement `workspace.active` (bus d'événements, ouvert aux plugins) part juste après.
- Chaque bureau porte deux variables animées : `m_renderOffset` (décalage de toutes ses fenêtres) et `m_alpha`. Ce sont
  les seules choses animées : le fond d'écran et les calques (barre, île) ne bougent pas.
- Styles : `slide`, `slidevert`, `fade`, `slidefade N%`, `slidefadevert N%`. Un mot après le nom (`top`, `bottom`,
  `left`, `right`) fixe le côté, quel que soit le numéro ; un pourcentage négatif inverse le sens. Les feuilles
  d'animation `workspacesIn` et `workspacesOut` (filles de `workspaces`) donnent à l'entrée et à la sortie des styles,
  durées et courbes différents. `specialWorkspace` est à part (terminal déroulant, bloc-notes).
- Pendant l'animation, `shouldRenderWindow` rend les fenêtres d'un bureau qui s'anime même s'il n'est plus visible ;
  `m_forceRendering` (public) force ce rendu hors animation.

## Ce qu'un plugin peut accrocher proprement

| Piste | Verdict |
|---|---|
| `IWindowTransformer` sur les fenêtres des deux bureaux | Possible, mais la feuille ne serait faite que des fenêtres : le fond et les trous entre fenêtres ne tourneraient pas avec la page. Écarté. |
| Instantané d'un bureau par le moteur (`makeSnapshotFB`, `renderWorkspace` en mode scène) | `beginRender`, `renderWorkspace` et `m_context` sont `protected` ; `makeSnapshotFB(fenêtre, mode)` n'existe que pour le partage d'écran. Écarté. |
| **Élément de passe à `RENDER_POST_WINDOWS`** | Retenu. API publique (`render.stage`, `IHyprRenderer::addPassElement`, `IPassElement` de type `EK_CUSTOM`). Exécuté après les fenêtres et avant les calques du haut : il voit l'image du bureau entier (fond, calques du bas, fenêtres) déjà dessinée dans le tampon. |
| Crochets en mémoire (trampolines) | Inutiles : aucun. |

Mécanisme retenu (`plugins/nc-gestes/src/Bureau.cpp`) :

1. `workspace.active` : le plugin retient le bureau actif de chaque écran. Au changement, il remplace l'animation native :
   l'ancien bureau reste rendu tel quel (`m_forceRendering`, alpha 1, décalage 0), le nouveau est caché (alpha 0).
2. Première image : l'élément de passe copie le tampon (`glBlitFramebuffer`) : c'est l'ancien bureau, figé.
3. Au tick suivant, le plugin rend la main : l'ancien bureau n'est plus rendu, le nouveau l'est, en direct.
4. Images suivantes : l'élément copie l'image du nouveau bureau (en direct) et dessine par-dessus, plein écran, la
   transition entre les deux images (un seul programme GL, `FRAG_BUREAU`). Les calques du haut (barre, île) restent
   au-dessus, en direct.
5. À la fin, ou si aucune image n'est rendue en 250 ms (écran éteint, plein écran envoyé directement à l'écran), tout
   est rendu à Hyprland ; au déchargement du plugin aussi, même au milieu d'une transition.

Les captures (partage d'écran d'un bureau, instantanés de fenêtres : `m_renderingCapture`, `m_renderingSnapshot`)
n'ont jamais de transition. Une capture d'écran entier (`grim`) montre la transition, comme l'écran.

## Une transition par thème

`BUREAUX_TRANSITION` (clé de thème, choix de `nc-reglages`, `nc/apparence.lua`), câblée comme `FENETRES_GESTE` :
`auto` = `ANIM_BUREAUX`, comme avant ; noctalia reste sur `auto` (style.conf identique à main à l'octet). Coupée avec
les animations comme les gestes : réglage, caractère `aucun`, Économie, « Aucun effet », mode jeu, « Aucune sur
batterie » (`nc.gestes_sync`).

| Thème | Transition | Entrée / sortie natives | Durée (× 350 ms) | Courbe |
|---|---|---|---:|---|
| papier | `page` (plugin) | repli : `slide` / `slidefade 8%` | 1,1 | sans rebond |
| matrice | `pluie` (plugin) | repli : `slide top` / `slidefade bottom 40%` | 0,9 | — |
| sakura | `paravent` (plugin) | repli : `slidefade right 25%` | 1,1 | douce |
| apple | `espaces` | `slide` | 1,15 | se pose |
| brutaliste | `coupure` | `slide` | 0,6 | accélère, s'arrête net |
| catppuccin | `voile` | `slidefade 20%` | 1 | douce |
| clair-neutre | `fondu` | `fade` | 0,7 | — |
| cyberjaune | `rail` | `slide` | 0,8 | s'enclenche (dépasse de 4 %) |
| dracula | `crepuscule` | `slidefadevert -25%` (descend) | 1,2 | — |
| everforest | `feuillage` | `slidefade 35%` | 1,2 | douce |
| gruvbox | `volet` | `slide top` (toujours d'en haut) | 0,9 | sèche |
| kanagawa | `courant` | `slide` | 1,4 | longue, coulée |
| nord | `horizon` | `slidefade bottom 12%` (monte) | 1,25 | douce |
| ocean | `houle` | `slidefadevert 30%` | 1,4 | lente houle |
| oled | `extinction` | `fade` ; la sortie en 0,45 | 1 | — |
| pluie-verte | `ruissellement` | `slidefade top 30%` (coule vers le bas) | 1,1 | — |
| retro | `saccade` | `slide` | 0,55 | linéaire |
| rose-aube | `rosee` | `slidefade top 6%` | 1,2 | se pose avec un petit rebond |
| solarized-clair | `planche` | `slidevert` | 0,9 | sèche |
| synthwave | `vitesse` | `slidefade 60%` | 0,75 | élan, léger dépassement |
| tokyo | `neon` | `slide bottom` (toujours d'en bas) | 0,85 | — |
| vaporwave | `vhs` | `slidefadevert 60%` | 1 | linéaire |

Transitions du plugin (durées de base, divisées par la vitesse des animations et le caractère, comme les gestes) :

- **page** (760 ms) : le coin bas-droit se soulève, la feuille s'enroule sur un cylindre et passe à gauche en montrant
  son dos (le papier de l'île, l'encre de la page en transparence), son ombre portée sur le bureau dessous. Vers un
  bureau de plus petit numéro, la page du nouveau bureau revient se poser sur l'ancien.
- **pluie** (560 ms) : l'ancien bureau tombe par colonnes décalées en virant à l'accent de l'île ; une traîne en
  cellules qui scintillent s'éteint derrière chaque colonne.
- **paravent** (520 ms) : l'ancien bureau se replie en accordéon de quatre panneaux, en perspective, charnières à
  l'accent, contre le bord gauche (vers la droite en revenant en arrière), puis s'efface.

Planche : `docs/superpowers/maquettes/planche-transitions-bureau.webp` (Hyprland 0.57.2 imbriqué, deux bureaux de
vraies fenêtres kitty, plugin ralenti 4 fois et natives 3 fois pour la capture).

## Changement de Papier

Papier avait `FENETRES_ANIMATIONS = non` et `FENETRES_CARACTERE = aucun` : aucune animation, ni geste, ni transition.
Pour que la page tourne, Papier passe à `FENETRES_ANIMATIONS = oui` et `FENETRES_CARACTERE = sec` (comme son île,
`ILE_ANIM = sec`) : page en environ 420 ms, et son geste `feuille` à l'ouverture des fenêtres devient visible.

## Risques et limites

- **Plusieurs écrans** : une transition par écran, sur l'écran du bureau qui change ; les autres écrans sont rendus
  normalement. Un bureau déplacé d'un écran à l'autre pendant une transition l'arrête net (`workspace.moveToMonitor`,
  et revérifié à chaque tick : écran éteint, en veille DPMS ou disparu, bureau qui n'est plus sur l'écran) ; l'opacité
  d'un ancien bureau parti sur un autre écran n'est pas touchée. Le nouveau bureau permuté sur un autre écran avant la
  première image (`swapactiveworkspaces`, qui ne relance pas son animation) y retrouve son opacité, sauf si une
  animation native a pris la main. Un écran branché après le chargement du plugin a son premier
  changement de bureau en natif. Écran tourné (`transform`) : animation native (le dessin suppose l'orientation
  normale).
- **Coupe-circuit** : `set enabled 0` ou `set bureau natif` (animations coupées, Économie, mode jeu…) arrête aussitôt
  une transition en cours.
- **Bureaux spéciaux** (terminal déroulant, bloc-notes) : jamais touchés (`specialActive`, animation native). Un bureau
  spécial ouvert pendant une transition figure dans les images copiées (il est dessiné avant les fenêtres épinglées et
  l'élément).
- **Plein écran** : un jeu en plein écran envoyé directement à l'écran (`direct_scanout`) peut ne rendre aucune image :
  au bout de 250 ms le plugin rend la main (bascule sèche). En mode jeu, les animations sont coupées de toute façon.
- **Disposition scrolling (Kanagawa, Papier)** : la copie prend ce qui est à l'écran, colonnes visibles comprises ;
  rien de particulier. Kanagawa garde une transition native (`courant`).
- **Contenu figé** : l'ancien bureau est une image figée pendant la transition (comme les fenêtres qui se ferment) ; le
  nouveau est en direct.
- **Couleurs** : copies en ARGB8888 ; sur un écran 10 bits ou HDR, la transition perd un peu de précision pendant
  ses 0,4 à 0,8 s, l'image finale est celle d'Hyprland.
- Non vérifié sur une vraie session (seulement dans l'Hyprland imbriqué), ni sur plusieurs écrans réels.

## Décisions pour Théo et Raphael

- Papier passe en animations « sec » (voir plus haut) : à valider, ou revenir à `aucun` (plus de page).
- Retro garde `FENETRES_CARACTERE = aucun` : sa transition `saccade` est alors presque instantanée, comme son geste ;
  passer Retro en `sec` la rendrait visible.
- D'autres transitions dessinées (Rose Aube, Nord…) peuvent suivre le même mécanisme : il suffit d'un mode de plus
  dans `FRAG_BUREAU`.
