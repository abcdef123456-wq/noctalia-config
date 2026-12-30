// Lanceur du thème Clair neutre, « la feuille » : une feuille blanche sort de la pilule et se déplie en accordéon, une ligne par
// résultat. Aucun trait : la ligne choisie est un pli qui avance, la lumière dessus, l'ombre dessous.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml (la ligne choisie dépasse la feuille de 4 px de chaque côté) ──
    readonly property int largeurVoulue: Math.ceil(508 * echelle)
    readonly property int hauteurVoulue: Math.ceil((58 + (ouverte ? 21 + bandeau + 44 * lignesVoulues : 0)) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: c.police, weight: Font.Medium, pixelSize: 20 })
    readonly property color encreInvite: c.sec
    readonly property Component curseur: Item { width: 3; Rectangle { x: 1; y: 2; width: 2; height: parent.height - 4; radius: 1; color: c.accent; visible: p.lanceur.actif && p.lanceur.q !== "" } }

    PaletteClairNeutre { id: c }
    readonly property real echelle: Math.min(1, (lanceur.place.width - 40) / 508, (lanceur.place.height - 24) / 299)

    // ── Résultats : une ligne de 44 px chacun, autant que le réglage en demande et que l'écran en montre ──
    readonly property int nombre: lanceur.resultats.length
    readonly property bool repond: lanceur.reponse !== ""
    readonly property int bandeau: repond ? Math.min(118, texteReponse.implicitHeight + 38) : rien ? 60 : 0      // au-dessus des lignes
    readonly property int rangs: Math.min(nombre, Math.max(5, lanceur.nbResultats), Math.max(1, Math.floor(((lanceur.place.height - 24) / echelle - 79 - bandeau) / 44)))
    property int lignesVoulues: 0        // gardées un instant quand une recherche n'a encore rien rendu
    property int premier: 0              // premier résultat montré, quand tous ne tiennent pas
    property bool voisin: false          // les lignes glissent d'une place ; plus loin, elles changent d'un coup
    function cadrer() {
        const place = Math.max(0, Math.min(nombre - rangs, Math.max(lanceur.sel - rangs + 1, Math.min(premier, lanceur.sel))))
        voisin = Math.abs(place - premier) === 1
        premier = place
    }
    onNombreChanged: cadrer()
    onRangsChanged: { cadrer(); suivre() }
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } }
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // ── La feuille : dépliée dès qu'il y a quelque chose à montrer, repliée quand la saisie est vide ──
    readonly property bool plein: nombre > 0 || repond
    property bool ouverte: false
    property bool rien: false            // « Rien pour… » : seulement si ça dure (une recherche de fichiers prend un instant)
    onPleinChanged: suivre()
    Component.onCompleted: { cadrer(); suivre() }
    function suivre() {
        if (plein) { rien = false; ouverte = true; lignesVoulues = rangs }
        else if (lanceur.q === "") { rien = false; ouverte = false }
    }
    Connections { target: p.lanceur; function onQChanged() { p.suivre() } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.lignesVoulues = 0; p.ouverte = true } }

    // ── Mouvement (330 ms) : la feuille s'élargit, puis chaque ligne se déplie à son tour ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(x) { return 1 - Math.pow(1 - x, 3) }
    component Glisse: NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
    readonly property real etale: doux(part(lanceur.avancement, 0, .5))
    property real tirage: ouverte ? 1 : 0
    Behavior on tirage { enabled: p.lanceur.anime; NumberAnimation { duration: 300 } }
    readonly property real deplie: Math.min(tirage, part(lanceur.avancement, .08, .83))
    property real lignes: lignesVoulues
    Behavior on lignes { enabled: p.lanceur.anime && p.deplie === 1; Glisse {} }
    // Où commence chaque ligne, et combien elle est dépliée (0 à 1) ; la première entrée est le bandeau, la dernière le bas
    readonly property var plis: {
        const l = [[0, doux(part(deplie, 0, .55))]], decalage = Math.min(.1, .45 / Math.max(1, lignesVoulues))
        let y = bandeau * l[0][1]
        for (let k = 0; k < 10; k++) {
            const v = Math.min(doux(part(deplie, k * decalage, k * decalage + .55)), part(lignes, k, k + 1))
            l.push([y, v])
            y += 44 * v
        }
        l.push([y, 0])
        return l
    }
    readonly property real tete: 5 * plis[0][1]                 // la pente sous le champ
    readonly property real bas: 58 + tete + plis[11][0] + 16 * plis[0][1]
    readonly property real avance: part(deplie, .6, 1)          // la ligne choisie avance à la fin

    readonly property bool confirme: lanceur.confirmer >= 0 && !!lanceur.resultats[lanceur.confirmer]?.suppr
    // Ce que fait Entrée quand ce n'est pas « ouvrir » (« ↵ installer »), ou un état (« déjà installé »)
    function aide(resultat) { const a = (resultat?.aide || "↵").split(" · ")[0].trim(); return a === "↵" ? "" : a }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: c.police; font.pixelSize: 13
        color: c.sec; elide: Text.ElideRight
    }
    component Trace: Shape { preferredRendererType: Shape.CurveRenderer }
    component Etiquette: Rectangle {         // un petit papier posé sur la feuille
        radius: 8; color: c.blanc
        Rectangle { z: -1; x: .5; y: 1.5; width: parent.width; height: parent.height; radius: 8; color: Qt.alpha(c.teinte, .17) }
        Rectangle { z: -2; x: -.5; y: 1; width: parent.width + 2; height: parent.height + 2; radius: 9; color: Qt.alpha(c.teinte, .07) }
        Rectangle { anchors.fill: parent; radius: 8; color: parent.color }
    }
    component Bouton: Etiquette {
        id: bouton
        property alias text: libelle.text
        property alias encre: libelle.color
        signal clic
        width: libelle.implicitWidth + 24; height: 28
        Mot { id: libelle; anchors.centerIn: parent; font.pixelSize: 13; font.weight: Font.DemiBold; color: c.encre }
        MouseArea { anchors.fill: parent; onClicked: bouton.clic() }
    }

    Item {
        x: 4 * p.echelle; width: 500; height: 299
        scale: p.echelle; transformOrigin: Item.TopLeft

        Item {
            id: feuille
            readonly property int fin: Math.round(p.hauteurVoulue / p.echelle)
            width: 500; height: fin
            transform: Scale {
                origin.x: 250
                xScale: p.lanceur.largeurPilule / p.echelle / 500 * (1 - p.etale) + p.etale
                yScale: p.lanceur.hauteurPilule / p.echelle / 58 * (1 - p.etale) + p.etale
            }
            // Ses ombres, dessinées une fois : celle de la feuille repliée, celle de cinq lignes, qui s'étire avec la feuille
            OmbreSakura { x: 4; y: 7; width: 492; height: 56; rayon: 14; flou: 14; force: .26; opacity: 1 - p.part(p.bas, 58, 140); visible: opacity > 0 }
            Item {
                visible: p.bas > 58
                opacity: p.part(p.bas, 58, 140)
                transform: Scale { yScale: p.bas / 299 }
                OmbreSakura { x: 1; y: 2; width: 500; height: 299; rayon: 14; flou: 5; force: .30 }
                OmbreSakura { x: 6; y: 18; width: 492; height: 299; rayon: 14; flou: 34; force: .26 }
            }

            // ── Le papier ──
            Rectangle { y: p.bas - 40; width: 500; height: 40; radius: 14; color: p.rien ? c.papier : c.ombre(.045) }
            Rectangle {
                y: 57; width: 500; height: feuille.fin - 73; visible: p.deplie > 0; color: p.rien ? c.papier : c.ombre(.045)
                transform: Scale { yScale: Math.max(0, p.bas - 73) / Math.max(1, feuille.fin - 73) }
            }
            Repeater {                   // pendant le mouvement : une pente à la lumière, une pente à l'ombre
                model: 10
                Rectangle {
                    required property int index
                    readonly property var pli: p.plis[index + 1]
                    visible: pli[1] > 0 && pli[1] < 1
                    y: 58 + p.tete + pli[0]; width: 500; height: 44
                    color: index % 2 ? c.teinte : c.blanc; opacity: (1 - pli[1]) * (index % 2 ? .24 : .8)
                    transform: Scale { yScale: pli[1] }
                }
            }
            Rectangle {                  // l'ombre du pli, sous le champ
                visible: p.deplie > 0 && !p.rien
                y: 58; width: 500; height: Math.min(40, feuille.fin - 74); opacity: p.plis[0][1]
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(c.teinte, .13) }
                    GradientStop { position: .35; color: Qt.alpha(c.teinte, .045) }
                    GradientStop { position: 1; color: Qt.alpha(c.teinte, 0) }
                }
            }
            Rectangle {
                width: 500; height: 58; radius: 14
                gradient: Gradient { GradientStop { position: 0; color: c.lumiere(.9) } GradientStop { position: 1; color: c.papier } }
            }
            Rectangle { y: 38; width: 500; height: 20; visible: p.bas > 72; gradient: Gradient {
                GradientStop { position: 0; color: c.melange(c.papier, .66, c.lumiere(.9)) } GradientStop { position: 1; color: c.papier } } }
            MouseArea { width: 500; height: feuille.fin; onWheel: e => liste.rouler(e) }

            // ── La réponse de l'aide, ou « Rien pour… » ──
            Item {
                y: 58 + p.tete; width: 500; height: p.bandeau; visible: p.bandeau > 0; opacity: p.avance
                Column {
                    visible: p.rien
                    x: 54; y: 6; width: 420; spacing: 4
                    Mot { width: 420; text: Reglages.t("Rien pour «\u00a0", "Nothing for “") + p.lanceur.q + Reglages.t("\u00a0»", "”"); font.pixelSize: 15; font.weight: Font.DemiBold; color: c.encre }
                    Mot { width: 420; text: Reglages.t("Tab pour chercher dans les ", "Tab to search ")
                                + p.nomEspace(p.lanceur.espaces[(p.lanceur.espaces.indexOf(p.lanceur.espace) + 1) % p.lanceur.espaces.length]).toLowerCase() + "." }
                }
                Mot { objectName: "nc-spotlight-reponse"; visible: p.repond; x: 20; y: 8; width: 460; text: p.lanceur.titreReponse; font.pixelSize: 14; font.weight: Font.DemiBold; color: c.accent }
                Flickable {
                    visible: p.repond
                    x: 20; y: 29; width: 460; height: parent.height - 35
                    contentHeight: texteReponse.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                    Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; font.pixelSize: 13; color: c.encre; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.15 }
                }
            }

            // ── La ligne choisie : un pli blanc, un peu plus large que la feuille ──
            Item {
                id: pli
                visible: p.nombre > 0 && p.avance > 0
                y: 63 + p.bandeau + 44 * (p.lanceur.sel - p.premier); opacity: p.avance
                Behavior on y { enabled: p.lanceur.anime && p.deplie === 1; Glisse {} }
                Rectangle {              // l'ombre qu'il porte ; elle s'arrête au bas de la feuille
                    y: 48; width: 500; height: p.lanceur.sel - p.premier >= p.lignesVoulues - 1 ? 11 : 26
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.alpha(c.teinte, .17) }
                        GradientStop { position: .4; color: Qt.alpha(c.teinte, .06) }
                        GradientStop { position: 1; color: Qt.alpha(c.teinte, 0) }
                    }
                }
                Trace {
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient { y1: -5; y2: 0; GradientStop { position: 0; color: c.lumiere(.2) } GradientStop { position: 1; color: c.lumiere(1) } }
                        PathSvg { path: "M0 -5H500L502.6 -2.2Q504 0 504 3H-4Q-4 0 -2.6 -2.2Z" }
                    }
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient { y1: 44; y2: 49; GradientStop { position: 0; color: c.ombre(.20) } GradientStop { position: 1; color: c.ombre(.13) } }
                        PathSvg { path: "M-4 40H504V43.5Q504 45.6 502.6 46.8L500 49H0L-2.6 46.8Q-4 45.6 -4 43.5Z" }
                    }
                }
                Rectangle {
                    x: -4; width: 508; height: 44
                    gradient: Gradient { GradientStop { position: 0; color: c.lumiere(1) } GradientStop { position: 1; color: c.lumiere(.35) } }
                }
            }

            // ── Les lignes ──
            Item {
                id: liste
                y: 58 + p.tete - 44 * p.premier; width: 500
                visible: p.deplie > 0
                Behavior on y { enabled: p.lanceur.anime && p.voisin && p.deplie === 1; Glisse {} }
                property real cumul: 0
                function rouler(e) {     // la molette passe d'une ligne à l'autre
                    cumul += e.angleDelta.y || e.angleDelta.x
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    if (crans !== 0) p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
                }
                // Douze lignes qui tournent : une de chaque côté des dix possibles, pour glisser sans rien recréer
                Repeater {
                    model: 12
                    Item {
                        id: ligne
                        required property int index
                        readonly property int rang: p.premier - 1 + ((index - p.premier + 1) % 12 + 12) % 12
                        readonly property int k: rang - p.premier                       // place dans la feuille
                        readonly property var resultat: p.lanceur.resultats[rang] ?? null
                        readonly property bool choisi: rang === p.lanceur.sel && !!resultat
                        readonly property bool aConfirmer: p.confirme && rang === p.lanceur.confirmer
                        readonly property var pli: k >= 0 && k < 10 ? p.plis[k + 1] : [p.bandeau + 44 * k, 1]
                        readonly property real place: y + liste.y - 58 - p.tete - p.bandeau
                        readonly property real ailleurs: Math.max(-place, place - 44 * (p.lignesVoulues - 1), 0) / 30      // hors de la feuille : effacée
                        readonly property string etat: p.aide(resultat)
                        y: 44 * p.premier + pli[0] - 22 * (1 - pli[1]); width: 500; height: 44
                        visible: !!resultat && opacity > 0
                        opacity: Math.min(1 - ailleurs, p.part(pli[1], .5, 1))

                        Image {
                            id: icone
                            x: 19; y: 11; width: 22; height: 22
                            source: (ligne.resultat?.icone || "").toLowerCase().endsWith(".jxl") ? "" : (ligne.resultat?.icone || "")
                            sourceSize: Qt.size(44, 44); visible: status === Image.Ready
                        }
                        Ico { x: 15; width: 30; height: 44; visible: !!ligne.resultat && !icone.visible && !ligne.resultat.emoji
                              nom: ligne.resultat?.glyphe || "search"; taille: 21; color: ligne.choisi ? c.accent : c.sec }
                        Text { objectName: "nc-spotlight-emoji"; x: 15; width: 30; height: 44; visible: !!ligne.resultat?.emoji; text: ligne.resultat?.emoji || ""
                               textFormat: Text.PlainText; font.pixelSize: 19; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        Mot {
                            id: nom
                            objectName: ligne.aConfirmer ? "nc-spotlight-confirmation" : ""
                            x: 54; height: 44; verticalAlignment: Text.AlignVCenter
                            width: ligne.aConfirmer ? choix.x - x - 12 : Math.min(implicitWidth, sous.text === "" ? droite.x - x - 12 : 260)
                            text: ligne.aConfirmer ? ligne.resultat.suppr.libelle : ligne.resultat?.titre ?? ""
                            font.pixelSize: ligne.aConfirmer ? 14 : 15; font.weight: ligne.choisi ? Font.DemiBold : Font.Medium; color: c.encre
                        }
                        Mot {
                            id: sous
                            x: Math.max(162, nom.x + nom.width + 14); width: Math.max(0, droite.x - x - 12); height: 44; verticalAlignment: Text.AlignVCenter
                            visible: !ligne.aConfirmer
                            text: ligne.resultat?.sous ?? ""; color: ligne.choisi ? c.melange(c.encre, .4, c.sec) : c.sec
                        }
                        LanceurZone { id: zone; x: -4; width: 508; height: 44; enabled: !!ligne.resultat && !p.confirme && ligne.ailleurs < .5; lanceur: p.lanceur; rang: ligne.rang }
                        Row {            // ce que fait Entrée, et la suppression à la souris sur les résultats qui en ont une
                            id: droite
                            visible: !ligne.aConfirmer
                            x: 480 - width; height: 44; spacing: 8
                            Mot { height: 44; verticalAlignment: Text.AlignVCenter; visible: ligne.choisi && ligne.etat !== ""; text: ligne.etat; font.pixelSize: 12 }
                            Ico { height: 44; width: 18; visible: ligne.choisi && ligne.etat === ""; nom: "keyboard_return"; taille: 17; color: c.sec }
                            Rectangle {
                                objectName: "nc-spotlight-moins"
                                visible: !!ligne.resultat?.suppr && !p.confirme && (ligne.choisi || zone.containsMouse || zoneMoins.containsMouse)
                                y: 12; width: 20; height: 20; radius: 10; color: zoneMoins.containsMouse ? c.danger : Qt.alpha(c.danger, .12)
                                Rectangle { anchors.centerIn: parent; width: 9; height: 2; radius: 1; color: zoneMoins.containsMouse ? c.papier : c.danger }
                                MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(ligne.rang) }
                            }
                        }
                        Row {
                            id: choix
                            visible: ligne.aConfirmer
                            x: 484 - width; y: 8; spacing: 8
                            Bouton { text: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                            Bouton { text: Reglages.t("Supprimer", "Delete"); color: c.danger; encre: c.papier; onClic: p.lanceur.valider(p.lanceur.confirmer, false) }
                        }
                    }
                }
            }

            // ── Le champ, et les espaces ; celui qu'on a choisi est une étiquette posée sur la feuille ──
            Item {
                width: 500; height: 58
                opacity: p.part(p.etale, .4, .85)
                Ico { x: 18; y: 17; width: 24; height: 24; nom: "search"; taille: 20; color: c.sec }
                Rectangle { x: 50; y: 18; width: 2; height: 22; radius: 1; color: c.accent; visible: p.lanceur.actif && p.lanceur.q === "" }     // devant l'invite, pas dessus
                Item { id: saisie; x: 54; y: 12; width: onglets.x - x - 12; height: 34 }
                Row {
                    id: onglets
                    objectName: "nc-lanceur-onglets"
                    anchors.right: parent.right; anchors.rightMargin: 14; y: 16
                    Repeater {
                        model: p.lanceur.espaces
                        Item {
                            id: onglet
                            required property string modelData
                            readonly property bool actif: modelData === p.lanceur.espace
                            objectName: "nc-lanceur-onglet-" + modelData
                            width: nomOnglet.implicitWidth + 16; height: 26
                            Etiquette { anchors.fill: parent; visible: opacity > 0; opacity: onglet.actif ? 1 : 0; Behavior on opacity { enabled: p.lanceur.anime; NumberAnimation { duration: 120 } } }
                            Mot { id: nomOnglet; anchors.centerIn: parent; text: p.nomEspace(onglet.modelData)
                                  font.weight: onglet.actif ? Font.DemiBold : Font.Normal; color: onglet.actif || zoneOnglet.containsMouse ? c.encre : c.sec }
                            MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                        }
                    }
                }
            }
        }
    }
}
