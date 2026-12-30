// Un macaron du lanceur Catppuccin, vu de face : deux coques et leurs collerettes, la crème, l'icône du résultat sur le dessus.
import QtQuick
import QtQuick.Shapes

Item {
    id: m
    required property PaletteCatppuccin teintes
    property color couleur
    property var resultat: null          // titre, icone, glyphe, emoji
    width: 86; height: 62
    readonly property color clair: teintes.melange(couleur, .72, "white")
    readonly property color fonce: teintes.melange(couleur, .70, teintes.noir)
    readonly property string bord: collerette()

    // Une rangée de petites bulles inégales, sur 116 de large, centrée sur 0
    function collerette() {
        const l = [1.1, 1.4, 1, 1.3, 1.2, 1.5, 1, 1.35, 1.15, 1.45, 1.05, 1.3, 1.5, 1.1, 1.25, 1.4, 1, 1.3]
        const k = 116 / l.reduce((a, b) => a + b)
        const rang = (x, sens) => `a${x * k / 2} 2.6 0 0 1 ${sens * x * k} 0`
        return l.map(x => rang(x, 1)).join("") + "v3" + l.slice().reverse().map(x => rang(x, -1)).join("") + "Z"
    }

    Shape {                              // dessiné sur 120 × 86, l'origine au milieu du dessous
        x: 43; y: 62; scale: 43 / 60; transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                y1: -28; y2: 0
                GradientStop { position: 0; color: m.teintes.melange(m.couleur, .7, m.clair) }
                GradientStop { position: .4; color: m.teintes.melange(m.couleur, .86, m.fonce) }
                GradientStop { position: 1; color: m.teintes.melange(m.couleur, .36, m.fonce) }
            }
            PathSvg { path: "M-59 -28C-61 -11 -46 0 -14 0H14C46 0 61 -11 59 -28Z" }
        }
        ShapePath { strokeWidth: -1; fillColor: m.teintes.melange(m.couleur, .60, m.fonce); PathSvg { path: "M-58 -29" + m.bord } }
        ShapePath { strokeWidth: -1; fillColor: m.teintes.melange(m.couleur, .55, m.clair); PathSvg { path: "M-58 -31.5" + m.bord } }
        ShapePath { strokeWidth: -1; fillColor: m.teintes.melange(m.couleur, .52, m.teintes.noir); PathSvg { path: "M-53 -46H53V-33H-53Z" } }
        ShapePath { strokeWidth: -1; fillColor: m.teintes.melange(m.couleur, .58, m.teintes.noir); PathSvg { path: "M-51 -40H51V-37H-51Z" } }
        ShapePath { strokeWidth: -1; fillColor: m.teintes.melange(m.couleur, .52, m.fonce); PathSvg { path: "M-58 -45" + m.bord } }
        ShapePath { strokeWidth: -1; fillColor: m.teintes.melange(m.couleur, .42, m.clair); PathSvg { path: "M-58 -47.5" + m.bord } }
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                y1: -86; y2: -46
                GradientStop { position: 0; color: m.clair }
                GradientStop { position: .5; color: m.couleur }
                GradientStop { position: 1; color: m.teintes.melange(m.couleur, .66, m.fonce) }
            }
            PathSvg { path: "M-59 -48C-62 -70 -44 -86 -8 -86H8C44 -86 62 -70 59 -48C40 -46 -40 -46 -59 -48Z" }
        }
        ShapePath {
            fillColor: "transparent"; strokeColor: "#99ffffff"; strokeWidth: 3.6; capStyle: ShapePath.RoundCap
            PathSvg { path: "M-50 -63C-47 -71 -39 -77 -28 -79.5" }
        }
    }
    Image {
        id: icone
        x: 32; y: 4; width: 22; height: 22
        source: (m.resultat?.icone || "").toLowerCase().endsWith(".jxl") ? "" : (m.resultat?.icone || "")
        sourceSize: Qt.size(44, 44); visible: status === Image.Ready
    }
    Ico { x: 28; y: 0; width: 30; height: 30; visible: !!m.resultat && !icone.visible && !m.resultat.emoji
          nom: m.resultat?.glyphe || "search"; taille: 21; color: m.teintes.melange(m.teintes.noir, .86, m.couleur) }
    Text { objectName: "nc-spotlight-emoji"; x: 28; y: 0; width: 30; height: 30; visible: !!m.resultat?.emoji; text: m.resultat?.emoji || ""; textFormat: Text.PlainText
           font.pixelSize: 19; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
}
