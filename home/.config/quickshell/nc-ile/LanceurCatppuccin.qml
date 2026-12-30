// Lanceur du thème Catppuccin, « la vitrine aux macarons » : la mousse de la pilule s'étale avec la saisie, la vitrine descend
// sous son store et les résultats s'y posent, un macaron chacun. Celui qu'on choisit monte sur un plat plus haut, sous la lampe.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(648 * echelle)
    readonly property int hauteurVoulue: Math.ceil((ouverte ? 279 : 78) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: c.police, weight: Font.ExtraBold, pixelSize: 21 })
    readonly property color encreInvite: c.sec
    readonly property Component curseur: Item { width: 3; Rectangle { x: 1; y: 2; width: 2; height: parent.height - 4; radius: 1; color: c.trait; visible: p.lanceur.actif && p.lanceur.q !== "" } }

    PaletteCatppuccin { id: c }
    // Dessinée à sa taille : 680 px de large avec son ombre ; moins sur un petit écran
    readonly property real echelle: Math.min(1, (lanceur.place.width - 44) / 648, (lanceur.place.height - 30) / 279)

    // ── Résultats : cinq plats, 124 px de l'un à l'autre ──
    readonly property int nombre: lanceur.resultats.length
    readonly property bool repond: lanceur.reponse !== ""
    property int premier: 0              // premier résultat montré, quand tous ne tiennent pas
    property bool voisin: false          // la rangée glisse d'une place ; plus loin, elle change d'un coup
    function cadrer() {
        const place = Math.max(0, Math.min(nombre - 5, Math.max(lanceur.sel - 4, Math.min(premier, lanceur.sel))))
        voisin = Math.abs(place - premier) === 1
        premier = place
    }
    onNombreChanged: cadrer()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } }
    function choisir(rang) { lanceur.sel = Math.max(0, Math.min(nombre - 1, rang)) }
    // ← → parcourent la rangée quand le champ n'en veut pas : le curseur est déjà au bout du texte de ce côté
    function glisser(e, sens) {
        e.accepted = nombre > 0 && !(e.modifiers & ~Qt.KeypadModifier)
        if (e.accepted) choisir(lanceur.sel + sens)
    }
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // ── La vitrine : ouverte dès qu'il y a quelque chose à y montrer ; saisie vide, il ne reste que le store ──
    readonly property bool plein: nombre > 0 || repond
    property bool ouverte: false
    property bool rien: false            // « Plus rien » : seulement si ça dure (une recherche de fichiers prend un instant)
    onPleinChanged: suivre()
    Component.onCompleted: suivre()
    function suivre() {
        if (plein) { rien = false; ouverte = true }
        else if (lanceur.q === "") { rien = false; ouverte = false }
    }
    Connections { target: p.lanceur; function onQChanged() { p.suivre() } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.ouverte = true } }

    // ── Mouvement (340 ms) : la mousse s'étale, la vitrine descend, les macarons se posent l'un après l'autre ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(x) { return 1 - Math.pow(1 - x, 3) }
    // Un macaron tombe, touche le plat, rebondit à peine : 0 en haut, 1 posé
    function poser(x) { const u = (x - .7) / .3; return x < .7 ? x * x / .49 : 1 - .24 * u * (1 - u) }
    readonly property real etale: doux(part(lanceur.avancement, 0, .5))
    property real descente: ouverte ? 1 : 0
    Behavior on descente { enabled: p.lanceur.anime; NumberAnimation { duration: 320 } }
    readonly property real tenue: Math.min(descente, part(lanceur.avancement, .1, .85))
    readonly property real vitrine: doux(part(tenue, 0, .5))
    readonly property real montee: doux(part(tenue, .3, .8))        // celle des étiquettes
    component Glisse: NumberAnimation { duration: 200; easing.type: Easing.OutCubic }

    readonly property string mousse: "M.5 24C.5 3 58 5 117 1.5C162 0 467 10 518 1.5C564 -4 647.5 5 647.5 24"
    function festons(parite) {
        let d = ""
        for (let i = parite; i < 26; i += 2) d += `M${12 + 24 * i} 56h24v8.5a12 10 0 0 1 -24 0Z`
        return d
    }

    readonly property bool confirme: lanceur.confirmer >= 0 && !!lanceur.resultats[lanceur.confirmer]?.suppr
    // Ce que fait Entrée quand ce n'est pas « ouvrir » (« ↵ installer »), ou un état (« déjà installé »)
    function aide(resultat) { const a = (resultat.aide || "↵").split(" · ")[0].trim(); return a === "↵" ? "" : a }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: c.police; font.pixelSize: 12; font.weight: Font.DemiBold
        color: c.sec; elide: Text.ElideRight
    }
    component Bouton: Rectangle {
        property alias text: libelle.text
        property alias encre: libelle.color
        signal clic
        width: libelle.implicitWidth + 28; height: 30; radius: 15
        Mot { id: libelle; anchors.centerIn: parent; font.pixelSize: 13; font.weight: Font.ExtraBold }
        MouseArea { anchors.fill: parent; onClicked: parent.clic() }
    }
    component Trace: Shape { preferredRendererType: Shape.CurveRenderer }

    Item {
        width: 648; height: 279
        scale: p.echelle; transformOrigin: Item.TopLeft

        Item {
            id: panneau
            width: 648; height: 279
            transform: Scale {
                origin.x: 324
                xScale: p.lanceur.largeurPilule / p.echelle / 648 * (1 - p.etale) + p.etale
                yScale: p.lanceur.hauteurPilule / p.echelle / (p.ouverte ? 279 : 78) * (1 - p.etale) + p.etale
            }
            OmbreSakura { x: 6; y: 14; width: 636; height: 50; rayon: 20; flou: 12; force: .3; opacity: p.etale }

            // ── Sous le store : la caisse, les plats, la lampe ; tout descend d'un bloc ──
            Item {
                visible: p.vitrine > 0
                y: 40; width: 648; height: 239
                transform: Scale { yScale: p.vitrine }
                MouseArea { anchors.fill: parent; onWheel: e => rangee.rouler(e) }
                OmbreSakura { x: 2; y: 14; width: 644; height: 233; rayon: 22; flou: 12; force: .4 }
                Trace {
                    ShapePath {
                        fillColor: c.papier; strokeColor: PetalePanneaux.filet
                        PathSvg { path: "M.5 0V216.5Q.5 238.5 22.5 238.5H625.5Q647.5 238.5 647.5 216.5V0" }
                    }
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            y1: 19; y2: 157
                            GradientStop { position: 0; color: c.melange(PetalePanneaux.ambre, .24, c.papier) }
                            GradientStop { position: .45; color: c.melange(PetalePanneaux.ambre, .08, c.melange(c.doux, .6, c.papier)) }
                            GradientStop { position: 1; color: c.melange(c.papier, .86, "black") }
                        }
                        PathSvg { path: "M12 19H636V144Q636 157 623 157H25Q12 157 12 144Z" }
                    }
                    ShapePath {
                        strokeWidth: -1; fillColor: c.melange(PetalePanneaux.rose, .9, c.papier)
                        PathSvg { path: "M12 144.5H636Q636 157 623 157H25Q12 157 12 144.5Z" }
                    }
                }
                Rectangle { x: 12; y: 144; width: 624; height: 2; color: c.melange(c.accent, .55, c.papier) }
                Trace {                  // le bord du verre
                    ShapePath {
                        fillColor: "transparent"; strokeColor: c.melange(c.sec, .42, c.papier)
                        PathSvg { path: "M12 19V144Q12 157 25 157H623Q636 157 636 144V19" }
                    }
                }
            }

            Item {
                id: rangee
                visible: p.vitrine > 0
                x: -124 * p.premier; width: 648; height: 279
                Behavior on x { enabled: p.lanceur.anime && p.voisin; Glisse {} }
                property real cumul: 0
                function rouler(e) {     // la molette passe d'un macaron à l'autre
                    cumul += e.angleDelta.y || e.angleDelta.x
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    if (crans !== 0) p.choisir(p.lanceur.sel - crans)
                }

                Trace {                  // la lampe, sur le résultat choisi
                    visible: p.nombre > 0 && !p.repond
                    x: 124 * p.lanceur.sel; y: 59
                    opacity: .8 * p.part(p.tenue, .75, 1)
                    Behavior on x { enabled: p.lanceur.anime && p.tenue === 1; Glisse {} }
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            y1: 0; y2: 125
                            GradientStop { position: 0; color: Qt.alpha(c.creme, .62) }
                            GradientStop { position: 1; color: Qt.alpha(c.creme, .04) }
                        }
                        PathSvg { path: "M47 0H105L138 125H14Z" }
                    }
                }

                // Sept places qui tournent : une de chaque côté des cinq visibles, pour que la rangée glisse sans rien recréer
                Repeater {
                    id: places
                    model: 7
                    Item {
                        id: place
                        required property int index
                        readonly property int rang: p.premier - 1 + ((index - p.premier + 1) % 7 + 7) % 7
                        readonly property var resultat: p.lanceur.resultats[rang] ?? null
                        readonly property bool choisi: rang === p.lanceur.sel && !!resultat
                        readonly property bool vue: rang >= 0 && (rang < p.nombre || rang < 5)
                        property real hausse: choisi ? 1 : 0
                        Behavior on hausse { enabled: p.lanceur.anime && p.tenue === 1; Glisse {} }
                        readonly property bool eclaire: hausse > .5
                        property real pose: resultat ? 1 : 0
                        Behavior on pose { enabled: p.lanceur.anime && p.tenue === 1 && !!place.resultat; NumberAnimation { duration: 240 } }
                        readonly property real chute: Math.min(pose, p.part(p.tenue, .3 + (rang - p.premier) * .07, .68 + (rang - p.premier) * .07))
                        readonly property real plat: 165.5 - 15.5 * hausse
                        readonly property real ailleurs: Math.max(14 - x - rangee.x, x + rangee.x - 510, 0) / 60      // hors de la rangée : effacée
                        x: 14 + 124 * rang; width: 124; height: 279; z: choisi ? 1 : 0
                        visible: vue && ailleurs < 1; opacity: 1 - ailleurs

                        Item {           // le plat à pied ; vide, il y reste des miettes
                            visible: !p.repond
                            width: 124; height: 186
                            opacity: p.part(p.vitrine, .85, 1)
                            Trace { x: 62; y: 189; ShapePath { strokeWidth: -1; fillColor: "#47000000"; PathSvg { path: "M-31 0a31 3 0 0 1 62 0a31 3 0 0 1 -62 0Z" } } }
                            Trace {
                                x: 62; y: 186
                                transform: Scale { yScale: 1 + .82 * place.hausse }
                                ShapePath {
                                    strokeWidth: -1
                                    fillColor: place.eclaire ? c.melange(c.accent, .62, c.papier) : c.melange(c.sec, .34, c.papier)
                                    PathSvg { path: "M-5 -16C-4.5 -8 -7 -4 -21 0H21C7 -4 4.5 -8 5 -16Z" }
                                }
                            }
                            Trace {
                                x: 62; y: place.plat
                                ShapePath {
                                    strokeWidth: -1
                                    fillColor: place.eclaire ? c.melange(c.jour ? "white" : c.encre, .55, c.accent) : c.melange(c.sec, .62, c.papier)
                                    PathSvg { path: "M-49.5 0H49.5C48 5 39 7.5 29 7.5H-29C-39 7.5 -48 5 -49.5 0Z" }
                                }
                                ShapePath {
                                    strokeWidth: -1
                                    fillColor: place.eclaire ? c.melange(c.jour ? c.accent : c.encre, .7, "white") : c.melange(c.sec, .7, c.papier)
                                    PathSvg { path: "M-49 -1H49A1 1 0 0 1 49 1H-49A1 1 0 0 1 -49 -1Z" }
                                }
                                ShapePath {
                                    strokeWidth: -1; fillColor: place.resultat ? "transparent" : c.melange(c.macarons[Math.max(0, place.rang) % 5], .85, c.papier)
                                    PathSvg { path: "M-24 -2.6a1.4 1.4 0 1 1 .1 0ZM-17 -1.6a.9 .9 0 1 1 .1 0ZM-9 -3a1.6 1.6 0 1 1 .1 0ZM1 -1.7a1 1 0 1 1 .1 0ZM6 -2.4a1.3 1.3 0 1 1 .1 0ZM16 -1.6a.9 .9 0 1 1 .1 0ZM22 -2.2a1.2 1.2 0 1 1 .1 0Z" }
                                }
                            }
                        }
                        MacaronCatppuccin {
                            readonly property real tombe: 1 - p.poser(place.chute)
                            visible: place.chute > 0 && !p.repond
                            teintes: c; resultat: place.resultat
                            couleur: place.eclaire ? c.macarons[place.rang % 5] : c.melange(c.macarons[Math.max(0, place.rang) % 5], .8, c.papier)
                            x: 19; y: place.plat - 62.5 - (place.plat - 70) * tombe
                            transformOrigin: Item.Bottom; scale: .86 + .14 * place.hausse
                            // une seule image le temps du mouvement
                            layer.enabled: (place.chute < 1 && p.tenue < 1) || (place.hausse > 0 && place.hausse < 1); layer.smooth: true
                        }

                        Rectangle {      // son étiquette, éclairée avec lui
                            visible: !!place.resultat && !p.confirme
                            x: 3.5; y: 205 + 10 * (1 - p.montee); width: 117; height: 62; radius: 12
                            opacity: p.montee; color: c.doux
                            Rectangle { anchors.fill: parent; radius: 12; color: c.accent; opacity: place.hausse; visible: opacity > 0 }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                x: 4; width: 109
                                Mot {
                                    id: nom
                                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                                    text: (place.resultat?.titre ?? "").replace(/« /g, "«\u00a0").replace(/ ([»?!:])/g, "\u00a0$1"); wrapMode: Text.Wrap; maximumLineCount: 2; lineHeight: .92
                                    font.pixelSize: 14; font.weight: Font.ExtraBold; color: place.eclaire ? c.noir : c.encre
                                }
                                Mot {
                                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                                    text: (place.choisi ? p.aide(place.resultat) : "") || (place.resultat?.sous ?? ""); visible: text !== ""
                                    wrapMode: Text.Wrap; maximumLineCount: 3 - nom.lineCount; lineHeight: .95
                                    color: place.eclaire ? c.noir : c.sec
                                }
                            }
                        }
                        LanceurZone { id: zone; y: 60; width: 124; height: 207; enabled: !!place.resultat && !p.confirme; lanceur: p.lanceur; rang: place.rang }
                        Rectangle {      // la suppression à la souris, sur les résultats qui en ont une
                            objectName: "nc-spotlight-moins"
                            visible: !!place.resultat?.suppr && !p.confirme && (place.choisi || zone.containsMouse || zoneMoins.containsMouse)
                            x: 104; y: 200; width: 20; height: 20; radius: 10
                            color: zoneMoins.containsMouse ? c.danger : c.papier; border.width: 1; border.color: c.danger
                            Rectangle { anchors.centerIn: parent; width: 9; height: 2; radius: 1; color: zoneMoins.containsMouse ? c.papier : c.danger }
                            MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(place.rang) }
                        }
                    }
                }
            }

            Trace {                      // deux reflets sur le verre
                visible: p.vitrine > 0
                opacity: .055 * p.part(p.vitrine, .85, 1)
                ShapePath {
                    strokeWidth: -1; fillColor: "white"
                    PathSvg { path: "M65 197L174 59H225L116 197ZM129 197L238 59H250L141 197ZM444 197L553 59H633L524 197Z" }
                }
            }

            Item {                       // la réponse de l'aide, à la place des macarons
                visible: p.repond
                x: 30; y: 82; width: 588; height: 98
                opacity: p.montee
                Mot { objectName: "nc-spotlight-reponse"; width: parent.width; text: p.lanceur.titreReponse; font.pixelSize: 14; font.weight: Font.ExtraBold; color: c.trait }
                Flickable {
                    y: 20; width: parent.width; height: 78
                    contentHeight: texteReponse.implicitHeight; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; font.pixelSize: 13; color: c.encre; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.1 }
                }
            }

            // ── Le comptoir : la mousse, la saisie, les espaces, le store ; les macarons sortent de derrière lui ──
            Trace {
                ShapePath {
                    strokeWidth: -1; fillColor: c.papier
                    PathSvg { path: p.mousse + "V48Q647.5 62 633.5 62H14.5Q.5 62 .5 48Z" }
                }
                ShapePath { fillColor: "transparent"; strokeColor: PetalePanneaux.filet; PathSvg { path: p.mousse + "V45M.5 24V45" } }
                ShapePath { strokeWidth: -1; fillColor: c.accent; PathSvg { path: p.festons(0) } }
                ShapePath { strokeWidth: -1; fillColor: c.melange(c.accent, .34, c.papier); PathSvg { path: p.festons(1) } }
            }
            Rectangle { x: 9; y: 54; width: 630; height: 5; radius: 2.5; color: c.melange(c.accent, .72, "white") }
            Item {
                width: 648; height: 60
                opacity: p.part(p.etale, .4, .8)
                MouseArea { anchors.fill: parent; onWheel: e => rangee.rouler(e) }
                Ico { x: 20; y: 21; width: 20; height: 24; nom: "search"; taille: 19; color: c.trait }
                Rectangle { x: 45; y: 20; width: 2; height: 26; radius: 1; color: c.trait; visible: p.lanceur.actif && p.lanceur.q === "" }     // devant l'invite, pas dessus
                Item { id: saisie; x: 48; y: 16; width: onglets.x - x - 16; height: 34
                       Keys.onLeftPressed: e => p.glisser(e, -1)
                       Keys.onRightPressed: e => p.glisser(e, 1) }
                Row {
                    id: onglets
                    objectName: "nc-lanceur-onglets"
                    anchors.right: parent.right; anchors.rightMargin: 17; y: 21; spacing: 4
                    Repeater {
                        model: p.lanceur.espaces
                        Rectangle {
                            id: onglet
                            required property string modelData
                            readonly property bool actif: modelData === p.lanceur.espace
                            objectName: "nc-lanceur-onglet-" + modelData
                            width: nomOnglet.implicitWidth + 22; height: 24; radius: 12
                            color: actif || zoneOnglet.containsMouse ? PetalePanneaux.rose : "transparent"
                            Mot { id: nomOnglet; anchors.centerIn: parent; text: p.nomEspace(onglet.modelData); font.pixelSize: 13
                                  font.weight: onglet.actif ? Font.ExtraBold : Font.DemiBold; color: onglet.actif || zoneOnglet.containsMouse ? c.encre : c.sec }
                            MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                        }
                    }
                }
            }

            // ── À la place des étiquettes : rien trouvé, ou une suppression à confirmer ──
            Item {
                visible: p.vitrine > 0
                y: 205; width: 648; height: 62
                opacity: p.montee
                Repeater {               // il y en a d'autres, de ce côté
                    model: [[-1, "chevron_left", 1.5, p.premier > 0], [5, "chevron_right", 630.5, p.nombre > p.premier + 5]]
                    Ico {
                        id: suite
                        required property var modelData
                        x: modelData[2]; width: 16; height: 62; nom: modelData[1]; taille: 16; color: c.sec
                        visible: modelData[3] && !p.confirme
                        MouseArea { anchors.fill: parent; onClicked: p.choisir(p.premier + suite.modelData[0]) }
                    }
                }

                Column {
                    visible: p.rien
                    anchors.centerIn: parent; spacing: 3
                    Mot { width: 600; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 17; font.weight: Font.ExtraBold; color: c.encre
                          text: Reglages.t("Plus rien pour «\u00a0", "Nothing left for “") + p.lanceur.q + Reglages.t("\u00a0»", "”") }
                    Mot { width: 600; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 13
                          text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans les ", "Try another word, or press Tab to search ")
                                + p.nomEspace(p.lanceur.espaces[(p.lanceur.espaces.indexOf(p.lanceur.espace) + 1) % p.lanceur.espaces.length]).toLowerCase() + "." }
                }

                Rectangle {              // la suppression à confirmer prend toute la largeur
                    visible: p.confirme
                    x: 17.5; width: 613; height: 62; radius: 12
                    color: c.melange(c.danger, .16, c.papier); border.width: 1; border.color: c.danger
                    Mot {
                        objectName: "nc-spotlight-confirmation"
                        x: 18; width: choix.x - x - 14; height: 62; verticalAlignment: Text.AlignVCenter
                        text: p.confirme ? p.lanceur.resultats[p.lanceur.confirmer].suppr.libelle : ""
                        font.pixelSize: 14; font.weight: Font.ExtraBold; color: c.encre; wrapMode: Text.Wrap; maximumLineCount: 2
                    }
                    Row {
                        id: choix
                        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                        Bouton { text: Reglages.t("Annuler", "Cancel"); color: c.doux; encre: c.encre; onClic: p.lanceur.echap() }
                        Bouton { text: Reglages.t("Supprimer", "Delete"); color: c.danger; encre: c.papier; onClic: p.lanceur.valider(p.lanceur.confirmer, false) }
                    }
                }
            }
        }
    }
}
