// Le bouton ⚙ des panneaux : ouvre la fenêtre des réglages (nc-reglages fenetre) directement sur la section `section`
// (son nom français ou anglais, comme « nc-reglages fenetre Terminal »). En argv, jamais une ligne de shell.
import QtQuick
import Quickshell

Rectangle {
    id: bouton
    property string section: ""
    property string aide: Reglages.t("Réglages", "Settings")
    property real taille: 30
    property bool petale: false
    signal ouvert()
    width: taille; height: taille; radius: PetalePanneaux.angulaire ? Math.min(2, taille / 2) : taille / 2
    color: petale ? (zone.containsMouse || activeFocus ? PetalePanneaux.rose : PetalePanneaux.fondDoux)
                  : (zone.containsMouse ? Qt.alpha(Couleurs.accent, 0.25) : Qt.alpha(Couleurs.carte, 0.6))
    border.width: 1
    border.color: petale ? PetalePanneaux.filet : Qt.alpha(Couleurs.texte, 0.1)
    Behavior on color { enabled: !Reglages.sobre; ColorAnimation { duration: 120 } }
    Accessible.role: Accessible.Button
    Accessible.name: bouton.aide
    function ouvrir() {
        var cmd = [Quickshell.env("HOME") + "/.local/bin/nc-reglages", "fenetre"]
        if (section !== "") cmd.push(section)
        Quickshell.execDetached(cmd)
        ouvert()
    }
    Ico {
        anchors.centerIn: parent; nom: "settings"; taille: Math.round(bouton.taille * 0.53)
        color: bouton.petale ? (zone.containsMouse || bouton.activeFocus ? PetalePanneaux.accent : PetalePanneaux.secondaire)
                             : (zone.containsMouse ? Couleurs.accent : Couleurs.texteSec)
    }
    MouseArea { id: zone; objectName: "bouton-reglages-zone"; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.ouvrir() }
}
