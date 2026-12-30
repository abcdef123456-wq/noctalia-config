// Lanceur du thème Kanagawa, « La Grande Vague » : la vague de Hokusai porte le résultat choisi au bout de son écume, et
// découvre le Fuji quand elle descend ; sans résultat, la mer est calme.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes
import Quickshell
import "EstampeKanagawa.js" as Estampe

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(680 * echelle)
    readonly property int hauteurVoulue: Math.ceil(350 * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: police, weight: Font.DemiBold, pixelSize: 17 })
    readonly property color encreInvite: sec
    readonly property Component curseur: Item {
        width: 1.5; visible: p.lanceur.actif && p.lanceur.q !== ""
        Rectangle { y: 3; width: 1.5; height: parent.height - 6; color: p.accent }
    }

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property string police: Qt.fontFamilies().includes("NC Mincho") ? "NC Mincho" : PetalePanneaux.titre
    readonly property var bois: Estampe.encres({ papier: papier, encre: encre, eau: PetalePanneaux.sarcelle, rouge: PetalePanneaux.danger,
                                                 bois: PetalePanneaux.ambre, accent: accent, filet: PetalePanneaux.filet })
    readonly property color accentTexte: surCiel(4.5)
    readonly property color accentIcone: surCiel(3)
    function surCiel(seuil) { return Estampe.contraste(accent, bois.ciel[1]) >= seuil && Estampe.contraste(accent, bois.ciel[2]) >= seuil ? accent : encre }
    readonly property color nuit: bois.nuit  // ce qui s'écrit sur l'écume
    readonly property color surDanger: Estampe.encreSur(PetalePanneaux.danger, bois.nuit, bois.ecume)

    // ── Taille : une feuille de 650 × 320 et son ombre, moins sur un petit écran ; cinq rangs, les suivants défilent ──
    readonly property real echelle: Math.min(1, (lanceur.place.width - 12) / 680, lanceur.place.height / 350)
    readonly property real k: 650 / 1060     // la feuille de l'estampe fait 1060 de large
    readonly property int pas: 40
    readonly property int rangs: 5

    // ── Résultats ──
    readonly property int nombre: lanceur.resultats.length
    readonly property int rangsReponse: lanceur.reponse === "" ? 0 : Math.min(rangs - Math.min(2, nombre), Math.ceil((texteReponse.implicitHeight + 34) / pas))
    readonly property int rangsListe: rangs - rangsReponse
    property int premier: 0                  // premier résultat montré, quand tous ne tiennent pas
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - rangsListe, Math.max(lanceur.sel - rangsListe + 1, Math.min(premier, lanceur.sel))))
    }
    onNombreChanged: { cadrer(); suivreMer() }
    onRangsListeChanged: cadrer()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } }
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // ── La mer : la vague se lève au premier résultat, retombe quand il n'y a plus rien ──
    property bool levee: false
    property bool rien: false                // « Rien pour… » : seulement si ça dure (une recherche de fichiers prend un instant)
    Component.onCompleted: { cadrer(); suivreMer() }
    function suivreMer() {
        if (nombre > 0) { rien = false; levee = true }
        else if (lanceur.q === "" || lanceur.reponse !== "") { rien = false; levee = false }
    }
    Connections { target: p.lanceur; function onQChanged() { p.suivreMer() } function onReponseChanged() { p.suivreMer() } }
    Timer { interval: 250; running: p.nombre === 0 && p.lanceur.reponse === "" && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.levee = false } }

    // ── Mouvement (ms de la maquette) : la pilule s'étale, la vague monte, son écume atteint le résultat ; à rebours à la fermeture ──
    component Glisse: NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    function phase(v, debut, fin) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, (v - debut) / (fin - debut))), 3) }
    readonly property real etale: phase(lanceur.avancement, 0, .5)
    readonly property real tete: phase(lanceur.avancement, .24, .6)
    property real montee: levee && lame.status === Image.Ready ? 1 : 0        // la vague est prête 30 ms après l'ouverture
    Behavior on montee { enabled: p.lanceur.anime; NumberAnimation { duration: 290 } }
    readonly property real maree: Math.min(montee, lanceur.avancement / .85)
    readonly property real houle: phase(maree, 0, 1)
    readonly property real griffe: phase(maree, .5, 1)
    property real brume: levee ? 1 : 0       // du Fuji de la mer calme à celui de la vague, l'un après l'autre
    Behavior on brume { enabled: p.lanceur.anime && p.lanceur.avancement > 0; NumberAnimation { duration: 290 } }
    property real rangVague: rangsReponse + Math.max(0, lanceur.sel - premier)
    Behavior on rangVague { enabled: p.lanceur.anime && p.montee > 0; Glisse {} }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: p.police; font.weight: Font.DemiBold; font.pixelSize: 12
        color: p.sec; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    readonly property real finesse: (QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio) * echelle
    // Une planche gravée une seule fois, à la finesse de l'écran ; x, y et l'opacité bougent, jamais le dessin
    component Planche: Image {
        sourceSize: Qt.size(Math.round(width * p.finesse), Math.round(height * p.finesse))
    }

    component Repere: Rectangle {            // où l'on en est, quand tout ne tient pas
        id: repere
        property real part: 1
        property real debut: 0
        visible: part < 1
        width: 2; radius: 1; color: p.bois.filet
        Rectangle { width: 2; radius: 1; color: p.accent; height: parent.height * repere.part; y: parent.height * repere.debut }
    }

    Item {
        width: 680; height: 350
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── La feuille : ciel, filet et ombre ──
        Planche {
            width: 680; height: 350
            source: Estampe.image(680, 350, Estampe.ombre(15, 9, 650, 320, 10) + Estampe.degrade("c", [[0, p.bois.ciel[0]], [.22, p.bois.ciel[1]], [.62, p.bois.ciel[2]], [.87, p.bois.ciel[3]]], 0, 320)
                + `<g transform="translate(15 0)"><path d="${Estampe.cadre(650, 320, 10, 1)}" fill="url(#c)" stroke="${p.bois.filet}"/></g>`)
            transform: Scale { origin.x: 340; xScale: (feuille.width + 30) / 680; yScale: feuille.height / 320 }
        }
        Item {
            id: feuille
            width: p.lanceur.largeurPilule / p.echelle * (1 - p.etale) + 650 * p.etale
            height: p.lanceur.hauteurPilule / p.echelle * (1 - p.etale) + 320 * p.etale
            x: (680 - width) / 2
            clip: true
            Item {
                x: 15 - feuille.x; width: 650; height: 320
                MouseArea { anchors.fill: parent }     // un clic sur la feuille ne ferme pas le lanceur
                Planche {                    // derrière la vague : le Fuji dans la brume, la mer
                    visible: opacity > 0; opacity: (p.brume - .35) / .65
                    width: 650; height: 320
                    source: Estampe.image(1060, 520, Estampe.fuji(p.bois, "f", 180, 116, .42, 505) + Estampe.trace(Estampe.nappe(460, 1060, 520, 16), p.bois.moyen)
                        + Estampe.trace(Estampe.meches(460, 515, 1060), p.bois.clair, 'opacity=".55"'))
                }
                Planche {                    // mer calme : le Fuji entier et son reflet
                    visible: opacity > 0; opacity: 1 - 2.2 * p.brume
                    y: 60 * (1 - p.phase(p.lanceur.avancement, 0, .85))
                    width: 650; height: 320
                    readonly property int pied: 178 + (420 - 122) / .5
                    source: Estampe.image(1060, 520, Estampe.fuji(p.bois, "f", 250, 122, .5, 0, pied + 5) + Estampe.trace(Estampe.nappe(420, 1060, 520, 16), p.bois.moyen)
                        + '<g opacity=".62" transform="translate(0 420) scale(1 -.33) translate(0 -420)">' + Estampe.fuji(p.bois, "r", 250, 122, .5, 0, pied) + "</g>"
                        + Estampe.trace(Estampe.meches(420, 512, 1060), p.bois.moyen) + Estampe.trace(Estampe.meches(426, 512, 460), p.bois.clair, 'opacity=".32" transform="translate(590 0)"')
                        + `<path d="M0 420H1060" stroke="${p.bois.ecume}" stroke-width="1.6" opacity=".7"/>`)
                }
                Item {                       // l'écume sous le résultat choisi : elle sort de la griffe de la vague
                    x: 265; y: 73 + p.rangVague * p.pas; width: 385; height: 45
                    visible: p.griffe > 0 && p.nombre > 0
                    clip: true
                    Repeater {
                        model: [p.bois.ecume, String(PetalePanneaux.danger)]        // la seconde pour une suppression à confirmer
                        Planche {
                            required property var modelData
                            required property int index
                            visible: index === (p.lanceur.confirmer >= 0 ? 1 : 0)
                            x: 24 - 345 * (1 - p.griffe); width: 345; height: 45
                            source: Estampe.image(560, 73, Estampe.trace(Estampe.nuage(556, 65, 3), modelData), -2, -2)
                        }
                    }
                }
                Item {                       // coupée juste au-dessus des coins ronds : la houle passe devant
                    visible: p.houle > 0
                    width: 650; height: 310; clip: true
                    Planche {
                        id: lame
                        readonly property real c: .45       // taille montrée ; sa griffe, à 216 du haut, touche le rang choisi
                        x: -5 - 75 * (1 - p.houle)
                        y: -5 + p.rangVague * p.pas + 200 * (1 - p.houle)
                        width: 360; height: 330
                        source: Estampe.image(width / c, height / c, Estampe.vague(p.bois))
                    }
                }
                Planche {
                    visible: p.houle > 0
                    y: 40 * (1 - p.houle)
                    width: 650; height: 320
                    source: Estampe.image(1060, 520, Estampe.houle(p.bois, 1060, 520, 16))
                }
            }
        }
        Shape {                              // le filet repasse devant la vague
            x: 15; width: 650; height: 320
            opacity: p.etale === 1 ? 1 : 0
            preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: "transparent"; strokeColor: p.bois.filet; strokeWidth: 1; PathSvg { path: Estampe.cadre(650, 320, 10, 1) } }
        }

        Item {
            x: 15; width: 650; height: 320
            opacity: p.tete

            // ── Le cadre à double filet où Hokusai écrivait ses titres ──
            Rectangle {
                x: 342; y: 14; width: 286; height: 32
                color: p.papier; border.width: 1.5; border.color: p.encre
                Rectangle { anchors.fill: parent; anchors.margins: 3; color: "transparent"; border.width: 1; border.color: p.encre }
                Ico { x: 11; height: parent.height; nom: "waves"; taille: 16; color: p.accent }
                Rectangle { x: 31; y: 7; width: 1.5; height: 18; color: p.accent; visible: p.lanceur.actif && p.lanceur.q === "" }      // devant l'invite, pas dessus
                Item { id: saisie; x: 34; y: 4; width: 242; height: 24 }
            }
            Row {
                objectName: "nc-lanceur-onglets"
                x: 343; y: 51; spacing: 18
                Repeater {
                    model: p.lanceur.espaces
                    Mot {
                        id: onglet
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        height: 17; text: p.nomEspace(modelData)
                        color: actif || zoneOnglet.containsMouse ? p.encre : p.sec
                        Rectangle { visible: onglet.actif; y: 16; width: parent.width; height: 1.5; color: p.encre }
                        MouseArea { id: zoneOnglet; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                    }
                }
            }

            // ── Rien trouvé ──
            Column {
                visible: p.rien
                x: 342; y: 92; width: 286; spacing: 5
                Mot { width: parent.width; text: Reglages.t("Rien pour «\u00a0", "Nothing for “") + p.lanceur.q + Reglages.t("\u00a0»", "”"); font.pixelSize: 18; color: p.encre }
                Mot {
                    width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 13
                    text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans les ", "Try another word, or press Tab to search ") + p.nomEspace(p.suivant).toLowerCase() + "."
                }
            }

            // ── La réponse de l'aide ──
            Item {
                visible: p.lanceur.reponse !== ""
                x: 342; y: 78; width: 286; height: p.rangsReponse * p.pas - 8
                Mot { objectName: "nc-spotlight-reponse"; width: parent.width; height: 20; text: p.lanceur.titreReponse; font.pixelSize: 14; color: p.accentTexte }
                Flickable {
                    id: defilement
                    y: 23; width: 280; height: Math.floor((parent.height - 27) / 17) * 17      // des lignes entières
                    contentHeight: texteReponse.implicitHeight; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; font.pixelSize: 13; color: p.encre; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeightMode: Text.FixedHeight; lineHeight: 17 }
                }
                Repere { x: 294; y: 23; height: defilement.height; part: defilement.visibleArea.heightRatio; debut: defilement.visibleArea.yPosition }
            }
        }

        // ── Les résultats ──
        Item {
            x: 15 + 342; y: 74 + p.rangsReponse * p.pas; width: 296; height: p.rangsListe * p.pas
            clip: p.nombre > p.rangsListe
            MouseArea {                      // la molette, quand la liste déborde
                property real cumul: 0
                anchors.fill: parent; acceptedButtons: Qt.NoButton
                enabled: p.nombre > p.rangsListe
                onWheel: e => {
                    cumul += e.angleDelta.y
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
                }
            }
            Item {
                y: -p.premier * p.pas
                Behavior on y { enabled: p.lanceur.anime; Glisse {} }
                Repeater {
                    model: p.lanceur.resultats
                    Item {
                        id: rangee
                        required property var modelData
                        required property int index
                        readonly property bool choisi: index === p.lanceur.sel
                        readonly property bool confirme: index === p.lanceur.confirmer
                        readonly property int marge: confirme ? 6 : 37
                        readonly property color ton: confirme ? p.surDanger : p.nuit
                        y: index * p.pas; width: 284; height: p.pas
                        opacity: p.phase(p.lanceur.avancement, .3 + .06 * Math.min(5, index), .62 + .06 * Math.min(5, index))
                        Image {
                            id: icone
                            x: 6; y: 10; width: 20; height: 20
                            source: (rangee.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (rangee.modelData.icone || "")
                            sourceSize: Qt.size(40, 40); visible: status === Image.Ready && !rangee.confirme
                        }
                        Ico { x: 6; width: 20; height: p.pas; visible: !icone.visible && !rangee.modelData.emoji && !rangee.confirme; nom: rangee.modelData.glyphe || "search"; taille: 19
                              color: rangee.choisi ? rangee.ton : p.accentIcone }
                        Text { objectName: "nc-spotlight-emoji"; textFormat: Text.PlainText; x: 6; width: 20; height: p.pas; visible: !!rangee.modelData.emoji && !rangee.confirme; text: rangee.modelData.emoji || ""
                               font.pixelSize: 17; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        Mot {
                            objectName: rangee.confirme ? "nc-spotlight-confirmation" : ""
                            x: rangee.marge; y: sous.visible ? 3 : 0; width: (moins.visible ? moins.x - 6 : 272) - x; height: sous.visible ? 20 : p.pas
                            text: rangee.confirme ? rangee.modelData.suppr.libelle : rangee.modelData.titre
                            font.pixelSize: 14; color: rangee.choisi ? rangee.ton : p.encre
                        }
                        Mot {
                            id: sous
                            visible: text !== ""
                            x: rangee.marge; y: 20; width: (moins.visible ? moins.x - 6 : 272) - x; height: 17
                            text: rangee.confirme ? Reglages.t("Entrée pour supprimer, Échap pour annuler", "Enter to delete, Esc to cancel") : rangee.modelData.sous || ""
                            color: rangee.choisi ? rangee.ton : p.sec
                        }
                        LanceurZone { id: zone; anchors.fill: parent; lanceur: p.lanceur; rang: rangee.index }
                        Ico {                // la suppression à la souris, sur les résultats qui en ont une
                            id: moins
                            objectName: "nc-spotlight-moins"
                            visible: !!rangee.modelData.suppr && !rangee.confirme && (rangee.choisi || zone.containsMouse || zoneMoins.containsMouse)
                            x: 246; width: 24; height: p.pas; nom: "delete"; taille: 17
                            color: rangee.choisi ? rangee.ton : p.sec
                            MouseArea { id: zoneMoins; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(rangee.index) }
                        }
                    }
                }
            }
        }
        Repere {
            x: 15 + 636; y: 82 + p.rangsReponse * p.pas; height: p.rangsListe * p.pas - 16; opacity: p.tete
            part: p.rangsListe / Math.max(1, p.nombre); debut: p.premier / Math.max(1, p.nombre)
        }
    }
}
