// Lanceur du thème Pluie verte, « L'averse » : la pilule descend en cadre, la pluie tombe et s'arrête sur les mots, en
// escalier. Le mot choisi double de taille, la pluie s'éclaire au-dessus de lui ; ce que rien n'arrête goutte sous le cadre.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import Quickshell
import "AversePluieVerte.js" as Averse

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(largeur * echelle)
    readonly property int hauteurVoulue: Math.ceil((tete + voulue + 5) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: PetalePanneaux.mono, weight: Font.Medium, pixelSize: 24 })
    readonly property color encreInvite: Qt.tint(papier, Qt.alpha(sec, .8))
    readonly property Component curseur: Item {
        visible: p.lanceur.actif
        Rectangle { x: 1; y: parent.height - 3; width: 13; height: 2; color: p.accent }
    }

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property color danger: PetalePanneaux.danger

    // ── Taille : 44 colonnes d'une lettre de 24 px, moins sur un petit écran ──
    readonly property real lettre: 14.4
    readonly property real largeur: 44 * lettre
    readonly property int tete: 50
    readonly property int pas: 38                // un mot
    readonly property int grandi: 47             // ce que le mot choisi prend en plus
    readonly property real echelle: Math.min(1, (lanceur.place.width - 12) / largeur, lanceur.place.height / 350)
    readonly property real finesse: (QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio) * echelle
    function pose(v) { return Math.round(v * finesse) / finesse }        // un filet fait toujours le même nombre de pixels

    // ── Résultats : au plus SPOTLIGHT_RESULTATS mots à la fois, trois sous une réponse d'aide ──
    readonly property int nombre: lanceur.resultats.length
    readonly property bool repond: lanceur.reponse !== ""
    readonly property int rangs: Math.min(nombre, repond ? 3 : Math.max(5, lanceur.nbResultats),
                                          Math.floor((lanceur.place.height / echelle - tete - 104 - decalage) / pas))
    readonly property int hauteurReponse: repond ? Math.min(texteReponse.implicitHeight, nombre > 0 ? 90 : 216) : 0
    readonly property int decalage: repond ? 40 + hauteurReponse : 0      // la réponse, au-dessus des mots
    property int premier: 0
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - rangs, Math.max(lanceur.sel - rangs + 1, Math.min(premier, lanceur.sel))))
    }
    onRangsChanged: cadrer()
    onNombreChanged: { cadrer(); suivre() }
    onRepondChanged: suivre()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } function onQChanged() { p.suivre() } }
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // « Rien pour… » : seulement si ça dure (une recherche de fichiers prend un instant) ; d'ici là, le cadre garde sa place
    property bool rien: false
    property bool ouvert: false
    function suivre() {
        if (nombre > 0 || repond) { rien = false; ouvert = true }
        else if (lanceur.q === "") { rien = false; ouvert = false }
    }
    Timer { interval: 250; running: p.nombre === 0 && !p.repond && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.ouvert = true } }
    property int voulue: 0                       // hauteur sous la tête
    Binding on voulue {
        when: p.rien || p.nombre > 0 || p.repond || !p.ouvert
        value: !p.ouvert ? 0 : p.rien ? 157 : p.decalage + (p.nombre > 0 ? 52 + p.rangs * p.pas + p.grandi : 0)
        restoreMode: Binding.RestoreNone
    }

    // ── Les mots : la place de chacun, son texte coupé à la lettre (la police a des lettres de même largeur) ──
    function coupe(t, n) { return t.length > n ? t.slice(0, Math.max(0, n - 1)).replace(/ +$/, "") + "…" : t }
    function colonne(r) { return Math.round(14 - (rangs > 5 ? 12 * r / (rangs - 1) : 3 * r)) }
    function base(r) {                           // la ligne où il est écrit
        const s = lanceur.sel - premier
        return decalage + 32 + r * pas + (r > s ? grandi : 0) + (r === s ? 51 : 27)
    }
    function mot(i) {                            // ce que montre le résultat i
        const c = lanceur.resultats[i] ?? {}, r = i - premier, choisi = i === lanceur.sel, confirme = i === lanceur.confirmer
        const col = colonne(Math.max(0, Math.min(rangs - 1, r))), place = 42 - col - (c.emoji ? 2 : 0)
        const nom = String((confirme ? c.suppr?.libelle : c.titre) ?? "")
        const facteur = Math.max(.75, Math.min(2, place / Math.max(1, nom.length)))
        const titre = coupe(nom, choisi ? Math.floor(place / facteur) : place), debut = c.emoji ? 2 : 0
        const boutons = choisi && c.suppr ? (confirme ? 218 : 112) : 0
        const reste = choisi ? (place + debut) * lettre - boutons : (place - titre.length - 2) * lettre
        const sous = coupe(String((confirme ? c.titre : c.sous) || ""), Math.floor(reste / 7.2))
        return { col: col, x: col * lettre, titre: titre, debut: debut * lettre, facteur: facteur, sous: sous.length > 3 ? sous : "", boutons: boutons }
    }
    readonly property string bilan: nombre > rangs && rangs > 0 ? (lanceur.sel + 1) + Reglages.t(" sur ", " of ") + nombre : ""
    readonly property var obstacles: {           // de haut en bas
        const l = []
        if (repond) l.push({ x: 2 * lettre, l: largeur - 4 * lettre, y: 14 })
        if (rien) {
            l.push({ x: 4 * lettre, y: 85, t: titreRien.text, taille: 24 }, { x: 4 * lettre, y: 113, t: texteRien.text, taille: 12 })
            return l
        }
        for (let r = 0; r < rangs; r++) {
            const i = premier + r
            if (i >= nombre) break
            const m = mot(i), y = base(r), choisi = i === lanceur.sel
            if (m.debut) l.push({ x: m.x, l: m.debut * (choisi ? m.facteur : 1), y: y - 19 * (choisi ? m.facteur : 1) })
            if (choisi) {
                l.push({ x: m.x + m.debut * m.facteur, y: y, t: m.titre, taille: 24 * m.facteur, choisi: true }, { x: m.x + 2, y: y + 24, t: m.sous, taille: 13 })
                if (m.boutons) l.push({ x: largeur - 2 * lettre - m.boutons, l: m.boutons, y: y + 8 })
            } else l.push({ x: m.x + m.debut, y: y, t: m.titre, taille: 24 }, { x: m.x + m.debut + (m.titre.length + 2) * lettre, y: y, t: m.sous, taille: 12 })
        }
        if (bilan !== "") l.push({ x: compte.x, y: voulue - 14, t: bilan, taille: 12 })
        return l
    }

    // ── La pluie : deux filets par colonne, toujours les mêmes hasards ; chaque changement les fait glisser à leur place ──
    readonly property int filets: 88
    readonly property var sort: Averse.hasards(4, 2 * filets)
    readonly property var places: Array.from({ length: filets }, (_, i) => pose(lettre * (i / 2 + .27)))
    property var avant: places.map(() => 0)
    property var apres: avant
    property var choisis: []
    property var libres: []
    property real glisse: 1
    onObstaclesChanged: pleuvoir()
    onVoulueChanged: pleuvoir()
    function pleuvoir() {
        const n = Averse.chutes(places, obstacles, voulue), ici = avant.map((v, i) => v + (apres[i] - v) * glisse)
        // Un filet sur dix manque ; un filet libre dépasse sous le cadre et goutte
        n.fins = n.fins.map((f, i) => sort[2 * i] < .1 ? 0 : n.libres[i] ? f + (sort[2 * i] > .25 ? 2 + Math.floor(4 * sort[2 * i + 1]) : 0) : f)
        glissement.stop()
        avant = ici; apres = n.fins; choisis = n.choisis; libres = n.libres
        if (lanceur.anime && lanceur.avancement === 1) { glisse = 0; glissement.start() } else glisse = 1
    }
    NumberAnimation { id: glissement; target: p; property: "glisse"; to: 1; duration: 190; easing.type: Easing.OutCubic }
    component Glisse: NumberAnimation { duration: 190; easing.type: Easing.OutCubic }

    // ── Mouvement (350 ms) : le cadre descend (130 ms), la pluie tombe, chaque mot apparaît quand elle le touche ──
    Component.onCompleted: { cadrer(); suivre(); pleuvoir() }
    function phase(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function adouci(v) { return 1 - (1 - v) * (1 - v) * (1 - v) }
    readonly property real temps: lanceur.avancement * 1.14
    readonly property real cadre: adouci(phase(temps, 0, .38))
    readonly property real averse: phase(temps, .2, .92)
    property real hauteur: voulue
    Behavior on hauteur { enabled: p.lanceur.anime && p.lanceur.avancement === 1; Glisse {} }
    readonly property real large: lanceur.largeurPilule / echelle * (1 - cadre) + largeur * cadre
    readonly property real haut: (lanceur.hauteurPilule / echelle - 5) * (1 - cadre) + (tete + hauteur) * cadre

    component Mono: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.mono; font.pixelSize: 12; font.features: ({ "liga": 0, "calt": 0 })
        color: p.sec
    }
    component Ligne: Mono { y: -baselineOffset }             // posée sur sa ligne de base
    component Plaque: Rectangle {                            // seul son agrandissement change
        property real bord: 0
        width: p.largeur; height: 400
        transform: Scale { xScale: (p.large - 2 * bord) / p.largeur; yScale: (p.haut - 2 * bord) / 400 }
        x: (p.largeur - p.large) / 2 + bord; y: bord
    }
    component Bouton: Rectangle {
        id: bouton
        property string texte
        property bool plein: false
        signal clic()
        width: 104; height: 22
        color: plein ? p.danger : zoneBouton.containsMouse ? PetalePanneaux.rose : p.papier
        border.width: 1; border.color: plein ? p.danger : zoneBouton.containsMouse ? p.accent : p.sec
        Mono { anchors.centerIn: parent; text: bouton.texte; font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; color: bouton.plein ? p.papier : p.encre }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }

    Item {
        width: p.largeur; height: p.tete + p.voulue
        scale: p.echelle; transformOrigin: Item.TopLeft

        OmbreSakura { y: 6; width: p.largeur; height: p.tete + p.voulue; flou: 15; force: .5; rayon: 0; opacity: Math.max(0, 4 * p.cadre - 3) }
        Plaque { color: PetalePanneaux.filet }
        Plaque { color: p.papier; bord: 1 }
        MouseArea { width: p.largeur; height: p.tete + p.voulue }        // un clic sur le cadre ne ferme pas le lanceur

        // La lisière de la pilule, le temps que le cadre s'ouvre
        Repeater {
            model: [3, 5, 2, 4, 2, 5, 3, 4, 2, 5, 3]
            Rectangle {
                required property int index
                required property int modelData
                x: (p.largeur - p.large) / 2 + 1 + (p.large - 3) * (index + 1) / 12; y: p.haut
                width: 1; height: modelData
                visible: p.cadre < 1; opacity: 1 - p.cadre
                color: index % 3 === 1 ? PetalePanneaux.sarcelle : PetalePanneaux.filet
            }
        }

        // ── La pluie : des filets fixes, seule leur longueur s'étire ; ils s'éclairent vers le bas ──
        Gradient { id: verse; GradientStop { position: 0; color: Qt.alpha(p.verse, .12) } GradientStop { position: 1; color: p.verse } }
        Gradient { id: claire; GradientStop { position: 0; color: Qt.alpha(PetalePanneaux.sarcelle, .05) } GradientStop { position: 1; color: Qt.alpha(PetalePanneaux.sarcelle, .9) } }
        Gradient { id: vive; GradientStop { position: 0; color: Qt.alpha(p.accent, 0) } GradientStop { position: 1; color: p.accent } }
        Repeater {
            model: p.filets
            Rectangle {
                id: filet
                required property int index
                readonly property real un: p.sort[2 * index]
                readonly property real deux: p.sort[2 * index + 1]
                readonly property bool choisi: !!p.choisis[index]
                readonly property real fin: p.avant[index] + (p.apres[index] - p.avant[index]) * p.glisse
                readonly property real recul: choisi ? 0 : Math.max(0, deux - .55) * .5       // certains commencent plus bas
                x: p.places[index]; y: p.tete + recul * fin
                width: p.pose(choisi ? 1.4 : 1); height: 300
                gradient: choisi ? vive : un > .8 ? claire : verse
                visible: fin > 1 && p.averse > 0 && Math.abs(x - p.largeur / 2) < p.large / 2 - 1
                transform: Scale { yScale: filet.fin * (1 - filet.recul) / 300 * p.adouci(p.phase(p.averse, .22 * filet.deux, .62 + .38 * filet.deux)) }
            }
        }

        // ── La tête : la saisie et les espaces ──
        Item {
            width: p.largeur; height: p.tete
            opacity: p.phase(p.temps, .2, .42)
            Rectangle { y: p.tete - 1; x: 1; width: p.largeur - 2; height: 1; color: PetalePanneaux.filet }
            Item { id: saisie; x: 2 * p.lettre; y: 7; width: onglets.x - x - 20; height: 36 }
            Row {
                id: onglets
                objectName: "nc-lanceur-onglets"
                anchors.right: parent.right; anchors.rightMargin: 2 * p.lettre
                height: parent.height; spacing: 22
                Repeater {
                    model: p.lanceur.espaces
                    Mono {
                        id: onglet
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        height: p.tete - 1; verticalAlignment: Text.AlignVCenter
                        text: p.nomEspace(modelData); font.capitalization: Font.AllUppercase; font.letterSpacing: 1
                        font.weight: actif ? Font.DemiBold : Font.Normal; color: actif || zoneOnglet.containsMouse ? p.encre : p.sec
                        Rectangle { visible: onglet.actif; y: 34; width: parent.width - 1; height: 2; color: p.accent }
                        MouseArea { id: zoneOnglet; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                    }
                }
            }
        }

        Item {
            y: p.tete; width: p.largeur; height: p.voulue

            // ── Rien trouvé, ou la réponse de l'aide ──
            Ligne { id: titreRien; visible: p.rien; opacity: p.phase(p.hauteur, 85, 110); x: 4 * p.lettre; y: 85 - baselineOffset; color: p.encre; font.pixelSize: 24; font.weight: Font.Medium
                    text: p.coupe(Reglages.t("Rien pour «\u00a0", "Nothing for “") + p.lanceur.q, 34) + Reglages.t("\u00a0»", "”") }
            Ligne { id: texteRien; visible: p.rien; opacity: titreRien.opacity; x: titreRien.x; y: 113 - baselineOffset
                    text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans : ", "Try another word, or press Tab to search: ") + p.nomEspace(p.suivant).toLowerCase() }
            Item {
                visible: p.repond
                x: 2 * p.lettre; y: 14; width: p.largeur - 4 * p.lettre; height: p.hauteurReponse + 24
                Mono { objectName: "nc-spotlight-reponse"; width: parent.width; text: p.lanceur.titreReponse; elide: Text.ElideRight; font.weight: Font.DemiBold; color: p.accent }
                Flickable {
                    id: defilement
                    y: 24; width: parent.width; height: p.hauteurReponse
                    contentHeight: texteReponse.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                    Mono { id: texteReponse; width: parent.width - 12; text: p.lanceur.reponse; color: p.encre; font.pixelSize: 13; wrapMode: Text.Wrap
                           lineHeightMode: Text.FixedHeight; lineHeight: 18 }
                }
                Rectangle { visible: defilement.visibleArea.heightRatio < 1; anchors.right: parent.right; y: 24 + p.hauteurReponse * defilement.visibleArea.yPosition
                            width: 2; height: p.hauteurReponse * defilement.visibleArea.heightRatio; color: p.accent }
            }

            MouseArea {                      // la molette passe d'un mot à l'autre
                property real cumul: 0
                anchors.fill: parent; anchors.topMargin: p.decalage; acceptedButtons: Qt.NoButton
                enabled: p.nombre > 0
                onWheel: e => {
                    cumul += e.angleDelta.y
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
                }
            }

            // ── Les mots ──
            Repeater {
                model: p.lanceur.resultats
                Item {
                    id: rangee
                    required property var modelData
                    required property int index
                    readonly property int rang: index - p.premier
                    readonly property bool montre: rang >= 0 && rang < p.rangs
                    readonly property bool choisi: index === p.lanceur.sel
                    readonly property bool confirme: index === p.lanceur.confirmer
                    readonly property var dit: p.mot(index)
                    property real grand: choisi ? 1 : 0
                    property real present: montre ? 1 : 0
                    x: dit.x; y: p.base(rang)
                    opacity: present * Math.min(p.phase(p.hauteur, y - 6, y + 12), p.phase(p.temps, .46 + .05 * rang, .74 + .05 * rang))
                    visible: opacity > 0
                    Behavior on x { enabled: p.lanceur.anime; Glisse {} }
                    Behavior on y { enabled: p.lanceur.anime; Glisse {} }
                    Behavior on grand { enabled: p.lanceur.anime; Glisse {} }
                    Behavior on present { enabled: p.lanceur.anime; Glisse {} }

                    LanceurZone {
                        x: -rangee.x; y: (rangee.choisi ? -51 : -27); width: p.largeur; height: p.pas + (rangee.choisi ? p.grandi : 0)
                        lanceur: p.lanceur; rang: rangee.index
                    }
                    Item {                   // le même mot en petit et en grand, l'un passe dans l'autre
                        scale: 1 + (rangee.dit.facteur - 1) * rangee.grand; transformOrigin: Item.TopLeft
                        Ligne { objectName: "nc-spotlight-emoji"; visible: !!rangee.modelData.emoji && !rangee.confirme; text: rangee.modelData.emoji || ""; font.pixelSize: 19 }
                        Ligne { x: rangee.dit.debut; text: rangee.dit.titre; font.pixelSize: 24; color: p.encre; opacity: 1 - rangee.grand; visible: opacity > 0 }
                        Item {
                            x: rangee.dit.debut; scale: .5; transformOrigin: Item.TopLeft
                            opacity: rangee.grand; visible: opacity > 0
                            Ligne { objectName: rangee.confirme ? "nc-spotlight-confirmation" : ""; text: rangee.dit.titre; font.pixelSize: 48; font.weight: Font.Medium; color: rangee.confirme ? p.danger : p.accent }
                        }
                    }
                    Ligne { x: rangee.dit.debut + (rangee.dit.titre.length + 2) * p.lettre; text: rangee.dit.sous; opacity: 1 - 2 * rangee.grand; visible: opacity > 0 }
                    Item {
                        y: 24; opacity: 2 * rangee.grand - 1; visible: opacity > 0
                        Ligne { x: 2; text: rangee.dit.sous; font.pixelSize: 13; color: p.encre }
                        Row {
                            x: p.largeur - 2 * p.lettre - rangee.dit.x - width; y: -15; spacing: 6
                            Bouton {
                                objectName: "nc-spotlight-moins"
                                visible: !!rangee.modelData.suppr
                                texte: Reglages.t("Supprimer", "Delete"); plein: rangee.confirme
                                onClic: if (rangee.confirme) p.lanceur.valider(rangee.index, false); else p.lanceur.demanderSuppr(rangee.index)
                            }
                            Bouton { visible: rangee.confirme; texte: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                        }
                    }
                }
            }
            Ligne { id: compte; x: p.largeur - 2 * p.lettre - width; y: p.voulue - 14 - baselineOffset; text: p.bilan; opacity: p.averse }
        }
    }
    readonly property color verse: Qt.tint(PetalePanneaux.filet, Qt.alpha(PetalePanneaux.sarcelle, .3))
}
