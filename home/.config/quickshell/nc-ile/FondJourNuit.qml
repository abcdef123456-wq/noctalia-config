// Un fond d'écran pour le jour, un pour la nuit (nc-reglages → Fonds d'écran, FONDS_JOUR_NUIT), et un thème pour le jour,
// un pour la nuit (nc-reglages → Apparence, THEMES_JOUR_NUIT), aux mêmes heures.
// Tout le travail est fait par nc-fond-jour-nuit (changement de fond comme partout : noctalia msg wallpaper-set, puis UN seul
// minuteur systemd posé jusqu'à la prochaine bascule). L'île ne fait que le lancer aux moments utiles, sans minuteur ni
// sondage : au démarrage, quand le réglage est allumé (« force ») ou coupé (« arreter »), et au réveil de l'écran ou au
// déverrouillage (rattrapage d'une bascule passée écran éteint, ou pendant une veille). Écran éteint : rien.
// Thème qui attend (jeu, présentation, partage d'écran, plein écran, Noctalia pas encore là) : le script écrit pourquoi dans
// XDG_RUNTIME_DIR/nc-theme-attend ; l'île le relance quand c'est fini, sur les fichiers et les événements déjà surveillés ailleurs.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Item {
    id: fjn
    visible: false
    readonly property bool fonds: Reglages.val("FONDS_JOUR_NUIT", "non") === "oui"
    readonly property bool themes: Reglages.val("THEMES_JOUR_NUIT", "non") === "oui"
    readonly property bool actif: fonds || themes
    property bool vu: false                  // le réglage a été allumé pendant cette vie de l'île
    property bool attente: false             // un lancement demandé pendant qu'un autre tournait
    property string argAttente: ""

    function lancer(arg) {
        if (lanceur.running) {
            if (!attente || arg !== "") argAttente = arg          // un simple rappel n'efface pas « force » ou « arreter »
            attente = true
            return
        }
        lanceur.command = [Etat.bin + "nc-fond-jour-nuit"].concat(arg !== "" ? [arg] : [])
        lanceur.running = true
    }
    Process {
        id: lanceur
        onRunningChanged: if (!running && fjn.attente) { fjn.attente = false; fjn.lancer(fjn.argAttente) }
    }
    // Les heures de bascule changées (nc-reglages → Fonds d'écran) : un nouveau calcul, et le minuteur est reposé
    readonly property string heures: Reglages.val("FONDS_JOUR_DE", "7") + "-" + Reglages.val("FONDS_NUIT_DE", "19")
    onHeuresChanged: if (actif && vu) lancer("force")
    onActifChanged: {
        if (actif) { vu = true; lancer("force") }
        else if (vu) { vu = false; lancer("arreter") }
    }
    // Un des deux réglages change pendant que l'autre reste allumé, ou un autre thème est choisi pour le jour ou la nuit
    onFondsChanged: if (actif && vu) lancer("force")
    onThemesChanged: if (actif && vu) lancer("")
    readonly property string choixThemes: Reglages.val("THEME_JOUR", "") + "-" + Reglages.val("THEME_NUIT", "")
    onChoixThemesChanged: if (themes && vu) lancer("")

    // Première ligne de nc-theme-attend : un fichier de la session (sa disparition relance), « plein-ecran » ou « noctalia »
    property string obstacle: ""
    onObstacleChanged: if (obstacle !== "" && !obstacle.startsWith("/")) lancer("")      // fini avant que l'île ne le lise ?
    FileView {
        path: fjn.themes ? Etat.dossierSession + "/nc-theme-attend" : ""; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: fjn.obstacle = text().split("\n")[0]
        onLoadFailed: fjn.obstacle = ""
    }
    FileView {
        path: fjn.obstacle.startsWith("/") ? fjn.obstacle : ""; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoadFailed: if (path !== "") fjn.lancer("")
    }
    function evenement(nom) {
        if (obstacle === "plein-ecran" ? /^(fullscreen|workspace|focusedmon|closewindow)$/.test(nom)
                                       : obstacle === "noctalia" && nom === "openlayer") lancer("")
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) { fjn.evenement(event.name) }
    }
    Connections {
        target: Etat
        function onEcranVuChanged() { if (fjn.actif && Etat.ecranVu) fjn.lancer("") }
    }
    Component.onCompleted: if (actif) { vu = true; lancer("") }
}
