// Notification du thème Cyberjaune, « Plaque codée » : une plaque descend de la pilule sur deux tiges, en trois crans, puis
// deux équerres claquent sur ses coins. L'appli est écrite comme un code, avec son nombre de notifications non lues.
// Dessin seulement : contenu, clics et durée viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes

Item {
    id: p
    objectName: "nc-cyberjaune-banniere"
    required property var banniere

    // ── Ce que lit Ile.qml, équerres comprises : au plus 76 px de haut sans bouton, 112 avec une rangée ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: tiges + hauteur + bord
    readonly property int tiges: 7
    readonly property int bord: 6            // ce dont les équerres dépassent de la plaque
    readonly property int largeur: largeurVoulue - 2 * bord
    readonly property int hauteur: Math.max(46, Math.ceil(contenu.height) + (corps.lineCount > 1 && !rangee.visible ? 8 : 14))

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
        font.family: p.mono; font.pixelSize: 12; font.capitalization: Font.AllUppercase
        color: p.sec; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }

    // ── Les deux tiges, de la pilule à la plaque ──
    Repeater {
        model: [-1, 1]
        Rectangle {
            required property int modelData
            x: p.largeurVoulue / 2 + modelData * Math.max(7, Math.min(40, p.banniere.largeurPilule / 2 - 16)) - 3.5; y: -1
            width: 7; height: p.tiges + 2
            transform: Scale { yScale: p.part(p.arrivee, 0, 60) }
            opacity: 1 - p.part(p.depart, 260, 310)
            color: p.papier
            Rectangle { x: 2; width: 3; height: parent.height; color: p.sec }
        }
    }

    Item {
        x: p.bord
        y: p.tiges + p.crans(p.arrivee, [0, 99, 205, 330], [-36, -23, -11, 0]) + p.crans(p.depart, [40, 160, 280], [0, -16, -36])
        width: p.largeur; height: p.hauteur
        opacity: p.part(p.arrivee, 0, 99) * (1 - p.part(p.depart, 160, 280))
        transform: Rotation {
            origin.x: p.largeur / 2; origin.y: p.hauteur / 2
            axis { x: 1; y: 0; z: 0 }
            angle: p.crans(p.arrivee, [0, 99, 205, 330], [-64, -42, -20, 0]) + p.crans(p.depart, [40, 160, 280], [0, -32, -70])
        }

        PlaqueCyberjaune { anchors.fill: parent; hd: 12; bg: 12 }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: p.accent; strokeWidth: -1
                PathSvg { path: `M0 0H48V${p.hauteur}H12L0 ${p.hauteur - 12}Z` }
            }
            ShapePath {
                fillColor: p.accent; strokeWidth: -1
                PathSvg {                    // hachures à 45°, coupées au bord de la plaque
                    path: {
                        const h = p.hauteur, dans = y => Math.max(0, Math.min(h, y))
                        let d = ""
                        for (let y = -8; y < h; y += 14)
                            d += `M53 ${dans(y)}V${dans(y + 7)}L48 ${dans(y + 12)}V${dans(y + 5)}Z`
                        return d
                    }
                }
            }
        }
        Image {
            id: icone
            anchors.horizontalCenter: parent.left; anchors.horizontalCenterOffset: 24
            anchors.verticalCenter: parent.verticalCenter
            width: 34; height: 34
            source: p.banniere.icone
            sourceSize: Qt.size(68, 68)
            fillMode: Image.PreserveAspectCrop
        }
        Ico {
            anchors.centerIn: icone; visible: icone.status !== Image.Ready
            nom: "notifications"; taille: 30; color: PetalePanneaux.surAccent
            style: Text.Outline; styleColor: color      // en si grand, les formes de la police laissent voir leur jointure
        }

        Column {
            id: contenu
            x: 64; width: p.largeur - x - 14
            y: Math.round((p.hauteur - height) / 2)
            Item {
                width: parent.width; height: 13
                Mono {
                    id: appli
                    height: 13; text: p.banniere.appli
                    width: Math.min(implicitWidth, quand.x - 12 - (cadre.visible ? cadre.width + 6 : 0))
                }
                Rectangle {
                    id: cadre
                    visible: p.nombre > 1
                    x: appli.width + 6; width: Math.ceil(chiffre.implicitWidth) + 8; height: 14
                    color: "transparent"; border.width: 1; border.color: p.encre
                    Mono { id: chiffre; objectName: "nc-cyberjaune-nombre"; anchors.centerIn: parent; text: p.nombre; color: p.encre }
                }
                Mono { id: quand; anchors.right: parent.right; height: 13; text: p.banniere.quand }
            }
            Text {
                width: parent.width; height: 16
                textFormat: Text.PlainText; text: p.banniere.titre; elide: Text.ElideRight; maximumLineCount: 1
                font.family: p.titre; font.weight: Font.Bold; font.pixelSize: 14; font.capitalization: Font.AllUppercase
                color: p.encre; verticalAlignment: Text.AlignVCenter
            }
            // Le message garde ses majuscules et ses minuscules : il peut porter un code, un lien ou un nom de fichier
            Item {
                visible: corps.text !== ""
                width: parent.width; height: 13 * corps.lineCount
                Mono {
                    id: corps
                    width: parent.width
                    text: p.banniere.texte
                    font.capitalization: Font.MixedCase
                    wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 13
                }
            }
            FontMetrics { id: mesure; font.family: p.mono; font.pixelSize: 12; font.capitalization: Font.AllUppercase }
            Flow {
                id: rangee
                readonly property var rang: p.banniere.ranger(mesure, width)
                visible: p.banniere.boutons.length > 0
                topPadding: 6; width: parent.width; spacing: rang.ecart
                Repeater {
                    model: p.banniere.boutons
                    Rectangle {
                        id: bouton
                        required property var modelData
                        required property int index
                        width: rangee.rang.largeurs[index]; height: 22
                        color: appui.pressed || survol.hovered ? p.accent : p.encre
                        Mono {
                            anchors.fill: parent; anchors.margins: 3; anchors.bottomMargin: 2; horizontalAlignment: Text.AlignHCenter
                            text: bouton.modelData.text; font.pixelSize: rangee.rang.taille
                            color: appui.pressed || survol.hovered ? PetalePanneaux.surAccent : p.papier
                        }
                        HoverHandler { id: survol }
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
            scale: 1.08 - .08 * Math.pow(p.part(p.arrivee, 320, 420), 2)
            readonly property string trace: `M${width - 34} -4H${width - 10.3}L${width + 4} 10.3V28M34 ${height + 4}H10.3L-4 ${height - 10.3}V${height - 28}`
            ShapePath {
                fillColor: "transparent"; strokeColor: p.papier; strokeWidth: 6; joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
                PathSvg { path: equerres.trace }
            }
            ShapePath {
                fillColor: "transparent"; strokeColor: p.accent; strokeWidth: 2.5; joinStyle: ShapePath.MiterJoin; capStyle: ShapePath.FlatCap
                PathSvg { path: equerres.trace }
            }
        }
    }
}
