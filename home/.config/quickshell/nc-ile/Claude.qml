// Page « Claude Code » de l'île (activité multi-agents unifiée avec VueAgents.qml, sans limite à 4 sessions).
import QtQuick

Item {
    id: p
    function defiler(dy) { return vue.defiler(dy) }

    VueAgents {
        id: vue
        anchors.fill: parent
        dansPanneau: false
        largeurContenu: p.width
        onOuvrirTerminalDemande: Etat.fermer()
        onHauteurIdealeChanged: Etat.annoncerHauteur("claude", Math.max(180, hauteurIdeale))
        Component.onCompleted: Etat.annoncerHauteur("claude", Math.max(180, hauteurIdeale))
    }
}
