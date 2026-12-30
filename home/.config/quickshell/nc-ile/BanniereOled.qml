// Notification du thème Noir pur : une lumière passe sous la pilule, puis une plaque de vrai noir en descend. Seul le haut
// de la plaque est éclairé. Dessin seulement : contenu, clics, survol et durée viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import "ThemeAgents.js" as Teintes

Item {
    id: f
    required property var banniere

    // ── Ce que lit Ile.qml ; pas d'ombre : on ne la verrait pas autour du noir ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: ecart + hauteur
    readonly property int ecart: 2                           // l'interstice où passe la lumière
    readonly property int hauteur: rangees.visible ? rangees.y + rangees.height + 14 : 74

    readonly property color noir: "#000000"                  // toujours éteint : seule la lumière change de couleur
    readonly property color encre: Teintes.lisible(PetalePanneaux.encre, noir, "#ffffff")
    readonly property color sec: Teintes.lisible(PetalePanneaux.secondaire, noir, encre)
    readonly property color accent: Teintes.lisible(PetalePanneaux.accent, noir, encre)
    readonly property color lumiere: accent.hslSaturation < .12 ? "#ffffff" : Qt.tint(accent, "#7affffff")
    readonly property bool enDeux: corps.lineCount > 1       // le message prend deux lignes : l'appli passe à côté de l'heure

    // ── Mouvement : 340 ms pour arriver, 190 pour rentrer. La lumière arrive la première et part la dernière ──
    function bout(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(v) { return 1 - Math.pow(1 - v, 3) }
    readonly property real t: Math.min(1, banniere.entree * 430 / 340)
    readonly property real depart: Math.min(1, banniere.sortie * 360 / 190)
    readonly property real eclaire: doux(bout(t, 0, .6)) * (1 - bout(depart, .5, 1))
    readonly property real baisse: doux(bout(t, .12, .85)) * (1 - depart * depart)
    readonly property real ecrit: bout(t, .4, .8) * (1 - bout(depart, 0, .35))
    readonly property real debut: banniere.largeurPilule / width

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 12
        color: f.sec; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }

    // ── La plaque, qui descend de la lumière ──
    Item {
        y: f.ecart; width: f.width
        opacity: Math.min(1, f.baisse * 20)
        transform: Scale { origin.x: f.width / 2; xScale: f.debut + (1 - f.debut) * f.baisse; yScale: f.baisse }
        Rectangle { width: f.width; height: f.hauteur; radius: 5; color: f.noir }
    }
    Shape {                                                  // un demi-disque éclairé, étiré par sa mise à l'échelle
        x: f.width / 2 - 100; y: f.ecart; width: 200; height: 100
        opacity: f.eclaire * Math.min(1, f.baisse * 3)
        transform: Scale { origin.x: 100; xScale: .9 + .95 * f.baisse; yScale: .68 * f.baisse }
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: 100; centerY: 0; centerRadius: 100; focalX: 100; focalY: 0
                GradientStop { position: 0; color: Qt.alpha(f.lumiere, .40) }
                GradientStop { position: .25; color: Qt.alpha(f.lumiere, .21) }
                GradientStop { position: .6; color: Qt.alpha(f.lumiere, .055) }
                GradientStop { position: 1; color: Qt.alpha(f.lumiere, 0) }
            }
            PathSvg { path: "M0 0H200A100 100 0 0 1 0 0Z" }
        }
    }
    Rectangle {                                              // la lumière, dans l'interstice
        width: f.width; height: f.ecart
        opacity: f.eclaire
        transform: Scale { origin.x: f.width / 2; xScale: f.debut + (1 - f.debut) * f.eclaire }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.alpha(f.lumiere, 0) }
            GradientStop { position: .2; color: Qt.alpha(f.lumiere, .5) }
            GradientStop { position: .5; color: f.lumiere }
            GradientStop { position: .8; color: Qt.alpha(f.lumiere, .5) }
            GradientStop { position: 1; color: Qt.alpha(f.lumiere, 0) }
        }
    }

    // ── L'icône, les textes et les boutons, à leur place dès le départ ──
    Item {
        y: f.ecart; width: f.width; height: f.hauteur
        opacity: f.ecrit; visible: opacity > 0
        ClippingRectangle {
            readonly property bool photo: f.banniere.icone !== "" && f.banniere.icone === f.banniere.vue?.image
            x: 31 - width / 2; y: 37 - width / 2; width: photo ? 36 : 28; height: width; radius: photo ? 4 : 0
            color: "transparent"
            Image { id: image; anchors.fill: parent; source: f.banniere.icone; sourceSize: Qt.size(108, 108); fillMode: Image.PreserveAspectCrop }
        }
        Ico { x: 17; y: 23; width: 28; height: 28; nom: "notifications"; taille: 27; color: f.encre; visible: image.status !== Image.Ready }
        Item {
            x: 60; width: f.width - x - 18
            Mot {
                id: appli
                x: f.enDeux ? quand.x - width : 0; y: quand.y; height: quand.height
                width: f.enDeux ? Math.min(Math.ceil(mesure.advanceWidth(text)), 100) : quand.x - 10
                horizontalAlignment: f.enDeux ? Text.AlignRight : Text.AlignLeft
                text: f.banniere.appli
            }
            Mot {
                id: quand
                anchors.right: parent.right; y: corps.visible ? 11 : 18; height: f.enDeux ? 17 : 15
                text: (f.enDeux && f.banniere.quand ? " · " : "") + f.banniere.quand
            }
            Mot {
                y: f.enDeux ? 11 : corps.visible ? 26 : 34; width: f.enDeux ? appli.x - 12 : parent.width; height: 17
                text: f.banniere.titre; font.pixelSize: 14; font.weight: Font.DemiBold; color: "#ffffff"
            }
            Mot {
                id: corps
                y: f.enDeux ? 29 : 44; width: parent.width
                visible: text !== ""
                text: f.banniere.texte; font.pixelSize: 13
                wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 15.5
            }
        }
        FontMetrics { id: mesure; font.family: PetalePanneaux.corps; font.pixelSize: 12; font.weight: Font.DemiBold }
        Flow {
            id: rangees
            objectName: "nc-banniere-boutons"
            readonly property bool serre: f.banniere.boutons.length > 5     // les six d'une capture tiennent sur une rangée
            readonly property int marges: serre ? 16 : 22
            readonly property real longueur: f.banniere.boutons.reduce((l, b) => l + Math.ceil(mesure.advanceWidth(b.text)) + marges + spacing, -spacing)
            x: longueur <= f.width - 74 ? 60 : 14            // sous le texte, ou sur toute la largeur s'ils sont nombreux
            y: 68; width: f.width - x - 14; spacing: serre ? 5 : 6
            visible: f.banniere.boutons.length > 0
            Repeater {
                model: f.banniere.boutons
                Rectangle {
                    id: bouton
                    required property var modelData
                    required property int index
                    // Un seul allumé, le premier, tant qu'ils sont peu nombreux (parmi six, rien ne dit lequel compte)
                    readonly property bool allume: index === 0 && f.banniere.boutons.length < 4
                    width: Math.min(rangees.width, Math.ceil(mesure.advanceWidth(modelData.text)) + rangees.marges); height: 28; radius: 5
                    color: allume ? f.encre : f.noir
                    border.width: allume ? 0 : 1; border.color: Qt.tint(f.noir, Qt.alpha(f.sec, .62))
                    Mot { anchors.fill: parent; anchors.leftMargin: rangees.marges / 2 - 1; anchors.rightMargin: anchors.leftMargin; horizontalAlignment: Text.AlignHCenter
                          text: bouton.modelData.text; font.weight: Font.DemiBold; color: bouton.allume ? f.noir : f.encre }
                    Rectangle { anchors.fill: parent; radius: 5; color: bouton.allume ? f.noir : f.encre; opacity: zone.pressed ? .3 : zone.containsMouse ? .16 : 0 }
                    MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: f.banniere.agir(bouton.modelData) }
                }
            }
        }
    }
}
