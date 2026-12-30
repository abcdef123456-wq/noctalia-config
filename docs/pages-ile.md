# Cartes de l’île et Centre de contrôle

L’île Quickshell ouvre **Notifications** et **Musique** en cartes compactes qui reprennent le style
de leur capsule. Les boutons de lecture et les commandes des notifications sont accessibles sans ouvrir
le Centre de contrôle. Les autres pages de l’île, si elles sont activées, gardent leurs propres outils.

- **Île fermée** : heure, date optionnelle, météo brève, notifications non lues et réactions en direct
  (musique, volume, luminosité, minuteur, appel, enregistrement vidéo, agents actifs).
  Sur la pilule générique, le survol peut agrandir la ligne pour montrer la loupe et la progression musicale.
  Il n’ouvre ni les pages ni le lanceur ; la loupe ouvre le lanceur au clic.
  Sur les capsules thématiques, cliquer sur l’heure ouvre le **Centre de contrôle** sur le même écran.
  Les boutons de notification, de musique et du VPN gardent leurs actions propres.
- **Île ouverte** : seules **Notifications** et **Musique** (lorsqu’un lecteur est actif) sont activées par défaut.
  En l’absence d’activité, l’ouverture ordinaire affiche **Notifications** si cette page est activée.
  Le **Centre de contrôle** et la **Recherche** restent accessibles séparément.

Tous les réglages rapides et panneaux détaillés (Wi-Fi/Ethernet, Bluetooth, VPN, Concentration, Lumière nocturne,
Caféine, Mode jeu, Volume, Luminosité, Profils d’énergie, Système, Batterie, Santé, Météo, Agenda, Presse-papiers,
Minuteur, Fenêtres) vivent dans le **panneau Centre de contrôle dédié** (`Super + C`, icônes de la barre, ou bouton
« Centre de contrôle » sur l’île ; `qs -c nc-ile ipc call ile controle`).
Seul un **bouton extérieur de la barre** fournit une ancre : sous la barre haute, au-dessus de la barre basse ou
vers l’intérieur d’une barre latérale, sur le même écran. Si la place manque, la carte cherche un autre côté.
Depuis la barre native Noctalia, l’ancre est le point du clic. Depuis l’île ou le raccourci, le centre s’ouvre à son
emplacement normal. Dans le centre, les détails et le retour utilisent la même carte, sans la déplacer.
Toute nouvelle capsule thématique hérite de `CapsuleIle` : associer la zone de l’horloge à `libelleHorloge`
et `activerHorloge()`, sans recouvrir les boutons contextuels. `Ile.qml` ouvre le panneau dédié quand
la capsule est repliée ; l’action de repli reste inchangée quand elle est déployée.
Le **Mode jeu** s’active et se désactive avec le bouton **Jeu**, sans page dédiée dans l’île ou dans le Centre.

Les **Réglages** gardent leur propre fenêtre (`Super + Alt + ,`). Une action qui retourne des informations ou qui
échoue affiche son résultat dans une boîte de dialogue nommée, avec un texte sélectionnable. Une édition ordinaire
continue d’afficher un statut discret.

Dans `nc-settings` (ou `nc-reglages`), **Pages de l’île** (île Quickshell seulement : le plugin Noctalia n'a pas ces
pages) permet d’activer ou masquer chaque page de l’île : Musique, Notifications, Santé, Presse-papiers, Agents IA,
JARVIS, Appel et Terminal. Le son, le réseau, Bluetooth, la batterie, le système, l’agenda, la météo, le minuteur et les
fenêtres sont au Centre de contrôle (`Super + C`), qui les ouvre aussi depuis la barre et le Spotlight. Les choix sont conservés
dans `~/.config/nc/reglages.conf` et relus sans redémarrage. Un « oui » déjà réglé est gardé. Exemple :

```sh
nc-settings set ILE_PAGE_ASSISTANT oui
nc-settings set ILE_PAGE_MUSIQUE non
nc-settings reset ILE_PAGE_ASSISTANT
```

Désactiver une page masque son accès sur l’île. Si la page ouverte est désactivée, l’île choisit une page encore disponible. Si elles sont
toutes désactivées, elle se referme et reste en pilule ; le Spotlight reste disponible.
Les onglets défilent si nécessaire et suivent la page active. Les flèches et la molette changent de page ; les
thèmes à navigation horizontale ajoutent un raccourci par points si plus de quatre pages sont disponibles.

Les variantes se choisissent dans les Réglages. À l’ouverture, les cartes **Notifications** et **Musique**
reprennent le dessin de la variante ; le lanceur garde la composition du thème.

Pour vérifier les deux cartes sans les afficher sur le bureau : `outils/rendu-ile.py --sortie /tmp/ile-rendus notifications lecteur`.

Le choix des thèmes montre la vraie pilule de chaque thème, en image. Après une retouche d'une pilule, refaire les images qui ne
sont plus à jour : `outils/rendu-ile.py --sortie /tmp/iles cartes`, puis `cp /tmp/iles/*.png home/.config/quickshell/nc-ile/assets/iles/`.

### Sakura

Dans **Réglages → Île et alertes → Île → Variante Sakura**, choisissez **Pétale** (par défaut),
**Ticket de thé** (papier découpé) ou **Deux bourgeons** (horloge fixe et carte satellite). Le choix s’applique
immédiatement à Sakura et est conservé quand on passe à un autre thème. En ligne de commande, par exemple :
`nc-settings set ILE_SAKURA_VARIANTE ticket`.

La pilule garde l’heure et, quand elle est disponible et activée, la météo. Le titre ouvre le lecteur et la cloche
ouvre les notifications récentes ; un second clic sur le même bouton ou Échap replie l’île. Le bouton lecture/pause
de la pilule n’ouvre pas le lecteur. Dans les notifications, **×** retire une entrée et **Tout effacer** vide la
liste ; **Marquer comme lues** les conserve. Les vues s’ouvrent directement, sans passer par le Centre de contrôle,
qui reste accessible par `Super + C`. Les Réglages gardent leur propre fenêtre. Le survol générique ne remplace
pas les commandes de la pilule Sakura.
L’animation suit le profil de mouvement choisi, avec un repli légèrement plus rapide que l’ouverture.
Quand un VPN est effectivement connecté, le bouclier ouvre directement le panneau VPN. Il respecte le réglage
**VPN : bouclier dans la pilule** et n’affiche ni le fournisseur ni le pays.

Le **Centre de contrôle** et tous ses tiroirs, **VPN**, **Cloud**, **Santé Garmin** et les **Réglages** reprennent
la palette de Pétale : fond ivoire rosé, texte prune et commandes actives framboise. Les panneaux conservent
leur disposition ; Santé Garmin garde sa rangée de jauges et ses cartes détaillées pleine largeur. Cet habillage dépend du thème Sakura,
pas de la variante de l’île.

Le lanceur montre les résultats sur des bandes de papier à vœux pendues à leur ficelle, une notification est une plaquette de
sanctuaire pendue à la pilule et l’heure de l’écran verrouillé est peinte sur un rouleau suspendu.

### Rose Aube

Dans **Réglages → Île et alertes → Île → Variante Rose Aube**, choisissez **Arche d’aube** (par défaut),
**Carnet du matin** (tranche de papier terracotta et titres à gauche) ou
**Médaillon d’aube** (heure et météo fixes, activité et carte séparées). Le choix est indépendant de Sakura et
conservé lorsqu’on change de thème. Par exemple : `nc-settings set ILE_ROSE_AUBE_VARIANTE medaillon`.

Les trois variantes gardent les mêmes commandes : heure, météo, piste en cours, notifications et bouclier quand un
VPN est connecté. Une notification peut être lue sans être retirée, retirée seule ou effacée avec toute la liste.
La molette sur la pilule repliée règle le volume. La jauge, les notifications pop-up, le Centre et ses tiroirs,
VPN, Cloud, Santé Garmin et les Réglages reprennent la palette de Rose Aube : fond crème, texte mauve et accents
bois de rose. Ces panneaux ne changent ni de disposition ni de palette quand on choisit une autre variante.

### Rétro terminal

Dans **Réglages → Île et alertes → Île → Variante Rétro terminal**, choisissez **Tube cathodique** (par défaut),
**Invite DOS** (angles droits et curseur carré) ou **Vu-mètre** (châssis à décrochements
et niveaux ambre). Par exemple : `nc-settings set ILE_RETRO_VARIANTE vumetre`. Le choix est mémorisé
indépendamment de Sakura et de Rose Aube.

Chaque variante garde l’heure, la météo si activée, la piste en cours, les notifications et le bouclier si le VPN
est connecté. La molette sur la pilule repliée règle le volume. La pastille de volume, les notifications pop-up,
le Centre de contrôle et ses tiroirs, Cloud, VPN, Santé Garmin et les Réglages utilisent du vert phosphore sur fond sombre.
Les panneaux ne dépendent pas de la variante de l’île.

### Pluie verte

Dans **Réglages → Île et alertes → Île → Variante Pluie verte**, choisissez **Averse** (par défaut),
**Journal défilant** (soulignement et horodatages alignés) ou **Colonnes** (heure et activité dans deux
modules, carte distincte à l’ouverture). Le choix est mémorisé par thème : `nc-settings set ILE_PLUIE_VERTE_VARIANTE colonnes`.

L’île garde l’heure, la météo si activée, la piste en cours, les notifications et le bouclier si le VPN est connecté.
La molette règle le volume sur l’île repliée. Sa jauge, les notifications pop-up, le Centre et ses tiroirs, Cloud,
VPN, Santé Garmin et les Réglages partagent un fond vert encre opaque et des accents menthe. La variante ne change
pas l’habillage de ces panneaux ; Santé Garmin garde ses jauges et ses cartes détaillées.

### Pénombre de papier

Pour le thème personnel `penombre`, **Réglages → Île et alertes → Île → Variante Pénombre de papier** propose
**Grue de veille** (origami et angles biseautés, par défaut), **Papier plié** (feuille à coin rabattu) et
**Sceau de cire** (capsule centrée, carte séparée en dessous). Le choix est mémorisé sans affecter le thème
**Papier** ni les autres thèmes : `nc-settings set ILE_PENOMBRE_VARIANTE sceau`.

La capsule affiche l’heure, la météo si activée, la piste en cours, les notifications et le bouclier si le VPN est
connecté. La molette règle le volume ; les notifications et le lecteur s’ouvrent directement depuis la capsule.
Le Centre de contrôle, ses tiroirs, Cloud, VPN, Santé Garmin, les Réglages, les pop-up et la jauge de volume
partagent la même palette de papier brun, d’encre claire et d’accents cuivre, quelle que soit la variante.

### Papier

Dans **Réglages → Île et alertes → Île → Variante Papier**, choisissez **Feuillet plié** (par défaut),
**Épreuve** (double filet et repères d’impression) ou **Fiche bibliothèque** (onglet latéral, notifications en fiches
et commandes musicales à droite si la place le permet). Exemple : `nc-settings set ILE_PAPIER_VARIANTE fiche`.
Ce choix est indépendant de **Pénombre de papier**.

L’heure ouvre le Centre de contrôle ; les boutons d’activité ouvrent la carte correspondante ou le panneau VPN.
La molette règle le volume. Le Centre, ses tiroirs, Cloud, VPN, Santé Garmin, les Réglages, les pop-up et la jauge de
volume partagent la palette crème, encre et rouge de correction, indépendamment de la variante d’île.

Le lanceur s’ouvre comme un tiroir de fiches à onglets, une notification est une note « Pendant ton absence »
et l’écran verrouillé une page d’éphéméride.

### Océan

Dans **Réglages → Île et alertes → Île → Variante Océan**, choisissez **Marée** (ligne de flottaison arrondie, par
défaut), **Sonar** (cadran bathymétrique biseauté et repères d’instrument) ou **Archipel** (noyau horloge centré,
îlot d’activité et carte séparée avec commandes musicales côte à côte quand la largeur le permet). Exemple :
`nc-settings set ILE_OCEAN_VARIANTE archipel`. Le choix est indépendant des autres thèmes.

L’heure ouvre le Centre de contrôle ; les boutons d’activité ouvrent la carte correspondante ou le panneau VPN.
La molette règle le volume. Le Centre, ses tiroirs, Cloud, VPN, Santé Garmin, les Réglages, les pop-up et la jauge de
volume partagent la palette abysse bleu profond, écume et sarcelle, indépendamment de la variante d’île.

### Matrice

Dans **Réglages → Île et alertes → Île → Variante Matrice**, choisissez **Trame de points** (par défaut),
**Console tty** (cadre droit à crochets d’angle) ou **Nœuds** (noyau horloge centré, îlot
d’activité et carte séparée avec commandes musicales côte à côte quand la largeur le permet). Exemple :
`nc-settings set ILE_MATRICE_VARIANTE noeuds`. Le choix est indépendant des autres thèmes.

L’heure ouvre le Centre de contrôle ; les boutons d’activité ouvrent la carte correspondante ou le panneau VPN.
Au repos, la pilule affiche l’heure, la météo si elle est activée et le morceau en cours. La forme **Point** reste
disponible pour n’afficher qu’un repère vert de 10 px. Le Centre, ses tiroirs, Cloud, VPN, Santé Garmin, les Réglages,
les pop-up et la jauge de volume à diodes partagent la palette noir-vert et phosphore, quelle que soit la variante d’île.

### Forêt

Dans **Réglages → Île et alertes → Île → Variante Forêt**, choisissez **Canopée** (ligne vert mousse, par défaut),
**Sentier** (panneau à pointes et balises ocre) ou **Clairière** (médaillon solaire et commandes musicales côte à
côte quand la largeur le permet). Exemple : `nc-settings set ILE_FORET_VARIANTE clairiere`.

L’heure ouvre le Centre de contrôle, la molette règle le volume et les boutons ouvrent la carte ou le panneau
correspondant. La forme **Point** reste disponible. Le Centre, ses tiroirs, les Réglages, Cloud, VPN, Santé Garmin,
les pop-up et la jauge de volume gardent la même palette mousse, crème et ocre dans les trois variantes.

### Cyber jaune

Dans **Réglages → Île et alertes → Île → Variante Cyber jaune**, choisissez **Signal** (par défaut),
**Balise** (cadre chanfreiné à bandes diagonales) ou **Circuit** (pistes imprimées et commandes musicales
côte à côte quand la largeur le permet). Exemple : `nc-settings set ILE_CYBERJAUNE_VARIANTE circuit`.

L’heure ouvre le Centre de contrôle et la molette règle le volume. La forme **Point** reste disponible.
Le Centre, ses tiroirs, les Réglages, Cloud, VPN, Santé Garmin, les pop-up et la jauge de volume gardent la même
palette noir et jaune signal dans les trois variantes.

Le lanceur s’ouvre comme une porte de conteneur, une notification arrive en plaque codée (le nombre encadré est celui des
notifications non lues de l’application, à partir de deux) et l’écran verrouillé porte un scellé.

### Neutre

Dans **Réglages → Île et alertes → Île → Variante Neutre**, choisissez **Ligne** (par défaut),
**Cartouche** (bandeau gris clair et liste aérée) ou **Galerie** (horloge séparée des raccourcis, vignette du morceau
avec son artiste et lecteur dans une carte distincte). Exemple : `nc-settings set ILE_NEUTRE_VARIANTE galerie`.

L’heure ouvre le Centre de contrôle et la molette règle le volume. La forme **Point** reste disponible.
Le Centre, ses tiroirs, les Réglages, Cloud, VPN, Santé Garmin, les pop-up et la jauge de volume gardent les
mêmes tons gris clair et ardoise, quelle que soit la variante.

### Brut

**Béton franc** : un bloc anthracite à angles droits, aligné à gauche sous la barre, avec une vignette jaune pâle.
Les cartes **Notifications** et **Musique** gardent cet alignement. Le lanceur se déploie vers la droite sans rebond,
avec une sélection jaune et les espaces **Applis**, **Fichiers** (si activé) et **Actions**.
L’heure ouvre le Centre de contrôle, la molette règle le volume et la forme **Point** reste disponible.
Le Centre et ses tiroirs, les Réglages, Cloud, VPN, Santé Garmin, les pop-up et la jauge de volume reprennent
la palette anthracite, olive et jaune pâle. Le Centre et les Réglages gardent leurs propres fenêtres.

### Kanagawa

Dans **Réglages → Île → Variante Kanagawa**, trois formes partagent les titres crème à empattements :

- **Estampe** (par défaut) : un toit en forme de vague sur la pilule et ses cartes.
- **Cartouche d’encre** : un cadre droit à double filet, marqué aux quatre coins.
- **Écume** : deux capsules séparées, l’une pour l’heure, l’autre pour les activités ; la carte s’ouvre en dessous.

Le lanceur conserve le style **Chenal d’encre** et s’ouvre avec le même raccourci. L’heure ouvre le Centre de contrôle ;
**Notifications** et **Musique** restent dans l’île. La variante ne change ni le Centre, ni les Réglages, ni les alertes.

### Gruvbox

Dans **Réglages → Île → Variante Gruvbox**, choisissez :

- **Cassette** (par défaut) : un boîtier à décrochements avec un filet olive en haut.
- **Cadran ambre** : une plaque à graduations dans le lecteur, avec les commandes sous la piste.
- **Étiquette kraft** : un coin plié et un filet ocre.

La variante habille l’île au repos, **Notifications** et **Musique**. Le lanceur **Atelier minéral** garde
son volet brun et ses résultats d’applications numérotés. Le Centre de contrôle, les Réglages et les autres
panneaux gardent la palette Gruvbox ; ils ne changent pas avec la variante.

### Dracula

Dans **Réglages → Île → Variante Dracula**, choisissez :

- **Pénombre** (par défaut) : une arche mate surmontée d’un croissant.
- **Sceau nocturne** : un losange et des pans biseautés, avec des lignes de notification en relief.
- **Velours fendu** : deux capsules séparées pour l’heure et les activités. Les cartes s’ouvrent du côté des activités.

Chaque variante s’applique à l’île repliée, aux **Notifications** et à la **Musique**. Le lanceur **Cour du château**
s’ouvre en deux vantaux. Les panneaux et les Réglages gardent la palette Dracula, sans contour néon permanent,
quelle que soit la variante choisie.

### Catppuccin

Dans **Réglages → Île → Variante Catppuccin**, choisissez :

- **Mousse** (par défaut) : un profil en nuage, des cartes de notification arrondies et un repère rond dans le lecteur.
- **Macaron** : un bandeau lavande et des cartes de notification avec icônes.
- **Confettis** : deux bulles séparent l’heure des activités. Les cartes s’ouvrent en dessous et les commandes du lecteur restent en ligne si la largeur le permet.

Les variantes habillent l’île repliée, **Notifications** et **Musique**. Le lanceur **Salon velours** se découvre depuis le centre.
Le Centre de contrôle, les Réglages et les autres panneaux gardent la palette graphite, lavande et pêche, quelle que soit la variante.

### Nord

Dans **Réglages → Île → Variante Nord**, choisissez :

- **Glacier** (par défaut) : une crête facettée, des notifications avec icônes et un repère rond dans le lecteur.
- **Isobare** : un rail à repères, des notifications séparées par un filet et une barre de lecture segmentée.
- **Banquise** : deux dalles pour l’heure et les activités. Les cartes s’ouvrent au-dessus sans déplacer l’heure ; les commandes du lecteur passent à côté du titre si la largeur le permet.

Le lanceur **Horizon froid** remonte depuis l’île basse. Si l’île est intégrée à la bande du haut, les cartes s’ouvrent en dessous.
Le Centre de contrôle, les Réglages et les autres panneaux gardent la palette ardoise et bleu glacier, quelle que soit la variante.

### Noir pur (OLED)

Dans **Réglages → Île → Variante Noir pur**, choisissez :

- **Obturateur** (par défaut) : une fine fente à droite ; les commandes du lecteur passent à côté du titre si la largeur le permet.
- **Noir sur noir** : aucun contour autour de la capsule, des titres centrés et les commandes du lecteur sous la progression.
- **Pixels jumeaux** : deux blocs distincts pour l’heure et les activités ; les cartes s’ouvrent en dessous sans déplacer l’heure.

Les variantes habillent l’île repliée, **Notifications** et **Musique**. Le lanceur **Relief nocturne** montre d’abord un filet,
puis le contenu sans déplacement. Le Centre de contrôle, les Réglages et les autres panneaux gardent la palette noir pur, sans halo.

### Apple

Dans **Réglages → Île → Variante Apple**, choisissez :

- **Verre continu** (par défaut) : une capsule graphite s’élargit sans rupture ; les actions s’éclairent en bleu.
- **Encoche** : le bord supérieur reste droit. Dans Musique, les commandes se placent à côté du titre si la largeur le permet.
- **Verre double** : deux capsules séparent l’heure des activités. Les cartes s’ouvrent en dessous sans déplacer l’heure.

Les variantes habillent l’île repliée, **Notifications** et **Musique**. Le lanceur **Aluminium et verre** est clair et grandit autour de son centre.
Le Centre de contrôle, les Réglages et les autres panneaux restent en graphite et bleu, quelle que soit la variante.

### Noctalia Config

Dans **Réglages → Île → Variante Noctalia Config**, choisissez :

- **Halo adaptatif** (par défaut) : une capsule arrondie soulignée par un filet teinté par le fond d’écran.
- **Prisme adaptatif** : des pans biseautés et deux tonalités dérivées du même fond d’écran.
- **Satellites** : l’heure reste en place quand les activités s’ouvrent dans une carte détachée ; sur un écran étroit, les commandes musicales passent sous la progression.

Les variantes habillent l’île repliée, **Notifications** et **Musique**. Le lanceur **Profil d’origine** apparaît par un fondu court, sans déplacement.
Le Centre de contrôle, les Réglages et les autres panneaux suivent les couleurs du fond d’écran sans changer de forme avec la variante.

### Vapeur (Vaporwave)

Dans **Réglages → Île → Variante Vapeur**, choisissez :

- **Fenêtre VHS** (par défaut) : un écran aux bords décalés, souligné de petits traits vidéo. Dans Musique, les commandes passent à côté du titre si la largeur le permet.
- **Prisme pastel** : un trapèze aux chants irisés, avec une grande pochette carrée et des commandes sous la progression.
- **Arcade flottante** : deux capsules séparent l’heure des activités. Les cartes s’ouvrent en dessous sans déplacer l’heure.

Les variantes habillent l’île repliée, **Notifications** et **Musique**. Le lanceur est une étagère de vidéoclub, avec la jaquette de l’appli choisie. Une notification est une cassette qui sort de la pilule et l’écran verrouillé un viseur de caméscope.
Un clic sur l’île repliée ouvre le Centre de contrôle, même pendant une commande longue. Les boutons Musique et Notifications gardent leur accès direct ; **Super + R** et la loupe ouvrent le lanceur.
Le Centre de contrôle, les Réglages et les autres panneaux gardent le violet, le rose et le cyan quelle que soit la variante.

### Tokyo Night

Dans **Réglages → Île → Variante Tokyo Night**, choisissez :

- **Quai de nuit** (par défaut) : un toit à degrés et une ligne de quai. La progression musicale est marquée d’un point.
- **Ticket Shinjuku** : des encoches de billet et des séparateurs pointillés. Les commandes musicales restent à côté du titre si la largeur le permet.
- **Panneau de ligne** : un bloc pour l’heure, un autre pour les activités et une carte détachée. La progression musicale est représentée par des segments.

Un clic sur l’île repliée ouvre le **Centre de contrôle**, y compris pendant une commande longue. Les boutons Musique et Notifications ouvrent leurs cartes. **Super + R** et la loupe ouvrent le lanceur **Enseigne de ruelle**, qui arrive par le bord droit sans changer de taille.
Le Centre de contrôle, les Réglages et les autres panneaux gardent leur habillage indigo, bleu et mauve quelle que soit la variante.

### Synthwave

Dans **Réglages → Île → Variante Synthwave**, choisissez :

- **Horizon 84** (par défaut) : un trapèze, un soleil strié et une progression musicale continue.
- **Grille magnétique** : un cadre cyan à angles droits, des repères roses et une progression par segments.
- **Écho rose** : deux capsules séparées pour l’heure et les activités. Les cartes s’ouvrent au-dessus de l’île ; les commandes musicales restent à côté du titre si la largeur le permet.

L’île se place en bas de l’écran, sauf en mode bande. Un clic sur l’île repliée ouvre le **Centre de contrôle**, y compris pendant une commande longue. **Super + R** et la loupe ouvrent le lanceur **Point de fuite** à la place de l’île, en gardant son ancrage en haut ou en bas.
Le Centre de contrôle, les Réglages et les autres panneaux gardent leur habillage violet, rose et cyan quelle que soit la variante.

### Soleil (Solarized clair)

Dans **Réglages → Île → Variante Soleil**, choisissez :

- **Papier millimétré** (par défaut) : cadre à repères bleus, graduations et progression musicale segmentée.
- **Table solaire** : filet bleu à la base, heure et météo alignées, commandes musicales à côté du titre si la largeur le permet.
- **Héliographe** : deux capsules pour l’heure et les activités, et une carte indépendante en dessous.

Un clic sur l’île repliée ouvre le **Centre de contrôle**. **Super + R** et la loupe ouvrent **Plan de coupe** à la place de l’île : deux repères tracent le cadre avant d’afficher la recherche.
Le Centre de contrôle, les Réglages et les autres panneaux gardent la palette crème et bleu-gris quelle que soit la variante.

### Autres pages

La page Agents affiche seulement les sessions non terminées. Les transitions de fin et leur notification sont
conservées ; une session qui reprend son travail réapparaît. Aucun fichier d’historique n’est supprimé.

La météo du Centre de contrôle : position estimée par ipwho.is d'après ton IP (ville vide ou « auto »), météo par Open-Meteo.
Une ville saisie n'envoie que son nom à Open-Meteo. Ville introuvable : message dans le tiroir, aucun appel à ipwho.is.

Validation isolée : `python3 -B -m unittest tests.test_island_pages tests.test_assistant_page -q`.
Les essais QML nécessitent Quickshell et QtTest (dépendance de test uniquement).

## Modes Concentration

Centre de contrôle → Concentration → **Créer et régler mes modes** ouvre la page des modes dans l’île : créer, régler,
renommer, supprimer. Un clic sur un mode, là ou dans le Centre, l’active ou le quitte.

## Notifications

Avec un thème qui a sa propre carte, « Tout voir » (en bas ou en haut de la carte) ouvre la page complète. Les cartes sont groupées par application (compteur, groupe repliable d’un clic sur son titre, la plus récente reste
visible). Filtres **Toutes / Non lues / Urgentes** et recherche sur le titre, le texte et l’application (`/` ou
Ctrl + F). Une notification est non lue (point bleu, titre en gras) jusqu’à ce qu’elle soit ouverte, répondue ou
marquée lue (bouton sur la carte, ou « Tout lu »). Sur une carte, au survol : marquer lue, **reporter** (15 min, 1 h,
demain à 9 h : la notification disparaît et revient en bannière à l’heure dite, même après un redémarrage de l’île —
elle est alors recréée à partir du texte gardé), **masquer cette application** (1 h ou toujours : ni bannière ni carte,
les applications masquées sont listées en haut, un clic les remontre), **répondre** quand l’application le permet
(réponse rapide `sendInlineReply` ; sinon le clic ouvre l’application), retirer. Clavier : ↑ ↓ choisir, Entrée ouvrir,
Suppr retirer, Échap vider la recherche. Les bannières, la concentration (et sa plage horaire) et les boutons d’action
des applications restent comme avant. L’état (lus, reports, applications masquées) est gardé dans
`~/.local/state/nc/ile/notifs.json` par `nc-ile-memo`.

## Presse-papiers

L’historique est gardé d’une session à l’autre (`~/.local/state/nc/ile/presse.json`, les images en fichiers privés
0600 dans `~/.local/state/nc/ile/images`, écrits d’un bloc par `nc-ile-memo`) : 50 textes et 12 images au plus, 64 Mio
d’images en tout ; les plus anciens non épinglés partent, leurs fichiers aussi. La capture (`nc-presse-capture`) passe
par deux veilles typées, `wl-paste --type text --watch` et `wl-paste --type image/png --watch` : les octets et l’état
de chaque copie viennent de la même offre, sans relire la sélection courante. Elle ignore toujours ce qui est marqué
sensible (`x-kde-passwordManagerHint` : gestionnaires de mots de passe, `wl-copy --sensitive`), les copies sans texte
ni PNG (JPEG seul, type inconnu), et ne journalise jamais le contenu. Une image qui vient aussi en texte (navigateur)
donne deux entrées, image et texte : rien ne relie les deux appels de `wl-paste`, et les fondre ferait perdre des copies
distinctes faites coup sur coup. wl-clipboard 2.3 ou plus est requis : avant (Debian 13 sans trixie-backports : 2.2.1),
`wl-paste` ne signale pas les copies sensibles et l’historique reste désactivé. Chaque veille lit la sélection de son
type juste avant de lancer `wl-paste` (2 s au plus) pour ne pas remettre dans l’historique ce qui est déjà dans le
presse-papiers. Elle écarte son premier appel s’il apporte exactement ces octets (empreinte sha256) : c’est le
contenu qui est comparé, pas l’offre. Limite : recopier exactement le même texte ou la même image entre cette lecture
et le départ de `wl-paste` n’entre pas (même si tu viens de supprimer cette entrée de l’historique) ; une copie aux
octets différents entre. Si la sélection de départ n’est pas livrée en 2 s, la veille démarre sans empreinte et traite
le premier appel comme les suivants : la sélection de départ peut donc entrer si elle finit par être livrée à temps.
Toute copie qui n’est pas livrée en 10 s est abandonnée, puis la veille passe à la suivante.
Dans la page : recherche, filtre
Tout / Textes / Images, épinglés en tête (épingle sur la carte), suppression d’une carte (croix ou Suppr), aperçu
complet d’un texte long (flèche), « Coller en texte brut » (recopie en `text/plain`, ferme l’île et envoie Ctrl + V
à la fenêtre active par le dispatcher `send_shortcut` de Hyprland), « Effacer » (les épinglés restent). Clavier : ↑ ↓ choisir,
Entrée recopier, Suppr supprimer, `/` ou Ctrl + F chercher, Échap vider la recherche. Réglage `ILE_PRESSE` (non : plus
de capture). Réglage `PRESSE_DUREE` (1, 7 par défaut, 30 jours ou `jamais`) : les entrées non épinglées plus vieilles
sont effacées quand la liste est lue (démarrage, ouverture de la page) ou écrite (chaque copie), sans minuteur. Une
même image copiée plusieurs fois ne fait qu'une entrée (identifiant tiré de l'empreinte du contenu). Pendant un partage
d'écran (`Partage.silence`), les aperçus (textes et miniatures) sont cachés.

## Intégration Google

`nc-settings → Intégration Google` : **Google dans l’île** (`GOOGLE_INTEGRATION`, non par défaut) et, en dessous,
un interrupteur par fonction (`GOOGLE_CALENDRIER`, oui). Sans l’interrupteur général, rien de Google n’apparaît et
aucun appel n’est fait : les pages restent celles de quelqu’un qui n’a pas de compte Google relié. Les données passent
par la connexion Google déjà faite pour JARVIS (`integrations/google-workspace/setup_oauth.py` côté JARVIS, qui écrit
`token.json`) : le gateway rafraîchit le jeton et lit l’API, le jeton ne quitte jamais le serveur, l’île ne reçoit
que les événements (`nc-jarvis requete`, op `google.calendar` ; `google.status` dit si c’est relié).

Page **Calendrier** avec Google Agenda : un point coloré sous les jours qui ont des événements (une couleur par
calendrier, tous les calendriers cochés dans Google Agenda), le prochain événement sous le titre, et au clic sur un
jour son agenda (heure ou « Toute la journée », titre, lieu, calendrier). Chargement, erreur et état vide sont
affichés ; « Actualiser » relit ; « + » ouvre JARVIS avec une demande de création d’événement déjà écrite (le jour
choisi). Rien n’est demandé au démarrage de l’île : seulement à l’ouverture de la page, un mois à la fois, gardé
5 minutes. Fuseau : `BRIEFING_TIMEZONE` du gateway, sinon Europe/Paris.

Le Cloud JARVIS n'est pas une page : c'est une fenêtre à part (`nc-cloud fenetre`, voir `docs/cloud.md`). Son entrée
« Cloud JARVIS » n'apparaît dans la recherche de l'île qu'avec `CLOUD_JARVIS=oui` et ce PC associé.

**Rappels dans le Spotlight** (Super + R) : `rappel 15h appeler le garage`, `rappel 20 min sortir le linge`,
`rappel demain 9h dentiste` (en anglais : `reminder 3pm call`, `reminder tomorrow 9am …`). Heures acceptées : `15h`,
`15h30`, `15:30`, `3pm` ; durées : `20 min`, `2 h`, `90 s`, `dans 1h30` / `in 2 hours`. Une heure déjà passée aujourd'hui
veut dire demain. La ligne montre l'heure comprise avant que tu valides (Entrée) ; si l'heure n'est pas comprise, rien
n'est créé. Le texte reste tel quel (200 caractères au plus, jamais interprété), 50 rappels au plus. `rappels` les
liste, Entrée sur l'un le supprime. À l'heure, une notification sort (bouton « Reporter » comme les autres) ; un rappel
échu pendant que l'île ou le PC était éteint s'affiche une fois au démarrage. Les rappels sont gardés dans un fichier
privé. Attention : `1h30` collé veut dire 01:30 ; pour une durée, écris `dans 1h30` ou `1 h 30`. Limite : un rappel échu
pendant la veille s'affiche au retour de l'écran (écran rallumé ou session déverrouillée).

**Note rapide dans le Spotlight** : `note acheter du pain` puis Entrée ajoute une ligne datée à la fin de
`~/.local/share/nc/notes.md` (`$XDG_DATA_HOME/nc/notes.md`). `note` ou `notes` seul montre les 20 dernières, la plus
récente en haut ; Entrée ouvre le fichier avec l'application par défaut. Une note reste une ligne : les retours à la
ligne et les caractères invisibles deviennent des espaces. 1000 caractères au plus. Le fichier est privé (0600) et
n'est jamais suivi s'il est remplacé par un lien. Rien n'est envoyé nulle part. Le fichier est un simple texte : tu peux
le modifier à la main. En ligne de commande : `nc-note ajouter < texte`, `nc-note liste`, `nc-note ouvrir`.

**Mot de passe dans le Spotlight** : `mdp 20` (`mdp` seul = 20, `password 20` en anglais ; 8 à 64 caractères) montre une
ligne « Copier un mot de passe de 20 caractères ». Rien n'est généré en tapant : à Entrée, `nc-mdp 20` tire le mot de
passe (module `secrets`, lettres, chiffres et symboles, au moins un de chaque), le copie par l'entrée standard de
`wl-copy` et l'île dit « copié », sans jamais l'afficher ; « Copie impossible » si `wl-copy` échoue ou dépasse 10 s.
Pendant toute la copie, une marque vide et datée (`$XDG_RUNTIME_DIR/nc-secret-copie`) dit à l'historique de l'île de ne
pas la garder ; une copie que tu fais toi-même dans les 5 secondes qui suivent n'y entre pas non plus. `--sensitive` est
ajouté si ton `wl-copy` (wl-clipboard 2.3 ou plus) le connaît : les lecteurs qui respectent cet indice l'ignorent aussi
(`nc-cloud presse` et `nc-noeud clipboard_read` refusent alors de le lire), pas les autres (cliphist de Noctalia s'il est
activé et ne regarde pas l'indice). Sans lui (Debian 13 : 2.2.1), seul l'historique de l'île l'ignore : `nc-cloud presse`,
`nc-noeud clipboard_read` et tout autre lecteur voient le mot de passe. Le mot de passe reste dans le presse-papiers jusqu'à ta
copie suivante. `wl-copy` le recopie dans un fichier effacé aussitôt : `nc-mdp` lui donne un dossier privé en mémoire
(sous `$XDG_RUNTIME_DIR`, rien n'est copié sans lui) ; wl-clipboard avant 2.3 (Debian 13) ignore ce dossier : son
fichier, déjà effacé mais encore ouvert, est sous `/tmp`, donc sur le disque si `/tmp` n'est pas un tmpfs, tant que le mot
de passe reste dans le presse-papiers.

**Processus et ports dans le Spotlight (lecture seule)** : `port 8080` (ou `port :8080`) dit quel programme écoute sur
ce port, en TCP et en UDP (`nc-processus port`, qui lit `ss -Hltune` sans élévation, paquet iproute2 : seulement l'inode
de chaque socket, que l'on cherche dans les descripteurs de TES processus ; sinon la ligne dit « Utilisé par un autre
compte » ; sans `ss`, cette recherche n'apparaît pas). `processus firefox` liste au plus 8 de tes processus dont le nom
contient le mot (lettres, chiffres et `._-`, 32 au plus) : nom, pid et commande, filtrés des caractères de contrôle et
de sens d'écriture, et bornés. Ces lignes s'ajoutent en tête des résultats ordinaires (applis, fichiers, calculs restent
dessous). `port` seul ou suivi d'autre chose qu'un nombre de 1 à 65535 : la recherche ordinaire seule. Rien n'agit sur
un processus, et rien ne tourne tant que tu ne le tapes pas.

**Raccourcis web personnels** : `~/.config/nc/liens-web.conf` (hors dépôt, `XDG_CONFIG_HOME` respecté), une ligne `préfixe<TAB>nom<TAB>URL` ; `%s` doit y figurer une seule fois et reçoit ta saisie par `encodeURIComponent`. Préfixe : 1 à 12 lettres minuscules ou chiffres, jamais `g`, `yt`, `w` ni un mot-clé de l'île (heure, mdp, port, processus, session, note, rappel…) ; URL en `http(s)://` ; nom de 40 caractères au plus sans caractère de contrôle ni de sens d'écriture ; fichier de 16 Kio et 50 lignes au plus (au-delà, rien n'est lu). Lignes vides et `#` ignorées, ligne fausse ignorée sans bruit. Relu à chaque ouverture de la recherche, rien de périodique ; `ajouter` et `retirer` gardent telles quelles les lignes qu'ils ne comprennent pas (commentaires compris) et refusent, sans rien écrire, un fichier de plus de 16 Kio ou 50 lignes, illisible ou qui n'est pas ordinaire ; fichier absent : rien ne change. `amz a&b c` donne une ligne « Rechercher sur Amazon ». Gestion : `nc-reglages liens-web liste`, `ajouter PRÉFIXE NOM URL`, `retirer PRÉFIXE` (la fenêtre des réglages, section « Barre et dock », liste, retire et ajoute : champ « Ajouter un lien web », saisie `préfixe nom URL`, même validation, un refus affiche son message et n'écrit rien). Limite : la recherche de fichiers et de paquets ne connaît pas encore ces préfixes.

**Horloges mondiales** : réglage `HORLOGES_VILLES` (section « Île », villes séparées par des virgules, 8 au plus, noms de 2 à 40 caractères sans chiffre ; vide par défaut, jamais modifiable à distance). « heure », « horloge(s) », « clock(s) » ou « world clock » seul ajoute une carte par ville (nom, heure, jour, écart) devant les résultats ordinaires ; une ville inconnue est ignorée, « heure tokyo » ne change pas. Un seul `date` par saisie, aucun réseau.

**Snippets** : `;mot` montre au plus 3 cartes « Copier : titre » pour les snippets de `~/.config/nc/snippets.conf` (`mot<TAB>titre<TAB>texte[<TAB>secret]`, `\n`, `\t` et `\\` échappés ; mêmes bornes et mêmes mots réservés que les raccourcis web). Le texte passe par l'entrée standard de `wl-copy`, ou de `nc-mdp --stdin` pour un secret ; jamais par argv, jamais exécuté. Un secret n'est jamais montré, ni dans la carte ni dans nc-reglages.
