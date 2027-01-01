# noctalia-config

Les changements passent par une pull request vers `main` avec le statut `ci-locale`, sans approbation humaine obligatoire.
La CI obligatoire tourne en local et rend un verdict sous 15 minutes. Les installations sur les quatre distributions
sont un contrôle de livraison séparé ; aucun test ne tourne sur GitHub Actions.
Voir [comment contribuer et lancer la CI](docs/ci-locale.md).

Un bureau **Hyprland + Noctalia v5** complet, installable en une commande, sur n'importe quel PC compatible avec Noctalia
(portable ou fixe, Intel, AMD ou NVIDIA). La config Hyprland est au **format Lua** (Hyprland 0.55 ou plus).

- Couleurs tirées du fond d'écran : barre, terminal, Dolphin, bordures des fenêtres (vives ou sobres selon l'image) ;
- **île dynamique** au centre de la barre : l'heure, ta musique (pochette, égaliseur qui danse sur le son) ; elle
  s'étire comme sur iPhone pour le volume, la luminosité, un nouveau morceau, le chargeur, le profil d'énergie ; un clic
  ouvre le lanceur, **Super + C** le centre de contrôle : Wi-Fi, Bluetooth, son, luminosité, profils, mode jeu… ;
- **fenêtres comme sur macOS** : **Super + H** masque la fenêtre ; dans la barre, le titre de la fenêtre s'agrandit au
  survol et montre toutes les fenêtres du bureau, les masquées comprises (un clic les ramène), un clic ouvre le menu des
  fenêtres, la molette passe de l'une à l'autre ; trois doigts vers le haut : la vue de toutes les fenêtres ;
- batterie de la barre : au survol, la consommation réelle (relue chaque seconde) et le temps restant ;
- **Super + R** : lanceur qui sort de l'île, en trois espaces séparés (applis, fichiers, actions et calculs) ;
- **Super + W** : carrousel de fonds d'écran sur l'écran actif, en plein écran avec l'île Quickshell (ou dans un panneau
  Noctalia si elle n'est pas installée). Dans un thème : seulement ses fonds puis « Mes fonds », les tiens, rangés à
  part dans `mes-fonds/` et préservés lors des mises à jour ; **Super + /** : fiche de tes raccourcis ;
- s'adapte à chaque écran : échelle choisie d'après sa taille réelle, panneaux et carrousel à la bonne taille et centrés ;
- écran de verrouillage épuré (heure, date, musique en cours), coins d'écran arrondis ;
  - l'heure et la date peuvent prendre une police (`VERROU_POLICE`, une liste « A, B » : la première installée est prise, sinon
    celle de Noctalia) et la couleur d'accent du bureau (`VERROU_COULEUR=accent`, que Rétro et Synthwave posent) ;
    `VERROU_POLICE` attend un essai à l'écran avant d'entrer dans un thème : aucun thème ne la pose, à toi de l'essayer ;
  - la batterie (pourcentage) et le titre de la musique suivent aussi `VERROU_COULEUR` ; la capsule noire, les gris et les boutons ne changent pas ;
- terminal kitty assorti, zsh avec oh-my-zsh et powerlevel10k, accueil (logo, processeur, mémoire, batterie) ;
- look façon Apple : île dynamique noir pur qui se déploie depuis la pilule et s'y rétracte (ressort physique),
  symboles dessinés dans l'esprit des SF Symbols dans l'île ; ailleurs, thème d'icônes maison « NC » (dossiers,
  corbeille, « Terminal », « Fichiers ») aux couleurs du fond d'écran, explorateur Nautilus façon Finder ;
- Neovim avec LazyVim et ses extras (C/C++, JavaScript, formatage, Git), plugins aux versions de `lazy-lock.json` ;
- 3 profils d'énergie (Performance, Équilibré, Économie), mêmes réglages sur tous les portables ; en Économie, animations,
  flou et changement de fond coupés ; **mode jeu** (Super + Alt + G) ;
- PC hybride (Intel/AMD + NVIDIA) : bureau sur la carte intégrée, la NVIDIA dort tant qu'un jeu ne la réveille pas ;
- captures d'écran à annoter, presse-papiers, émojis, lumière de nuit, loupe, en un raccourci chacun ;
- tes propres raccourcis en une commande (`nc-raccourci`), mise à jour en une commande (`nc-maj`) ;
- **un bureau qui réagit tout seul** : halo qui pulse sur les basses de ta musique, mode jeu automatique au lancement
  d'un jeu, marque-pages de fenêtres, fenêtres flottantes qui se rouvrent là où tu les as laissées ;
- écran de démarrage (logo animé, thème GRUB) et écran de connexion assortis, proposés à l'installation.

## Installation

Une seule ligne (Arch, Fedora, Debian 13, Ubuntu, openSUSE) : installe git s'il manque, télécharge le dépôt dans
`~/noctalia-config` (ou le met à jour), puis lance `./install.sh` :

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/abcdef123456-wq/noctalia-config/main/get.sh)
```

Sans `curl` (Debian minimal) : `bash <(wget -qO- https://raw.githubusercontent.com/abcdef123456-wq/noctalia-config/main/get.sh)`

Le script refuse de tourner en root. Si `~/noctalia-config` existe déjà, il doit venir du bon dépôt ; si sa mise à jour échoue, le script s'arrête (`NC_GARDER=1` pour continuer quand même avec la version présente). `NC_VERSION=<branche ou étiquette>` installe cette version au lieu de la dernière.

Ou à la main :

```bash
git clone https://github.com/abcdef123456-wq/noctalia-config.git ~/noctalia-config
cd ~/noctalia-config
./install.sh
```

Lance-le **sans sudo** : il demande ton mot de passe quand il en a besoin. Puis ferme et rouvre ta session, en choisissant
**« Hyprland (uwsm-managed) »** sur l'écran de connexion.

Le script fait tout seul :

| Étape | Ce qu'il fait |
|---|---|
| Détection | ta distribution, ton écran (définition, taille réelle), ton clavier, ton navigateur, ta langue, ta carte graphique |
| Hyprland et Noctalia v5 | les installe s'ils manquent (voir le tableau ci-dessous) |
| Paquets | installe les outils nécessaires (terminal, gestionnaire de fichiers, captures d'écran…) |
| Fichiers | copie la config, adaptée à ton PC, après avoir **sauvegardé** ce qu'elle remplace |
| Terminal | propose zsh, oh-my-zsh, powerlevel10k et la police du terminal, et zsh comme shell par défaut ; installe aussi les outils modernes disponibles sur ta distribution (fzf, zoxide, eza, bat, delta, lazygit, yazi) et le plugin fzf-tab |
| Neovim | propose la config LazyVim, les outils qu'elle utilise (ripgrep, fd, Node.js, gitui…) et ses plugins (Neovim 0.11.2 ou plus) |
| Services | active la barre, la synchronisation des couleurs, les miniatures du carrousel, les profils d'énergie, la mise en veille |
| Étapes système | propose, **une par une** : profils d'énergie, Wi-Fi (Arch), écran de démarrage, écran de connexion, pilote NVIDIA |

Relancé, il **saute tout ce qui est déjà en place** (paquets, fichiers identiques, terminal, Neovim, étapes système déjà
faites) : seul ce qui manque ou a changé est fait.

| Distribution | Hyprland et Noctalia v5 |
|---|---|
| Arch et dérivées (CachyOS, EndeavourOS, Manjaro…) | installés depuis les dépôts officiels |
| Fedora (44 ou plus) | Noctalia depuis les dépôts officiels ; Quickshell récent via le COPR `errornointernet/quickshell` si nécessaire ; Hyprland via le COPR `sdegler/hyprland` (le script propose les dépôts avant de les activer) |
| Debian 13, Debian Sid, Ubuntu 26.04 | Noctalia via le dépôt officiel de Noctalia (le script te montre les adresses et demande avant). Debian 13 : Hyprland 0.55, Noctalia et TLP viennent de « trixie-backports », la source officielle de Debian pour les versions récentes, que le script propose d'activer ; Neovim récent (0.11+) proposé depuis neovim.io |
| openSUSE Tumbleweed et Slowroll | Noctalia via le dépôt indiqué par la documentation (idem) |
| openSUSE Leap 15.6 | pas géré par l'installateur : seulement `./install.sh --files-only`, avec Hyprland 0.55+, Noctalia v5 et `python3` en 3.8 ou plus installés par toi-même (le Python 3.6 de Leap ne suffit pas : le script s'arrête) |
| NixOS | détecté, mais non géré par nous : paquets, services et assistants se déclarent dans la configuration Nix, et `install.sh` installe seulement la session. Pas de CI ni d'essai de notre part sur NixOS. Un adaptateur communautaire, non officiel et non tenu par nous, existe : [noctalia-config-nixos](https://github.com/RaphaelBlanc/noctalia-config-nixos). Sans root : [docs/nixos.md](docs/nixos.md) |
| Autres (Gentoo…) | installe-les toi-même ([guide](https://docs.noctalia.dev/noctalia/getting-started/installation/)), puis relance le script |

Hyprland doit être en version **0.55 ou plus** (le script vérifie). Les paquets dont le nom diffère selon la distribution sont
essayés un par un : ce qui manque est signalé à la fin sans tout arrêter (sur Arch, un paquet nécessaire qui ne s'installe
pas arrête le script avant de toucher à ta config). Hors Arch, la police du terminal
(« CaskaydiaCove Nerd Font ») est proposée en téléchargement depuis la page officielle de Nerd Fonts.

Un `XDG_CONFIG_HOME` ou un `XDG_STATE_HOME` personnalisé (ailleurs que `~/.config` et `~/.local/state`) n'est **pas pris
en charge** par l'installateur : il copie tout dans `~/.config` et `~/.local/state`, et le signale sans s'arrêter.

| Commande | Effet |
|---|---|
| `./install.sh` | tout : paquets, fichiers, terminal, Neovim, services, puis une question avant chaque étape système |
| `./install.sh --no-system` | seulement ta session (aucune modification système, à part l'installation de paquets) |
| `./install.sh --files-only` | seulement la copie des fichiers |
| `./install.sh --restore` | remet tes fichiers comme avant la dernière installation |
| `./install.sh --restore --origine` | remet ton bureau d'avant la toute première installation, même après des mises à jour |
| `./install.sh --seulement killswitch` ou `energie` | seulement l'assistant root du kill switch VPN, ou celui des profils d'énergie : une question (non par défaut, `--oui` ne l'accepte pas), rien d'autre ; c'est ce que lance le bouton « Installer l'assistant… » de l'île |
| `./install.sh --graphique` | ouvre l'installeur graphique (GTK4) s'il est possible, sinon continue dans le terminal |
| `./install.sh --oui` | sans terminal (CI, ssh), répond aussi oui aux étapes de démarrage, de connexion et de pilotes, que le script saute sinon |

Le script :
- ne lance **jamais** de mise à jour système. S'il manque un paquet dans ta base, il te demande de la faire toi-même ;
- **sauvegarde** chaque fichier remplacé dans `~/.local/state/noctalia-config/backup-<date>/` ;
- ne touche au démarrage (Plymouth, GRUB, initramfs) que si tu réponds **oui** (non par défaut) ;
- n'écrase jamais tes images (fonds d'écran, photo de profil) ni les fichiers que le bureau régénère (couleurs, profil d'énergie) ;
- remplace chaque fichier d'un coup : Hyprland, qui recharge sa config à chaque changement, ne la voit jamais incomplète ;
- retire l'ancienne config Hyprland au format `.conf` (sauvegardée) : seul `hypridle.conf` reste, hypridle ne lisant que ce format ;
- peut être relancé sans risque : ce qui est déjà à jour n'est pas recopié ;
- met à jour une installation faite avec l'ancienne version de ce dépôt (fichiers « legion ») : les anciens fichiers sont
  retirés après sauvegarde, et une session ouverte passe directement au format Lua.

> Attention : ta config Noctalia existante (`~/.config/noctalia/config.toml`) est remplacée (une copie est gardée). Les réglages
> faits depuis l'interface de Noctalia sont dans `~/.local/state/noctalia/settings.toml` et ne sont pas touchés.

## Raccourcis

Les principaux : **Super + R** recherche · **Super + W** fonds d'écran · **Super + /** fiche des raccourcis · **Super + Entrée** terminal ·
**Super + L** verrouiller · **Super + C** centre de contrôle. La liste complète est dans [RACCOURCIS.md](RACCOURCIS.md).

| Nouveau | Raccourci |
|---|---|
| Capture de l'écran · d'une zone · à annoter | **Impr. écran** · **Super + P** · **Super + Maj + S** |
| Capture de l'écran dans 5 s (compte à rebours en notification) · l'annuler. Autre délai : `nc-capture ecran --dans 3\|5\|10` (1 à 30) | **Ctrl + Impr. écran** · **Ctrl + Maj + Impr. écran** (ou `nc-capture annuler`) |
| Habiller une capture (coins arrondis, ombre, dégradé du thème, nouveau fichier « …-habillee.png », l'original reste intact) : bouton **Habiller** de la notification, ou `nc-capture habiller FICHIER` (si ImageMagick est installé) | — |
| Épingler une capture (petite fenêtre qui reste visible, bornée à 40 % de l'écran ; Échap ou clic droit la ferme et efface sa copie privée) : bouton **Épingler** de la notification, ou `nc-capture epingler [FICHIER]` (PNG ou JPEG) | — |
| Projeter : portable seul, dupliquer, étendre (côté au choix), second écran seul, mode compatible et profils d’affichage | **Super + O** |
| Historique du presse-papiers · émojis | **Super + Maj + V** · **Super + .** |
| Lumière de nuit · ne pas déranger | **Super + N** · **Super + Maj + N** |
| Loupe (zoom autour du curseur) | **Super + Ctrl + molette**, ou **Super + =** / **Super + -** |
| Mode Présentation : l'écran reste allumé grâce à sa propre inhibition, sans changer ton Café, et les notifications se taisent (concentration) ; refusé pendant le mode jeu. Une restauration échouée reste réessayable, sans annoncer le mode actif, et son erreur est critique | Spotlight (**Super + R**, « Mode Présentation ») ou `nc-presentation basculer` ; même geste pour tout remettre comme avant |
| Mode jeu : effets coupés, image envoyée sans attendre l'écran, notifications en pause, pointeur sans accélération (réglage `JEU_SOURIS_PLATE`) | **Super + Alt + G** (même touche pour sortir ; « ne pas déranger » revient à l'état d'avant la partie, même si tu sors pendant le message d'activation) |
| Thèmes : un carrousel dans l'île, un mini bureau par thème (fond, pilule, fenêtres, couleurs ; `←` `→` ou molette, `Entrée` applique, `Échap` ferme sans rien changer) ; aussi dans la recherche (« Thèmes ») ; en terminal : `nc-reglages themes --json` (liste en lecture seule) | **Super + Alt + T** |
| VPN : les tunnels VPN et WireGuard de NetworkManager dans un panneau de l'île (plusieurs tunnels à la fois, « Déconnecter » par tunnel, « Tout déconnecter », import d'un `.ovpn` ou `.conf` refusé s'il fait exécuter un script) ; un bouclier et « Fournisseur · pays » dans la pilule quand un tunnel est monté ; en terminal : `nc-vpn` | **Super + Alt + V** |
| Revenir au bureau précédent | **Super + chiffre** du bureau où tu es déjà |
| L'IA explique une zone de l'écran | **Super + Maj + I** |
| Le terminal écrit la commande décrite (relue avant Entrée) | **Alt + I** |
| Terminal moderne : historique, fichiers et dossiers en liste filtrable (fzf) · sauter vers un dossier · git lisible, lazygit, yazi | **Ctrl + R** / **Ctrl + T** / **Alt + C** · `z` `zi` · `lg` `y` ; `nc-outils` liste ce qui est actif (réglage « Outils modernes ») |
| Espace de code : le sélecteur de projets de l'île façon Raycast (recherche floue, aperçu : branche, derniers commits, README ; Tab choisit l'agent, Ctrl + G ouvre la page GitHub), puis Neovim + l'agent de l'IA (Claude Code, Codex…) + lazygit dans une fenêtre kitty ; sans l'île, le même sélecteur dans kitty | **Super + X** (`nc-code`) |

### Projeter sur un écran ou un projecteur

Ouvre **Super + O** pour choisir **Portable seul**, **Dupliquer**, **Étendre** ou **Second écran seulement**. Les flèches
**←** et **→** choisissent le mode, **↓** puis **←** ou **→** choisissent le côté pour étendre, et **Entrée** applique le choix.
**Tab** parcourt les commandes ; **Échap** ferme le panneau.

Si l’écran ou le projecteur n’affiche pas correctement l’image, essaie **Mode compatible**. Sélectionne sa sortie si plusieurs
sont proposées, puis **Dupliquer** ou **Étendre** (avec le côté de ton choix). Seules les sorties pour lesquelles un mode
compatible a été validé sont proposées.

Un changement d’affichage s’essaie pendant **15 secondes**. Choisis **Garder** ou **Annuler** dans la notification.
Sans réponse, la disposition précédente revient automatiquement, même si le projecteur n’affiche rien.
Les choix rapides, y compris le mode compatible, valent **pour la session en cours seulement**, même après **Garder**.

Après avoir terminé le test, rouvre **Super + O** et donne un nom à ta disposition, par exemple **Bureau** ou
**Projecteur Epson**, puis choisis **Enregistrer la disposition**. Ces noms sont des exemples : les profils sont les tiens.
Applique-les manuellement depuis le panneau. Quand plusieurs appareils peuvent correspondre, vérifie que le bon est branché
avant de choisir **Appliquer**. Choisis **Remplacer le profil** pour réenregistrer sous le même nom, ou **Supprimer** pour le retirer.

Si tu avais déjà un fichier `~/.config/nc/ecrans.conf`, il est conservé tel quel : aucune migration automatique ne
l’efface ni ne le remplace. Tes anciens choix y restent lus au rechargement de Hyprland ou au branchement d’un écran.
Pour les sauvegarder sans qu’ils soient encore appliqués, renomme le fichier (par exemple en `ecrans.conf.bak`).
Pour retrouver une disposition à la demande, enregistre-la comme profil puis applique-la manuellement.

## Île dynamique

Au centre de la barre, une pilule noire comme l'île de l'iPhone : l'heure, ta musique (pochette, onde sonore). Elle
s'étire quelques secondes pour le volume, la luminosité, un nouveau morceau, le chargeur, le profil d'énergie, le mode
jeu. Un clic sur la pilule classique ouvre le lanceur, ou la page de l’activité en cours (dans l’île ou au centre de contrôle).
Les capsules thématiques gardent leurs propres boutons. **Super + C** ouvre le centre de contrôle : Wi-Fi, Bluetooth, ne pas déranger,
mode jeu, musique, curseurs verticaux de luminosité et de volume, lumière de nuit, halo musical, profil d'énergie,
capture, notifications, réglages, verrouillage, extinction. **Appui long (ou clic droit)** sur Wi-Fi, Bluetooth ou le
volume : page de détails (réseaux avec mot de passe, appareils, sorties audio et micro). Clic ailleurs ou **Échap** : elle
se referme dans la pilule.

Horloges mondiales : le réglage `HORLOGES_VILLES` (8 villes au plus, sans réseau) fait afficher, par « heure » ou « horloges » dans la recherche, une carte par ville dans l'espace Actions du lanceur.

**Super + R** ouvre le lanceur, qui sort de l'île. Il a trois espaces dont les résultats ne se mélangent jamais :
**Applis** (applis et fenêtres ouvertes, l'espace de départ), **Fichiers** et **Actions** (tout le reste). `Tab` /
`Maj + Tab`, un clic sur l'onglet, ou ← → dans un champ vide changent d'espace. Un préfixe ci-dessous mène aux Actions.
Sans choix manuel, un calcul passe dans Actions si aucune appli ne commence par la saisie. Les autres recherches sans
préfixe restent dans Applis : ouvre l’onglet Actions pour chercher un réglage, une commande ou une action.
Actions : `> commande`, **`? question`** (et toute question comme « comment changer le fond d'écran » : réponses instantanées de la config, sans IA — réglages, raccourcis,
commandes, documentation, `nc-aide-config` ; Entrée sur un réglage ouvre la fenêtre des réglages dessus ;
la recherche de la fenêtre des réglages comprend aussi ces questions), et
**`+ nom` pour installer un logiciel** (dépôts de ta distribution, AUR avec paru ou yay, Flatpak ; `nc-logiciels`) :
Entrée ouvre un terminal qui l’installe, après ton mot de passe (et la recette PKGBUILD pour l’AUR). Dans Actions, en tapant sans
préfixe, deux logiciels à installer dont le nom commence par ta saisie s’ajoutent en bas (réglage « Logiciels à
installer dans le Spotlight »).
**`rappel 15h appeler le garage`** (ou `rappel 20 min …`, `reminder tomorrow 9am …`) programme une notification
locale, qui survit aux redémarrages ; `rappels` les liste et Entrée en supprime un (détails : `docs/pages-ile.md`).
**`note acheter du pain`** ajoute une ligne à ton fichier de notes local ; `notes` montre les dernières et ouvre le
fichier. Rien n'est envoyé.
**`mdp 20`** (ou `mdp`, `password 20` ; 8 à 64) propose de copier un mot de passe aléatoire ; il n'est généré et copié
qu'à la validation, jamais affiché, et l'historique de l'île ne le garde pas (ni une copie faite dans les 5 s
qui suivent). Il reste dans le presse-papiers jusqu'à la copie suivante ; les autres lecteurs du presse-papiers le
voient, sauf ceux qui respectent l'indice `--sensitive` (absent sur Debian 13) (détails : `docs/pages-ile.md`).
**Raccourcis web à toi** : `~/.config/nc/liens-web.conf`, une ligne `préfixe<TAB>nom<TAB>URL` (`%s` = ta saisie, encodée ; http ou https ; préfixe de 1 à 12 lettres minuscules ou chiffres ; 50 lignes et 16 Kio au plus ; `#` ignore la ligne). Exemple : `amz` puis `Amazon` puis `https://www.amazon.fr/s?k=%s` ; `amz chaussettes` ouvre la recherche. `g`, `yt`, `w` et les mots de l'île restent à eux. Gestion : `nc-reglages liens-web liste|ajouter|retirer` ou la section « Barre et dock » (liste, ajout par le champ « Ajouter un lien web » : `préfixe nom URL`, et retrait). Une ligne fausse est ignorée, et gardée telle quelle quand tu ajoutes ou retires un lien.

**Snippets** : tape `;mot` dans la recherche de l'île pour copier un texte court à toi. Ils se règlent dans nc-reglages, section « Snippets » (ou `nc-reglages snippets ajouter|retirer|liste`), et sont gardés EN CLAIR dans `~/.config/nc/snippets.conf` (0600, jamais sauvegardé ni envoyé au cloud ; nc-reglages le garde en 0600 ; un fichier que tu écris toi-même garde tes droits jusque-là). Un snippet secret (`!mot` à l'ajout) n'est jamais affiché, ne se donne que par l'entrée standard (`-`, jamais en argument) et passe par `nc-mdp --stdin` : l'historique du presse-papiers de l'île ne le garde pas. Sur Debian 13, wl-copy n'a pas `--sensitive` : un snippet secret y reste lisible par l'historique de Noctalia et par `clipboard_read`.
**`port 8080`** dit quel programme écoute sur ce port (TCP et UDP, par `ss`, du paquet iproute2) et **`processus firefox`**
liste tes processus de ce nom, en lecture seule ; ces lignes s'ajoutent aux résultats ordinaires.

**Emoji dans le Spotlight** : `:` puis un mot (`:coeur`, `:rire`, `:heart`) propose des emoji, en français comme en
anglais, sans accents ni casse ; Entrée copie l'emoji (`wl-copy`) et referme. Les 24 derniers choisis passent en
premier (`~/.local/state/nc/emoji-recents`, cachés pendant un partage d'écran). Tout est hors ligne : la liste
(`~/.local/share/nc/emoji/emoji.tsv`, 1 914 emoji d'Unicode 17.0 avec les mots-clés de CLDR 48.2, sans les variantes de
couleur de peau, licence Unicode à côté) n'est lue qu'à la première frappe de `:`, et refaite avec
`outils/emoji-generer.py`. Réglage « Emoji dans le Spotlight ».

**Super + X** ouvre l'espace de code, façon Raycast : une carte de verre centrée avec tes dépôts git récents (recherche
floue, le plus récent en haut), et à droite l'aperçu du projet choisi (branche, propre ou modifié, derniers commits,
début du README) ; Entrée ouvre Neovim et l'agent de l'IA dans kitty (`nc-code`), Tab choisit l'agent, Alt + Entrée
Neovim seul, Ctrl + E / Ctrl + Maj + C / Ctrl + G : le dossier, le chemin copié, la page GitHub. Rien ne tourne tant que
le panneau est fermé ; sans l'île, le même sélecteur s'ouvre dans une fenêtre kitty.

Si un agent IA suivi par `nc-claude` travaille déjà dans le dossier d'un projet (chemin réel comparé), sa ligne porte un
badge (« Claude travaille », « t'attend ») et Entrée te ramène à son terminal au lieu d'ouvrir un second espace ; Ctrl +
Entrée ouvre quand même. La toute première fois (aucun projet jamais ouvert), le panneau affiche une ligne d'aide en bas
et Neovim trois phrases d'accueil pour débutant (onglets Code / Git / Terminal, parler à l'agent, changer de panneau),
une seule fois (marqueurs dans `$XDG_STATE_HOME/nc/`).

La première ligne de la liste, « + Nouveau projet » (Haut depuis le premier projet, clic ou Ctrl + N : un petit choix
« Projet vide » / « Depuis GitHub »), « Projet vide » (ou `nc-code --nouveau NOM [--modele vide|python|c|web]`)
crée `~/Projets/NOM` (dossier réglable : `CODE_DOSSIER` dans nc-reglages) avec `git init`, un README et des fichiers de
départ, puis l'ouvre ; un nom déjà pris est refusé, rien n'est jamais écrasé. Ctrl + L (« Depuis GitHub » ; ou
`nc-code --cloner SOURCE`) clone un dépôt GitHub (`https://github.com/proprio/depot`, `git@github.com:proprio/depot.git`
ou `proprio/depot`, rien d'autre) : avec `gh` connecté, la liste de tes dépôts s'affiche dans le panneau
(`nc-code --github-json`, filtrable ; un cadenas pour les privés ; « déjà là » ouvre le projet au lieu de le cloner ;
masquée pendant un partage d'écran), sinon tu colles l'adresse et c'est `git clone` en https ; jamais sur un dossier
déjà là, sans aucun hook. Les agents proposés (Tab) : Claude Code, Antigravity (`agy`), puis les autres installés.
Neovim s'ouvre sur le projet (la session de la dernière fois, sinon l'explorateur et le README) ; son tableau de bord
est en français.

**L'IA du bureau** ([détails](docs/ia.md)) : une clé d'API (Anthropic, OpenAI, Gemini, Mistral, Groq, DeepSeek,
OpenRouter), Claude Code, Codex, Gemini CLI, OpenCode, Oh My Pi (`omp`), Ollama ou JARVIS — **automatique** (la meilleure disponible, la
suivante si elle échoue), **choisie**, ou **aucune** (tout est coupé, sur toutes les distributions) dans
**nc-reglages → Intelligence artificielle**. Elle explique une zone de l'écran
(**Super + Maj + I**), écrit une commande dans le terminal (**Alt + I**, à relire avant Entrée ; `ia question`).
Aussi : pastille IA du centre de contrôle, presse-papiers et notifications de l'île, bouton des captures, clic droit
dans les fichiers, Neovim (`Espace i`) et `nc-diag ia`. Dans un dépôt, `gcia` valide ce qui est indexé avec un message écrit par l'IA dans le style de tes derniers commits (tu le relis dans ton éditeur ; un secret dans le diff : rien n'est envoyé). `nc-claude installer` donne aussi à Claude Code une ligne d'état aux couleurs du bureau (modèle, dossier, branche, contexte, coût), seulement si tu n'en as pas déjà une. Clés : `nc-ia configurer`, la fenêtre « Clés des IA » (privées, jamais affichées, essayées tout de suite).

Casque Bluetooth (AirPods…) sans micro : `nc-micro-bluetooth` le passe en mode appel si besoin, réactive son micro
(souvent resté coupé) et le choisit par défaut ; `nc-micro-bluetooth musique` remet le mode musique, sans micro.

Sur l’île Quickshell, **Notifications** et **Musique** (quand un lecteur est actif) s’ouvrent en cartes compactes
qui reprennent le style de la capsule. Ce sont les seules pages actives par défaut ; les autres restent accessibles
via **nc-settings → Pages de l’île**. Les [réglages de pages](docs/pages-ile.md) prennent effet sans redémarrage.
Sur l’île repliée, la molette verticale règle le volume de sortie par pas de 5 points, y compris avec Sakura.
Sous Sakura, la bannière des notifications et la pastille de volume reprennent les couleurs de Pétale,
quelle que soit la variante de l’île.

Avec Quickshell, **Super + C** (`nc-shell-msg control-center`) ouvre le centre de contrôle au bord de la
barre de l'écran actif. Un clic sur Wi-Fi, Bluetooth ou Son dans la barre ouvre directement son tiroir près du bouton.
À l'intérieur du centre, le détail remplace l’accueil au même endroit. **Tab** choisit un contrôle, **Entrée** ou
**Espace** l'active, et **Échap** revient au tableau de bord puis ferme le panneau. Les flèches règlent la glissière sélectionnée.

**Super + Alt + ,** (`nc-reglages fenetre`) ouvre les réglages sur leur page d'accueil : choisir une
catégorie, puis une page, ou rechercher un réglage dans toutes les catégories. Les actions qui produisent un résultat
affichent son texte complet dans un dialogue. Les Réglages et le Centre de contrôle ont chacun leur fenêtre dédiée,
distincte des cartes de l’île.

L'île complète est dessinée par **Quickshell** par-dessus la barre de Noctalia (`~/.config/quickshell/nc-ile`,
service `nc-ile`), avec les icônes Material Symbols Rounded. Quickshell vient du paquet sur Arch, du dépôt COPR sur
Fedora, et il est compilé par l'installation sur Debian et Ubuntu. Sur openSUSE (pas de paquet), ou si la compilation
échoue, l'installation met à la place le plugin Noctalia `nc/ile`. Ce n'est **pas la même île** : seulement la pilule
au centre de la barre et le centre de contrôle qui s'ouvre juste dessous (Wi-Fi, Bluetooth et Son avec leurs pages de
détails). Il n'a ni le Spotlight de l'île, ni ses notifications, ni les autres pages, ni « Pourquoi ça se vide ? », ni
partage d'écran discret. Les réglages « Île » et « Pages de l'île » de `nc-reglages` n'apparaissent donc qu'avec
l'île Quickshell.

**Panneaux modulaires (expérimental, île Quickshell seulement).** Dans **nc-reglages → Barre et dock → Barre
modulaire**, ou avec `nc-reglages set BARRE_MODULAIRE oui`. Noctalia garde le fond, le verrouillage et ses menus,
mais ne dessine plus de barre : Quickshell dessine les pastilles flottantes dans une seule surface par bord
(`BarreFlottante.qml`, masque sur les pastilles au repos, le vide laisse passer les clics), et garde une barre d'un
seul tenant pour les thèmes à fond visible (`BarreContinue.qml`). Par défaut, chaque bord de barre réserve une marge
aux fenêtres (`reserve_space = false` la désactive). La bande optionnelle de l'île ne s'ajoute pas à celle d'une
barre haute. Quand l'île ou le tiroir JARVIS s'élargit, la barre réagit en GPU selon `BARRE_REACTION` (`glisser` par
défaut : clip progressif du titre puis glissement latéral borné et fondu ; ou `fondu` sur place), synchronisée avec
`Mouvement.qml` (`ILE_ANIM`, `ILE_ANIM_VITESSE`, `ILE_ANIM_BATTERIE`, `ILE_ANIM_ECRANS`). `BARRE_CONTENU` choisit
entre la composition complète du thème (`theme`) et la barre épurée (`minimale` : bureaux, île, réseau, son, batterie).
Les animations de l'île, de la barre et des panneaux suivent la fréquence de l'écran (60, 144, 165, 240 Hz…), même quand
elle change en cours de route ; `ILE_ANIM_IMAGES` (nc-reglages → Animations → Fluidité des animations) les plafonne à 120,
60 ou 30 images par seconde. Un mouvement sans fin (logo qui tourne, onde) ne dépasse jamais 60.
Les jauges CPU, RAM et disque du bureau lisent les mêmes mesures que celles de la barre, sans seconde sonde.
Bluetooth et la zone de notification sont masqués si leurs modules Quickshell ne sont pas installés.

Les thèmes gardent leur composition `noctalia.bar.default` et peuvent ajouter `noctalia.bar.<nom>` sur un autre bord.
`position` accepte `top`, `bottom`, `left`, `right` ; `start`, `center`, `end` ordonnent les blocs,
et `capsule_group` réunit plusieurs widgets dans la même pastille. Les instances `noctalia.widget.t-<nom>` gardent
leurs réglages par widget. Le placement est déclaratif, pas un éditeur par glisser-déposer. Ne pas modifier
`~/.config/nc/panneaux.json`, régénéré par `nc-reglages`. `nc-reglages set BARRE_MODULAIRE non` restaure la barre de Noctalia.
La bascule se fait depuis une session Hyprland : si la barre entrante ne s'affiche pas sur les écrans concernés, la barre
sortante est conservée. En particulier, l'activation ne masque pas Noctalia si `nc-ile.service` est arrêté.

**Île Quickshell seulement :**

- **Pourquoi ça se vide ?** Au Centre de contrôle, dans Batterie, quand le PC est sur batterie et qu'elle baisse, un bouton explique pourquoi
  et propose au plus 3 actions, chacune confirmée avant d'être faite.
- **Santé du PC** (page Santé, seulement si la machine a des capteurs) : températures du processeur, de la
  carte graphique (si elle est réveillée, jamais réveillée pour ça), du SSD, de la mémoire et du Wi-Fi, vitesse des
  ventilateurs, charge et programme le plus gourmand, profil d'énergie avec bascule (par le service de profils, jamais
  `/sys`). Jauges qui virent à l'orange puis au rouge. **Alerte de surchauffe** (`nc-reglages` → Île, `CHALEUR_ALERTE`,
  95 °C par défaut, 0 = jamais) : au-delà du seuil pendant plus d'une minute, la pilule le dit et une notification
  explique les causes probables et les gestes utiles (profil Performance, Fn + Q sur un Lenovo, grilles d'aération),
  avec un bouton « Mode Performance » ; une seule fois, puis silence jusqu'au retour à la normale. La veille ne coûte
  presque rien : deux fichiers du noyau relus par l'île toutes les 20 s, écran allumé seulement, aucun processus.
- **Partage d'écran discret** (`nc-reglages` → Notifications) : pendant un partage d'écran (Discord, Meet, Teams…), les
  notifications n'apparaissent pas en bannière, même les urgentes. Elles restent dans la page Notifications, et la pilule
  montre « Partage ». Les aperçus du presse-papiers de l'île sont cachés pendant ce temps.
- **Téléchargement terminé** (`nc-reglages` → Île, réglage `ILE_TELECHARGEMENTS`) : pendant un téléchargement du
  navigateur (fichiers `.part`, `.crdownload` ou `.tmp` du dossier Téléchargements), la pilule montre le fichier, la taille
  et la vitesse ; à la fin, « Fichier.pdf téléchargé », et un clic sur la pilule ouvre le dossier. Avec `inotifywait`
  (paquet `inotify-tools`, facultatif), la fin est vue à l'instant et rien ne tourne au repos ; sans lui, l'île relève
  le dossier toutes les 6 s (30 s sur batterie). Rien écran éteint, et rien pendant un partage d'écran.
- **Pause des yeux 20-20-20** (`nc-reglages` → Île, réglage `PAUSE_YEUX`, éteint par défaut) : toutes les 20 minutes
  d'écran, la pilule dit « Regarde au loin » pendant 20 secondes, sans son. Rien pendant le mode jeu, un partage d'écran
  ou une fenêtre en plein écran (la pause attend 20 minutes de plus). Écran éteint ou verrouillé, le minuteur s'arrête et
  repart de zéro au retour. Éteint, aucun minuteur ne tourne.
- **Actions rapides du presse-papiers** (`nc-reglages` → Île, réglage `ILE_PRESSE_ACTIONS`) : sous un texte copié, la page
  Presse-papiers propose selon ce qu'il est : une couleur (`#rgb`, `#rrggbb`, `rgb(…)`) avec sa pastille et ses
  conversions hex, rgb et hsl ; un lien http(s) avec « Ouvrir » ; un chemin qui existe avec « Ouvrir le dossier » ; un calcul
  (`2+3*4`) avec son résultat par `qalc` s'il est installé ; un nombre avec ses écritures hexadécimale et binaire. Les
  commandes sont lancées en argv, et seulement sur ton clic. Le calcul d'aperçu n'accepte que des chiffres et des opérateurs
  (aucun taux de change n'est cherché en ligne), est borné à 2 s et ne se lance qu'à l'affichage de la carte. Tout est caché
  pendant un partage d'écran.
- **Coller transformé** (page Presse-papiers) : sur un texte de l'historique, trois boutons au survol, au clic seulement : « minuscules », « MAJUSCULES » et « JSON mis en forme » (seulement pour un objet ou un tableau JSON valide). Le résultat est recopié comme la remise en texte brut ; rien pour un texte que l'historique a coupé (plus de 4 000 caractères), rien pour un secret (jamais gardé dans l'historique).
- **QR code d'un texte copié** (page Presse-papiers, bouton « QR » sur un texte) : affiche le QR code du texte dans la page,
  avec son début en dessous et « Retour » (ou Échap) ; `nc-qr` lit le texte sur l'entrée standard (jamais en argument), 2000
  caractères au plus, PNG privé dans `$XDG_RUNTIME_DIR/nc-qr/`, retiré en quittant la vue. Demande le paquet **`qrencode`**
  (facultatif : `pacman -S qrencode`, `apt install qrencode`, `dnf install qrencode` ou `zypper install qrencode`) ; sans
  lui, le bouton n'apparaît pas. Caché pendant un partage d'écran. Les paquets facultatifs sont listés dans `install.sh`.
- **Fond du jour et fond de la nuit** (`nc-reglages` → Fonds d'écran, réglage `FONDS_JOUR_NUIT`, désactivé par défaut) : crée les sous-dossiers
  `jour` et `nuit` dans le dossier des fonds d'écran ; le fond change à 7 h et à 19 h (`nc-fond-jour-nuit`, par `noctalia msg wallpaper-set`,
  donc les couleurs suivent). Il passe devant le changement automatique de fond, coupé alors. Un seul minuteur systemd de session est posé
  jusqu'à la prochaine bascule, rien ne tourne entre deux ; rien écran éteint ou verrouillé, rattrapage au réveil. Aucun appel réseau.
- **Thème du jour et thème de la nuit** (`nc-reglages` → Apparence, réglage `THEMES_JOUR_NUIT`, désactivé par défaut ; `THEME_JOUR`,
  Sakura par défaut, et `THEME_NUIT`, Tokyo Night par défaut) : le thème change aux mêmes heures que le fond, par le même minuteur, comme
  si tu l'avais choisi (`nc-reglages set STYLE`), avec ses fonds et sa transition. Un thème choisi à la main reste jusqu'à la bascule
  suivante. Pendant le mode jeu, le mode Présentation, un partage d'écran ou une fenêtre en plein écran, il attend la fin. Avec
  `FONDS_JOUR_NUIT`, le fond du jour ou de la nuit passe devant celui du thème. Un thème supprimé laisse celui en place.
- **Rappel de débrancher** (`nc-reglages` → Énergie, réglage `BAT_RAPPEL_80`, désactivé par défaut, seuil `BAT_RAPPEL_SEUIL`, 80 % par défaut) :
  pendant la charge, une seule notification douce quand la batterie atteint le seuil, puis plus rien avant le prochain branchement.
  Lu par l'île sur les changements d'état d'UPower, sans sondage. Pas de rappel avec une limite de charge matérielle active, ni sans
  batterie ; reporté pendant un partage d'écran ou un jeu.
- **Ne pas déranger automatique** (`nc-reglages` → Notifications, réglage `NPD_AUTO`, activé par défaut) : la même retenue
  que pour le partage d'écran pendant le mode jeu et pendant une projection (écran du PC dupliqué, ou éteint au profit d'un
  projecteur ou d'un second écran avec `nc-ecrans`, Super + O ; étendre le bureau n'en fait pas partie). Les bannières
  restent dans la page Notifications, et une seule notification dit à la fin combien sont arrivées. La projection est
  lue par `hyprctl monitors all -j`, seulement quand Hyprland signale un écran qui change et jamais écran éteint. Ton
  réglage Concentration n'est pas touché.
- **Batterie des casques Bluetooth** (`nc-reglages` → Île, réglage `ILE_CASQUE_BATTERIE`) : à la connexion d'écouteurs ou
  d'un casque qui donnent leur batterie (AirPods…), la pilule montre son nom et son niveau pendant 3 s, puis le Son du
  Centre de contrôle l'affiche à côté du casque. Le niveau vient d'UPower (aucun processus, aucun sondage) ; rien si le casque ne le donne pas.
  Souris, claviers, manettes et pavés tactiles sans fil : le tiroir Bluetooth montre « Connecté · 40 % » (en orange à 20 %
  ou moins), reconnus par leur adresse, sinon par leur nom s'il est unique ; rien s'ils ne donnent pas leur niveau.
- **VPN** (**Super + Alt + V**, `nc-vpn`) : les connexions VPN et WireGuard que NetworkManager connaît déjà, dans un panneau de
  l'île : tous les tunnels montés (plusieurs à la fois) avec un bouton « Déconnecter » chacun, « Tout déconnecter », un clic sur
  une autre connexion la monte, « Importer… » prend un `.ovpn` (OpenVPN) ou un `.conf` (WireGuard). L'import refuse un fichier
  qui ferait exécuter quelque chose (`up`, `down`, `route-up`, `script-security` au-dessus de 1, `plugin`, `PostUp`…), un lien,
  un fichier de plus de 64 Kio ; les certificats donnés par un chemin relatif (`ca`, `cert`, `key`, `tls-auth`…) sont lus depuis le
  dossier du `.ovpn` et mis dans une copie (PEM texte seulement) ; un bloc
  `<auth-user-pass>` (identifiant puis mot de passe) est accepté : le mot de passe va dans le trousseau de la session
  (`secret-tool`, paquet `libsecret` ; `libsecret-tools` sur Debian, `secret-tool` sur openSUSE ; il faut un trousseau ouvert comme gnome-keyring),
  jamais dans un fichier, et l'import est refusé s'il manque ; la connexion est privée à toi, sans connexion automatique, et ses secrets restent chez NetworkManager. **Super + Alt + V**
  et un clic sur l'indicateur ouvrent directement ce panneau complet (sa section « Protections » porte le kill switch, voir plus bas). Un bouclier vert et « Fournisseur · 🇫🇷 FR » (« +1 » s'il y a plusieurs tunnels) sont devant l'heure de la pilule
  tant qu'un tunnel est RÉELLEMENT monté dans NetworkManager (`VPN_INDICATEUR`, oui par défaut) ; un client installé mais pas
  connecté ne compte jamais. Fournisseur et pays sont déduits sans réseau du nom de la connexion et de l'interface
  (`nc-vpn indicateur --json`, un seul `nmcli`) : Proton VPN, Mullvad, NordVPN, Surfshark, ExpressVPN, Private Internet Access,
  Windscribe, CyberGhost, IVPN, AirVPN ; un pays est un code ISO à deux lettres du nom (`FR#12`, `fr1`, `fr-par…`), le drapeau
  vient des indicateurs régionaux Unicode (jamais une image). Nom inconnu : seulement le nom de la connexion. Pendant un partage
  d'écran, la pilule et le panneau disent « VPN » seul. Si le client commercial met aussi une icône dans ta barre d'état, tu peux
  la masquer dans ses propres réglages, dans ceux de ta barre, ou avec `VPN_MASQUER_TRAY` (voir plus bas).
  **Mullvad** : les fichiers WireGuard du générateur de Mullvad (`nc-vpn importer se-got-wg-001.conf`) sont reconnus par le nom du
  profil (`se-got-wg-001` : pays `SE`). Avec l'application officielle (commande `mullvad`, tunnel hors de NetworkManager), si
  aucun tunnel NetworkManager n'est monté, la pilule lit `mullvad status --json` (2 s au plus, seulement si la commande existe),
  rafraîchie par `mullvad status listen` (écran allumé, et panneau ouvert ou tunnel actif seulement, jamais en boucle). Le
  panneau a une section Mullvad : Connecter / Déconnecter et « Choisir le pays » (`mullvad relay set location fr`, deux lettres
  minuscules). Le numéro de compte n'est jamais lu ni montré : seulement « connecté au compte » ou non. Mise à jour sur les
  événements de NetworkManager (`nmcli monitor`), jamais en boucle, rien écran éteint ; pendant un partage d'écran, noms,
  interfaces et IP sont masqués. Ton IP publique n'est montrée que si tu le demandes (`VPN_IP_PUBLIQUE` à oui et
  `VPN_IP_SERVICE` : une adresse `https://…` ; demandée à l'ouverture du panneau et quand un tunnel change, jamais en boucle).
  Module OpenVPN de NetworkManager proposé à l'installation (facultatif) ; WireGuard est déjà dans NetworkManager. Pas de
  client commercial.
  **Vraie fenêtre et barre** : le panneau est une vraie fenêtre (titre exact « VPN », flottante, centrée à l'ouverture par
  `nc/automatismes.lua`, jamais mémorisée comme les autres fenêtres flottantes, sans focus clavier exclusif) : elle apparaît dans
  l'aperçu des bureaux, **Super + Q** la ferme sans toucher à l'île, et son contenu défile quand elle est basse. Réglage
  `VPN_PILULE_BARRE` (non par défaut : la barre ne change pas tant que tu ne le demandes pas) : une pilule VPN dans la barre
  Noctalia, juste avant le profil d'énergie (plugin `nc/vpn`) : bouclier, fournisseur et pays réellement connectés (« VPN » seul
  pendant un partage d'écran), un clic ouvre la même fenêtre, même déconnecté. L'île écrit son état dans
  `$XDG_RUNTIME_DIR/nc-vpn-barre.json` (0600) quand il change ; la pilule le lit seulement s'il a changé et écran allumé, aucune
  commande réseau. Réglage `VPN_MASQUER_TRAY` (non par défaut) : cache dans la barre les icônes de NordVPN, Proton VPN et Mullvad
  (liste `hidden` du widget `tray` de Noctalia) sans rien désinstaller. Réglage `VPN_BOUCLIER_WIFI` (oui par défaut) : non garde
  l'icône Wi-Fi de Noctalia au lieu de son bouclier VPN (`vpn_status = "hidden"` du widget `network`, écrit dans `zy-reglages.toml`,
  jamais dans `config.toml`). Le bouton « Un seul indicateur » de la fenêtre VPN (`nc-reglages vpn-un-indicateur`) pose les quatre
  d'un coup : la pilule de la barre seule (`VPN_PILULE_BARRE=oui`, `VPN_MASQUER_TRAY=oui`, `VPN_INDICATEUR=non`, `VPN_BOUCLIER_WIFI=non`).
  Ces réglages sont dans le ⚙ de la fenêtre VPN (section Île) et dans la fenêtre des réglages.
  **Fournisseurs** (`nc-vpn fournisseurs-json`, pour la fenêtre VPN ; contrat dans `docs/vpn-contrat.md`) : NordVPN (CLI officielle
  `nordvpn`), Proton VPN (CLI officielle `protonvpn`, sinon l'application `protonvpn-app`) et Mullvad (`mullvad`), chacun dans l'un de trois états : **absent**
  (commande introuvable, silencieux), **sans compte** (installé, pas de compte connecté ; pour Nord aussi : abonnement VPN inactif ou non confirmé) ou **prêt** (compte connecté) ; les pays ne
  sont proposés qu'à l'état prêt. `nc-vpn fournisseur nord|proton|mullvad connecter FR | deconnecter | login` (code pays en deux
  lettres MAJUSCULES, vérifié avant tout appel). Nord : l'état vient de `nordvpn account` (seul « connecté ou non » est gardé,
  jamais l'e-mail ni un jeton), les pays de `nordvpn countries`, `connect` reçoit le nom exact de la CLI ; `login` lance `nordvpn
  login` et n'ouvre l'adresse qu'il donne (avec `xdg-open`) si elle est en https sur nordaccount.com ou nordvpn.com. Le premier
  lancement de `nordvpn` pose une question (statistiques anonymes) : ouvre un terminal et lance `nordvpn` une fois ; sans le groupe
  `nordvpn` dans ta session, ajoute ton compte au groupe puis rouvre la session (aucune élévation de notre part). Proton : l'état vient de `protonvpn info`
  (seul « un compte existe » est gardé, jamais son nom), les pays de `protonvpn countries list` (le nom vient du code ISO, pas de la
  CLI), le tunnel de NetworkManager (connexion « ProtonVPN SERVEUR ») ; la CLI n'est lue que quand tu ouvres l'onglet Proton, jamais en
  arrière-plan, et jamais `protonvpn status` (il réappliquerait le kill switch de Proton) ; `connecter FR` lance `protonvpn connect --country FR` et `deconnecter` lance `protonvpn
  disconnect` (refusé si le kill switch est actif). La CLI refuse de tourner avec l'application Proton ouverte : l'île te dit alors de
  fermer l'application (nous ne la fermons jamais). `login` (le bouton « Se connecter au compte » ferme d'abord la fenêtre VPN, qui sinon avalerait ta saisie) ouvre l'application Proton si
  elle est installée, sinon une fenêtre kitty où tu tapes ton nom de compte, puis Proton te demande lui-même le mot de passe (jamais chez nous ; une clé de
  sécurité doit être sous la main, ou connecte-toi par l'application) ; le trousseau de clés peut demander son déverrouillage. Sans la CLI mais avec l'application,
  Proton reste « piloté dans son application » (bouton « Ouvrir Proton VPN »). Mullvad : « compte connecté » vient d'un
  `mullvad account get` dont la sortie (qui porte le numéro) est lue en mémoire puis jetée, les pays de `mullvad relay list` (sinon la
  liste ISO intégrée), `login` ouvre l'appli ou dit de lancer `mullvad account login` dans un terminal. Le nom d'un client installé ne fait jamais office de fournisseur connecté : la pilule ne
  montre qu'un tunnel réellement monté.
  **Kill switch** (facultatif, coupé par défaut : `VPN_KILLSWITCH` à oui dans `nc-reglages` → Île). Quand un tunnel est monté, il
  bloque toute sortie de l'ordinateur hors du tunnel, pour qu'une coupure du tunnel ne laisse rien fuir. L'interrupteur « Bloquer
  tout hors du VPN » est dans la section « Protections » du panneau (confirmation avant d'activer, rien pendant un partage
  d'écran, couper en un clic) ; en terminal : `nc-vpn killswitch activer | desactiver | etat | limites`. Il demande un petit
  assistant root, `system/nc-vpn-root`, que `install.sh` pose seulement si tu réponds oui à une question à part (non par défaut ;
  il propose alors le paquet `nftables`). Pas posé, le panneau dit « Pas installé » (sans bouton Couper) et son bouton « Installer
  l'assistant… » ouvre une fenêtre kitty qui lance seulement `install.sh --seulement killswitch` (le clone noté par `install.sh`
  dans `~/.config/nc/depot` ; la même question, `--oui` ne l'accepte pas), puis relit l'état. Avant de poser un assistant root, `install.sh` vérifie le clone : un vrai dossier à toi, sans écriture pour le groupe ni les autres, avec `.git`, et `system/` identique au dernier commit ; il affiche le chemin et le commit, refuse sinon, et pour des modifications locales pose une question à part (non par défaut, `--oui` ne l'accepte pas). L'assistant : il ne sait qu'`activer`, `desactiver` et `etat`, valide chaque argument (le tunnel doit
  être un vrai TUN/TAP ou WireGuard, jamais le Wi-Fi ni l'Ethernet ; les serveurs sont des adresses IP, 8 au plus) et n'écrit que
  sa propre table nft `inet nc_vpn` (les autres règles ne sont ni lues ni touchées). Sortent seulement : la boucle locale, le
  tunnel, DHCP, le voisinage IPv6, les adresses et ports du serveur VPN (port obligatoire), puis le DNS (ports 53 et 853) est jeté, puis les sous-réseaux
  directement attachés à tes cartes réseau (jusqu'à /16 en IPv4 et /48 en IPv6, pas tout le réseau privé) ; le reste est jeté. Refusé avec un message clair si `nft` manque, si `firewalld` ou `ufw` est actif
  (ils gardent la main ; pour ufw, c'est `ENABLED=yes` dans `/etc/ufw/ufw.conf` qui compte) ou si l'application Mullvad tourne (utilise plutôt sa protection : `mullvad lockdown-mode set on`).
  **Limites** (affichées avant l'activation) : ne dure pas après un redémarrage ; ne couvre pas le forwarding des conteneurs ni des
  machines virtuelles ; à couper pour changer de serveur (les adresses sont figées) ; un seul serveur (pas de multi-remote, pas
  de nom d'hôte : mets l'adresse IP) ; un tunnel doit être monté avant d'activer ; le réseau local reste joignable sauf le DNS ; un rechargement de nftables
  (`systemctl reload nftables`, `nft flush ruleset`) efface la protection. **Pour tout couper depuis un TTY** :
  `sudo nft delete table inet nc_vpn`.
  En terminal : `nc-vpn etat-json | liste |
  connecter UUID | deconnecter UUID | tout-deconnecter | importer FICHIER | killswitch …`.
- **Appel en cours** (`nc-reglages` → Île, réglage `ILE_APPEL`) : une appli enregistre le micro (Discord, navigateur,
  Zoom, Teams…) depuis plus de 2,5 s : la pilule montre l'icône de l'appli, la durée de l'appel et le niveau du micro ;
  la page Appel coupe ou réactive le micro (sur la source qu'utilise l'appli, sinon la source par défaut) et rappelle
  qu'un casque Bluetooth en mode appel joue en mono. Appel commencé micro coupé : « Micro coupé » dans la pilule, et un
  micro barré orange tant qu'il l'est. Détection par les événements de PipeWire, aucun sondage ; seul le niveau du micro
  est mesuré (un chiffre par image, jamais le son), et seulement pendant qu'il s'affiche, écran allumé, hors Économie.
- **Commande longue dans le terminal** (`nc-reglages` → Île, réglage `ILE_TERMINAL`) : une commande zsh qui dure 10 s
  ou plus (compilation, copie, mise à jour…) s'affiche dans la pilule avec sa durée, puis « Terminée » ou « Échec (code) »
  avec un clic pour revenir au terminal. `~/.config/nc/terminal.zsh` (chargé par `~/.zshrc`) écrit un petit fichier dans
  le dossier privé de la session avec les commandes internes de zsh, que l'île surveille : aucun processus, aucun sondage.
  Vie privée : seul le **nom du programme** est noté (`make`, `rsync`…), jamais ses arguments ; une ligne qui commence par
  une espace, et les programmes interactifs (éditeurs, ssh, pagers, consoles…) ne sont pas notés ; pendant un partage
  d'écran, la pilule dit « Commande » sans le nom. Le retour au terminal passe par le pid du terminal qui a lancé zsh :
  sous tmux ou dans une instance unique de kitty, ce peut être une autre fenêtre, ou aucune.
- **Résumé au réveil** (`nc-reglages` → Île, réglage `ILE_RESUME_REVEIL`) : au retour après 4 h ou plus d'écran éteint ou
  verrouillé, ou la première fois du jour après 5 h, la pilule dit « Bonjour » (« Bonsoir » le soir) avec la météo, les
  rendez-vous du jour, le nombre de mises à jour du système et la batterie (sur batterie seulement), puis s'efface au
  bout de 8 s ; un clic ouvre la page Résumé. Rien de nouveau n'est demandé au réseau : météo déjà chargée par l'île,
  mises à jour lues dans le cache de `nc-paquets`, agenda seulement si Google Agenda par JARVIS est déjà configuré
  (une ligne absente sans donnée). Rien pendant un partage d'écran (repris à la fin s'il est encore le matin) ni en
  mode jeu. Aucun minuteur en continu : l'île note l'heure quand l'écran s'éteint (`$XDG_STATE_HOME/nc/ile-resume`).
- **Lanceur qui sort de la pilule** (`nc-reglages` → Île, réglage `ILE_LANCEUR_FONDU`, non par défaut) : Super + X ouvre l'espace de
  code en partant exactement de la pilule de l'île (place, taille, rayon, couleur), qui grandit avec un ressort pendant que la
  pilule se cache ; à la fermeture, l'inverse. Rien en continu ; ouverture directe avec les animations réduites, pendant un partage
  d'écran ou sur un autre écran que l'île. Le Spotlight est déjà la pilule qui grandit.
- **Modes Concentration** (`nc-reglages` → Île, réglage `ILE_CONCENTRATION`) : des modes que tu crées toi-même (Travail, Nuit,
  Jeu en un clic, ou ton propre nom) par un appui long sur Ne pas déranger dans le centre de contrôle. Un mode règle d'un
  coup Ne pas déranger, un profil d'énergie de `nc-energie` (rien de plus que ce qui existe, pas de nouvelle commande
  root), le fond du jour ou de la nuit (si `FONDS_JOUR_NUIT` est allumé) et l'IA des notifications (jamais touchée avec
  `IA_MODE=non`). Le désactiver remet ce qu'il avait changé, sauf ce que tu as modifié à la main entre-temps. Le mode actif
  survit au redémarrage de l'île (`~/.local/state/nc/modes-etat.json`) ; les modes sont dans `~/.config/nc/modes.json`.
  Aucun mode au départ, rien ne s'applique sans ton clic, aucun minuteur. Pastille dans la pilule (icône et nom court ;
  l'icône seule pendant un partage d'écran).
- **Presse-papiers de l'île** (`nc-reglages` → Île, réglage `PRESSE_DUREE`) : les textes et images non épinglés sont
  effacés après 1, 7 (par défaut) ou 30 jours, ou jamais. Les épinglés restent. L'effacement se fait à la lecture ou à
  l'écriture de la liste, sans minuteur.
- **Météo et vie privée** (`nc-reglages` → Île, réglage `METEO_VILLE`) : position estimée par ipwho.is d'après ton IP,
  météo par Open-Meteo. Si tu saisis une ville, seul son nom part vers Open-Meteo (jamais vers ipwho.is) ; une ville
  introuvable est signalée dans l'île, sans repli sur ton IP. Hors ligne, la dernière météo n'est gardée que pour la même
  ville, et marquée « ancienne » au-delà de 3 h.

## Automatismes

| | |
|---|---|
| **Halo musical** | Quand de la musique joue, le halo coloré de la fenêtre active pulse sur les basses (cava écoute la sortie son). Coupé en Économie, en mode jeu et sur batterie (sauf en Performance). **Super + Alt + M** pour le couper ou le remettre ; `nc-pouls demo` pour le voir sans musique. |
| **Fond vivant** | nc-reglages → Fonds d'écran → Fond animé : *Aurore* (de grandes lueurs du thème dérivent par-dessus ton fond, jamais à sa place) ou *Vivant* (l'aurore prend la teinte de l'heure, pulse sur les basses avec le halo musical et suit la météo de l'île : gouttes, flocons, brouillard). Coupé par défaut ; 15 images/s au plus, rien de calculé fenêtre ouverte, écran éteint, en Économie, en jeu ni sur batterie (réglage « aussi sur batterie »). |
| **Mode jeu automatique** | Un jeu s'ouvre (Steam, Proton, gamescope, `.exe`, sauf Roblox et Roblox Studio) : profil Performance et mode jeu. Le dernier jeu fermé : retour au profil d'avant, effets et notifications rétablis. |
| **Marque-pages de fenêtres** | **Super + Ctrl + 1…4** : le premier appui attache la fenêtre active à la touche ; ensuite, la touche t'amène à elle depuis n'importe quel bureau, et depuis elle te ramène à la fenêtre d'avant. **Super + Ctrl + Maj + 1…4** pour en attacher une autre. |
| **Fenêtres flottantes** | Chaque appli flottante (calculatrice, réglages, lecteur…) se rouvre à la taille et à la place où tu l'as fermée, en proportion de l'écran. |
| **Aimantation des fenêtres** | Avec la souris (nc-reglages → Clavier et souris : Souris ou Les deux), une fenêtre glissée (Super + glisser, ou bouton latéral arrière maintenu) et lâchée près d'un bord se range : en haut elle s'agrandit, sur un côté elle prend la moitié, dans un coin le quart. Seuls les bords du bout des écrans comptent : entre deux écrans, la fenêtre passe. Un cadre d'aperçu de l'île montre la place pendant le glisser (rien ne tourne hors d'un glisser). Lâcher Super avant le bouton dépose la fenêtre de la même façon. Une fenêtre à taille minimale qui dépasse sa place reste entière à l'écran, du côté du bord choisi. La fenêtre rangée prend exactement la place d'une tuile (bordure comprise). Super + V, un glisser loin des bords ou la sortie du plein écran la remettent comme avant : sa taille et sa place, ou sa case dans le pavage. Réglages (Fenêtres) : distance du bord, taille des coins, cadre d'aperçu, et masquer les autres fenêtres quand on agrandit par le haut (elles reviennent à la sortie du plein écran). |

### Tes raccourcis

Le plus simple : `nc-reglages raccourcis` (ou `nc-raccourci`) : la section Raccourcis de la fenêtre des réglages (de
l'écran texte par SSH ou sans île). Tous les raccourcis y sont listés ; Entrée sur l'un d'eux pour changer ses touches (tu appuies sur la nouvelle combinaison) ou le désactiver, « Ajouter un raccourci »
pour en créer un. En ligne de commande :

```bash
nc-raccourci ajoute "Super+B" firefox              # Super + B : va à Firefox s'il est ouvert, sinon le lance
nc-raccourci ajoute "Super+Alt+S" "ile son"        # ouvre le Son du Centre de contrôle (aussi : bureau 3, ou une commande)
nc-raccourci change "Super+Entrée" "Super+T"       # un raccourci de la config sur d'autres touches
nc-raccourci desactive "Super+N"                   # désactive un raccourci de la config
nc-raccourci retablit tout                         # annule tes changements de raccourcis de la config
nc-raccourci liste                                 # tous les raccourcis, et tes changements
```

Tout est gardé dans `~/.config/nc/raccourcis.conf`, jamais touché par les mises à jour ; une combinaison déjà prise est refusée.

Ils apparaissent tout de suite dans la fiche **Super + /** (section « Mes raccourcis »). Une combinaison déjà prise est
refusée, en tenant compte de la disposition du clavier (AZERTY, QWERTZ…). Ils sont rangés dans `~/.config/nc/raccourcis.conf`,
qu'aucune mise à jour ne remplace (tes propres règles Hyprland vont dans `~/.config/hypr/perso.lua`, exemples dedans).

## Écrans

Chaque écran reçoit sa définition native et une échelle choisie d'après sa densité de pixels (mêmes seuils que Hyprland), sans
jamais descendre sous 1600 x 900 points utiles : un portable 15" en 1920 x 1080 est à 1,2 (et non 1,5, où tout paraît zoomé).
Sur un écran à haute fréquence, la définition native est le mode que l'écran dit préférer : un écran 1440p à 144 Hz branché
en HDMI annonce aussi un 3840 x 2160 à 60 Hz (compatibilité consoles) qui n'est pas sa dalle ; il reste en 1440p à 144 Hz.
Pour un écran externe dont la meilleure fréquence dans la définition native s'arrondit à moins de 50 Hz, le réglage automatique
choisit la fréquence la plus haute dans la définition préférée si elle atteint 50 Hz après arrondi, sinon dans la plus grande
définition qui atteint ce seuil. En cas de repli, l'échelle suit la définition retenue, sauf si `perso.lua` fixe l'échelle.
Si `perso.lua` fixe le mode, il n'y a pas de repli.
La recherche, la fiche des raccourcis et le carrousel se dessinent à la taille de l'écran et restent centrés.

Pour forcer une échelle, dans `~/.config/hypr/perso.lua` :

```lua
hl.monitor({ output = "HDMI-A-1", mode = "preferred", position = "auto", scale = 1 })
```

## Casque Bluetooth : le micro en appel

Dans un appel (Discord, Teams…), le casque passe en mode « appel » (profil `headset-head-unit`). Avec `bluez5.enable-msbc = true`
dans la config de WirePlumber, ce mode est en mSBC (16 kHz, bien meilleur que le CVSD à 8 kHz). mSBC ne marche que sur une
connexion Bluetooth fraîche : sur une connexion abîmée le micro reste muet (« corrupted SCO packet » dans le noyau) et
WirePlumber se rabat sur `headset-head-unit-cvsd`, le son réduit.

- **`nc-bt-appel`** (service de ta session, sans boucle active) refait la connexion du casque quand il voit ce repli, ou une
  rafale de « corrupted SCO packet » (si ton compte peut lire le journal du noyau), puis remet le mode appel si une appli utilise
  encore son micro. 2 fois au plus en 2 minutes par casque ; ensuite le son réduit reste (il marche toujours) et une notification
  le dit. Il ne fait rien sans adaptateur Bluetooth, sans `bluez5.enable-msbc = true` (dans `~/.config/wireplumber/wireplumber.conf.d/`),
  ni si tu le coupes : nc-reglages → Son et luminosité → « Réparer le micro du casque Bluetooth ».
- **nc-reglages** → « Casque Bluetooth : passer en mode appel tout seul » : non = la musique garde sa qualité et les applis
  prennent le micro du PC.
- **`nc-diag`** signale « micro du casque en mode appel : son réduit » avec deux réparations (refaire la connexion, ou passer en
  qualité musique si aucune appli n'utilise le micro du casque).
- Adaptateur MediaTek : l'économie d'énergie du pilote `btusb` coupe souvent le son des appels. `nc-diag` le conseille, sans
  jamais l'appliquer : `echo 'options btusb enable_autosuspend=n' | sudo tee /etc/modprobe.d/nc-btusb.conf`, puis redémarrer.
- Sur certaines puces, mSBC reste muet même sur une connexion fraîche : mets `bluez5.enable-msbc = false` (le service s'arrête
  alors tout seul).

## Énergie

Trois profils, à choisir dans la barre (icône d'énergie) ou avec **Super + Alt + P** :

- **Performance** : fréquence maximale de l'écran interne, effets complets, processeur à fond ;
- **Équilibré** (par défaut) ;
- **Économie** : écran interne à 60 Hz, sans flou ni animations, luminosité limitée, clavier éteint, Bluetooth coupé s'il est inutilisé ;
  l'île coupe aussi ses animations et l'analyse du son de l'onde musicale (cava), et ne charge plus d'images décoratives
  (pochettes, images des notifications, fond flouté de la vue des fenêtres, icônes des logiciels à installer). Chaque
  coupure se règle dans nc-reglages → Énergie (« Couper les effets », « Pas d'images décoratives en Économie »).

Les profils viennent du service de ta distribution : TLP sur un portable sous Arch (réglages communs à tous les portables, limite
de charge à environ 80 % proposée si la batterie la gère), `tuned-ppd` sur Fedora, `power-profiles-daemon` ailleurs. Un service
déjà en place est gardé. Fréquences par profil : `~/.config/nc-profile.conf` (voir `nc-profile-sync`).

Sur un **portable**, les profils viennent de TLP et tlp-pd avec les réglages du dépôt (`system/tlp.d/10-nc.conf` : processeur,
turbo, carte PCIe, mode de la plateforme) : les mêmes sur Arch, Fedora 44+, Debian 13 et openSUSE Tumbleweed. Ailleurs, et
sur un PC fixe, le service de la distribution est utilisé. La limite de charge à 80 % est proposée si la batterie la gère
(Lenovo, ASUS, Dell, ThinkPad… ; pas encore les Acer sous Linux).

### Profils d'énergie poussés (`nc-energie`)

Des profils plus poussés que Économie / Équilibré / Performance, faits pour **ton** PC : `nc-energie fiche` en dresse la fiche
anonyme (marque du processeur, cœurs, pilote, EPP, boost, cartes graphiques et mode MUX, santé de la batterie, écran, service
de profils, **capacités détectées** ; jamais de numéro de série, de nom, d'adresse MAC ni de nom de machine). Puis
`nc-energie proposer` en tire 2 ou 3 profils (« Cours / bureautique », « Jeu », « Film sur batterie »…), par l'IA (`nc-ia`) ou,
sans IA (`IA_MODE=non`, IA indisponible), par des règles calculées d'après la fiche. L'IA ne produit qu'un JSON
`{nom, description, reglages}` : jamais une commande, un chemin ni du code. Chaque profil passe par une **liste blanche**
(`nc-energie-liste`, un seul endroit, valeurs énumérées) : clé inconnue, valeur hors liste, capacité absente sur ce PC, option de
rendu d'Hyprland, ventilateurs, undervolt, ryzenadj, TDP brut, écriture libre dans `/sys` → le profil entier est refusé, avec la
raison.

- `nc-energie apercu NOM` : ce qui changerait, avant → après, en français simple. `nc-energie appliquer NOM` : après confirmation,
  tout ou rien (si une étape échoue, tout est remis comme avant). `nc-energie revenir` : l'état d'avant
  (`~/.local/state/nc/energie-avant.json`). `nc-energie liste` : les profils gardés (`~/.config/nc/profils-energie.json`).
- Niveau 1, sans root : profil du service d'énergie, luminosité, réglages de `nc-reglages` (`ECO_*`, `EFFETS`, `HALO_BATTERIE`,
  `FOND_ANIME`, `ILE_*`, flou, ombres et animations des fenêtres). L'écran **garde sa fréquence maximale**, sauf un profil marqué
  « film sur batterie » (60 Hz), appliqué seulement après une confirmation qui le dit en clair.
- Niveau 2, matériel : par l'assistant `/usr/local/bin/nc-energie-root` (processeur : EPP, boost, fréquence maximale en paliers
  100 / 80 / 60 % ; profil de la plateforme ; NVIDIA : gestion d'énergie et limite de puissance, seulement carte allumée ; Wi-Fi ;
  veille USB hors clavier et souris ; audio ; rétroéclairage du clavier) et `nc-limite-charge`. L'assistant n'accepte que des
  sous-commandes et des valeurs d'une liste fixe, construit lui-même les chemins de `/sys`, et sa règle sudo est faite de
  commandes exactes. `install.sh` ne le pose qu'avec ton accord (étape sensible : « non » par défaut sans terminal). Rien n'est
  réappliqué tout seul au démarrage. Pas posé, la carte dit « Pas installé » et son bouton « Installer l'assistant… » ouvre une
  fenêtre kitty qui lance seulement `install.sh --seulement energie` (même question, non par défaut, `--oui` ne l'accepte pas).
- Dans l'île : une carte « Profils d'énergie poussés » dans la page Santé (aperçu, Appliquer, Revenir ; le bouton de l'IA est
  caché si `IA_MODE=non`). Détails : `docs/profils-energie.md`.

### PC hybride (carte intégrée + NVIDIA)

- Quelle carte sert ? Réglage « Carte NVIDIA pour les applis » (`nc-reglages` → Énergie). En auto, la NVIDIA sert sur
  secteur en Performance et en Équilibré, et sur batterie seulement en Performance ; sinon tout passe par la carte
  intégrée, qui porte l'écran interne, même si une appli la demande : la NVIDIA peut s'endormir (batterie, chaleur, bruit).
  La session s'ouvre avec la NVIDIA quand cette règle la veut, ou si un écran est branché sur une de ses prises.
  Écran ou projecteur branché après coup sur une de ces prises (souvent le HDMI) : une notification propose de rouvrir
  la session (Hyprland ne peut pas ajouter une carte en cours de route) ou de toujours garder la NVIDIA.
  Réglage dans `~/.config/uwsm/gpu-mode` : `auto` (défaut), `igpu`, `both` ou `off` (détails dans `~/.config/uwsm/env-hyprland`).
- Lancer une appli sur la NVIDIA : `nvidia-run <commande>` (Steam : `nvidia-run %command%`), quand la règle la veut ;
  les applis lancées depuis la barre y vont alors d'elles-mêmes. Pour un essai hors règle : `NC_FORCER_RTX=1 nvidia-run <commande>`.
- La NVIDIA dort (0 W) quand rien ne s'en sert. Si elle reste allumée plus de 30 s en Économie ou sur batterie, une
  notification dit pourquoi (une fois par cause) : `nvidia-persistenced` (le script propose de le couper sur un portable
  hybride), ou une appli ouverte dessus, avec un bouton pour la relancer sur la carte intégrée (rien ne se ferme sans
  ton clic). `nc-rtx-veille` et la section « RTX » de `nc-diag` donnent l'état.
- Pilote : sur Arch, le script installe le pilote officiel s'il manque (`nvidia-open`, nécessaire aux RTX 50). Sur Debian 13,
  les RTX 50 demandent le pilote de NVIDIA (celui de Debian, 550, est trop ancien) : le script donne la marche à suivre.

### Mode graphique : Hybride ou Dédiée

Sur un portable à MUX (Lenovo Legion, ASUS ROG, System76…), l'écran interne peut être branché sur l'une ou l'autre carte :

- **Hybride** : l'écran passe par la carte intégrée ; la NVIDIA dort tant qu'aucune appli ne la demande. Le bon choix sur batterie.
- **Dédiée** : l'écran est branché sur la NVIDIA. Le bureau est plus fluide à la pleine fréquence de l'écran (G-Sync),
  pour environ 10 à 20 W de plus. Le bon choix sur secteur.

Le mode actuel s'affiche dans `nc-reglages` → Énergie (« Mode graphique ») et dans Système, au Centre de contrôle
(« Mode graphique : Hybride »). Pour en changer : ce bouton, ou « Changer de mode graphique… » dans les réglages.
Une carte de l'île demande d'abord confirmation, car le PC redémarre : sur la plupart des Lenovo, il redémarre dans son
BIOS, où tu choisis **GPU Working Mode** → Dédiée (ou Hybride), puis **F10** pour enregistrer. Avec supergfxctl (ASUS),
system76-power ou le module legion_laptop, la bascule est faite pour toi, puis le PC redémarre. Rien n'apparaît sur un
PC à une seule carte graphique, ni sur un PC fixe. En ligne de commande : `nc-gpu-mode info` (mode, manière de basculer
sur ce PC) et `nc-gpu-mode basculer` (avec une question avant le redémarrage).

Sans supergfxctl, system76-power ni legion_laptop, le changement passe par le BIOS : il n'est alors proposé que si le
mode Dédiée est déjà actif, ou si la famille du portable est connue pour avoir un MUX (Legion, LOQ, ROG, TUF, Alienware,
Omen, Predator, Razer, Aorus, MSI gaming). Ainsi, un portable sans ce réglage dans son BIOS ne redémarre pas pour rien.
Ton PC a un MUX mais l'option n'apparaît pas ? Ouvre une issue avec le résultat de
`cat /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_family`.

Les services Google (agenda dans le calendrier de l’île, par la connexion Google de JARVIS) ne s’affichent que si
**nc-settings → Intégration Google** est activé : sans compte Google relié, rien ne change (voir [docs/pages-ile.md](docs/pages-ile.md)).

## Santé Garmin (optionnel)

Un tableau de bord de ta montre Garmin dans l'île : sommeil, fréquence cardiaque, pas, stress. Il passe par un **connecteur non officiel**
(Garmin ne propose pas d'accès public) : il peut cesser de marcher si Garmin change son service. Rien n'est actif par défaut.

- Activation : `./install.sh --garmin`, ou la question « Tableau de bord Santé Garmin ? » à l'installation, puis **nc-reglages → Santé Garmin**.
- Raccourci : **Super + Alt + S**. Le résumé du matin et JARVIS (`/nc garmin`) n'y touchent que si tu les autorises dans ce même panneau.
- Les données restent sur ton PC : aucune n'est envoyée à une IA, à Telegram ou à Discord sans ton accord.
- Limites et détails : [docs/garmin.md](docs/garmin.md).

## Personnaliser sans perdre tes réglages

[JARVIS](docs/jarvis.md) relie le chat de l’île à une petite fenêtre de chat vierge (**Super + Maj + A**, épinglable
sur tous les bureaux avec Super + Ctrl + P) et à un cockpit extensible en plein écran (**Super + Ctrl + A**,
ou application JARVIS). Il gère les modules, le modèle et la session, la mémoire, les rappels mobiles,
Telegram/Discord et les services. Dans l’île, le micro dicte dans le champ de saisie (`nc-dictee`, transcription
par le serveur), sans envoi automatique. Rappels récurrents (`/rappel telegram tous les jours 08:30 …`, `/rappels`,
`/supprimer`), alertes Telegram de la machine (batterie faible, service en échec, fin de mise à jour : réglage
« Alertes Telegram ») et réglages du PC depuis le bot (`/nc`, déploiement local seulement) sont décrits dans
[docs/jarvis.md](docs/jarvis.md). **nc-settings → Agents IA** propose la connexion et les déploiements facultatifs
sur ce PC ou sur un serveur SSH. Le client n’exécute pas lui-même de modèle ; le backend JARVIS-BIS reste séparé.
Le même client est fourni sur Arch, Fedora/Nobara, Debian/Ubuntu et openSUSE. Sans Quickshell, les commandes
et le [chat terminal](docs/assistant-distant.md) restent accessibles. Aucun backend n’est installé ni démarré par `nc-maj`.
Pour déployer JARVIS pas à pas sous Debian 13 (sans rien connaître au terminal), suis le [guide pas à pas](docs/jarvis-pas-a-pas.md).

Depuis un autre réseau que celui du serveur, une URL `192.168.x.x` ou `*.local` ne suffit pas : expose le gateway
avec un tunnel HTTPS côté serveur (Cloudflare Tunnel, Tailscale ou Render), puis configure cette URL publique.
La connexion se règle dans une fenêtre (**Connexion JARVIS** : « Configurer la connexion » du cockpit, la fenêtre des
réglages, ou `nc-assistant configurer`), avec un bouton « Tester la connexion ». `nc-assistant verifier` (ou
**nc-reglages → Agents IA → Tester l'assistant distant**) diagnostique réseau, clé, certificat TLS et état du runner.

**Glisser un onglet entre fenêtres (Chrome, Brave, Chromium, Vivaldi, Edge, Opera)** : Hyprland n'a pas encore le protocole
`xdg_toplevel_drag_v1` dont ces navigateurs ont besoin en Wayland natif. Le réglage « Glisser les onglets entre fenêtres »
(nc-reglages → Fenêtres, **désactivé par défaut**) les lance par XWayland (`nc-chromium`) avec des copies de leurs lanceurs
(`nc-navigateurs`, marquées `X-NC-Chromium=true` ; les tiens ne sont jamais touchés). Inconvénients : une seule échelle pour tous les
écrans, plus de gestes du pavé tactile. Ferme tout le navigateur et relance-le après un changement.

**Firefox** (étape facultative de `install.sh`, réglage « Firefox au style de l’île » dans nc-reglages → Apparence,
ou `nc-firefox installer`) : les préférences du dépôt vont dans ton
profil (`user.js` : barres compactes, sélecteur de fichiers du bureau, vidéo décodée par la carte graphique, session
rouverte, sans contenu sponsorisé ni télémétrie) avec le style de l’île (`chrome/userChrome.css` : onglets et barre
d’adresse en pastilles, aux couleurs du fond d’écran quand le thème de Firefox est du même côté, sombre ou clair).
Relance Firefox ensuite ; `nc-firefox desinstaller` remet tout comme avant. Pour que le thème de Firefox suive le fond
d’écran **en direct**, le réglage « Firefox aux couleurs du fond d’écran » (nc-reglages → Apparence) pose une petite
extension non signée (Developer Edition, Nightly ou ESR) reliée à `nc-firefox` par la messagerie native (son manifeste va dans
`~/.mozilla/native-messaging-hosts`, où Firefox le cherche même avec des profils dans `~/.config/mozilla` ; `nc-firefox etat`
dit « hôte natif introuvable » s'il manque) ; un thème choisi dans Firefox reste prioritaire. Les fichiers : `home/.local/share/nc/firefox/`.

Ces fichiers sont à toi : `install.sh` ne les remplace jamais.

| Fichier | Pour |
|---|---|
| `~/.config/nc/reglages.conf`, `~/.config/nc/raccourcis.conf` | tes réglages (`nc-reglages`, ou la fenêtre avec recherche : **Super + Alt + ,**, `nc-reglages fenetre`, appli « Réglages du bureau ») et tes raccourcis (`nc-raccourci`, ou la section Raccourcis de cette fenêtre : Entrée puis la nouvelle combinaison) |
| `~/.config/nc/liens-web.conf` | tes raccourcis web de la recherche de l'île (`nc-reglages liens-web`) |
| `~/.config/nc/snippets.conf` | tes snippets de la recherche de l'île (`nc-reglages snippets`), en clair, 0600 |
| `~/.config/hypr/perso.lua` | règles de fenêtres, écrans, tout réglage Hyprland en plus (format Lua de Hyprland) |
| `~/.zshrc.perso` | tes alias et variables du terminal |
| `~/.config/kitty/perso.conf` | tes réglages de kitty |
| `~/.config/nc/assistant.conf` | URL et clé de ton assistant distant (0600, jamais exporté) |

## Mettre à jour ton bureau

```bash
nc-aide       # à quoi sert chaque commande (nc-aide NOM : le détail)
nc-sauvegarde # tes réglages dans un fichier (restaurer FICHIER pour les remettre, sans le code ni les réglages de sécurité, sauf --avec-code si c'est ta propre sauvegarde ; --fonds : avec tes fonds)
nc-claude     # les IA dans l'île (étapes, fin, demandes, lui écrire) : Claude Code, opencode, Codex, Gemini CLI, Cursor, Copilot, Qwen, Kiro, Amp, Antigravity ; installer IA / retirer IA / diag
nc-diag       # vérifie toute l'installation ; nc-diag rapport : le bilan copié, à envoyer pour avoir de l'aide
nc-maj        # récupère la dernière version depuis GitHub, puis ne refait que ce qui a changé ; dans une session
              # graphique, dans la fenêtre de l'installeur, qui demande d'abord ce que tu acceptes (cases à cocher :
              # éléments en plus, étapes système) ; les autres questions, s'il y en a, viennent pendant la mise à jour.
              # Le plugin Hyprland des gestes du thème (nc-gestes, compilé sur ce PC) y est proposé une fois ; ensuite :
              # nc-reglages, Animations (PLUGIN_GESTES=non : ni compilé ni chargé, animations natives d'Hyprland)
nc-maj --terminal # la même mise à jour ici, dans le terminal (sans fenêtre aussi : --no-system, --files-only,
              # ou lancé par un script, un service ou un agent)
nc-maj --apercu   # affiche les nouveautés, les personnalisations conservées et les conflits sans rien installer
nc-maj revenir    # revient avant la dernière mise à jour du bureau utilisateur, sans réinitialiser Git ni le système
nc-reglages   # tes réglages, dans la fenêtre (aux flèches par SSH, sans île, ou nc-reglages terminal) : île et
              # Spotlight, apparence, animations, lumière nocturne, barre et dock, fenêtres, fonds d'écran, énergie,
              # son et luminosité, clavier et souris, veille et couvercle, terminal, captures, raccourcis — gardés à
              # chaque mise à jour
nc-anim liste # les animations du bouton d'arrêt (nc-anim NOM pour en voir une) ;
              # nc-anim nouvelle NOM crée la tienne dans ~/.config/nc/animations
```

Tes fichiers personnels (`perso.lua`, `~/.zshrc.perso`, `perso.conf`), tes fonds d'écran, ta photo de profil et tes couleurs
ne sont jamais remplacés.

`nc-maj` intègre les commits personnels compatibles sans les réécrire ; un conflit Git interrompt la mise à jour avant
la copie. Si tu as retouché un fichier fourni directement dans ton dossier personnel, la mise à jour garde les
modifications compatibles. Quand les deux versions ne se fusionnent pas, la tienne reste en place, la nouvelle est rangée
dans `~/.local/state/noctalia-config/a-fusionner/` et le reste est mis à jour ; un fichier que tu as supprimé reste supprimé
(une très ancienne installation, qui n'a pas noté sa version, peut le remettre une fois).
Les fichiers chargés ensemble (l'île, les modules `.lua` d'Hyprland, les plugins) arrêtent encore la mise à jour avant la
copie : `nc-maj` affiche alors la commande qui garde ta version à part et débloque. Privilégie `perso.lua` pour tes règles
Hyprland et tes écrans, et `nc-raccourci` pour tes raccourcis : ces fichiers ne sont pas à refusionner à chaque mise à jour.

Si une ancienne version de `nc-maj` refuse tes commits et ne connaît pas `--apercu`, tu peux lancer
le nouvel outil publié sur `main` sans déplacer ta branche :

```bash
depot=$(cat ~/.config/nc/depot)
git -C "$depot" fetch origin main &&
  bash <(git -C "$depot" show origin/main:home/.local/bin/nc-maj) --apercu
```

Si le plan te convient, relance la commande sans `--apercu` et avec `--terminal` pour l’appliquer.

Après une interruption, `nc-maj revenir` restaure la sauvegarde liée à cette mise à jour. Il ne revient pas sur les
paquets ni les réglages système, et ne remplace pas une retouche ultérieure sans la signaler.

Pour retrouver ton bureau d'avant noctalia-config, lance `./install.sh --restore --origine` depuis le dépôt. Ce que
l'installation et les mises à jour ont ajouté est mis de côté dans la première sauvegarde, jamais supprimé.

**Sessions** (`nc-session`, **Super + Maj + W** ou `session ` dans le Spotlight) : enregistre la disposition du moment
— applis ouvertes, leur bureau, leur place si elles sont libres, le dossier et le programme des terminaux (Neovim…) —
sous un nom (« Dev », « Cours »…), et rouvre-la d'un coup : les applis déjà ouvertes vont sur leur bureau, les autres sont
lancées puis placées. Une session peut se rouvrir à chaque ouverture de session (nc-reglages → Fenêtres).

**Dock** : pour épingler une appli, clic droit sur elle dans le Spotlight (ou **Alt + P** sur la ligne choisie), ou
clic droit sur son icône dans le dock → Épingler ; le même geste la retire. La liste est aussi dans nc-reglages →
Barre et dock (monter, descendre, retirer, ajouter une appli) et en commande : `nc-dock liste`,
`nc-dock epingler firefox`, `nc-dock retirer firefox`, `nc-dock monter firefox`. Elle est gardée avec les réglages de
Noctalia (`~/.local/state/noctalia/settings.toml`), que les mises à jour ne touchent pas.

**Mises à jour du système** (île, page Notifications → « Mettre à jour », ou `nc-paquets mettre-a-jour`) : sur un disque
en **Btrfs**, un instantané du système est pris juste avant (snapper ou Timeshift s'ils sont là, sinon
`/.snapshots/nc-avant-maj-…`, les 3 derniers gardés) pour revenir en arrière si une mise à jour casse quelque chose ;
avec **grub-btrfs**, on démarre dessus depuis le menu GRUB. Réglage « Instantané avant chaque mise à jour ». Avec l'IA, chaque mise à jour (config ou système) laisse un rapport en clair dans les réglages → Mises à jour,
annoncé par une notification.

## Mettre à jour le dépôt depuis ta machine

```bash
cd ~/noctalia-config
./export.sh        # recopie la config actuelle ; ce qui est propre au PC devient un repère (@HOME@, @MONITOR@…)
git add -A && git commit -m "Mise à jour" && git push
```

L'export refuse de remplacer `home/` s'il contient des modifications locales, y compris de nouveaux fichiers.
Utilise `./export.sh --preview` pour comparer la configuration installée au dépôt sans remplacer ton travail.
Les fichiers sont préparés et contrôlés avant le remplacement.

L'export ne supprime rien du dépôt. Un fichier qui n'est pas sur ton PC (un composant pas encore installé, une page
ou un fond d'écran que tu as retiré de `~`) reste dans `home/`. Pour l'enlever du dépôt, fais-le toi-même :
`git rm home/<chemin>`, puis commit. Un dossier qui est un lien (par exemple `~/.config/nvim` vers un autre dossier)
est exporté avec son contenu, jamais le lien lui-même. L'export s'arrête, en disant pourquoi, si ce lien mène à
ton dossier personnel ou au-dessus, si un lien à l'intérieur mène hors de son dossier, ou si un repère (`@KB_LAYOUT@`,
`@MONITOR@`…) allait être remplacé par une valeur de ce PC. Un fichier de `~` qui est une ancienne version du
dépôt (installation en retard) n'est pas publié : l'export le dit et garde celui du dépôt (lance `nc-maj` ; pour un
retour en arrière voulu, `NC_EXPORT_MALGRE_TOUT=1`).
Pour `~/.zshrc`, l'export garde toujours la version du dépôt et te montre les lignes en plus (celles qu'ajoute un
installateur, par exemple) sans toucher à ton fichier : mets tes ajouts dans `~/.zshrc.perso`, qu'il charge à la fin.

Les corrections de la vue des fenêtres, de Coucou et des contrôles Quickshell sont détaillées dans la
[note de validation](docs/corrections-2026-10-19.md), avec les essais graphiques restant à effectuer sur Debian,
Fedora/Nobara et les configurations à plusieurs écrans.

## Contenu

- `home/` : la config (Hyprland en Lua dans `.config/hypr/`, Noctalia v5, plugins, kitty, zsh, Neovim, Firefox, Qt/KDE, scripts `nc-*`) ;
- `system/` : profils d'énergie TLP, assistants root facultatifs (`nc-limite-charge`, `nc-energie-root`), thème GRUB « nc », écran de connexion SDDM (étapes optionnelles) ;
- `install.sh`, `export.sh`, `RACCOURCIS.md`.

Les plugins `nc/launcher`, `nc/carousel` et `nc/keys` (recherche, fonds d'écran, raccourcis) sont écrits pour ce dépôt.
L'écran de connexion s'appuie sur le thème libre [sddm-astronaut-theme](https://github.com/Keyitdev/sddm-astronaut-theme).
Les fonds d'écran appartiennent à leurs auteurs.

## Licence

noctalia-config est sous licence **MIT** (fichier [`LICENSE`](LICENSE)) : tu peux l'utiliser, le modifier et le
partager, en gardant la mention de licence.

Ces éléments ne sont pas couverts par la licence MIT, ils gardent la leur :

| Élément | Origine | Licence |
|---|---|---|
| `home/.local/bin/unimatrix` | [unimatrix](https://github.com/will8211/unimatrix) | GPLv3 ou plus récente (en-tête d'origine gardé) |
| `home/.config/nvim/` (base) | modèle de démarrage de [LazyVim](https://github.com/LazyVim/starter) | Apache 2.0 (`home/.config/nvim/LICENSE`) |
| `home/.p10k.zsh` | assistant de [powerlevel10k](https://github.com/romkatv/powerlevel10k) | MIT (powerlevel10k) |
| `home/.local/share/nc/logos/*.svg` | [Simple Icons](https://simpleicons.org) | CC0 ; les logos restent des marques de leurs propriétaires |
| `home/.config/noctalia/arch-logo.png` | logo d'Arch Linux | marque de son propriétaire |
| `home/.config/quickshell/nc-ile/assets/*-animation.png` | emblèmes fournis pour l'assistant JARVIS | hors licence MIT, droits de leurs auteurs |
| `home/Pictures/Wallpapers/` | fonds d'écran : auteur et source de chacun dans [CREDITS.tsv](home/Pictures/Wallpapers/CREDITS.tsv) | domaine public, CC0, ou générés par noctalia-config |
