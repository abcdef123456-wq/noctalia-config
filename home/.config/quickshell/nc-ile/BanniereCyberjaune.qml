// Notification du thème Cyberjaune, « Plaque codée » : une plaque descend de la pilule sur deux tiges, en trois crans, puis
// deux équerres claquent sur ses coins. L'appli est écrite comme un code, avec son nombre de notifications non lues.
// Dessin seulement : contenu, clics et durée viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes

Item {
    id: p
    objectName: "nc-cyberjaune-banniere"
    required property var banniere

    // ── Ce que lit Ile.qml ; les équerres dépassent de la plaque ──
    readonly property int largeurVoulue: 480
    readonly property int hauteurVoulue: tiges + hauteur
    readonly property int tiges: 17
    readonly property int hauteur: Math.max(122, Math.ceil(contenu.height) + 34)

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property string titre: Qt.fontFamilies().includes("NC Rajdhani") ? "NC Rajdhani" : PetalePanneaux.titre
    readonly property string mono: Qt.fontFamilies().includes("NC Tech Mono") ? "NC Tech Mono" : PetalePanneaux.mono

    // Non lues de cette appli, comptées à l'arrivée : un clic la marque lue, le nombre ne change pas pendant qu'elle s'en va
    property int nombre: 0
    function compter() {
        const vue = banniere.vue
        nombre = vue ? Notifs.liste.filter(x => !Notifs.lus[x.id] && Notifs.nomAppli(x) === banniere.appli).length : 0
    }
    Component.onCompleted: compter()
    Connections { target: p.banniere; function onVueChanged() { p.compter() } }

    // ── Mouvement (ms) : trois crans nets de 0 à 330, puis les équerres ; au départ, deux crans, puis les tiges ──
    readonly property real arrivee: banniere.entree * 430
    readonly property real depart: banniere.sortie * 360
    function part(t, debut, fin) { return Math.max(0, Math.min(1, (t - debut) / (fin - debut))) }
    function crans(t, temps, valeurs) {
        let v = valeurs[0]
        for (let i = 1; i < temps.length; i++) {
            const x = part(t, temps[i - 1], temps[i])
            v += (valeurs[i] - valeurs[i - 1]) * x * x * x * (x * (6 * x - 15) + 10)
        }
        return v
    }

    component Mono: Text {
        textFormat: Text.PlainText
        font.family: p.mono; font.pixelSize: 16; font.capitalization: Font.AllUppercase
        color: p.sec; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }

    // ── Les deux tiges, de la pilule à la plaque ──
    Repeater {
        model: [-1, 1]
        Rectangle {
            required property int modelData
            x: 240 + modelData * Math.max(7, Math.min(40, p.banniere.largeurPilule / 2 - 16)) - 4.5; y: -1
            width: 9; height: (p.tiges + 3) * p.part(p.arrivee, 0, 60)
            opacity: 1 - p.part(p.depart, 260, 310)
            color: p.papier
            Rectangle { x: 3; width: 3; height: parent.height; color: p.sec }
        }
    }

    Item {
        y: p.tiges + p.crans(p.arrivee, [0, 99, 205, 330], [-46, -30, -14, 0]) + p.crans(p.depart, [40, 160, 280], [0, -20, -46])
        width: 480; height: p.hauteur
        opacity: p.part(p.arrivee, 0, 99) * (1 - p.part(p.depart, 160, 280))
        transform: Rotation {
            origin.x: 240; origin.y: p.hauteur / 2
            axis { x: 1; y: 0; z: 0 }
            angle: p.crans(p.arrivee, [0, 99, 205, 330], [-64, -42, -20, 0]) + p.crans(p.depart, [40, 160, 280], [0, -32, -70])
        }

        PlaqueCyberjaune { anchors.fill: parent; hd: 22; bg: 22 }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: p.accent; strokeWidth: -1
                PathSvg { path: `M0 0H102V${p.hauteur}H22L0 ${p.hauteur - 22}Z` }
            }
            ShapePath {
                fillColor: p.accent; strokeWidth: -1
                PathSvg {                    // hachures à 45°, coupées au bord de la plaque
                    path: {
                        const h = p.hauteur, dans = y => Math.max(0, Math.min(h, y))
                        let d = ""
                        for (let y = 2.1; y < h; y += 28.28)
                            d += `M111 ${dans(y)}V${dans(y + 14.14)}L102 ${dans(y + 23.14)}V${dans(y + 9)}Z`
                        return d
                    }
                }
            }
        }
        Image {
            id: icone
            anchors.horizontalCenter: parent.left; anchors.horizontalCenterOffset: 51
            anchors.verticalCenter: parent.verticalCenter
            width: 60; height: 60
            source: p.banniere.icone
            sourceSize: Qt.size(120, 120)
            fillMode: Image.PreserveAspectCrop
        }
        Ico {
            anchors.centerIn: icone; visible: icone.status !== Image.Ready
            nom: "notifications"; taille: 56; color: PetalePanneaux.surAccent
            style: Text.Outline; styleColor: color      // en si grand, les formes de la police laissent voir leur jointure
        }

        Column {
            id: contenu
            x: 126; width: 330
            y: (p.hauteur - height) / 2 - 4
            Item {
                width: parent.width; height: 24
                Mono {
                    id: appli
                    height: 24; text: p.banniere.appli
                    width: Math.min(implicitWidth, quand.x - 16 - (cadre.visible ? cadre.width + 10 : 0))
                }
                Rectangle {
                    id: cadre
                    visible: p.nombre > 1
                    x: appli.width + 10; width: chiffre.implicitWidth + 16; height: 24
                    color: "transparent"; border.width: 2; border.color: p.encre
                    Mono { id: chiffre; objectName: "nc-cyberjaune-nombre"; anchors.centerIn: parent; text: p.nombre; color: p.encre }
                }
                Mono { id: quand; anchors.right: parent.right; height: 24; text: p.banniere.quand }
            }
            Text {
                topPadding: 5; width: parent.width; height: 36
                textFormat: Text.PlainText; text: p.banniere.titre; elide: Text.ElideRight; maximumLineCount: 1
                font.family: p.titre; font.weight: Font.Bold; font.pixelSize: 27; font.capitalization: Font.AllUppercase
                color: p.encre; verticalAlignment: Text.AlignVCenter
            }
            // Le message garde ses majuscules et ses minuscules : il peut porter un code, un lien ou un nom de fichier
            Mono {
                visible: text !== ""
                topPadding: 6; width: parent.width
                text: p.banniere.texte
                font.capitalization: Font.MixedCase
                wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 21
            }
            Flow {
                visible: p.banniere.boutons.length > 0
                topPadding: 10; width: parent.width; spacing: 8
                Repeater {
                    model: p.banniere.boutons
                    Rectangle {
                        id: bouton
                        required property var modelData
                        width: Math.min(contenu.width, nom.implicitWidth + 22); height: 30
                        color: appui.pressed || survol.hovered ? p.accent : p.encre
                        Mono {
                            id: nom
                            anchors.fill: parent; horizontalAlignment: Text.AlignHCenter
                            text: bouton.modelData.text
                            color: appui.pressed || survol.hovered ? PetalePanneaux.surAccent : p.papier
                        }
                        HoverHandler { id: survol }          // pas hoverEnabled : la bannière doit continuer à voir la souris
                        MouseArea { id: appui; anchors.fill: parent; onClicked: p.banniere.agir(bouton.modelData) }
                    }
                }
            }
        }

        // ── Les deux équerres, en haut à droite et en bas à gauche ──
        Shape {
            id: equerres
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: p.part(p.arrivee, 320, 350) * (1 - p.part(p.depart, 0, 60))
            scale: 1.12 - .12 * Math.pow(p.part(p.arrivee, 320, 420), 2)
            readonly property string trace: `M430 -9H467L489 13V46M50 ${p.hauteur + 9}H13L-9 ${p.hauteur - 13}V${p.hauteur - 46}`
            ShapePath {
                fillColor: "transparent"; strokeColor: p.papier; strokeWidth: 11; joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
                PathSvg { path: equerres.trace }
            }
            ShapePath {
                fillColor: "transparent"; strokeColor: p.accent; strokeWidth: 4; joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
                PathSvg { path: equerres.trace }
            }
        }
    }
}
