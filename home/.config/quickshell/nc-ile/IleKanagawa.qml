import QtQuick

CapsuleIle {
    id: ile
    required property int hauteurRepos
    readonly property real largeurRepos: pilule.item?.largeurRepos ?? Math.min(largeurMax, 160)
    readonly property bool ecume: variante === "ecume"
    readonly property int marge: largeurMax < 220 ? 8 : 12
    badgeAgentsIntegre: pilule.item?.badgeAgentsIntegre ?? false
    ancreAgents: pilule.item?.ancreAgents ?? null
    implicitWidth: Math.min(largeurMax, 352)
    implicitHeight: fond.y + entete.height + contenu.implicitHeight + 2 * marge
    objectName: "nc-kanagawa-carte"

    Loader {
        id: pilule
        active: ile.ecume
        anchors.horizontalCenter: parent.horizontalCenter
        sourceComponent: PiluleKanagawa {
            variante: ile.variante
            page: ile.page
            integrerAgents: ile.integrerAgents
            largeurMax: Math.min(ile.largeurMax, ile.implicitWidth)
            hauteurRepos: ile.hauteurRepos
            onBasculerPage: nom => ile.basculerPage(nom)
            onReplier: ile.replier()
            onBasculerAgents: source => ile.basculerAgents(source)
            onOuvrirAppel: ile.ouvrirAppel()
        }
    }
    CadreKanagawa {
        id: fond
        y: ile.ecume ? ile.hauteurRepos + 6 : 0
        width: parent.width; height: Math.max(0, parent.height - y)
        variante: ile.variante
    }
    Item {
        id: entete
        y: fond.y
        width: parent.width; height: 35
        Texte {
            anchors.left: parent.left; anchors.leftMargin: ile.marge + (ile.ecume ? replier.width : 0)
            anchors.right: replier.left; anchors.rightMargin: ile.ecume ? ile.marge - 5 : 4
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: ile.ecume ? Text.AlignHCenter : Text.AlignLeft
            elide: Text.ElideRight
            text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : "Notifications"
            font.family: PetalePanneaux.titre
            font.pixelSize: 17
            color: PetalePanneaux.encre
        }
        ControleAction {
            id: replier
            objectName: "nc-kanagawa-replier"
            anchors.right: parent.right; anchors.rightMargin: 5
            anchors.verticalCenter: parent.verticalCenter
            width: 27; height: 27
            padding: 0
            text: ile.libelleHorloge
            onClicked: ile.replier()
            background: Rectangle { radius: 4; color: replier.contientPointeur ? PetalePanneaux.rose : "transparent" }
            contentItem: Item {
                Ico { anchors.centerIn: parent; nom: "keyboard_arrow_up"; taille: 16; color: PetalePanneaux.encre }
            }
        }
        Rectangle {
            x: ile.marge; anchors.bottom: parent.bottom
            width: Math.max(0, parent.width - 2 * x); height: 1
            color: PetalePanneaux.filet
        }
    }
    ContenuIleContextuel {
        id: contenu
        x: ile.marge; y: entete.y + entete.height + ile.marge
        width: Math.max(0, parent.width - 2 * ile.marge)
        variante: ile.variante
        page: ile.page
        kanagawa: true
    }
}
