import QtQuick
import "ThemeAgents.js" as ThemeAgents

ControleAction {
    id: appelPill
    objectName: "nc-appel-pastille"

    property string variante: ""
    property bool compacte: false
    property int hauteur: 22
    property bool actif: false
    signal activer()

    readonly property bool animer: !Reglages.sobre && !Notifs.enPause
    readonly property bool etendue: PetalePanneaux.actif
    readonly property color fondDoux: etendue ? PetalePanneaux.fondDoux : Couleurs.carte
    readonly property color filet: etendue ? PetalePanneaux.filet : Couleurs.bordureSubtile
    readonly property color encre: etendue ? PetalePanneaux.encre : Couleurs.texte
    readonly property color vert: etendue ? PetalePanneaux.vert : Couleurs.vert
    readonly property color ambre: etendue ? PetalePanneaux.ambre : Couleurs.orange
    readonly property string police: etendue ? PetalePanneaux.corps : Couleurs.police

    readonly property color teinte: Appel.muet ? ambre : vert
    readonly property color fondPastille: ThemeAgents.melanger(teinte, Appel.muet ? 0.16 : 0.14, fondDoux)
    readonly property color couleurTexte: ThemeAgents.lisible(teinte, fondPastille, encre)
    readonly property real rayon: ThemeAgents.rayonPastille(Couleurs.themeActif, PetalePanneaux.angulaire, variante)
    readonly property real rayonEffectif: rayon >= 11 ? height / 2 : rayon

    readonly property int margeH: compacte ? 5 : 7
    implicitWidth: Math.max(compacte ? 44 : 74, rangee.implicitWidth + 2 * margeH)
    implicitHeight: Math.max(20, hauteur)
    width: implicitWidth
    height: implicitHeight
    padding: 0
    scale: pressed ? 0.96 : (contientPointeur ? 1.02 : 1.0)
    Behavior on scale { enabled: appelPill.animer; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Button
    Accessible.name: (Appel.appli !== "" ? Appel.appli + " · " : "") + Appel.dureeTexte
        + (Appel.muet ? " · " + Reglages.t("Micro coupé", "Muted") : "")

    onClicked: activer()

    background: Rectangle {
        radius: appelPill.rayonEffectif
        color: appelPill.contientPointeur ? Qt.lighter(appelPill.fondPastille, 1.08) : appelPill.fondPastille
        border.width: Appel.muet || appelPill.actif ? 1 : 0
        border.color: Appel.muet ? appelPill.ambre : appelPill.filet
        Behavior on color { enabled: appelPill.animer; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on border.color { enabled: appelPill.animer; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
    }

    contentItem: Item {
        Row {
            id: rangee
            anchors.centerIn: parent
            spacing: 4

            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 13
                height: 13
                Image {
                    anchors.fill: parent
                    source: Appel.icone
                    sourceSize: Qt.size(26, 26)
                    visible: Appel.icone !== ""
                }
                Ico {
                    anchors.centerIn: parent
                    nom: "call"
                    taille: 12
                    color: appelPill.couleurTexte
                    visible: Appel.icone === ""
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Appel.dureeTexte
                textFormat: Text.PlainText
                font.family: appelPill.police
                font.pixelSize: 11
                font.weight: Font.Bold
                font.features: ({ "tnum": 1 })
                color: appelPill.couleurTexte
            }

            Row {
                visible: !Appel.muet
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1.5
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: 2
                        radius: Couleurs.rayon(1, width, height)
                        height: 4 + Appel.niveau * [6, 9, 5][index]
                        anchors.verticalCenter: parent.verticalCenter
                        color: appelPill.couleurTexte
                    }
                }
            }

            Ico {
                visible: Appel.muet
                anchors.verticalCenter: parent.verticalCenter
                nom: "mic_off"
                taille: 12
                color: appelPill.couleurTexte
            }

            Text {
                visible: Appel.muet && !appelPill.compacte
                anchors.verticalCenter: parent.verticalCenter
                text: Reglages.t("Muet", "Muted")
                textFormat: Text.PlainText
                font.family: appelPill.police
                font.pixelSize: 10
                font.weight: Font.Bold
                color: appelPill.couleurTexte
            }
        }
    }
}
