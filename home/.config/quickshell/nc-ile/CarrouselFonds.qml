// Super + W : le connecteur est choisi à l'ouverture, jamais repris du focus pendant la navigation.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: w
    required property string connecteur
    signal fermeture()

    readonly property var ecran: Quickshell.screens.find(s => s.name === connecteur) || null
    screen: ecran
    visible: ecran !== null && !dialogueExterne
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nc-carrousel-fonds"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "#121212"
    readonly property real tailleTexte: Math.max(13, 15 * bande.zoom)

    function fermerSiAbsent() { if (!ecran) fermeture() }
    onEcranChanged: if (!ecran) Qt.callLater(fermerSiAbsent)
    Component.onCompleted: {
        if (ecran) actualiser()
        else Qt.callLater(fermerSiAbsent)
    }

    property var catalogue: null
    readonly property var fonds: catalogue ? catalogue.fonds : []
    property string recherche: ""
    readonly property var resultats: {
        const mot = recherche.trim().toLowerCase()
        return mot ? fonds.filter(f => correspond(f.titre.toLowerCase(), mot)) : fonds
    }
    readonly property int nombre: resultats.length
    readonly property var selection: nombre ? resultats[boucle(cible, nombre)] : null
    readonly property string groupe: {
        if (!selection) return ""
        const nom = selection.perso ? Reglages.t("Mes fonds", "My wallpapers")
                    : catalogue.theme ? Reglages.t("Fonds du thème", "Theme wallpapers") : Reglages.t("Fonds", "Wallpapers")
        const debutPerso = fonds.findIndex(f => f.perso)
        const debut = selection.perso ? debutPerso : 0
        const fin = !selection.perso && debutPerso >= 0 ? debutPerso : fonds.length
        return nom + "  ·  " + (fonds.indexOf(selection) - debut + 1) + " / " + (fin - debut)
    }

    // Les index restent continus quand on passe de la dernière image à la première.
    property int cible: 0
    property real position: 0
    property int sens: 0
    function boucle(i, n) { return ((i % n) + n) % n }
    function centrer(i, animer) {
        mouvement.stop()
        const direction = Math.sign(i - position)
        cible = i
        sens = direction
        if (!animer || Reglages.sobre || sens === 0) {
            position = i
        } else {
            // Pour un saut lointain, ne pas charger toutes les vignettes traversées en un éclair.
            if (Math.abs(i - position) > bande.portee) position = i - sens
            mouvement.to = i
            mouvement.start()
        }
    }
    function pas(delta) {
        if (nombre > 1) centrer(cible + delta, true)
    }
    function extremite(fin) {
        if (nombre > 1) centrer(cible - boucle(cible, nombre) + (fin ? nombre - 1 : 0), true)
    }
    function correspond(titre, mot) {
        let j = 0
        for (let i = 0; i < titre.length; i++) {
            if (titre[i] === mot[j] && ++j === mot.length) return true
        }
        return false
    }
    function choisir(chemin) {
        centrer(Math.max(0, resultats.findIndex(f => f.chemin === chemin)), false)
    }
    function chercher(texte) {
        recherche = texte
        choisir(texte.trim() ? "" : catalogue.actuel)
    }
    NumberAnimation {
        id: mouvement
        target: w
        property: "position"
        duration: 180
        easing.type: Easing.OutCubic
    }
    Connections {
        target: Reglages
        function onSobreChanged() {
            if (Reglages.sobre && mouvement.running) w.centrer(w.cible, false)
        }
    }

    // Une commande à la fois : les modifications relisent le catalogue du même écran.
    property string operation: ""
    readonly property bool occupe: operation !== ""
    property bool dialogueExterne: false
    property bool fermerApresSucces: false
    property bool fermetureDemandee: false
    property string message: ""
    property bool echec: false
    function fermer() {
        if (occupe && operation !== "carrousel") fermetureDemandee = true
        else fermeture()
    }
    function lancer(action, args, fermerApres, horsEcran) {
        if (occupe) return
        if (action !== "carrousel") { message = ""; echec = false }
        operation = action
        fermerApresSucces = fermerApres
        dialogueExterne = horsEcran
        commande.exec(args)
    }
    function ncFonds(action, args = [], fermerApres = false, horsEcran = false) {
        lancer(action, [Etat.bin + "nc-fonds", action].concat(args), fermerApres, horsEcran)
    }
    function actualiser() { ncFonds("carrousel", [connecteur]) }
    function derniereLigne(texte) {
        texte = texte.trim()
        return texte.slice(texte.lastIndexOf("\n") + 1).trim()
    }
    function terminer(succes, sortie, erreur) {
        const action = operation
        operation = ""
        if (fermetureDemandee || (succes && fermerApresSucces)) {
            fermeture()
            return
        }
        dialogueExterne = false
        if (action === "carrousel") {
            let suivant
            if (succes) {
                try { suivant = JSON.parse(sortie) } catch (e) {}
            }
            if (suivant && Array.isArray(suivant.fonds)) {
                const chemin = selection ? selection.chemin : ""
                catalogue = suivant
                const index = chemin ? resultats.findIndex(f => f.chemin === chemin) : -1
                if (index >= 0) centrer(index, false)
                else choisir(suivant.actuel)
            } else {
                echec = true
                message = derniereLigne(erreur) || Reglages.t("Impossible de lire les fonds d’écran.", "Could not read the wallpapers.")
            }
            return
        }
        echec = !succes
        message = derniereLigne(succes ? sortie : erreur.trim() || sortie)
        if (echec && !message) message = Reglages.t("L’action a échoué.", "The action failed.")
        // Un masquage peut avoir été enregistré même si la corbeille a échoué.
        if (action === "masquer" || action === "retirer" || action === "ranger" || (action === "garder" && succes))
            Qt.callLater(actualiser)
    }
    Process {
        id: commande
        stdout: StdioCollector { id: sortieCommande }
        stderr: StdioCollector { id: erreurCommande }
        onExited: (code, status) => w.terminer(code === 0 && status === 0, sortieCommande.text, erreurCommande.text)
        // Quickshell ne signale pas exited si l'exécutable n'a pas démarré.
        onRunningChanged: if (!running && w.occupe) w.terminer(false, "", "")
    }

    function appliquer(fond) {
        if (fond) lancer("appliquer", ["noctalia", "msg", "wallpaper-set", fond.chemin], true, false)
    }
    function masquer(fond) {
        if (fond.chemin !== catalogue.actuel) {
            ncFonds("masquer", [fond.chemin])
            return
        }
        if (fonds.length === 1) {
            echec = true
            message = Reglages.t("C’est ton seul fond : il ne peut pas être masqué.", "It is your only wallpaper: it cannot be hidden.")
            return
        }
        const i = fonds.indexOf(fond)
        let autre = null
        for (let pas = 1; pas < fonds.length; pas++) {
            const candidat = fonds[(i + pas) % fonds.length]
            if (candidat.perso === fond.perso) { autre = candidat; break }
            if (!autre) autre = candidat
        }
        ncFonds("masquer", ["--notifier", fond.chemin, "--poser", autre.chemin], true)
    }
    function ranger(fond) {
        const actuel = catalogue.actuel
        // Dans un thème, le fond affiché peut être à la racine sans figurer dans le catalogue.
        const racine = Quickshell.env("HOME") + "/Pictures/Wallpapers/"
        const suit = fond ? fond.chemin === actuel : actuel.startsWith(racine) && !actuel.slice(racine.length).includes("/")
        const args = suit ? ["--notifier", "--affiche", actuel] : []
        if (fond) args.push(fond.chemin)
        ncFonds("ranger", args, suit)
    }
    function urlFichier(chemin) {
        return chemin ? "file://" + chemin.split("/").map(encodeURIComponent).join("/") : ""
    }

    Image {
        anchors.fill: parent
        source: w.urlFichier(w.catalogue ? w.catalogue.fondFlou : "")
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.58) }
            GradientStop { position: 0.48; color: Qt.rgba(0, 0, 0, 0.12) }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.76) }
        }
    }

    component Libelle: Texte {
        color: "#f5f5f5"
        font.pixelSize: w.tailleTexte
        horizontalAlignment: Text.AlignHCenter
        style: Text.Raised
        styleColor: "#e0000000"
    }
    component Action: Rectangle {
        id: bouton
        property alias texte: libelle.text
        signal clic()
        width: libelle.implicitWidth + 26
        height: 34
        radius: Couleurs.rayon(Couleurs.rayonBouton, width, height)
        color: souris.containsMouse ? "#343434" : "#232323"
        border.width: 1
        border.color: "#565656"
        opacity: enabled ? 1 : 0.55
        Accessible.role: Accessible.Button
        Accessible.name: texte
        Accessible.onPressAction: if (enabled) clic()
        Libelle { id: libelle; anchors.centerIn: parent; font.weight: Font.Medium }
        MouseArea {
            id: souris
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: bouton.clic()
        }
    }

    FocusScope {
        id: clavier
        anchors.fill: parent
        focus: true
        clip: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: event => {
            event.accepted = true
            switch (event.key) {
            case Qt.Key_Left:
            case Qt.Key_Up:
            case Qt.Key_Backtab: w.pas(-1); break
            case Qt.Key_Right:
            case Qt.Key_Down: w.pas(1); break
            case Qt.Key_Tab: w.pas(event.modifiers & Qt.ShiftModifier ? -1 : 1); break
            case Qt.Key_Home: w.extremite(false); break
            case Qt.Key_End: w.extremite(true); break
            case Qt.Key_Enter:
            case Qt.Key_Return: if (!event.isAutoRepeat) w.appliquer(w.selection); break
            case Qt.Key_Escape: w.fermer(); break
            case Qt.Key_Backspace:
                if (w.recherche) w.chercher(event.modifiers & Qt.ControlModifier ? "" : Array.from(w.recherche).slice(0, -1).join(""))
                break
            default:
                if (w.catalogue && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                        && event.text && !/[\x00-\x1f\x7f]/.test(event.text) && (w.recherche || event.text.trim()))
                    w.chercher(w.recherche + event.text)
                else event.accepted = false
            }
        }

        Action {
            anchors { top: parent.top; right: parent.right; margins: 22 }
            z: 2
            texte: "×"
            Accessible.name: Reglages.t("Fermer", "Close")
            onClic: w.fermer()
        }

        Column {
            anchors { bottom: bande.top; horizontalCenter: parent.horizontalCenter; bottomMargin: 13 }
            width: parent.width - 32
            spacing: 5
            Libelle {
                width: parent.width
                visible: w.recherche !== ""
                text: Reglages.t("Recherche : ", "Search: ") + w.recherche
            }
            Libelle {
                width: parent.width
                visible: !!w.selection
                text: w.groupe
                font.weight: Font.DemiBold
            }
        }

        Item {
            id: bande
            anchors.centerIn: parent
            width: parent.width
            height: 450 * zoom
            readonly property real zoom: Math.min(2, width / 1600, parent.height / 1000)
            readonly property real espace: 4 * zoom
            readonly property int portee: Math.max(3, Math.min(12, Math.ceil((width / (zoom || 1) - 600) / 230)))
            // Pool borné à la surface visible. Quand la fenêtre glisse d'une place, une seule vignette change de fond.
            readonly property int places: Math.min(w.nombre, 2 * portee + 2)
            readonly property int debut: places === 2 ? Math.floor(w.position) - (w.sens > 0 && w.position === w.cible ? 1 : 0)
                                                      : Math.round(w.position) - Math.floor((places - 1) / 2)
            function reduction(distance) { return distance <= 1 ? 1 : Math.max(0.58, Math.pow(0.88, distance - 1)) }
            function largeur(distance) {
                const t = Math.min(1, distance)
                return (600 * (1 - t) + 192 * t * reduction(distance)) * zoom
            }
            function abscisse(indice) {
                const i = Math.floor(w.position)
                const fraction = w.position - i
                let taille = largeur(fraction)
                let x = width / 2 - fraction * ((taille + largeur(1 - fraction)) / 2 + espace)
                const sens = Math.sign(indice - i)
                for (let k = i; k !== indice; k += sens) {
                    const suivante = largeur(Math.abs(k + sens - w.position))
                    x += sens * ((taille + suivante) / 2 + espace)
                    taille = suivante
                }
                return x
            }

            Repeater {
                model: bande.places
                delegate: Item {
                    id: carte
                    required property int index
                    readonly property int indice: bande.debut + w.boucle(index - bande.debut, bande.places)
                    readonly property var fond: w.resultats[w.boucle(indice, w.nombre)]
                    readonly property real distance: Math.abs(indice - w.position)
                    readonly property real coeur: bande.largeur(distance)
                    // Débord du parallélogramme précalculé par nc-carousel-thumbs.
                    readonly property real biais: 0.30 * height
                    height: (450 - 30 * Math.min(distance, 1)) * bande.reduction(distance) * bande.zoom
                    width: coeur + biais
                    x: bande.abscisse(indice) - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    z: -distance
                    opacity: (1 - 0.30 * Math.min(distance, 1)) * (1 - 0.5 * Math.min(1, Math.max(0, distance - 2)))
                    Accessible.role: Accessible.Button
                    Accessible.name: fond ? fond.titre : ""
                    Accessible.onPressAction: choisir()
                    function choisir() {
                        if (indice === w.cible) w.appliquer(fond)
                        else w.centrer(indice, true)
                    }

                    Rectangle {
                        visible: vignette.status !== Image.Ready && (!grande.visible || grande.status !== Image.Ready)
                        width: carte.coeur; height: parent.height
                        color: Qt.alpha(Couleurs.carte, 0.82)
                        border.color: carte.indice === w.cible ? Couleurs.accent : Couleurs.bordureSubtile
                        transform: Matrix4x4 {
                            matrix: Qt.matrix4x4(1, -0.30, 0, carte.biais, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                        }
                    }
                    Image {
                        id: vignette
                        anchors.fill: parent
                        source: w.urlFichier(carte.fond ? carte.fond.etroit : "")
                        asynchronous: true
                        mipmap: true
                        visible: !grande.visible
                    }
                    Image {
                        id: grande
                        anchors.fill: parent
                        source: w.urlFichier(carte.fond && carte.distance <= 1.05 ? carte.fond.large : "")
                        asynchronous: true
                        mipmap: true
                        visible: carte.distance < 0.5 && status === Image.Ready
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressed: souris => {
                            const bord = carte.biais * (1 - souris.y / height)
                            souris.accepted = souris.x >= bord && souris.x < bord + carte.coeur
                        }
                        onClicked: carte.choisir()
                    }
                }
            }

            Libelle {
                anchors.centerIn: parent
                width: parent.width - 32
                visible: w.nombre === 0
                wrapMode: Text.WordWrap
                font.pixelSize: 20
                font.weight: Font.DemiBold
                text: !w.catalogue ? (w.occupe ? Reglages.t("Lecture des fonds d’écran…", "Loading wallpapers…") : "")
                    : w.fonds.length ? Reglages.t("Aucun fond d’écran trouvé", "No wallpaper found")
                    : Reglages.t("Aucun fond ici : ajoute les tiens avec « Ajouter un fond… »", "No wallpapers here: add yours with “Add a wallpaper…”")
            }
        }

        Column {
            id: gestion
            anchors { top: bande.bottom; horizontalCenter: parent.horizontalCenter; topMargin: 13 }
            width: parent.width - 32
            spacing: 8
            readonly property int aRanger: w.catalogue ? w.catalogue.aRanger : 0
            Libelle {
                width: parent.width
                visible: !!w.selection
                text: w.selection ? w.selection.titre : ""
            }
            Libelle {
                width: parent.width
                visible: gestion.aRanger > 0
                wrapMode: Text.WordWrap
                text: Reglages.t("Tes %1 fond(s) à la racine : les ranger dans « Mes fonds » ?",
                                  "Your %1 wallpaper(s) at the top level: move them to “My wallpapers”?").arg(gestion.aRanger)
            }
            Flow {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(gestion.width, Math.max(0, visibleChildren.reduce((total, bouton) => total + bouton.width + spacing, -spacing)))
                spacing: 8
                enabled: !w.occupe
                Action { visible: gestion.aRanger > 0; texte: Reglages.t("Oui, les ranger", "Yes, move them"); onClic: w.ranger(null) }
                Action { visible: gestion.aRanger > 0; texte: Reglages.t("Non", "No"); onClic: w.ncFonds("garder") }
                Action {
                    visible: gestion.aRanger === 0
                    texte: Reglages.t("Ajouter un fond…", "Add a wallpaper…")
                    onClic: w.ncFonds("ajouter", ["--notifier"], true, true)
                }
                Action {
                    visible: gestion.aRanger === 0
                    texte: Reglages.t("Ouvrir le dossier", "Open the folder")
                    onClic: w.ncFonds("ouvrir", [], true, true)
                }
                Action {
                    visible: gestion.aRanger === 0 && !!w.selection && w.selection.perso
                    texte: Reglages.t("Mettre à la corbeille", "Move to trash")
                    onClic: w.ncFonds("retirer", [w.selection.chemin])
                }
                Action {
                    visible: gestion.aRanger === 0 && !!w.selection && w.selection.livre && !w.selection.perso
                    texte: Reglages.t("Masquer ce fond", "Hide this wallpaper")
                    onClic: w.masquer(w.selection)
                }
                Action {
                    visible: gestion.aRanger === 0 && !!w.selection && w.selection.racine
                    texte: Reglages.t("Ranger dans Mes fonds", "Move to My wallpapers")
                    onClic: w.ranger(w.selection)
                }
            }
            Libelle {
                width: parent.width
                visible: w.message !== ""
                color: w.echec ? "#ffb4ab" : "#f5f5f5"
                text: w.message
            }
        }
    }
}
