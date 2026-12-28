# Raccourcis clavier

Les touches sont nommées comme sur une disposition **US** ; les raccourcis sont définis par la **position** des touches, ils
marchent donc de la même façon avec un clavier AZERTY (par exemple `` ` `` est la touche `²`, sous Échap). **Super** est la
touche Windows.

Ce document nomme les lettres comme sur une disposition US. Sur un clavier AZERTY, la touche US `A` porte un `Q` (et
`Q` → `A`, `W` → `Z`, `Z` → `W`, `M` → `,`) ; en QWERTZ, `Y` et `Z` sont échangées. La fiche **Super + /** et la page
Raccourcis de l'île, elles, affichent les lettres de ta disposition (fr, be, ch, de) : lis-les là-bas pour les noms exacts.

La fiche s'affiche aussi à l'écran avec **Super + /**. Elle est lue en direct dans ta config : un raccourci que tu ajoutes
avec une description (`{ description = "Section|Texte" }`, voir `~/.config/hypr/nc/raccourcis.lua`) y apparaît tout seul.
La commande `nc-keys` donne la même liste dans le terminal. Tes propres raccourcis : `nc-raccourci ajoute "Super+B" "firefox" "Navigateur"` (rangés dans `~/.config/nc/raccourcis.conf`,
section « Mes raccourcis » de la fiche).

## Applis et barre

| Touches | Action |
|---|---|
| `Super` + `Entrée` | Terminal |
| `Super` + `X` | Espace de code : le sélecteur de projets de l'île, façon Raycast (carte de verre centrée : recherche floue, le plus récent en haut, aperçu à droite avec la branche, les derniers commits et le début du README ; un projet seulement « trouvé sur le disque » n'est jamais choisi d'avance), puis une fenêtre kitty avec Neovim à gauche, l'agent de l'IA choisie à droite (un shell si l'IA est coupée), un onglet « Git » (lazygit) et un onglet « Terminal » ; `Entrée` : ouvrir (si un agent IA travaille déjà dans ce projet, un badge « Claude travaille » / « t'attend » est affiché sur sa ligne et `Entrée` te ramène à son terminal), `Ctrl` + `Entrée` : ouvrir un nouvel espace quand même, `Tab` : choisir l'agent, `Alt` + `Entrée` : Neovim seul, `Échap` : fermer ; `Ctrl` + `E` : le dossier dans le gestionnaire de fichiers, `Ctrl` + `Maj` + `C` : copier le chemin, `Ctrl` + `G` : la page GitHub (si l'origine est sur github.com) ; première ligne « + Nouveau projet » (`Haut` depuis le premier projet, ou clic) ou `Ctrl` + `N` : un choix « Projet vide » (créer `~/Projets/NOM` : git, README, modèle vide/python/c/web ; `nc-code --nouveau`) ou « Depuis GitHub » ; `Ctrl` + `L` : « Depuis GitHub » directement (la liste de tes dépôts dans le panneau si `gh` est connecté, filtrable, cadenas pour les privés ; un dépôt « déjà là » s'ouvre, les autres se clonent avec `nc-code --cloner` ; sans `gh` ou pendant un partage d'écran : coller l'adresse) ; `Tab` propose Claude Code, Antigravity, puis les autres agents installés. Première ouverture : une ligne d'aide en bas du panneau, et dans Neovim trois phrases d'accueil (les trois onglets Code / Git / Terminal, comment parler à l'agent, comment changer de panneau), affichées une seule fois (mémorisé dans `$XDG_STATE_HOME/nc/`). Sans l'île Quickshell : le même sélecteur dans une fenêtre kitty (`nc-code DOSSIER` : sans sélecteur) |
| `Super` + `E` | Fichiers |
| `Super` + `R` | Rechercher (applis, fichiers, calculs) ; « + nom » : un logiciel à installer (dépôts, AUR, Flatpak), Entrée l'installe |
| `Super` + `W` | Choisir le fond d'écran |
| `Super` + `C` | Centre de contrôle |
| `Super` + `,` | Réglages de la barre |
| `Super` + `Alt` + `,` | Réglages du bureau (fenêtre, avec recherche) ; déjà ouverte : la ramène, la met devant, ou la masque |
| `Super` + `Alt` + `V` | VPN : le panneau de l'île avec les tunnels VPN et WireGuard de NetworkManager (tous les tunnels montés, un bouton « Déconnecter » par tunnel, « Tout déconnecter », un clic sur une autre connexion la connecte, « Importer… » prend un `.ovpn` ou un `.conf`) ; `Échap` ferme. Sans l'île : la liste en notification (`nc-vpn liste`) |
| `Super` + `Alt` + `T` | Thèmes : le carrousel de l'île, un mini bureau par thème (`←` `→` ou molette pour changer de carte, `Entrée` applique, `Échap` ferme sans rien changer) |
| `Super` + `Alt` + `S` | Santé Garmin : le panneau de l'île (si Santé Garmin est activé dans les réglages ; sinon le raccourci n'existe pas) ; `Échap` ferme |
| `Super` + `Alt` + `C` | Cloud JARVIS : le panneau de l'île, tes fichiers sur ton serveur (si le Cloud JARVIS est activé dans les réglages ; sinon le raccourci n'existe pas) |
| `Super` + `/` | Afficher cette fiche |
| `Super` + `P` | Capture d'une zone de l'écran |
| `Super` + `` ` `` | Terminal déroulant (sous Échap) : ouvre Kitty au premier appel. Il se range quand tu vas ailleurs et revient tel quel. Les applis lancées depuis ce terminal s’ouvrent sur le bureau du dessous. |
| `Super` + `Maj` + `V` | Historique du presse-papiers |
| `Super` + `.` | Émojis |
| `Impr. écran` | Capture de l'écran |
| `Super` + `Maj` + `S` | Capture à annoter |
| `Super` + `Maj` + `T` | Copier le texte d'une zone de l'écran (image, vidéo, PDF scanné) |
| `Ctrl` + `Impr. écran` | Capture de l'écran dans 5 secondes |
| `Ctrl` + `Maj` + `Impr. écran` | Annuler la capture en attente |
| `Super` + `Maj` + `C` | Pipette : copier la couleur (#rrggbb) d'un point de l'écran |

## Fenêtres

| Touches | Action |
|---|---|
| `Super` + `Maj` + `Q` | Fermer (et le programme si dernière) |
| `Super` + `V` | Fenêtre libre ↔ rangée |
| `Super` + `F` | Basculer le plein écran (ou quitter le maximisé) sans déplacer les colonnes du bureau défilant ; une fenêtre flottante retrouve sa place, sa taille et son éventuel épinglage |
| `Super` + `Maj` + `P` | Garder sa taille (pseudo) |
| `Super` + `J` | Changer le sens de la division |
| `Super` + `flèches` | Aller à la fenêtre voisine |
| `Super` + `Maj` + `flèches` | Déplacer la fenêtre |
| `Super` + `Ctrl` + `flèches` | Agrandir / rétrécir la fenêtre |
| `Super` + `Ctrl` + `P` | Épingler : la fenêtre reste au-dessus, sur tous les bureaux |
| `Super` + `Ctrl` + `S` | Taille : 50 %, 70 %, 90 % de l'écran |
| `Super` + `Ctrl` + `C` | Recentrer la fenêtre flottante |
| `Super` + `G` | Grouper les fenêtres en onglets |
| `Super` + `Maj` + `G` | Sortir la fenêtre du groupe |
| `Super` + `Ctrl` + `Tab` | Onglet suivant du groupe |
| `Super` + `Ctrl` + `Maj` + `Tab` | Onglet précédent du groupe |
| `Super` + `Ctrl` + `Z` | Fenêtre suivante de la même appli |
| `Alt` + `Tab` | Passer d'une fenêtre à l'autre |
| `Super` + `Ctrl` + `1…4` | Marque-pages : attacher, puis rappeler la fenêtre (1…4) |
| `Super` + `Ctrl` + `Maj` + `1…4` | Marque-pages : rattacher la fenêtre active (1…4) |

## Bureaux

| Touches | Action |
|---|---|
| `Super` + `1…0` | Aller au bureau 1 à 10 |
| `Super` + `Maj` + `1…0` | Envoyer la fenêtre au bureau 1 à 10 |
| `Super` + `molette` | Bureau suivant / précédent |
| `Super` + `Tab` | Bureau caché (bloc-notes) |
| `Super` + `Maj` + `Tab` | Fenêtre ↔ bureau caché |
| `Super` + `Maj` + `` ` `` | Fenêtre ↔ terminal caché |
| `Super` + `Maj` + `W` | Sessions : rouvrir une disposition de fenêtres enregistrée (« Dev », « Cours »…) ou enregistrer celle d'aujourd'hui (le Spotlight sur `session`) |

## Souris

| Touches | Action |
|---|---|
| `Super` + `glisser` | Déplacer la fenêtre |
| `Super` + `clic droit` | Redimensionner la fenêtre |
| `Super` + `Alt` + `glisser` | Détacher et placer librement |
| `Super` + `Alt` + `clic droit` | Détacher et redimensionner librement |
| `Super` + `Maj` + `glisser` | Redimensionner (pavé tactile) |
| `Super` + `H` ou `Super` + `M` | Masquer la fenêtre (elle revient par la vue des fenêtres, Spotlight, le dock ou Alt + Tab) |
| Survol du titre de la fenêtre, dans la barre | Les icônes des fenêtres du bureau, puis des masquées, et le nom de celle sous la souris : clic pour y aller ou la ramener, `−` pour masquer la fenêtre active |
| Molette sur le titre de la fenêtre, dans la barre | Fenêtre suivante ou précédente du bureau |
| Clic sur le titre de la fenêtre, dans la barre | Page « Fenêtres » de l'île : masquer, ramener, fermer, tout masquer, tout afficher (clic droit : vue des fenêtres) |
| `Super` + `Ctrl` + `M` | Ramener la dernière fenêtre masquée |
| `Super` + `A` (ou trois doigts vers le haut) | Vue de toutes les fenêtres, les masquées comprises (marquées « Masquée ») : clic pour y aller ou la ramener, glisser sur un bureau pour l'y envoyer, clic molette pour fermer |
| Trois doigts vers le bas · `Échap` | Refermer la vue des fenêtres : on arrive sur le bureau choisi dans la vue |
| Dans la vue : `←` `→`, deux doigts à l'horizontale, clic sur un bureau | Parcourir les bureaux (le cube tourne) ; le vrai bureau change en quittant la vue. Animation au choix dans `nc-reglages` → Animations |
| Coins actifs | Pousser la souris dans un coin (au choix dans `nc-reglages` → Clavier et souris) |

Mode **Souris** ou **Les deux** (`nc-reglages` → Clavier et souris), sans toucher au clavier :

| Souris | Action |
|---|---|
| Bouton latéral arrière maintenu + glisser | Déplacer la fenêtre (un simple clic : Précédent) |
| Bouton latéral avant maintenu + glisser | Redimensionner la fenêtre (un simple clic : Suivant) |
| Fenêtre libre lâchée en haut de l'écran | Agrandie |
| Fenêtre libre lâchée sur le bord gauche ou droit | La moitié de l'écran |
| Attraper le bord d'une fenêtre | La redimensionner |
| `Super` + clic molette | Fenêtre libre ↔ rangée |

En mode **Souris**, les fenêtres s'ouvrent libres et centrées, comme sur Windows, puis là où tu les as laissées.

## Système

| Touches | Action |
|---|---|
| `Super` + `L` | Verrouiller l'écran |
| `Super` + `Ctrl` + `Espace` | Éclairage du clavier (palier suivant, puis éteint) |
| `Super` + `Maj` + `Échap` | Verrouiller et mettre en veille |
| `Super` + `Alt` + `P` | Changer de profil d'énergie |
| `Super` + `Alt` + `G` | Mode jeu (effets coupés, pas de notifications) |
| `Super` + `N` | Lumière de nuit |
| `Super` + `O` | Projeter sur un second écran : miroir, étendre, un seul écran (comme Windows + P) |
| `Super` + `Alt` + `M` | Halo musical (pulse sur les basses) |
| `Super` + `Maj` + `N` | Ne pas déranger |
| `Super` + `Ctrl` + `molette` | Loupe : zoomer / dézoomer |
| `Super` + `= / -` | Loupe : zoomer / dézoomer |
| `Super` + `Maj` + `M` | Quitter la session |
| `Super` + `F4` | Éteindre (avec confirmation) |
| `Super` + `F5` | Redémarrer (avec confirmation) |
| `Touches média` | Son, luminosité, musique |
| `F1…F12` | Par défaut, la rangée F est celle d'un portable, même sur un clavier de bureau : F1 coupe le son, F2 et F3 baissent et montent le volume, F4 coupe le micro, F5 et F6 baissent et montent la luminosité, F7 / F8 / F9 : morceau précédent, lecture / pause, suivant, F10 éclairage du clavier, F11 pavé tactile, F12 calculatrice. **F5 et F11 ne sont donc pas actualiser et plein écran.** Pour retrouver les F1…F12 classiques : `nc-reglages` → Clavier et souris → « Touches F1 à F12 » → « F1…F12 classiques ». En mode jeu, ils redeviennent classiques d'eux-mêmes |
| `Super` + `Maj` + `R` | Enregistrer l'écran en vidéo (zone ou écran entier) ; le même raccourci arrête |
| `Super` + `Espace` | Changer la disposition du clavier |
| `XF86KbdBrightnessUp` / `XF86KbdBrightnessDown` / `XF86KbdLightOnOff` | Touches du portable : éclairage du clavier (plus, moins, allumer / éteindre) |
| `XF86TouchpadToggle` / `XF86TouchpadOn` / `XF86TouchpadOff` | Touches du portable : pavé tactile (basculer, activer, couper) |
| `XF86Calculator` | Touche du portable : calculatrice |
| `XF86Search` ou `Super` + `Maj` + `F23` | Touche du portable ou touche Copilot des PC récents : la recherche (comme Super + R) |
| `XF86Explorer` / `XF86MyComputer` | Touches du portable : les fichiers |
| `XF86HomePage` / `XF86WWW` / `XF86Mail` | Touches du portable : navigateur, courrier |
| `XF86Tools` / `XF86ScreenSaver` / `XF86Sleep` | Touches du portable : réglages du bureau, verrouiller l'écran, mettre en veille |

Les touches `XF86…` sont celles que ton portable envoie avec `Fn` (selon le modèle) : une touche que ton clavier n'a pas ne gêne pas.

## IA

L'IA du bureau (nc-reglages → Intelligence artificielle : automatique, choisie ou aucune ; en pause en Économie sur
batterie et sans connexion). Détails : [docs/ia.md](docs/ia.md).

| Touches | Action |
|---|---|
| `Super` + `Maj` + `A` | Chat JARVIS : petite fenêtre de conversation vierge (`Super` + `Ctrl` + `P` l'épingle sur tous les bureaux) ; déjà ouverte : la ramène sur ton bureau, la met devant, ou la masque |
| `Super` + `Ctrl` + `A` | Cockpit JARVIS (grande fenêtre) ; déjà ouvert : le ramène, le met devant, ou le masque |
| `Super` + `I` | IA sur le texte sélectionné (sinon copié) : résumer, traduire, corriger, reformuler, expliquer, répondre, ou une consigne libre (le Spotlight sur `!`) ; résultat copié |
| `Super` + `Maj` + `O` | L'IA organise toutes les fenêtres : regroupées par activité sur des bureaux nommés, puis bien disposées. Fait tout de suite, avec « Annuler » dans la notification ; un second appui, si rien n'a bougé, remet comme avant (réglage « Ranger les fenêtres » : tout de suite, me montrer le plan d'abord, ou non) |
| `Super` + `Ctrl` + `O` | Pareil, seulement pour les fenêtres du bureau affiché |
| `Super` + `D` (maintenir) | Dicter : parle, relâche, le texte est écrit dans la fenêtre active ; un appui bref lance une dictée longue, le suivant l'écrit |
| `Super` + `Maj` + `I` | Expliquer une zone de l'écran avec l'IA : la réponse arrive dans la conversation (une notification l'ouvre), pour continuer à poser des questions |
| `Alt` + `I` (terminal) | La description tapée devient une commande, laissée dans l'invite pour être relue |
| `Ctrl` + `R` · `Ctrl` + `T` · `Alt` + `C` (terminal) | fzf : chercher dans l'historique · choisir un fichier · aller dans un dossier ; `Tab` ouvre la liste filtrable (fzf-tab). Aux couleurs du fond ; seulement si fzf est installé |
| `G` (dans lazygit, onglet fichiers) | Message de commit écrit par l'IA, à relire avant de valider ; pour annuler, vide le message (lance lazygit avec `lg`) |
| `Super` + `R` puis `?` | Question à l'IA (d'abord les réponses de la config) ; la commande proposée se lance avec Entrée |
| `Super` + `R` puis `!` | L'IA sur le texte sélectionné ou copié : résumer, traduire, corriger… ou une consigne libre |
| `Super` + `R` puis `@` | L'IA agit : un plan (services de la session, Wi-Fi, Bluetooth, énergie, son, réglages, mises à jour), chaque action confirmée par Entrée |
| `Espace` + `i` (Neovim) | `i` demander, `e` expliquer, `t` transformer selon une consigne, `c` corriger la sélection, `f` faire une tâche (aperçu avant d'insérer), `d` expliquer et corriger le diagnostic de la ligne (aperçu : `a` applique, `r` refuse), `m` écrire le message dans un commit (sans toucher à un message déjà écrit) |
| `Espace` + `i` puis `a` / `A` / `s` / `p` / `F` / `w` (Neovim) | Agents en terminal (sidekick) : `a` ouvre ou masque le panneau avec l'agent de l'IA choisie, `A` choisit l'agent, `s` envoie le code ou la sélection, `p` choisit un prompt, `F` envoie le fichier, `w` va au terminal d'un agent suivi par nc-claude ; `Ctrl` + `.` va au panneau |
| `Espace` + `a` (Neovim) | Claude Code en IDE : `c` ouvre ou ferme, `f` y va, `r` reprend, `C` continue, `b` ajoute le fichier, `s` envoie la sélection, `a` accepte et `d` refuse la modification proposée |
| `Ctrl` + `C` en mode visuel (Neovim) | Copie la sélection dans le presse-papiers du système (à coller ailleurs avec `Ctrl` + `V`) ; en mode normal, `Ctrl` + `C` reste une interruption |
| `Espace` + `-` (Neovim) | yazi sur le fichier courant (seulement si yazi est installé) |

## Recherche (Super + R)

- Barre vide : tes applications fréquentes, en une rangée d'icônes.
- Texte : applications, puis fichiers et dossiers (à partir de 3 lettres).
- Calcul : `12*8`, ou `=` suivi de n'importe quelle expression (`=20 % de 80`, `=5 km en miles`). **Entrée** copie le résultat.
- **← →** (ou **Tab**) pour choisir une icône, **Entrée** pour lancer, **Échap** pour fermer.

## Fonds d'écran (Super + W)

**← →** (maintenir pour défiler), **Entrée** pour appliquer, taper pour chercher, **Échap** pour fermer.
