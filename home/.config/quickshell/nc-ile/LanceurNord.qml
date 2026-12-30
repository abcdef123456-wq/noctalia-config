// Lanceur du thème Nord, « la chaîne de sommets » : la petite crête de la pilule devient une vraie montagne, qui descend sous la
// saisie. Chaque résultat est un sommet ; le soleil rasant n'en éclaire qu'un, celui qu'on a choisi.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import "SommetsNord.js" as Relief

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(664 * echelle)
    readonly property int hauteurVoulue: Math.ceil((ouverte ? pied + 10 : tete) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: c.police, weight: Font.DemiBold, pixelSize: 19 })
    readonly property color encreInvite: c.sec
    readonly property Component curseur: Item { width: 3; Rectangle { x: 1; y: 2; width: 2; height: parent.height - 4; radius: 1; color: c.accent; visible: p.lanceur.actif && p.lanceur.q !== "" } }

    PaletteNord { id: c }
    readonly property int tete: 44           // la saisie
    readonly property int pied: 258          // le pied des sommets
    readonly property int pas: 118           // d'un sommet au suivant ; le premier est en 96
    readonly property real echelle: Math.min(1, (lanceur.place.width - 24) / 664, (lanceur.place.height - 12) / 268)

    // ── Résultats : cinq sommets ──
    readonly property int nombre: lanceur.resultats.length
    readonly property bool repond: lanceur.reponse !== ""
    property int premier: 0                  // premier résultat montré, quand tous ne tiennent pas
    function cadrer() { premier = Math.max(0, Math.min(nombre - 5, Math.max(lanceur.sel - 4, Math.min(premier, lanceur.sel)))) }
    onNombreChanged: cadrer()
    function choisir(rang) { lanceur.sel = Math.max(0, Math.min(nombre - 1, rang)) }
    // ← → parcourent la chaîne quand le champ n'en veut pas : le curseur est déjà au bout du texte de ce côté
    function glisser(e, sens) {
        e.accepted = nombre > 0 && !(e.modifiers & ~Qt.KeypadModifier)
        if (e.accepted) choisir(lanceur.sel + sens)
    }
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }
    readonly property bool confirme: lanceur.confirmer >= 0 && !!lanceur.resultats[lanceur.confirmer]?.suppr
    // Ce que fait Entrée quand ce n'est pas « ouvrir » (« ↵ installer »), ou un état (« déjà installé »)
    function aide(resultat) { const a = (resultat.aide || "↵").split(" · ")[0].trim(); return a === "↵" ? "" : a }

    // ── Le relief : descendu dès qu'il y a quelque chose à y montrer ; saisie vide, il ne reste que le champ ──
    readonly property bool plein: nombre > 0 || repond
    property bool ouverte: false
    property bool rien: false                // la brume : seulement si ça dure (une recherche de fichiers prend un instant)
    function suivre() {
        if (plein) { rien = false; ouverte = true }
        else if (lanceur.q === "") { rien = false; ouverte = false }
    }
    onPleinChanged: suivre()
    Component.onCompleted: { cadrer(); suivre() }
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } function onQChanged() { p.suivre() } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.ouverte = true } }

    // ── Mouvement (340 ms) : le champ s'élargit pendant que la chaîne descend de derrière lui, puis la lumière se pose ──
    component Glisse: NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(x) { return 1 - Math.pow(1 - x, 3) }
    function rebond(x) { return 1 + 2 * Math.pow(x - 1, 3) + Math.pow(x - 1, 2) }
    readonly property real temps: Math.min(1, lanceur.avancement * 1.18)
    readonly property real etale: doux(part(temps, 0, .6))
    readonly property real largeur: lanceur.largeurPilule / echelle / 664 * (1 - etale) + etale            // part de la largeur finale
    property real descente: ouverte ? 1 : 0
    Behavior on descente { enabled: p.lanceur.anime; NumberAnimation { duration: 300 } }
    readonly property real tenue: Math.min(descente, part(temps, 0, .86))
    readonly property real ecrit: Math.min(part(descente, .6, 1), part(temps, .6, 1))
    readonly property real soleil: Math.min(part(descente, .7, 1), part(temps, .7, 1))

    readonly property var teintes: ({ neige: Relief.hexa(c.neige), ombre: Relief.hexa(c.ombre), roche: Relief.hexa(c.roche), givre: Relief.hexa(c.givre), accent: Relief.hexa(c.accent), papier: Relief.hexa(c.papier),
                                      filet: Relief.hexa(c.filet), sec: Relief.hexa(c.sec) })
    readonly property var cimes: [[189, 94, 121], [141, 117, 105], [173, 119, 130], [129, 116, 100], [156, 122, 80]]      // hauteur, versants gauche et droit
    readonly property var axes: [96, 220, 325, 458, 570]
    function cime(k, teinte, plus) { return Relief.sommet(k, axes[k], pied, cimes[k][0] + plus, cimes[k][1], cimes[k][2], teinte, 71 + k * 13) }
    function crete(points, dy, ky) { return Relief.ligne(points.map(q => [(q[0] - 214) * .5666, pied + (q[1] - 872) * ky + dy])) }
    readonly property var fond: [[300, 872], [330, 760], [392, 700], [436, 712], [472, 664], [494, 682], [520, 650], [566, 694], [618, 668], [660, 690], [694, 642], [716, 660], [738, 648], [800, 700], [868, 676], [896, 640], [912, 656],
        [934, 634], [976, 684], [1046, 664], [1092, 632], [1118, 668], [1150, 656], [1200, 700], [1270, 716], [1300, 872]]
    readonly property var devant: [[231, 883], [215, 872], [215, 862], [238, 838], [250, 826], [266, 796], [298, 778], [322, 782], [366, 764], [392, 770], [452, 784], [508, 766], [540, 772], [584, 760], [634, 780], [700, 772], [742, 784],
        [806, 762], [838, 768], [902, 784], [948, 770], [980, 776], [1022, 762], [1080, 782], [1142, 768], [1168, 774], [1224, 760], [1272, 780], [1306, 776], [1340, 798], [1354, 826], [1368, 840], [1385, 862], [1385, 872], [1370, 883]]

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: c.etroite; font.pixelSize: 12
        color: c.sec; elide: Text.ElideRight
    }
    component Dessin: DessinSvg { cadre: Qt.rect(0, 0, 664, 268); finesse: p.echelle }
    component Morceau: Item {                // un bouton : un éclat de glace
        id: morceau
        property alias text: libelle.text
        property bool plein: false
        signal clic
        width: Math.ceil(libelle.implicitWidth) + 32; height: 30
        Dessin { cadre: Qt.rect(-1, -1, morceau.width + 2, 32)
                 contenu: { const l = morceau.width, t = Relief.hexa(c.danger)
                            return `<path d="M.5 8L7 .5H${l - 10}L${l - .5} 6V23L${l - 7} 29.5H9L.5 24Z" fill="${morceau.plein ? t : zoneMorceau.containsMouse ? p.teintes.filet : p.teintes.papier}" stroke="${morceau.plein ? t : p.teintes.sec}"/>` } }
        Mot { id: libelle; anchors.centerIn: parent; font.family: c.police; font.pixelSize: 13; font.weight: Font.DemiBold; color: morceau.plein ? c.papier : c.encre }
        MouseArea { id: zoneMorceau; anchors.fill: parent; hoverEnabled: true; onClicked: morceau.clic() }
    }

    Item {
        width: 664; height: 268
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── La chaîne : elle sort de derrière le champ, d'une seule pièce ──
        Item {
            y: 24; width: 664; height: 300
            clip: true
            visible: p.tenue > 0
            transform: Scale { origin.x: 332; xScale: p.largeur }
            Item {
                id: chaine
                y: -24 + (p.rebond(p.tenue) - 1) * 246
                width: 664; height: 268
                MouseArea { y: 60; width: 664; height: 208; onWheel: e => rouleau.rouler(e) }     // un clic sur le relief ne ferme pas le lanceur
                Dessin {
                    visible: !p.rien
                    contenu: {
                        const t = p.teintes, e = Relief.eteint(t)
                        return `<path d="${p.crete(p.fond, 0, .66)}Z" fill="${Relief.melange(t.roche, t.papier, .62)}" stroke="${Relief.melange(t.sec, t.papier, .26)}"/>` + [1, 3, 2, 0, 4].map(k => p.cime(k, e, 0)).join("")
                    }
                }
                Repeater {                   // les mêmes au soleil, par-dessus
                    model: 5
                    Dessin {
                        required property int index
                        property real lumiere: !p.repond && !p.rien && index === p.lanceur.sel - p.premier && p.nombre > 0 ? 1 : 0
                        Behavior on lumiere { enabled: p.lanceur.anime && p.soleil === 1; Glisse {} }
                        opacity: lumiere * p.soleil; visible: opacity > 0
                        contenu: p.cime(index, Relief.eclaire(p.teintes), 12)
                    }
                }
                Dessin {                     // rien trouvé : la brume couvre les sommets
                    visible: p.rien
                    contenu: {
                        if (!p.rien) return ""
                        const t = p.teintes, b = Relief.uni(Relief.melange(t.roche, t.papier, .62), Relief.melange(t.sec, t.papier, .32))
                        return `<radialGradient id="b"><stop stop-color="${t.sec}"/><stop offset=".45" stop-color="${t.sec}" stop-opacity=".62"/><stop offset="1" stop-color="${t.sec}" stop-opacity="0"/></radialGradient>`
                            + `<path d="${p.crete(p.fond, 0, .66)}Z" fill="${Relief.melange(t.roche, t.papier, .38)}" stroke="${Relief.melange(t.sec, t.papier, .26)}"/>` + [1, 3, 2, 0, 4].map(k => p.cime(k, b, 0)).join("")
                            + [[152, 168, 150, 29, .44], [241, 138, 170, 20, .26], [366, 179, 190, 30, .46], [451, 133, 164, 21, .3], [525, 167, 137, 29, .42], [80, 129, 78, 16, .22], [309, 105, 113, 13, .16]].map(q =>
                                `<ellipse cx="${q[0]}" cy="${q[1]}" rx="${q[2]}" ry="${q[3]}" fill="url(#b)" opacity="${q[4]}"/>`).join("")
                    }
                }
                Dessin { contenu: `<path d="${p.crete(p.devant, 0, .78)}Z" fill="${p.teintes.papier}" stroke="${p.teintes.filet}" stroke-linejoin="round"/>` }

                // ── La réponse de l'aide : une paroi devant les sommets ──
                Item {
                    objectName: "nc-spotlight-reponse"
                    visible: p.repond
                    x: 8; y: 50; width: 648; height: 132
                    Dessin { cadre: Qt.rect(0, 0, 648, 132); contenu: p.repond ? `<path d="M.5 12L14 .5H630L647.5 10V118L638 131.5H12L.5 122Z" fill="${p.teintes.papier}" stroke="${p.teintes.filet}"/>` : "" }
                    Mot { x: 20; y: 9; width: 608; text: p.lanceur.titreReponse; font.family: c.police; font.pixelSize: 14; font.weight: Font.DemiBold; color: c.accent }
                    Flickable {
                        x: 20; y: 31; width: 608; height: 92
                        contentHeight: texteReponse.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                        Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; font.family: c.police; font.pixelSize: 13; color: c.encre; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.08 }
                    }
                }

                // ── Les noms, au pied des sommets ──
                Item {
                    id: rouleau
                    width: 664; height: 268
                    opacity: p.ecrit
                    property real cumul: 0
                    function rouler(e) {     // la molette passe d'un sommet à l'autre
                        cumul += e.angleDelta.y || e.angleDelta.x
                        const crans = Math.trunc(cumul / 120)
                        cumul -= crans * 120
                        if (crans !== 0) p.choisir(p.lanceur.sel - crans)
                    }
                    Repeater {
                        model: p.lanceur.resultats
                        Item {
                            id: place
                            required property var modelData
                            required property int index
                            readonly property int rang: index - p.premier
                            readonly property bool choisi: index === p.lanceur.sel
                            x: 37 + p.pas * rang; y: 60; width: p.pas; height: 206
                            Behavior on x { enabled: p.lanceur.anime; Glisse {} }
                            opacity: rang >= 0 && rang < 5 && !p.confirme ? 1 : 0
                            Behavior on opacity { enabled: p.lanceur.anime; Glisse {} }
                            visible: opacity > 0

                            LanceurZone { id: zone; anchors.fill: parent; lanceur: p.lanceur; rang: place.index }
                            Image {
                                id: icone
                                x: 48; y: 126; width: 22; height: 22
                                source: (place.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (place.modelData.icone || "")
                                sourceSize: Qt.size(48, 48); visible: status === Image.Ready
                            }
                            Ico { x: 47; y: 125; width: 24; height: 24; visible: !icone.visible && !place.modelData.emoji; nom: place.modelData.glyphe || "search"; taille: 21; color: place.choisi ? c.accent : c.sec }
                            Text { objectName: "nc-spotlight-emoji"; x: 43; y: 123; width: 32; height: 28; visible: !!place.modelData.emoji; text: place.modelData.emoji || ""
                                   textFormat: Text.PlainText; font.pixelSize: 20; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                            Column {
                                x: 3; y: 149; width: 112
                                Mot {
                                    id: nom
                                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                                    text: place.modelData.titre; wrapMode: Text.Wrap; maximumLineCount: 2; lineHeight: .9
                                    font.pixelSize: 14; font.weight: place.choisi ? Font.DemiBold : Font.Normal; color: c.encre
                                }
                                Mot {
                                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                                    text: (place.choisi ? p.aide(place.modelData) : "") || (place.modelData.sous ?? ""); visible: text !== ""
                                    wrapMode: Text.Wrap; maximumLineCount: 3 - nom.lineCount; lineHeight: .92
                                    color: place.choisi ? c.encre : c.sec
                                }
                            }
                            Ico {            // la suppression à la souris, sur les résultats qui en ont une
                                objectName: "nc-spotlight-moins"
                                x: 80; y: 126; width: 22; height: 22
                                visible: !!place.modelData.suppr && (place.choisi || zone.containsMouse || zoneOter.containsMouse)
                                nom: "delete"; taille: 17; color: zoneOter.containsMouse ? c.danger : c.sec
                                MouseArea { id: zoneOter; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(place.index) }
                            }
                        }
                    }
                    Repeater {               // il y en a d'autres, de ce côté
                        model: [[-1, "chevron_left", 20, p.premier > 0], [5, "chevron_right", 626, p.nombre > p.premier + 5]]
                        Ico {
                            id: suite
                            required property var modelData
                            x: modelData[2]; y: 216; width: 18; height: 36; nom: modelData[1]; taille: 18; color: c.sec
                            visible: modelData[3] && !p.confirme
                            MouseArea { anchors.fill: parent; onClicked: p.choisir(p.premier + suite.modelData[0]) }
                        }
                    }

                    Column {
                        visible: p.rien
                        anchors.horizontalCenter: parent.horizontalCenter; y: 200; spacing: 3
                        Mot { width: 580; horizontalAlignment: Text.AlignHCenter; font.family: c.police; font.pixelSize: 16; font.weight: Font.DemiBold; color: c.encre
                              text: Reglages.t("Rien en vue pour «\u00a0", "Nothing in sight for “") + p.lanceur.q + Reglages.t("\u00a0»", "”") }
                        Mot { width: 580; horizontalAlignment: Text.AlignHCenter; font.family: c.police; font.pixelSize: 13
                              text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans : ", "Try another word, or press Tab to search: ")
                                    + p.nomEspace(p.lanceur.espaces[(p.lanceur.espaces.indexOf(p.lanceur.espace) + 1) % p.lanceur.espaces.length]) }
                    }

                    Item {                   // la suppression à confirmer, à la place des noms
                        visible: p.confirme
                        x: 40; y: 194; width: 584; height: 62
                        Ico { y: 19; width: 24; height: 24; nom: "delete"; taille: 21; color: c.danger }
                        Mot {
                            objectName: "nc-spotlight-confirmation"
                            x: 34; width: choix.x - x - 14; height: 62; verticalAlignment: Text.AlignVCenter
                            text: p.confirme ? p.lanceur.resultats[p.lanceur.confirmer].suppr.libelle : ""
                            font.family: c.police; font.pixelSize: 14; font.weight: Font.DemiBold; color: c.encre; wrapMode: Text.Wrap; maximumLineCount: 2
                        }
                        Row {
                            id: choix
                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                            Morceau { text: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                            Morceau { text: Reglages.t("Supprimer", "Delete"); plein: true; onClic: p.lanceur.valider(p.lanceur.confirmer, false) }
                        }
                    }
                }
            }
        }

        // ── Le champ : la pilule élargie, sa petite crête en haut à gauche ──
        Item {
            width: 664; height: 44
            transform: Scale { origin.x: 332; xScale: p.largeur; yScale: p.lanceur.hauteurPilule / p.echelle / 44 * (1 - p.etale) + p.etale }
            Dessin { cadre: Qt.rect(0, 0, 664, 44); contenu: `<path d="${Relief.cadre(664, 44, 14)}" fill="${p.teintes.papier}" stroke="${p.teintes.filet}"/>` }
            MouseArea { anchors.fill: parent; onWheel: e => rouleau.rouler(e) }
            Item {
                width: 664; height: 44
                opacity: p.part(p.temps, .2, .5)
                Ico { x: 18; y: 12; width: 22; height: 22; nom: "search"; taille: 19; color: c.accent }
                Item { id: saisie; x: 48; y: 8; width: onglets.x - x - 14; height: 30
                       Keys.onLeftPressed: e => p.glisser(e, -1)
                       Keys.onRightPressed: e => p.glisser(e, 1) }
                Row {
                    id: onglets
                    objectName: "nc-lanceur-onglets"
                    anchors.right: parent.right; anchors.rightMargin: 14
                    y: 5; height: 38
                    Repeater {
                        model: p.lanceur.espaces
                        Item {
                            id: onglet
                            required property string modelData
                            readonly property bool actif: modelData === p.lanceur.espace
                            objectName: "nc-lanceur-onglet-" + modelData
                            width: nomOnglet.implicitWidth + 22; height: 38
                            Mot { id: nomOnglet; anchors.centerIn: parent; text: p.nomEspace(onglet.modelData); font.family: c.police; font.pixelSize: 13
                                  font.weight: onglet.actif ? Font.DemiBold : Font.Normal; color: onglet.actif || zoneOnglet.containsMouse ? c.encre : c.sec }
                            Rectangle { x: 11; y: 31; width: parent.width - 22; height: 2; radius: 1; color: c.accent; visible: onglet.actif }
                            MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                        }
                    }
                }
            }
        }
    }
}
