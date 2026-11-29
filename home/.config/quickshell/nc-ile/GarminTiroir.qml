// Tiroir « Personnaliser » de Garmin.qml : cocher, décocher, monter, descendre. Les ids viennent du catalogue du moteur.
import QtQuick

Column {
    id: t
    spacing: 6
    Repeater {
        model: GarminEtat.catalogue
        delegate: Rectangle {
            id: l
            required property var modelData
            required property int index
            width: t.width; height: 40; radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(20, width, height)
            color: PetalePanneaux.actif ? PetalePanneaux.fondDoux : Qt.alpha(Couleurs.carte, 0.6)
            Row {
                anchors.verticalCenter: parent.verticalCenter
                x: 14; spacing: 10
                Rectangle {
                    objectName: "nc-garmin-coche-" + l.modelData.id
                    width: 22; height: 22; radius: PetalePanneaux.angulaire ? 2 : 11
                    color: !l.modelData.actif ? "transparent" : PetalePanneaux.actif ? PetalePanneaux.accent : Couleurs.accent
                    border.width: 1.5
                    border.color: PetalePanneaux.actif ? (l.modelData.actif ? PetalePanneaux.accent : PetalePanneaux.filet)
                                : l.modelData.actif ? Couleurs.accent : Couleurs.gris4
                    Texte {
                        anchors.centerIn: parent; visible: l.modelData.actif; text: "✓"; font.pixelSize: 13
                        color: PetalePanneaux.actif ? PetalePanneaux.papier : Couleurs.surAccent
                    }
                    MouseArea { anchors.fill: parent; onClicked: GarminEtat.widget("basculer", l.modelData.id) }
                }
                Texte {
                    anchors.verticalCenter: parent.verticalCenter; text: l.modelData.nom
                    color: PetalePanneaux.actif ? PetalePanneaux.encre : Couleurs.texte
                    font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police
                }
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right; anchors.rightMargin: 10; spacing: 6
                visible: l.modelData.actif
                Repeater {
                    model: [{ s: "↑", a: "monter" }, { s: "↓", a: "descendre" }]
                    delegate: Rectangle {
                        required property var modelData
                        width: 28; height: 28; radius: PetalePanneaux.angulaire ? 2 : 14
                        color: PetalePanneaux.actif ? PetalePanneaux.rose : Couleurs.carteSurvol
                        Texte {
                            anchors.centerIn: parent; text: parent.modelData.s
                            color: PetalePanneaux.actif ? PetalePanneaux.accent : Couleurs.texte
                        }
                        MouseArea { anchors.fill: parent; onClicked: GarminEtat.widget(parent.modelData.a, l.modelData.id) }
                    }
                }
            }
        }
    }
}
