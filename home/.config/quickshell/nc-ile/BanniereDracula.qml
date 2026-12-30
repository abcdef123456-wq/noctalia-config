// Notification du thème Dracula, « la lettre cachetée » : un pli bordé de sombre sort de la pilule, son rabat se ferme et le
// cachet de cire se pose, gravé de l'icône de l'appli. Dessin seulement : contenu, clics, survol et durée viennent de
// Banniere.qml (banniere).
import QtQuick
import Quickshell.Widgets
import "ClesDracula.js" as Cles

Item {
    id: f
    required property var banniere

    // ── Ce que lit Ile.qml ──
    readonly property int largeurVoulue: 392
    readonly property int hauteurVoulue: ecart + hauteurPli + 2

    PaletteDracula { id: c }
    readonly property int ecart: 5           // entre la pilule et la lettre
    readonly property int hauteurPli: boutons.visible ? 70 + boutons.height + 9 : 69

    // ── Mouvement : 330 ms pour sortir, 200 pour rentrer ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(x) { return 1 - Math.pow(1 - x, 3) }
    readonly property real temps: Math.min(1, banniere.entree * 1.3)
    readonly property real sorti: 1 + 2.3 * Math.pow(part(temps, 0, .6) - 1, 3) + 1.3 * Math.pow(part(temps, 0, .6) - 1, 2)       // léger rebond
    readonly property real depart: Math.pow(part(banniere.sortie, 0, .55), 2)
    readonly property real etale: { const u = part(temps, 0, .6); return u * u * (3 - 2 * u) }      // jamais plus large que la pilule tant qu'elle en sort
    readonly property real cachet: part(temps, .74, 1)

    component Mot: Text {
        property real ligne: 0               // où pose l'écriture
        y: ligne - baselineOffset
        textFormat: Text.PlainText; maximumLineCount: 1
        font.family: c.texte; font.pixelSize: 13
        color: c.plume; elide: Text.ElideRight
    }

    Item {                                   // la lettre passe derrière la pilule, jamais au-dessus d'elle
        x: -12; y: -15; width: 416; height: f.hauteurPli + 60
        clip: true

        Item {
            id: pli
            x: 16; y: 15 + f.ecart - (1 - f.sorti + f.depart) * (f.hauteurPli + 20)
            width: 384; height: f.hauteurPli
            opacity: 1 - f.part(f.depart, .25, .8)
            transform: Scale { origin.x: 192; xScale: .42 + .58 * f.etale - .5 * f.depart }

            OmbreSakura { x: 2; y: 2; width: 380; height: pli.height - 1; rayon: 4; flou: 5; force: .45 }
            DessinSvg {                      // le papier et ses plis
                cadre: Qt.rect(0, 0, 384, pli.height)
                contenu: `<rect x=".5" y=".5" width="383" height="${pli.height - 1}" rx="4" fill="${c.ombre}" stroke="${c.melange(c.filet, c.ombre, .9)}"/><rect x="2.8" y="2.8" width="378.4" height="${pli.height - 5.6}" rx="1.5" fill="${c.creme}"/>
                    <path d="M2.8 ${pli.height - 2.8}L180 32H204L381.2 ${pli.height - 2.8}Z" fill="${c.ombre}" fill-opacity=".045"/>`
            }
            DessinSvg {                      // le rabat, en accolade
                readonly property string bord: "M2 1.6C76 6 128 10 170 21Q185 26 192 34Q199 26 214 21C256 10 308 6 382 1.6"
                cadre: Qt.rect(0, 0, 384, 38)
                transform: Scale { yScale: f.doux(f.part(f.temps, .42, .78)) }
                contenu: `<path d="${bord}Z" transform="translate(0 1.6)" fill="${c.ombre}" fill-opacity=".2"/><path d="${bord}Z" fill="${c.melange(c.ombre, c.creme, .075)}"/><path d="${bord}" fill="none" stroke="${c.ombre}" stroke-width="2.8" stroke-linejoin="round"/>`
            }
            Rectangle { x: 2; y: 1; width: 380; height: 1.8; color: c.ombre }       // le bord reste devant le rabat ouvert

            Item {
                width: 384; height: pli.height
                opacity: f.part(f.temps, .3, .6)
                Mot { x: 16; ligne: 27; width: 122; text: f.banniere.appli; font.weight: Font.DemiBold }
                Mot { anchors.right: parent.right; anchors.rightMargin: 16; ligne: 27; text: f.banniere.quand }
                Mot { x: 14; ligne: texte.visible ? 48.5 : 55; width: 356; horizontalAlignment: Text.AlignHCenter; visible: text !== ""
                      text: f.banniere.titre; font.family: c.titre(text); font.pixelSize: 17; font.weight: Font.DemiBold; color: c.ombre }
                Mot { id: texte; x: 14; ligne: f.banniere.titre === "" ? 55 : 61.5; width: 356; horizontalAlignment: Text.AlignHCenter; visible: text !== ""
                      text: f.banniere.texte.replace(/\s*\n\s*/g, " "); color: c.melange(c.ombre, c.creme, .85) }

                // ── Les boutons : des étiquettes à bouts en accolade ; au-delà de trois, aucun ne passe avant les autres ──
                Flow {
                    id: boutons
                    readonly property bool serres: f.banniere.boutons.length > 3
                    readonly property int marges: f.banniere.boutons.length > 5 ? 14 : serres ? 20 : 30       // six boutons (une capture) sur une rangée
                    visible: f.banniere.boutons.length > 0
                    x: (384 - childrenRect.width) / 2; y: 70; width: 362; spacing: marges < 20 ? 4 : serres ? 6 : 10
                    Repeater {
                        model: f.banniere.boutons
                        Item {
                            id: bouton
                            required property var modelData
                            required property int index
                            readonly property bool premier: index === 0 && !boutons.serres
                            width: Math.min(362, Math.ceil(nom.implicitWidth) + boutons.marges); height: 24
                            DessinSvg {
                                cadre: Qt.rect(-1, -1, bouton.width + 2, 26)
                                contenu: `<path d="${Cles.cartel(bouton.width, 24, 7)}" fill="${bouton.premier ? (zone.containsMouse ? c.ombre : c.plume) : zone.containsMouse ? c.melange(c.accent, c.creme, .3) : c.creme}" stroke="${c.plume}" stroke-width="1.3"/>`
                            }
                            Mot { id: nom; x: (parent.width - width) / 2; ligne: 16.5; width: Math.min(implicitWidth, parent.width - boutons.marges + 2); text: bouton.modelData.text
                                  font.pixelSize: 14; font.weight: Font.DemiBold; color: bouton.premier ? c.creme : c.ombre }
                            MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: f.banniere.agir(bouton.modelData) }
                        }
                    }
                }
            }

            Item {                           // le cachet, avec l'image ou l'icône de l'appli
                x: 192; y: 16
                scale: 1.45 - .45 * f.cachet; opacity: Math.min(1, f.cachet * 3)
                DessinSvg { cadre: Qt.rect(-36, -36, 72, 76); scale: .56; transformOrigin: Item.TopLeft; x: -20.16; y: -20.16; finesse: .56
                            contenu: Cles.sceau(c.cire(.50), c.cire(.80), c.melange(c.accent, c.creme, .62), c.cire(.68), c.ombre) }
                ClippingRectangle {
                    x: -9; y: -9; width: 18; height: 18; radius: 5; color: "transparent"
                    Image { id: image; anchors.fill: parent; source: f.banniere.icone; sourceSize: Qt.size(54, 54); fillMode: Image.PreserveAspectCrop }
                }
                Ico { x: -10; y: -10; width: 20; height: 20; nom: "notifications"; taille: 17; color: c.melange(c.creme, c.accent, .88); visible: image.status !== Image.Ready }
            }
        }
    }
}
