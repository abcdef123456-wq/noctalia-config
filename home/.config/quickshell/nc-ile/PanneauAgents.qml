import QtQuick
import Quickshell
import Quickshell.Wayland
import "ThemeAgents.js" as ThemeAgents

PanelWindow {
    id: fen
    CadenceFenetre {}
    objectName: "nc-agents-fenetre"

    required property var ancre
    required property string bord
    property int hautReserve: 0
    property int basReserve: 0
    property int gaucheReserve: 0
    property int droiteReserve: 0
    signal fermer(bool rendreFocus)

    readonly property var mouv: Mouvement.pourEcran(fen.screen ? fen.screen.name : "")
    readonly property bool animer: !Reglages.sobre && !Notifs.enPause && mouv.actif
    property real ouverture: animer ? 0 : 1
    property bool fermetureEnCours: false
    property bool rendreFocusFermer: false

    Behavior on ouverture {
        enabled: fen.animer
        NumberAnimation { duration: Math.max(140, Math.min(200, fen.mouv.duree)); easing.type: Easing.OutCubic }
    }

    Timer {
        id: timerFermeture
        interval: Math.max(110, Math.min(160, Math.round(fen.mouv.duree * 0.72)))
        onTriggered: {
            fen.fermetureEnCours = false
            fen.fermer(fen.rendreFocusFermer)
        }
    }

    function demanderFermeture(rendreFocus) {
        if (fermetureEnCours) return
        if (!animer) {
            fermer(rendreFocus)
            return
        }
        fermetureEnCours = true
        rendreFocusFermer = rendreFocus
        ouverture = 0
        timerFermeture.restart()
    }

    readonly property bool etendue: PetalePanneaux.actif
    readonly property color papier: etendue ? PetalePanneaux.papier : Couleurs.fond
    readonly property color filet: etendue ? PetalePanneaux.filet : Couleurs.bordureSubtile
    readonly property color encre: etendue ? PetalePanneaux.encre : Couleurs.texte
    readonly property real rayon: ThemeAgents.rayonPanneau(Couleurs.themeActif, PetalePanneaux.angulaire)

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "nc-agents"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    MouseArea {
        id: clicExterieur
        objectName: "nc-agents-exterieur"
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: fen.demanderFermeture(false)
    }

    Item {
        id: panneau
        objectName: "nc-agents-panneau"
        focus: true
        opacity: fen.ouverture
        scale: 0.96 + 0.04 * fen.ouverture
        transformOrigin: fen.bord === "bottom" ? Item.Bottom : Item.Top
        transform: Translate { y: (1 - fen.ouverture) * (fen.bord === "bottom" ? 8 : -8) }

        readonly property real margeG: Math.max(8, fen.gaucheReserve + 8)
        readonly property real margeD: Math.max(8, fen.droiteReserve + 8)
        readonly property real margeH: Math.max(8, fen.hautReserve + 8)
        readonly property real margeB: Math.max(8, fen.basReserve + 8)
        readonly property real largeurUtile: Math.max(220, fen.width - margeG - margeD)
        readonly property real hauteurUtile: Math.max(160, fen.height - margeH - margeB)
        readonly property real largeurCible: Math.min(340, largeurUtile)
        readonly property real hauteurCible: Math.min(hauteurUtile, Math.max(134, vue.hauteurIdeale + 8))

        readonly property var rectAncre: fen.ancre || Qt.rect(fen.width / 2 - 48, fen.bord === "bottom" ? fen.height - 44 : 10, 96, 32)
        readonly property real xBrut: fen.bord === "left"
            ? rectAncre.x
            : rectAncre.x + rectAncre.width / 2 - largeurCible / 2
        readonly property real yBrut: fen.bord === "bottom"
            ? rectAncre.y - hauteurCible - 8
            : rectAncre.y + rectAncre.height + 8

        x: Math.round(Math.max(margeG, Math.min(fen.width - margeD - largeurCible, xBrut)))
        y: Math.round(Math.max(margeH, Math.min(fen.height - margeB - hauteurCible, yBrut)))
        width: Math.round(largeurCible)
        height: Math.round(hauteurCible)

        Behavior on y { enabled: fen.animer && fen.ouverture >= 0.99; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: fen.animer && fen.ouverture >= 0.99; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

        Component.onCompleted: {
            panneau.forceActiveFocus()
            fen.ouverture = 1
        }
        Keys.onEscapePressed: event => {
            fen.demanderFermeture(true)
            event.accepted = true
        }
        Keys.onUpPressed: event => {
            vue.deplacerSelection(-1)
            event.accepted = true
        }
        Keys.onDownPressed: event => {
            vue.deplacerSelection(1)
            event.accepted = true
        }

        // Absorbe les clics intérieurs pour éviter la fermeture par clicExterieur.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Rectangle {
            visible: !PetalePanneaux.angulaire && !PetalePanneaux.oled
            anchors.fill: fond
            anchors.margins: -1
            transform: Translate { y: fen.bord === "bottom" ? -2 : 2 }
            radius: fond.radius + 1
            color: Qt.alpha("#000000", Couleurs.sombre ? 0.28 : 0.14)
        }

        Rectangle {
            id: fond
            objectName: "nc-agents-fond"
            anchors.fill: parent
            radius: fen.rayon
            color: fen.papier
            border.width: 1
            border.color: fen.filet

            VueAgents {
                id: vue
                anchors.fill: parent
                dansPanneau: true
                largeurContenu: fond.width
                onFermerDemande: fen.demanderFermeture(true)
                onOuvrirTerminalDemande: fen.demanderFermeture(false)
            }
        }
    }
}
