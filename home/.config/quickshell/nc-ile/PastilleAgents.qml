import QtQuick
import "ThemeAgents.js" as ThemeAgents

ControleAction {
    id: pastille
    objectName: "nc-agents-pastille"

    property string variante: ""
    property bool compacte: false
    property bool satellite: false
    property int hauteur: 22
    property bool actif: false
    signal activer(Item source)

    readonly property var principale: Agents.principaleActive ?? null
    readonly property bool aActivite: !!(Agents.aActivite ?? false) && principale !== null
    readonly property bool attente: !!principale && principale.statut === "waiting"
    readonly property int nbAutres: Number(Agents.nbAutres ?? 0)

    readonly property bool etendue: PetalePanneaux.actif
    readonly property bool animer: !Reglages.sobre && !Notifs.enPause
    readonly property color papier: etendue ? PetalePanneaux.papier : Couleurs.fond
    readonly property color fondDoux: etendue ? PetalePanneaux.fondDoux : Couleurs.carte
    readonly property color filet: etendue ? PetalePanneaux.filet : Couleurs.bordureSubtile
    readonly property color encre: etendue ? PetalePanneaux.encre : Couleurs.texte
    readonly property color accent: etendue ? PetalePanneaux.accent : Couleurs.accent
    readonly property color ambre: etendue ? PetalePanneaux.ambre : Couleurs.orange
    readonly property string police: etendue ? PetalePanneaux.corps : Couleurs.police

    readonly property color fondPastille: ThemeAgents.melanger(attente ? ambre : accent, attente ? 0.15 : 0.13, fondDoux)
    readonly property color couleurCompteur: ThemeAgents.lisible(attente ? ambre : accent, fondPastille, encre)
    readonly property real rayon: ThemeAgents.rayonPastille(Couleurs.themeActif, PetalePanneaux.angulaire, variante)
    readonly property real rayonEffectif: rayon >= 11 ? height / 2 : rayon
    readonly property string libelleEtat: attente ? Reglages.t("En attente", "Waiting") : Reglages.t("En cours", "Working")

    readonly property int margeH: compacte ? 6 : (satellite ? 8 : 6)
    implicitWidth: Math.max(compacte ? 28 : 64, rangee.implicitWidth + 2 * margeH + (satellite ? 6 : 0))
    implicitHeight: Math.max(22, hauteur)
    width: implicitWidth
    height: implicitHeight
    padding: 0
    scale: pressed ? 0.96 : (contientPointeur ? 1.02 : 1.0)
    Behavior on scale { enabled: pastille.animer; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Behavior on width { enabled: pastille.animer && pastille.satellite; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Button
    Accessible.name: (principale ? principale.marque + " — " : "") + libelleEtat
        + (nbAutres > 0 ? " (+" + nbAutres + ")" : "")

    onClicked: activer(pastille)

    background: Item {
        Rectangle {
            visible: pastille.satellite
            anchors.fill: parent
            radius: pastille.rayonEffectif
            color: pastille.papier
            border.width: 1
            border.color: pastille.attente ? pastille.ambre : pastille.filet
            Behavior on color { enabled: pastille.animer; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on border.color { enabled: pastille.animer; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: pastille.satellite ? 3 : 0
            radius: Math.max(1, pastille.rayonEffectif - (pastille.satellite ? 3 : 0))
            color: pastille.contientPointeur ? Qt.lighter(pastille.fondPastille, 1.08) : pastille.fondPastille
            border.width: pastille.attente || pastille.actif ? 1 : 0
            border.color: pastille.attente ? pastille.ambre : pastille.filet
            Behavior on color { enabled: pastille.animer; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on border.color { enabled: pastille.animer; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }
    }

    contentItem: Item {
        Row {
            id: rangee
            anchors.centerIn: parent
            spacing: 4

            LogoAgent {
                anchors.verticalCenter: parent.verticalCenter
                taille: 12
                agent: pastille.principale ? pastille.principale.agent : "claude"
                couleur: pastille.encre
                fondDecoupe: pastille.fondPastille
            }
            Rectangle {
                visible: pastille.compacte && !pastille.attente
                anchors.verticalCenter: parent.verticalCenter
                width: 5
                height: 5
                radius: 2.5
                color: pastille.encre
            }
            Text {
                visible: pastille.compacte && pastille.attente
                anchors.verticalCenter: parent.verticalCenter
                text: "?"
                textFormat: Text.PlainText
                font.family: pastille.police
                font.pixelSize: 11
                font.weight: Font.Bold
                color: pastille.couleurCompteur
            }
            Text {
                visible: !pastille.compacte
                anchors.verticalCenter: parent.verticalCenter
                text: pastille.libelleEtat
                textFormat: Text.PlainText
                font.family: pastille.police
                font.pixelSize: 11
                font.weight: Font.Bold
                color: pastille.encre
            }
            Text {
                visible: pastille.nbAutres > 0
                anchors.verticalCenter: parent.verticalCenter
                text: "+" + pastille.nbAutres
                textFormat: Text.PlainText
                font.family: pastille.police
                font.pixelSize: 11
                font.weight: Font.Bold
                color: pastille.couleurCompteur
            }
        }
    }
}
