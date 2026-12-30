// Barre du thème Synthwave, la batterie : le compte-tours de l'écran verrouillé, dix barres qui montent.
import QtQuick

Row {
    id: jaugeSynth
    required property var widget
    spacing: 6
    PaletteSynthwave { id: c }
    readonly property bool normale: widget.encre === widget.barre.premierPlan
    Row {
        anchors.verticalCenter: parent.verticalCenter
        height: 14; spacing: 1
        Repeater {
            model: 10
            Rectangle {
                required property int index
                y: 14 - height; width: 2; height: 5 + index
                color: jaugeSynth.normale ? c.lire(index < 5 ? c.gauche : index < 8 ? c.phare : c.accent, c.vitre) : jaugeSynth.widget.encre
                opacity: jaugeSynth.widget.pourcent > index * 10 ? 1 : .2
            }
        }
    }
    Ico {
        visible: jaugeSynth.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: jaugeSynth.widget.enCharge ? "bolt" : "power"; color: jaugeSynth.widget.encre
    }
    Text {
        visible: jaugeSynth.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: jaugeSynth.widget.valeur(false); textFormat: Text.PlainText
        color: jaugeSynth.widget.barre.premierPlan; font.family: jaugeSynth.widget.barre.police; font.pixelSize: jaugeSynth.widget.barre.tailleTexte; font.weight: jaugeSynth.widget.barre.graisse
    }
}
