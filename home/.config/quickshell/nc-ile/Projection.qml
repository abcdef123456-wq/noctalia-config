// Projection sur un second écran ou un projecteur, comme Windows + P : Super + O (ou nc-ecrans).
// ← → : choisir un mode · ↓ ↑ : choisir le côté (Étendre) · Tab : parcourir les commandes
// Entrée : appliquer · Échap, clic dehors ou Super + O : fermer
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: w
    CadenceFenetre {}
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nc-projection"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "transparent"

    // État des écrans, lu par nc-ecrans etat : principal, autres écrans, mode et côté retenus, logo de la distribution
    property var etat: null
    readonly property var externes: etat && etat.externes ? etat.externes : []
    readonly property bool aExterne: externes.length > 0
    readonly property bool portable: !!(etat && etat.principal && etat.principal.interne)
    readonly property string logo: etat && etat.logo ? "file://" + etat.logo : ""
    readonly property var compatibles: etat && etat.compatibles ? etat.compatibles : []
    readonly property var profils: etat && etat.profils ? etat.profils : []
    readonly property bool peutEnregistrer: !!(etat && etat.peutEnregistrer)
    readonly property var sortieCompatible: compatibles.find(e => e.nom === connecteur) || compatibles[0]
    readonly property bool occupe: commande.running || lecteur.running
    property string connecteur: ""
    property string erreurEtat: ""
    property string message: ""
    property bool echec: false
    property bool aRelire: false

    readonly property var modes: [
        { id: "pc",      titre: portable ? Reglages.t("Portable seul", "Laptop only")
                                         : Reglages.t("Écran du PC seulement", "PC screen only"), allume: [true, false] },
        { id: "miroir",  titre: Reglages.t("Dupliquer", "Duplicate"),                       allume: [true, true] },
        { id: "etendre", titre: Reglages.t("Étendre", "Extend"),                            allume: [true, true] },
        { id: "externe", titre: Reglages.t("Second écran seulement", "Second screen only"), allume: [false, true] }
    ]
    readonly property var cotes: [
        { id: "gauche", titre: Reglages.t("← À gauche", "← Left") },
        { id: "droite", titre: Reglages.t("À droite →", "Right →") },
        { id: "haut",   titre: Reglages.t("↑ Au-dessus", "↑ Above") },
        { id: "bas",    titre: Reglages.t("↓ En dessous", "↓ Below") }
    ]
    property int choix: 2
    property string cote: "droite"
    property bool surCotes: false        // clavier sur la rangée des côtés (Étendre)

    Process {
        id: lecteur
        property bool lectureEnCours: false
        command: [Etat.bin + "nc-ecrans", "etat"]
        stdout: StdioCollector { id: reponse }
        stderr: StdioCollector { id: erreurLecture }
        onExited: (code, status) => terminer(code === 0 && status === 0, erreurLecture.text.trim())
        // Un échec au démarrage ne déclenche pas exited dans Quickshell.
        onRunningChanged: if (!running && lectureEnCours) terminer(false, "")

        function terminer(succes, diagnostic) {
            lectureEnCours = false
            let suivant
            if (succes) {
                try { suivant = JSON.parse(reponse.text) } catch (e) {}
            }
            if (suivant && Array.isArray(suivant.externes)) {
                if (!w.etat) {
                    w.choix = Math.max(0, w.modes.findIndex(m => m.id === suivant.mode))
                    w.cote = suivant.position || "droite"
                }
                w.etat = suivant
                w.erreurEtat = ""
            } else {
                w.erreurEtat = diagnostic
                               || Reglages.t("Impossible de lire l’état des écrans.", "Could not read the display status.")
                w.etat = null
            }
            if (w.aRelire) Qt.callLater(w.actualiser)
        }
    }

    Process {
        id: commande
        property string action: ""
        stderr: StdioCollector { id: erreurCommande }
        onExited: (code, status) => terminer(code !== 0 || status !== 0, erreurCommande.text.trim())
        onRunningChanged: if (!running && action !== "")
            terminer(true, Reglages.t("Impossible de démarrer nc-ecrans.", "Could not start nc-ecrans."))

        function terminer(echec, diagnostic) {
            const actionTerminee = action
            action = ""
            w.echec = echec
            if (w.echec) {
                w.message = diagnostic
                            || Reglages.t("Impossible de modifier les profils.", "Could not update the profiles.")
            } else if (actionTerminee === "profil-enregistrer") {
                nomProfil.clear()
                w.message = Reglages.t("Profil enregistré.", "Profile saved.")
            } else {
                w.message = Reglages.t("Profil supprimé.", "Profile deleted.")
            }
            Qt.callLater(w.actualiser)
        }
    }

    function actualiser() {
        w.aRelire = lecteur.running || commande.running
        if (!w.aRelire) {
            lecteur.lectureEnCours = true
            lecteur.running = true
        }
    }
    function lancer(action, args) {
        if (occupe) return
        message = ""
        echec = false
        commande.action = action
        commande.command = [Etat.bin + "nc-ecrans", action].concat(args)
        commande.running = true
    }
    function tester(args) {
        if (occupe) return
        // La notification de confirmation reste indépendante du panneau et de son écran.
        Quickshell.execDetached([Etat.bin + "nc-ecrans"].concat(args))
        fermer()
    }

    function fermer() { Etat.projection = false }
    function appliquer(mode, cote) {
        if (!aExterne) return
        tester([mode, cote || w.cote])
    }
    function deplacerCote(delta) {
        const i = cotes.findIndex(c => c.id === cote)
        cote = cotes[(i + delta + cotes.length) % cotes.length].id
    }
    function deplacerSortie(delta) {
        const i = compatibles.indexOf(sortieCompatible)
        connecteur = compatibles[(i + delta + compatibles.length) % compatibles.length].nom
    }
    function appliquerCompatible(mode) {
        if (!sortieCompatible) return
        tester(mode === "etendre" ? ["compatible", mode, sortieCompatible.nom, cote]
                                 : ["compatible", mode, sortieCompatible.nom])
    }
    function nomEcran(e) {
        if (e.interne) return Reglages.t("Écran du portable", "Laptop screen")
        return e.description && e.description !== "" ? e.description : e.nom
    }
    function detailEcran(e) {
        if (!e.actif) return Reglages.t("éteint", "off")
        var d = e.largeur + " × " + e.hauteur + (e.hz > 0 ? " · " + e.hz + " Hz" : "")
        return e.miroir ? d + Reglages.t(" · miroir", " · mirror") : d
    }

    // Relire la topologie à la fin de la rafale d’événements, sans sondage.
    Timer { id: relecture; interval: 350; onTriggered: w.actualiser() }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (/^(monitoradded|monitorremoved|monitoraddedv2|monitorremovedv2|configreloaded)$/.test(event.name))
                relecture.restart()
        }
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (Quickshell.screens.indexOf(w.screen) < 0) w.fermer()
            else relecture.restart()
        }
    }

    // Ouverture : fondu et léger zoom
    property real entree: 0
    Component.onCompleted: {
        entree = 1
        w.actualiser()
    }
    Behavior on entree { NumberAnimation { duration: Reglages.sobre ? 0 : 200; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45 * w.entree)
        MouseArea { anchors.fill: parent; onClicked: w.fermer() }
    }

    // Un écran dessiné : portable (avec sa base) ou écran (avec son pied) ; allumé, il montre le bureau aux couleurs
    // du thème (dégradé de gauche à droite : de1 → de2) et, s'il le faut, le logo de la distribution
    component Dessin: Item {
        property bool allume: true
        property bool enPortable: false
        property bool avecLogo: true
        property string image: ""          // logo (les composants internes ne voient pas « w »)
        property color de1: Qt.rgba(Couleurs.accent.r, Couleurs.accent.g, Couleurs.accent.b, 0.30)
        property color de2: Qt.rgba(Couleurs.violet.r, Couleurs.violet.g, Couleurs.violet.b, 0.30)
        width: 64; height: 52
        Rectangle {
            id: dalle
            width: parent.width; height: 40; radius: Couleurs.rayon(6, width, height)
            color: Couleurs.fond
            border.width: 1.5
            border.color: allume ? Couleurs.accent : Couleurs.gris4
            Rectangle {
                anchors.fill: parent; anchors.margins: 3; radius: Couleurs.rayon(3.5, width, height)
                visible: allume
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: de1 }
                    GradientStop { position: 1; color: de2 }
                }
            }
            Image {
                anchors.centerIn: parent
                width: 22; height: 26
                visible: allume && avecLogo && image !== ""
                source: image
                cache: false
                fillMode: Image.PreserveAspectFit
                smooth: true; mipmap: true
                sourceSize.height: 78
            }
        }
        // Base du portable
        Rectangle {
            visible: enPortable
            anchors { top: dalle.bottom; topMargin: 2; horizontalCenter: dalle.horizontalCenter }
            width: dalle.width + 14; height: 5; radius: Couleurs.rayon(2.5, width, height)
            color: allume ? Couleurs.gris5 : Couleurs.gris3
        }
        // Pied de l'écran
        Rectangle {
            id: pied
            visible: !enPortable
            anchors { top: dalle.bottom; horizontalCenter: dalle.horizontalCenter }
            width: 5; height: 6
            color: allume ? Couleurs.gris5 : Couleurs.gris3
        }
        Rectangle {
            visible: !enPortable
            anchors { top: pied.bottom; horizontalCenter: dalle.horizontalCenter }
            width: 24; height: 3; radius: Couleurs.rayon(1.5, width, height)
            color: allume ? Couleurs.gris5 : Couleurs.gris3
        }
    }

    component ActionProjection: Rectangle {
        id: action
        property alias texte: libelle.text
        signal clic()
        width: libelle.implicitWidth + 26
        height: 34
        radius: Couleurs.rayon(17, width, height)
        color: souris.containsMouse || activeFocus ? Couleurs.gris3 : Couleurs.gris2
        opacity: enabled ? 1 : 0.5
        activeFocusOnTab: true
        border.width: activeFocus ? 2 : 0
        border.color: Couleurs.accent
        Accessible.role: Accessible.Button
        Accessible.name: texte
        Accessible.onPressAction: if (enabled) clic()
        onActiveFocusChanged: if (activeFocus) defilement.reveler(action)
        Keys.onReturnPressed: clic()
        Keys.onEnterPressed: clic()
        Keys.onSpacePressed: clic()
        Texte { id: libelle; anchors.centerIn: parent; font.weight: Font.Medium }
        MouseArea {
            id: souris
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: action.clic()
        }
    }

    FocusScope {
        id: carte
        focus: true
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (1 - w.entree) * 16
        width: Math.min(780, parent.width - 24)
        height: Math.min(entete.implicitHeight + contenu.implicitHeight + pied.implicitHeight + 72, parent.height - 24)
        opacity: w.entree
        scale: 0.97 + 0.03 * w.entree
        Rectangle {
            anchors.fill: parent
            radius: Couleurs.rayon(30, width, height)
            color: Couleurs.fond
            border.width: 1
            border.color: Couleurs.gris3
        }
        MouseArea { anchors.fill: parent }      // un clic dans la carte ne la ferme pas

        Keys.onEscapePressed: w.fermer()

        Row {
            id: entete
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 24 }
            spacing: 14
            Image {
                width: 40; height: 48
                anchors.verticalCenter: parent.verticalCenter
                visible: w.logo !== ""
                source: w.logo
                cache: false
                fillMode: Image.PreserveAspectFit
                smooth: true; mipmap: true
                sourceSize.height: 144
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Texte { text: Reglages.t("Projeter", "Project"); font.pixelSize: 21; font.weight: Font.DemiBold }
                Texte {
                    secondaire: true
                    readonly property int nombre: w.externes.length + (w.etat && w.etat.principal ? 1 : 0)
                    text: (w.etat && w.etat.distribution ? w.etat.distribution + "  ·  " : "")
                          + (w.etat === null ? "…"
                             : w.aExterne ? Reglages.t(nombre + " écrans", nombre + " displays")
                             : Reglages.t("Aucun autre écran branché", "No other display connected"))
                }
            }
        }

        Flickable {
            id: defilement
            anchors { top: entete.bottom; bottom: pied.top; left: parent.left; right: parent.right; topMargin: 12; bottomMargin: 12; leftMargin: 24; rightMargin: 12 }
            contentWidth: width
            contentHeight: contenu.implicitHeight
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; activeFocusOnTab: false }

            function reveler(item) {
                let ancetre = item.parent
                while (ancetre && ancetre !== contentItem) ancetre = ancetre.parent
                if (!ancetre) return
                const haut = item.mapToItem(contentItem, 0, 0).y
                const bas = haut + item.height
                if (haut < contentY || bas > contentY + height) {
                    cancelFlick()
                    contentY = haut < contentY ? haut : bas - height
                }
            }

            Column {
                id: contenu
                width: defilement.width - 12
                spacing: 12

                // ── Les quatre modes ──
                Row {
                    id: clavierModes
                    width: parent.width
                    focus: true
                    activeFocusOnTab: true
                    onActiveFocusChanged: if (activeFocus) defilement.reveler(clavierModes)
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space)
                            w.appliquer(w.modes[w.choix].id)
                        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) {
                            const d = e.key === Qt.Key_Left ? -1 : 1
                            if (w.surCotes) w.deplacerCote(d)
                            else w.choix = (w.choix + d + w.modes.length) % w.modes.length
                        } else if (e.key === Qt.Key_Down && w.modes[w.choix].id === "etendre") {
                            w.surCotes = true
                            defilement.reveler(coteEtendre)
                        } else if (e.key === Qt.Key_Up) {
                            w.surCotes = false
                            defilement.reveler(clavierModes)
                        } else if (e.key === Qt.Key_Tab && w.choix < w.modes.length - 1) {
                            w.surCotes = false
                            ++w.choix
                        } else return
                        e.accepted = true
                    }
                    spacing: 12
                    Repeater {
                        model: w.modes
                        Rectangle {
                            id: tuile
                            required property var modelData
                            required property int index
                            readonly property bool choisi: w.choix === index
                            readonly property bool actuel: w.aExterne && w.etat && w.etat.mode === modelData.id
                            width: (clavierModes.width - clavierModes.spacing * (w.modes.length - 1)) / w.modes.length
                            height: 122
                            radius: Couleurs.rayon(20, width, height)
                            color: zt.containsMouse && w.aExterne && !w.occupe ? Couleurs.carteSurvol : Couleurs.carte
                            border.width: choisi ? 2 : 0
                            border.color: Couleurs.accent
                            opacity: w.aExterne ? 1 : 0.5
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Row {
                                anchors { top: parent.top; topMargin: 15; horizontalCenter: parent.horizontalCenter }
                                scale: Math.min(1, (tuile.width - 12) / implicitWidth)
                                transformOrigin: Item.Top
                                spacing: tuile.modelData.id === "etendre" ? 4 : 12
                                Dessin {
                                    image: w.logo
                                    enPortable: w.portable
                                    allume: tuile.modelData.allume[0]
                                    // Étendre : un seul bureau sur les deux écrans, le dégradé continue de l'un à l'autre
                                    de2: tuile.modelData.id === "etendre"
                                         ? Qt.rgba((Couleurs.accent.r + Couleurs.violet.r) / 2, (Couleurs.accent.g + Couleurs.violet.g) / 2, (Couleurs.accent.b + Couleurs.violet.b) / 2, 0.30)
                                         : Qt.rgba(Couleurs.violet.r, Couleurs.violet.g, Couleurs.violet.b, 0.30)
                                }
                                Dessin {
                                    image: w.logo
                                    allume: tuile.modelData.allume[1]
                                    avecLogo: tuile.modelData.id !== "etendre"
                                    de1: tuile.modelData.id === "etendre"
                                         ? Qt.rgba((Couleurs.accent.r + Couleurs.violet.r) / 2, (Couleurs.accent.g + Couleurs.violet.g) / 2, (Couleurs.accent.b + Couleurs.violet.b) / 2, 0.30)
                                         : Qt.rgba(Couleurs.accent.r, Couleurs.accent.g, Couleurs.accent.b, 0.30)
                                }
                            }
                            Texte {
                                anchors { top: parent.top; topMargin: 72; horizontalCenter: parent.horizontalCenter }
                                width: parent.width - 24
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignTop
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                text: tuile.modelData.titre
                                font.pixelSize: 14; font.weight: Font.DemiBold
                            }
                            // Mode en cours
                            Rectangle {
                                visible: tuile.actuel
                                anchors { top: parent.top; topMargin: 9; right: parent.right; rightMargin: 9 }
                                width: 8; height: 8; radius: 4
                                color: Couleurs.vert
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.titre
                            Accessible.onPressAction: w.appliquer(modelData.id)
                            MouseArea {
                                id: zt
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: w.aExterne ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onEntered: {
                                    if (clavierModes.activeFocus) {
                                        w.surCotes = false
                                        w.choix = tuile.index
                                    }
                                }
                                onClicked: w.appliquer(tuile.modelData.id)
                            }
                        }
                    }
                }

                // ── Côté du second écran (Étendre) ──
                Row {
                    id: coteEtendre
                    spacing: 8
                    opacity: w.modes[w.choix].id === "etendre" && w.aExterne ? 1 : 0.4
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    Texte {
                        anchors.verticalCenter: parent.verticalCenter
                        secondaire: true
                        rightPadding: 6
                        text: Reglages.t("Second écran :", "Second display:")
                    }
                    Repeater {
                        model: w.cotes
                        Rectangle {
                            id: puce
                            required property var modelData
                            readonly property bool pris: w.cote === modelData.id
                            width: etiq.implicitWidth + 28; height: 34; radius: Couleurs.rayon(17, width, height)
                            color: pris ? Couleurs.accent : (zc.containsMouse ? Couleurs.gris3 : Couleurs.gris2)
                            border.width: w.surCotes && pris ? 2 : 0
                            border.color: Couleurs.texte
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Texte {
                                id: etiq
                                anchors.centerIn: parent
                                text: puce.modelData.titre
                                color: puce.pris ? Couleurs.surAccent : Couleurs.texte
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: zc
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { w.cote = puce.modelData.id; w.appliquer("etendre", puce.modelData.id) }
                            }
                        }
                    }
                }

                // ── Mode compatible : seules les sorties validées sont proposées ──
                Column {
                    width: parent.width
                    spacing: 6
                    Texte { text: Reglages.t("Mode compatible", "Compatible mode"); font.weight: Font.DemiBold }
                    Texte {
                        visible: w.etat !== null && !w.sortieCompatible
                        secondaire: true
                        text: Reglages.t("Aucune sortie compatible détectée.", "No compatible output detected.")
                    }
                    Row {
                        width: parent.width
                        visible: !!w.sortieCompatible
                        spacing: 8
                        ActionProjection {
                            id: sortiePrecedente
                            visible: w.compatibles.length > 1
                            texte: "←"
                            Accessible.name: Reglages.t("Sortie compatible précédente", "Previous compatible output")
                            onClic: w.deplacerSortie(-1)
                        }
                        Texte {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - (sortiePrecedente.visible ? sortiePrecedente.width + sortieSuivante.width + 2 * parent.spacing : 0)
                            elide: Text.ElideRight
                            text: w.sortieCompatible
                                  ? w.sortieCompatible.nom + " · " + w.sortieCompatible.mode
                                    + (w.sortieCompatible.description ? " · " + w.sortieCompatible.description : "")
                                  : ""
                        }
                        ActionProjection {
                            id: sortieSuivante
                            visible: sortiePrecedente.visible
                            texte: "→"
                            Accessible.name: Reglages.t("Sortie compatible suivante", "Next compatible output")
                            onClic: w.deplacerSortie(1)
                        }
                    }
                    Flow {
                        visible: !!w.sortieCompatible
                        width: parent.width
                        spacing: 8
                        ActionProjection {
                            texte: Reglages.t("Dupliquer", "Duplicate")
                            Accessible.name: Reglages.t("Dupliquer en mode compatible", "Duplicate in compatible mode")
                            enabled: !w.occupe
                            onClic: w.appliquerCompatible("miroir")
                        }
                        ActionProjection {
                            texte: Reglages.t("Étendre", "Extend")
                            Accessible.name: Reglages.t("Étendre en mode compatible", "Extend in compatible mode")
                            enabled: !w.occupe
                            onClic: w.appliquerCompatible("etendre")
                        }
                        ActionProjection {
                            texte: w.cotes.find(c => c.id === w.cote).titre
                            Accessible.name: Reglages.t("Changer le côté de l’extension : ", "Change the extension side: ") + texte
                            onClic: w.deplacerCote(1)
                            Keys.onLeftPressed: w.deplacerCote(-1)
                            Keys.onRightPressed: w.deplacerCote(1)
                        }
                    }
                }

                // ── Profils : choix manuel, même si plusieurs écrans correspondent ──
                Column {
                    width: parent.width
                    spacing: 6
                    Texte { text: Reglages.t("Profils d’affichage", "Display profiles"); font.weight: Font.DemiBold }
                    Texte {
                        visible: w.etat !== null && w.profils.length === 0
                        secondaire: true
                        text: Reglages.t("Aucun profil enregistré.", "No saved profiles.")
                    }
                    Repeater {
                        model: w.profils
                        Row {
                            id: profil
                            required property var modelData
                            width: parent.width
                            spacing: 8
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: profil.width - appliquerProfil.width - supprimerProfil.width - 2 * profil.spacing
                                Texte { width: parent.width; text: profil.modelData.nom; elide: Text.ElideRight; font.weight: Font.Medium }
                                Texte {
                                    visible: text !== ""
                                    width: parent.width
                                    elide: Text.ElideRight
                                    secondaire: true
                                    text: !profil.modelData.disponible ? Reglages.t("Écrans requis indisponibles", "Required displays unavailable")
                                          : profil.modelData.ambigu ? Reglages.t("Correspondance ambiguë : vérifie l’appareil",
                                                                                "Ambiguous match: check the device") : ""
                                }
                            }
                            ActionProjection {
                                id: appliquerProfil
                                texte: Reglages.t("Appliquer", "Apply")
                                Accessible.name: texte + " : " + profil.modelData.nom
                                                 + (profil.modelData.ambigu ? Reglages.t(" · vérifie l’appareil", " · check the device") : "")
                                enabled: !w.occupe && profil.modelData.disponible
                                onClic: w.tester(["profil-appliquer", profil.modelData.nom])
                            }
                            ActionProjection {
                                id: supprimerProfil
                                texte: Reglages.t("Supprimer", "Delete")
                                Accessible.name: texte + " : " + profil.modelData.nom
                                enabled: !w.occupe
                                onClic: w.lancer("profil-supprimer", [profil.modelData.nom])
                            }
                        }
                    }
                    Row {
                        visible: w.peutEnregistrer
                        width: parent.width
                        spacing: 8
                        Rectangle {
                            width: parent.width - enregistrerProfil.width - parent.spacing
                            height: 34
                            radius: Couleurs.rayon(17, width, height)
                            color: Couleurs.gris2
                            border.width: nomProfil.activeFocus ? 2 : 0
                            border.color: Couleurs.accent
                            TextInput {
                                id: nomProfil
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                color: Couleurs.texte
                                selectionColor: Couleurs.accent
                                selectedTextColor: Couleurs.surAccent
                                font.family: Couleurs.police
                                font.pixelSize: 13
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true
                                selectByMouse: true
                                activeFocusOnTab: true
                                Accessible.name: Reglages.t("Nom du profil", "Profile name")
                                onAccepted: if (enregistrerProfil.enabled) enregistrerProfil.clic()
                                onActiveFocusChanged: if (activeFocus) defilement.reveler(nomProfil)
                                Texte {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: nomProfil.text === "" && !nomProfil.activeFocus
                                    secondaire: true
                                    text: nomProfil.Accessible.name
                                }
                            }
                        }
                        ActionProjection {
                            id: enregistrerProfil
                            texte: w.profils.some(p => p.nom === nomProfil.text.trim())
                                   ? Reglages.t("Remplacer le profil", "Replace profile")
                                   : Reglages.t("Enregistrer la disposition", "Save layout")
                            enabled: w.peutEnregistrer && !w.occupe && nomProfil.text.trim() !== ""
                            onClic: w.lancer("profil-enregistrer", [nomProfil.text.trim()])
                        }
                    }
                    Texte {
                        visible: w.etat !== null && !w.peutEnregistrer
                        width: parent.width
                        wrapMode: Text.WordWrap
                        secondaire: true
                        text: Reglages.t("Enregistrement indisponible. Si un test est en cours, termine-le puis actualise.",
                                         "Saving is unavailable. If a preview is in progress, finish it and then refresh.")
                    }
                }

                // ── Écrans branchés ──
                Column {
                    spacing: 6
                    width: parent.width
                    Repeater {
                        model: w.etat && w.etat.principal ? [w.etat.principal].concat(w.externes) : w.externes
                        Row {
                            required property var modelData
                            width: parent.width
                            spacing: 10
                            Rectangle {
                                id: voyant
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7; height: 7; radius: 3.5
                                color: modelData.actif ? Couleurs.vert : Couleurs.gris5
                            }
                            Texte {
                                width: Math.min(implicitWidth, parent.width - voyant.width - detail.width - 2 * parent.spacing)
                                text: w.nomEcran(modelData); font.weight: Font.Medium; elide: Text.ElideRight
                            }
                            Texte { id: detail; secondaire: true; text: w.detailEcran(modelData) }
                        }
                    }
                    Texte {
                        visible: w.etat !== null && !w.aExterne
                        secondaire: true
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Reglages.t("Branche un écran ou un projecteur (HDMI, USB-C…) : il apparaîtra ici.",
                                         "Connect a display or a projector (HDMI, USB-C…): it will show up here.")
                    }
                }
            }
        }

        Column {
            id: pied
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 24 }
            spacing: 6
            Texte {
                width: parent.width
                visible: text !== ""
                maximumLineCount: 2
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                textFormat: Text.PlainText
                color: w.echec || w.erreurEtat !== "" ? Couleurs.rouge : Couleurs.texte
                text: w.echec && w.message !== "" ? w.message : w.erreurEtat || w.message
            }
            Flow {
                width: parent.width
                spacing: 8
                ActionProjection {
                    texte: Reglages.t("Actualiser", "Refresh")
                    enabled: !w.occupe
                    onClic: {
                        w.echec = false
                        w.message = ""
                        w.actualiser()
                    }
                }
                ActionProjection {
                    visible: w.etat !== null && w.etat.sansfil === true
                    texte: Reglages.t("Projeter sans fil…", "Wireless display…")
                    enabled: !w.occupe
                    onClic: { Quickshell.execDetached([Etat.bin + "nc-ecrans", "sans-fil"]); w.fermer() }
                }
                Texte {
                    height: 34
                    verticalAlignment: Text.AlignVCenter
                    secondaire: true
                    font.pixelSize: 12
                    text: Reglages.t("← → mode   ↓ côté   Tab parcourir   Entrée appliquer   Échap fermer",
                                     "← → mode   ↓ side   Tab browse   Enter apply   Esc close")
                }
            }
        }
    }
}
