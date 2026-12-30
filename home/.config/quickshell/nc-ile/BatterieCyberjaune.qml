// Barre du thème Cyberjaune, la batterie : jauge aux coins coupés, et sa valeur écrite comme celles du système.
import QtQuick

Row {
    id: jauge
    required property var widget
    spacing: 5
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 26; height: 14
        PlaqueCyberjaune { x: .75; y: .75; width: 22.5; height: 12.5; hd: 4; bg: 4; fond: "transparent"; trait: jauge.widget.encre; epaisseur: 1.5 }
        Item {
            x: 3; y: 3; width: 18 * jauge.widget.pourcent / 100; height: 8
            clip: true
            Rectangle { width: 18; height: 8; color: jauge.widget.encre }
        }
        Rectangle { x: 24; y: 4; width: 2; height: 6; color: jauge.widget.encre }
    }
    Ico {
        visible: jauge.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: jauge.widget.enCharge ? "bolt" : "power"; color: jauge.widget.encre
    }
    Text {
        visible: jauge.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: jauge.widget.valeur(false); textFormat: Text.PlainText
        color: jauge.widget.barre.premierPlan; font.family: "NC Rajdhani"; font.weight: Font.Bold; font.pixelSize: jauge.widget.barre.tailleTexte
    }
}
