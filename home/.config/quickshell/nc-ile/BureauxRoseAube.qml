// Barre du thème Rose aube, les bureaux : un rosier par bureau, en fleur s'il a des fenêtres, en bouton sinon. Le soleil se
// lève derrière l'arche du bureau affiché ; elle glisse d'une place à l'autre et les rosiers s'écartent.
import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import Quickshell
import Quickshell.Hyprland
import "FleursRoseAube.js" as Fleurs
import "WidgetBarreFenetres.js" as Fenetres

Item {
    id: rail
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property var courant: liste[affiche] ?? null
    readonly property var fenetre: courant && bureaux.options.show_icons !== false
        ? (courant.focused ? Hyprland.activeToplevel : courant.toplevels.values.find(t => t.activated)) ?? null : null
    readonly property int pas: 19
    readonly property int large: 44
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    implicitWidth: liste.length * pas + (affiche >= 0 ? large - pas : 0); implicitHeight: 24

    PaletteRoseAube { id: c }
    readonly property string fleur: Fleurs.touffe(20, 22, [["f", 10, 20, 9.5, -156, "sombre"], ["f", 10, 20, 9.5, -24, "feuille"], ["r", 10, 9.5, 7.6, 10, "rose"]], c.teintes)
    readonly property string bouton: Fleurs.touffe(20, 22, [["f", 10, 20, 10, -148, "sombre"], ["f", 10, 20, 10, -32, "feuille"], ["f", 10, 20, 11, -90, "feuille"], ["r", 10, 8.5, 3.2, 0, "rosePale"]], c.teintes)
    readonly property string alarme: Fleurs.touffe(20, 22, [["f", 10, 20, 9.5, -156, "sombre"], ["f", 10, 20, 9.5, -24, "feuille"], ["r", 10, 9.5, 8.4, 10, "rose"]], Object.assign({}, c.teintes, { rose: c.danger }))

    component Glisse: NumberAnimation { duration: rail.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic }

    Repeater {
        model: rail.liste
        Item {
            id: plant
            required property var modelData
            required property int index
            readonly property bool ouvert: index === rail.affiche
            x: index * rail.pas + (rail.affiche >= 0 && index > rail.affiche ? rail.large - rail.pas : 0)
            width: ouvert ? rail.large : rail.pas; height: rail.height
            Behavior on x { enabled: rail.bureaux.mouv.actif; Glisse {} }
            Rectangle {
                visible: !plant.ouvert && (plant.modelData.urgent || zone.containsMouse && rail.bureaux.options.change_color_on_hover !== false)
                width: rail.pas; height: parent.height; radius: 6
                color: Qt.alpha(plant.modelData.urgent ? c.danger : c.accent, .18)
                border.width: plant.modelData.urgent ? 1 : 0; border.color: c.danger
            }
            Image {
                x: (rail.pas - width) / 2; y: 1; width: 20; height: 22
                visible: opacity > 0
                opacity: plant.ouvert || nom.visible ? 0 : 1; scale: .4 + .6 * opacity; transformOrigin: Item.Bottom
                Behavior on opacity { enabled: rail.bureaux.mouv.actif; Glisse {} }
                sourceSize: Qt.size(Math.round(40 * rail.finesse), Math.round(44 * rail.finesse))
                source: plant.modelData.urgent ? rail.alarme : rail.bureaux.occupe(plant.modelData) ? rail.fleur : rail.bouton
            }
            Text {                         // les numéros de tous les bureaux, si tu les as demandés
                id: nom
                visible: !plant.ouvert && rail.bureaux.montreNom(plant.modelData)
                width: rail.pas; height: parent.height
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: rail.bureaux.nom(plant.modelData); textFormat: Text.PlainText
                font.family: rail.barre.police; font.pixelSize: rail.barre.tailleTexte; font.weight: Font.DemiBold
                color: plant.modelData.urgent ? c.danger : rail.bureaux.occupe(plant.modelData) ? c.encre : c.sec
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: rail.bureaux; bureau: plant.modelData }
        }
    }
    Shape {
        visible: rail.affiche >= 0
        x: Math.max(0, rail.affiche) * rail.pas; width: rail.large; height: rail.height
        Behavior on x { enabled: rail.bureaux.mouv.actif; Glisse {} }
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: c.accent; strokeWidth: 1.2
            fillGradient: LinearGradient {
                y1: 0; y2: 24
                GradientStop { position: 0; color: c.melange(c.soleil, .45, c.papier) }
                GradientStop { position: 1; color: c.melange(c.soleilVif, .4, c.soleil) }
            }
            PathSvg { path: "M3 23.4V9Q3 .6 22 .6Q41 .6 41 9V23.4Z" }
        }
        Row {
            anchors.centerIn: parent; anchors.verticalCenterOffset: 1
            spacing: 3
            Image {
                visible: status === Image.Ready
                anchors.verticalCenter: parent.verticalCenter
                width: 16; height: 16; sourceSize: Qt.size(32, 32); fillMode: Image.PreserveAspectFit
                source: rail.fenetre ? Fenetres.icone(Fenetres.classe(rail.fenetre), Fenetres.application(Fenetres.classe(rail.fenetre))) : ""
            }
            Text {
                visible: !!rail.courant && rail.bureaux.montreNom(rail.courant)
                anchors.verticalCenter: parent.verticalCenter
                text: rail.courant ? rail.bureaux.nom(rail.courant) : ""; textFormat: Text.PlainText
                font.family: rail.barre.police; font.pixelSize: rail.barre.tailleTexte; font.weight: Font.DemiBold
                color: c.encre
            }
        }
    }
}
