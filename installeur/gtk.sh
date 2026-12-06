# Le Python du PATH peut venir d'un environnement sans PyGObject.
python_gtk() {
  local python
  for python in "$(type -P python3 || true)" /usr/bin/python3; do
    if [ -n "$python" ] && "$python" -c 'import gi; gi.require_version("Gtk","4.0"); gi.require_version("Adw","1"); from gi.repository import Gtk, Adw' >/dev/null 2>&1; then
      printf '%s\n' "$python"
      return 0
    fi
  done
  return 1
}

# Utilise la distribution, la question et le gestionnaire de paquets d'install.sh.
installer_gtk() {
  local gtk_pkgs=()
  # Sur openSUSE, zypper choisit les paquets PyGObject du Python système.
  case "$FAMILY" in
    arch) gtk_pkgs=(python-gobject gtk4 libadwaita) ;;
    debian) gtk_pkgs=(python3-gi gir1.2-gtk-4.0 gir1.2-adw-1) ;;
    fedora) gtk_pkgs=(python3-gobject gtk4 libadwaita) ;;
    suse) gtk_pkgs=(python3-gobject python3-gobject-Gdk typelib-1_0-Gtk-4_0 typelib-1_0-Adw-1) ;;
  esac
  if [ "${1:-}" = maj ]; then
    if [ "${#gtk_pkgs[@]}" -gt 0 ]; then
      printf '%s\n' "$(t "Fenêtre de mise à jour indisponible : GTK4 et libadwaita ne sont pas utilisables (paquets : ${gtk_pkgs[*]})." "Update window unavailable: GTK4 and libadwaita cannot be used (packages: ${gtk_pkgs[*]}).")" >&2
    else
      printf '%s\n' "$(t "Fenêtre de mise à jour indisponible : GTK4 et libadwaita ne sont pas utilisables. Mise à jour dans le terminal." "Update window unavailable: GTK4 and libadwaita cannot be used. Continuing in the terminal.")" >&2
    fi
  fi
  [ "${#gtk_pkgs[@]}" -gt 0 ] && [ -t 0 ] && [ -t 1 ] && ! sans_tty || return 1
  ask "$(t "Installer les paquets GTK4 de l'installeur graphique (${gtk_pkgs[*]}) ?" "Install the GTK4 packages for the graphical installer (${gtk_pkgs[*]})?")" o "" refuser-fin-saisie &&
    pkg_install "${gtk_pkgs[@]}"
}
