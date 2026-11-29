// Glissière tactile du Centre de contrôle (volume, luminosité, mixeur audio) :
// icône cliquable, piste épaisse façon macOS / Material 3 / Brutaliste adaptée à chaque archétype de thème,
// glisser fluide, molette et bouton de détails optionnel.
import QtQuick

Item {
    id: glissiere
    property string icone: "volume_up"
    property string titre: ""
    property real valeur: 0.5
    property bool muet: false
    property bool aDetails: false
    property bool compact: false
    property bool petale: false
    signal changer(real v)
    signal basculerMuet()
    signal ouvrirDetails(Item bouton)

    readonly property bool estBrut: Couleurs.styleBrut || Couleurs.styleTerminal
    readonly property bool estEditorial: Couleurs.styleEditorial
    readonly property bool estNeon: Couleurs.styleNeon
    readonly property real niveau: muet ? 0 : Math.max(0, Math.min(1, valeur))
    implicitHeight: compact ? 32 : 40
    function ajuster(pas) { changer(Math.max(0, Math.min(1, valeur + pas))) }

    // Bouton icône (ex. couper le son)
    Rectangle {
        id: boutonIco
        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
        width: glissiere.compact ? 26 : 32
        height: width
        radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(glissiere.estBrut ? 2 : width / 2, width, height)
        color: glissiere.petale ? (zIco.contientPointeur ? PetalePanneaux.rose : "transparent")
             : (zIco.contientPointeur ? Couleurs.accentDoux
             : (glissiere.estEditorial ? "transparent" : Qt.alpha(Couleurs.voile, Couleurs.sombre ? 0.07 : 0.06)))
        border.width: !glissiere.petale && (glissiere.estBrut || glissiere.estEditorial) ? 1 : 0
        border.color: zIco.contientPointeur ? Couleurs.accent : Couleurs.bordureSubtile
        Behavior on color { enabled: !Reglages.sobre; ColorAnimation { duration: 110 } }

        Ico {
            anchors.centerIn: parent
            nom: glissiere.icone
            taille: glissiere.compact ? 15 : 17
            color: glissiere.petale ? (glissiere.muet ? PetalePanneaux.secondaire : PetalePanneaux.accent)
                                    : (glissiere.muet ? Couleurs.texteSec : Couleurs.accent)
        }
        ControleAction {
            id: zIco
            anchors.fill: parent
            text: glissiere.titre
            onClicked: glissiere.basculerMuet()
        }
    }

    Texte {
        id: etiquette
        visible: glissiere.petale && !glissiere.compact && glissiere.width >= 285
        anchors.left: boutonIco.right; anchors.verticalCenter: parent.verticalCenter
        width: visible ? 88 : 0
        text: glissiere.titre
        color: PetalePanneaux.encre
        font.family: PetalePanneaux.corps; font.pixelSize: 12; font.weight: Font.DemiBold
    }

    // Piste interactive (épaisse capsule façon Apple/M3, ou rail net sur Brutaliste/Terminal/Éditorial)
    Item {
        id: pisteZone
        anchors.left: etiquette.right; anchors.leftMargin: 10
        anchors.right: pct.left; anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        height: glissiere.compact ? 24 : 30
        activeFocusOnTab: true
        Accessible.role: Accessible.Slider
        Accessible.name: glissiere.titre
        Accessible.description: pct.text
        Keys.onLeftPressed: glissiere.ajuster(-0.05)
        Keys.onRightPressed: glissiere.ajuster(0.05)
        Keys.onDownPressed: glissiere.ajuster(-0.05)
        Keys.onUpPressed: glissiere.ajuster(0.05)
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Home) glissiere.changer(0)
            else if (event.key === Qt.Key_End) glissiere.changer(1)
            else return
            event.accepted = true
        }

        Rectangle {
            id: fondPiste
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: glissiere.petale ? 6 : (glissiere.estEditorial ? 4 : (glissiere.estBrut ? 10 : (glissiere.compact ? 10 : 14)))
            radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(glissiere.estBrut ? 2 : height / 2, width, height)
            color: glissiere.petale ? (PetalePanneaux.paletteEtendue ? PetalePanneaux.filet : PetalePanneaux.rose)
                                    : Qt.alpha(Couleurs.voile, Couleurs.sombre ? 0.11 : 0.10)
            border.width: pisteZone.activeFocus ? 2 : (glissiere.estBrut || glissiere.petale && PetalePanneaux.paletteEtendue ? 1 : 0)
            border.color: pisteZone.activeFocus ? (glissiere.petale ? PetalePanneaux.accent : Couleurs.accent)
                         : glissiere.petale && PetalePanneaux.paletteEtendue ? PetalePanneaux.secondaire : Couleurs.bordureSubtile

            Rectangle {
                width: Math.max(glissiere.niveau > 0.01 ? height : 0, parent.width * glissiere.niveau)
                height: parent.height
                radius: parent.radius
                color: glissiere.petale ? (glissiere.muet ? PetalePanneaux.secondaire : PetalePanneaux.accent)
                                       : (glissiere.muet ? Couleurs.gris4 : (glissiere.estNeon || glissiere.estBrut ? Couleurs.accent : Couleurs.jauge))
                Behavior on width { enabled: !dragPiste.pressed && !Reglages.sobre; NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
            }
        }

        // Curseur tactile (discret sur piste épaisse, net sur Editorial/Brut)
        Rectangle {
            id: curseur
            x: Math.max(0, Math.min(parent.width - width, parent.width * glissiere.niveau - width / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: glissiere.petale ? (dragPiste.pressed || dragPiste.containsMouse ? 14 : 12)
                   : (dragPiste.pressed || dragPiste.containsMouse
                   ? (glissiere.estBrut ? 12 : 18)
                   : (glissiere.estEditorial ? 14 : (glissiere.estBrut ? 10 : 16)))
            height: glissiere.estBrut ? 16 : width
            radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(glissiere.estBrut ? 2 : width / 2, width, height)
            color: glissiere.petale ? (glissiere.muet ? PetalePanneaux.secondaire : PetalePanneaux.accent)
                                   : (Couleurs.sombre ? "#ffffff" : Couleurs.fond)
            border.width: glissiere.petale ? 1 : 2
            border.color: glissiere.petale ? PetalePanneaux.papier : (glissiere.muet ? Couleurs.gris4 : Couleurs.accent)
            Behavior on width { enabled: !Reglages.sobre; NumberAnimation { duration: 90 } }
        }

        MouseArea {
            id: dragPiste
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            function appliquer(mx) {
                if (width <= 0) return
                glissiere.changer(Math.max(0, Math.min(1, mx / width)))
            }
            onPressed: m => { pisteZone.forceActiveFocus(Qt.MouseFocusReason); appliquer(m.x) }
            onPositionChanged: m => { if (pressed) appliquer(m.x) }
            onWheel: w => {
                glissiere.ajuster(w.angleDelta.y > 0 ? 0.05 : -0.05)
                w.accepted = true
            }
        }
    }

    Texte {
        id: pct
        anchors.right: boutonDetails.visible ? boutonDetails.left : parent.right
        anchors.rightMargin: boutonDetails.visible ? 4 : 0
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        horizontalAlignment: Text.AlignRight
        text: Math.round(glissiere.niveau * 100) + (glissiere.petale && !Reglages.en ? " %" : "%")
        color: glissiere.petale ? PetalePanneaux.secondaire : (glissiere.muet ? Couleurs.texteSec : Couleurs.texte)
        font.family: glissiere.petale ? PetalePanneaux.corps : Couleurs.police
        font.pixelSize: glissiere.estBrut ? 11 : 12
        font.weight: Font.DemiBold
        font.features: ({ "tnum": 1 })
    }

    Rectangle {
        id: boutonDetails
        visible: glissiere.aDetails
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        width: 26; height: 26
        radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(glissiere.estBrut ? 2 : 13, width, height)
        color: zDet.contientPointeur ? (glissiere.petale ? PetalePanneaux.rose : Couleurs.accentDoux) : "transparent"
        Ico {
            anchors.centerIn: parent; nom: "chevron_right"; taille: 17
            color: glissiere.petale ? (zDet.contientPointeur ? PetalePanneaux.accent : PetalePanneaux.secondaire)
                                   : (zDet.contientPointeur ? Couleurs.accent : Couleurs.texteSec)
        }
        ControleAction {
            id: zDet
            anchors.fill: parent
            text: Reglages.t("Détails : ", "Details: ") + glissiere.titre
            onClicked: glissiere.ouvrirDetails(zDet)
        }
    }
}
