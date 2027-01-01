#!/usr/bin/env bash
# install.sh : installe le bureau noctalia-config (Hyprland + Noctalia v5) sur ton PC.
#
#   ./install.sh               installation complète, avec une question avant chaque étape système
#   ./install.sh --no-system   seulement ta session (paquets, fichiers, terminal, services utilisateur), rien d'autre en root
#   ./install.sh --files-only  seulement la copie des fichiers (aucun paquet, service ni sudo)
#   ./install.sh --restore     remet les fichiers tels qu'avant la dernière installation
#   ./install.sh --restore --origine   remet ton bureau d'avant la toute première installation, même après des mises à jour
#   ./install.sh --seulement killswitch | energie   seulement l'assistant root du kill switch VPN, ou celui des profils d'énergie
#                              (une question, non par défaut, rien d'autre ; --oui ne l'accepte pas) : le bouton « Installer l'assistant »
#                              (avant de le poser : le clone doit être sûr, à toi, sans écriture pour d'autres, et system/ non modifié ;
#                              sinon refus, ou question à part non par défaut)
#   ./install.sh --oui         sans terminal, répond aussi oui au démarrage, à la connexion et aux pilotes (sinon : non)
#   ./install.sh --garmin      active le tableau de bord Santé Garmin (connecteur non officiel), sans poser la question
#   ./install.sh --graphique  ouvre l'installeur graphique (GTK4) s'il est possible, sinon continue dans le terminal
#   ./install.sh --en | --fr   force la langue : anglais ou français (sinon le réglage LANGUE, puis celle du système)
#
# Distributions : Arch (et dérivées), Fedora, Debian/Ubuntu, openSUSE : Hyprland et Noctalia v5 sont installés
# s'ils manquent. Autres distributions : installe Hyprland (0.55 ou plus) et Noctalia v5 toi-même
# (docs.noctalia.dev), puis relance.
# Tout fichier remplacé est d'abord sauvegardé dans ~/.local/state/noctalia-config/backup-<date>/.
# Le script ne lance jamais de mise à jour système et ne touche au démarrage (Plymouth, GRUB, initramfs)
# que si tu réponds oui à la question correspondante.
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
# Langue des messages : --en / --fr, sinon NC_LANGUE=en|fr, le réglage LANGUE, puis la langue du système (nc-langue)
for a in "$@"; do case "$a" in --en) NC_LANGUE=en ;; --fr) NC_LANGUE=fr ;; esac; done
if ! . "$REPO/home/.local/bin/nc-langue" 2>/dev/null; then
  NC_LANGUE=fr; NOMS_ANGLAIS=""; t() { printf '%s' "$1"; }
fi
STATE="$HOME/.local/state/noctalia-config"
OLD_STATE="$HOME/.local/state/legion-dotfiles"   # sauvegardes des versions « legion » de ce dépôt
BK="$STATE/backup-$(date +%Y%m%d-%H%M%S)-$$"
MODE=full
SEULEMENT=""   # --seulement killswitch | energie : une seule étape root facultative, rien d'autre
GARMIN=0   # --garmin : tableau de bord Santé Garmin (connecteur non officiel), sans poser la question
OUI=0   # --oui : sans terminal, accepte aussi les étapes sensibles (démarrage, connexion, pilotes)
HYPR_MIN=0.55.0
NOCT_DOCS=https://docs.noctalia.dev/noctalia/getting-started/installation/

# ── Mode UI (NC_UI=1) : l'application graphique lit un JSON par ligne sur le fd 3 (NC_UI_SORTIE) et répond par des
# lignes « <id> <réponse> » sur NC_UI_ENTREE. Sans NC_UI=1, rien de tout cela n'existe ; stdout ne change jamais.
[ "${NC_UI:-0}" = 1 ] || NC_UI=0
NC_UI_N=0; NC_UI_ID=0; NC_UI_FINI=0; NC_UI_IN=0; NC_UI_BIN=""; NC_J=""; NC_R=""
nc_json_echappe() { # nc_json_echappe "texte" -> $NC_J : texte sûr dans une chaîne JSON (codes ANSI retirés, contrôles en \uXXXX)
  local s="$1" c n i
  while [[ "$s" =~ $'\033'\[[0-9\;]*[A-Za-z] ]]; do s="${s/"${BASH_REMATCH[0]}"/}"; done
  NC_J=""
  if [[ "$s" =~ ^[^[:cntrl:]\\\"]*$ ]]; then NC_J="$s"; return 0; fi
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      '\') NC_J+='\\' ;;
      '"') NC_J+='\"' ;;
      *) printf -v n '%d' "'$c"
         if [ "$n" -lt 32 ] || [ "$n" -eq 127 ]; then printf -v c '\\u%04x' "$n"; fi
         NC_J+="$c" ;;
    esac
  done
}
nc_ui_ev() { [ "${NC_UI:-0}" = 1 ] || return 0; { printf '%s\n' "$1" >&3; } 2>/dev/null || true; }
nc_ui_txt() { nc_json_echappe "$2"; nc_ui_ev "{\"type\":\"$1\",\"texte\":\"$NC_J\"}"; }
nc_ui_fin() { # une seule fois, quel que soit le piège qui l'appelle
  [ "${NC_UI:-0}" = 1 ] && [ "$NC_UI_FINI" = 0 ] || return 0
  NC_UI_FINI=1; nc_ui_ev "{\"type\":\"fin\",\"code\":$1}"
  [ -z "$NC_UI_BIN" ] || rm -rf -- "$NC_UI_BIN"
  return 0
}
nc_ui_lis() { # lit UNE ligne ; NC_R = la réponse si elle est « <id> <réponse> » avec le bon id, sinon vide (= non / défaut)
  local l=""
  NC_R=""
  [ "$NC_UI_IN" = 1 ] || return 0
  IFS= read -r -t "${NC_UI_ATTENTE:-3600}" -u 4 l || return 0
  l="${l%$'\r'}"
  [[ "$l" =~ ^([0-9]+)\ (.*)$ ]] || return 0
  if [ "${BASH_REMATCH[1]}" = "$NC_UI_ID" ]; then NC_R="${BASH_REMATCH[2]}"; fi
  return 0
}
if [ "${NC_UI:-0}" = 1 ]; then
  # Sortie impossible à ouvrir : on continue comme en terminal (jamais de sortie du script pour cela)
  if [ -n "${NC_UI_SORTIE:-}" ] && { exec 3>>"$NC_UI_SORTIE"; } 2>/dev/null; then
    # Aucune invite ne doit attendre sur le terminal de contrôle (le pty de l'application, où personne ne répond)
    export DEBIAN_FRONTEND=noninteractive GIT_TERMINAL_PROMPT=0
    # Entrée : jamais bloquante (O_RDWR) et seulement si c'est une FIFO
    if [ -p "${NC_UI_ENTREE:-}" ] && { exec 4<>"$NC_UI_ENTREE"; } 2>/dev/null; then NC_UI_IN=1; fi
    # sudo sans terminal : SUDO_ASKPASS + une enveloppe « sudo -A » en tête du PATH (couvre aussi les sous-scripts)
    NC_VRAI_SUDO="$(command -v sudo 2>/dev/null || true)"
    if [ -n "$NC_VRAI_SUDO" ]; then
      NC_UI_BIN="$(TMPDIR=/tmp mktemp -d 2>/dev/null || true)"
      if [ -n "$NC_UI_BIN" ]; then
        printf '#!/bin/sh\nexec "%s" -A "$@"\n' "$NC_VRAI_SUDO" >"$NC_UI_BIN/sudo"
        chmod 700 "$NC_UI_BIN/sudo"
        export PATH="$NC_UI_BIN:$PATH" SUDO_ASKPASS="$REPO/installeur/nc-askpass"
      fi
    fi
    # Pièges précoces : le « fin » part même si le script meurt avant ses pièges habituels
    trap 'nc_ui_fin 130; exit 130' INT
    trap 'nc_ui_fin 143; exit 143' TERM
    trap 'nc_ui_fin "$?"' EXIT
  else NC_UI=0; fi
fi

say()  { nc_ui_n_etape "$*"; printf '\n\033[1;35m==\033[0m \033[1m%s\033[0m\n' "$*"; }
info() { nc_ui_txt info "$*"; printf '   %s\n' "$*"; }
ok()   { nc_ui_txt ok "$*"; printf '   \033[32m✓\033[0m %s\n' "$*"; }
warn() { nc_ui_txt avert "$*"; printf '   \033[33m! %s\033[0m\n' "$*"; }
die()  { nc_ui_txt erreur "$(t 'Erreur : ' 'Error: ')$*"; printf '\033[31m%s%s\033[0m\n' "$(t 'Erreur : ' 'Error: ')" "$*" >&2; DIT=1; exit 1; }
nc_ui_n_etape() { [ "${NC_UI:-0}" = 1 ] || return 0; NC_UI_N=$((NC_UI_N + 1)); nc_json_echappe "$1"; nc_ui_ev "{\"type\":\"etape\",\"n\":$NC_UI_N,\"titre\":\"$NC_J\"}"; }
# Pas de terminal utilisable (CI, ssh sans tty, tâche de fond) : le même test pour ask(), choisir() et les options de
# pacman. Les réponses viennent alors des valeurs par défaut.
sans_tty() { [ "${NC_UI:-0}" = 1 ] || ! { true </dev/tty; } 2>/dev/null; }
# sudo peut-il demander le mot de passe ? Par un terminal, ou par la fenêtre du mode graphique (SUDO_ASKPASS, posé plus haut)
sudo_peut_demander() { [ -n "${SUDO_ASKPASS:-}" ] || { true </dev/tty; } 2>/dev/null; }
# Ni terminal ni fenêtre pour demander le mot de passe : un sudo qui « demande » échoue ET compte comme un mot de passe
# faux (pam_faillock : au 3e, le compte est verrouillé 10 minutes, même avec le bon mot de passe ; vu après un nc-maj lancé
# sans terminal). On force alors -n pour TOUS les appels de ce script et de ses sous-scripts bash : échec net, rien de compté
if ! sudo_peut_demander; then sudo() { command sudo -n "$@"; }; export -f sudo; fi
ask() { # ask "question" [o|n] [sensible] -> vrai si oui (o, oui, y, yes ; en anglais, [Y/n] au lieu de [O/n])
  # « sensible » : démarrage, connexion, pilotes. Sans terminal, la réponse par défaut y est NON, sauf avec --oui.
  # Le quatrième argument « refuser-fin-saisie » demande une vraie validation au terminal, même pour le défaut.
  local d="${2:-n}" r hint sens=false
  # Fenêtre de mise à jour : réponse cochée ou décochée d'avance (NC_REPONSES="id=o id=n …", d'après --lister-choix)
  # pour une question marquée « NC_QID=id ask … ». Seulement en mode fenêtre ; toute autre question est posée
  # Jamais pour --seulement (l'étape demandée exprès pose toujours sa question) ni --restore
  if [ "${NC_UI:-0}" = 1 ] && [[ "${NC_QID:-}" =~ ^[a-z0-9-]+$ ]] && [ "${MODE:-}" != seulement ] && [ "${MODE:-}" != restore ]; then
    case " ${NC_REPONSES:-} " in
      *" $NC_QID=n "*) info "$1 -> $(t "non (décoché avant la mise à jour)" "no (unticked before the update)")"; return 1 ;;
      *" $NC_QID=o "*) info "$1 -> $(t "oui (coché avant la mise à jour)" "yes (ticked before the update)")"; return 0 ;;
    esac
  fi
  if [ "${NC_UI:-0}" = 1 ]; then # interface graphique : question sur le fd 3, réponse « <id> o » ; tout le reste vaut non
    [ "${3:-}" = sensible ] && sens=true
    NC_UI_ID=$((NC_UI_ID + 1)); nc_json_echappe "$1"
    nc_ui_ev "{\"type\":\"question\",\"id\":$NC_UI_ID,\"question\":\"$NC_J\",\"defaut\":\"$d\",\"sensible\":$sens}"
    nc_ui_lis
    [ "$NC_R" = o ] && return 0
    return 1
  fi
  hint="$(t "[o/N]" "[y/N]")"
  [ "$d" = o ] && hint="$(t "[O/n]" "[Y/n]")"
  r=""
  if ! sans_tty; then
    if ! read -r -p "   $1 $hint " r </dev/tty; then
      [ "${4:-}" != refuser-fin-saisie ] || return 1
      r=""
    fi
  else
    [ "${3:-}" = sensible ] && [ "$OUI" != 1 ] && d=n
    info "$1 -> $(t "réponse par défaut ($d)" "default answer ($([ "$d" = o ] && echo y || echo n))")$([ "${3:-}" = sensible ] && [ "$d" = n ] && t " : étape sensible sans terminal (--oui pour l'accepter)" " : sensitive step without a terminal (--oui to accept it)")"
  fi
  r="${r:-$d}"
  [[ "$r" =~ ^[oOyY] ]]
}
# Pose une règle sudoers vérifiée : copie « .tmp » en root, visudo À CETTE PLACE, puis mise en service ; le fichier « .tmp » est retiré
# en cas d'échec. pose_regle <règle à poser> <règle finale> [<outil source> <outil cible>] ; échec : NC_CAUSE dit la vraie cause.
pose_regle() {
  local src="$1" fin="$2"
  if ! sudo -n true 2>/dev/null && { ! sudo_peut_demander || ! sudo -v; }; then
    NC_CAUSE="$(t "sudo n'a pas pu vérifier ton mot de passe (pas de terminal, ou mot de passe refusé) : relance nc-maj dans un terminal." "sudo couldn't check your password (no terminal, or password rejected): run nc-maj again in a terminal.")"; return 1
  fi
  if { [ -z "${3:-}" ] || sudo install -Dm0755 -o root -g root "$3" "$4"; } && sudo install -m0440 -o root -g root "$src" "$fin.tmp"; then
    if ! sudo visudo -cf "$fin.tmp" >/dev/null; then
      sudo rm -f "$fin.tmp"; NC_CAUSE="$(t "visudo a refusé la règle sudo." "visudo rejected the sudo rule.")"; return 1
    fi
    sudo mv -f "$fin.tmp" "$fin" && return 0
  fi
  sudo rm -f "$fin.tmp"; NC_CAUSE="$(t "la copie d'un fichier a échoué." "copying a file failed.")"; return 1
}
# Code de sortie d'un « non » qui arrête tout (« On y va ? », la restauration) : annulé par toi, rien n'est fait ;
# distinct de 0, pour que nc-maj ne le prenne pas pour une installation réussie (ni rapport ni bilan)
ANNULE=10
have() { command -v "$1" >/dev/null 2>&1; }
# Un assistant root ne se pose que si /usr, /usr/local et /usr/local/bin (ceux qui existent) sont à root, sans écriture pour le
# groupe ni pour les autres : sinon quelqu'un d'autre pourrait remplacer l'assistant que sudo lance sans mot de passe.
dossiers_root_surs() {
  local d u m
  for d in /usr /usr/local /usr/local/bin; do
    [ -d "$d" ] || continue
    u="$(stat -L -c %u "$d" 2>/dev/null)"; m="$(stat -L -c %a "$d" 2>/dev/null)"
    case "$m" in ''|*[!0-7]*) u="" ;; esac
    if [ "$u" != 0 ] || [ $((8#${m:-777} & 8#022)) != 0 ]; then
      warn "$(t "Assistant root non posé : $d n'appartient pas à root ou est modifiable par d'autres (droits $m). Corrige-le puis relance install.sh." "Root helper not installed: $d isn't owned by root or is writable by others (mode $m). Fix it and run install.sh again.")"
      return 1
    fi
  done
  return 0
}
# Garde du clone avant de poser un assistant root (appelée par etape_energie_root ET etape_killswitch_root, donc par
# l'installation complète comme par --seulement). On ne veut pas poser en root, sans le savoir, un assistant modifié localement.
# 1) $REPO : chemin absolu, vrai dossier (pas un lien) à l'utilisateur qui lance install.sh, sans écriture pour le groupe ni pour
#    les autres, avec install.sh et .git ; 2) system/ identique au dernier commit, sans fichier non suivi, sinon avertissement et
#    question à part (non par défaut, --oui ne l'accepte pas) ; 3) le chemin et le commit sont affichés avant la question.
# Retour 0 : on peut poser ; 1 : refusé (le reste de l'installation continue).
# La ligne sudoers d'un assistant root est imprimée par l'assistant lui-même (« sudoers UTILISATEUR ») : un assistant modifié
# pourrait donc fournir une règle trop large (« ALL ALL=(ALL) NOPASSWD: ALL » passe visudo, qui ne vérifie que la syntaxe).
# Elle n'est acceptée que de cette forme exacte : « UTILISATEUR ALL=(root) NOPASSWD: » puis seulement des commandes
# « /usr/local/bin/OUTIL arguments simples » séparées par « , », sur une seule ligne ; le seul joker permis est « activer * »
# du kill switch (ses arguments sont validés par l'assistant).
ligne_sudoers_sure() { # ligne_sudoers_sure UTILISATEUR OUTIL LIGNE
  local u="$1" outil="$2" ligne="$3" reste el
  case "$ligne" in *$'\n'*|*$'\r'*) return 1 ;; esac
  case "$ligne" in "$u ALL=(root) NOPASSWD: "*) ;; *) return 1 ;; esac
  reste="${ligne#"$u ALL=(root) NOPASSWD: "}"
  [ -n "$reste" ] || return 1
  while :; do
    el="${reste%%, *}"
    if [ "$outil" = nc-vpn-root ] && [ "$el" = "/usr/local/bin/nc-vpn-root activer *" ]; then
      :
    elif ! [[ "$el" =~ ^/usr/local/bin/${outil}(\ [A-Za-z0-9_.-]+)+$ ]]; then
      return 1
    fi
    [ "$el" = "$reste" ] && break
    reste="${reste#*, }"
  done
  return 0
}

garde_clone_assistant() {
  local u m liste
  case "$REPO" in /*) ;; *) warn "$(t "Assistant root non posé : le chemin du clone n'est pas absolu ($REPO)." "Root helper not installed: the clone path isn't absolute ($REPO).")"; return 1 ;; esac
  if [ -L "$REPO" ] || [ ! -d "$REPO" ]; then
    warn "$(t "Assistant root non posé : $REPO n'est pas un vrai dossier (lien ou absent)." "Root helper not installed: $REPO isn't a real directory (a link, or missing).")"; return 1
  fi
  u="$(stat -c %u "$REPO" 2>/dev/null)"; m="$(stat -c %a "$REPO" 2>/dev/null)"
  case "$m" in ''|*[!0-7]*) m="" ;; esac
  if [ -z "$u" ] || [ "$u" != "$(id -u)" ]; then
    warn "$(t "Assistant root non posé : le clone $REPO n'appartient pas à l'utilisateur qui lance install.sh." "Root helper not installed: the clone $REPO isn't owned by the user running install.sh.")"; return 1
  fi
  if [ -z "$m" ] || [ $((8#$m & 8#022)) != 0 ]; then
    warn "$(t "Assistant root non posé : le clone $REPO est modifiable par le groupe ou par les autres (droits ${m:-?}). Retire-leur l'écriture (chmod go-w)." "Root helper not installed: the clone $REPO is writable by the group or others (mode ${m:-?}). Remove their write access (chmod go-w).")"; return 1
  fi
  if [ ! -f "$REPO/install.sh" ] || [ ! -e "$REPO/.git" ]; then
    warn "$(t "Assistant root non posé : $REPO n'est pas un clone git de noctalia-config (install.sh ou .git absent)." "Root helper not installed: $REPO isn't a noctalia-config git clone (install.sh or .git missing).")"; return 1
  fi
  if ! have git; then
    warn "$(t "Assistant root non posé : git est absent, impossible de vérifier que system/ n'a pas été modifié." "Root helper not installed: git is missing, can't check that system/ is unmodified.")"; return 1
  fi
  if ! git -C "$REPO" rev-parse --verify -q HEAD >/dev/null 2>&1; then
    warn "$(t "Assistant root non posé : $REPO n'a aucun commit, impossible de vérifier system/." "Root helper not installed: $REPO has no commit, can't check system/.")"; return 1
  fi
  info "$(t "Clone : $REPO" "Clone: $REPO")"
  info "$(t "Commit : " "Commit: ")$(git -C "$REPO" log -1 --format='%h %s' 2>/dev/null)"
  liste="$({ git -C "$REPO" diff --name-only HEAD -- system/; git -C "$REPO" ls-files --others --exclude-standard -- system/; } 2>/dev/null | sort -u)"
  if ! git -C "$REPO" diff --quiet HEAD -- system/ 2>/dev/null || [ -n "$liste" ]; then
    warn "$(t "l'assistant root a des modifications locales non validées : $(printf '%s' "$liste" | head -n 5 | paste -sd' ' -)" "the root helper has uncommitted local changes: $(printf '%s' "$liste" | head -n 5 | paste -sd' ' -)")"
    ask "$(t "Poser quand même cet assistant modifié, avec ces changements locaux ?" "Install it anyway, with these local changes?")" n sensible || { warn "$(t "Assistant root non posé (modifications locales)." "Root helper not installed (local changes).")"; return 1; }
  fi
  return 0
}
# Une sonde en lecture seule ne doit pas bloquer toute l'installation. Les installations
# de paquets gardent leurs propres délais et une sortie visible.
sonder() { # sonder DURÉE LIBELLÉ COMMANDE…
  local delai="$1" libelle="$2" code
  shift 2
  if timeout --kill-after=2s "$delai" "$@" 2>/dev/null; then return 0; else code=$?; fi
  if [ "$code" = 124 ] || [ "$code" = 137 ]; then
    warn "$(t "$libelle : délai de $delai dépassé." "$libelle: timed out after $delai.")" >&2
  fi
  return "$code"
}
choisir() { # choisir "question" "choix 1" "choix 2"…  -> numéro choisi dans $CHOIX (1 par défaut)
  local q="$1" i=1 r=""
  shift
  if [ "${NC_UI:-0}" = 1 ]; then # interface graphique : choix sur le fd 3, réponse « <id> <numéro> » ; défaut 1
    local js="" o
    for o in "$@"; do nc_json_echappe "$o"; js="$js${js:+,}\"$NC_J\""; done
    NC_UI_ID=$((NC_UI_ID + 1)); nc_json_echappe "$q"
    nc_ui_ev "{\"type\":\"choix\",\"id\":$NC_UI_ID,\"question\":\"$NC_J\",\"options\":[$js],\"defaut\":1}"
    nc_ui_lis; r="$NC_R"
    [[ "$r" =~ ^[0-9]+$ ]] && [ "$r" -ge 1 ] && [ "$r" -le $# ] || r=1
    CHOIX=$r
    return 0
  fi
  info "$q"
  for o in "$@"; do info "  $i) $o"; i=$((i + 1)); done
  if ! sans_tty; then read -r -p "   $(t "Ton choix [1] : " "Your choice [1]: ")" r </dev/tty || r=""; else info "$(t "-> réponse par défaut (1)" "-> default answer (1)")"; fi
  [[ "$r" =~ ^[0-9]+$ ]] && [ "$r" -ge 1 ] && [ "$r" -le $# ] || r=1
  CHOIX=$r
}
# Longue étape sans sudo (compilation, téléchargement) : tourne en arrière-plan pendant qu'une ligne s'actualise
# (roue, temps écoulé ; pour une compilation, avancement en %). avec_progres "Message" journal commande… -> son code
avec_progres() {
  local msg="$1" log="$2" pid t0=$SECONDS i=0 roue='|/-\' pc="" fpc xy
  fpc="$(t ' · %d %%' ' · %d%%')"
  shift 2
  "$@" >"$log" 2>&1 5>&- &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    pc="$(grep -ao '\[[0-9]*/[0-9]*\]' "$log" 2>/dev/null | tail -1 | awk -F'[][/]' -v f="$fpc" '$3 > 0 { printf f, 100 * $2 / $3 }' || true)"
    if [ "${NC_UI:-0}" = 1 ]; then
      xy="$(grep -ao '\[[0-9]*/[0-9]*\]' "$log" 2>/dev/null | tail -1 | tr -d '[]' || true)"
      [[ "$xy" =~ ^([0-9]+)/([0-9]+)$ ]] && [ "${BASH_REMATCH[2]}" -gt 0 ] && nc_ui_ev "{\"type\":\"progres\",\"x\":${BASH_REMATCH[1]},\"y\":${BASH_REMATCH[2]}}"
    fi
    [ -t 1 ] && printf '\r   %s %s (%d min %02d s)%s   ' "${roue:$((i++ % 4)):1}" "$msg" $(((SECONDS - t0) / 60)) $(((SECONDS - t0) % 60)) "$pc"
    sleep 1
  done
  [ -t 1 ] && printf '\r\033[K'
  wait "$pid"
}

ATTENDS_ETAPE=0; DEMANDE_SEULEMENT=0; GRAPHIQUE=0; PREPARER_GTK=0; ORIGINE=0
LISTER=0   # --lister-choix (interne, fenêtre de mise à jour) : affiche les choix proposés sur ce PC, sans rien faire
for a in "$@"; do
  if [ "$ATTENDS_ETAPE" = 1 ]; then SEULEMENT="$a"; ATTENDS_ETAPE=0; continue; fi
  case "$a" in
    --seulement) ATTENDS_ETAPE=1; DEMANDE_SEULEMENT=1 ;;
    --seulement=*) SEULEMENT="${a#--seulement=}"; DEMANDE_SEULEMENT=1 ;;
    --no-system) MODE=nosystem ;;
    --files-only) MODE=files ;;
    --restore) MODE=restore ;;
    --origine) ORIGINE=1 ;;
    --oui|--yes) OUI=1 ;;
    --garmin) GARMIN=1 ;;
    --graphique) GRAPHIQUE=1 ;;
    --preparer-gtk) PREPARER_GTK=1 ;;   # interne : seulement les paquets de la fenêtre de mise à jour
    --lister-choix) LISTER=1 ;;
    --terminal) ;;   # option de nc-maj (rester dans le terminal) : un ancien nc-maj la laisse passer, sans effet ici
    --en|--fr) ;;   # langue : prise en compte plus haut
    --legion|--no-legion) info "$(t "Option $a ignorée : les profils d'énergie sont maintenant proposés sur tous les PC." "Option $a ignored: power profiles are now offered on every PC.")" ;;
    -h|--help)
      if [ "$NC_LANGUE" = en ]; then
        cat <<'AIDE_EN'
install.sh: installs the noctalia-config desktop (Hyprland + Noctalia v5) on your PC.

  ./install.sh               full install, with a question before each system step
  ./install.sh --no-system   only your session (packages, files, terminal, user services), nothing else as root
  ./install.sh --files-only  only copy the files (no packages, services or sudo)
  ./install.sh --restore     put the files back as they were before the last install
  ./install.sh --restore --origine   put back your desktop from before the very first install, even after updates
  ./install.sh --seulement killswitch | energie   only the root helper of the VPN kill switch, or of the power profiles
                             (one question, "no" by default, nothing else; --oui does not accept it): the "Install the helper" button
                             (before installing it: the clone must be yours, not writable by others, with system/ unmodified;
                             otherwise refusal, or a separate question, "no" by default)
  ./install.sh --oui | --yes without a terminal, also answer yes to boot, login and driver steps (otherwise: no)
  ./install.sh --garmin      enable the Garmin health dashboard (unofficial connector), without asking
  ./install.sh --graphique  open the graphical installer (GTK4) if possible, otherwise go on in the terminal
  ./install.sh --en | --fr   force the language: English or French (otherwise the LANGUE setting, then the system's)

Distributions: Arch (and derivatives), Fedora, Debian/Ubuntu, openSUSE: Hyprland and Noctalia v5 are installed
if missing. Other distributions: install Hyprland (0.55 or later) and Noctalia v5 yourself
(docs.noctalia.dev), then run it again.
Every replaced file is first backed up to ~/.local/state/noctalia-config/backup-<date>/.
The script never runs a system update, and only touches the boot (Plymouth, GRUB, initramfs)
if you answer yes to the matching question.
AIDE_EN
      else
        sed -n '2,20p' "$0"
      fi
      exit 0 ;;
    *) die "$(t "option inconnue : $a (voir ./install.sh --help)" "unknown option: $a (see ./install.sh --help)")" ;;
  esac
done
if [ "$ATTENDS_ETAPE" = 1 ]; then die "$(t "--seulement demande une étape : killswitch ou energie" "--seulement needs a step: killswitch or energie")"; fi
if [ "$DEMANDE_SEULEMENT" = 1 ]; then MODE=seulement; fi   # --seulement l'emporte sur les autres modes
if [ "$ORIGINE" = 1 ] && [ "$MODE" != restore ]; then die "$(t "--origine s'utilise avec --restore : ./install.sh --restore --origine" "--origine goes with --restore: ./install.sh --restore --origine")"; fi
case "$SEULEMENT" in killswitch|energie) ;; "") [ "$DEMANDE_SEULEMENT" = 0 ] || die "$(t "--seulement demande une étape : killswitch ou energie" "--seulement needs a step: killswitch or energie")" ;; *) die "$(t "--seulement : étape inconnue « $SEULEMENT » (killswitch ou energie)" "--seulement: unknown step “$SEULEMENT” (killswitch or energie)")" ;; esac
[ "$(id -u)" != 0 ] || die "$(t "lance ce script sans sudo : il demandera ton mot de passe quand il en aura besoin." "run this script without sudo: it will ask for your password when it needs it.")"

# ── Distribution ─────────────────────────────────────────────────────────────
OSID=""; OSLIKE=""; OSCODE=""; OSNAME=""; OSLOGO=""; OSVER=0
OSREL=/etc/os-release
if [ "${NC_INSTALLER_TEST:-}" = 1 ]; then OSREL="${NC_OS_RELEASE:-$OSREL}"; fi   # tests seulement
# shellcheck disable=SC1090
if [ -r "$OSREL" ]; then
  OSID="$(. "$OSREL"; echo "${ID:-}")"; OSLIKE="$(. "$OSREL"; echo "${ID_LIKE:-}")"
  OSCODE="$(. "$OSREL"; echo "${VERSION_CODENAME:-}")"; OSNAME="$(. "$OSREL"; echo "${NAME:-Linux}")"
  OSLOGO="$(. "$OSREL"; echo "${LOGO:-}")"
  OSVER="$(. "$OSREL"; echo "${VERSION_ID:-0}")"
fi
FAMILY=other
case " $OSID $OSLIKE " in
  *" nixos "*) FAMILY=nixos ;;
  *" arch "*) FAMILY=arch ;;
  *" fedora "*) FAMILY=fedora ;;
  *" debian "*|*" ubuntu "*) FAMILY=debian ;;
  *suse*) FAMILY=suse ;;
esac

# NixOS : le système se déclare dans la configuration Nix. Ce script n'y touche jamais (ni paquets, ni /etc, ni sudo) :
# il copie seulement la session de l'utilisateur, comme --no-system.
NIXOS_LIEN="https://github.com/RaphaelBlanc/noctalia-config-nixos"
# Sans root, l'adaptateur peut être lancé par nix run, mais seulement à une révision relue (sha complet de 40 caractères).
# Vide : jamais proposé. Jamais lu dans l'environnement ni dans un fichier : seulement cette ligne du script.
ADAPTATEUR_REV=""
ADAPTATEUR_APP="poste"   # application de la flake de l'adaptateur (nom provisoire)
if [ "$FAMILY" = nixos ]; then
  [ "$MODE" != full ] || MODE=nosystem
  [ "$MODE" != seulement ] || die "$(t "Sur NixOS, cette partie se déclare dans ta configuration Nix (ce script n'installe rien dans le système)." "On NixOS, this part is declared in your Nix configuration (this script installs nothing system-wide).")"
fi

# Dépôt Noctalia pour Debian / Ubuntu. La clé (nickh-archive-keyring.gpg, la même que dans le paquet
# nickh-archive-keyring.deb) est téléchargée seule en HTTPS ; son empreinte est comparée à celle-ci, en dur, AVANT d'être
# copiée dans /usr/share/keyrings : si elle diffère (ou s'il y a une autre clé en plus), l'installation s'arrête net. Le
# paquet .deb n'est jamais installé (dpkg -i lancerait ses scripts en root, même avec la bonne clé dedans), et le fichier
# de source d'apt est écrit ici, jamais téléchargé (un .sources reçu pourrait dire « Trusted: yes » ou viser un autre site).
NOCT_DEB_EMPREINTE=C2A7E07FB3D746BDF2A245CD683B67D7BC99A9B7
NOCT_DEB_CLE=/usr/share/keyrings/nickh-archive-keyring.gpg
empreintes_cle() { # empreintes_cle FICHIER.gpg : l'empreinte de chaque clé principale du fichier, une par ligne
  local d r=0
  have gpg || return 1
  d="$(mktemp -d)" || return 1
  chmod 700 "$d"
  GNUPGHOME="$d" gpg --batch --no-tty --show-keys --with-colons "$1" 2>/dev/null |
    awk -F: '/^pub:/ { p = 1; next } /^sub:/ { p = 0 } /^fpr:/ && p { print $10; p = 0 }' || r=1
  rm -rf "$d"
  return "$r"
}
verifier_empreinte_cle() { # verifier_empreinte_cle FICHIER.gpg EMPREINTE : vrai seulement si la clé est exactement celle-là
  local vues
  # apt ne lit un fichier .gpg qu'en binaire : une clé en texte (« -----BEGIN ») est refusée elle aussi
  if [ "$(head -c 5 "$1" 2>/dev/null)" = "-----" ]; then vues=""; else vues="$(empreintes_cle "$1")" || vues=""; fi
  if [ "$vues" = "$2" ]; then return 0; fi
  warn "$(t "Empreinte de la clé du dépôt différente de celle attendue. Attendue : $2 ; reçue : ${vues:-aucune}. Dépôt refusé, rien n'est installé." "Repository key fingerprint differs from the expected one. Expected: $2; received: ${vues:-none}. Repository refused, nothing installed.")"
  return 1
}
source_noctalia() { # source_noctalia SUITES : le fichier de source d'apt (format deb822), sur le modèle de celui du dépôt
  printf 'Types: deb\nURIs: https://pkg.noctalia.dev/deb/\nSuites: %s\nArchitectures: amd64\nSigned-By: %s\n' "$1" "$NOCT_DEB_CLE"
}
# Fedora (COPR) et openSUSE (dépôt tiers) : dépôts communautaires, non vérifiés par la distribution. Leur clé GPG est
# importée sans autre question (« dnf -y », « zypper --gpg-auto-import-keys ») : c'est dit clairement avant chaque question.
avertir_depot_tiers() { # avertir_depot_tiers DÉPÔT COMMANDE
  warn "$(t "$1 est un dépôt communautaire : ta distribution ne le vérifie pas. Sa clé GPG sera importée automatiquement ($2) et ses paquets pourront remplacer ceux de même nom." "$1 is a community repository: your distribution doesn't vet it. Its GPG key will be imported automatically ($2) and its packages may replace ones with the same name.")"
  info "$(t "Pour le retirer plus tard : « dnf copr remove » (Fedora) ou « zypper removerepo » (openSUSE)." "To remove it later: “dnf copr remove” (Fedora) or “zypper removerepo” (openSUSE).")"
}
# Debian 13 (trixie) : Hyprland 0.55+ n'existe que dans les « backports » officiels de Debian (paquets plus récents
# publiés par Debian elle-même, https://backports.debian.org). bpo_on : vrai si la source est (ou vient d'être) activée ;
# bpo_install : installe des paquets précis depuis les backports (les autres paquets viennent toujours de trixie).
# apt 3 (Debian 13) : un téléchargement raté est « mis en attente » pour un nouvel essai, et apt peut alors boucler sans
# fin (« Tried to start delayed item … but failed »). Nouveaux essais immédiats à la place.
APT_OPT="-o Acquire::Retries=3 -o Acquire::Retries::Delay=false"
BPO=""
# apt update : une seule fois avant les installs (et de nouveau seulement si une source vient d'être ajoutée)
APT_A_JOUR=0
apt_maj() {
  [ "$APT_A_JOUR" = 1 ] && return 0
  sudo apt-get $APT_OPT update -q || return 1
  APT_A_JOUR=1
}
bpo_on() {
  [ "$OSID" = debian ] && [ "$OSCODE" = trixie ] || return 1
  if ! apt-cache policy 2>/dev/null | grep -E 'o=Debian Backports.*n=trixie-backports' >/dev/null; then
    info "$(t "Hyprland 0.55 ou plus, TLP 1.9 ou plus : seulement dans « trixie-backports », la source officielle de Debian pour les" "Hyprland 0.55 or later, TLP 1.9 or later: only in “trixie-backports”, Debian's official source for")"
    info "$(t "versions récentes (https://backports.debian.org). Seuls les paquets demandés en viennent, le reste du système ne change pas." "recent versions (https://backports.debian.org). Only the requested packages come from it; the rest of the system doesn't change.")"
    ask "$(t "Activer trixie-backports ?" "Enable trixie-backports?")" o || return 1
    printf 'Types: deb\nURIs: http://deb.debian.org/debian\nSuites: trixie-backports\nComponents: main\nEnabled: yes\nSigned-By: /usr/share/keyrings/debian-archive-keyring.gpg\n' |
      sudo tee /etc/apt/sources.list.d/debian-backports.sources >/dev/null
    APT_A_JOUR=0; apt_maj || return 1
  fi
}
bpo_actif() { [ "$OSID" = debian ] && [ "$OSCODE" = trixie ] && apt-cache policy 2>/dev/null | grep -E 'o=Debian Backports.*n=trixie-backports' >/dev/null; }
bpo_install() { local r=0; BPO="-t trixie-backports"; pkg_install "$@" || r=$?; BPO=""; return $r; }

# Sans terminal (CI, ssh sans tty, nc-maj en tâche de fond) la confirmation de pacman lirait une entrée vide et annulerait
# tout : --noconfirm seulement dans ce cas (même test que ask()). Avec un terminal, pacman demande comme d'habitude.
pacman_s() { if sans_tty; then sudo pacman -S --needed --noconfirm "$@"; else sudo pacman -S --needed "$@"; fi; }

pkg_installed() {
  case "$FAMILY" in
    arch) pacman -Q "$1" ;; fedora) rpm -q "$1" ;; suse) rpm -q --whatprovides "$1" ;; debian) [ "$(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null)" = installed ] ;; *) false ;;
  esac >/dev/null 2>&1
}
pkg_install() {
  case "$FAMILY" in
    arch) pacman_s "$@" ;;
    fedora) sudo dnf install -y "$@" ;;
    # Debian 13 avec backports (Hyprland) : leurs bibliothèques (libxkbcommon…) sont plus récentes que celles de
    # trixie ; si un paquet ne s'installe pas pour cette raison, nouvel essai en acceptant les backports
    debian) apt_maj || true
            sudo apt-get $APT_OPT install -y $BPO "$@" || { [ -z "$BPO" ] && bpo_actif && sudo apt-get $APT_OPT install -y -t trixie-backports "$@"; } ;;
    suse) sudo zypper --non-interactive install "$@" ;;
    nixos) info "$(t "NixOS : rien n'est installé ici ; à déclarer dans ta configuration Nix : $*" "NixOS: nothing is installed here; declare in your Nix configuration: $*")"; return 1 ;;
    *) return 1 ;;
  esac
}
# Un paquet à la fois, sans arrêter le script s'il n'existe pas sur cette distribution. Sortie masquée : aucune
# question ne doit attendre de réponse invisible (pacman demanderait de confirmer ou de choisir un fournisseur).
pkg_try() {
  local p
  [ "$FAMILY" != nixos ] || return 0
  for p in "$@"; do
    pkg_installed "$p" && continue
    info "$(t "installation : $p" "installing: $p")"
    if [ "$FAMILY" = arch ]; then sudo pacman -S --needed --noconfirm "$p" >/dev/null 2>&1 || true
    else pkg_install "$p" >/dev/null 2>&1 || true; fi
  done
}
# Nom générique -> nom du paquet sur cette distribution (vide = pas de paquet, à installer à la main)
pname() {
  case "$1:$FAMILY" in
    imagemagick:fedora|imagemagick:suse) echo ImageMagick ;;
    libnotify:debian) echo libnotify-bin ;;
    sushi:debian) echo gnome-sushi ;;   # aperçu rapide dans Fichiers (Espace sur un fichier), comme Quick Look
    libnotify:suse) echo libnotify-tools ;;
    python:arch) echo python ;;
    python:*) echo python3 ;;
    # openSUSE sépare le module curses de python3 (écran texte de nc-reglages) ; python3-curses est fourni par
    # python313-curses (ou celui de la version de python3) : zypper le trouve comme capacité
    python-curses:suse) echo python3-curses ;;
    qalc:arch) echo libqalculate ;;
    qalc:fedora) echo qalculate ;;       # /usr/bin/qalc (libqalculate n'a que la bibliothèque)
    qalc:debian) echo qalc ;;
    qalc:suse) echo qalculate ;;
    bluez-utils:arch) echo bluez-utils ;;
    bluez-utils:*) echo bluez ;;
    checkupdates:arch) echo pacman-contrib ;;                      # compter les mises à jour (nc-paquets)
    checkupdates:*) ;;
    tesseract:debian|tesseract:suse) echo tesseract-ocr ;;        # lire le texte d'une capture (nc-capture texte)
    tesseract-fra:arch) echo tesseract-data-fra ;;
    tesseract-fra:fedora) echo tesseract-langpack-fra ;;
    tesseract-fra:debian) echo tesseract-ocr-fra ;;
    tesseract-fra:suse) echo tesseract-ocr-traineddata-french ;;
    tesseract-eng:arch) echo tesseract-data-eng ;;
    tesseract-eng:debian|tesseract-eng:suse) echo tesseract-ocr ;;   # l'anglais vient avec
    tesseract-eng:*) echo tesseract ;;
    gdbus:debian) echo libglib2.0-bin ;;
    gdbus:suse) echo glib2-tools ;;
    gdbus:*) echo glib2 ;;
    nerdfont:arch) echo ttf-cascadia-code-nerd ;;
    nerdfont:*) ;;   # proposée en téléchargement à l'étape 3
    adwaita-fonts:debian) ;;   # pas de paquet dans Debian 13 : la barre utilise une police de remplacement
    adwaita-fonts:fedora) echo adwaita-sans-fonts ;;
    noto-fonts:debian) echo fonts-noto-core ;;
    noto-fonts:fedora) echo google-noto-sans-fonts ;;
    noto-fonts:suse) echo noto-sans-fonts ;;
    # Polices libres des thèmes (Apple : Inter ; Rétro : JetBrains Mono) ; absentes, l'île prend sa police de repli.
    # Noms et dépôts par défaut vérifiés : archlinux.org (extra), packages.debian.org/trixie (main),
    # packages.fedoraproject.org, download.opensuse.org (tumbleweed et leap 16.0, oss)
    inter:arch) echo inter-font ;;
    inter:debian) echo fonts-inter ;;
    inter:fedora) echo rsms-inter-fonts ;;
    inter:suse) echo inter-fonts ;;
    inter:*) ;;
    jetbrains-mono:arch) echo ttf-jetbrains-mono ;;
    jetbrains-mono:debian) echo fonts-jetbrains-mono ;;
    jetbrains-mono:fedora|jetbrains-mono:suse) echo jetbrains-mono-fonts ;;
    jetbrains-mono:*) ;;
    quickshell:arch|quickshell:fedora) echo quickshell ;;
    quickshell:*) ;;   # pas dans les dépôts officiels : l'île du plugin Noctalia est utilisée
    qt-webp:arch|qt-webp:suse) echo qt6-imageformats ;;
    qt-webp:fedora) echo qt6-qtimageformats ;;
    qt-webp:debian) echo qt6-image-formats-plugins ;;
    qt-webp:*) ;;
    breeze:fedora) echo plasma-breeze-qt6 ;;   # le style Qt 6 seul, sans les modules de réglage de KDE
    breeze:suse) echo breeze6-style ;;
    # Dictée (nc-dictee) : pw-record, seulement s'il n'y a ni pw-record, ni parec, ni arecord (noms vérifiés dans chaque dépôt)
    enregistreur:arch) echo pipewire-audio ;;
    enregistreur:fedora) echo pipewire-utils ;;
    enregistreur:debian) echo pipewire-bin ;;
    enregistreur:suse) echo pipewire-tools ;;
    enregistreur:*) ;;
    # Vidéos de l'écran (nc-video) encodées par la carte graphique (VAAPI) : pilotes VA de Mesa et vainfo, qui vérifie
    # que la carte sait encoder en H.264. Seulement depuis les dépôts de base : sur Fedora (le H.264 matériel n'est
    # que dans mesa-va-drivers-freeworld, RPM Fusion) et openSUSE, ou sans pilote, le processeur encode, comme avant.
    pilotes-va:arch) echo libva-mesa-driver ;;   # fourni par mesa depuis 2025 (alors rien à installer)
    pilotes-va:debian) echo mesa-va-drivers ;;
    pilotes-va:*) ;;
    vainfo:debian) echo vainfo ;;
    vainfo:*) echo libva-utils ;;
    # VPN (nc-vpn, Super + Alt + V) : module OpenVPN de NetworkManager, facultatif. WireGuard est déjà dans NetworkManager
    # (import « wg-quick » compris) et dans le noyau : ni wireguard-tools ni autre paquet à installer
    nm-openvpn:arch) echo networkmanager-openvpn ;;
    nm-openvpn:debian) echo network-manager-openvpn ;;
    nm-openvpn:*) echo NetworkManager-openvpn ;;
    # Mot de passe d'un .ovpn (nc-vpn) : rangé dans le trousseau avec secret-tool. Il faut aussi un service Secret ouvert
    # (gnome-keyring, KeePassXC, KWallet) : on ne l'impose pas, nc-vpn refuse l'import s'il manque
    secret-tool:debian) echo libsecret-tools ;;        # openSUSE : le paquet s'appelle secret-tool (vérifié dans le dépôt Tumbleweed)
    secret-tool:suse) echo secret-tool ;;
    secret-tool:*) echo libsecret ;;
    *) echo "$1" ;;
  esac
}

# Anciens assistants root de l'Acer (nc-cpu-limite, nc-ventilateurs, nc-puissance, nc-gpu-limite) : remplacés par
# nc-energie-root. On ne retire que les 4 programmes exacts, ordinaires et à root, et les fichiers sudoers dont CHAQUE
# règle ne cite que ces programmes (liste blanche de caractères d'abord : ni « : » d'une 2e règle, ni « \ » de suite de
# ligne ; jamais un fichier mixte, ALL, #include, #UID, ni les nôtres), et seulement si le programme cité est retiré aussi.
# Sauvegarde : root lit (tar), l'utilisateur écrit dans $BK/system, aucun lien posé là n'est suivi en root. Retrait des
# règles par « .nc-retrait » (sudo ignore les noms à point) puis visudo -c ; s'il refuse, mv en retour, rien n'est lu
# dans $BK et aucun programme n'est retiré. La sauvegarde RAPL de nc-cpu-limite reste en place : rien d'autre n'est touché.
# NC_RACINE_MIGRATION, NC_SUDO et NC_MIGRATION_UID_ROOT (hors root seulement) servent aux tests.
migrer_anciens_assistants() {
  local S="${NC_SUDO:-sudo}" r="${NC_RACINE_MIGRATION:-}" ur=0 noms="nc-cpu-limite|nc-ventilateurs|nc-puissance|nc-gpu-limite"
  local f n rel l c ok_f nb liste="" bk="${BK:-.}/system" gardes=" "
  local hors='[^[:alnum:]_%@.+/*,:=()"[:blank:]-]' regle='^[^[:space:]=:]+[[:space:]]+[^[:space:]=:]+=\([^)]*\)[[:space:]]*((NOPASSWD|PASSWD|NOEXEC|SETENV):[[:space:]]*)*(/.*)$'
  local cmd_ok='^/usr/local/bin/('"$noms"')([[:blank:]]+""|[[:blank:]][^:=!(),"\]*)?$'   # "" : aucun argument
  [ "$(id -u)" = 0 ] || ur="${NC_MIGRATION_UID_ROOT:-0}"
  local -a progs=() regles=() rels=() bouges=() st=()
  for n in ${noms//|/ }; do
    f="$r/usr/local/bin/$n"
    if [ -f "$f" ] && [ ! -L "$f" ] && [ "$(stat -c %u "$f" 2>/dev/null)" = "$ur" ]; then progs+=("$f")
    elif [ -e "$f" ] || [ -L "$f" ]; then gardes="$gardes$n "; fi   # là mais pas retiré : ses règles restent
  done
  # /etc/sudoers.d est en 0750 (Arch, Fedora) : listé par sudo ; -type f exclut les liens, -uid garde ceux de root
  while IFS= read -r -d '' f; do
    n="${f##*/}"
    case "$n" in nc-energie|nc-vpn|nc-limite-charge|*.*|*~) continue ;; esac   # nos règles ; à point ou ~ : ignorés par sudo
    ok_f=1; nb=0
    while IFS= read -r l || [ -n "$l" ]; do
      l="${l#"${l%%[![:space:]]*}"}"
      case "$l" in *\\) ok_f=0; continue ;; esac                                   # suite de ligne, même en commentaire
      case "$l" in "#include"*|"#"[0-9]*|"@"*) ok_f=0; continue ;; ""|"#"*) continue ;; esac   # #1000 = règle sur l'UID
      if [[ "$l" =~ $hors ]] || ! [[ "$l" =~ $regle ]]; then ok_f=0; continue; fi
      while IFS= read -r c; do
        c="${c#"${c%%[![:space:]]*}"}"
        if [[ "$c" =~ $cmd_ok ]] && [[ "$gardes" != *" ${BASH_REMATCH[1]} "* ]]; then nb=$((nb+1)); else ok_f=0; fi
      done < <(printf '%s\n' "${BASH_REMATCH[3]}" | sed 's/, */\n/g')
    done < <($S cat "$f" 2>/dev/null)
    if [ "$ok_f" = 1 ] && [ "$nb" -gt 0 ]; then regles+=("$f")
    elif [ "$nb" -gt 0 ]; then info "$(t "Fichier sudoers laissé en place (il contient d'autres règles) : $f" "Sudoers file left in place (it holds other rules): $f")"; fi
  done < <($S find "$r/etc/sudoers.d" -mindepth 1 -maxdepth 1 -type f -uid "$ur" -print0 2>/dev/null)
  [ "${#progs[@]}" -gt 0 ] || [ "${#regles[@]}" -gt 0 ] || return 0
  for f in "${progs[@]}" "${regles[@]}"; do rels+=("${f#"$r"/}"); done
  # root ne fait que lire (tar -c) ; le dépaquetage tourne sous l'utilisateur, dans son propre dossier
  # dans un « if » : set -e + pipefail ne quittent pas install.sh si un tar échoue (disque plein, sudo annulé)
  st=(1)
  if mkdir -p "$bk" 2>/dev/null; then
    if $S tar -C "${r:-/}" -cf - "${rels[@]}" | tar -C "$bk" -xf -; then st=("${PIPESTATUS[@]}"); else st=("${PIPESTATUS[@]}"); fi
  fi
  [ "${st[0]:-1}" = 0 ] && [ "${st[1]:-1}" = 0 ] || st=(1)
  for rel in "${rels[@]}"; do [ -f "$bk/$rel" ] && [ ! -L "$bk/$rel" ] || st=(1); done
  if [ "${st[0]}" != 0 ]; then
    warn "$(t "Sauvegarde impossible dans $bk : anciens assistants root laissés en place." "Backup impossible in $bk: old root helpers left in place.")"; return 0
  fi
  if [ "${#regles[@]}" -gt 0 ]; then
    for f in "${regles[@]}"; do $S mv -f "$f" "$f.nc-retrait" && bouges+=("$f"); done
    if ! $S visudo -c >/dev/null 2>&1; then
      for f in "${bouges[@]}"; do $S mv -f "$f.nc-retrait" "$f" || :; done
      warn "$(t "visudo refuse la suite : les règles sudoers sont remises en place, rien n'est retiré." "visudo rejects the result: the sudoers rules were put back, nothing removed.")"
      return 0
    fi
    for f in "${bouges[@]}"; do $S rm -f "$f.nc-retrait" || :; liste="$liste ${f##*/}"; done
  fi
  # nc-cpu-limite a pu laisser 30/45 W (nc-maj lancé en Performance) : ses valeurs d'origine d'abord, sinon le nouvel
  # assistant ne garderait aucune origine (il ne prend jamais un préréglage de jeu pour l'origine)
  for f in "${progs[@]}"; do
    [ "${f##*/}" = nc-cpu-limite ] || continue
    if $S "$f" normal >/dev/null 2>&1; then MIGRATION_RAPL=1
    else warn "$(t "nc-cpu-limite normal a échoué : les limites du processeur restent peut-être à 30/45 W jusqu'au redémarrage." "nc-cpu-limite normal failed: the CPU limits may stay at 30/45 W until reboot.")"; fi
  done
  for f in "${progs[@]}"; do $S rm -f "$f" && liste="$liste ${f##*/}"; done
  info "$(t "Anciens assistants root retirés :$liste (sauvegarde : $bk)." "Old root helpers removed:$liste (backup: $bk).")"
}

# Profils d'énergie poussés (nc-energie, proposés par l'IA ou par des règles) : un petit assistant root qui ne règle que
# des valeurs d'une liste fixe (processeur, boost, Wi-Fi, USB, audio, clavier, NVIDIA…), avec une règle sudo à commandes
# exactes (une ligne par sous-commande et valeur, écrite par l'assistant lui-même, vérifiée par visudo). Étape
# sensible, réponse par défaut non : sans terminal elle est refusée (--oui n'accepte pas une question dont la réponse par défaut est non). Rien n'est réappliqué tout seul au démarrage.
# Après « nc-cpu-limite normal » : nc-profile-sync repart de zéro et repose la limite de jeu s'il faut, en gardant
# cette fois la bonne origine (sinon il croit 30/45 déjà posé et laisse 70/115 en Performance jusqu'au prochain changement)
relance_apres_migration() {
  [ "${MIGRATION_RAPL:-0}" = 1 ] || return 0
  systemctl --user try-restart nc-profile-sync.service >/dev/null 2>&1 || :
}
# Profils d'énergie poussés : assistant root (étape appelée par l'installation complète ET par --seulement energie)
etape_energie_root() {
  local regle_e=/etc/sudoers.d/nc-energie
  local ligne_e t_e
  ligne_e="$("$REPO/system/nc-energie-root" sudoers "$(id -un)")"
  if cmp -s "$REPO/system/nc-energie-root" /usr/local/bin/nc-energie-root && [ -n "$ligne_e" ] && sudo grep -qxF "$ligne_e" "$regle_e" 2>/dev/null; then
    ok "$(t "Assistant des profils d'énergie poussés : déjà en place." "Advanced power profiles helper: already set up.")"
    migrer_anciens_assistants
    relance_apres_migration
  else
    info "$(t "Profils d'énergie poussés (nc-energie) : un petit assistant root (/usr/local/bin/nc-energie-root) qui ne règle que des" "Advanced power profiles (nc-energie): a small root helper (/usr/local/bin/nc-energie-root) that only sets")"
    info "$(t "valeurs d'une liste fixe (processeur, Wi-Fi, Ethernet, USB, audio, clavier, NVIDIA), lancé sans mot de passe, commande par commande." "values from a fixed list (CPU, Wi-Fi, Ethernet, USB, audio, keyboard, NVIDIA), run without a password, one exact command at a time.")"
    if [ -n "$ligne_e" ] && ! ligne_sudoers_sure "$(id -un)" nc-energie-root "$ligne_e"; then
      warn "$(t "La règle sudo fournie par l'assistant d'énergie n'a pas la forme attendue : assistant non installé." "The sudo rule given by the power helper doesn't have the expected form: helper not installed.")"
    elif [ -n "$ligne_e" ] && garde_clone_assistant && NC_QID=assistant-energie ask "$(t "L'installer ?" "Install it?")" n sensible && dossiers_root_surs; then
      t_e="$(mktemp)"; printf '# noctalia-config : assistant des profils d'"'"'énergie poussés (nc-energie)\n%s\n' "$ligne_e" > "$t_e"
      # La règle est d'abord copiée en root (« .tmp » : sudo ignore les noms avec un point), vérifiée par visudo À
      # CETTE PLACE, puis mise en service : ce qui est vérifié est exactement ce qui sert
      if pose_regle "$t_e" "$regle_e" "$REPO/system/nc-energie-root" /usr/local/bin/nc-energie-root; then
        ok "$(t "Assistant des profils d'énergie poussés installé." "Advanced power profiles helper installed.")"
        migrer_anciens_assistants
        relance_apres_migration
      else
        warn "$(t "Installation de l'assistant d'énergie impossible : $NC_CAUSE" "Couldn't install the power helper: $NC_CAUSE")"
      fi
      rm -f "$t_e"
    fi
  fi
}

# Kill switch VPN (assistant root facultatif) : appelé par l'installation complète ET par --seulement killswitch
# Kill switch VPN (nc-vpn killswitch, panneau VPN de l'île) : un petit assistant root qui ne fait que bloquer la sortie hors du
# tunnel (table nft « nc_vpn » à lui seul), avec une règle sudo (activer reçoit les adresses du serveur : l'assistant les
# valide une à une). FACULTATIF, question à part, NON par défaut (sans terminal : refusée, --oui n'y change rien) ; le paquet
# nftables (même nom sur Arch, Debian, Fedora et openSUSE) n'est proposé que si tu réponds oui. Le réglage VPN_KILLSWITCH
# reste coupé : rien n'est bloqué tant que tu ne l'actives pas.
etape_killswitch_root() {
  local regle_v=/etc/sudoers.d/nc-vpn
  local ligne_v t_v nft_ok
  ligne_v="$("$REPO/system/nc-vpn-root" sudoers "$(id -un)" 2>/dev/null)"
  if cmp -s "$REPO/system/nc-vpn-root" /usr/local/bin/nc-vpn-root && [ -n "$ligne_v" ] && sudo grep -qxF "$ligne_v" "$regle_v" 2>/dev/null; then
    ok "$(t "Assistant du kill switch VPN : déjà en place." "VPN kill switch helper: already set up.")"
  else
    info "$(t "Kill switch VPN (facultatif) : un petit assistant root (/usr/local/bin/nc-vpn-root) qui ne sait que bloquer la sortie hors du" "VPN kill switch (optional): a small root helper (/usr/local/bin/nc-vpn-root) that can only block traffic outside the")"
    info "$(t "tunnel (table nft « nc_vpn »), lancé sans mot de passe. Coupé par défaut (réglage VPN_KILLSWITCH) ; nftables sera installé si besoin." "tunnel (nft table “nc_vpn”), run without a password. Off by default (VPN_KILLSWITCH setting); nftables will be installed if needed.")"
    info "$(t "Attention : firewalld est actif par défaut sur Fedora et openSUSE ; tant qu'il l'est (ou ufw), le kill switch refusera de s'activer." "Note: firewalld is on by default on Fedora and openSUSE; while it is (or ufw is), the kill switch will refuse to turn on.")"
    if [ -n "$ligne_v" ] && ! ligne_sudoers_sure "$(id -un)" nc-vpn-root "$ligne_v"; then
      warn "$(t "La règle sudo fournie par l'assistant du kill switch n'a pas la forme attendue : assistant non installé." "The sudo rule given by the kill switch helper doesn't have the expected form: helper not installed.")"
    elif [ -n "$ligne_v" ] && garde_clone_assistant && NC_QID=assistant-vpn ask "$(t "Installer l'assistant du kill switch VPN ?" "Install the VPN kill switch helper?")" n sensible && dossiers_root_surs; then
      t_v="$(mktemp)"; printf '# noctalia-config : assistant du kill switch VPN (nc-vpn killswitch)\n%s\n' "$ligne_v" > "$t_v"
      nft_ok=1
      have nft || pkg_install nftables || nft_ok=0
      # Même méthode que pour l'énergie : règle copiée en « .tmp », vérifiée par visudo à cette place, puis mise en service
      NC_CAUSE="$(t "nftables n'a pas pu être installé." "nftables couldn't be installed.")"
      if [ "$nft_ok" = 1 ] && pose_regle "$t_v" "$regle_v" "$REPO/system/nc-vpn-root" /usr/local/bin/nc-vpn-root; then
        ok "$(t "Assistant du kill switch VPN installé (réglage VPN_KILLSWITCH à passer à oui dans nc-reglages)." "VPN kill switch helper installed (turn the VPN_KILLSWITCH setting on in nc-settings).")"
      else
        warn "$(t "Installation de l'assistant du kill switch impossible : $NC_CAUSE" "Couldn't install the kill switch helper: $NC_CAUSE")"
      fi
      rm -f "$t_v"
    fi
  fi
}

# Bouton d'arrêt (étape 5) : le réglage posé dans logind, lu aussi par --lister-choix
bouton=/etc/systemd/logind.conf.d/50-nc-bouton.conf
contenu=$'# noctalia-config : un appui sur le bouton d\'arrêt fait apparaître les doigts (nc-finger) au lieu d\'éteindre.\n# Le garder appuyé éteint ; Super + F4 aussi. Pour revenir à l\'arrêt normal : sudo rm '"$bouton"$'\n[Login]\nHandlePowerKey=ignore\nHandlePowerKeyLongPress=poweroff'

# ── --lister-choix (interne) : les grands choix que cette installation demanderait sur ce PC ─────────────────────────
# Pour la fenêtre de mise à jour (nc-installeur --maj), qui les montre en cases à cocher avant de lancer, puis passe les
# réponses par NC_REPONSES. Une ligne par choix : id, groupe (plus ou systeme), défaut (o/n), sensible (1/0), titre,
# explication, séparés par des tabulations. Lecture seule : ni sudo, ni réseau, ni fichier écrit.
# Chaque id est celui d'un « NC_QID=id ask … » plus bas ; les tests « déjà fait » sont des copies simplifiées de ceux
# des étapes. S'ils divergent, rien de grave : un choix affiché mais pas demandé ne sert à rien, et une question non
# listée est posée pendant la mise à jour, comme avant.
# PLUGIN_GESTES lu comme nc-reglages le lit : la dernière ligne « PLUGIN_GESTES = … » compte, blancs autour et
# guillemets doubles retirés ; une autre valeur que « non » (dont une que nc-reglages refuse) vaut le défaut, oui.
# Même fonction dans install.sh et nc-plugin-sync (vérifié par tests/test_nc_plugin_sync.py).
plugin_gestes_non() {
  local v
  v="$(sed -nE 's/^[[:space:]]*PLUGIN_GESTES[[:space:]]*=[[:space:]]*(.*)$/\1/p' "$HOME/.config/nc/reglages.conf" 2>/dev/null | tail -n 1)" || v=""
  v="${v%"${v##*[![:space:]]}"}"
  case "$v" in \"*\") v="${v:1:${#v}-2}" ;; esac
  [ "$v" = non ]
}
if [ "$LISTER" = 1 ]; then
  # --restore, --seulement : aucune case (l'étape demandée pose sa propre question)
  case "$MODE" in restore|seulement) exit 0 ;; esac
  lc() { printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$@"; }
  Z="$HOME/.zshrc"; zo=0
  if [ -f "$Z" ] && grep -qE 'source.*\.config/nc/ia\.zsh' "$Z" && ! grep -qF '.config/nc/outils.zsh' "$Z"; then
    zo=1
    lc zsh-outils plus n 0 "$(t "Outils modernes du terminal" "Modern terminal tools")" "$(t "Une ligne dans ~/.zshrc : fzf, zoxide, eza, bat…" "One line in ~/.zshrc: fzf, zoxide, eza, bat…")"
  fi
  if [ -f "$Z" ] && { [ "$zo" = 1 ] || grep -qF '.config/nc/outils.zsh' "$Z"; } && ! grep -qF '.config/nc/terminal.zsh' "$Z"; then
    lc zsh-terminal plus n 0 "$(t "Commandes longues du terminal dans l'île" "Long terminal commands in the island")" "$(t "Une ligne dans ~/.zshrc" "One line in ~/.zshrc")"
  fi
  POLICE_ICONES="$HOME/.local/share/fonts/MaterialSymbolsRounded.ttf"
  ile_qs=0; have qs && [ -s "$POLICE_ICONES" ] && ile_qs=1   # l'île Quickshell (à peu près)
  if [ "$ile_qs" = 1 ] && [ "$FAMILY" != nixos ] && [ "$MODE" != files ] && [ ! -s "$HOME/.local/share/fonts/Doto.ttf" ] &&
     have curl && have sha256sum && ! fc-list : family 2>/dev/null | grep -i '^doto' >/dev/null; then
    lc police-doto plus n 0 "$(t "Police à points Doto pour l'île" "Doto dot font for the island")" "$(t "Téléchargement de 450 Ko (licence OFL)" "450 KB download (OFL license)")"
  fi
  if [ "$MODE" != files ] && [ "$FAMILY" != nixos ]; then
    fait=1   # étape 3 : terminal déjà en place ?
    have zsh && have git || fait=0
    for d in "$HOME/.oh-my-zsh" "$HOME/.oh-my-zsh/custom/themes/powerlevel10k" "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions" \
             "$HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting" "$HOME/.oh-my-zsh/custom/plugins/fzf-tab"; do
      if [ ! -e "$d" ] && [ ! -L "$d" ] || { have git && [ -d "$d/.git" ] && ! git -C "$d" rev-parse --verify HEAD >/dev/null 2>&1; }; then fait=0; fi
    done
    fc-list : family 2>/dev/null | grep -i "CaskaydiaCove Nerd Font" >/dev/null || fait=0
    cmp -s "$REPO/home/.zshrc" "$HOME/.zshrc" && cmp -s "$REPO/home/.p10k.zsh" "$HOME/.p10k.zsh" || fait=0
    [ "$(basename "$(getent passwd "$(id -un)" | cut -d: -f7)")" = zsh ] || fait=0
    [ "$fait" = 1 ] || lc terminal plus o 0 "$(t "Config du terminal (zsh, oh-my-zsh, powerlevel10k)" "Terminal config (zsh, oh-my-zsh, powerlevel10k)")" "$(t "Seulement ce qui manque, téléchargements compris" "Only what's missing, downloads included")"
    fait=1   # étape 3b : Neovim déjà en place ?
    nvs="$(cd "$REPO/home/.config/nvim" 2>/dev/null && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-16 || true)"
    { [ -d "$HOME/.config/nvim" ] && { diff -rq "$REPO/home/.config/nvim" "$HOME/.config/nvim" >/dev/null 2>&1 || [ "$(cat "$STATE/nvim-installe" 2>/dev/null)" = "$nvs" ]; }; } || fait=0
    [ -d "${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/LazyVim" ] || fait=0
    for c in git rg gcc make node npm; do have "$c" || fait=0; done
    have fd || have fdfind || fait=0
    if [ -x "$HOME/.local/bin/nvim" ]; then nvb="$HOME/.local/bin/nvim"; else nvb="$(command -v nvim || true)"; fi
    nvv="$([ -n "$nvb" ] && "$nvb" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)"
    [ -n "$nvv" ] && [ "$(printf '%s\n%s\n' 0.11.2 "$nvv" | sort -V | head -1)" = 0.11.2 ] || fait=0
    [ "$fait" = 1 ] || lc neovim plus o 0 "$(t "Config Neovim (LazyVim)" "Neovim config (LazyVim)")" "$(t "Seulement ce qui manque : outils, Neovim récent dans ~/.local si besoin" "Only what's missing: tools, a recent Neovim in ~/.local if needed")"
  fi
  # Plugin nc-gestes : seulement s'il peut être compilé ici (même test qu'à la fin de l'installation), une seule fois
  # (marque posée quand la fenêtre a répondu) et pas s'il est déjà coupé ; ensuite : nc-reglages, Animations
  if have pkg-config && pkg-config --exists hyprland 2>/dev/null && [ ! -e "$STATE/plugin-gestes-propose" ] &&
     ! plugin_gestes_non; then
    lc plugin-gestes plus o 0 "$(t "Plugin Hyprland des gestes du thème" "Hyprland plugin for the theme's gestures")" "$(t "Compilé sur ce PC ; sans lui, animations natives d'Hyprland" "Built on this PC; without it, Hyprland's native animations")"
  fi
  if [ "$MODE" != files ]; then
    if "$HOME/.local/bin/nc-firefox" profil >/dev/null 2>&1 && ! "$HOME/.local/bin/nc-firefox" etat >/dev/null 2>&1; then
      lc firefox plus n 0 "$(t "Config Firefox (préférences, style de l'île)" "Firefox config (preferences, island style)")" "$(t "Dans ton profil ; nc-firefox desinstaller l'enlève" "In your profile; nc-firefox uninstall removes it")"
    fi
    if [ "$ile_qs" = 1 ]; then
      ias="$("$HOME/.local/bin/nc-claude" detecter 2>/dev/null || true)"
      if { { have claude || [ -d "$HOME/.claude" ]; } && ! grep -q "nc-claude hook" "$HOME/.claude/settings.json" 2>/dev/null &&
           ! grep -qx 'CLAUDE_ILE=non' "$HOME/.config/nc/reglages.conf" 2>/dev/null; } || [ -n "$ias" ]; then
        lc ile-agents plus o 0 "$(t "Agents IA dans l'île" "AI agents in the island")" "$(t "L'île montre ce qu'ils font et te laisse leur répondre" "The island shows what they do and lets you answer them")"
      fi
    fi
  fi
  if [ "$MODE" = full ]; then
    LAPTOP=0; ls -d /sys/class/power_supply/BAT* >/dev/null 2>&1 && LAPTOP=1
    ppd=""; for u in tlp-pd power-profiles-daemon tuned-ppd; do systemctl is-active --quiet "$u.service" 2>/dev/null && { ppd=$u; break; }; done
    tlp=0   # TLP proposé : paquet connu du gestionnaire de paquets (sans rafraîchir ses listes)
    if [ "$LAPTOP" = 1 ] && [ "$ppd" != tlp-pd ]; then
      case "$FAMILY" in
        arch) pacman -Si tlp-pd >/dev/null 2>&1 && tlp=1 ;;
        fedora) { rpm -q tlp-pd || dnf -q list --available --cacheonly tlp-pd; } >/dev/null 2>&1 && tlp=1 ;;
        debian) [ -n "$(apt-cache madison tlp-pd 2>/dev/null)" ] && tlp=1 ;;
        suse) zypper -q --no-refresh info tlp-pd 2>/dev/null | grep '^Name' >/dev/null && tlp=1 ;;
      esac
    fi
    if [ "$tlp" = 1 ] || [ -z "$ppd" ]; then
      lc energie systeme o 1 "$(t "Profils énergétiques" "Power profiles")" "$(t "Performance, Équilibré, Économie (TLP sur un portable)" "Performance, Balanced, Power Saver (TLP on a laptop)")"
    fi
    batlim=0
    if grep -q '\[Long_Life\]' /sys/class/power_supply/BAT*/charge_types 2>/dev/null ||
       [ "$(cat /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -1)" -lt 100 ] 2>/dev/null; then :
    elif grep -q Long_Life /sys/class/power_supply/BAT*/charge_types 2>/dev/null || ls /sys/class/power_supply/BAT*/charge_control_end_threshold >/dev/null 2>&1; then batlim=1; fi
    perso="$(ls /etc/tlp.d/*.conf 2>/dev/null | grep -vE '/(00-template|10-nc|10-legion|11-nc-frequence|12-nc-plateforme|20-battery-limit)\.conf$' || true)"
    if [ "$batlim" = 1 ] && [ ! -f /etc/tlp.d/20-battery-limit.conf ] && { [ "$ppd" = tlp-pd ] || [ "$tlp" = 1 ]; } &&
       { [ -z "$perso" ] || [ -f /etc/tlp.d/10-nc.conf ] || [ -f /etc/tlp.d/10-legion.conf ]; }; then
      lc limite-charge systeme o 1 "$(t "Limite de charge de la batterie (80 %)" "Battery charge limit (80%)")" "$(t "Préserve la batterie si le PC reste souvent branché (avec TLP)" "Preserves the battery if the PC is often plugged in (with TLP)")"
    fi
    if ! cmp -s "$REPO/system/nc-limite-charge" /usr/local/bin/nc-limite-charge && [ "$LAPTOP" = 1 ] && [ "$("$REPO/system/nc-limite-charge" etat 2>/dev/null)" != absent ]; then
      lc interrupteur-batterie systeme o 0 "$(t "Interrupteur « Protéger la batterie » de l'île" "“Protect Battery” switch in the island")" "$(t "Petit utilitaire root qui ne fait que ça, sans mot de passe" "Small root tool that only does that, without a password")"
    fi
    if [ "$LAPTOP" = 1 ] && ! cmp -s "$REPO/system/nc-energie-root" /usr/local/bin/nc-energie-root; then
      lc assistant-energie systeme n 1 "$(t "Assistant des profils d'énergie poussés" "Advanced power profiles helper")" "$(t "Assistant root à commandes fixes (nc-energie)" "Root helper with fixed commands (nc-energie)")"
    fi
    if ! cmp -s "$REPO/system/nc-vpn-root" /usr/local/bin/nc-vpn-root; then
      lc assistant-vpn systeme n 1 "$(t "Assistant du kill switch VPN" "VPN kill switch helper")" "$(t "Assistant root qui ne sait que bloquer la sortie hors du tunnel" "Root helper that can only block traffic outside the tunnel")"
    fi
    if [ "$(cat "$bouton" 2>/dev/null)" != "$contenu" ] || [ -f /etc/systemd/logind.conf.d/50-legion-powerkey.conf ]; then
      lc bouton-arret systeme o 1 "$(t "Bouton d'arrêt : des doigts au lieu d'éteindre" "Power button: fingers instead of shutting down")" "$(t "Le garder appuyé éteint toujours" "Holding it still shuts down")"
    fi
    if [ "$FAMILY" = arch ] && [ -f /etc/conf.d/wireless-regdom ] &&
       [ -z "$(sed -nE 's/^WIRELESS_REGDOM="?([A-Z]{2})"?.*/\1/p' /etc/conf.d/wireless-regdom | tail -1)" ]; then
      lc wifi-pays systeme o 1 "$(t "Pays du Wi-Fi" "Wi-Fi country")" "$(t "Sans pays, le Wi-Fi reste bridé ; le code du pays est demandé ensuite" "Without a country, Wi-Fi stays restricted; the country code is asked next")"
    fi
    INITRD=""   # étape 5c (thème GRUB sans comparer le nom du PC dans theme.txt)
    if have mkinitcpio && [ -f /etc/mkinitcpio.conf ]; then INITRD=mkinitcpio; elif have dracut; then INITRD=dracut; elif have update-initramfs; then INITRD=initramfs-tools; fi
    GRUBDIR=""
    if [ -f /etc/default/grub ] && { have grub-mkconfig || have grub2-mkconfig; }; then
      for d in /boot/grub2 /boot/grub; do [ -d "$d" ] && { GRUBDIR=$d; break; }; done
    fi
    plym=0
    if [ -n "$INITRD" ] && [ -f /etc/plymouth/plymouthd.conf ] && { have plymouth || [ -x /usr/sbin/plymouthd ]; }; then
      plym=1; [ "$INITRD" = mkinitcpio ] && ! grep -qE '^HOOKS=.*\bplymouth\b' /etc/mkinitcpio.conf && plym=0
    fi
    if [ "$plym" = 1 ] && [ -n "$GRUBDIR" ] && ! { grep -qE '^GRUB_CMDLINE_LINUX(_DEFAULT)?=.*\b(splash|rhgb)\b' /etc/default/grub &&
         grep -qF "GRUB_THEME=\"$GRUBDIR/themes/nc/theme.txt\"" /etc/default/grub &&
         diff -rq --exclude=theme.txt "$REPO/system/grub-theme/nc" "$GRUBDIR/themes/nc" >/dev/null 2>&1 &&
         ! grep -qE '^GRUB_TERMINAL_OUTPUT="?console"?\s*$' /etc/default/grub && ! grep -qE '^GRUB_TIMEOUT=([5-9]|[1-9][0-9]+)\s*$' /etc/default/grub; }; then
      lc grub systeme o 1 "$(t "Thème GRUB « nc »" "“nc” GRUB theme")" "$(t "Le menu de démarrage aux couleurs du bureau" "The boot menu in the desktop's colors")"
    fi
    if [ -n "$INITRD" ] && [ "$plym" = 0 ]; then
      lc demarrage systeme n 1 "$(t "Écran de démarrage (logo animé)" "Boot screen (animated logo)")" "$(t "Modifie l'initramfs (et GRUB) ; tout est sauvegardé avant" "Changes the initramfs (and GRUB); everything is backed up first")"
    fi
    T=/usr/share/sddm/themes/sddm-astronaut-theme   # étape 5d (sans comparer nc.conf, qui dépend de l'écran)
    if have sddm && ! { [ -d "$T" ] && cmp -s "$REPO/system/sddm/nc.jpg" "$T/Backgrounds/nc.jpg" && grep -q '^ConfigFile=Themes/nc.conf' "$T/metadata.desktop" 2>/dev/null &&
         ! grep -q 'Screen\.ScreenWidth' "$T/Main.qml" 2>/dev/null && grep -q '^Current=sddm-astronaut-theme' /etc/sddm.conf.d/theme.conf 2>/dev/null; }; then
      lc sddm systeme o 1 "$(t "Écran de connexion « nc »" "“nc” login screen")" "$(t "Thème SDDM, téléchargé s'il manque" "SDDM theme, downloaded if missing")"
    fi
    if [ "$FAMILY" = arch ]; then
      nvid=""; for d in /sys/bus/pci/devices/*; do [ "$(cat "$d/vendor" 2>/dev/null)" = 0x10de ] && [[ $(cat "$d/class" 2>/dev/null) == 0x03* ]] && { nvid="$(cat "$d/device" 2>/dev/null || true)"; break; }; done
      drv="$(modinfo -F version nvidia 2>/dev/null || true)"
      if [ -n "$nvid" ] && ! { [ -n "$drv" ] && { [ $((nvid)) -lt $((0x2b00)) ] || [ "$(printf '%s\n%s\n' 570.169 "$drv" | sort -V | head -1)" = 570.169 ]; }; }; then
        lc nvidia systeme o 1 "$(t "Pilote officiel de NVIDIA" "NVIDIA's official driver")" "$(t "Sans lui, la carte tourne sans accélération correcte" "Without it, the card runs without proper acceleration")"
      fi
      if ! systemctl is-enabled --quiet paccache.timer 2>/dev/null; then
        lc paccache systeme o 0 "$(t "Nettoyage du cache des paquets" "Package cache cleanup")" "$(t "Garde les 2 dernières versions, chaque semaine" "Keeps the last 2 versions, every week")"
      fi
    fi
  fi
  exit 0
fi

MAJ=0; MAJ_COMMENCE=0; MAJ_COPIE=0
[ -z "${NC_MAJ_DEPOT:-}" ] || MAJ=1
maj_fichiers() {
  local depot="$REPO"
  case "$1" in rollback|rollback-plan) depot="${NC_MAJ_DEPOT:-$REPO}" ;; esac
  python3 -I "$REPO/installeur/nc-maj-fichiers.py" "$1" "$depot" "$HOME" "${@:2}"
}
maj_verrou() {
  mkdir -p "$STATE" && exec 5>"$STATE/verrou-maj" && flock -n 5 ||
    die "$(t "Une installation ou une restauration est déjà en cours." "An install or rollback is already running.")"
}
maj_lignes() {
  local ligne
  while IFS= read -r ligne; do
    nc_ui_txt plan "$ligne"
    printf '   %s\n' "$ligne"
  done <<<"$1"
}
NOCT_ARRETEE=0
arreter_noctalia() {
  [ "$NOCT_ARRETEE" = 0 ] || return 0
  systemctl --user is-active --quiet noctalia.service 2>/dev/null || return 0
  NOCT_ARRETEE=1
  systemctl --user stop noctalia.service
}
relancer_noctalia() {
  [ "$NOCT_ARRETEE" = 1 ] || return 0
  NOCT_ARRETEE=0
  systemctl --user start noctalia.service 2>/dev/null || true
}
fin_restauration() {
  local code=$?
  trap - EXIT INT TERM
  if have systemctl; then systemctl --user daemon-reload 2>/dev/null || true; fi
  relancer_noctalia
  exit "$code"
}
# $STATE/origine : la première sauvegarde (« noctalia-config/backup-… », depuis ~/.local/state), celle du bureau d'avant
# l'installation ; ou « apres backup-… » quand ce bureau a été remis : la prochaine installation repart d'une nouvelle.
lister_sauvegardes() { # SAUVEGARDES : toutes, de la plus ancienne à la plus récente
  mapfile -t SAUVEGARDES < <(ls -1d "$STATE"/backup-* "$OLD_STATE"/backup-* 2>/dev/null | awk -F/ '{ print $NF "\t" $0 }' | sort | cut -f2- || true)
}
premiere_sauvegarde() { # affiche son chemin ; échec si elle a été effacée, ou si le bureau d'avant est déjà remis
  local note="" p trouvee=""
  [ ! -f "$STATE/origine" ] || note="$(cat "$STATE/origine")"
  for p in "${SAUVEGARDES[@]}"; do
    if [ -n "$note" ] && [[ "$note" != "apres "* ]]; then
      [[ "$p" = */"$note" ]] || continue
      printf '%s\n' "$p"
      return 0
    fi
    [[ "${p##*/}" > "${note#apres }" ]] || continue
    # Jamais notée : la plus ancienne, si une sauvegarde prouve que la config n'était pas encore là (nc-launch, livré depuis
    # le début, ajouté) avant qu'une autre ne prouve le contraire (la vraie première a alors été effacée)
    if [ -e "$p/.maj" ] || [ -e "$p/.config/nc/version-installee" ] || [ -e "$p/.config/nc/depot" ] ||
       [ -e "$p/.local/state/noctalia-config/rendu-installe.json" ] ||
       [ -n "$(find "$p/.local/bin" -maxdepth 1 \( -name 'nc-*' -o -name 'legion-*' \) -print -quit 2>/dev/null)" ]; then return 1; fi
    trouvee="${trouvee:-$p}"
    if grep -qsxE '\.local/bin/(nc|legion)-launch' "$p/.created"; then
      printf '%s\n' "$trouvee"
      return 0
    fi
  done
  return 1
}
noter_origine() { # après chaque installation : la première sauvegarde, une fois pour toutes
  local p
  ! grep -qsv '^apres ' "$STATE/origine" || return 0
  lister_sauvegardes
  p="$(premiere_sauvegarde)" || return 0
  printf '%s\n' "${p#"${STATE%/*}/"}" > "$STATE/origine"
}
preparer_restauration() {
  trap fin_restauration EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  arreter_noctalia
}

if [ "${NC_MAJ_RETOUR:-0}" = 1 ]; then
  [ "$MODE" = restore ] || die "$(t "Retour arrière : --restore est nécessaire." "Rollback requires --restore.")"
  say "$(t "Retour à la version précédente du bureau" "Roll back to the previous desktop version")"
  if plan="$(maj_fichiers rollback-plan 2>&1)"; then
    journal_retenu="${plan%%$'\n'*}"
    maj_lignes "${plan#*$'\n'}"
  else
    maj_lignes "$plan"
    die "$(t "Aucun fichier n'a été restauré." "No files were restored.")"
  fi
  reponse=n; [ "$OUI" != 1 ] || reponse=o
  ask "$(t "Restaurer les fichiers et la version du bureau (ni Git, ni le système) ?" "Restore desktop files and version (not Git or the system)?")" "$reponse" || exit "$ANNULE"
  maj_verrou
  preparer_restauration
  if ! plan="$(maj_fichiers rollback "$journal_retenu" 2>&1)"; then
    maj_lignes "$plan"
    die "$(t "Retour arrière incomplet." "Rollback did not complete.")"
  fi
  ok "$(t "Bureau restauré. Ferme puis rouvre ta session." "Desktop restored. Log out and back in.")"
  exit 0
fi

# ── Retour arrière ───────────────────────────────────────────────────────────
if [ "$MODE" = restore ]; then
  maj_verrou
  if [ -e "$HOME/.config/nc/installation-en-cours" ] && have python3; then
    maj_fichiers pending || die "$(t "Utilise nc-maj revenir pour une mise à jour interrompue." "Use nc-update revenir for an interrupted update.")"
  fi
  lister_sauvegardes
  [ ${#SAUVEGARDES[@]} -gt 0 ] || die "$(t "aucune sauvegarde trouvée dans $STATE" "no backup found in $STATE")"
  derniere="${SAUVEGARDES[-1]}"
  premiere="$(premiere_sauvegarde)" || premiere=""
  if grep -qsxF "apres ${derniere##*/}" "$STATE/origine" && [ ! -e "$STATE/rendu-installe.json" ]; then
    die "$(t "Ton bureau d'avant l'installation est déjà remis : rien à faire." "Your desktop from before the install is already back: nothing to do.")"
  fi
  if [ -n "$premiere" ] && [ "$derniere" = "$premiere" ]; then ORIGINE=1; fi   # une seule installation : même retour
  crees=(); fichiers=(); blocs=()
  declare -A vu=() venant_de=()
  hors_retour=(-path ./system -prune -o -path ./silencieux -prune -o -path ./.maj -prune -o -path './ecarte-*' -prune)   # jamais remis
  verifier_lisibles() { # avant le premier déplacement : une sauvegarde sautée ferait remettre une mauvaise version
    local bk mauvais
    for bk in "$@"; do
      mauvais="$({ cd "$bk" && find . "${hors_retour[@]}" -o ! -type l ! -readable -print -quit; } 2>&1 || true)"
      [ -z "$mauvais" ] || die "$(t "Sauvegarde illisible : $bk (${mauvais%%$'\n'*}). Rien n'a changé. Rends-la lisible (chmod -R u+rX) puis relance." "Unreadable backup: $bk (${mauvais%%$'\n'*}). Nothing changed. Make it readable (chmod -R u+rX), then run this again.")"
    done
  }
  if [ "${ORIGINE:-0}" = 1 ]; then
    verifier_lisibles "${SAUVEGARDES[@]}"
    [ -n "$premiere" ] || die "$(t "La première sauvegarde a été effacée : ton bureau d'avant l'installation ne peut plus être remis. Rien n'a changé." "The first backup was deleted: your desktop from before the install can't be put back any more. Nothing changed.")"
    while [ "${SAUVEGARDES[0]}" != "$premiere" ]; do SAUVEGARDES=("${SAUVEGARDES[@]:1}"); done
    doubles="$(printf '%s\n' "${SAUVEGARDES[@]##*/}" | uniq -d)"
    [ -z "$doubles" ] || die "$(t "Deux sauvegardes portent le même nom (${doubles%%$'\n'*}) dans $STATE et $OLD_STATE : impossible de savoir laquelle vient en premier. Rien n'a changé. Déplace ailleurs celle qui est en trop, puis relance." "Two backups have the same name (${doubles%%$'\n'*}) in $STATE and $OLD_STATE: no way to tell which came first. Nothing changed. Move the extra one elsewhere, then run this again.")"
    # Repères et noms anglais des commandes : ajoutés par l'installation sans être toujours notés dans les sauvegardes
    crees=(.config/nc/depot .config/nc/version-installee .config/nc/version-amont "${STATE#"$HOME"/}/rendu-installe.json")
    for paire in ${NOMS_ANGLAIS:-}; do
      if [ "$(readlink "$HOME/.local/bin/${paire%%:*}" 2>/dev/null)" = "${paire#*:}" ]; then crees+=(".local/bin/${paire%%:*}"); fi
    done
    # Fichiers fabriqués ici, reconnus à leur marque : thème d'icônes NC, lanceurs copiés, variables uwsm (déjà dans l'ancien uwsm/env)
    [ ! -d "$HOME/.local/share/icons/NC" ] || crees+=(.local/share/icons/NC)
    while IFS= read -r rel; do crees+=("${rel#"$HOME"/}"); done < <(
      grep -lsE '^X-NC-[A-Za-z]+=|^# Ce fichier est à toi : noctalia-config ' "$HOME"/.local/share/applications/*.desktop "$HOME/.config/uwsm/env.d/perso" || true
      find "$HOME/.local/share/icons/hicolor/scalable/apps" -name 'nc-*.svg' 2>/dev/null || true)
    for rel in "${crees[@]}"; do vu["$rel"]=1; done
    say "$(t "Restauration du bureau d'avant l'installation ($premiere)" "Restoring your desktop from before the install ($premiere)")"
    question="$(t "Remettre tes fichiers d'avant la toute première installation, et mettre de côté tout ce que l'installation et les mises à jour ont ajouté ou changé (rien n'est supprimé) ?" "Put back your files from before the very first install, and move aside everything the install and the updates added or changed (nothing is deleted)?")"
  else
    if [ -f "$derniere/.maj/journal.json" ]; then
      die "$(t "Cette sauvegarde est liée à une mise à jour : utilise nc-maj revenir pour restaurer aussi la version du bureau. Pour retrouver ton bureau d'avant l'installation : $REPO/install.sh --restore --origine" "This backup belongs to an update: use nc-update revenir to restore the desktop version too. To get back your desktop from before the install: $REPO/install.sh --restore --origine")"
    fi
    SAUVEGARDES=("$derniere")
    verifier_lisibles "$derniere"
    say "$(t "Restauration de $derniere" "Restoring $derniere")"
    question="$(t "Remettre tes anciens fichiers et mettre de côté ceux ajoutés par l'installation (rien n'est supprimé) ?" "Put your old files back and move aside the ones added by the install (nothing is deleted)?")"
  fi
  ask "$question" n || exit "$ANNULE"
  preparer_restauration
  # Un fichier ajouté ou remplacé par l'installation peut avoir été modifié depuis (tes réglages, ton travail) : il est rangé,
  # avec son chemin, dans un dossier horodaté de la sauvegarde, neuf à chaque retour ; rien n'est supprimé. Pour le récupérer :
  # le remettre à sa place.
  ECARTE="$(mktemp -d "${SAUVEGARDES[0]}/ecarte-$(date +%Y%m%d-%H%M%S)-XXXXXX")"
  ecartes=0
  mettre_de_cote() { # mettre_de_cote REL : déplace ce qui est à cet endroit, s'il y a quelque chose
    [ -e "${HOME:?}/$1" ] || [ -L "${HOME:?}/$1" ] || return 0
    mkdir -p "$ECARTE/$(dirname "$1")"
    mv -- "${HOME:?}/$1" "$ECARTE/$1" || die "$(t "impossible de mettre de côté : ~/$1 ; restauration interrompue." "couldn't move aside: ~/$1; restore stopped.")"
    ecartes=$((ecartes + 1))
  }
  a_traiter() { # a_traiter REL : chemin sûr, que ni lui ni un dossier au-dessus ne vient déjà d'une sauvegarde plus ancienne
    local r="$1"
    [ -n "$r" ] || return 1
    case "$r" in /*|..|../*|*/..|*/../*) warn "$(t "chemin ignoré : $r" "path ignored: $r")"; return 1 ;; esac
    while [ -z "${vu[$r]+x}" ]; do
      case "$r" in */*) r="${r%/*}" ;; *) vu["$1"]=1; return 0 ;; esac
    done
    return 1
  }
  # La plus ancienne sauvegarde qui parle d'un chemin dit ce qu'il y avait là avant : ce fichier, ou rien.
  for bk in "${SAUVEGARDES[@]}"; do
    # Les arbres remplacés sont remis en bloc, comme Neovim dans les anciennes sauvegardes.
    while IFS= read -r rel; do
      if { [ -e "$bk/$rel" ] || [ -L "$bk/$rel" ]; } && a_traiter "$rel"; then blocs+=("$rel"); venant_de["$rel"]="$bk"; fi
    done < <({ [ ! -f "$bk/.remplaces" ] || cat "$bk/.remplaces"; [ ! -d "$bk/.config/nvim" ] || printf '%s\n' .config/nvim; } | sort -u)
    while IFS= read -r rel; do
      if a_traiter "$rel"; then crees+=("$rel"); fi
    done < <([ ! -f "$bk/.created" ] || cat "$bk/.created")
    while IFS= read -r -d '' rel; do
      rel="${rel#./}"
      if a_traiter "$rel"; then fichiers+=("$rel"); venant_de["$rel"]="$bk"; fi
    done < <(cd "$bk" && find . "${hors_retour[@]}" -o \( -type f -o -type l \) ! -name .created ! -path ./.remplaces -print0)
  done
  for rel in "${blocs[@]}" "${crees[@]}"; do mettre_de_cote "$rel"; done
  for rel in "${blocs[@]}"; do
    mkdir -p "$HOME/$(dirname "$rel")"
    cp -a -- "${venant_de[$rel]}/$rel" "$HOME/$rel"
  done
  for rel in "${fichiers[@]}"; do
    f="${venant_de[$rel]}/$rel"
    if [ -L "$f" ] || [ ! -f "$HOME/$rel" ]; then
      mettre_de_cote "$rel"   # un lien, un dossier ou un lien cassé : cp ne saurait pas le remplacer
    elif ! cmp -s -- "$f" "$HOME/$rel"; then
      # Copie du contenu, pas déplacement : cp écrit ensuite à travers un lien symbolique (stow), qui reste
      mkdir -p "$ECARTE/$(dirname "$rel")"
      cp -L --preserve=mode,timestamps -- "$HOME/$rel" "$ECARTE/$rel" || die "$(t "impossible de mettre de côté : ~/$rel ; restauration interrompue." "couldn't move aside: ~/$rel; restore stopped.")"
      ecartes=$((ecartes + 1))
    fi
    mkdir -p "$HOME/$(dirname "$rel")"
    cp -a -- "$f" "$HOME/$rel" || die "$(t "impossible de remettre : ~/$rel ; restauration interrompue." "couldn't put back: ~/$rel; restore stopped.")"
  done
  rmdir -- "$ECARTE" 2>/dev/null ||      # vide : rien n'a été mis de côté
    info "$(t "$ecartes élément(s) mis de côté (pas supprimés) : $ECARTE" "$ecartes item(s) moved aside (not deleted): $ECARTE")"
  # Anciennes barre et notifications masquées, réglages gsettings : remis, en finissant par la plus ancienne sauvegarde (les
  # valeurs d'avant l'installation)
  resume=""
  for ((i = ${#SAUVEGARDES[@]} - 1; i >= 0; i--)); do
    bk="${SAUVEGARDES[i]}/silencieux"
    [ ! -f "$bk/gsettings-avant.sh" ] || ! have gsettings || sh "$bk/gsettings-avant.sh" >/dev/null 2>&1 || true
    [ -f "$bk/resume.txt" ] || continue
    resume="$bk/resume.txt"
    while read -r s; do
      if systemctl --user unmask "$s" >/dev/null 2>&1; then ok "$(t "$s réactivé." "$s enabled again.")"
      else warn "$(t "$s encore bloqué. Dans ta session : systemctl --user unmask $s" "$s still blocked. In your session: systemctl --user unmask $s")"; fi
    done < <({ grep -oE 'systemctl --user unmask [a-z]+\.service' "$resume" || true; } | awk '{ print $4 }' | sort -u)
  done
  [ -z "$resume" ] || info "$(t "Le reste de ce que l'installation avait changé sans question, et comment revenir : $resume" "What else the install had changed without asking, and how to undo it: $resume")"
  for bk in "${SAUVEGARDES[@]}"; do
    [ ! -d "$bk/system" ] || warn "$(t "Fichiers système sauvegardés dans $bk/system : à remettre à la main avec sudo si besoin." "System files backed up in $bk/system: put them back by hand with sudo if needed.")"
  done
  if [ "${ORIGINE:-0}" = 1 ]; then
    printf 'apres %s\n' "${derniere##*/}" > "$STATE/origine"
  elif [ -n "$premiere" ]; then
    info "$(t "Pour revenir avant la toute première installation : $REPO/install.sh --restore --origine" "To go back to before the very first install: $REPO/install.sh --restore --origine")"
  fi
  ok "$(t "Fichiers restaurés. Ferme puis rouvre ta session." "Files restored. Log out and back in.")"
  exit 0
fi

# ── Une seule étape root facultative (--seulement) : même question, même contrôles que dans l'installation complète ────────────────
# Aucun paquet, aucun fichier du bureau, aucune autre question. Réponse par défaut non (étape sensible) : --oui ne l'accepte pas.
if [ "$MODE" = seulement ]; then
  OUI=0
  have sudo || die "$(t "sudo est absent." "sudo is missing.")"
  have cmp || die "$(t "commande manquante : cmp (paquet diffutils)" "missing command: cmp (diffutils package)")"
  case "$SEULEMENT" in
    killswitch) say "$(t "Assistant du kill switch VPN" "VPN kill switch helper")"; etape_killswitch_root ;;
    energie) say "$(t "Assistant des profils d'énergie" "Power profiles helper")"; etape_energie_root ;;
  esac
  exit 0
fi

# nc-maj : ne lancer ni les vérifications ni l'installation du bureau pour préparer la fenêtre.
if [ "$PREPARER_GTK" = 1 ]; then
  [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] && [ -r "$REPO/installeur/gtk.sh" ] || exit 1
  . "$REPO/installeur/gtk.sh"
  # Code 2 : ne pas relancer l'installation dans le terminal. Sans terminal, afficher seulement le diagnostic.
  if [ -t 0 ] && [ -t 1 ] && ! sans_tty; then (maj_verrou) || exit 2; fi
  installer_gtk maj && exit 0
  exit 1
fi

installeur_graphique() {
# ── --graphique : l'installeur GTK4 s'il est possible, sinon on continue ici, dans le terminal ───────────────────────────────────
if [ "$GRAPHIQUE" = 1 ]; then
  if [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] && [ -r "$REPO/installeur/gtk.sh" ]; then
    . "$REPO/installeur/gtk.sh"
    python="$(python_gtk)" || python=""
    if [ -z "$python" ] && installer_gtk; then
      python="$(python_gtk)" || python=""
    fi
    if [ -n "$python" ] && [ -f "$REPO/installeur/nc-installeur" ]; then
      args=(); for a in "$@"; do [ "$a" = --graphique ] || args+=("$a"); done
      exec "$python" "$REPO/installeur/nc-installeur" "${args[@]}"
    fi
  fi
  info "$(t "Installeur graphique indisponible : on continue dans le terminal." "Graphical installer unavailable: continuing in the terminal.")"
fi
}

verifications() {

# ── Vérifications ────────────────────────────────────────────────────────────
say "$(t "Vérifications" "Checks")"
# NixOS : le script n'installe rien ; les outils de la session doivent déjà être déclarés dans la configuration Nix
if [ "$FAMILY" = nixos ] && [ "$MODE" != files ]; then
  manque=(); for t in Hyprland hyprctl noctalia qs python3 jq kitty uwsm; do have "$t" || manque+=("$t"); done
  # Cherchés dans le PATH : le système, ou un environnement Nix de l'utilisateur (nix shell, nix profile)
  if [ ${#manque[@]} -gt 0 ]; then
    # Sans root (ni root ni groupe wheel, comme un poste partagé) : pas de configuration Nix à modifier
    if [ "$(id -u)" != 0 ] && [[ " $(id -nG 2>/dev/null) " != *" wheel "* ]]; then
      if [ "$MAJ" = 0 ] && [[ "$ADAPTATEUR_REV" =~ ^[0-9a-f]{40}$ ]] && have nix; then
        adaptateur="github:${NIXOS_LIEN#https://github.com/}/$ADAPTATEUR_REV#$ADAPTATEUR_APP"
        info "$(t "Possible sans root : lancer l'adaptateur communautaire (non officiel, pas tenu par nous) à la révision relue $ADAPTATEUR_REV, par nix run ($adaptateur). Rien n'est installé dans le système." "Possible without root: run the community adapter (unofficial, not maintained by us) at the reviewed revision $ADAPTATEUR_REV, with nix run ($adaptateur). Nothing is installed system-wide.")"
        # Réponse par défaut non, sans « sensible » : --oui ne l'accepte jamais
        if ask "$(t "Lancer ce code d'un dépôt communautaire ?" "Run this code from a community repository?")" n; then
          exec nix --extra-experimental-features 'nix-command flakes' run "$adaptateur"
        fi
      fi
      die "$(t "outils absents du PATH : ${manque[*]}. Sur NixOS sans root, ce script n'installe rien : fournis-les par un environnement Nix à toi (nix shell, nix profile), puis relance-le depuis cet environnement." "tools missing from PATH: ${manque[*]}. On NixOS without root, this script installs nothing: provide them through your own Nix environment (nix shell, nix profile), then run it again from that environment.")"
    fi
    die "$(t "outils absents du PATH : ${manque[*]}. Sur NixOS ce script n'installe rien : déclare-les dans ta configuration Nix, par exemple avec le module communautaire (non officiel) $NIXOS_LIEN" "tools missing from PATH: ${manque[*]}. On NixOS this script installs nothing: declare them in your Nix configuration, for example with the community (unofficial) module $NIXOS_LIEN")"
  fi
fi
# Outils de base du script : installés s'ils manquent (Debian neuf : jq et diffutils absents)
manque=(); for t in jq sed find cmp awk timeout; do have "$t" || manque+=("$t"); done
if [ ${#manque[@]} -gt 0 ] && [ "$FAMILY" != other ] && [ "$FAMILY" != nixos ] && [ "$MODE" != files ]; then
  info "$(t "Outils nécessaires au script : ${manque[*]}" "Tools the script needs: ${manque[*]}")"
  paquets=(); for t in "${manque[@]}"; do case "$t" in cmp) paquets+=(diffutils) ;; find) paquets+=(findutils) ;; awk) paquets+=(gawk) ;; timeout) paquets+=(coreutils) ;; *) paquets+=("$t") ;; esac; done
  sudo -v || die "$(t "authentification sudo impossible." "sudo authentication failed.")"
  if [ "$FAMILY" = debian ]; then apt_maj; fi
  pkg_install "${paquets[@]}" || die "$(t "installation des outils de vérification impossible." "could not install the checking tools.")"
fi
for t in jq sed find cmp awk timeout; do have "$t" || die "$(t "commande manquante : $t (installe-la avec le gestionnaire de paquets de ta distribution)" "missing command: $t (install it with your distribution's package manager)")"; done
# Python 3.8 ou plus, même en --files-only : les outils de la config s'en servent (capture_output, :=), et openSUSE
# Leap 15.6 n'a que Python 3.6. Absent : installé avec les paquets, sauf en --files-only (qui n'installe rien)
if have python3; then
  python3 -I -c 'import sys; sys.exit(sys.version_info < (3, 8))' 2>/dev/null || {
    pv="$(python3 -V 2>&1 | awk '{print $2}')"
    die "$(t "Python 3.8 ou plus est nécessaire (python3 est en $pv) : les outils de la config (nc-reglages, l'île, les mises à jour…) ne marcheraient pas. openSUSE Leap 15.6 n'a que Python 3.6 : il n'est pris en charge qu'en --files-only, avec un python3 plus récent." "Python 3.8 or later is required (python3 is $pv): the config's tools (nc-reglages, the island, updates…) wouldn't work. openSUSE Leap 15.6 only has Python 3.6: it is only supported with --files-only and a newer python3.")"; }
elif [ "$MODE" = files ]; then
  die "$(t "commande manquante : python3 (3.8 ou plus ; installe-la avec le gestionnaire de paquets de ta distribution)" "missing command: python3 (3.8 or later; install it with your distribution's package manager)")"
fi
# XDG_CONFIG_HOME ou XDG_STATE_HOME ailleurs que ~/.config et ~/.local/state : Noctalia (src/util/file_utils.h),
# Hyprland et l'île lisent leurs réglages là, mais l'installateur copie tout sous ~/.config et ~/.local/state. Pareil
# pour NOCTALIA_CONFIG_HOME et NOCTALIA_STATE_HOME, que Noctalia lit avant XDG_*. Pas pris en charge : averti sans
# bloquer. Vide ou absent : rien (comme Noctalia) ; ~ développé, barre finale ignorée.
xdg_net() {   # le dossier $1 résolu : ~ développé, liens suivis, barres finales retirées
  local v="$1"
  case "$v" in \~) v="$HOME" ;; \~/*) v="$HOME/${v#\~/}" ;; esac
  realpath -m -- "$v" 2>/dev/null && return
  while [ "$v" != / ] && [ "${v%/}" != "$v" ]; do v="${v%/}"; done
  printf '%s\n' "$v"
}
xdg_ailleurs() { [ -n "$1" ] && [ "$(xdg_net "$1")" != "$(xdg_net "$2")" ]; }   # VALEUR DOSSIER : ailleurs ?
if xdg_ailleurs "${XDG_CONFIG_HOME:-}" "$HOME/.config"; then
  warn "$(t "Ton XDG_CONFIG_HOME pointe ailleurs ($XDG_CONFIG_HOME) : noctalia-config s'installe dans ~/.config, que Noctalia, Hyprland et l'île ne liront pas ; ce cas n'est pas pris en charge." "Your XDG_CONFIG_HOME points elsewhere ($XDG_CONFIG_HOME): noctalia-config installs into ~/.config, which Noctalia, Hyprland and the island won't read; this setup is not supported.")"
fi
if xdg_ailleurs "${XDG_STATE_HOME:-}" "$HOME/.local/state"; then
  warn "$(t "Ton XDG_STATE_HOME pointe ailleurs ($XDG_STATE_HOME) : noctalia-config s'installe dans ~/.local/state, que Noctalia ne lira pas ; ce cas n'est pas pris en charge." "Your XDG_STATE_HOME points elsewhere ($XDG_STATE_HOME): noctalia-config installs into ~/.local/state, which Noctalia won't read; this setup is not supported.")"
fi
if xdg_ailleurs "${NOCTALIA_CONFIG_HOME:-}" "$HOME/.config"; then
  warn "$(t "Ton NOCTALIA_CONFIG_HOME pointe ailleurs ($NOCTALIA_CONFIG_HOME) : noctalia-config s'installe dans ~/.config, que Noctalia ne lira pas ; ce cas n'est pas pris en charge." "Your NOCTALIA_CONFIG_HOME points elsewhere ($NOCTALIA_CONFIG_HOME): noctalia-config installs into ~/.config, which Noctalia won't read; this setup is not supported.")"
fi
if xdg_ailleurs "${NOCTALIA_STATE_HOME:-}" "$HOME/.local/state"; then
  warn "$(t "Ton NOCTALIA_STATE_HOME pointe ailleurs ($NOCTALIA_STATE_HOME) : noctalia-config s'installe dans ~/.local/state, que Noctalia ne lira pas ; ce cas n'est pas pris en charge." "Your NOCTALIA_STATE_HOME points elsewhere ($NOCTALIA_STATE_HOME): noctalia-config installs into ~/.local/state, which Noctalia won't read; this setup is not supported.")"
fi
info "$(t "Distribution : ${OSNAME:-inconnue} (famille : $FAMILY)" "Distribution: ${OSNAME:-unknown} (family: $FAMILY)")"

LAPTOP=0; ls -d /sys/class/power_supply/BAT* >/dev/null 2>&1 && LAPTOP=1
# Première installation sur ce PC : quelques choix au début (assistant, étape 4)
PREMIERE=0; [ -e "$HOME/.config/nc/depot" ] || [ -e "$HOME/.config/nc/reglages.conf" ] || PREMIERE=1
NVIDIA=0; OTHER_GPU=0
for d in /sys/bus/pci/devices/*; do
  [[ $(cat "$d/class" 2>/dev/null) == 0x03* ]] || continue
  if [ "$(cat "$d/vendor" 2>/dev/null)" = 0x10de ]; then NVIDIA=1; else OTHER_GPU=1; fi
done
HYBRID=$((NVIDIA && OTHER_GPU))
# Faut-il proposer de couper nvidia-persistenced (étape 5e) ? Ce service des paquets NVIDIA (Arch, Fedora, Debian)
# garde la carte initialisée, donc allumée (environ 5 W) même quand rien ne s'en sert. Seulement sur un portable
# hybride : batterie, NVIDIA et carte intégrée (nc_pc_hybride), écran interne sur la carte intégrée (nc-gpu-mode
# actuel : hybride). Jamais sur un PC fixe, ni en mode Dédiée (écran interne sur la NVIDIA, interrupteur MUX).
# NC_SYSFS, NC_EGL_DIR : pour les tests (tests/test_rtx_veille.py), comme nc-gpu-regle.
persistenced_a_proposer() {
  ls -d "${NC_SYSFS:-/sys}"/class/power_supply/BAT* >/dev/null 2>&1 || return 1
  ( . "$REPO/home/.local/bin/nc-gpu-regle" && nc_pc_hybride ) || return 1
  [ "$(bash "$REPO/home/.local/bin/nc-gpu-mode" actuel 2>/dev/null)" = hybride ] || return 1
  [ "$(systemctl is-enabled nvidia-persistenced 2>/dev/null)" = enabled ]
}
info "$(t "Portable : $([ $LAPTOP = 1 ] && echo oui || echo non) · Carte NVIDIA : $([ $NVIDIA = 1 ] && { [ $HYBRID = 1 ] && echo "oui (hybride)" || echo oui; } || echo non)" "Laptop: $([ $LAPTOP = 1 ] && echo yes || echo no) · NVIDIA card: $([ $NVIDIA = 1 ] && { [ $HYBRID = 1 ] && echo "yes (hybrid)" || echo yes; } || echo no)")"

hypr_bin() { command -v Hyprland 2>/dev/null || command -v hyprland 2>/dev/null || true; }
hypr_version() {
  local b="${1:-}" v=""
  [ -n "$b" ] || b="$(hypr_bin)"
  # Numéro qui suit « Hyprland » (ou « Tag: v… ») : la suite de --version liste aussi les bibliothèques (0.5.1…)
  [ -n "$b" ] && v="$(sonder 5s 'Hyprland --version' "$b" --version | grep -oE '^Hyprland v?[0-9]+\.[0-9]+\.[0-9]+|^Tag: v[0-9]+\.[0-9]+\.[0-9]+' |
    head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' || true)"
  if [ -z "$v" ]; then   # repli : version du paquet (la commande peut échouer sans écran)
    case "$FAMILY" in
      arch) v="$(sonder 5s 'pacman -Q hyprland' pacman -Q hyprland | awk '{print $2}' || true)" ;;
      fedora|suse) v="$(sonder 5s 'rpm -q hyprland' rpm -q --qf '%{VERSION}' hyprland || true)" ;;
      debian) v="$(sonder 5s 'dpkg-query hyprland' dpkg-query -W -f='${Version}' hyprland || true)" ;;
    esac
    v="$(echo "$v" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)"
  fi
  echo "$v"
}

if [ "$MODE" != files ]; then
  # Fedora : Noctalia v5 n'est dans les dépôts qu'à partir de Fedora 44 ; vérifié avant de toucher à quoi que ce soit
  if [ "$FAMILY" = fedora ] && ! have noctalia; then
    if [ "$OSID" != fedora ] && [ "$OSID" != nobara ]; then
      die "$(t "$OSNAME n'a pas Noctalia v5 dans ses dépôts : installe-le toi-même ($NOCT_DOCS) puis relance." "$OSNAME doesn't have Noctalia v5 in its repositories: install it yourself ($NOCT_DOCS), then run this again.")"
    elif [ "${OSVER%%.*}" -lt 44 ] 2>/dev/null; then
      if [ "$OSID" = nobara ]; then
        die "$(t "Nobara $OSVER n'a pas Noctalia v5 : il faut Nobara 44 ou plus (basé sur Fedora 44)." "Nobara $OSVER doesn't have Noctalia v5: Nobara 44 or later is required (based on Fedora 44).")"
      fi
      die "$(t "Fedora $OSVER n'a pas Noctalia v5 : il faut Fedora 44 ou plus (sudo dnf system-upgrade download --releasever=44)." "Fedora $OSVER doesn't have Noctalia v5: Fedora 44 or later is required (sudo dnf system-upgrade download --releasever=44).")"
    fi
  fi
  [ "$FAMILY" != other ] || have Hyprland || die "$(t "distribution non gérée par l'installateur. Installe Hyprland (0.55 ou plus) et Noctalia v5 ($NOCT_DOCS), puis relance." "distribution not supported by the installer. Install Hyprland (0.55 or later) and Noctalia v5 ($NOCT_DOCS), then run this again.")"

  # Hyprland (Debian 13 : depuis trixie-backports, avec sa veille, son portail et uwsm)
  info "$(t "Vérification de la version de Hyprland…" "Checking the Hyprland version…")"
  hv="$(hypr_version)"
  if [ -z "$(hypr_bin)" ] || { [ -n "$hv" ] && ! ver_ge "$hv" "$HYPR_MIN"; }; then
    if [ -z "$(hypr_bin)" ]; then info "$(t "Hyprland n'est pas installé." "Hyprland is not installed.")"; else info "$(t "Hyprland $hv est trop ancien (0.55 ou plus)." "Hyprland $hv is too old (0.55 or later needed).")"; fi
    [ "$FAMILY" != nixos ] || die "$(t "Sur NixOS, Hyprland 0.55 ou plus se déclare dans ta configuration Nix ; rien n'est installé ici." "On NixOS, Hyprland 0.55 or later is declared in your Nix configuration; nothing is installed here.")"
    ask "$(t "L'installer maintenant ?" "Install it now?")" o || die "$(t "Hyprland 0.55 ou plus est nécessaire." "Hyprland 0.55 or later is required.")"
    dv=""
    if [ "$FAMILY" = fedora ]; then
      info "$(t "Recherche de Hyprland dans DNF (30 s maximum)…" "Checking Hyprland in DNF (30 s maximum)…")"
      dv="$(sonder 30s 'DNF repoquery hyprland' dnf -q repoquery --latest-limit=1 --qf '%{version}\n' hyprland | tail -1)" ||
        die "$(t "DNF n'a pas pu consulter les dépôts. Vérifie le réseau et les dépôts, puis relance ; aucun COPR ajouté." "DNF could not query repositories. Check the network and repositories, then retry; no COPR was added.")"
    fi
    if [ "$OSID" = debian ] && [ "$OSCODE" = trixie ]; then
      bpo_on || die "$(t "sans trixie-backports, Debian 13 n'a pas Hyprland 0.55 : relance et réponds oui, ou installe-le toi-même." "without trixie-backports, Debian 13 doesn't have Hyprland 0.55: run this again and answer yes, or install it yourself.")"
      bpo_install hyprland hypridle xdg-desktop-portal-hyprland uwsm || die "$(t "installation de Hyprland impossible depuis trixie-backports." "couldn't install Hyprland from trixie-backports.")"
    elif [ "$FAMILY" = fedora ] && { [ -z "$dv" ] || ! ver_ge "$dv" "$HYPR_MIN"; }; then
      # Fedora : pas de Hyprland récent dans les dépôts officiels (ni dans l'ancien COPR solopasha, abandonné) ;
      # dépôt communautaire (COPR) le plus suivi, à jour
      info "$(t "Pas de Hyprland 0.55 ou plus dans les dépôts de Fedora : dépôt communautaire COPR sdegler/hyprland" "No Hyprland 0.55 or later in Fedora's repositories: community COPR repository sdegler/hyprland")"
      info "  https://copr.fedorainfracloud.org/coprs/sdegler/hyprland/"
      avertir_depot_tiers "COPR sdegler/hyprland" "dnf -y copr enable"
      ask "$(t "Activer ce dépôt et installer Hyprland ?" "Enable this repository and install Hyprland?")" o || die "$(t "Hyprland 0.55 ou plus est nécessaire." "Hyprland 0.55 or later is required.")"
      if have dnf5; then pkg_try dnf5-plugins; else pkg_try dnf-plugins-core; fi   # commande « dnf copr »
      sudo dnf -y copr disable solopasha/hyprland >/dev/null 2>&1 || true
      sudo dnf -y copr enable sdegler/hyprland || die "$(t "activation du dépôt sdegler/hyprland impossible (paquet dnf5-plugins ?)." "couldn't enable the sdegler/hyprland repository (dnf5-plugins package?).")"
      sudo dnf install -y --refresh hyprland hypridle xdg-desktop-portal-hyprland uwsm ||
        die "$(t "installation de Hyprland impossible depuis sdegler/hyprland." "couldn't install Hyprland from sdegler/hyprland.")"
    else
      pkg_install hyprland || die "$(t "installation de Hyprland impossible : installe-le toi-même puis relance." "couldn't install Hyprland: install it yourself, then run this again.")"
    fi
  fi
  if [ "$OSID" = debian ] && [ "$OSCODE" = trixie ]; then
    bpo_need=(); for p in hypridle xdg-desktop-portal-hyprland uwsm; do pkg_installed "$p" || bpo_need+=("$p"); done
    [ ${#bpo_need[@]} -eq 0 ] || { bpo_on && bpo_install "${bpo_need[@]}"; } || warn "$(t "Non installés depuis trixie-backports : ${bpo_need[*]}" "Not installed from trixie-backports: ${bpo_need[*]}")"
  fi
  # Plusieurs Hyprland installés (paquet, compilation à la main, mise à jour faite à la main…) : c'est le premier du
  # PATH qui démarre. S'il est trop ancien alors qu'un autre est assez récent, les anciens qui passent devant sont mis
  # de côté (déplacés dans /usr/local/nc-ancien-hyprland, rien n'est supprimé ; jamais un fichier d'un paquet)
  hypr_tous() {
    { type -aP Hyprland hyprland 2>/dev/null; for d in /usr/local/bin /usr/bin "$HOME/.local/bin" /opt/hyprland/bin; do
        for n in Hyprland hyprland; do [ -x "$d/$n" ] && echo "$d/$n"; done; done; } | awk '!vu[$0]++'
  }
  du_paquet() {
    case "$FAMILY" in
      debian) dpkg-query -S "$(readlink -f "$1")" >/dev/null 2>&1 || dpkg-query -S "$1" >/dev/null 2>&1 ;;
      arch) pacman -Qo "$1" >/dev/null 2>&1 ;; fedora|suse) rpm -qf "$1" >/dev/null 2>&1 ;; *) false ;;
    esac
  }
  hb="$(hypr_bin)"; hv="$(hypr_version)"
  if [ -n "$hb" ] && ! ver_ge "${hv:-0}" "$HYPR_MIN"; then
    meilleur=""; mv_=""
    while read -r b; do
      v="$(hypr_version "$b")"
      [ -n "$v" ] && ver_ge "$v" "$HYPR_MIN" && { [ -z "$mv_" ] || ! ver_ge "$mv_" "$v"; } && { meilleur="$b"; mv_="$v"; }
    done < <(hypr_tous)
    if [ -n "$meilleur" ]; then
      info "$(t "Plusieurs Hyprland sont installés : $hb ($hv) démarre, alors que $meilleur ($mv_) est assez récent." "Several Hyprland builds are installed: $hb ($hv) starts, while $meilleur ($mv_) is recent enough.")"
      gener=(); while read -r b; do
        [ "$b" = "$meilleur" ] && break
        if du_paquet "$b"; then warn "$(t "$b vient d'un paquet de ta distribution : désinstalle ce paquet ou mets-le à jour." "$b comes from one of your distribution's packages: uninstall that package or update it.")"
        else gener+=("$b"); fi
      done < <(type -aP Hyprland hyprland 2>/dev/null | awk '!vu[$0]++')
      if [ ${#gener[@]} -gt 0 ] && ask "$(t "Mettre de côté les anciens (${gener[*]}) dans /usr/local/nc-ancien-hyprland (rien n'est supprimé) ?" "Move the old ones (${gener[*]}) aside to /usr/local/nc-ancien-hyprland (nothing is deleted)?")" o; then
        cote=/usr/local/nc-ancien-hyprland
        for b in "${gener[@]}"; do
          d="$(dirname "$b")"
          for f in "$d"/Hyprland "$d"/hyprland "$d"/hyprctl "$d"/hyprpm; do
            [ -e "$f" ] || continue
            sudo mkdir -p "$cote$d" && sudo mv "$f" "$cote$f" && info "  $f → $cote$f"
          done
          case "$d" in
            /usr/local/*) for f in /usr/local/share/wayland-sessions/hyprland*.desktop; do
                [ -e "$f" ] && sudo mkdir -p "$cote$(dirname "$f")" && sudo mv "$f" "$cote$f" && info "  $f → $cote$f"; done ;;
          esac
        done
        hash -r
        ok "$(t "Anciens Hyprland mis de côté : $meilleur ($mv_) sera utilisé. Pour les remettre : sudo cp -a $cote/. / " "Old Hyprland builds moved aside: $meilleur ($mv_) will be used. To put them back: sudo cp -a $cote/. / ")"
      fi
    fi
  fi
  hv="$(hypr_version)"
  [ -n "$hv" ] || die "$(t "version de Hyprland introuvable." "Hyprland version not found.")"
  if ! ver_ge "$hv" "$HYPR_MIN"; then
    # Diagnostic : d'où vient ce Hyprland, et que faire selon la distribution
    warn "$(t "Hyprland $hv ($(hypr_bin)) est trop ancien : cette config utilise le format Lua de Hyprland 0.55 ou plus." "Hyprland $hv ($(hypr_bin)) is too old: this config uses the Lua format of Hyprland 0.55 or later.")"
    case "$FAMILY:$OSID:$OSCODE" in
      debian:debian:trixie)
        info "$(t "Versions disponibles :" "Available versions:")"; apt-cache policy hyprland 2>/dev/null | sed -n '1,12p' | sed 's/^/     /'
        info "$(t "Mise à jour à la main : sudo apt install -t trixie-backports hyprland hypridle xdg-desktop-portal-hyprland uwsm" "Update by hand: sudo apt install -t trixie-backports hyprland hypridle xdg-desktop-portal-hyprland uwsm")" ;;
      debian:debian:*) info "$(t "Debian $OSCODE n'a pas Hyprland 0.55 : il faut Debian 13 (trixie) ou plus récent." "Debian $OSCODE doesn't have Hyprland 0.55: Debian 13 (trixie) or newer is required.")" ;;
      debian:*) info "$(t "$OSNAME n'a pas encore Hyprland 0.55 dans ses dépôts : installe-le autrement (https://wiki.hypr.land/Getting-Started/Installation/)." "$OSNAME doesn't have Hyprland 0.55 in its repositories yet: install it another way (https://wiki.hypr.land/Getting-Started/Installation/).")" ;;
      fedora:*) info "$(t "Mise à jour à la main : sudo dnf copr enable sdegler/hyprland && sudo dnf upgrade --refresh hyprland" "Update by hand: sudo dnf copr enable sdegler/hyprland && sudo dnf upgrade --refresh hyprland")" ;;
    esac
    case "$(hypr_bin)" in /usr/local/*|"$HOME"/*) info "$(t "Ce Hyprland a été installé à la main ($(hypr_bin)) et passe avant celui de ta distribution : supprime-le ou mets-le à jour." "This Hyprland was installed by hand ($(hypr_bin)) and takes precedence over your distribution's: remove it or update it.")" ;; esac
    die "$(t "Hyprland 0.55 ou plus est nécessaire." "Hyprland 0.55 or later is required.")"
  fi

  # Noctalia v5
  if ! have noctalia; then
    say "$(t "Installation de Noctalia v5" "Installing Noctalia v5")"
    case "$FAMILY" in
      arch) pacman_s noctalia ;;
      fedora) sudo dnf install -y noctalia ;;
      suse)
        case "$OSID" in
          opensuse-tumbleweed) rp=openSUSE_Tumbleweed ;;
          opensuse-slowroll) rp=openSUSE_Slowroll ;;
          *) rp="" ;;
        esac
        [ -n "$rp" ] || die "$(t "version d'openSUSE non gérée : suis $NOCT_DOCS puis relance." "unsupported openSUSE version: follow $NOCT_DOCS, then run this again.")"
        url="https://download.opensuse.org/repositories/home:neifua:Noctalia/$rp/home:neifua:Noctalia.repo"
        info "$(t "Noctalia n'est pas dans les dépôts d'openSUSE : dépôt tiers indiqué par la documentation officielle :" "Noctalia isn't in openSUSE's repositories: third-party repository given by the official documentation:")"
        info "$url"
        avertir_depot_tiers "$url" "zypper --gpg-auto-import-keys"
        ask "$(t "Ajouter ce dépôt et installer Noctalia ?" "Add this repository and install Noctalia?")" o || die "$(t "Noctalia v5 est nécessaire : $NOCT_DOCS" "Noctalia v5 is required: $NOCT_DOCS")"
        sudo zypper --non-interactive addrepo --refresh --name noctalia-v5 "$url" && sudo zypper --non-interactive --gpg-auto-import-keys refresh && sudo zypper --non-interactive install noctalia ;;
      debian)
        case "$OSCODE" in
          trixie) src=noctalia-trixie.sources; suites="trixie/ trixie-backports/" ;;
          resolute) src=noctalia-resolute.sources; suites="resolute/ resolute-backports/" ;;
          sid|"") [ "$OSID" = debian ] && { src=noctalia-unstable.sources; suites="unstable/"; } || src="" ;;
          *) src="" ;;
        esac
        [ -n "$src" ] || die "$(t "version de ${OSID:-Debian} non gérée par l'installateur (Debian 13, Debian Sid, Ubuntu 26.04) : suis $NOCT_DOCS puis relance." "${OSID:-Debian} version not supported by the installer (Debian 13, Debian Sid, Ubuntu 26.04): follow $NOCT_DOCS, then run this again.")"
        info "$(t "Noctalia n'est pas dans les dépôts de ta distribution : dépôt officiel indiqué par la documentation :" "Noctalia isn't in your distribution's repositories: official repository given by the documentation:")"
        info "$(t "  clé : https://pkg.noctalia.dev/deb/nickh-archive-keyring.gpg" "  key: https://pkg.noctalia.dev/deb/nickh-archive-keyring.gpg")"
        info "$(t "  dépôt : https://pkg.noctalia.dev/deb/ ($suites)" "  repository: https://pkg.noctalia.dev/deb/ ($suites)")"
        ask "$(t "Ajouter ce dépôt et installer Noctalia ?" "Add this repository and install Noctalia?")" o || die "$(t "Noctalia v5 est nécessaire : $NOCT_DOCS" "Noctalia v5 is required: $NOCT_DOCS")"
        have wget || sudo apt-get $APT_OPT install -y wget
        have gpg || pkg_install gnupg
        info "$(t "  empreinte attendue de la clé : $NOCT_DEB_EMPREINTE" "  expected key fingerprint: $NOCT_DEB_EMPREINTE")"
        kd="$(mktemp -d)"
        if ! wget -q --tries=3 --timeout=30 -O "$kd/cle.gpg" https://pkg.noctalia.dev/deb/nickh-archive-keyring.gpg; then
          rm -rf "$kd"; die "$(t "téléchargement de la clé du dépôt Noctalia impossible : $NOCT_DOCS" "couldn't download the Noctalia repository key: $NOCT_DOCS")"
        fi
        # Clé vérifiée AVANT d'être installée ; c'est ce fichier-là, vérifié, qui est copié (jamais retéléchargé)
        if ! verifier_empreinte_cle "$kd/cle.gpg" "$NOCT_DEB_EMPREINTE"; then
          rm -rf "$kd"; die "$(t "la clé du dépôt Noctalia ne correspond pas à celle attendue : installation arrêtée, rien n'a été ajouté à apt." "the Noctalia repository key isn't the expected one: installation stopped, nothing was added to apt.")"
        fi
        source_noctalia "$suites" > "$kd/$src"
        sudo install -Dm0644 "$kd/cle.gpg" "$NOCT_DEB_CLE" && sudo install -Dm0644 "$kd/$src" "/etc/apt/sources.list.d/$src"; rm -rf "$kd"
        APT_A_JOUR=0; apt_maj || true
        # Debian 13 : ce dépôt est construit pour trixie-backports (comme Hyprland 0.55) : mêmes versions des bibliothèques
        if [ "$OSCODE" = trixie ]; then { bpo_on && bpo_install noctalia; } || true; else pkg_install noctalia || true; fi ;;
    esac
    have noctalia || die "$(t "Noctalia v5 n'a pas pu être installé : $NOCT_DOCS" "Noctalia v5 couldn't be installed: $NOCT_DOCS")"
  fi
  if [ "$FAMILY" = arch ] && pkg_installed noctalia-shell; then
    warn "$(t "L'ancienne Noctalia v4 (noctalia-shell) est installée. Cette config utilise la v5 : le service « noctalia » de ta session lancera la v5." "The old Noctalia v4 (noctalia-shell) is installed. This config uses v5: your session's “noctalia” service will start v5.")"
    warn "$(t "Tu pourras désinstaller la v4 ensuite : sudo pacman -Rns noctalia-shell" "You can uninstall v4 afterwards: sudo pacman -Rns noctalia-shell")"
  fi
  info "$(t "Vérification de la version de Noctalia (5 s maximum)…" "Checking the Noctalia version (5 s maximum)…")"
  nv="$(sonder 5s 'noctalia --version' noctalia --version | head -1 || true)"
  [ -n "$nv" ] || warn "$(t "Noctalia est présent mais sa version ne répond pas ; poursuite des autres vérifications." "Noctalia is present but its version is unavailable; continuing the other checks.")"
  ok "Hyprland $hv · Noctalia (${nv:-$(t 'version inconnue' 'unknown version')})"
fi
}

dmi() { cat "/sys/class/dmi/id/$1" 2>/dev/null || true; }
ver_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]; }   # ver_ge A B : A >= B
qs_ver() { qs --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1; }

detecter_configuration() {

# ── Écran ────────────────────────────────────────────────────────────────────
# Écran principal : l'écran interne d'un portable (eDP), sinon le premier branché.
# Sa définition (pixels), sa taille physique (mm), puis l'échelle que choisira la config (nc/ecrans.lua : mêmes
# seuils que Hyprland, sans descendre sous 1600 x 900 points) et donc sa taille « logique » en points.
info "$(t "Détection des écrans…" "Detecting displays…")"
MON=""; PXW=0; PXH=0; MMW=0; MMH=0
if have jq && have hyprctl &&
   mj="$(sonder 5s 'hyprctl monitors' hyprctl monitors all -j)"; then
  mj="$(jq -c '([.[] | select(.name | startswith("eDP"))][0]) // .[0] // empty' <<<"$mj" 2>/dev/null || true)"
  if [ -n "$mj" ]; then
    MON="$(jq -r .name <<<"$mj")"
    read -r PXW PXH < <(jq -r '[.availableModes[]? | capture("^(?<w>[0-9]+)x(?<h>[0-9]+)@") | {w: (.w|tonumber), h: (.h|tonumber)}]
      + [{w: .width, h: .height}] | max_by(.w * .h) | "\(.w) \(.h)"' <<<"$mj")
    MMW="$(jq -r '.physicalWidth // 0' <<<"$mj")"; MMH="$(jq -r '.physicalHeight // 0' <<<"$mj")"
  fi
fi
if [ -z "$MON" ]; then   # pas de session Hyprland : lecture directe des écrans branchés
  for s in /sys/class/drm/card*-*/status; do
    [ -r "$s" ] && [ "$(cat "$s")" = connected ] || continue
    c="$(dirname "$s")"; n="$(basename "$c")"; n="${n#card*-}"
    case "$n" in eDP*) ;; *) [ -n "$MON" ] && continue ;; esac
    MON="$n"
    read -r PXW PXH < <(awk -Fx '{ if ($1 * $2 > w * h) { w = $1; h = $2 } } END { print w + 0, h + 0 }' "$c/modes" 2>/dev/null)
    # Taille physique : octets 21 et 22 de l'EDID (en cm)
    if [ -r "$c/edid" ] && [ "$(stat -c %s "$c/edid")" -ge 23 ]; then
      read -r MMW MMH < <(od -An -tu1 -j21 -N2 "$c/edid" | awk '{ print $1 * 10, $2 * 10 }')
    fi
    case "$n" in eDP*) break ;; esac
  done
fi
MON="${MON:-eDP-1}"; [ "${PXW:-0}" -gt 0 ] || { PXW=1920; PXH=1080; }
read -r SCALE LW LH < <(awk -v w="$PXW" -v h="$PXH" -v pw="${MMW:-0}" -v ph="${MMH:-0}" 'BEGIN {
  voulu = 1
  if (pw > 0 && ph > 0) { ppp = sqrt(w*w + h*h) / (sqrt(pw*pw + ph*ph) / 25.4); if (ppp > 200) voulu = 2; else if (ppp > 140) voulu = 1.5 }
  plafond = w / 1600; if (h / 900 < plafond) plafond = h / 900; if (plafond < 1) plafond = 1
  if (voulu > plafond) voulu = plafond; if (voulu < 1) voulu = 1
  base = int(voulu * 120 + 0.5); best = 120; found = 0
  for (i = 0; i <= 120 && !found; i++) for (j = 0; j < 2 && !found; j++) {
    k = (j == 0) ? base + i : base - i
    if (k >= 120 && k / 120 <= plafond + 1e-9 && (w * 120) % k == 0 && (h * 120) % k == 0) { best = k; found = 1 }
  }
  printf "%.4g %d %d\n", best / 120, w * 120 / best, h * 120 / best }')
LCX="$(awk -v w="$LW" 'BEGIN{printf "%.1f", w/2}')"
LCY1="$(awk -v h="$LH" 'BEGIN{printf "%.1f", h*0.30}')"; LCY2="$(awk -v h="$LH" 'BEGIN{printf "%.1f", h*0.405}')"
LCY3="$(awk -v h="$LH" 'BEGIN{printf "%.1f", h*0.64}')";  LCY4="$(awk -v h="$LH" 'BEGIN{printf "%.1f", h*0.86}')"
LCY5="$(awk -v h="$LH" 'BEGIN{printf "%.1f", h*0.93}')"
ok "$(t "Écran principal : $MON, ${PXW}x${PXH} pixels, échelle $SCALE (${LW}x${LH} points)" "Main display: $MON, ${PXW}x${PXH} pixels, scale $SCALE (${LW}x${LH} points)")"

# Clavier : disposition du système ; bascule Super+Espace seulement s'il y en a plusieurs.
# Sources, dans l'ordre : localectl (X11), /etc/default/keyboard (Debian), clavier de la console (« fr-latin1 » -> fr),
# pays de la langue (fr_FR -> fr). Chaque nom est vérifié dans la liste officielle des dispositions (xkb) :
# « n/a » ou un nom inconnu donnerait « invalid keyboard layout » dans Hyprland.
XKB_LST=/usr/share/X11/xkb/rules/evdev.lst
kb_valide() { # kb_valide "fr,us" : vrai si chaque disposition existe
  local l
  [ -n "$1" ] || return 1
  [ -r "$XKB_LST" ] || { [[ "$1" =~ ^[a-z]{2,3}(,[a-z]{2,3})*$ ]]; return; }
  for l in ${1//,/ }; do
    awk -v l="$l" '/^! layout/{f=1;next} /^!/{f=0} f && $1==l {t=1} END{exit !t}' "$XKB_LST" || return 1
  done
}
kb_variante_valide() { # kb_variante_valide "fr,us" ",intl" : vrai si chaque variante existe pour sa disposition (vide = rien)
  local -a la va; local i
  IFS=, read -r -a la <<<"$1"; IFS=, read -r -a va <<<"$2"
  [[ "$2" =~ ^[A-Za-z0-9_-]*(,[A-Za-z0-9_-]*)*$ ]] || return 1
  [ "${#va[@]}" -le "${#la[@]}" ] || return 1
  [ -r "$XKB_LST" ] || return 0
  for i in "${!va[@]}"; do
    [ -n "${va[$i]}" ] || continue
    awk -v l="${la[$i]}" -v v="${va[$i]}" '/^! variant/{f=1;next} /^!/{f=0} f && $1==v && $2==l":" {t=1} END{exit !t}' "$XKB_LST" || return 1
  done
}
kb_options_valides() { # kb_options_valides "ctrl:nocaps,compose:rctrl" : vrai si chaque option existe
  local o
  [[ "$1" =~ ^[A-Za-z0-9_:-]+(,[A-Za-z0-9_:-]+)*$ ]] || return 1
  [ -r "$XKB_LST" ] || return 0
  for o in ${1//,/ }; do
    awk -v o="$o" '/^! option/{f=1;next} /^!/{f=0} f && $1==o {t=1} END{exit !t}' "$XKB_LST" || return 1
  done
}
# Variante (bépo, intl…) et options (ctrl:nocaps…) : de la même source que la disposition retenue, sinon perdues
kb_cle() { # kb_cle FICHIER CLE : valeur de CLE=… dans un fichier (guillemets retirés)
  sed -n "s/^$2=\"\{0,1\}\([^\"]*\)\"\{0,1\}.*/\1/p" "$1" 2>/dev/null | head -1 || true
}
KBL=""; KBV=""; KBO=""
info "$(t "Détection du clavier…" "Detecting keyboard…")"
lc_etat="$(sonder 5s 'localectl status' localectl status || true)"
# Chaque source : disposition, variante, options (les deux dernières vides pour la console et la langue)
kb_src_lc="$(sed -n 's/.*X11 Layout: *//p' <<<"$lc_etat" | head -1)"
kb_src_deb="$(kb_cle /etc/default/keyboard XKBLAYOUT)"
kb_src_vc="$(kb_cle /etc/vconsole.conf XKBLAYOUT)"
for kbi in 1 2 3 4 5; do
  kv=""; ko=""
  case $kbi in
    1) kb="$kb_src_lc"
       kv="$(sed -n 's/.*X11 Variant: *//p' <<<"$lc_etat" | head -1)"; ko="$(sed -n 's/.*X11 Options: *//p' <<<"$lc_etat" | head -1)" ;;
    2) kb="$kb_src_deb"; kv="$(kb_cle /etc/default/keyboard XKBVARIANT)"; ko="$(kb_cle /etc/default/keyboard XKBOPTIONS)" ;;
    3) kb="$kb_src_vc"; kv="$(kb_cle /etc/vconsole.conf XKBVARIANT)"; ko="$(kb_cle /etc/vconsole.conf XKBOPTIONS)" ;;
    4) kb="$(sed -n 's/.*VC Keymap: *//p' <<<"$lc_etat" | head -1 | sed -E 's/[-_].*//')" ;;
    5) kb="$(echo "${LANG:-}" | sed -nE 's/^[a-z]+_([A-Z]{2}).*/\1/p' | tr '[:upper:]' '[:lower:]')" ;;
  esac
  kb="$(echo "$kb" | tr -d ' ')"; kv="$(echo "$kv" | tr -d ' ')"; ko="$(echo "$ko" | tr -d ' ')"
  [ "$kv" = "n/a" ] && kv=""; [ "$ko" = "n/a" ] && ko=""
  if kb_valide "$kb"; then
    KBL="$kb"
    # Une variante ou une option inconnue donnerait une erreur dans Hyprland : on les laisse de côté
    if [ -n "$kv" ] && kb_variante_valide "$kb" "$kv"; then KBV="$kv"; fi
    if [ -n "$ko" ] && kb_options_valides "$ko"; then KBO="$ko"; fi
    break
  fi
done
KBL="${KBL:-us}"
case "$KBL" in *,*) case "$KBO" in *grp:*) ;; *) KBO="${KBO:+$KBO,}grp:win_space_toggle" ;; esac ;; esac
ok "$(t "Clavier : $KBL${KBV:+ ($KBV)}" "Keyboard: $KBL${KBV:+ ($KBV)}")"
# Navigateur par défaut (épinglé dans la recherche et le dock)
info "$(t "Détection du navigateur par défaut…" "Detecting default browser…")"
BROWSER="$(sonder 5s 'xdg-settings' xdg-settings get default-web-browser | sed 's/\.desktop$//' | head -1 || true)"
BROWSER="${BROWSER:-firefox}"
ok "$(t "Navigateur : $BROWSER" "Browser: $BROWSER")"
# Langue (écran de connexion)
LOCALE="$(echo "${LANG:-en_US.UTF-8}" | sed -E 's/[.@].*$//')"; [ -n "$LOCALE" ] || LOCALE=en_US
# Demandes de mot de passe (polkit) : l'agent de KDE s'il est installé, sinon celui de Noctalia
POLKIT=true; KDE_POLKIT=0
info "$(t "Vérification de l’agent polkit…" "Checking the polkit agent…")"
# list-unit-files, pas « cat » : « cat » réussit aussi avec le seul dossier .service.d du dépôt (nc-apres-session.conf), et
# l'agent de Noctalia serait coupé dès le 2e passage alors qu'aucun agent KDE n'est installé
if [ -n "$(sonder 5s 'systemctl polkit' systemctl --user list-unit-files plasma-polkit-agent.service --no-legend)" ]; then POLKIT=false; KDE_POLKIT=1; fi
}

# L'aperçu et la copie prennent les mêmes entrées. Les paquets et polices peuvent changer
# la détection : le plan est refait avant de toucher aux fichiers de la session.
ile_modules() {
  have qs && ver_ge "$(qs_ver || true)" 0.3 &&
    TMPDIR=/tmp XDG_CONFIG_HOME=/dev/null XDG_DATA_HOME=/dev/null XDG_STATE_HOME=/dev/null bash "$REPO/home/.local/bin/nc-qs-capture" --modules
}
ile_police() {
  POLICE_ICONES="$HOME/.local/share/fonts/MaterialSymbolsRounded.ttf"
  if [ "$FAMILY" = nixos ] && [ ! -s "$POLICE_ICONES" ]; then
    POLICE_ICONES=""
    case "$(XDG_CACHE_HOME=/dev/null fc-match -f '%{family}' 'Material Symbols Rounded' 2>/dev/null || true)" in
      *"Material Symbols Rounded"*) POLICE_ICONES="$(XDG_CACHE_HOME=/dev/null fc-match -f '%{file}' 'Material Symbols Rounded' 2>/dev/null || true)" ;;
    esac
  fi
}
detecter_rendu() {
  DISTRO_LOGO=""
  if [ "$OSID" = arch ]; then
    DISTRO_LOGO="$HOME/.config/noctalia/arch-logo.png"
  else
    local n f
    for n in ${OSLOGO:+"$OSLOGO"} "${OSID}-logo" "${OSID}-logo-icon" "distributor-logo-${OSID}" "${OSID}"; do
      for f in "/usr/share/pixmaps/$n.svg" "/usr/share/pixmaps/$n.png" "/usr/share/icons/hicolor/scalable/apps/$n.svg" \
               "/usr/share/icons/hicolor/256x256/apps/$n.png" "/usr/share/icons/hicolor/128x128/apps/$n.png"; do
        [ -r "$f" ] && { DISTRO_LOGO="$f"; break 2; }
      done
    done
  fi
  QT_STYLE=Fusion
  if [ -n "$(find /usr/lib /usr/lib64 -path '*qt6/plugins/styles/breeze*.so' -print -quit 2>/dev/null || true)" ]; then QT_STYLE=Breeze; fi
  ILE=noctalia
  if ile_modules; then
    ile_police
    if [ -s "$POLICE_ICONES" ] || [ -n "${POLICE_STAGE:-}" ]; then ILE=quickshell; fi
  fi
  if [ "$ILE" = quickshell ]; then
    ILE_CENTRE=""; NOTIF_NOCTALIA=false; NOTIF_WIDGET=""; PLUGIN_ILE=""
  else
    ILE_CENTRE='"nc/ile:pilule"'; NOTIF_NOCTALIA=true; NOTIF_WIDGET=', "notifications"'; PLUGIN_ILE=', "nc/ile"'
  fi
  ICON_THEME=NC
  RENDU_ARGS=(HOME="$HOME" MONITOR="$MON" KB_LAYOUT="$KBL" KB_VARIANT="$KBV" KB_OPTIONS="$KBO" BROWSER="$BROWSER"
    LCX="$LCX" LCY1="$LCY1" LCY2="$LCY2" LCY3="$LCY3" LCY4="$LCY4" LCY5="$LCY5" DISTRO_LOGO="$DISTRO_LOGO"
    POLKIT="$POLKIT" QT_STYLE="$QT_STYLE" ICON_THEME="$ICON_THEME" ILE_CENTRE="$ILE_CENTRE" NOTIF_NOCTALIA="$NOTIF_NOCTALIA"
    NOTIF_WIDGET="$NOTIF_WIDGET" PLUGIN_ILE="$PLUGIN_ILE")
}
choix_nixos() {
  NIXOS_TERM=o; NIXOS_NVIM=o
  [ "$FAMILY" = nixos ] && [ "$MODE" != files ] || return 0
  local f
  for f in .zshrc .p10k.zsh; do
    if { [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; } && { [ -L "$HOME/$f" ] || ! cmp -s "$root/$f" "$HOME/$f"; }; then NIXOS_TERM=n; fi
  done
  if { [ -e "$HOME/.config/nvim" ] || [ -L "$HOME/.config/nvim" ]; } &&
     { [ -L "$HOME/.config/nvim" ] || ! diff -rq "$root/.config/nvim" "$HOME/.config/nvim" >/dev/null 2>&1; }; then NIXOS_NVIM=n; fi
  if [ "$MAJ" = 0 ]; then
    if [ "$NIXOS_TERM" = n ] && ask "$(t "Remplacer ton ~/.zshrc et ton ~/.p10k.zsh (ils seront sauvegardés) ?" "Replace your ~/.zshrc and ~/.p10k.zsh (they will be backed up)?")" n; then NIXOS_TERM=o; fi
    if [ "$NIXOS_NVIM" = n ] && ask "$(t "Remplacer ta config ~/.config/nvim (elle sera sauvegardée) ?" "Replace your ~/.config/nvim config (it will be backed up)?")" n; then NIXOS_NVIM=o; fi
  fi
}
planifier_maj() {
  local resultat code=0 action="${1:-plan}"
  detecter_rendu
  choix_nixos
  resultat="$(maj_fichiers "$action" "$BK" "$FAMILY" "$MODE" "$NIXOS_TERM" "$NIXOS_NVIM" "${RENDU_ARGS[@]}" 2>&1)" || code=$?
  if [ "$code" = 1 ]; then die "$resultat"; fi
  PLAN_MAJ="${resultat#*$'\n'}"; JETON_MAJ="${resultat%%$'\n'*}"
  if [ "$code" != 0 ]; then
    maj_lignes "$PLAN_MAJ"
    die "$(t "Conflits dans les fichiers installés : aucun fichier n'a été remplacé." "Conflicts in installed files: no files were replaced.")"
  fi
}
root="$REPO/home"
if [ "$MAJ" = 1 ]; then
  case "$MODE" in restore|seulement) die "$(t "Cette option ne met pas à jour le bureau." "This option does not update the desktop.")" ;; esac
  have python3 && have timeout || die "$(t "Python 3 et timeout sont nécessaires à l'aperçu." "Python 3 and timeout are required for the preview.")"
  export NC_MAJ_CANDIDAT
  NC_MAJ_CANDIDAT="$(git -C "$REPO" rev-parse --verify HEAD)" || die "$(t "Candidat Git invalide." "Invalid Git candidate.")"
  say "$(t "Fichiers installés : aperçu de la mise à jour" "Installed files: update preview")"
  if [ -f "$HOME/.config/uwsm/env" ] && [ ! -e "$HOME/.config/uwsm/env.d/perso" ] &&
     ! grep -qF '.config/uwsm/env.d/perso' "$HOME/.config/uwsm/env"; then
    maj_lignes "$(t "Ancien fichier UWSM : si tu y as ajouté des variables, déplace-les dans ~/.config/uwsm/env.d/perso ; la mise à jour ne les y déplace pas." "Legacy UWSM file: if you added variables, move them to ~/.config/uwsm/env.d/perso; the update does not move them there.")"
  fi
  detecter_configuration
  planifier_maj
  maj_lignes "$PLAN_MAJ"
  [ "${NC_MAJ_APERCU:-0}" != 1 ] || exit 0
else
  installeur_graphique "$@"
  maj_verrou
  if [ -e "$HOME/.config/nc/installation-en-cours" ] && have python3; then
    maj_fichiers pending || die "$(t "Une mise à jour est interrompue." "An update was interrupted.")"
  fi
  verifications
  detecter_configuration
fi

verifier_verrouillage() {
# Nom affiché au démarrage (GRUB) : modèle du PC s'il est lisible, sinon nom de la distribution
BOOT_TITLE="$( { [ "$(dmi sys_vendor)" = LENOVO ] && dmi product_version || dmi product_name; } | tr -cd 'A-Za-z0-9 ._-' | sed -E 's/ +/ /g; s/^ //; s/ $//')"
w_last="${BOOT_TITLE##* }"
[[ "$w_last" =~ [0-9] && "$w_last" =~ [A-Za-z] && ${#w_last} -ge 5 && "$BOOT_TITLE" == *" "* ]] && BOOT_TITLE="${BOOT_TITLE% *}"
if [ -z "$BOOT_TITLE" ] || [ ${#BOOT_TITLE} -gt 24 ] || echo "$BOOT_TITLE" | grep -iE 'o\.?e\.?m|system product|default string|to be filled|not specified|not applicable|^[0-9. -]+$' >/dev/null; then
  BOOT_TITLE="$(echo "$OSNAME" | tr -cd 'A-Za-z0-9 ._-')"
fi

# Écran verrouillé : Noctalia (qui dessine l'écran de verrouillage) ne doit pas être relancée, sinon Hyprland affiche
# « l'écran de verrouillage a planté ». L'installation attend que tu sois là.
if [ "$MODE" != files ] && have noctalia; then
  info "$(t "Vérification du verrouillage Noctalia (5 s maximum)…" "Checking the Noctalia lock status (5 s maximum)…")"
  statut_code=0
  statut="$(sonder 5s 'noctalia msg status' noctalia msg status)" || statut_code=$?
  if [ "$statut_code" = 124 ] || [ "$statut_code" = 137 ]; then
    die "$(t "Noctalia ne répond pas : impossible de vérifier le verrouillage. Installation arrêtée avant la copie ; vérifie Noctalia puis relance." "Noctalia is unresponsive: cannot check the lock status. Installation stopped before copying; check Noctalia and retry.")"
  fi
  if [ "$statut_code" = 0 ] && grep -qE '"locked": *true' <<<"$statut"; then
    die "$(t "l'écran est verrouillé : relance l'installation une fois la session déverrouillée." "the screen is locked: run the install again once the session is unlocked.")"
  fi
fi
}
[ "$MAJ" = 1 ] || verifier_verrouillage

echo
info "$(t "Ce script va :" "This script will:")"
info "$(t "  Tout ce qui est déjà en place est sauté : seul ce qui manque ou a changé est fait." "  Anything already in place is skipped: only what's missing or has changed is done.")"
info "$(t "  1. installer les paquets manquants (sans mise à jour système) ;" "  1. install the missing packages (no system update);")"
info "$(t "  2. sauvegarder puis remplacer ta config Hyprland, Noctalia, kitty, Qt/KDE ;" "  2. back up, then replace your Hyprland, Noctalia, kitty and Qt/KDE config;")"
info "$(t "  3. te proposer la config du terminal (zsh, oh-my-zsh, powerlevel10k) et de Neovim (LazyVim) ;" "  3. offer you the terminal config (zsh, oh-my-zsh, powerlevel10k) and the Neovim config (LazyVim);")"
info "$(t "  4. activer les services de ta session (barre, couleurs, miniatures, profils d'énergie, veille) ;" "  4. enable your session's services (bar, colors, thumbnails, power profiles, sleep);")"
[ "$MODE" = full ] && info "$(t "  5. te proposer, une par une, les étapes système pas encore faites (énergie, Wi-Fi, démarrage, écran de connexion, pilote NVIDIA)." "  5. offer you, one by one, the system steps not done yet (power, Wi-Fi, boot, login screen, NVIDIA driver).")"
ask "$(t "On y va ?" "Ready to go?")" o || exit "$ANNULE"

if [ "$MAJ" = 1 ]; then
  premier_jeton="$JETON_MAJ"
  planifier_maj
  if [ "$premier_jeton" != "$JETON_MAJ" ]; then
    info "$(t "Les fichiers ont changé depuis l'aperçu : voici le nouveau plan." "Files changed since the preview: here is the revised plan.")"
    maj_lignes "$PLAN_MAJ"
    ask "$(t "Appliquer ce nouveau plan de fichiers ?" "Apply this revised file plan?")" n || exit "$ANNULE"
  fi
  maj_verrou
else
  mkdir -p "$BK"
fi
tmp="$(mktemp)"
POLICE_STAGE=""; DOTO_STAGE=""
# Noctalia réécrit ses réglages : elle est arrêtée le temps de copier ou restaurer les fichiers.
sortie_install() {
  local code="${1:-$?}" commande="$BASH_COMMAND"
  trap - INT TERM EXIT
  # Une commande a échoué sans que rien ne l'explique (set -e) : le dire, avec laquelle
  case "$code:${DIT:-0}" in 0:*|10:*|130:*|143:*|*:1) ;; *)
    warn "$(t "Arrêt imprévu (code $code) : l'installation n'est pas finie. Relance-la ; si ça recommence, signale cette commande : $commande" "Unexpected stop (code $code): the install is not finished. Run it again; if it happens again, report this command: $commande")" ;;
  esac
  if [ "${MAJ_COMMENCE:-0}" = 1 ]; then
    local retour=""
    if ! { [ "$MAJ_COPIE" = 0 ] || arreter_noctalia; } ||
       ! retour="$(python3 -I "$REPO/installeur/nc-maj-fichiers.py" abort "$NC_MAJ_DEPOT" "$HOME" "${BK##*/}" 2>&1)"; then
      [ -z "$retour" ] || maj_lignes "$retour"
      warn "$(t "Journal conservé : utilise nc-maj revenir pour reprendre la restauration." "Journal preserved: use nc-update revenir to resume rollback.")"
    else
      info "$(t "Mise à jour annulée : tes fichiers sont ceux d'avant." "Update cancelled: your files are the ones from before.")"
    fi
    if [ "$MAJ_COPIE" = 1 ] && have systemctl; then systemctl --user daemon-reload 2>/dev/null || true; fi
  elif [ "$code" = 130 ] && [ "${VERSION_NOTEE:-0}" = 1 ]; then
    info "$(t "Le bureau est en place ; les étapes facultatives qui restaient ne sont pas faites (relance pour les revoir)." "The desktop is in place; the remaining optional steps were not done (run again to see them).")"
  fi
  relancer_noctalia
  rm -f -- "$tmp" "$POLICE_STAGE" "$DOTO_STAGE"
  if [ "${NC_UI:-0}" = 1 ]; then nc_ui_fin "$code"; fi
  # Pas de sauvegarde vide : les dossiers laissés vides par les sauvegardes retirées (dossiers utilisateur, signets), puis
  # $BK lui-même s'il ne garde rien. rmdir ne retire qu'un dossier vide : rien d'autre n'est touché.
  if [ -n "${BK:-}" ] && [ -d "$BK" ]; then
    rmdir -- "$BK/.config/gtk-3.0" "$BK/.config" "$BK" 2>/dev/null || true
    (noter_origine) 2>/dev/null || true   # sous-shell : quoi qu'il arrive, le code de sortie reste celui de l'installation
  fi
  exit "$code"
}
trap 'sortie_install 130' INT
trap 'sortie_install 143' TERM
trap sortie_install EXIT
if [ "$MAJ" = 1 ]; then
  maj_fichiers begin "$BK" || die "$(t "Impossible d'ouvrir le journal de mise à jour." "Could not open the update journal.")"
  MAJ_COMMENCE=1
  # Unités de ta session d'avant cette mise à jour (voir l'étape 4). Aucune des nôtres activée : elles ne l'ont jamais été
  # (installation par SSH, sans session), la liste reste vide et tout sera activé
  UNITES_AVANT="$(systemctl --user list-unit-files --no-legend 2>/dev/null | awk '{ print $1, $2 }' || true)"
  grep -qE '^(nc-[^ ]*|noctalia\.service) enabled$' <<<"$UNITES_AVANT" || UNITES_AVANT=""
  verifications
  verifier_verrouillage
fi

# Sauvegarde d'un fichier ou dossier de ta session avant de le remplacer ou de le supprimer
declare -A SAUVEGARDES_FAITES=()
backup() { # backup CHEMIN_RELATIF_À_HOME
  local rel="$1"
  declare -gA SAUVEGARDES_FAITES
  [ -e "$HOME/$rel" ] || [ -L "$HOME/$rel" ] || return 0
  # La première copie reste l'état d'avant l'installation, même si plusieurs migrations touchent le même chemin.
  [ -z "${SAUVEGARDES_FAITES[$rel]+x}" ] || return 0
  mkdir -p "$BK/$(dirname "$rel")" || return 1
  cp -a "$HOME/$rel" "$BK/$rel" 2>/dev/null || cp -aL "$HOME/$rel" "$BK/$rel" || return 1
  SAUVEGARDES_FAITES["$rel"]=1
}
# Comme backup, pour un fichier réécrit À TRAVERS son lien symbolique (reglages.conf, que nc-reglages réécrit dans sa
# cible) : si c'est un lien, c'est le contenu de la cible qui est gardé ; --restore le recopie alors par le lien (cp
# écrit dans la cible d'un lien existant), le lien reste. Pas un lien : exactement backup.
backup_cible() { # backup_cible CHEMIN_RELATIF_À_HOME
  local rel="$1"
  [ -L "$HOME/$rel" ] || { backup "$rel"; return; }
  declare -gA SAUVEGARDES_FAITES
  [ -e "$HOME/$rel" ] || return 0   # lien cassé : pas de contenu à garder
  [ -z "${SAUVEGARDES_FAITES[$rel]+x}" ] || return 0
  mkdir -p "$BK/$(dirname "$rel")" || return 1
  cp -L --preserve=mode,timestamps -- "$HOME/$rel" "$BK/$rel" || return 1
  SAUVEGARDES_FAITES["$rel"]=1
}

# Écriture d'un seul coup : le contenu arrive sur l'entrée standard, va dans un fichier temporaire du MÊME dossier, puis
# mv. Le fichier n'est jamais vide ni à moitié écrit, même si le script s'arrête. Suit un lien symbolique (stow).
ecrire_atomique() { # ecrire_atomique FICHIER < contenu
  local cible="$1" reel tmpf
  reel="$(readlink -f -- "$cible" 2>/dev/null || true)"; [ -n "$reel" ] || reel="$cible"
  tmpf="$(mktemp "$reel.nc-XXXXXX")" || return 1
  if ! cat > "$tmpf"; then rm -f "$tmpf"; return 1; fi
  if [ -e "$reel" ]; then chmod --reference="$reel" "$tmpf" 2>/dev/null || true; else chmod 0644 "$tmpf"; fi
  mv -f -- "$tmpf" "$reel"
}
# Valeur sûre dans le texte de remplacement d'une commande « s|…|…| » de sed (fragments système).
esc_sed() { printf '%s' "$1" | sed -e 's/[\\&|]/\\&/g'; }

# Fusion du hook gamemode dans ~/.config/gamemode.ini sans rien écraser : ajoute seulement start= et end= de [custom]
# s'ils manquent ; s'ils existent déjà avec autre chose, ne les change pas et le dit. Argument : le fichier, le modèle.
fusion_gamemode() { # fusion_gamemode FICHIER MODELE
  local f="$1" modele="$2" cle ligne val etat out
  for cle in start end; do
    ligne="$(grep -m1 "^$cle=" "$modele")"; val="${ligne#*=}"
    etat="$(awk -v c="$cle" '
      /^[[:space:]]*\[/ { s = ($0 ~ /^[[:space:]]*\[custom\]/) }
      s && $0 ~ "^[[:space:]]*" c "[[:space:]]*=" { sub(/^[^=]*=[[:space:]]*/, ""); print "pris:" $0; trouve = 1; exit }
      END { if (!trouve) print "absent" }' "$f")"
    case "$etat" in
      "pris:$val") ;;
      pris:*) info "$(t "gamemode.ini : $cle= déjà réglé, laissé tel quel (hook nc-gpu-jeu non ajouté)." "gamemode.ini: $cle= already set, left as is (nc-gpu-jeu hook not added).")" ;;
      absent)
        out="$(awk -v l="$cle=$val" '
          /^[[:space:]]*\[/ { if (s && !fait) { print l; fait = 1 } s = ($0 ~ /^[[:space:]]*\[custom\]/); vu = vu || s }
          { print }
          END { if (s && !fait) print l; else if (!vu) { print ""; print "[custom]"; print l } }' "$f")" || return 1
        printf '%s\n' "$out" | ecrire_atomique "$f" || return 1 ;;
    esac
  done
}
# Fournit gamemode.ini et MangoHud.conf (seulement si gamemode / MangoHud sont installés) ; rien d'autre n'est touché
fournir_jeux() {
  local gm="$HOME/.config/gamemode.ini" mh="$HOME/.config/MangoHud/MangoHud.conf"
  if have gamemoded || have gamemoderun; then
    if [ ! -e "$gm" ]; then
      mkdir -p "$(dirname "$gm")" && cp "$root/.config/gamemode.ini" "$gm" && chmod u+w "$gm" && echo ".config/gamemode.ini" >> "$BK/.created"
    else
      backup ".config/gamemode.ini"; fusion_gamemode "$gm" "$root/.config/gamemode.ini" || true
    fi
  fi
  if have mangohud && [ ! -e "$mh" ]; then
    mkdir -p "$(dirname "$mh")" && cp "$root/.config/MangoHud/MangoHud.conf" "$mh" && chmod u+w "$mh" && echo ".config/MangoHud/MangoHud.conf" >> "$BK/.created"
  fi
  return 0
}
# Modifications faites sans question (gsettings, dossiers utilisateur, signets GTK, .bashrc, notifications masquées,
# minuteries systemd, NetworkManager) : chacune est notée ici avec sa sauvegarde ou la commande pour revenir, et le
# résumé s'affiche à la fin. Écrite tout de suite dans $BK/silencieux/resume.txt : --restore le lit, même après un arrêt
SILENCIEUX=()
noter_silencieux() { # noter_silencieux "ce qui a changé" "où est la sauvegarde / comment revenir"
  SILENCIEUX+=("$1"$'\t'"$2")
  mkdir -p "$BK/silencieux"
  printf '%s\n    %s\n' "$1" "$2" >> "$BK/silencieux/resume.txt"
}

migrer_uwsm() {
  # Migration historique, avant remplacement d'uwsm/env. Ce dernier lit env.d/perso, jamais remplacé.
  local env_uwsm="$HOME/.config/uwsm/env" perso="$HOME/.config/uwsm/env.d/perso" extra=""
  [ ! -e "$perso" ] || return 0
  mkdir -p "$(dirname "$perso")"
  if [ -f "$env_uwsm" ] && [ "$MODE" != files ]; then
    extra="$( { grep -E '^[[:space:]]*(export[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*=' "$env_uwsm" || true; } |
              { grep -vE '^[[:space:]]*(export[[:space:]]+)?(PATH|_nc_p|QT_QPA_PLATFORMTHEME)=' || true; } |
              { grep -vxFf "$REPO/home/.config/uwsm/env" || true; } )"
  fi
  { printf '# Tes variables d'"'"'environnement pour toute la session (uwsm), une par ligne : export NOM=valeur\n'
    printf '# Ce fichier est à toi : noctalia-config ne le remplace jamais (uwsm/env le lit).\n'
    [ -z "$extra" ] || printf '%s\n' "$extra"; } | ( umask 077; ecrire_atomique "$perso" )
  chmod 600 "$perso" 2>/dev/null || true
  [ -z "$extra" ] || noter_silencieux "$(t "variables perso de ~/.config/uwsm/env reprises dans ~/.config/uwsm/env.d/perso" "your variables from ~/.config/uwsm/env moved to ~/.config/uwsm/env.d/perso")" "$(t "ancien ~/.config/uwsm/env : $BK/.config/uwsm/env" "old ~/.config/uwsm/env: $BK/.config/uwsm/env")"
}

preparer_police() {
  local dossier
  dossier="$(dirname -- "$1")"
  mkdir -p -- "$dossier" && mktemp "$dossier/.nc-police-XXXXXX"
}

# ── 1. Paquets ───────────────────────────────────────────────────────────────
# Fedora : l'île dynamique demande Quickshell 0.3 ; Fedora 44 n'a qu'un instantané plus ancien (0.2), Fedora 43 rien.
# Dépôt communautaire (COPR) errornointernet/quickshell, tenu à jour (0.3.x)
if [ "$MODE" != files ] && [ "$FAMILY" = fedora ] && ! ver_ge "$(qs_ver || true)" 0.3; then
  info "$(t "L'île dynamique utilise Quickshell 0.3, absent des dépôts de Fedora : dépôt communautaire COPR errornointernet/quickshell" "The dynamic island uses Quickshell 0.3, which isn't in Fedora's repositories: community COPR repository errornointernet/quickshell")"
  avertir_depot_tiers "COPR errornointernet/quickshell" "dnf -y copr enable"
  if ask "$(t "Activer ce dépôt pour l'île dynamique ?" "Enable this repository for the dynamic island?")" o; then
    if have dnf5; then pkg_try dnf5-plugins; else pkg_try dnf-plugins-core; fi
    sudo dnf -y copr enable errornointernet/quickshell >/dev/null 2>&1 &&
      { if have qs; then sudo dnf upgrade -y --refresh quickshell; else sudo dnf install -y --refresh quickshell; fi; } >/dev/null 2>&1 &&
      hash -r && ver_ge "$(qs_ver)" 0.3 && ok "$(t "Quickshell $(qs_ver) installé." "Quickshell $(qs_ver) installed.")" ||
      warn "$(t "Quickshell non installé depuis le COPR : l'île du plugin Noctalia sera utilisée." "Quickshell not installed from the COPR: the Noctalia plugin island will be used.")"
    hash -r
  fi
fi
GENERIC=(uwsm hypridle xdg-desktop-portal-hyprland xdg-desktop-portal-gtk kitty nautilus qt6ct papirus-icon-theme cava swaybg imagemagick
         jq grim slurp swappy wl-clipboard wtype zenity brightnessctl libnotify python qalc playerctl fastfetch bluez-utils gdbus
         zsh git curl unzip xdg-utils nerdfont adwaita-fonts noto-fonts inter jetbrains-mono breeze quickshell sushi wf-recorder pilotes-va vainfo tesseract tesseract-fra tesseract-eng checkupdates
         sound-theme-freedesktop enregistreur inotify-tools nm-openvpn secret-tool)   # sound-theme-freedesktop : sons du minuteur et du Pomodoro ; inotify-tools : fin des téléchargements vue sans relevé (île) ; même nom sur les 4 distributions
[ "$FAMILY" = suse ] && GENERIC+=(python-curses)
if [ "$MODE" != files ] && [ "$FAMILY" = nixos ]; then
  info "$(t "1. Paquets : sautés sur NixOS (à déclarer dans ta configuration Nix)." "1. Packages: skipped on NixOS (declare them in your Nix configuration).")"
elif [ "$MODE" != files ]; then
  say "$(t "1. Paquets" "1. Packages")"
  missing=(); missing_opt=(); manual=()
  # Arch : ces paquets améliorent le bureau mais ne sont pas nécessaires pour qu'il démarre ; ils sont proposés (une
  # question), jamais imposés, et un refus ou un échec ne casse rien
  FACULTATIFS=(cava swappy wtype zenity qalc sushi wf-recorder pilotes-va vainfo tesseract tesseract-fra tesseract-eng
               checkupdates sound-theme-freedesktop enregistreur breeze nerdfont adwaita-fonts noto-fonts inter jetbrains-mono nm-openvpn secret-tool)
  for g in "${GENERIC[@]}"; do
    p="$(pname "$g")"
    if [ -z "$p" ]; then manual+=("$g"); continue; fi
    # Debian 13 : même déjà installé en 2.2.1, wl-clipboard doit passer en 2.3+ pour --sensitive et pour que wl-paste
    # signale les copies sensibles (CLIPBOARD_STATE). Sans backports, le paquet stable (2.2.1) reste installé :
    # copier une image, recopier depuis l'île et le reste en ont besoin.
    if [ "$OSID" = debian ] && [ "$OSCODE" = trixie ] && [ "$g" = wl-clipboard ]; then
      if bpo_on && bpo_install "$p"; then
        info "$(t "installé depuis trixie-backports : $p" "installed from trixie-backports: $p")"
        continue
      fi
      warn "$(t "wl-clipboard 2.3 ou plus absent : copie OCR protégée et historique du presse-papiers de l'île indisponibles. Installe « sudo apt install -t trixie-backports wl-clipboard »." "wl-clipboard 2.3 or later missing: protected OCR copy and the island's clipboard history are unavailable. Install “sudo apt install -t trixie-backports wl-clipboard”.")"
    fi
    pkg_installed "$p" && continue
    [ "$g" = enregistreur ] && { have pw-record || have parec || have arecord; } && continue
    # Arch : libva-mesa-driver n'est plus un paquet à part (dans mesa) ; ne pas le croire « introuvable »
    [ "$g" = pilotes-va ] && [ "$FAMILY" = arch ] && ! pacman -Si "$p" >/dev/null 2>&1 && continue
    [ "$g" = nerdfont ] && [ -n "$(fc-list : family 2>/dev/null | grep -i "CaskaydiaCove Nerd Font")" ] && continue
    if [ "$FAMILY" = arch ] && [[ " ${FACULTATIFS[*]} " == *" $g "* ]]; then missing_opt+=("$p"); else missing+=("$p"); fi
  done
  if [ ${#missing[@]} -eq 0 ] && [ ${#missing_opt[@]} -eq 0 ]; then
    ok "$(t "Tout est déjà installé." "Everything is already installed.")"
  elif [ "$FAMILY" = arch ]; then
    unknown=()
    for p in "${missing[@]}"; do pacman -Si "$p" >/dev/null 2>&1 || unknown+=("$p"); done
    if [ ${#unknown[@]} -gt 0 ]; then
      warn "$(t "Introuvables dans ta base de paquets : ${unknown[*]}" "Not found in your package database: ${unknown[*]}")"
      die "$(t "ta base de paquets est sans doute ancienne. Lance « sudo pacman -Syu », redémarre si besoin, puis relance ce script." "your package database is probably out of date. Run “sudo pacman -Syu”, reboot if needed, then run this script again.")"
    fi
    if [ ${#missing[@]} -gt 0 ]; then
      info "$(t "À installer : ${missing[*]}" "To install: ${missing[*]}")"
      if pkg_install "${missing[@]}"; then ok "$(t "Paquets installés." "Packages installed.")"
      else die "$(t "Paquets nécessaires non installés : ${missing[*]}. Ta config n'a pas été remplacée. Lance « sudo pacman -Syu », puis relance ce script." "Required packages not installed: ${missing[*]}. Your config was not replaced. Run “sudo pacman -Syu”, then run this script again.")"; fi
    fi
    # Facultatifs : seulement ceux que ta base de paquets connaît ; une question pour tous
    opt_ok=(); for p in "${missing_opt[@]}"; do pacman -Si "$p" >/dev/null 2>&1 && opt_ok+=("$p"); done
    if [ ${#opt_ok[@]} -gt 0 ]; then
      info "$(t "Paquets facultatifs (captures, texte des images, sons, polices…) : ${opt_ok[*]}" "Optional packages (screenshots, text in images, sounds, fonts…): ${opt_ok[*]}")"
      if ask "$(t "Les installer ?" "Install them?")" o; then
        if pkg_install "${opt_ok[@]}"; then ok "$(t "Paquets facultatifs installés." "Optional packages installed.")"; else warn "$(t "Paquets facultatifs non installés : ${opt_ok[*]} (le bureau marche sans, ou installe-les toi-même)." "Optional packages not installed: ${opt_ok[*]} (the desktop works without them, or install them yourself).")"; fi
      else
        info "$(t "Paquets facultatifs ignorés : le bureau marche sans (certaines fonctions seront absentes)." "Optional packages skipped: the desktop works without them (some features will be missing).")"
      fi
    fi
  else
    failed=()
    for p in "${missing[@]}"; do pkg_install "$p" >/dev/null 2>&1 && info "$(t "installé : $p" "installed: $p")" || failed+=("$p"); done
    [ ${#failed[@]} -eq 0 ] && ok "$(t "Paquets installés." "Packages installed.")" || warn "$(t "Non installés (nom différent ou absent sur ta distribution) : ${failed[*]}" "Not installed (different name, or missing on your distribution): ${failed[*]}")"
  fi
  # Jeux (Steam présent : paquet ou Flatpak) : règles udev des manettes (steam-devices) et xrandr (écran primaire de
  # XWayland, nc-xwayland-primaire), seulement là où le nom et le dépôt sont vérifiés, dépôt activé par défaut :
  # Debian 13 (main), Fedora, openSUSE Tumbleweed (oss) ; Arch : xorg-xrandr seulement (steam-devices est dans multilib,
  # et le paquet steam porte déjà les règles). Ailleurs, nc-diag le dit. REGLES_UDEV : les dossiers de règles (les tests)
  if have steam || [ -d /var/lib/flatpak/app/com.valvesoftware.Steam ] || [ -d "$HOME/.local/share/flatpak/app/com.valvesoftware.Steam" ]; then
    jeux=(); manettes_ok=0
    for d in ${REGLES_UDEV:-/usr/lib/udev/rules.d /lib/udev/rules.d /etc/udev/rules.d}; do
      for f in "$d"/*steam*input*.rules; do [ -e "$f" ] && manettes_ok=1; done
    done
    case "$FAMILY:$OSID:${OSCODE:-}" in
      debian:debian:trixie)   [ "$manettes_ok" = 1 ] || jeux+=(steam-devices); have xrandr || jeux+=(x11-xserver-utils) ;;
      fedora:fedora:*)        [ "$manettes_ok" = 1 ] || jeux+=(steam-devices); have xrandr || jeux+=(xrandr) ;;
      suse:opensuse-tumbleweed:*) [ "$manettes_ok" = 1 ] || jeux+=(steam-devices); have xrandr || jeux+=(xrandr) ;;
      arch:arch:*)            have xrandr || jeux+=(xorg-xrandr) ;;
    esac
    if [ ${#jeux[@]} -gt 0 ]; then
      info "$(t "Steam : ${jeux[*]} (manettes et écran des jeux)" "Steam: ${jeux[*]} (controllers and game screen)")"
      if pkg_install "${jeux[@]}"; then ok "$(t "Installé : ${jeux[*]} (rebranche la manette)." "Installed: ${jeux[*]} (reconnect the controller).")"
      else warn "$(t "Non installé : ${jeux[*]} (nc-diag dit quoi faire)." "Not installed: ${jeux[*]} (nc-diag says what to do).")"; fi
    fi
  fi
  case " ${manual[*]} " in
    *" nerdfont "*) fc-list : family 2>/dev/null | grep -i "CaskaydiaCove Nerd Font" >/dev/null ||
                      info "$(t "La police du terminal (CaskaydiaCove Nerd Font) t'est proposée en téléchargement à l'étape 3." "The terminal font (CaskaydiaCove Nerd Font) will be offered for download in step 3.")" ;;
  esac
fi

# ── 2. Fichiers ──────────────────────────────────────────────────────────────
say "$(t "2. Fichiers de configuration" "2. Configuration files")"

# Île dynamique : version Quickshell (dessinée par-dessus la barre, au plus près de l'iPhone) si Quickshell est là,
# sinon celle du plugin Noctalia. La version Quickshell utilise la police d'icônes Material Symbols Rounded (Google,
# licence Apache 2.0), téléchargée une fois dans ~/.local/share/fonts.
# Debian / Ubuntu : chaque module QML de Qt est un paquet à part. Un seul module importé par l'île sans son paquet, et
# toute l'île refuse de se charger : cette liste est installée à la compilation et à chaque passage si Quickshell est
# déjà là (un module ajouté à l'île plus tard). tests/test_connexion_ile.py vérifie qu'elle couvre tous les imports.
QS_QML_DEBIAN="qml6-module-qtquick qml6-module-qtquick-window qml6-module-qtquick-shapes qml6-module-qtquick-effects qml6-module-qtquick-controls qml6-module-qtquick-layouts
  qml6-module-qtqml qml6-module-qtqml-workerscript qml6-module-qtqml-models qml6-module-qtcore"
# Sources téléchargées puis compilées ou installées en root : épinglées par l'empreinte exacte du commit (une étiquette de
# version peut être déplacée sur le dépôt). Après le clone, le commit obtenu est comparé à celui-ci ; s'il diffère, rien
# n'est compilé ni installé. Quickshell v0.3.2 (étiquette annotée : commit pointé) ; sddm-astronaut-theme.
QS_COMMIT=4f508be500dea6e5732cc3d50382a0048b17e7b1
SDDM_ASTRO_COMMIT=abb3163c724935af888ba5ea9ac0c4f22afd8048
verifier_commit() { # verifier_commit DOSSIER COMMIT [sudo] : vrai si HEAD du clone est exactement ce commit
  local vu
  vu="$(${3:+sudo} git -C "$1" rev-parse HEAD 2>/dev/null)" || vu=""
  [ "$vu" = "$2" ] && return 0
  warn "$(t "Commit inattendu dans $1 : ${vu:-aucun} au lieu de $2. Source refusée, rien n'est compilé ni installé." "Unexpected commit in $1: ${vu:-none} instead of $2. Source refused, nothing is built or installed.")"
  return 1
}
# Debian / Ubuntu : Quickshell n'est pas dans les dépôts : compilé depuis ses sources officielles (version 0.3.2),
# seulement les modules utiles à l'île, installé dans /usr/local. Testé sur Debian 13 (protocoles Wayland des backports).
compiler_quickshell() {
  local wd prefixe="/usr/local"
  info "$(t "Quickshell (l'île dynamique : centre de contrôle, notifications, Spotlight) n'est pas dans les dépôts de ta distribution." "Quickshell (the dynamic island: Control Center, notifications, Spotlight) isn't in your distribution's repositories.")"
  info "$(t "Il peut être compilé depuis ses sources officielles (https://quickshell.org) : environ 5 minutes, ~400 Mo d'outils." "It can be built from its official sources (https://quickshell.org): about 5 minutes, ~400 MB of tools.")"
  ask "$(t "Le compiler et l'installer (dans $prefixe) ?" "Build and install it (in $prefixe)?")" o || return 1
  pkg_try build-essential cmake ninja-build pkg-config git ca-certificates qt6-base-dev qt6-base-private-dev \
    qt6-declarative-dev qt6-declarative-private-dev qt6-wayland-dev qt6-wayland-private-dev qt6-shadertools-dev qt6-svg-dev \
    libwayland-dev libpipewire-0.3-dev libdrm-dev libgbm-dev libegl-dev libcli11-dev spirv-tools libvulkan-dev wayland-protocols \
    $QS_QML_DEBIAN
  # Debian 13 : protocoles Wayland trop anciens dans trixie (il faut 1.45 ou plus) : version des backports
  if [ "$OSCODE" = trixie ]; then bpo_on && bpo_install wayland-protocols >/dev/null 2>&1; fi
  wd="$(mktemp -d)"
  info "$(t "Compilation de Quickshell (5 à 15 minutes selon le processeur) :" "Building Quickshell (5 to 15 minutes depending on the processor):")"
  if { { avec_progres "$(t "Téléchargement des sources" "Downloading the sources")" "$wd/clone.log" git clone -q --depth 1 --branch v0.3.2 https://git.outfoxxed.me/quickshell/quickshell.git "$wd/qs" &&
         verifier_commit "$wd/qs" "$QS_COMMIT"; } ||
       { rm -rf "$wd/qs"; avec_progres "$(t "Téléchargement des sources" "Downloading the sources")" "$wd/clone.log" git clone -q --depth 1 --branch v0.3.2 https://github.com/quickshell-mirror/quickshell.git "$wd/qs" &&
         verifier_commit "$wd/qs" "$QS_COMMIT"; }; } &&
     avec_progres "$(t "Préparation" "Configuring")" "$wd/cmake.log" cmake -S "$wd/qs" -B "$wd/build" -GNinja -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_INSTALL_PREFIX="$prefixe" \
       -DDISTRIBUTOR="noctalia-config" -DCRASH_HANDLER=OFF -DUSE_JEMALLOC=OFF -DX11=OFF -DI3=OFF \
       -DSCREENCOPY=ON -DSCREENCOPY_HYPRLAND_TOPLEVEL=ON \
       -DSERVICE_PAM=OFF -DSERVICE_POLKIT=OFF -DSERVICE_GREETD=OFF -DSERVICE_STATUS_NOTIFIER=OFF \
       -DNETWORK=ON -DBLUETOOTH=OFF -DWAYLAND_SESSION_LOCK=OFF -DHYPRLAND_GLOBAL_SHORTCUTS=OFF \
       -DHYPRLAND_SURFACE_EXTENSIONS=OFF &&
     avec_progres "$(t "Compilation" "Building")" "$wd/build.log" cmake --build "$wd/build" &&
     sudo cmake --install "$wd/build" >/dev/null 2>&1; then
    ok "$(t "Quickshell installé ($(qs --version 2>/dev/null | head -1))." "Quickshell installed ($(qs --version 2>/dev/null | head -1)).")"
    rm -rf "$wd"
    return 0
  fi
  warn "$(t "Quickshell n'a pas pu être compilé (journal : $wd) : l'île du plugin Noctalia sert à la place." "Quickshell could not be built (log: $wd): the Noctalia plugin island is used instead.")"
  # La cause en clair : le paquet que cmake n'a pas trouvé (« Package 'egl' … not found », « Could NOT find X »)
  cmake_manque="$(grep -aoE "Package '[^']+'|Could NOT find [A-Za-z0-9_+-]+|Could not find [A-Za-z0-9_+-]+" "$wd/cmake.log" 2>/dev/null | sed -E "s/^Package '([^']+)'/\1/; s/^Could (NOT|not) find //" | LC_ALL=C sort -u | paste -sd' ' || true)"
  [ -z "$cmake_manque" ] || warn "$(t "Quickshell : cmake n'a pas trouvé : $cmake_manque (paquet de développement manquant ?)" "Quickshell: cmake could not find: $cmake_manque (missing development package?)")"
  # Les dernières lignes du journal qui a échoué (le plus récent), pour que la cause se voie sans aller le chercher
  for j in "$wd/build.log" "$wd/cmake.log" "$wd/clone.log"; do
    [ -s "$j" ] && { tail -n 8 "$j" | sed 's/^/     /' >&2; break; }
  done
  return 1
}
# L'île Quickshell pour tout le monde : paquet sur Arch et Fedora, compilée sur Debian / Ubuntu
if [ "$FAMILY" = debian ] && [ "$MODE" != files ]; then
  # Les anciennes installations étaient compilées sans capture : leur numéro de version ne suffit pas.
  if ! have qs || ! ver_ge "$(qs_ver || true)" 0.3 || ! bash "$REPO/home/.local/bin/nc-qs-capture"; then
    if have qs; then
      warn "$(t "Quickshell doit être recompilé avec la capture (vue des fenêtres, Super + A) et le réseau (suivi de la connexion)." "Quickshell must be rebuilt with capture (window overview, Super + A) and networking (connection tracking).")"
    fi
    compiler_quickshell || true
    hash -r
  fi
  # Quickshell déjà compilé : les modules QML de Qt dont l'île a besoin (rien n'est fait s'ils sont tous là)
  if have qs; then pkg_try $QS_QML_DEBIAN; fi
fi
# La capture ne sert qu'aux aperçus de la vue des fenêtres (Super + A) : sans elle, l'île Quickshell reste (avant, un
# Quickshell compilé sans capture faisait perdre toute l'île et ses réglages à la mise à jour, sur Debian)
if ile_modules; then
  if [ "$MODE" != files ]; then
    codec_webp="$(pname qt-webp)"
    if [ -n "$codec_webp" ]; then
      pkg_try "$codec_webp"
      pkg_installed "$codec_webp" || warn "$(t "Le carrousel de fonds d'écran a besoin du paquet $codec_webp pour afficher les miniatures." "The wallpaper carousel needs the $codec_webp package to display thumbnails.")"
    fi
  fi
  bash "$REPO/home/.local/bin/nc-qs-capture" ||
    warn "$(t "Quickshell sans capture ou sans réseau : la vue des fenêtres (Super + A) ou le suivi de la connexion est indisponible ; relance nc-maj et accepte sa recompilation." "Quickshell without capture or networking: the window overview (Super + A) or connection tracking is unavailable; run nc-update again and accept rebuilding it.")"
  ile_police
  if [ "$FAMILY" = nixos ]; then
    [ -s "$POLICE_ICONES" ] || info "$(t "Police Material Symbols Rounded absente : déclare-la dans ta configuration Nix (fonts.packages) ; l'île du plugin Noctalia est utilisée." "Material Symbols Rounded font missing: declare it in your Nix configuration (fonts.packages); the Noctalia plugin island is used.")"
  elif [ ! -s "$POLICE_ICONES" ] && [ "$MODE" != files ] && have curl; then
    info "$(t "Icônes de l'île : police Material Symbols Rounded (Google), https://github.com/google/material-design-icons" "Island icons: Material Symbols Rounded font (Google), https://github.com/google/material-design-icons")"
    if ask "$(t "La télécharger (15 Mo) ?" "Download it (15 MB)?")" o; then
      if POLICE_STAGE="$(preparer_police "$POLICE_ICONES")" &&
         curl -fsSL --retry 3 --connect-timeout 30 --max-time 900 -o "$POLICE_STAGE" 'https://github.com/google/material-design-icons/raw/master/variablefont/MaterialSymbolsRounded%5BFILL,GRAD,opsz,wght%5D.ttf' &&
         [ -s "$POLICE_STAGE" ]; then
        chmod 0644 "$POLICE_STAGE"
      else
        rm -f -- "$POLICE_STAGE"; POLICE_STAGE=""
        warn "$(t "Téléchargement impossible : l'île du plugin Noctalia est utilisée." "Download failed: the Noctalia plugin island is used.")"
      fi
    fi
  fi
  # Police à points Doto, pour l'île d'un thème (ILE_POLICE « Doto, JetBrains Mono, Inter ») : facultative,
  # sans elle (refus, pas de réseau) la police suivante de la liste est prise. Doto : The Doto Project Authors
  # (https://github.com/oliverlalan/Doto), licence SIL Open Font License 1.1 ; le fichier du dépôt google/fonts à un
  # commit figé, gardé seulement si son empreinte sha256 est la bonne. Aucun paquet de distribution : partout pareil.
  POLICE_DOTO="$HOME/.local/share/fonts/Doto.ttf"
  DOTO_URL='https://raw.githubusercontent.com/google/fonts/2c982e6bdf88fefbe9e34e78695d8e9e02d788ec/ofl/doto/Doto%5BROND,wght%5D.ttf'
  DOTO_SHA256=6f4fe7d37853b91df3698daa84cde2dbe1c9695d88c986e6510134910337d426
  if { [ -s "$POLICE_ICONES" ] || [ -n "${POLICE_STAGE:-}" ]; } &&
     [ "$FAMILY" != nixos ] && [ "$MODE" != files ] && [ ! -s "$POLICE_DOTO" ] && have curl && have sha256sum &&
     ! fc-list : family 2>/dev/null | grep -i '^doto' >/dev/null; then
    info "$(t "Île : police à points Doto (licence OFL), https://github.com/oliverlalan/Doto" "Island: Doto dot font (OFL license), https://github.com/oliverlalan/Doto")"
    if NC_QID=police-doto ask "$(t "La télécharger (450 Ko) ?" "Download it (450 KB)?")" n; then
      if DOTO_STAGE="$(preparer_police "$POLICE_DOTO")" &&
         curl -fsSL --retry 3 --connect-timeout 30 --max-time 300 -o "$DOTO_STAGE" "$DOTO_URL" &&
         [ "$(sha256sum "$DOTO_STAGE" | cut -d' ' -f1)" = "$DOTO_SHA256" ]; then
        chmod 0644 "$DOTO_STAGE"
      else
        rm -f -- "$DOTO_STAGE"; DOTO_STAGE=""
        warn "$(t "Doto non installée (réseau ou empreinte) : l'île prend la police suivante de sa liste." "Doto not installed (network or checksum): the island uses the next font in its list.")"
      fi
    fi
  fi
elif have qs; then
  warn "$(t "Quickshell est incompatible ou ses modules sont incomplets : l'île du plugin Noctalia est utilisée." "Quickshell is incompatible or its modules are incomplete: the Noctalia plugin island is used.")"
fi
if [ "$MAJ" = 1 ]; then
  detecter_configuration
  premier_jeton="$JETON_MAJ"
  planifier_maj replan
  if [ "$premier_jeton" != "$JETON_MAJ" ]; then
    info "$(t "Les entrées du rendu ont changé : voici le nouveau plan." "Rendering inputs changed: here is the revised plan.")"
    maj_lignes "$PLAN_MAJ"
    ask "$(t "Appliquer ce nouveau plan de fichiers ?" "Apply this revised file plan?")" o || exit "$ANNULE"
  fi
else
  detecter_rendu
  choix_nixos
fi
ok "$(t "Logo de la barre : ${DISTRO_LOGO:-icône de Noctalia}" "Bar logo: ${DISTRO_LOGO:-Noctalia icon}")"
NOCT_WAS_ACTIVE=0
if [ "$MODE" != files ]; then
  arreter_noctalia
  NOCT_WAS_ACTIVE="$NOCT_ARRETEE"
fi
[ "$MAJ" = 1 ] || migrer_uwsm
ACTION_RENDU=copy
OPTIONS_RENDU=()
if [ "$MAJ" = 1 ]; then
  ACTION_RENDU=apply; OPTIONS_RENDU=("$JETON_MAJ"); MAJ_COPIE=1
fi
if ! resultat="$(maj_fichiers "$ACTION_RENDU" "$BK" "$FAMILY" "$MODE" "$NIXOS_TERM" "$NIXOS_NVIM" "${OPTIONS_RENDU[@]}" "${RENDU_ARGS[@]}" 2>&1)"; then
  die "$resultat"
fi
read -r copied same hypr_changed <<<"$resultat"
BILAN_MAJ="${resultat#"${resultat%%$'\n'*}"}"   # après la première ligne : ce qui n'a pas pu être mis à jour
if [ -n "${POLICE_STAGE:-}" ]; then
  mv -fT -- "$POLICE_STAGE" "$POLICE_ICONES"
  fc-cache -f "$(dirname "$POLICE_ICONES")" >/dev/null 2>&1 || true
  ok "$(t "Police d'icônes installée." "Icon font installed.")"
fi
if [ -n "${DOTO_STAGE:-}" ]; then
  mv -fT -- "$DOTO_STAGE" "$POLICE_DOTO"
  fc-cache -f "$(dirname "$POLICE_DOTO")" >/dev/null 2>&1 || true
  ok "$(t "Police Doto installée." "Doto font installed.")"
fi
relancer_noctalia   # la copie est finie : Noctalia repart tout de suite (le reste de l'install ne la gêne plus)
migrated=0
if [ "$MAJ" = 0 ]; then  # migrations historiques hors du plan de mise à jour
# Ancien cockpit QML orphelin (remplacé par Jarvis.qml), IA du Spotlight et rangement des bureaux par l'IA (retirés) :
# sauvegardés avant retrait. nc-maj les retire lui-même : ils ne sont plus dans son plan.
for rel in .config/quickshell/nc-ile/JarvisDashboard.qml .local/bin/nc-demander .config/hypr/nc/zones.lua; do
  if [ -f "$HOME/$rel" ] || [ -L "$HOME/$rel" ]; then
    backup "$rel"
    rm -f -- "$HOME/$rel"
  fi
done

# Ancienne version de ce dépôt (noms « legion ») : fichiers retirés après sauvegarde, réglages renommés
OLD_UNITS=(legion-theme-sync.path legion-theme-sync.service legion-carousel-thumbs.path legion-carousel-thumbs.service legion-profile-sync.service)
for u in "${OLD_UNITS[@]}"; do
  if [ -e "$HOME/.config/systemd/user/$u" ]; then
    systemctl --user disable --now "$u" >/dev/null 2>&1 || true
    backup ".config/systemd/user/$u"; rm -f "$HOME/.config/systemd/user/$u"; migrated=1
  fi
done
for rel in .local/bin/legion-{apps,boot-wallpaper,brightness,carousel-thumbs,finger,greeting,keys,kill,launch,pin,profile,profile-sync,shell,shell-msg,size,sysinfo,term-logo,theme-sync,tosp,wallpaper-colors} \
           .local/share/noctalia/plugins/legion-{launcher,carousel,keys} .config/legion .local/share/legion \
           .config/fastfetch/legion.jsonc .config/kitty/themes/legion-midnight.conf; do
  if [ -e "$HOME/$rel" ]; then backup "$rel"; rm -rf "${HOME:?}/$rel"; migrated=1; fi
done
rm -rf "$HOME/.cache/legion"
PDATA="$HOME/.local/state/noctalia/plugins/data"
if [ -d "$PDATA/legion" ] && [ ! -e "$PDATA/nc" ]; then mv "$PDATA/legion" "$PDATA/nc"; migrated=1; fi
[ -f "$HOME/.config/legion-profile.conf" ] && [ ! -e "$HOME/.config/nc-profile.conf" ] && mv "$HOME/.config/legion-profile.conf" "$HOME/.config/nc-profile.conf"
NSET="$HOME/.local/state/noctalia/settings.toml"
if [ -f "$NSET" ] && grep -qE 'legion-(time|date|media)' "$NSET"; then
  backup .local/state/noctalia/settings.toml
  sed -i -E 's/legion-(time|date|media)/nc-\1/g' "$NSET"; migrated=1
fi
# Écran de verrouillage : Noctalia garde sa propre disposition (settings.toml), qui passe avant config.toml ; celle
# des anciennes versions (lecteur nc-media de Noctalia) est retirée pour que la capsule de musique s'applique
if [ -f "$NSET" ] && grep -qF 'lockscreen_widgets.widget.nc-media]' "$NSET"; then
  backup .local/state/noctalia/settings.toml
  python3 -I - "$NSET" <<'PYEOF'
import os, re, sys
p = sys.argv[1]; out, saute = [], False
for l in open(p).read().splitlines():
    if re.match(r'^\s*\[', l):
        saute = bool(re.match(r'^\s*\[lockscreen_widgets', l))
    if not saute:
        out.append(l)
tmp = p + ".nc-tmp"
with open(tmp, "w") as f:
    f.write("\n".join(out) + "\n")
os.replace(tmp, p)                      # d'un seul coup
PYEOF
  migrated=1
fi
if [ -f "$HOME/.zshrc" ] && grep -qF '.config/legion/greeting.zsh' "$HOME/.zshrc"; then
  backup .zshrc
  sed -i 's#\.config/legion/greeting\.zsh#.config/nc/greeting.zsh#g' "$HOME/.zshrc"; migrated=1
fi
fi
# Ton ~/.zshrc (copié d'une version plus ancienne) charge ia.zsh mais pas outils.zsh : une seule ligne de plus, juste après
if [ -f "$HOME/.zshrc" ] && { [ "$MAJ" = 0 ] || [ ! -L "$HOME/.zshrc" ]; } &&
   grep -qE 'source.*\.config/nc/ia\.zsh' "$HOME/.zshrc" && ! grep -qF '.config/nc/outils.zsh' "$HOME/.zshrc"; then
  if NC_QID=zsh-outils ask "$(t "Ajouter une ligne à ton ~/.zshrc pour les outils modernes du terminal (fzf, zoxide, eza, bat…) ?" "Add one line to your ~/.zshrc for the modern terminal tools (fzf, zoxide, eza, bat…)?")" n; then
    backup .zshrc
    sed -i --follow-symlinks '/source.*\.config\/nc\/ia\.zsh/{a\
[[ -r ~/.config/nc/outils.zsh ]] \&\& source ~/.config/nc/outils.zsh
:b;n;bb}' "$HOME/.zshrc"
  fi
fi
# De même pour terminal.zsh (commandes longues montrées dans l'île), juste après outils.zsh
if [ -f "$HOME/.zshrc" ] && { [ "$MAJ" = 0 ] || [ ! -L "$HOME/.zshrc" ]; } &&
   grep -qF '.config/nc/outils.zsh' "$HOME/.zshrc" && ! grep -qF '.config/nc/terminal.zsh' "$HOME/.zshrc"; then
  if NC_QID=zsh-terminal ask "$(t "Ajouter une ligne à ton ~/.zshrc pour montrer les commandes longues du terminal dans l'île ?" "Add one line to your ~/.zshrc to show long terminal commands in the island?")" n; then
    backup .zshrc
    sed -i --follow-symlinks '/source.*\.config\/nc\/outils\.zsh/{a\
[[ -r ~/.config/nc/terminal.zsh ]] \&\& source ~/.config/nc/terminal.zsh
:b;n;bb}' "$HOME/.zshrc"
  fi
fi
[ "$migrated" = 1 ] && ok "$(t "Ancienne version (« legion ») convertie ; ses fichiers sont dans la sauvegarde." "Old version (“legion”) converted; its files are in the backup.")"
fournir_jeux        # gamemode.ini et MangoHud.conf : hors de la boucle de copie, rien n'y est écrasé
# Plugin nc-gestes oui ou non : réglage PLUGIN_GESTES de nc-reglages (oui par défaut). Case « plugin-gestes » de la
# fenêtre de mise à jour : « non » (ou « oui » à la place d'un « non ») est écrit par nc-reglages lui-même (son
# verrou, son fichier temporaire, lien symbolique suivi), après la sauvegarde du contenu de reglages.conf ; « oui » =
# le défaut, rien à écrire. Puis une marque (notée comme ajoutée : --restore la met de côté) : la case n'est plus
# proposée. Décochée : refus exporté (NC_PLUGIN_GESTES=non) pour tout ce qui suit dans cette exécution, même si
# l'écriture du réglage a échoué. Sans fenêtre : aucune question, le réglage tel quel.
case "${NC_UI:-0}: ${NC_REPONSES:-} " in
  "1:"*" plugin-gestes=n "*) pg=non ;;
  "1:"*" plugin-gestes=o "*) pg=oui ;;
  *) pg="" ;;
esac
if [ "$pg" = non ]; then export NC_PLUGIN_GESTES=non; fi
if [ -n "$pg" ]; then
  pg_ok=1
  if [ "$pg" = non ] || plugin_gestes_non; then
    backup_cible ".config/nc/reglages.conf" && timeout "${NC_REGLAGES_ATTENTE:-30}" "$HOME/.local/bin/nc-reglages" set PLUGIN_GESTES "$pg" >/dev/null 2>&1 || pg_ok=0
  fi
  marque="$STATE/plugin-gestes-propose"
  if [ "$pg_ok" = 1 ] && mkdir -p "$STATE" "$BK" && { [ -e "$marque" ] || { : > "$marque" && echo "${marque#"$HOME"/}" >> "$BK/.created"; }; }; then
    info "$(t "Plugin des gestes du thème : $pg (réglage PLUGIN_GESTES de nc-reglages)." "Theme gestures plugin: $([ "$pg" = oui ] && echo yes || echo no) (nc-reglages setting PLUGIN_GESTES).")"
  else
    warn "$(t "Réglage PLUGIN_GESTES non écrit (nc-reglages occupé ou en échec) : la question reviendra à la prochaine mise à jour." "PLUGIN_GESTES setting not written (nc-reglages busy or failed): the question will come back at the next update.")"
    # nc-reglages n'a donc pas relancé nc-plugin-sync : on le fait (refus exporté), même en --files-only
    if [ "$pg" = non ]; then "$HOME/.local/bin/nc-plugin-sync" || true; fi
  fi
fi
# Les sources du plugin nc-gestes font partie du plan des fichiers, même avec PLUGIN_GESTES=non.
ok "$(t "$copied fichier(s) installé(s), $same déjà à jour." "$copied file(s) installed, $same already up to date.")$([ "$copied" -gt 0 ] && echo " $(t "Sauvegarde : $BK" "Backup: $BK")")"
# Noms anglais des commandes (nc-settings = nc-reglages…) : liens, quelle que soit la langue choisie
# (NOMS_ANGLAIS : défini par nc-langue, lu en haut du script)
for paire in $NOMS_ANGLAIS; do
  [ -x "$HOME/.local/bin/${paire#*:}" ] || continue
  [ -e "$HOME/.local/bin/${paire%%:*}" ] && [ ! -L "$HOME/.local/bin/${paire%%:*}" ] && continue   # jamais un vrai fichier
  ln -sfn "${paire#*:}" "$HOME/.local/bin/${paire%%:*}"
done
# Alias d'une commande retirée : le lien ne mènerait plus nulle part
if [ "$(readlink "$HOME/.local/bin/nc-ask" || true)" = nc-demander ]; then rm -f -- "$HOME/.local/bin/nc-ask"; fi

# Session Hyprland ouverte avec l'ancien format : bascule à chaud vers hyprland.lua, avant de retirer l'ancienne config
# (Hyprland recharge sa config dès qu'un fichier change : la retirer avant la bascule laisserait la session sans réglages).
if have hyprctl && hyprctl systeminfo 2>/dev/null | grep 'configProvider: hyprlang' >/dev/null; then
  hyprctl reload full-reset >/dev/null 2>&1 && ok "$(t "Session Hyprland passée au format Lua." "Hyprland session switched to the Lua format.")"
fi
# Config Hyprland changée : un seul rechargement, une fois tous les fichiers en place
[ "$hypr_changed" = 1 ] && have hyprctl && hyprctl systeminfo 2>/dev/null | grep 'configProvider: lua' >/dev/null && { hyprctl reload >/dev/null 2>&1 || true; }
# Ancienne config Hyprland (format hyprlang) : remplacée par hyprland.lua, donc retirée après sauvegarde.
# hypridle.conf reste : hypridle ne lit que ce format.
HC="$HOME/.config/hypr"
if [ "$MAJ" = 0 ] && [ -f "$HC/hyprland.conf" ]; then
  for rel in hyprland.conf conf.d/{00-monitors,10-env,20-autostart,30-look,35-colors,40-input,50-binds,60-rules,90-profile}.conf noctalia/noctalia-colors.conf; do
    [ -e "$HC/$rel" ] && { backup ".config/hypr/$rel"; rm -f "$HC/$rel"; }
  done
  rmdir "$HC/conf.d" "$HC/noctalia" 2>/dev/null || true
  ok "$(t "Ancienne config Hyprland (hyprland.conf) remplacée par hyprland.lua ; elle est dans la sauvegarde." "Old Hyprland config (hyprland.conf) replaced by hyprland.lua; it's in the backup.")"
  [ -d "$HC/conf.d" ] && info "$(t "Le dossier ~/.config/hypr/conf.d contient encore tes propres fichiers : à reporter dans ~/.config/hypr/perso.lua si tu en as besoin." "The ~/.config/hypr/conf.d folder still has your own files: move them to ~/.config/hypr/perso.lua if you need them.")"
fi

# Fichiers (Nautilus, style Apple) : appli par défaut pour les dossiers ; applis GTK en sombre avec les mêmes icônes
# que le reste ; couleurs GTK générées par Noctalia (fond d'écran) ; vignettes moyennes, dossiers en premier
if have gsettings; then
  # La valeur d'avant est gardée dans $BK/silencieux/gsettings-avant.sh (« sh » ce fichier remet tout comme avant)
  gs_set() { # gs_set SCHÉMA CLÉ VALEUR
    local ancien nouveau
    ancien="$(gsettings get "$1" "$2" 2>/dev/null)" || return 0
    if [ "$ancien" = "$3" ] || [ "$ancien" = "'$3'" ]; then return 0; fi
    gsettings set "$1" "$2" "$3" 2>/dev/null || return 0
    # Noté seulement si la valeur a vraiment changé (sans dconf, gsettings garde tout en mémoire et rien ne change :
    # pas de sauvegarde inutile à chaque passage)
    nouveau="$(gsettings get "$1" "$2" 2>/dev/null)" || return 0
    [ "$nouveau" != "$ancien" ] || return 0
    mkdir -p "$BK/silencieux"
    printf 'gsettings set %s %s %s\n' "$1" "$2" "$ancien" >> "$BK/silencieux/gsettings-avant.sh"
  }
  gs_set org.gnome.desktop.interface color-scheme prefer-dark
  gs_set org.gnome.desktop.interface icon-theme "$ICON_THEME"
  gs_set org.gnome.nautilus.preferences default-folder-viewer icon-view
  gs_set org.gnome.nautilus.icon-view default-zoom-level medium
  gs_set org.gtk.gtk4.Settings.FileChooser sort-directories-first true
  [ -f "$BK/silencieux/gsettings-avant.sh" ] &&
    noter_silencieux "$(t "gsettings : thème sombre, icônes $ICON_THEME, vue des fichiers de Nautilus" "gsettings: dark theme, $ICON_THEME icons, Nautilus file view")" "$(t "valeurs d'avant : sh $BK/silencieux/gsettings-avant.sh" "previous values: sh $BK/silencieux/gsettings-avant.sh")"
fi
have xdg-mime && [ -n "$(find /usr/share/applications -name org.gnome.Nautilus.desktop -print -quit 2>/dev/null || true)" ] &&
  { xdg-mime default org.gnome.Nautilus.desktop inode/directory 2>/dev/null || true; }

# Barre latérale de Nautilus, comme les Favoris du Finder : Téléchargements, Documents, Images, Musique, Vidéos
# (dossiers de ta langue, ajoutés seulement s'ils existent et n'y sont pas déjà)
# Dossiers utilisateur : si xdg-user-dirs a créé des dossiers vides en français alors que les tiens existent en
# anglais (Downloads, Pictures…), on garde les tiens ; Bureau, Modèles et Public vides (inutiles sous Hyprland) sont
# désactivés. Seuls des dossiers vides sont supprimés.
backup .config/user-dirs.dirs
python3 -I - <<'PYEOF' 2>/dev/null || true
import os, re
maison = os.path.expanduser("~")
fichier = os.path.join(maison, ".config/user-dirs.dirs")
if os.path.exists(fichier):
    anglais = {"DOWNLOAD": "Downloads", "DOCUMENTS": "Documents", "PICTURES": "Pictures", "MUSIC": "Music",
               "VIDEOS": "Videos", "PROJECTS": "Projects"}
    inutiles = {"DESKTOP", "TEMPLATES", "PUBLICSHARE"}
    vide = lambda d: os.path.isdir(d) and not os.listdir(d)
    lignes, change = [], False
    for ligne in open(fichier).read().splitlines():
        m = re.match(r'XDG_(\w+)_DIR="\$HOME/(.*)"$', ligne)
        if m and m.group(2):
            cle, d = m.group(1), os.path.join(maison, m.group(2))
            remplace = None
            if cle in inutiles and (vide(d) or not os.path.exists(d)):
                remplace = ""
            elif cle in anglais and anglais[cle] != m.group(2) and vide(d) and os.path.isdir(os.path.join(maison, anglais[cle])):
                remplace = anglais[cle]
            if remplace is not None:
                ligne = 'XDG_%s_DIR="$HOME/%s"' % (cle, remplace)
                change = True
                try:
                    os.rmdir(d)
                except OSError:
                    pass
        lignes.append(ligne)
    if change:
        tmp = fichier + ".nc-tmp"
        with open(tmp, "w") as f:
            f.write("\n".join(lignes) + "\n")
        os.replace(tmp, fichier)       # d'un seul coup : jamais à moitié écrit
PYEOF
if [ -f "$BK/.config/user-dirs.dirs" ]; then
  if cmp -s "$BK/.config/user-dirs.dirs" "$HOME/.config/user-dirs.dirs"; then
    rm -f -- "$BK/.config/user-dirs.dirs"          # rien n'a changé : pas de sauvegarde inutile
  else
    noter_silencieux "$(t "dossiers utilisateur (~/.config/user-dirs.dirs : dossiers vides inutiles retirés)" "user folders (~/.config/user-dirs.dirs: useless empty folders removed)")" "$(t "ancienne version : $BK/.config/user-dirs.dirs" "old version: $BK/.config/user-dirs.dirs")"
  fi
fi
if [ -e "$HOME/.config/gtk-3.0/bookmarks" ] || [ -L "$HOME/.config/gtk-3.0/bookmarks" ]; then
  backup .config/gtk-3.0/bookmarks || die "$(t "Sauvegarde des signets impossible : fichier laissé intact." "Couldn't back up bookmarks: file left untouched.")"
else
  echo ".config/gtk-3.0/bookmarks" >> "$BK/.created"
fi
python3 -I - "$HOME/.config/gtk-3.0/bookmarks" <<'PYEOF' 2>/dev/null || true
import os, subprocess, sys, urllib.parse
fichier = sys.argv[1]
os.makedirs(os.path.dirname(fichier), exist_ok=True)
lignes = open(fichier).read().splitlines() if os.path.exists(fichier) else []
deja = {l.split(" ")[0] for l in lignes}
maison = os.path.expanduser("~")
noms = {"DOWNLOAD": ("Downloads", "Téléchargements"), "DOCUMENTS": ("Documents",), "PICTURES": ("Pictures", "Images"),
        "MUSIC": ("Music", "Musique"), "VIDEOS": ("Videos", "Vidéos")}
for nom, secours in noms.items():
    try:
        d = subprocess.run(["xdg-user-dir", nom], capture_output=True, text=True).stdout.strip()
    except OSError:
        d = ""
    if not d or d == maison:            # dossiers utilisateur non configurés : noms courants
        d = next((os.path.join(maison, n) for n in secours if os.path.isdir(os.path.join(maison, n))), "")
    uri = "file://" + urllib.parse.quote(d)
    if d and os.path.isdir(d) and d != os.path.expanduser("~") and uri not in deja:
        lignes.append(uri)
tmp = fichier + ".nc-tmp"
with open(tmp, "w") as f:
    f.write("\n".join(lignes) + ("\n" if lignes else ""))
os.replace(tmp, fichier)               # d'un seul coup : jamais à moitié écrit
PYEOF
if [ -f "$BK/.config/gtk-3.0/bookmarks" ]; then
  if cmp -s "$BK/.config/gtk-3.0/bookmarks" "$HOME/.config/gtk-3.0/bookmarks"; then
    rm -f -- "$BK/.config/gtk-3.0/bookmarks"       # rien n'a changé : pas de sauvegarde inutile
  else
    noter_silencieux "$(t "signets de Nautilus (~/.config/gtk-3.0/bookmarks : Téléchargements, Documents, Images…)" "Nautilus bookmarks (~/.config/gtk-3.0/bookmarks: Downloads, Documents, Pictures…)")" "$(t "ancienne version : $BK/.config/gtk-3.0/bookmarks" "old version: $BK/.config/gtk-3.0/bookmarks")"
  fi
else
  noter_silencieux "$(t "signets de Nautilus (~/.config/gtk-3.0/bookmarks, fichier créé)" "Nautilus bookmarks (~/.config/gtk-3.0/bookmarks, file created)")" "$(t "pour revenir : supprimer ce fichier (il n'existait pas avant)" "to undo: delete this file (it didn't exist before)")"
fi

# Icônes sobres du terminal et des fichiers, aux couleurs du thème (remplacent le chat de kitty et le dauphin de Dolphin)
"$HOME/.local/bin/nc-icones" >/dev/null 2>&1 || true

# Navigateurs Chromium par XWayland (glisser un onglet entre fenêtres) : seulement si le réglage NAVIGATEURS_XWAYLAND vaut oui
# (nc-reglages → Fenêtres, non par défaut) ; sinon retire les copies de lanceurs que nc-navigateurs avait posées
"$HOME/.local/bin/nc-navigateurs" appliquer >/dev/null 2>&1 || true

# Tes réglages Hyprland personnels : fichier créé une seule fois avec des exemples, jamais remplacé ensuite
PERSO="$HOME/.config/hypr/perso.lua"
if [ ! -e "$PERSO" ]; then
  if [ "$NC_LANGUE" = en ]; then
    cat > "$PERSO" <<'PERSO_EN'
-- Your personal Hyprland settings: loaded last, never replaced by install.sh or nc-update.
-- Hyprland 0.55+ Lua format (https://wiki.hypr.land). Remove "--" at the start of a line to enable it.
--
-- Shortcuts without editing a file: nc-shortcut (add, change or disable the config's shortcuts).
-- Common settings (gaps, borders, touchpad, display…): nc-settings.
--
-- hl.bind("SUPER + B", hl.dsp.exec_cmd("firefox"), { description = "My shortcuts|Browser" })
-- hl.monitor({ output = "HDMI-A-1", mode = "preferred", position = "auto", scale = 1 })
-- (Screens: put your hl.monitor lines directly in this file, not inside hl.on or a timer, or the config may re-apply its own.)
-- hl.config({ general = { gaps_out = 6 }, decoration = { rounding = 10 } })
-- hl.on("hyprland.start", function() hl.exec_cmd("discord --start-minimized") end)
PERSO_EN
  else
    cat > "$PERSO" <<'PERSO_EOF'
-- Tes réglages Hyprland personnels : chargés en dernier, jamais remplacés par install.sh ni nc-maj.
-- Format Lua de Hyprland 0.55+ (https://wiki.hypr.land). Enlève « -- » devant une ligne pour l'activer.
--
-- Raccourcis sans éditer de fichier : nc-raccourci (ajouter, changer ou désactiver ceux de la config).
-- Réglages courants (espaces, bordures, pavé tactile, écran…) : nc-reglages.
--
-- hl.bind("SUPER + B", hl.dsp.exec_cmd("firefox"), { description = "Mes raccourcis|Navigateur" })
-- hl.monitor({ output = "HDMI-A-1", mode = "preferred", position = "auto", scale = 1 })
-- (Écrans : mets tes hl.monitor directement dans ce fichier, pas dans un hl.on ni un timer ; sinon la config les réapplique.)
-- hl.config({ general = { gaps_out = 6 }, decoration = { rounding = 10 } })
-- hl.on("hyprland.start", function() hl.exec_cmd("discord --start-minimized") end)
PERSO_EOF
  fi
  echo ".config/hypr/perso.lua" >> "$BK/.created"
fi
# Commandes nc-* (nc-maj…) trouvées aussi dans bash, sans attendre une reconnexion ni passer à zsh. ~/.local/bin passe
# devant /usr/bin (une seule fois, remis devant s'il y était déjà plus loin) : le Neovim récent qu'on y installe
# (étape 3b) l'emporte sur celui de la distribution. L'ancienne ligne (ajoutée seulement si absent, sans le remettre
# devant) est remplacée.
if [ -f "$HOME/.bashrc" ] || [ "$(basename "${SHELL:-}")" = bash ]; then
  nc_bash_ancien_titre='# noctalia-config : commandes nc-* (nc-maj…) dans ~/.local/bin'
  nc_bash_ancien='case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac'
  if ! grep -qF 'noctalia-config : ~/.local/bin en tête du PATH' "$HOME/.bashrc" 2>/dev/null; then
    [ -f "$HOME/.bashrc" ] && backup .bashrc
    if grep -qxF "$nc_bash_ancien" "$HOME/.bashrc" 2>/dev/null; then
      { grep -vxF -e "$nc_bash_ancien" -e "$nc_bash_ancien_titre" "$HOME/.bashrc" || true; } | ecrire_atomique "$HOME/.bashrc"
    fi
    { if [ -f "$HOME/.bashrc" ]; then cat "$HOME/.bashrc"; fi; cat <<'BASHRC_EOF'

# noctalia-config : ~/.local/bin en tête du PATH (commandes nc-*, Neovim récent), une seule fois
_nc_p=":$PATH:"; while case "$_nc_p" in *":$HOME/.local/bin:"*) true ;; *) false ;; esac; do _nc_p="${_nc_p%%":$HOME/.local/bin:"*}:${_nc_p#*":$HOME/.local/bin:"}"; done; _nc_p="${_nc_p#:}"; _nc_p="${_nc_p%:}"; export PATH="$HOME/.local/bin${_nc_p:+:$_nc_p}"; unset _nc_p
BASHRC_EOF
    } | ecrire_atomique "$HOME/.bashrc"
    # shellcheck disable=SC2088  # « ~/.bashrc » : texte affiché, le ~ n'a pas à être développé
    if [ -f "$BK/.bashrc" ]; then noter_silencieux "$(t "~/.bashrc : une ligne ajoutée (~/.local/bin en tête du PATH)" "~/.bashrc: one line added (~/.local/bin first in PATH)")" "$(t "ancienne version : $BK/.bashrc" "old version: $BK/.bashrc")"
    else echo ".bashrc" >> "$BK/.created"; noter_silencieux "$(t "~/.bashrc créé (~/.local/bin en tête du PATH)" "~/.bashrc created (~/.local/bin first in PATH)")" "$(t "pour revenir : supprimer ce fichier (il n'existait pas avant)" "to undo: delete this file (it didn't exist before)")"; fi
  fi
  unset nc_bash_ancien nc_bash_ancien_titre
fi
noter_repere() {
  local rel="$1" valeur="$2" cible="$HOME/$1"
  if [ -n "$valeur" ]; then
    if cmp -s -- "$cible" <(printf '%s\n' "$valeur"); then return 0; fi
    if [ -e "$cible" ] || [ -L "$cible" ]; then
      backup_cible "$rel"
    else
      printf '%s\n' "$rel" >> "$BK/.created"
    fi
    printf '%s\n' "$valeur" | ecrire_atomique "$cible"
  elif [ -e "$cible" ] || [ -L "$cible" ]; then
    backup "$rel"
    rm -f -- "$cible"
  fi
}

# La version du bureau et son rendu sont journalisés avant d'effacer le marqueur de mise à jour.
noter_version() {
  if [ "$MAJ" = 1 ]; then
    maj_fichiers finish "$BK" || die "$(t "Impossible de noter la version installée." "Could not record the installed version.")"
    MAJ_COMMENCE=0
  else
    local tete amont=""
    if [ -e "$REPO/.git" ] && tete="$(git -C "$REPO" rev-parse --verify HEAD 2>/dev/null)"; then
      mkdir -p "$HOME/.config/nc"
      if git -C "$REPO" rev-parse --verify -q '@{upstream}^{commit}' >/dev/null; then
        amont="$(git -C "$REPO" merge-base "$tete" '@{upstream}' 2>/dev/null || true)"
      fi
      noter_repere .config/nc/depot "$REPO"
      noter_repere .config/nc/version-installee "$tete"
      noter_repere .config/nc/version-amont "$amont"
    fi
    rm -f "$HOME/.config/nc/installation-en-cours"
  fi
  VERSION_NOTEE=1
}
dire_laisses() {
  [ "$MAJ" = 0 ] || [ -z "$BILAN_MAJ" ] ||
    maj_lignes "$(t "Fichiers à toi laissés de côté par cette mise à jour :" "Your files this update left alone:")$BILAN_MAJ"
}

# Clé de chiffrement de l'historique du presse-papiers : Noctalia ne la crée pas elle-même (64 caractères hexadécimaux
# aléatoires, lisible par toi seul). Générée une fois sur ce PC, jamais versionnée ni écrasée.
KEY="$HOME/.local/state/noctalia/storage.key"
if [ ! -s "$KEY" ]; then
  mkdir -p "$(dirname "$KEY")"
  if ( umask 077; od -An -N32 -tx1 /dev/urandom | tr -d ' \n' > "$KEY" ) && [ "$(wc -c < "$KEY")" = 64 ]; then
    chmod 600 "$KEY"; ok "$(t "Clé de l'historique du presse-papiers créée." "Clipboard history key created.")"
  else
    rm -f "$KEY"; warn "$(t "Clé du presse-papiers non créée : l'historique du presse-papiers ne fonctionnera pas." "Clipboard key not created: clipboard history won't work.")"
  fi
fi

[ "$MODE" = files ] && { noter_version; dire_laisses; say "$(t "Terminé (fichiers seulement)." "Done (files only).")"; info "$(t "Les configs du terminal (zsh) et de Neovim n'ont pas été touchées : relance sans --files-only pour les installer." "The terminal (zsh) and Neovim configs weren't touched: run again without --files-only to install them.")"; info "$(t "Assistant distant facultatif : nc-assistant configurer (URL et clé du serveur)." "Optional remote assistant: nc-assistant configurer (server URL and key).")"; exit 0; }

# Plugin nc-gestes compilé et chargé tout de suite s'il y a les en-têtes d'Hyprland (sinon rien : gestes natifs) ;
# ensuite nc-plugin-sync le refait au démarrage de la session, seulement quand Hyprland change. Avec PLUGIN_GESTES=non
# (ou la case décochée dans cette exécution : NC_PLUGIN_GESTES=non, exporté plus haut), nc-plugin-sync ne compile ni ne
# charge rien, et décharge le plugin s'il l'était
if have pkg-config && pkg-config --exists hyprland 2>/dev/null; then "$HOME/.local/bin/nc-plugin-sync" || true; fi

if [ "$FAMILY" = nixos ]; then
  info "$(t "NixOS : terminal (zsh, oh-my-zsh, powerlevel10k) et Neovim sont à déclarer dans ta configuration Nix ; .zshrc, .p10k.zsh et .config/nvim sont copiés s'ils sont absents, sinon sur ta réponse." "NixOS: terminal (zsh, oh-my-zsh, powerlevel10k) and Neovim are declared in your Nix configuration; .zshrc, .p10k.zsh and .config/nvim are copied if absent, otherwise on your answer.")"
else
# ── 3. Terminal : zsh + oh-my-zsh + powerlevel10k ─────────────────────────────
say "$(t "3. Terminal : zsh, oh-my-zsh, powerlevel10k (invite sur deux lignes, suggestions, couleurs)" "3. Terminal: zsh, oh-my-zsh, powerlevel10k (two-line prompt, suggestions, colors)")"
ZSH_DIR="$HOME/.oh-my-zsh"; ZC="$ZSH_DIR/custom"
declare -A REPOS=(
  ["$ZSH_DIR"]=https://github.com/ohmyzsh/ohmyzsh.git
  ["$ZC/themes/powerlevel10k"]=https://github.com/romkatv/powerlevel10k.git
  ["$ZC/plugins/zsh-autosuggestions"]=https://github.com/zsh-users/zsh-autosuggestions.git
  ["$ZC/plugins/zsh-syntax-highlighting"]=https://github.com/zsh-users/zsh-syntax-highlighting.git
  ["$ZC/plugins/fzf-tab"]=https://github.com/Aloxaf/fzf-tab.git
)
need=()
for d in "$ZSH_DIR" "$ZC/themes/powerlevel10k" "$ZC/plugins/zsh-autosuggestions" "$ZC/plugins/zsh-syntax-highlighting" "$ZC/plugins/fzf-tab"; do
  # Détecter un dépôt sans HEAD sans y toucher : il peut contenir des fichiers locaux.
  if [ ! -e "$d" ] && [ ! -L "$d" ] || { have git && [ -d "$d/.git" ] && ! git -C "$d" rev-parse --verify HEAD >/dev/null 2>&1; }; then need+=("$d"); fi
done
has_font() { fc-list : family 2>/dev/null | grep -i "CaskaydiaCove Nerd Font" >/dev/null; }
term_done=1
have zsh && have git && [ ${#need[@]} -eq 0 ] && has_font || term_done=0
for f in .zshrc .p10k.zsh; do cmp -s "$REPO/home/$f" "$HOME/$f" || term_done=0; done
[ "$(basename "$(getent passwd "$(id -un)" | cut -d: -f7)")" = zsh ] || term_done=0
if [ "$term_done" = 1 ]; then
  ok "$(t "Déjà en place (zsh par défaut, oh-my-zsh, powerlevel10k, police)." "Already set up (zsh as default shell, oh-my-zsh, powerlevel10k, font).")"
elif NC_QID=terminal ask "$(t "Installer la config du terminal (seulement ce qui manque) ?" "Install the terminal config (only what's missing)?")" o; then
  have zsh || pkg_try zsh
  have git || pkg_try git
  # Outils modernes du terminal (outils.zsh les utilise s'ils sont là). Un paquet absent de la distribution est ignoré
  # sans bruit : Debian 13 n'a pas yazi, Fedora n'a ni lazygit ni yazi. Debian : bat s'appelle batcat, fd fdfind.
  case "$FAMILY" in
    arch)   pkg_try fzf zoxide eza bat git-delta lazygit yazi fd ;;
    debian) pkg_try fzf zoxide eza bat git-delta lazygit fd-find ;;
    fedora) pkg_try fzf zoxide eza bat git-delta fd-find ;;
    suse)   pkg_try fzf zoxide eza bat git-delta lazygit yazi fd ;;
  esac
  if ! have zsh || ! have git; then
    warn "$(t "zsh ou git manquant : étape ignorée (installe-les puis relance)." "zsh or git missing: step skipped (install them, then run this again).")"
  else
    if [ ${#need[@]} -gt 0 ]; then
      info "$(t "Téléchargements depuis GitHub (dépôts officiels) :" "Downloads from GitHub (official repositories):")"
      for d in "${need[@]}"; do info "  ${REPOS[$d]}"; done
      if NC_QID=terminal ask "$(t "Les télécharger ?" "Download them?")" o; then
        for d in "${need[@]}"; do
          rel="${d#"$HOME/"}"
          if mkdir -p "$(dirname "$d")" && zd="$(mktemp -d "$d.nc-XXXXXX")"; then
            if avec_progres "$(t "Téléchargement de $(basename "$d")" "Downloading $(basename "$d")")" /dev/null git clone -q --depth 1 "${REPOS[$d]}" "$zd/depot"; then
              # Garder les thèmes et plugins présents sous le parent remplacé, sans déplacer leur sauvegarde.
              for enfant in "${!REPOS[@]}"; do
                [[ "$enfant" == "$d/"* ]] || continue
                [ -e "$enfant" ] || [ -L "$enfant" ] || continue
                if [ -d "$enfant/.git" ] && ! git -C "$enfant" rev-parse --verify HEAD >/dev/null 2>&1; then continue; fi
                cible="$zd/depot/${enfant#"$d/"}"
                mkdir -p "$(dirname "$cible")"
                cp -aT -- "$enfant" "$cible" || die "$(t "Copie impossible de $enfant : dépôt existant laissé intact." "Couldn't copy $enfant: existing repository left intact.")"
              done
              if [ -e "$d" ] || [ -L "$d" ]; then
                # Noter le remplacement avant le déplacement : même une interruption laisse un retour arrière sûr.
                if mkdir -p "$BK/$(dirname "$rel")" && printf '%s\n' "$rel" >> "$BK/.remplaces" && mv -T -- "$d" "$BK/$rel"; then
                  if ! mv -T -- "$zd/depot" "$d"; then
                    mv -T -- "$BK/$rel" "$d" || die "$(t "Restauration impossible de ~/$rel : ancienne version dans $BK/$rel." "Couldn't restore ~/$rel: previous version in $BK/$rel.")"
                    warn "$(t "mise en service impossible : $d" "couldn't activate: $d")"
                  fi
                else
                  warn "$(t "mise de côté impossible : $d" "couldn't move aside: $d")"
                fi
              elif mv -T -- "$zd/depot" "$d"; then
                echo "$rel" >> "$BK/.created"
              else
                warn "$(t "mise en service impossible : $d" "couldn't activate: $d")"
              fi
            else
              warn "$(t "téléchargement impossible : ${REPOS[$d]}" "download failed: ${REPOS[$d]}")"
            fi
            rm -rf -- "$zd"
          else
            warn "$(t "préparation impossible : $d" "couldn't prepare: $d")"
          fi
        done
      fi
    fi
    for f in .zshrc .p10k.zsh; do
      [ -f "$HOME/$f" ] && cmp -s "$REPO/home/$f" "$HOME/$f" && continue
      if [ -f "$HOME/$f" ]; then
        ask "$(t "Remplacer ton ~/$f (il sera sauvegardé) ?" "Replace your ~/$f (it will be backed up)?")" n || continue
        backup "$f"
      else
        echo "$f" >> "$BK/.created"
      fi
      ecrire_atomique "$HOME/$f" < "$REPO/home/$f"
    done
    ok "$(t "Config du terminal installée. Tes alias et réglages personnels : ~/.zshrc.perso" "Terminal config installed. Your own aliases and settings: ~/.zshrc.perso")"
    if [ "$(basename "$(getent passwd "$(id -un)" | cut -d: -f7)")" != zsh ]; then
      # Fedora : l'image de base n'a pas chsh (util-linux-user, devenu un alias de util-linux) ; ailleurs il est déjà là
      have chsh || case "$FAMILY" in fedora) pkg_try util-linux-user ;; suse) pkg_try shadow ;; debian) pkg_try passwd ;; arch) pkg_try util-linux ;; esac
      changer_shell() { # changer_shell [sudo]
        if "$@" chsh -s "$(command -v zsh)" "$(id -un)"; then ok "$(t "zsh est ton shell par défaut (à la prochaine connexion)." "zsh is your default shell (from your next login).")"
        else warn "$(t "Shell par défaut inchangé (mot de passe refusé ?). Plus tard : chsh -s $(command -v zsh)" "Default shell unchanged (wrong password?). Later: chsh -s $(command -v zsh)")"; fi
      }
      if ! have chsh; then info "$(t "Shell par défaut inchangé : la commande chsh est absente (installe le paquet qui la fournit, puis : chsh -s $(command -v zsh))." "Default shell unchanged: the chsh command is missing (install the package that provides it, then: chsh -s $(command -v zsh)).")"
      elif [ "${NC_UI:-0}" = 1 ]; then
        ask "$(t "Passer zsh en shell par défaut (il te demandera ton mot de passe) ?" "Set zsh as your default shell (it will ask for your password)?")" o && changer_shell sudo
      elif sans_tty; then info "$(t "Shell par défaut inchangé : chsh demande ton mot de passe, il faut un terminal (chsh -s $(command -v zsh))." "Default shell unchanged: chsh asks for your password, which needs a terminal (chsh -s $(command -v zsh)).")"
      else
        ask "$(t "Faire de zsh ton shell par défaut (il te demandera ton mot de passe) ?" "Make zsh your default shell (it will ask for your password)?")" o && changer_shell
      fi
    fi
  fi
  # Police du terminal (icônes de l'invite) : paquet sur Arch, sinon téléchargement depuis la page officielle de Nerd Fonts
  if ! has_font; then
    url=https://github.com/ryanoasis/nerd-fonts/releases/latest/download/CascadiaCode.zip
    info "$(t "Police du terminal (CaskaydiaCove Nerd Font) absente : $url" "Terminal font (CaskaydiaCove Nerd Font) missing: $url")"
    if have curl && have unzip && NC_QID=terminal ask "$(t "La télécharger dans ~/.local/share/fonts ?" "Download it to ~/.local/share/fonts?")" o; then
      fd="$HOME/.local/share/fonts/CaskaydiaCove"; zd="$(mktemp -d)"
      if curl -fsSL --retry 3 --connect-timeout 30 --max-time 900 -o "$zd/f.zip" "$url" && mkdir -p "$fd" && unzip -qo "$zd/f.zip" '*.ttf' -d "$fd"; then
        fc-cache -f "$fd" >/dev/null 2>&1 || true; ok "$(t "Police installée." "Font installed.")"
      else
        warn "$(t "Téléchargement de la police impossible." "Couldn't download the font.")"
      fi
      rm -rf "$zd"
    fi
  fi
fi

# ── 3b. Neovim (LazyVim) ──────────────────────────────────────────────────────
say "$(t "3b. Neovim : LazyVim avec ses extras (C/C++, JavaScript, formatage, Git…)" "3b. Neovim: LazyVim with its extras (C/C++, JavaScript, formatting, Git…)")"
NV="$HOME/.config/nvim"
# Déjà fait : même config que le dépôt, plugins téléchargés, Neovim assez récent et outils essentiels présents
# (gitui et tree-sitter sont facultatifs : absents de certaines distributions, ils ne bloquent rien)
nv_bin() { if [ -x "$HOME/.local/bin/nvim" ]; then echo "$HOME/.local/bin/nvim"; else command -v nvim || true; fi; }   # celui du terminal
nv_ver() { local b; b="$(nv_bin)"; [ -n "$b" ] && "$b" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true; }
nv_tools=()
for c in git rg gcc make node npm; do have "$c" || nv_tools+=("$c"); done
have fd || have fdfind || nv_tools+=(fd)
nv="$(nv_ver)"; { [ -n "$nv" ] && ver_ge "$nv" 0.11.2; } || nv_tools+=("neovim 0.11.2+")
# « À jour » : identique au dépôt, ou déjà installée depuis cette version du dépôt (LazyVim retouche ensuite ses
# fichiers, et tes propres modifications sont gardées tant que la config du dépôt ne change pas)
NV_STAMP="$STATE/nvim-installe"
NV_SUM="$(cd "$REPO/home/.config/nvim" && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-16)"
nv_same=0
if [ -d "$NV" ] && { diff -rq "$REPO/home/.config/nvim" "$NV" >/dev/null 2>&1 || [ "$(cat "$NV_STAMP" 2>/dev/null)" = "$NV_SUM" ]; }; then
  nv_same=1; mkdir -p "$STATE"; echo "$NV_SUM" > "$NV_STAMP"
fi
nv_plugins=0; [ -d "${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/LazyVim" ] && nv_plugins=1
if [ "$nv_same" = 1 ] && [ "$nv_plugins" = 1 ]; then
  nv_q="$(t "Config déjà à jour ; installer les outils manquants (${nv_tools[*]}) ?" "Config already up to date; install the missing tools (${nv_tools[*]})?")"
else
  nv_q="$(t "Installer la config Neovim (seulement ce qui manque) ?" "Install the Neovim config (only what's missing)?")"
fi
if [ "$nv_same" = 1 ] && [ "$nv_plugins" = 1 ] && [ ${#nv_tools[@]} -eq 0 ]; then
  ok "$(t "Déjà en place (config, plugins et outils)." "Already set up (config, plugins and tools).")"
elif NC_QID=neovim ask "$nv_q" o; then
  # Outils dont LazyVim et ses extras ont besoin (noms selon la distribution ; déjà installés ou absents : ignorés)
  case "$FAMILY" in
    arch)   pkg_try neovim git ripgrep fd gcc make nodejs npm tree-sitter-cli gitui ;;
    fedora) pkg_try neovim git ripgrep fd-find gcc make tree-sitter-cli gitui
            # Fedora 44 : nodejs24 / nodejs24-npm (plus de paquet « nodejs ») ; demandés par la commande fournie
            have node || sudo dnf install -y /usr/bin/node /usr/bin/npm >/dev/null 2>&1 || true ;;
    # python3-venv : Mason installe ruff et le serveur Python (extra Python) dans un environnement virtuel, que Debian
    # et Ubuntu séparent de python3. Pas de gitui : absent de trixie et des backports, et l'extra LazyVim util.gitui
    # le fait installer par Mason
    debian) pkg_try neovim git ripgrep fd-find gcc make nodejs npm tree-sitter-cli python3-venv ;;
    suse)   pkg_try neovim git ripgrep fd gcc make nodejs-default npm-default tree-sitter gitui ;;
  esac
  nv="$(nv_ver)"
  # Neovim trop ancien dans la distribution (Debian 13 : 0.10) : version officielle de neovim.io dans ~/.local
  if [ -z "$nv" ] || ! ver_ge "$nv" 0.11.2; then
    case "$(uname -m)" in x86_64) na=nvim-linux-x86_64 ;; aarch64) na=nvim-linux-arm64 ;; *) na="" ;; esac
    url="https://github.com/neovim/neovim/releases/latest/download/$na.tar.gz"
    info "$(t "Neovim ${nv:-absent}$([ -n "$nv" ] && echo " (trop ancien)") : LazyVim demande la 0.11.2 ou plus." "Neovim ${nv:-missing}$([ -n "$nv" ] && echo " (too old)"): LazyVim needs 0.11.2 or later.")"
    if [ -n "$na" ] && have curl && NC_QID=neovim ask "$(t "Installer la version officielle de Neovim dans ~/.local (depuis $url) ?" "Install the official Neovim release in ~/.local (from $url)?")" o; then
      if mkdir -p "$HOME/.local/opt" "$HOME/.local/bin" && zd="$(mktemp -d "$HOME/.local/opt/.nvim-XXXXXX")"; then
        # L'extraction se fait sur le système de fichiers de la cible, avant de déplacer l'ancienne version.
        if curl -fsSL --retry 3 --connect-timeout 30 --max-time 900 -o "$zd/nvim.tar.gz" "$url" &&
           tar -xzf "$zd/nvim.tar.gz" -C "$zd" && [ -x "$zd/$na/bin/nvim" ]; then
          ancien=""
          if [ -e "$HOME/.local/opt/$na" ] || [ -L "$HOME/.local/opt/$na" ]; then
            ancien="$(mktemp -d "$HOME/.local/opt/.nvim-ancien-XXXXXX")" || ancien=""
            if [ -n "$ancien" ] && ! mv -T -- "$HOME/.local/opt/$na" "$ancien/$na"; then
              rmdir "$ancien"; ancien=""
            fi
            if [ -z "$ancien" ]; then warn "$(t "Ancienne version de Neovim impossible à mettre de côté." "Couldn't move aside the previous Neovim version.")"; fi
          fi
          if { [ -n "$ancien" ] || { [ ! -e "$HOME/.local/opt/$na" ] && [ ! -L "$HOME/.local/opt/$na" ]; }; } &&
             mv -T -- "$zd/$na" "$HOME/.local/opt/$na"; then
            if ln -sfn "$HOME/.local/opt/$na/bin/nvim" "$HOME/.local/bin/nvim"; then
              [ -z "$ancien" ] || rm -rf -- "$ancien"
              nv="$(nv_ver)"; ok "$(t "Neovim $nv installé (~/.local/bin/nvim)." "Neovim $nv installed (~/.local/bin/nvim).")"
            else
              rm -rf -- "$HOME/.local/opt/$na"
              [ -z "$ancien" ] || mv -T -- "$ancien/$na" "$HOME/.local/opt/$na" || die "$(t "Restauration de Neovim impossible : ancienne version dans $ancien." "Couldn't restore Neovim: previous version in $ancien.")"
              warn "$(t "Mise en service de Neovim impossible." "Couldn't activate Neovim.")"
            fi
          else
            [ -z "$ancien" ] || mv -T -- "$ancien/$na" "$HOME/.local/opt/$na" || die "$(t "Restauration de Neovim impossible : ancienne version dans $ancien." "Couldn't restore Neovim: previous version in $ancien.")"
            warn "$(t "Mise en service de Neovim impossible." "Couldn't activate Neovim.")"
          fi
          [ -z "$ancien" ] || rmdir "$ancien" 2>/dev/null || true
        else
          warn "$(t "Téléchargement de Neovim impossible." "Couldn't download Neovim.")"
        fi
        rm -rf -- "$zd"
      else
        warn "$(t "Préparation de Neovim impossible." "Couldn't prepare Neovim.")"
      fi
    fi
    if [ -z "$nv" ] || ! ver_ge "$nv" 0.11.2; then
      warn "$(t "Neovim 0.11.2 ou plus manquant : config copiée quand même, elle servira dès qu'il sera installé." "Neovim 0.11.2 or later missing: config copied anyway; it will be used once Neovim is installed.")"
    fi
  fi
  if [ "$nv_same" = 1 ]; then
    ok "$(t "Config Neovim déjà à jour." "Neovim config already up to date.")"
  elif [ ! -e "$NV" ] || ask "$(t "Remplacer ta config ~/.config/nvim (elle sera sauvegardée) ?" "Replace your ~/.config/nvim config (it will be backed up)?")" n; then
    if [ -e "$NV" ]; then backup .config/nvim; rm -rf "$NV"; else echo ".config/nvim" >> "$BK/.created"; fi
    mkdir -p "$HOME/.config" && cp -a "$REPO/home/.config/nvim" "$NV"
    mkdir -p "$STATE"; echo "$NV_SUM" > "$NV_STAMP"
    ok "$(t "Config Neovim installée." "Neovim config installed.")"
    nv_plugins=0
  fi
  # Plugins aux versions exactes de lazy-lock.json (sinon ils s'installent au premier lancement)
  if [ "$nv_plugins" = 0 ] && [ -n "$nv" ] && ver_ge "$nv" 0.11.2 && diff -rq "$REPO/home/.config/nvim" "$NV" >/dev/null 2>&1; then
    # Téléchargement en arrière-plan, avec l'avancement affiché (plugins présents / plugins du lock) ;
    # abandon au bout de 10 minutes (connexion lente) : ils s'installeront alors au premier lancement de nvim.
    nv_total="$(grep -c '"branch"' "$NV/lazy-lock.json" 2>/dev/null || echo '?')"
    nv_lazy="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy"
    info "$(t "Téléchargement des plugins Neovim ($nv_total, une à cinq minutes selon la connexion)…" "Downloading Neovim plugins ($nv_total, one to five minutes depending on the connection)…")"
    timeout 600 "$(nv_bin)" --headless "+Lazy! restore" +qa >/dev/null 2>&1 5>&- &
    nv_pid=$!
    while kill -0 "$nv_pid" 2>/dev/null; do
      printf '\r   %s / %s plugins' "$(find "$nv_lazy" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l)" "$nv_total"
      sleep 2
    done
    printf '\r%60s\r' ''
    if wait "$nv_pid"; then ok "$(t "Plugins Neovim installés." "Neovim plugins installed.")"
    else warn "$(t "Plugins non installés maintenant : ils s'installeront au premier lancement de nvim." "Plugins not installed now: they'll install the first time you start nvim.")"; fi
  fi
fi

fi   # fin du « sinon » NixOS (étapes 3 et 3b)
# ── 3c. Firefox ──────────────────────────────────────────────────────────────
# Préférences (user.js) et style de l'île (chrome/userChrome.css) dans le profil Firefox par défaut : facultatif,
# proposé seulement si Firefox a un profil ici ; « nc-firefox desinstaller » pour revenir en arrière
if "$HOME/.local/bin/nc-firefox" profil >/dev/null 2>&1; then
  say "$(t "3c. Firefox : préférences et style de l'île dans ton profil (facultatif)" "3c. Firefox: preferences and island style in your profile (optional)")"
  if "$HOME/.local/bin/nc-firefox" etat >/dev/null 2>&1; then
    ok "$(t "Déjà en place." "Already set up.")"
  elif NC_QID=firefox ask "$(t "Installer la config Firefox (user.js, userChrome.css ; Firefox à relancer ; nc-firefox desinstaller l'enlève) ?" "Install the Firefox config (user.js, userChrome.css; restart Firefox; nc-firefox uninstall removes it)?")" n; then
    "$HOME/.local/bin/nc-firefox" installer || warn "$(t "Config Firefox non installée." "Firefox config not installed.")"
  fi
fi

# ── 3d. npm : paquets globaux dans ~/.local ──────────────────────────────────
# Codex, Gemini CLI, Claude Code et OpenCode se mettent à jour seuls par « npm install -g » : installés avec sudo dans
# le préfixe du système (/usr, /usr/local), ils échouent alors en EACCES. Avec prefix=~/.local, npm installe sans sudo
# et les commandes vont dans ~/.local/bin, déjà en tête du PATH (zsh, bash, session uwsm). Rien n'est fait sans « oui »
# (sans terminal : réponse par défaut, non), sudo n'est jamais appelé : la copie du système, tu la retires toi-même.
npm_ecrivable() { # npm_ecrivable PRÉFIXE -> vrai si npm peut y installer sans sudo (PRÉFIXE/lib/node_modules et PRÉFIXE/bin)
  local d c
  for d in "$1/lib/node_modules" "$1/bin"; do
    c="$d"; while [ ! -e "$c" ] && [ "$c" != / ]; do c="$(dirname "$c")"; done
    [ -w "$c" ] || return 1
  done
}
npm_proprietaire() { # npm_proprietaire DOSSIER -> paquet de la distribution qui le possède (rien s'il vient de « sudo npm »)
  local p=""
  have pacman && p="$(pacman -Qqo "$1" 2>/dev/null | head -1)"
  [ -z "$p" ] && have dpkg-query && p="$(dpkg-query -S "$1" 2>/dev/null | head -1 | cut -d: -f1)"
  [ -z "$p" ] && have rpm && p="$(rpm -qf --qf '%{NAME}\n' "$1" 2>/dev/null | head -1)" || true
  printf '%s' "$p"
}
if have npm; then
  npm_pref="$(sonder 20s "npm config get prefix" npm config get prefix | tail -1 || true)"
  if [ "${npm_pref#/}" = "$npm_pref" ]; then
    warn "$(t "npm ne répond pas (Node trop ancien pour cette version de npm ?) : nc-diag le vérifie." "npm doesn't respond (Node too old for this npm version?): nc-diag checks it.")"
  elif ! npm_ecrivable "$npm_pref"; then
    say "$(t "3d. npm : paquets globaux dans ~/.local, sans sudo" "3d. npm: global packages in ~/.local, without sudo")"
    # Les IA installées par « sudo npm » dans ce préfixe (pas celles d'un paquet de la distribution, mises à jour avec le système)
    npm_ias=()
    for p in @openai/codex @google/gemini-cli @anthropic-ai/claude-code opencode-ai; do
      [ -f "$npm_pref/lib/node_modules/$p/package.json" ] || continue
      proprio="$(npm_proprietaire "$npm_pref/lib/node_modules/$p")"
      if [ -n "$proprio" ]; then
        info "$(t "$p : paquet $proprio de ta distribution, mis à jour avec le système." "$p: $proprio package from your distribution, updated with the system.")"
      else
        npm_ias+=("$p")
      fi
    done
    info "$(t "npm installe ses paquets globaux dans $npm_pref, où tu ne peux pas écrire : Codex, Gemini CLI, Claude Code ou OpenCode ne peuvent pas s'y mettre à jour seuls (erreur EACCES)." "npm installs its global packages in $npm_pref, where you can't write: Codex, Gemini CLI, Claude Code or OpenCode can't update themselves there (EACCES error).")"
    if ask "$(t "Installer désormais les paquets globaux de npm dans ~/.local (npm config set prefix ~/.local, sans sudo) ?" "Install npm's global packages in ~/.local from now on (npm config set prefix ~/.local, without sudo)?")" n; then
      if npm config set prefix "$HOME/.local" && npm_ecrivable "$HOME/.local"; then
        hash -r
        ok "$(t "npm installe maintenant dans ~/.local (commandes dans ~/.local/bin)." "npm now installs in ~/.local (commands in ~/.local/bin).")"
        for p in ${npm_ias[@]+"${npm_ias[@]}"}; do
          if ask "$(t "$p est dans $npm_pref : le réinstaller dans ~/.local, sans sudo (npm install -g $p) ?" "$p is in $npm_pref: reinstall it in ~/.local, without sudo (npm install -g $p)?")" n; then
            if npm install -g --prefix "$HOME/.local" "$p"; then
              ok "$(t "$p installé dans ~/.local : il pourra se mettre à jour seul." "$p installed in ~/.local: it can update itself.")"
              info "$(t "Ancienne copie du système, à retirer toi-même :" "Old system copy, to remove yourself:") sudo npm uninstall -g --prefix $npm_pref $p"
            else
              warn "$(t "$p non réinstallé ; la copie de $npm_pref reste en place." "$p not reinstalled; the copy in $npm_pref stays in place.")"
            fi
          fi
        done
      else
        warn "$(t "Préfixe de npm non changé." "npm prefix not changed.")"
      fi
    else
      info "$(t "Rien n'est changé. Pour le faire plus tard : npm config set prefix ~/.local" "Nothing changed. To do it later: npm config set prefix ~/.local")$([ ${#npm_ias[@]} -gt 0 ] && printf ' ; npm install -g %s' "${npm_ias[*]}")"
    fi
  fi
fi

# ── 4. Services de la session ────────────────────────────────────────────────
say "$(t "4. Services de ta session" "4. Your session's services")"
# nc-noeud.service (JARVIS pilote ce PC) n'est jamais activé ici : seulement par nc-reglages → Intelligence artificielle
# → « Laisser JARVIS piloter ce PC » ; déjà actif, il est relancé plus bas pour prendre la nouvelle version
UNITS=(noctalia.service nc-carousel-thumbs.service nc-profile-sync.service nc-pouls.service nc-ecran-externe.service nc-couvercle.service nc-bt-appel.service)
[ "$ILE" = quickshell ] && UNITS+=(nc-ile.service)
[ "$KDE_POLKIT" = 1 ] && UNITS+=(plasma-polkit-agent.service)
MINUTERIES=(nc-theme-sync.path nc-carousel-thumbs.path nc-maj-verif.timer nc-paquets.timer nc-alertes.timer hypridle.service)
# En mise à jour, une unité que ta session avait déjà garde ton choix : désactivée ou arrêtée à la main, elle le reste. Sauf
# l'île et l'agent des mots de passe, qui suivent ce que l'installeur vient de choisir
connue() {
  case "$1" in nc-ile.service|plasma-polkit-agent.service) return 1 ;; esac
  case $'\n'"${UNITES_AVANT:-}" in *$'\n'"$1 "*) ;; *) return 1 ;; esac
}
a_activer() { # a_activer UNITÉ… : celles à activer, dans A_ACTIVER
  local u; A_ACTIVER=()
  for u in "$@"; do connue "$u" || A_ACTIVER+=("$u"); done
}
a_relancer() { # a_relancer UNITÉ… : celles à relancer, dans A_RELANCER
  local u; A_RELANCER=()
  for u in "$@"; do
    if connue "$u" && ! { [ "$u" = noctalia.service ] && [ "$NOCT_WAS_ACTIVE" = 1 ]; }; then
      case "$(systemctl --user is-active "$u" 2>/dev/null || true)" in
        active|activating|reloading) ;;
        failed) systemctl --user is-enabled --quiet "$u" 2>/dev/null || continue ;;
        *) continue ;;
      esac
    fi
    A_RELANCER+=("$u")
  done
}
if systemctl --user daemon-reload >/dev/null 2>&1; then
  a_activer "${UNITS[@]}"
  [ ${#A_ACTIVER[@]} = 0 ] || systemctl --user enable "${A_ACTIVER[@]}" >/dev/null 2>&1 || true
  [ "$ILE" = quickshell ] || systemctl --user disable --now nc-ile.service >/dev/null 2>&1 || true
  # Anciennes barres / shells (config d'avant : Waybar, HyprPanel, AGS, eww…) qui démarreraient avec la session par
  # un service ou un lancement automatique : désactivés après une question (rien n'est désinstallé)
  barres=(); demarrages=()
  for b in waybar hyprpanel ags eww polybar; do
    systemctl --user is-enabled "$b.service" >/dev/null 2>&1 && barres+=("$b")
  done
  for f in "$HOME"/.config/autostart/*.desktop /etc/xdg/autostart/*.desktop; do
    [ -f "$f" ] || continue
    grep -qiE '^Hidden=true' "$f" && continue
    grep -qE '^Exec=.*\b(waybar|hyprpanel|ags|eww|polybar|swaync|dunst|mako)\b' "$f" && demarrages+=("$f")
  done
  if [ ${#barres[@]} -gt 0 ] || [ ${#demarrages[@]} -gt 0 ]; then
    info "$(t "Ton ancienne config démarre encore : ${barres[*]} ${demarrages[*]##*/}" "Your old config still starts: ${barres[*]} ${demarrages[*]##*/}")"
    if ask "$(t "Les désactiver (la barre de Noctalia et l'île les remplacent ; rien n'est désinstallé) ?" "Disable them (Noctalia's bar and the island replace them; nothing is uninstalled)?")" o; then
      # mask, pas disable : sur Debian, waybar.service est activé pour tous les utilisateurs et reviendrait
      for b in "${barres[@]}"; do
        systemctl --user stop "$b.service" >/dev/null 2>&1
        systemctl --user mask "$b.service" >/dev/null 2>&1 && noter_silencieux "$(t "$b.service masqué (ancienne barre)" "$b.service masked (old bar)")" "$(t "pour revenir : systemctl --user unmask $b.service" "to undo: systemctl --user unmask $b.service")"
      done
      mkdir -p "$HOME/.config/autostart"
      for f in "${demarrages[@]}"; do
        n="$HOME/.config/autostart/$(basename "$f")"
        if [ "$f" = "$n" ]; then backup ".config/autostart/$(basename "$f")"; else cp "$f" "$n"; echo ".config/autostart/$(basename "$f")" >> "$BK/.created"; fi
        # Dans [Desktop Entry] : en fin de fichier, la ligne tomberait dans un autre groupe (« Desktop Action ») et serait ignorée
        sed -i --follow-symlinks -E '/^Hidden=/Id; s/^\[Desktop Entry\][[:space:]]*$/&\nHidden=true/' "$n"
      done
      for b in waybar hyprpanel eww polybar; do pkill -x "$b" 2>/dev/null || true; done
      ok "$(t "Ancienne barre désactivée." "Old bar disabled.")"
    fi
  fi
  # Démons de notifications lancés à la demande (dunst, mako, swaync) : ils prendraient la place de l'île ou de Noctalia
  for d in dunst mako swaync; do
    if [ -n "$(systemctl --user list-unit-files "$d.service" --no-legend 2>/dev/null)" ] && ! systemctl --user is-enabled "$d.service" 2>/dev/null | grep -x masked >/dev/null; then
      systemctl --user mask --now "$d.service" >/dev/null 2>&1 && noter_silencieux "$(t "$d.service masqué (notifications : l'île ou Noctalia les remplace)" "$d.service masked (notifications: the island or Noctalia replaces it)")" "$(t "pour revenir : systemctl --user unmask $d.service" "to undo: systemctl --user unmask $d.service")" && info "$(t "$d (notifications) désactivé : les notifications passent par $([ "$ILE" = quickshell ] && echo "l'île" || echo "Noctalia")." "$d (notifications) disabled: notifications go through $([ "$ILE" = quickshell ] && echo "the island" || echo "Noctalia").")"
    fi
  done
  # Dossier des fonds différent du défaut : le .path le surveille (drop-in), avant son démarrage
  "$HOME/.local/bin/nc-carousel-thumbs" --surveillance >/dev/null 2>&1 || true
  a_activer "${MINUTERIES[@]}"
  if [ ${#A_ACTIVER[@]} = 0 ]; then :
  elif systemctl --user enable --now "${A_ACTIVER[@]}" >/dev/null 2>&1; then
    noter_silencieux "$(t "services et minuteries systemd de ta session" "systemd services and timers of your session") (${A_ACTIVER[*]})" "$(t "pour les arrêter : systemctl --user disable --now NOM (une mise à jour ne les rallume pas)" "to stop them: systemctl --user disable --now NAME (an update doesn't turn them back on)")"
  else
    warn "$(t "Certains services n'ont pas pu démarrer maintenant : ils démarreront à la prochaine session." "Some services couldn't start now: they'll start in your next session.")"
  fi
  "$HOME/.local/bin/nc-theme-sync" >/dev/null 2>&1 || true
  # Première installation : quelques choix, tout de suite (tout se change ensuite avec nc-reglages)
  if [ "$PREMIERE" = 1 ]; then
    # Un réglage refusé ne doit pas arrêter l'installation : dit, et à refaire dans nc-reglages
    regle() { "$HOME/.local/bin/nc-reglages" set "$1" "$2" >/dev/null 2>&1 || warn "$(t "Réglage non enregistré : $1 (à refaire dans nc-reglages)" "Setting not saved: $1 (set it again in nc-settings)")"; }
    say "$(t "Quelques choix pour commencer (modifiables ensuite : nc-reglages)" "A few choices to start with (you can change them later: nc-settings)")"
    choisir "$(t "Style du bureau :" "Desktop style:")" "noctalia-config $(t "(les couleurs de ton fond d'écran)" "(your wallpaper's colors)")" "Apple (macOS, iPhone)" \
      "$(t "Noir pur (écran OLED)" "Pure black (OLED display)")" "Nord" "Catppuccin"
    case "$CHOIX" in 2) regle STYLE apple ;; 3) regle STYLE oled ;; 4) regle STYLE nord ;; 5) regle STYLE catppuccin ;; esac
    ask "$(t "Thème sombre ?" "Dark theme?")" o || regle THEME_MODE light
    ask "$(t "Changer de fond d'écran tout seul toutes les 10 minutes ?" "Change the wallpaper automatically every 10 minutes?")" o || regle FONDS_ROTATION non
    ask "$(t "Couper les notifications la nuit (22 h à 7 h) ?" "Silence notifications at night (10 PM to 7 AM)?")" n && regle NPD_NUIT oui
    if [ "$LAPTOP" = 1 ]; then
      choisir "$(t "Couvercle fermé :" "Lid closed:")" "$(t "Mise en veille" "Sleep")" "$(t "L'écran s'éteint, le PC continue (téléchargements, musique…)" "The screen turns off, the PC keeps running (downloads, music…)")"
      [ "$CHOIX" = 2 ] && regle COUVERCLE ecran
    fi
    choisir "$(t "Un appui sur le bouton d'arrêt :" "Pressing the power button:")" "$(t "Une petite surprise (des doigts partout)" "A little surprise (fingers everywhere)")" "$(t "Des confettis" "Confetti")" \
      "$(t "Le menu Éteindre / Redémarrer / Veille" "The Shut Down / Restart / Sleep menu")" "$(t "Éteindre, comme d'habitude" "Shut down, as usual")"
    case "$CHOIX" in 2) regle BOUTON_ARRET confettis ;; 3) regle BOUTON_ARRET menu ;; 4) regle BOUTON_ARRET eteindre ;; esac
    ask "$(t "Tableau de bord Santé Garmin (connecteur non officiel) ?" "Garmin health dashboard (unofficial connector)?")" n && GARMIN=1
    ok "$(t "C'est noté." "Got it.")"
  fi
  # Tes réglages (nc-reglages) : ~/.config/nc/reglages.conf n'est jamais touché ; ce qui en est tiré (veille, terminal)
  # est refait d'après la nouvelle version de la config
  "$HOME/.local/bin/nc-reglages" appliquer >/dev/null 2>&1 || true
  "$HOME/.local/bin/nc-verrou-place" >/dev/null 2>&1 || true     # écran de verrouillage centré sur l'écran réel
  # Portails choisis pour Hyprland (~/.config/xdg-desktop-portal) : pris en compte tout de suite
  systemctl --user try-restart xdg-desktop-portal.service >/dev/null 2>&1 || true
  systemctl --user try-restart nc-noeud.service >/dev/null 2>&1 || true   # seulement s'il tourne déjà
  # Claude Code dans l'île (comme l'appli coucou) : ses étapes, sa fin, ses demandes ; hooks dans ~/.claude/settings.json
  if [ "$ILE" = quickshell ] && { have claude || [ -d "$HOME/.claude" ]; } &&
     ! grep -q "nc-claude hook" "$HOME/.claude/settings.json" 2>/dev/null &&
     ! grep -qx 'CLAUDE_ILE=non' "$HOME/.config/nc/reglages.conf" 2>/dev/null; then
    info "$(t "Claude Code est installé : l'île peut montrer ce qu'il fait et répondre à ses demandes (comme l'appli coucou)." "Claude Code is installed: the island can show what it's doing and answer its requests (like the coucou app).")"
    if NC_QID=ile-agents ask "$(t "L'afficher dans l'île ?" "Show it in the island?")" o; then "$HOME/.local/bin/nc-claude" installer | head -1
    else printf 'CLAUDE_ILE=non\n' >> "$HOME/.config/nc/reglages.conf"; fi
  fi
  # Les autres IA (Antigravity, opencode, Codex, Gemini CLI, Cursor, Copilot, Qwen, Kiro, Amp) : déjà branchées, remises
  # au format du jour sans rien demander ; nouvelles (installées, pas refusées), une seule question pour toutes
  if [ "$ILE" = quickshell ]; then
    "$HOME/.local/bin/nc-claude" actualiser >/dev/null 2>&1 || true
    ias="$("$HOME/.local/bin/nc-claude" detecter 2>/dev/null || true)"
    if [ -n "$ias" ]; then
      info "$(t "IA installées : $ias. L'île peut montrer ce qu'elles font, quand elles ont fini, et te laisser leur écrire." "AI tools installed: $ias. The island can show what they're doing and when they're done, and let you write to them.")"
      if NC_QID=ile-agents ask "$(t "Les afficher dans l'île ?" "Show them in the island?")" o; then
        for ia in $ias; do "$HOME/.local/bin/nc-claude" installer "$ia" | head -1; done
        case " $ias " in *" codex "*) info "$(t "Codex : ouvre-le et tape /hooks une fois pour approuver ses nouveaux hooks." "Codex: open it and type /hooks once to approve its new hooks.")" ;; esac
      else
        for ia in $ias; do printf '%s_ILE=non\n' "$(printf %s "$ia" | tr a-z A-Z)" >> "$HOME/.config/nc/reglages.conf"; done
      fi
    fi
  fi
  systemctl --user start nc-carousel-thumbs.service >/dev/null 2>&1 || true
  if [ "$NOCT_WAS_ACTIVE" = 1 ] || systemctl --user is-active --quiet graphical-session.target 2>/dev/null; then
    if [ "$copied" -gt 0 ] || [ "$migrated" = 1 ]; then
      # Session ouverte et fichiers changés : services relancés avec leur nouvelle config (la barre et l'île disparaissent
      # un instant : une ligne avant, pour que personne ne croie à une panne)
      info "$(t "La barre et l'île vont se relancer quelques secondes." "The bar and the island will restart for a few seconds.")"
      a_relancer noctalia.service nc-profile-sync.service nc-pouls.service nc-ecran-externe.service nc-couvercle.service nc-bt-appel.service hypridle.service
      [ ${#A_RELANCER[@]} = 0 ] || systemctl --user restart "${A_RELANCER[@]}" 2>/dev/null || true
      [ "$ILE" = quickshell ] && { systemctl --user restart nc-ile.service 2>/dev/null || true; }
    else
      a_relancer noctalia.service nc-pouls.service
      [ ${#A_RELANCER[@]} = 0 ] || systemctl --user start "${A_RELANCER[@]}" 2>/dev/null || true   # rien n'a changé : simplement relancés
      [ "$ILE" = quickshell ] && { systemctl --user start nc-ile.service 2>/dev/null || true; }
    fi
    [ "$KDE_POLKIT" = 1 ] && { systemctl --user start plasma-polkit-agent.service 2>/dev/null || true; }
  fi
  ok "$(t "Services activés." "Services enabled.")"
  if ! systemctl --user is-active --quiet graphical-session.target 2>/dev/null; then
    info "$(t "Pour que la barre démarre à l'ouverture de session, choisis la session « Hyprland (uwsm-managed) » sur l'écran de connexion." "For the bar to start when you log in, pick the “Hyprland (uwsm-managed)” session on the login screen.")"
  fi
else
  warn "$(t "Pas de session utilisateur active (installation depuis un terminal de connexion ou SSH ?) : services non activés." "No active user session (installing from a login console or over SSH?): services not enabled.")"
  info "$(t "Dans ta session Hyprland, lance :" "In your Hyprland session, run:") systemctl --user enable --now noctalia.service nc-profile-sync.service nc-pouls.service nc-ecran-externe.service nc-couvercle.service nc-bt-appel.service ${MINUTERIES[*]}$([ "$ILE" = quickshell ] && echo " nc-ile.service")"
fi
# Le bureau est complet : la version est notée ici, pour que Ctrl+C à une question facultative ne défasse rien
noter_version
# Santé Garmin (--garmin ou la question) : aussi sans session systemd ; un échec n'arrête pas l'installation
if [ "$GARMIN" = 1 ] && "$HOME/.local/bin/nc-reglages" set GARMIN_ACTIF oui >/dev/null; then
  NCG="$HOME/.local/bin/nc-garmin"; [ "${NC_INSTALLER_TEST:-}" = 1 ] && [ -n "${NC_GARMIN_BIN:-}" ] && NCG="$NC_GARMIN_BIN"   # faux outil des tests
  "$NCG" installer ||
    warn "$(t "Le connecteur Garmin n'a pas pu s'installer : réessaie depuis nc-reglages → Santé Garmin." "The Garmin connector could not be installed: try again from nc-settings → Garmin Health.")"
fi

# Assistant distant : mêmes fichiers et dépendances sur toutes les distributions, même sans Quickshell/systemd.
# Pas de configuration automatique sans terminal, ni de remplacement d'une connexion existante lors de nc-maj.
if [ -e "$HOME/.config/nc/assistant.conf" ]; then
  ok "$(t "Configuration de l'assistant distant préservée." "Remote assistant configuration preserved.")"
elif [ "${NC_UI:-0}" = 1 ]; then
  warn "$(t "Assistant distant non configuré ici (il faut un terminal) ; lance nc-assistant configurer plus tard." "Remote assistant not configured here (needs a terminal); run nc-assistant configurer later.")"
elif { true </dev/tty; } 2>/dev/null && ask "$(t "Connecter un assistant distant (serveur déjà installé) ?" "Connect a remote assistant (server already installed)?")" n; then
  "$HOME/.local/bin/nc-assistant" configurer </dev/tty ||
    warn "$(t "Connexion non configurée ; tu pourras lancer nc-assistant configurer plus tard." "Connection not configured; run nc-assistant configurer later.")"
fi

# ── 5. Étapes système (une question par étape) ───────────────────────────────
info "$(t "JARVIS facultatif : nc-jarvis tableau ; déploiement local/serveur dans le cockpit ou nc-settings → Agents IA." "Optional JARVIS: nc-jarvis tableau; local/server deployment in the dashboard or nc-settings → AI agents.")"
if [ "$MODE" = full ]; then
  SBK="$BK/system"
  sbackup() { sudo mkdir -p "$SBK"; local f; for f in "$@"; do [ -e "$f" ] && sudo cp -a --parents "$f" "$SBK/"; done; sudo chown -R "$(id -u):$(id -g)" "$SBK"; }

  # 5a. Énergie : 3 profils pour tous les PC, via un service compatible power-profiles-daemon (barre, Super + Alt + P).
  # Portable : TLP + tlp-pd avec les réglages du dépôt (mêmes profils partout) quand la distribution les propose
  # (Arch, Fedora 44+, Debian 13 via trixie-backports, openSUSE Tumbleweed) ; sinon le service de la distribution.
  say "$(t "5a. Énergie : 3 profils (Performance / Équilibré / Économie)" "5a. Power: 3 profiles (Performance / Balanced / Power Saver)")"
  ppd=""
  for u in tlp-pd power-profiles-daemon tuned-ppd; do systemctl is-active --quiet "$u.service" 2>/dev/null && { ppd=$u; break; }; done
  tlp_dispo() {
    case "$FAMILY" in
      arch) pacman -Si tlp-pd >/dev/null 2>&1 ;;
      fedora) dnf -q list --available tlp-pd >/dev/null 2>&1 || rpm -q tlp-pd >/dev/null 2>&1 ;;
      debian) { [ "$OSCODE" != trixie ] || apt-cache policy 2>/dev/null | grep -E 'o=Debian Backports.*n=trixie-backports' >/dev/null || bpo_on; } &&
              [ -n "$(apt-cache madison tlp-pd 2>/dev/null)" ] ;;
      suse) zypper -q info tlp-pd 2>/dev/null | grep '^Name' >/dev/null ;;
      *) false ;;
    esac
  }
  # Limite de charge (préserve la batterie si le PC reste souvent branché) : selon ce que le portable sait faire
  BATLIM=""
  if grep -q '\[Long_Life\]' /sys/class/power_supply/BAT*/charge_types 2>/dev/null ||
     [ "$(cat /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -1)" -lt 100 ] 2>/dev/null; then
    :   # limite déjà active (réglée ailleurs) : rien à proposer
  elif grep -q Long_Life /sys/class/power_supply/BAT*/charge_types 2>/dev/null; then
    BATLIM="$(cat "$REPO/system/tlp.d/20-battery-limit.conf")"   # mode « Long_Life » (Lenovo et autres)
  elif ls /sys/class/power_supply/BAT*/charge_control_end_threshold >/dev/null 2>&1; then
    BATLIM=$'# /etc/tlp.d/20-battery-limit.conf : limite de charge (noctalia-config). Recharge sous 75 %, arrêt à 80 %.\n# Charge complète ponctuelle : sudo tlp fullcharge   ·   Pour l\'enlever : sudo rm /etc/tlp.d/20-battery-limit.conf\nSTART_CHARGE_THRESH_BAT0=75\nSTOP_CHARGE_THRESH_BAT0=80'
  fi
  # Réglages TLP faits par toi (autres fichiers de /etc/tlp.d que ceux du dépôt) : gardés tels quels, rien n'est ajouté
  TLP_PERSO="$(ls /etc/tlp.d/*.conf 2>/dev/null | grep -vE '/(00-template|10-nc|10-legion|11-nc-frequence|12-nc-plateforme|20-battery-limit)\.conf$' || true)"
  # Garde finale du fichier de la plateforme (lu sur l'entrée) avant « sudo install » : seulement des commentaires simples et
  # les clés PLATFORM_PROFILE_ON_(AC|BAT|PRF|BAL|SAV)= avec un profil de la liste, chacune une seule fois ; toute autre ligne
  # (vide, caractère de contrôle, valeur hors liste, clé en double) = refus, sans rien écrire
  plat_valide() {
    LC_ALL=C awk '
      /^# [A-Za-z0-9 ,.:()\/\047-]*$/ { next }
      /^PLATFORM_PROFILE_ON_(AC|BAT|PRF|BAL|SAV)=(low-power|quiet|cool|balanced|balanced-performance|performance)$/ {
        split($0, a, "="); if (a[1] in vu) mauvais = 1; vu[a[1]] = 1; n++; next }
      { mauvais = 1 }
      END { exit (mauvais || n == 0) }'
  }
  tlp_regle() {   # réglages du dépôt dans /etc/tlp.d (et la limite de charge si choisie) ; vrai si quelque chose a changé
    local ch=1
    if [ -n "$TLP_PERSO" ] && [ ! -f /etc/tlp.d/10-nc.conf ] && [ ! -f /etc/tlp.d/10-legion.conf ]; then
      return 1
    fi
    [ -f /etc/tlp.d/10-legion.conf ] && { sbackup /etc/tlp.d/10-legion.conf; sudo rm -f /etc/tlp.d/10-legion.conf; ch=0; }
    cmp -s "$REPO/system/tlp.d/10-nc.conf" /etc/tlp.d/10-nc.conf || { sudo install -Dm0644 "$REPO/system/tlp.d/10-nc.conf" /etc/tlp.d/10-nc.conf; ch=0; }
    # Fréquence maximale rendue en Équilibré et Performance : sans ça, le plafond de 2 GHz du profil Économie restait
    # jusqu'au redémarrage (TLP ne touche pas à un réglage absent). Valeur de ce processeur, d'où un fichier à part.
    fmax="$(cat /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq 2>/dev/null)"
    if [ -n "$fmax" ]; then
      freq="$(printf '# /etc/tlp.d/11-nc-frequence.conf : fréquence maximale du processeur en Performance et Équilibré\n# (noctalia-config ; le profil Économie la plafonne à 2 GHz, voir 10-nc.conf).\nCPU_SCALING_MAX_FREQ_ON_AC=%s\nCPU_SCALING_MAX_FREQ_ON_BAT=%s\n' "$fmax" "$fmax")"
      [ "$(cat /etc/tlp.d/11-nc-frequence.conf 2>/dev/null)" = "$freq" ] || { printf '%s\n' "$freq" | sudo install -Dm0644 /dev/stdin /etc/tlp.d/11-nc-frequence.conf; ch=0; }
    fi
    # Profils de la plateforme (ventilateurs, limites du firmware) : une valeur choisie d'après les choix du noyau de CE
    # portable (quiet ou cool à la place de low-power, balanced-performance à la place de performance). Rien à écrire
    # quand le noyau n'expose pas de profil : un ancien fichier est alors retiré.
    # Si tu as réglé toi-même PLATFORM_PROFILE_ON_* (/etc/tlp.conf ou un de tes fichiers de /etc/tlp.d), ton choix reste.
    plat="$(env -u NC_SYSFS -u NC_TLP_DEFAUTS "$REPO/system/nc-tlp-plateforme" 2>/dev/null)" || plat=""
    plat_ok=1
    if [ -n "$plat" ] && ! printf '%s\n' "$plat" | plat_valide; then
      warn "$(t "Profils de la plateforme : texte inattendu, fichier non écrit." "Platform profiles: unexpected text, file not written.")"
      plat_ok=0
    fi
    plat_perso=0
    sudo grep -qsE '^[[:space:]]*PLATFORM_PROFILE_ON_[A-Z]+[[:space:]]*=' -- /etc/tlp.conf && plat_perso=1
    while IFS= read -r fp; do
      [ -n "$fp" ] && sudo grep -qsE '^[[:space:]]*PLATFORM_PROFILE_ON_[A-Z]+[[:space:]]*=' -- "$fp" && plat_perso=1
    done <<< "$TLP_PERSO"
    [ "$plat_perso" = 1 ] && plat=""   # (un ancien fichier du dépôt est retiré ci-dessous : ton réglage prend sa place)
    if [ "$plat_ok" = 1 ]; then
      if [ -n "$plat" ]; then
        [ "$(cat /etc/tlp.d/12-nc-plateforme.conf 2>/dev/null)" = "$plat" ] || { printf '%s\n' "$plat" | sudo install -Dm0644 /dev/stdin /etc/tlp.d/12-nc-plateforme.conf; ch=0; }
      elif [ -f /etc/tlp.d/12-nc-plateforme.conf ]; then
        sudo rm -f /etc/tlp.d/12-nc-plateforme.conf; ch=0
      fi
    fi
    if [ -n "$BATLIM" ] && [ ! -f /etc/tlp.d/20-battery-limit.conf ]; then
      info "$(t "Ta batterie accepte une limite de charge (environ 80 %), qui la préserve si le PC reste souvent branché." "Your battery supports a charge limit (about 80%), which preserves it if the PC is often plugged in.")"
      if NC_QID=limite-charge ask "$(t "Activer cette limite de charge ?" "Enable this charge limit?")" o sensible; then
        printf '%s\n' "$BATLIM" | sudo install -Dm0644 /dev/stdin /etc/tlp.d/20-battery-limit.conf; ch=0
      fi
    fi
    return $ch
  }
  # Fichier TLP à toi qui garde balance_performance sur batterie : rien n'est modifié, une ligne de conseil seulement
  tlp_conseil_perso() {
    local f
    for f in "$@"; do
      grep -qE '^[[:space:]]*CPU_ENERGY_PERF_POLICY_ON_BAT[[:space:]]*=[[:space:]]*"?balance_performance' "$f" 2>/dev/null &&
        info "$(t "Pour économiser 2 à 3 W sur batterie : CPU_ENERGY_PERF_POLICY_ON_BAT=balance_power dans $f" "To save 2 to 3 W on battery: CPU_ENERGY_PERF_POLICY_ON_BAT=balance_power in $f")"
    done
    return 0
  }
  if [ "$ppd" = tlp-pd ]; then
    # shellcheck disable=SC2086
    [ -n "$TLP_PERSO" ] && tlp_conseil_perso $TLP_PERSO
    if tlp_regle; then sudo tlp start >/dev/null && ok "$(t "Réglages TLP mis à jour (/etc/tlp.d/10-nc.conf)." "TLP settings updated (/etc/tlp.d/10-nc.conf).")"
    elif [ -n "$TLP_PERSO" ] && [ ! -f /etc/tlp.d/10-nc.conf ]; then ok "$(t "Déjà en place (TLP avec tes propres réglages : $(echo $TLP_PERSO | xargs -n1 basename | paste -sd' '), gardés)." "Already set up (TLP with your own settings: $(echo $TLP_PERSO | xargs -n1 basename | paste -sd' '), kept).")"
    else ok "$(t "Déjà en place (TLP et tlp-pd)." "Already set up (TLP and tlp-pd).")"; fi
  elif [ "$LAPTOP" = 1 ] && tlp_dispo; then
    info "$(t "Portable : TLP et tlp-pd, avec des réglages valables pour tout portable (processeur, turbo, carte PCIe, plateforme)." "Laptop: TLP and tlp-pd, with settings that suit any laptop (processor, turbo, PCIe card, platform).")"
    [ -n "$ppd" ] && info "$(t "Ils remplacent $ppd (même fonctionnement depuis la barre)." "They replace $ppd (works the same from the bar).")"
    if NC_QID=energie ask "$(t "Installer ces profils énergétiques ?" "Install these power profiles?")" o sensible; then
      sbackup /etc/tlp.conf /etc/tlp.d
      for u in auto-cpufreq tuned tuned-ppd power-profiles-daemon; do
        if systemctl is-enabled --quiet "$u.service" 2>/dev/null; then
          info "$(t "$u entre en conflit avec TLP : il est désactivé (le paquet reste installé, sauf conflit de paquets)." "$u conflicts with TLP: it's disabled (the package stays installed, unless the packages conflict).")"
          sudo systemctl disable --now "$u.service" >/dev/null 2>&1 || true
        fi
      done
      inst=1
      case "$FAMILY" in
        arch)
          pkg_installed power-profiles-daemon && info "$(t "pacman va proposer de remplacer power-profiles-daemon : réponds oui." "pacman will offer to replace power-profiles-daemon: answer yes.")"
          pacman_s tlp tlp-pd || inst=0 ;;
        fedora) sudo dnf install -y --allowerasing tlp tlp-pd || inst=0 ;;
        debian) if [ "$OSCODE" = trixie ]; then bpo_install tlp tlp-pd || inst=0; else pkg_install tlp tlp-pd || inst=0; fi ;;
        suse) sudo zypper --non-interactive install --force-resolution tlp tlp-pd || inst=0 ;;
      esac
      if [ "$inst" = 1 ]; then
        tlp_regle || true
        sudo systemctl enable --now tlp.service tlp-pd.service >/dev/null
        sudo tlp start >/dev/null && ok "$(t "TLP actif (profil Équilibré par défaut)." "TLP active (Balanced profile by default).")"
      else
        warn "$(t "Installation de TLP impossible : $([ -n "$ppd" ] && echo "$ppd reste en place" || echo "profils non disponibles")." "Couldn't install TLP: $([ -n "$ppd" ] && echo "$ppd stays in place" || echo "profiles unavailable").")"
        if [ "$ppd" = tuned-ppd ]; then sudo systemctl enable --now tuned.service >/dev/null 2>&1 || true; fi   # tuned-ppd s'appuie sur tuned
        [ -n "$ppd" ] && sudo systemctl enable --now "$ppd.service" >/dev/null 2>&1
      fi
    fi
  elif [ -n "$ppd" ]; then
    ok "$(t "Déjà en place (service $ppd)." "Already set up ($ppd service).")"
  else
    svc=power-profiles-daemon
    [ "$FAMILY" = fedora ] && svc=tuned-ppd   # service de profils par défaut de Fedora
    info "$(t "Installe $svc (profils fournis par ta distribution)." "Will install $svc (profiles provided by your distribution).")"
    if NC_QID=energie ask "$(t "Installer les profils énergétiques ?" "Install the power profiles?")" o sensible; then
      if pkg_install "$svc" && { [ "$svc" != tuned-ppd ] || sudo systemctl enable --now tuned.service; } && sudo systemctl enable --now "$svc.service"; then
        ok "$(t "Profils actifs." "Profiles active.")"
      else
        warn "$(t "Installation de $svc impossible : les profils ne seront pas disponibles." "Couldn't install $svc: profiles won't be available.")"
      fi
    fi
  fi
  systemctl --user restart nc-profile-sync.service >/dev/null 2>&1 || true

  # Interrupteur « Protéger la batterie » de l'île : petit utilitaire root qui ne fait que limiter la charge, lancé
  # sans mot de passe grâce à une règle sudo limitée à lui seul (vérifiée par visudo avant d'être mise en place)
  if [ "$LAPTOP" = 1 ] && [ "$("$REPO/system/nc-limite-charge" etat 2>/dev/null)" != absent ]; then
    regle=/etc/sudoers.d/nc-limite-charge
    # Trois commandes exactes, jamais un argument libre (défense en profondeur, même si l'utilitaire refuse le reste)
    lim=/usr/local/bin/nc-limite-charge
    ligne="$(id -un) ALL=(root) NOPASSWD: $lim on, $lim off, $lim etat"
    if cmp -s "$REPO/system/nc-limite-charge" /usr/local/bin/nc-limite-charge && sudo grep -qxF "$ligne" "$regle" 2>/dev/null; then
      ok "$(t "Interrupteur de protection de la batterie (île) : déjà en place." "Battery protection switch (island): already set up.")"
    else
      info "$(t "Interrupteur « Protéger la batterie » au Centre de contrôle, dans Batterie (charge arrêtée vers 80 %) : un petit" "“Protect Battery” switch in the Control Center, under Battery (charging stops around 80%): a small")"
      info "$(t "utilitaire qui ne fait que ça (/usr/local/bin/nc-limite-charge), lancé depuis l'île sans mot de passe." "tool that does only that (/usr/local/bin/nc-limite-charge), run from the island without a password.")"
      if ! sudo_peut_demander && ! sudo -n true 2>/dev/null; then # sudo ne peut ni demander ni passer sans mot de passe : rien à poser
        info "$(t "Pas de terminal pour sudo : à faire dans un terminal : nc-maj" "No terminal for sudo: do this in a terminal: nc-maj")"
      elif NC_QID=interrupteur-batterie ask "$(t "L'installer ?" "Install it?")" o; then
        t="$(mktemp)"; printf '# noctalia-config : interrupteur « Protéger la batterie » de l'"'"'île\n%s\n' "$ligne" > "$t"
        if pose_regle "$t" "$regle" "$REPO/system/nc-limite-charge" /usr/local/bin/nc-limite-charge; then
          ok "$(t "Interrupteur de protection de la batterie installé." "Battery protection switch installed.")"
        else
          warn "$(t "Installation de l'interrupteur de batterie impossible : $NC_CAUSE" "Couldn't install the battery switch: $NC_CAUSE")"
        fi
        rm -f "$t"
      fi
    fi
  fi

  # Assistants root facultatifs (réponse par défaut non) : fonctions définies plus haut, aussi lancées seules par --seulement
  if [ "$LAPTOP" = 1 ]; then etape_energie_root; fi
  etape_killswitch_root

  # Bouton d'arrêt : un appui fait une petite animation (nc-anim bouton, raccourci XF86PowerOff ; laquelle : nc-reglages) au lieu
  # d'éteindre ; logind doit donc laisser la touche à Hyprland. Le garder appuyé éteint toujours proprement, et
  # Super + F4 éteint aussi. 50-legion-powerkey.conf : ancien nom de ce réglage, remplacé. $bouton et $contenu : plus haut.
  if [ "$(cat "$bouton" 2>/dev/null)" = "$contenu" ] && [ ! -f /etc/systemd/logind.conf.d/50-legion-powerkey.conf ]; then
    ok "$(t "Bouton d'arrêt (les doigts) : déjà en place." "Power button (the fingers): already set up.")"
  elif NC_QID=bouton-arret ask "$(t "Bouton d'arrêt : un appui fait apparaître des doigts au lieu d'éteindre (le garder appuyé éteint) ?" "Power button: a press shows fingers instead of shutting down (holding it still shuts down)?")" o sensible; then
    if printf '%s\n' "$contenu" | sudo install -Dm0644 /dev/stdin "$bouton"; then
      sudo rm -f /etc/systemd/logind.conf.d/50-legion-powerkey.conf
      # Relecture de la config par logind sans le redémarrer (un redémarrage fermerait la session)
      sudo systemctl kill -s HUP systemd-logind >/dev/null 2>&1 || true
      ok "$(t "Bouton d'arrêt : les doigts à chaque appui." "Power button: fingers on every press.")"
    else
      warn "$(t "Réglage du bouton d'arrêt impossible." "Couldn't set up the power button.")"
    fi
  fi

  if [ "$FAMILY" = arch ] && [ -f /etc/conf.d/wireless-regdom ]; then
    say "$(t "5b. Wi-Fi : pays de réglementation" "5b. Wi-Fi: regulatory country")"
    cc="$(sed -nE 's/^WIRELESS_REGDOM="?([A-Z]{2})"?.*/\1/p' /etc/conf.d/wireless-regdom | tail -1)"
  fi
  if [ "$FAMILY" = arch ] && [ -n "${cc:-}" ]; then
    ok "$(t "Déjà réglé (pays : $cc)." "Already set (country: $cc).")"
  elif [ "$FAMILY" = arch ] && [ -f /etc/conf.d/wireless-regdom ]; then
    info "$(t "Sans pays, le Wi-Fi reste bridé (canaux et puissance au minimum mondial)." "Without a country, Wi-Fi stays restricted (channels and power at the worldwide minimum).")"
    if NC_QID=wifi-pays ask "$(t "Régler le pays du Wi-Fi ?" "Set the Wi-Fi country?")" o sensible; then
      dflt="$(echo "${LANG:-fr_FR}" | sed -nE 's/^[a-z]+_([A-Z]{2}).*/\1/p')"; dflt="${dflt:-FR}"
      cc=""
      if [ "${NC_UI:-0}" = 1 ]; then
        NC_UI_ID=$((NC_UI_ID+1)); nc_json_echappe "$dflt"; dj="$NC_J"; nc_json_echappe "$(t "Code du pays (2 lettres)" "Country code (2 letters)")"
        nc_ui_ev "{\"type\":\"saisie\",\"id\":$NC_UI_ID,\"question\":\"$NC_J\",\"defaut\":\"$dj\"}"
        nc_ui_lis; cc="$NC_R"
      else
      { true </dev/tty; } 2>/dev/null && { read -r -p "$(t "   Code du pays (2 lettres) [$dflt] " "   Country code (2 letters) [$dflt] ")" cc </dev/tty || cc=""; }
      fi
      cc="$(echo "${cc:-$dflt}" | tr '[:lower:]' '[:upper:]')"
      if [[ "$cc" =~ ^[A-Z]{2}$ ]]; then
        sbackup /etc/conf.d/wireless-regdom
        pacman_s wireless-regdb
        sudo sed -i -E 's/^WIRELESS_REGDOM=/#&/' /etc/conf.d/wireless-regdom
        echo "WIRELESS_REGDOM=\"$cc\"" | sudo tee -a /etc/conf.d/wireless-regdom >/dev/null
        have iw && sudo iw reg set "$cc" || true
        ok "$(t "Pays du Wi-Fi : $cc" "Wi-Fi country: $cc")"
      else
        warn "$(t "Code invalide : étape ignorée." "Invalid code: step skipped.")"
      fi
    fi
  fi

  # 5c. Démarrage : logo animé (Plymouth) pour tous ; thème « nc » si le chargeur de démarrage est GRUB
  INITRD=""
  if have mkinitcpio && [ -f /etc/mkinitcpio.conf ]; then INITRD=mkinitcpio
  elif have dracut; then INITRD=dracut
  elif have update-initramfs; then INITRD=initramfs-tools
  fi
  GRUBDIR=""; GRUBMK=""
  if [ -f /etc/default/grub ]; then
    for d in /boot/grub2 /boot/grub; do [ -d "$d" ] && { GRUBDIR=$d; break; }; done
    GRUBMK="$(command -v grub-mkconfig || command -v grub2-mkconfig || true)"
    [ -n "$GRUBDIR" ] && [ -n "$GRUBMK" ] || GRUBDIR=""
  fi
  grub_nc() {   # option « splash » du noyau et thème GRUB « nc » (nom du PC dans le titre)
    if ! grep -qE '^GRUB_CMDLINE_LINUX(_DEFAULT)?=.*\b(splash|rhgb)\b' /etc/default/grub; then
      if grep -qE '^GRUB_CMDLINE_LINUX_DEFAULT=' /etc/default/grub; then
        sudo sed -i -E -e 's/^(GRUB_CMDLINE_LINUX_DEFAULT="[^"]*)"/\1 splash"/' -e "s/^(GRUB_CMDLINE_LINUX_DEFAULT='[^']*)'/\1 splash'/" /etc/default/grub
      else
        echo 'GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"' | sudo tee -a /etc/default/grub >/dev/null
      fi
    fi
    # Thème GRUB : nom du PC dans le titre ; l'ancien thème « legion » de ce dépôt est retiré
    sudo rm -rf "$GRUBDIR/themes/legion" "$GRUBDIR/themes/nc"
    sudo mkdir -p "$GRUBDIR/themes"
    sudo cp -r "$REPO/system/grub-theme/nc" "$GRUBDIR/themes/nc"
    sudo sed -i "s|@BOOT_TITLE@|$BOOT_TITLE|" "$GRUBDIR/themes/nc/theme.txt"
    if grep -qE '^#?GRUB_THEME=' /etc/default/grub; then
      sudo sed -i -E "s|^#?GRUB_THEME=.*|GRUB_THEME=\"$GRUBDIR/themes/nc/theme.txt\"|" /etc/default/grub
    else
      echo "GRUB_THEME=\"$GRUBDIR/themes/nc/theme.txt\"" | sudo tee -a /etc/default/grub >/dev/null
    fi
    # Attente du menu : 5 s ou plus par défaut, raccourcie (3 s avec un autre système à côté pour avoir le temps de
    # choisir, 1 s sinon) ; une attente que tu as déjà réglée plus courte n'est pas touchée
    if grep -qE '^GRUB_TIMEOUT=([5-9]|[1-9][0-9]+)\s*$' /etc/default/grub; then
      if grep -qiE "menuentry '[^']*(windows|\((on|sur) /dev)" "$GRUBDIR/grub.cfg" 2>/dev/null ||
         { have os-prober && sudo os-prober 2>/dev/null | grep . >/dev/null; }; then t=3; else t=1; fi
      sudo sed -i -E "s/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=$t/" /etc/default/grub
    fi
    # Fedora : sortie texte par défaut (GRUB_TERMINAL_OUTPUT="console"), qui ignore le thème : sortie graphique
    if grep -qE '^GRUB_TERMINAL_OUTPUT="?console"?\s*$' /etc/default/grub; then
      sudo sed -i -E 's/^GRUB_TERMINAL_OUTPUT=.*/GRUB_TERMINAL_OUTPUT="gfxterm"/' /etc/default/grub
    fi
    sudo "$GRUBMK" -o "$GRUBDIR/grub.cfg" && ok "$(t "Thème GRUB installé (visible au prochain redémarrage)." "GRUB theme installed (visible at the next restart).")"
    if have restorecon; then sudo restorecon -RF "$GRUBDIR/themes/nc" >/dev/null 2>&1 || true; fi   # SELinux (Fedora)
    if grep -qE '^GRUB_TIMEOUT_STYLE=hidden' /etc/default/grub ||
       { have grub2-editenv && sudo grub2-editenv - list 2>/dev/null | grep '^menu_auto_hide=1' >/dev/null; }; then
      info "$(t "Le menu GRUB est masqué sur ta distribution : maintiens Maj (ou Échap, F8) au démarrage pour le voir." "The GRUB menu is hidden on your distribution: hold Shift (or Esc, F8) at boot to see it.")"
    fi
    return 0
  }
  # Déjà fait : Plymouth dans l'initramfs ; avec GRUB, option splash et thème « nc » identique à celui du dépôt
  plym_done=0; grub_done=1
  if [ -n "$INITRD" ] && [ -f /etc/plymouth/plymouthd.conf ] && { have plymouth || [ -x /usr/sbin/plymouthd ]; }; then
    plym_done=1
    [ "$INITRD" = mkinitcpio ] && ! grep -qE '^HOOKS=.*\bplymouth\b' /etc/mkinitcpio.conf && plym_done=0
  fi
  if [ -n "$GRUBDIR" ]; then
    sed "s|@BOOT_TITLE@|$BOOT_TITLE|" "$REPO/system/grub-theme/nc/theme.txt" > "$tmp"
    grep -qE '^GRUB_CMDLINE_LINUX(_DEFAULT)?=.*\b(splash|rhgb)\b' /etc/default/grub &&
      grep -qF "GRUB_THEME=\"$GRUBDIR/themes/nc/theme.txt\"" /etc/default/grub &&
      cmp -s "$tmp" "$GRUBDIR/themes/nc/theme.txt" &&
      diff -rq --exclude=theme.txt "$REPO/system/grub-theme/nc" "$GRUBDIR/themes/nc" >/dev/null 2>&1 &&
      ! grep -qE '^GRUB_TERMINAL_OUTPUT="?console"?\s*$' /etc/default/grub &&
      ! grep -qE '^GRUB_TIMEOUT=([5-9]|[1-9][0-9]+)\s*$' /etc/default/grub || grub_done=0
  fi
  if [ "$plym_done" = 1 ] && [ "$grub_done" = 1 ]; then
    say "$(t "5c. Démarrage" "5c. Boot")"
    ok "$(t "Déjà en place (logo animé$([ -n "$GRUBDIR" ] && echo ", thème GRUB « nc »"))." "Already set up (animated logo$([ -n "$GRUBDIR" ] && echo ", “nc” GRUB theme")).")"
  elif [ "$plym_done" = 1 ]; then
    say "$(t "5c. Démarrage : thème GRUB « nc » (« $BOOT_TITLE »)" "5c. Boot: “nc” GRUB theme (“$BOOT_TITLE”)")"
    info "$(t "Le logo animé est déjà en place ; seul le thème GRUB est à installer ou à mettre à jour." "The animated logo is already set up; only the GRUB theme needs installing or updating.")"
    if NC_QID=grub ask "$(t "Mettre à jour le thème GRUB ?" "Update the GRUB theme?")" o sensible; then
      sbackup /etc/default/grub
      grub_nc
    fi
  elif [ -n "$INITRD" ]; then
    say "$(t "5c. Démarrage : logo animé (Plymouth)$([ -n "$GRUBDIR" ] && echo " + thème GRUB « nc » (« $BOOT_TITLE »)")" "5c. Boot: animated logo (Plymouth)$([ -n "$GRUBDIR" ] && echo " + “nc” GRUB theme (“$BOOT_TITLE”)")")"
    warn "$(t "Cette étape modifie le démarrage (initramfs$([ -n "$GRUBDIR" ] && echo ", GRUB")). Tout est sauvegardé avant." "This step changes the boot (initramfs$([ -n "$GRUBDIR" ] && echo ", GRUB")). Everything is backed up first.")"
    info "$(t "Secours si l'écran reste noir au démarrage : dans GRUB, touche « e », retirer « splash », Ctrl+X." "If the screen stays black at boot: in GRUB, press “e”, remove “splash”, then Ctrl+X.")"
    if NC_QID=demarrage ask "$(t "Installer l'écran de démarrage ?" "Install the boot screen?")" n sensible; then
      sbackup /etc/default/grub /etc/mkinitcpio.conf /etc/plymouth /etc/kernel/cmdline
      pkg_installed plymouth || pkg_install plymouth || warn "$(t "Plymouth n'a pas pu être installé." "Plymouth couldn't be installed.")"
      if have plymouth || [ -x /usr/sbin/plymouthd ]; then
        theme=bgrt; [ -d /usr/share/plymouth/themes/bgrt ] || theme=spinner
        scale=1; awk -v s="$SCALE" 'BEGIN{exit !(s >= 1.5)}' && scale=2
        sudo mkdir -p /etc/plymouth
        printf '[Daemon]\nTheme=%s\nDeviceScale=%s\nUseFirmwareBackground=true\n' "$theme" "$scale" | sudo tee /etc/plymouth/plymouthd.conf >/dev/null
        rebuilt=0
        case "$INITRD" in
          mkinitcpio)
            crochet=0
            if ! grep -qE '^HOOKS=.*\bplymouth\b' /etc/mkinitcpio.conf; then
              crochet=1
              if grep -qE '^HOOKS=.*\bkms\b' /etc/mkinitcpio.conf; then
                sudo sed -i -E '/^HOOKS=/ s/\bkms\b/kms plymouth/' /etc/mkinitcpio.conf
              else
                sudo sed -i -E '/^HOOKS=/ s/\budev\b/udev plymouth/; /^HOOKS=/ s/\bsystemd\b/systemd plymouth/' /etc/mkinitcpio.conf
              fi
            fi
            if sudo mkinitcpio -P; then rebuilt=1
            elif [ "$crochet" = 1 ]; then
              # Le crochet ajouté ci-dessus est retiré et l'initramfs refait : le PC doit démarrer comme avant
              sudo sed -i -E '/^HOOKS=/ s/ plymouth\b//' /etc/mkinitcpio.conf
              if sudo mkinitcpio -P; then info "$(t "/etc/mkinitcpio.conf est remis comme avant et l'initramfs refait." "/etc/mkinitcpio.conf is back to what it was and the initramfs was rebuilt.")"
              else warn "$(t "/etc/mkinitcpio.conf est remis comme avant, mais l'initramfs ne se refait toujours pas : ne redémarre pas avant que « sudo mkinitcpio -P » réussisse." "/etc/mkinitcpio.conf is back to what it was, but the initramfs still can't be rebuilt: don't restart until “sudo mkinitcpio -P” succeeds.")"; fi
            fi ;;
          dracut) sudo dracut --regenerate-all --force && rebuilt=1 ;;
          initramfs-tools) sudo update-initramfs -u -k all && rebuilt=1 ;;
        esac
        if [ "$rebuilt" = 1 ]; then
          ok "$(t "Plymouth installé (thème $theme)." "Plymouth installed ($theme theme).")"
          # Option « splash » du noyau (Fedora utilise « rhgb », déjà présente)
          if [ -n "$GRUBDIR" ]; then
            grub_nc
          elif [ -f /etc/kernel/cmdline ]; then
            grep -qwE 'splash|rhgb' /etc/kernel/cmdline || sudo sed -i '1 s/$/ splash/' /etc/kernel/cmdline
            info "$(t "Option « splash » ajoutée à /etc/kernel/cmdline : elle s'appliquera à la prochaine mise à jour du noyau." "“splash” option added to /etc/kernel/cmdline: it will apply at the next kernel update.")"
          else
            info "$(t "Ajoute « quiet splash » aux options du noyau de ton chargeur de démarrage pour voir le logo animé." "Add “quiet splash” to your boot loader's kernel options to see the animated logo.")"
          fi
        else
          warn "$(t "La régénération de l'initramfs a échoué : le démarrage n'a pas été modifié davantage. Sauvegarde : $SBK" "Rebuilding the initramfs failed: the boot wasn't changed any further. Backup: $SBK")"
        fi
      fi
    fi
  fi

  # 5d. Écran de connexion SDDM (thème de base : sddm-astronaut-theme)
  if have sddm; then
    say "$(t "5d. Écran de connexion SDDM « nc »" "5d. “nc” SDDM login screen")"
    T=/usr/share/sddm/themes/sddm-astronaut-theme
    sed -e "s|@SCREEN_W@|$PXW|g" -e "s|@SCREEN_H@|$PXH|g" -e "s|@LOCALE@|$LOCALE|g" "$REPO/system/sddm/nc.conf" > "$tmp"
    sddm_done() {
      [ -d "$T" ] && cmp -s "$tmp" "$T/Themes/nc.conf" && cmp -s "$REPO/system/sddm/nc.jpg" "$T/Backgrounds/nc.jpg" &&
        grep -q '^ConfigFile=Themes/nc.conf' "$T/metadata.desktop" 2>/dev/null && ! grep -q 'Screen\.ScreenWidth' "$T/Main.qml" &&
        grep -q '^Current=sddm-astronaut-theme' /etc/sddm.conf.d/theme.conf 2>/dev/null
    }
    if sddm_done; then
      ok "$(t "Déjà en place." "Already set up.")"
    elif [ ! -d "$T" ]; then
      info "$(t "Il s'appuie sur le thème libre sddm-astronaut-theme, absent : https://github.com/Keyitdev/sddm-astronaut-theme" "It builds on the free sddm-astronaut-theme, which is missing: https://github.com/Keyitdev/sddm-astronaut-theme")"
      if NC_QID=sddm ask "$(t "Le télécharger (et ses modules Qt) ?" "Download it (and its Qt modules)?")" o sensible; then
        case "$FAMILY" in
          arch) pkg_try qt6-svg qt6-virtualkeyboard qt6-multimedia-ffmpeg ;;
          fedora) pkg_try qt6-qtsvg qt6-qtvirtualkeyboard qt6-qtmultimedia ;;
          debian) pkg_try qml6-module-qtquick-virtualkeyboard qml6-module-qtmultimedia libqt6svg6 ;;
          # Tumbleweed : le module SVG (imageformats/libqsvg.so) est dans libQt6Svg6 ; qt6-svg-imports n'existe pas
          suse) pkg_try libQt6Svg6 qt6-virtualkeyboard-imports qt6-multimedia-imports ;;
        esac
        # Commit épinglé : récupéré par son empreinte, puis vérifié ; sinon le dossier est retiré et rien n'est installé
        if sudo git init -q "$T" && sudo git -C "$T" remote add origin https://github.com/Keyitdev/sddm-astronaut-theme.git &&
           sudo git -C "$T" fetch -q --depth 1 origin "$SDDM_ASTRO_COMMIT" &&
           sudo git -C "$T" -c advice.detachedHead=false checkout -q FETCH_HEAD && verifier_commit "$T" "$SDDM_ASTRO_COMMIT" sudo; then
          ok "$(t "Thème téléchargé (commit ${SDDM_ASTRO_COMMIT:0:12})." "Theme downloaded (commit ${SDDM_ASTRO_COMMIT:0:12}).")"
        else
          warn "$(t "Téléchargement impossible ou source refusée." "Download failed or source refused.")"
          sudo rm -rf "${T:?}"
        fi
      fi
    fi
    if [ -d "$T" ] && ! sddm_done && NC_QID=sddm ask "$(t "Installer l'écran de connexion ?" "Install the login screen?")" o sensible; then
      sbackup "$T/metadata.desktop" /etc/sddm.conf.d/theme.conf
      sudo install -Dm0644 "$tmp" "$T/Themes/nc.conf"
      sudo install -Dm0644 "$REPO/system/sddm/nc.jpg" "$T/Backgrounds/nc.jpg"
      sudo rm -f "$T/Themes/legion.conf" "$T/Backgrounds/legion.jpg"
      sudo sed -i 's#^ConfigFile=.*#ConfigFile=Themes/nc.conf#' "$T/metadata.desktop"
      # Erreur du thème : sans taille dans la config, la largeur de l'écran n'était pas lue (Screen.ScreenWidth)
      sudo sed -i 's/Screen\.ScreenWidth/Screen.width/' "$T/Main.qml"
      printf '[Theme]\nCurrent=sddm-astronaut-theme\n' | sudo install -Dm0644 /dev/stdin /etc/sddm.conf.d/theme.conf
      ok "$(t "Écran de connexion installé." "Login screen installed.")"
      systemctl is-enabled --quiet sddm.service 2>/dev/null ||
        info "$(t "SDDM n'est pas ton écran de connexion actif : pour l'utiliser, « sudo systemctl enable sddm » (désactive l'autre avant)." "SDDM isn't your active login screen: to use it, “sudo systemctl enable sddm” (disable the other one first).")"
    fi
  fi

  # 5d bis. Wi-Fi sans mise en veille entre deux paquets (NetworkManager ; TLP le fait aussi, 10-nc.conf) : sinon,
  # sur beaucoup de cartes, ce qui arrive est retardé (messages en retard, voix des autres coupée en appel)
  if have nmcli && [ -d /etc/NetworkManager ] && ! cmp -s "$REPO/system/networkmanager/nc-wifi-sans-veille.conf" \
       /etc/NetworkManager/conf.d/nc-wifi-sans-veille.conf; then
    say "$(t "5d bis. Wi-Fi réactif" "5d bis. Responsive Wi-Fi")"
    if [ -f /etc/NetworkManager/conf.d/nc-wifi-sans-veille.conf ]; then
      mkdir -p "$BK/system"; cp -a /etc/NetworkManager/conf.d/nc-wifi-sans-veille.conf "$BK/system/nc-wifi-sans-veille.conf" 2>/dev/null || true
      noter_silencieux "$(t "NetworkManager : Wi-Fi sans mise en veille (/etc/NetworkManager/conf.d/nc-wifi-sans-veille.conf mis à jour)" "NetworkManager: Wi-Fi without power saving (/etc/NetworkManager/conf.d/nc-wifi-sans-veille.conf updated)")" "$(t "ancienne version : $BK/system/nc-wifi-sans-veille.conf" "old version: $BK/system/nc-wifi-sans-veille.conf")"
    else
      noter_silencieux "$(t "NetworkManager : Wi-Fi sans mise en veille (/etc/NetworkManager/conf.d/nc-wifi-sans-veille.conf créé)" "NetworkManager: Wi-Fi without power saving (/etc/NetworkManager/conf.d/nc-wifi-sans-veille.conf created)")" "$(t "pour revenir : sudo rm /etc/NetworkManager/conf.d/nc-wifi-sans-veille.conf && sudo nmcli general reload conf" "to undo: sudo rm /etc/NetworkManager/conf.d/nc-wifi-sans-veille.conf && sudo nmcli general reload conf")"
    fi
    sudo install -Dm0644 "$REPO/system/networkmanager/nc-wifi-sans-veille.conf" /etc/NetworkManager/conf.d/nc-wifi-sans-veille.conf &&
      sudo nmcli general reload conf >/dev/null 2>&1 || true
    if have iw; then
      for i in /sys/class/net/wl*; do
        [ -e "$i" ] || continue
        sudo iw dev "${i##*/}" set power_save off 2>/dev/null || true
      done
    fi
    ok "$(t "Wi-Fi sans mise en veille entre deux paquets (pris en compte tout de suite)." "Wi-Fi no longer dozes between packets (applied right away).")"
  fi

  # 5e. Pilote NVIDIA : sans lui, la carte tourne avec « nouveau » (pas d'accélération correcte, pas de mise en veille fine).
  # Cartes récentes (RTX 50, « Blackwell ») : pilote 570.169 ou plus, en version « open » (modules ouverts de NVIDIA).
  if [ "$NVIDIA" = 1 ]; then
    say "$(t "5e. Carte NVIDIA" "5e. NVIDIA card")"
    nvdev="$(for d in /sys/bus/pci/devices/*; do [ "$(cat "$d/vendor" 2>/dev/null)" = 0x10de ] && [[ $(cat "$d/class" 2>/dev/null) == 0x03* ]] && cat "$d/device"; done | head -1 || true)"
    BLACKWELL=0; [ -n "$nvdev" ] && [ $((nvdev)) -ge $((0x2b00)) ] && BLACKWELL=1
    drv="$(modinfo -F version nvidia 2>/dev/null || true)"
    if [ -n "$drv" ] && { [ "$BLACKWELL" = 0 ] || ver_ge "$drv" 570.169; }; then
      ok "$(t "Pilote NVIDIA $drv installé." "NVIDIA driver $drv installed.")"
    elif [ "$FAMILY" = arch ]; then
      if [ -n "$drv" ]; then info "$(t "Pilote NVIDIA $drv trop ancien pour cette carte (570.169 ou plus)." "NVIDIA driver $drv is too old for this card (570.169 or later needed).")"; else info "$(t "Pilote NVIDIA absent : la carte tourne sans accélération correcte." "NVIDIA driver missing: the card runs without proper acceleration.")"; fi
      mapfile -t kernels < <(cat /usr/lib/modules/*/pkgbase 2>/dev/null | sort -u)
      pk=(nvidia-utils)
      if [ "${kernels[*]}" = linux ]; then pk+=(nvidia-open); else pk+=(nvidia-open-dkms); for k in "${kernels[@]}"; do pk+=("$k-headers"); done; fi
      pacman -Sl multilib >/dev/null 2>&1 && pk+=(lib32-nvidia-utils)   # jeux 32 bits (Steam)
      if NC_QID=nvidia ask "$(t "Installer le pilote officiel de NVIDIA (${pk[*]}) ?" "Install NVIDIA's official driver (${pk[*]})?")" o sensible; then
        if pacman_s "${pk[@]}"; then ok "$(t "Pilote NVIDIA installé : redémarre le PC pour l'utiliser." "NVIDIA driver installed: restart the PC to use it.")"; else warn "$(t "Installation du pilote NVIDIA impossible." "Couldn't install the NVIDIA driver.")"; fi
      fi
    elif [ "$FAMILY" = debian ] && [ "$BLACKWELL" = 1 ]; then
      warn "$(t "Ta carte NVIDIA (série RTX 50) demande le pilote 570.169 ou plus ; Debian ne fournit que le 550, qui ne la gère pas." "Your NVIDIA card (RTX 50 series) needs driver 570.169 or later; Debian only provides 550, which doesn't support it.")"
      info "$(t "Pilote de NVIDIA pour Debian (dépôt officiel de NVIDIA, paquet nvidia-open) :" "NVIDIA driver for Debian (NVIDIA's official repository, nvidia-open package):")"
      info "  https://docs.nvidia.com/datacenter/tesla/driver-installation-guide/debian.html"
      info "$(t "En attendant, l'écran interne fonctionne avec la carte intégrée." "Meanwhile, the built-in display works with the integrated graphics.")"
    else
      info "$(t "Pilote NVIDIA ${drv:+$drv }à installer avec la méthode de ta distribution :" "NVIDIA driver ${drv:+$drv }to install with your distribution's method:")"
      case "$FAMILY" in
        fedora) if [ "$OSID" = nobara ]; then info "$(t "  Nobara : appli « Nobara Driver Manager » (pilote déjà fourni par Nobara)" "  Nobara: “Nobara Driver Manager” app (driver already provided by Nobara)")"
                else info "$(t "  RPM Fusion : https://rpmfusion.org/Howto/NVIDIA (sudo dnf install akmod-nvidia)" "  RPM Fusion: https://rpmfusion.org/Howto/NVIDIA (sudo dnf install akmod-nvidia)")"; fi ;;
        debian) info "  https://wiki.debian.org/NvidiaGraphicsDrivers" ;;
        suse) info "  https://en.opensuse.org/SDB:NVIDIA_drivers" ;;
        *) info "$(t "  documentation de ta distribution (pilote « nvidia-open » pour les cartes récentes)" "  your distribution's documentation (“nvidia-open” driver for recent cards)")" ;;
      esac
    fi
    # Portable hybride : sans nvidia-persistenced, la NVIDIA s'endort (0 W) quand rien ne s'en sert
    if persistenced_a_proposer; then
      if ask "$(t "La carte NVIDIA reste allumée même inutilisée (environ 5 W) : couper le service nvidia-persistenced ?" "The NVIDIA card stays on even when unused (about 5 W): turn off the nvidia-persistenced service?")" o sensible; then
        if sudo systemctl disable --now nvidia-persistenced >/dev/null 2>&1; then
          ok "$(t "nvidia-persistenced coupé : la carte NVIDIA peut s'endormir." "nvidia-persistenced turned off: the NVIDIA card can sleep.")"
        else
          warn "$(t "nvidia-persistenced n'a pas pu être coupé." "Couldn't turn off nvidia-persistenced.")"
        fi
      fi
    fi
  fi

  if [ "$FAMILY" = arch ]; then
    say "$(t "5f. Entretien : nettoyage automatique du cache des paquets" "5f. Maintenance: automatic package cache cleanup")"
    if systemctl is-enabled --quiet paccache.timer 2>/dev/null; then
      ok "$(t "Déjà en place (paccache.timer)." "Already set up (paccache.timer).")"
    elif NC_QID=paccache ask "$(t "Garder seulement les 2 dernières versions de chaque paquet en cache (chaque semaine) ?" "Keep only the last 2 versions of each package in the cache (weekly)?")" o; then
      pkg_installed pacman-contrib || pacman_s pacman-contrib
      sudo systemctl enable --now paccache.timer >/dev/null && ok "$(t "paccache.timer actif." "paccache.timer active.")"
    fi
  fi
fi

# Ce qui a été changé sans question, avec où est la sauvegarde ou comment revenir
if [ ${#SILENCIEUX[@]} -gt 0 ]; then
  info "$(t "Modifications faites sans te demander (chacune avec sa sauvegarde ou son retour) :" "Changes made without asking (each with its backup or way back):")"
  for ligne in "${SILENCIEUX[@]}"; do
    info "  - ${ligne%%$'\t'*}"
    info "      ${ligne#*$'\t'}"
  done
fi
dire_laisses
say "$(t "Terminé" "Done")"
info "$(t "Ferme puis rouvre ta session pour que tout s'applique (choisis « Hyprland (uwsm-managed) » sur l'écran de connexion)." "Log out and back in for everything to apply (pick “Hyprland (uwsm-managed)” on the login screen).")"
info "$(t "Raccourcis : Super+/ affiche la fiche · Super+R recherche · Super+W fonds d'écran · Super+Entrée terminal (liste complète : RACCOURCIS.md)." "Shortcuts: Super+/ shows the cheat sheet · Super+R search · Super+W wallpapers · Super+Enter terminal (full list: RACCOURCIS.md).")"
[ "$HYBRID" = 1 ] && info "$(t "PC hybride : lancer une appli sur la carte NVIDIA avec « nvidia-run <commande> » (Steam : nvidia-run %command%)." "Hybrid PC: run an app on the NVIDIA card with “nvidia-run <command>” (Steam: nvidia-run %command%).")"
if [ "$MAJ" = 1 ]; then
  info "$(t "Retour à la version précédente du bureau : nc-maj revenir (sauvegarde : $BK)" "Roll back to the previous desktop version: nc-update revenir (backup: $BK)")"
elif [ -n "$(ls -A "$BK" 2>/dev/null)" ]; then
  info "$(t "Retour arrière : ./install.sh --restore   (sauvegarde : $BK)" "Undo: ./install.sh --restore   (backup: $BK)")"
fi
info "$(t "Mise à jour plus tard, en une commande : nc-maj" "Update later with one command: nc-update")"
info "$(t "Tes réglages (écran, fenêtres, île, veille, clavier, terminal…) : nc-reglages (gardés à chaque mise à jour)" "Your settings (display, windows, island, sleep, keyboard, terminal…): nc-settings (kept on every update)")"
info "$(t "Un souci ? nc-diag vérifie tout et dit quoi faire (nc-diag rapport : le bilan, prêt à envoyer). Les commandes : nc-aide" "A problem? nc-diag checks everything and tells you what to do (nc-diag report: the summary, ready to send). The commands: nc-help")"
