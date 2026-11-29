import QtQuick

CapsuleIle {
    id: ile
    readonly property real largeurRepos: Math.min(largeurMax, 160)
    readonly property int hauteurRepos: 28
    readonly property int marge: largeurMax < 220 ? 8 : 12
    readonly property color papier: PetalePanneaux.papier
    readonly property color accent: PetalePanneaux.accent
    implicitWidth: Math.min(largeurMax, 330)
    implicitHeight: entete.height + contenu.implicitHeight + 2 * marge
    objectName: "nc-brut-carte"

    Rectangle {
        anchors.fill: parent
        color: ile.papier
        border.color: PetalePanneaux.filet
        border.width: 1
    }
    Rectangle {
        id: entete
        width: parent.width; height: 30
        color: PetalePanneaux.fondDoux
        border.width: 1
        border.color: PetalePanneaux.filet
        Rectangle {
            id: repere
            x: ile.marge
            anchors.verticalCenter: parent.verticalCenter
            width: 8; height: 8
            color: ile.accent
        }
        Texte {
            anchors.left: repere.right; anchors.leftMargin: 8
            anchors.right: replier.left; anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: ile.page === "musique" ? Reglages.t("Musique", "Music") : "Notifications"
            font.family: PetalePanneaux.corps
            font.capitalization: Font.MixedCase
            color: PetalePanneaux.encre
        }
        ControleAction {
            id: replier
            objectName: "nc-brut-replier"
            anchors.right: parent.right; anchors.rightMargin: 1
            width: 28; height: parent.height
            padding: 0
            text: ile.libelleHorloge
            onClicked: ile.replier()
            background: Rectangle { color: replier.contientPointeur ? ile.papier : "transparent" }
            contentItem: Item {
                Ico { anchors.centerIn: parent; nom: "close"; taille: 16; color: PetalePanneaux.encre }
            }
        }
    }
    ContenuIleContextuel {
        id: contenu
        x: ile.marge; y: entete.height + ile.marge
        width: Math.max(0, parent.width - 2 * ile.marge)
        variante: ile.variante
        page: ile.page
        brut: true
    }
}
