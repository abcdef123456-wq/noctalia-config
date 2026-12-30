// Barre du thème Noir pur, les bureaux : l'obturateur. Une lame de vrai noir, ouverte au bureau affiché, entre deux filets de
// lumière ; on y voit le fond d'écran. Seules les deux lames glissent (x) ; les numéros ne bougent pas.
import QtQuick
import "ThemeAgents.js" as Teintes

Item {
    id: obturateur
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int bout: 6
    readonly property real pas: Math.max(25, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b)) / 5) * 5 + 10))      // 40 pixels à 160 %
    readonly property color noir: Teintes.contraste(barre.premierPlan, "#000000") >= 4.5 ? "#000000" : barre.teinte("surface", Couleurs.fond)
    readonly property color encre: Teintes.lisible(PetalePanneaux.encre, noir, barre.premierPlan)
    readonly property color accent: Teintes.lisible(PetalePanneaux.accent, noir, encre)
    readonly property color lumiere: accent.hslSaturation < .12 ? encre : Qt.tint(accent, Qt.alpha(encre, .48))
    implicitWidth: liste.length * pas + 2 * bout; implicitHeight: 29
    FontMetrics { id: mesure; font.family: PetalePanneaux.corps; font.pixelSize: 14; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }) }

    component Filet: Rectangle {
        width: 1.25; height: 29
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(obturateur.lumiere, .25) }
            GradientStop { position: .28; color: obturateur.lumiere }
            GradientStop { position: .72; color: obturateur.lumiere }
            GradientStop { position: 1; color: Qt.alpha(obturateur.lumiere, .25) }
        }
    }

    Rectangle { width: obturateur.bout; height: 29; topLeftRadius: 5; bottomLeftRadius: 5; color: obturateur.noir }
    Rectangle { x: parent.width - width; width: obturateur.bout; height: 29; topRightRadius: 5; bottomRightRadius: 5; color: obturateur.noir }
    Item {                                   // 1 px sur chaque bout : aucun jour entre eux et les lames à 160 %
        x: obturateur.bout - 1; width: obturateur.liste.length * obturateur.pas + 2; height: 29
        clip: true
        Item {                               // l'ouverture, et une lame de chaque côté
            objectName: "nc-oled-ouverture"
            x: 1 + (obturateur.affiche < 0 ? -obturateur.pas - 1 : obturateur.affiche * obturateur.pas)
            Behavior on x { enabled: obturateur.bureaux.mouv.actif; NumberAnimation { duration: obturateur.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
            Rectangle { x: -width; width: obturateur.width; height: 29; color: obturateur.noir }
            Rectangle { x: obturateur.pas; width: obturateur.width; height: 29; color: obturateur.noir }
            Rectangle { width: obturateur.pas; height: 29; color: Qt.alpha(obturateur.noir, .66) }      // le numéro s'y lit sur tout fond d'écran
            Filet {}
            Filet { x: obturateur.pas - width }
        }
    }
    Repeater {
        model: obturateur.liste
        Item {
            id: cel
            required property var modelData
            required property int index
            readonly property bool actif: obturateur.bureaux.actif(modelData)
            readonly property bool nomme: obturateur.bureaux.montreNom(modelData)
            readonly property color encre: modelData.urgent ? Teintes.lisible(obturateur.barre.teinte("error", Couleurs.rouge), obturateur.noir, obturateur.encre)
                : actif || zone.containsMouse && obturateur.bureaux.options.change_color_on_hover !== false ? obturateur.encre
                : Teintes.lisible(Teintes.melanger(obturateur.encre, obturateur.bureaux.occupe(modelData) ? .78 : .52, obturateur.noir), obturateur.noir, obturateur.encre)
            x: obturateur.bout + index * obturateur.pas; width: obturateur.pas; height: 29
            Text {
                anchors.centerIn: parent
                visible: cel.nomme
                text: obturateur.bureaux.nom(cel.modelData); textFormat: Text.PlainText
                font: mesure.font; color: cel.encre
            }
            Rectangle {                      // sans numéro, un point ; urgent, un trait sous le numéro
                visible: !cel.nomme || cel.modelData.urgent
                anchors.horizontalCenter: parent.horizontalCenter
                y: cel.nomme ? 23 : 13; width: cel.nomme ? 10 : 3; height: cel.nomme ? 1.875 : 3
                color: cel.encre
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: obturateur.bureaux; bureau: cel.modelData }
        }
    }
}
