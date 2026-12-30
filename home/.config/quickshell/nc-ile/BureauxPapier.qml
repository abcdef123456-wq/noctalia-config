// Barre du thème Papier, les bureaux : un feuillet d'éphéméride chacun, le numéro à la place du jour. Celui qu'on regarde est le
// feuillet du dessus, plus grand, relié de rouge ; vide, il n'a pas de reliure ; urgent, il est rouge en entier.
import QtQuick

Item {
    id: bloc
    required property var bureaux
    PalettePapier { id: c }
    readonly property var liste: bureaux.bureaux
    readonly property int largeur: Math.max(23, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 10))
    readonly property int pas: largeur + 6
    implicitWidth: liste.length * pas; implicitHeight: 28
    FontMetrics { id: mesure; font.family: c.police; font.weight: Font.DemiBold; font.pixelSize: 13 }

    component Feuillet: Rectangle {
        id: feuillet
        property color reliure
        property bool relie: true
        property alias mot: numero.text
        property alias encre: numero.color
        property alias taille: numero.font.pixelSize
        anchors.horizontalCenter: parent.horizontalCenter
        width: bloc.largeur; height: 23; border.width: 1
        Rectangle {
            visible: feuillet.relie
            width: parent.width; height: 6; color: feuillet.reliure
            Repeater {
                model: 2
                Rectangle { required property int index; x: Math.round(feuillet.width * (.3 + .4 * index)) - 1; y: 2; width: 2; height: 2; radius: 1; color: feuillet.color }
            }
        }
        Text {
            id: numero
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: feuillet.relie ? 2.5 : 0
            textFormat: Text.PlainText; font.family: mesure.font.family; font.weight: Font.DemiBold; font.pixelSize: 13
        }
    }
    Repeater {
        model: bloc.liste
        Item {
            id: jour
            required property var modelData
            required property int index
            readonly property bool actif: bloc.bureaux.actif(modelData)
            readonly property bool occupe: bloc.bureaux.occupe(modelData)
            readonly property bool urgent: !!modelData.urgent
            readonly property bool survole: zone.containsMouse && bloc.bureaux.options.change_color_on_hover !== false
            readonly property string nom: bloc.bureaux.montreNom(modelData) ? bloc.bureaux.nom(modelData) : ""
            x: index * bloc.pas; z: actif ? 1 : 0; width: bloc.pas; height: 28
            Feuillet {
                y: 2.5
                relie: jour.occupe || jour.urgent
                color: jour.urgent ? c.urgent : jour.occupe ? c.feuille : "transparent"
                reliure: jour.urgent ? Qt.darker(c.urgent, 1.5) : jour.survole ? c.rouge : c.reliure
                border.color: jour.urgent ? c.urgent : jour.survole ? c.rouge : jour.occupe ? c.trait : PetalePanneaux.filet
                mot: jour.nom; encre: jour.urgent ? c.surUrgent : jour.occupe ? PetalePanneaux.encre : PetalePanneaux.secondaire
            }
            Feuillet {                     // le feuillet du dessus : il se pose d'en haut
                y: jour.actif ? 1 : -5; width: bloc.largeur + 3; height: 26
                opacity: jour.actif ? 1 : 0; visible: opacity > 0
                color: c.feuille; reliure: c.rouge; border.color: c.rouge
                mot: jour.nom; encre: c.rouge; taille: 15
                Behavior on y { enabled: bloc.bureaux.mouv.actif; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: bloc.bureaux.mouv.actif; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            }
            BureauZone { id: zone; width: bloc.pas; height: 28; bureaux: bloc.bureaux; bureau: jour.modelData }
        }
    }
}
