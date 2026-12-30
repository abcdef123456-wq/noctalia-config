// Barre du thème Catppuccin, une pastille : le comptoir du salon de thé. La mousse de la pilule dessus, le store à festons du
// lanceur dessous. La date, elle, est écrite sur le sablé de la notification.
import QtQuick
import QtQuick.Shapes

Item {
    id: comptoir
    required property var pastille
    readonly property string police: c.police
    readonly property int tailleTexte: 13
    readonly property bool sable: pastille.nom === "jour" || pastille.nom === "t-date"
    readonly property real margeDebut: sable ? 2 : 0
    readonly property real margeFin: margeDebut
    PaletteCatppuccin { id: c }

    // ── Le store : un nombre impair de festons, pour finir des deux côtés sur la couleur pleine ──
    readonly property color toile: c.pastel(pastille.epaisseurBordure > 0 ? pastille.bordure : c.sec)
    readonly property int nombre: Math.max(1, 2 * Math.round((width - 27) / 22) + 1)
    readonly property real pas: (width - 16) / nombre
    function festons(parite) {
        let d = ""
        for (let i = parite; i < nombre; i += 2) d += `M${8 + i * pas} ${height - 4}h${pas}v2.500a${pas / 2} 4 0 0 1 ${-pas} 0Z`
        return d
    }
    component Trace: Shape { preferredRendererType: Shape.CurveRenderer }

    Trace {
        visible: !comptoir.sable
        ShapePath { strokeWidth: -1; fillColor: comptoir.toile; PathSvg { path: comptoir.festons(0) } }
        ShapePath { strokeWidth: -1; fillColor: c.melange(comptoir.toile, .42, c.papier); PathSvg { path: comptoir.festons(1) } }
        ShapePath {
            fillColor: c.papier; strokeColor: PetalePanneaux.filet
            PathSvg {
                path: {
                    const l = comptoir.width, b = comptoir.height - .5
                    return `M.5 11.500C.5 4.500 ${l * .09} 3.500 ${l * .18} 1.500C${l * .27} -.5 ${l * .66} 5.500 ${l * .8} 1.500C${l * .86} -.2 ${l - .5} 3.500 ${l - .5} 11.500`
                        + `V${b - 9}Q${l - .5} ${b} ${l - 9.5} ${b}H9.500Q.5 ${b} .5 ${b - 9}Z`
                }
            }
        }
    }
    Rectangle { visible: !comptoir.sable; x: 6; y: parent.height - 2; width: parent.width - 12; height: 2; radius: 1; color: c.jour ? c.melange(c.trait, .55, comptoir.toile) : c.melange(comptoir.toile, .72, "white") }

    // ── Le sablé : un demi-rond tous les 7 px environ, deux à chaque coin ; l'autre moitié du tour est la même, retournée ──
    function tour(creux) {
        const l = width, h = height, r = 9, n = Math.round((l - 2 * r) / 7.1), m = Math.max(1, Math.round((h - 2 * r) / 7.1)), q = Math.SQRT1_2
        const L = l - 2 * creux, H = h - 2 * creux, R = r - creux, moitie = []
        for (let i = 0; i < n; i++) moitie.push([R + i * (L - 2 * R) / n, 0])
        moitie.push([L - R, 0], [L - R + R * q, R - R * q])
        for (let i = 0; i < m; i++) moitie.push([L, R + i * (H - 2 * R) / m])
        moitie.push([L, H - R], [L - R + R * q, H - R + R * q])
        return moitie.concat(moitie.map(p => [L - p[0], H - p[1]])).map(p => [p[0] + creux, p[1] + creux])
    }
    function bord(creux) {
        const p = tour(creux)
        return `M${p[0]}` + p.slice(1).concat([p[0]]).map(q => `A3.900 3.900 0 0 1 ${q}`).join("") + "Z"
    }
    Trace {
        visible: comptoir.sable; y: 2
        ShapePath { strokeWidth: -1; fillColor: c.melange(c.cuit, .8, c.noir); PathSvg { path: comptoir.sable ? comptoir.bord(1.5) : "" } }
    }
    Trace {
        visible: comptoir.sable
        ShapePath { strokeWidth: -1; fillColor: c.melange(c.cuit, .6, c.pate); PathSvg { path: comptoir.sable ? comptoir.bord(1.5) : "" } }
        ShapePath { strokeWidth: -1; fillColor: c.pate; PathSvg { path: comptoir.sable ? comptoir.bord(2.7) : "" } }
        ShapePath { strokeWidth: -1; fillColor: c.melange(c.cuit, .85, c.pate); PathSvg { path: comptoir.sable ? comptoir.tour(5).map(q => `M${q[0] - .8} ${q[1]}a.8 .8 0 1 1 1.600 0a.8 .8 0 1 1 -1.600 0Z`).join("") : "" } }
    }
}
