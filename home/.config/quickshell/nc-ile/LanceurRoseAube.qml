// Lanceur du thème Rose aube, « l'imposte en soleil » : l'arche de la pilule grandit en vitre de demi-lune, le soleil se lève
// avec ce que tu tapes et chaque résultat est un de ses rayons ; la lumière tourne vers celui qu'on choisit.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(664 * echelle)
    readonly property int hauteurVoulue: Math.ceil(((petit ? 306 * court : 306) + panneau + 54) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: c.police, weight: Font.DemiBold,
        pixelSize: Math.round(Math.max(14, Math.min(lanceur.q === "" ? 20 : 30, 30 * 132 / Math.max(1, mesure.advanceWidth)))) })
    readonly property color encreInvite: c.lire(PetalePanneaux.secondaire, c.soleil)
    readonly property Component curseur: Item { width: 4; Rectangle { x: 2; y: 3; width: 2; height: parent.height - 6; radius: 1; color: c.accent; visible: p.lanceur.actif } }

    PaletteRoseAube { id: c }
    TextMetrics { id: mesure; font.family: c.police; font.weight: Font.DemiBold; font.pixelSize: 30; text: p.lanceur.q || " " }
    TextMetrics { id: mesureInvite; font: p.policeChamp; text: p.lanceur.q || Reglages.t("Rechercher", "Search") }
    readonly property real echelle: Math.min(1, (lanceur.place.width - 8) / 664, (lanceur.place.height - 8) / (360 + panneau))

    // ── Résultats : cinq rayons, 36 degrés de l'un à l'autre ──
    readonly property int nombre: lanceur.resultats.length
    readonly property bool repond: lanceur.reponse !== ""
    property int premier: 0              // premier résultat montré, quand tous ne tiennent pas
    property bool voisin: false          // le soleil tourne d'un rayon ; plus loin, il change d'un coup
    function cadrer() {
        const place = Math.max(0, Math.min(nombre - 5, Math.max(lanceur.sel - 4, Math.min(premier, lanceur.sel))))
        voisin = Math.abs(place - premier) === 1
        premier = place
    }
    onNombreChanged: cadrer()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } }
    function choisir(rang) { lanceur.sel = Math.max(0, Math.min(nombre - 1, rang)) }
    // ← → font le tour du soleil quand le champ n'en veut pas : le curseur est déjà au bout du texte de ce côté
    function tourner(e, sens) {
        e.accepted = nombre > 0 && !(e.modifiers & ~Qt.KeypadModifier)
        if (e.accepted) choisir(lanceur.sel + sens)
    }
    property real cumul: 0
    function rouler(e) {
        cumul += e.angleDelta.y || e.angleDelta.x
        const crans = Math.trunc(cumul / 120)
        cumul -= crans * 120
        if (crans !== 0) choisir(lanceur.sel - crans)
    }
    readonly property bool confirme: lanceur.confirmer >= 0 && !!lanceur.resultats[lanceur.confirmer]?.suppr
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }
    // Ce que fait Entrée quand ce n'est pas « ouvrir » (« ↵ installer »), ou un état (« déjà installé »)
    function aide(resultat) { const a = (resultat.aide || "↵").split(" · ")[0].trim(); return a === "↵" ? "" : a }

    // ── La fenêtre : grande dès qu'il y a un résultat ; sans rien à montrer, les rayons se raccourcissent ──
    readonly property real court: .56
    property bool petit: true
    property bool rien: false            // « Rien pour » : seulement si ça dure (une recherche de fichiers prend un instant)
    readonly property bool plein: nombre > 0 || repond
    readonly property int panneau: repond ? Math.min(108, 40 + texteReponse.implicitHeight) : rien ? 66 : 0
    onPleinChanged: suivre()
    Component.onCompleted: { cadrer(); suivre() }
    function suivre() {
        if (plein) { rien = false; petit = false }
        else if (lanceur.q === "") { rien = false; petit = true }
    }
    Connections { target: p.lanceur; function onQChanged() { p.suivre() } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.petit = true } }

    // ── Mouvement (330 ms) : l'arche grandit, les rayons s'écartent comme un éventail ; à rebours à la fermeture ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(x) { return 1 - Math.pow(1 - x, 3) }
    component Glisse: NumberAnimation { duration: 210; easing.type: Easing.OutCubic }
    readonly property bool pose: lanceur.avancement === 1
    readonly property real leve: doux(part(lanceur.avancement, 0, .72))
    readonly property real eventail: doux(part(lanceur.avancement, .08, .82))
    readonly property real textes: part(lanceur.avancement, .45, .82)
    property real rayons: petit ? court : 1
    Behavior on rayons { enabled: p.lanceur.anime && p.pose; Glisse {} }
    property real descente: panneau
    Behavior on descente { enabled: p.lanceur.anime && p.pose; Glisse {} }
    property real tour: premier
    Behavior on tour { enabled: p.lanceur.anime && p.voisin; Glisse { id: rotationTour } }
    property real lumiere: lanceur.sel
    Behavior on lumiere { enabled: p.lanceur.anime && p.pose; Glisse {} }
    function angle(rang) { return (rang - tour - 2) * 36 * eventail }           // 0 : tout en haut

    // ── Tracés, autour du soleil (0, 0) ; un carreau : un rayon au bout rond, tangent à ses deux côtés ──
    readonly property real sinus: Math.sin(Math.PI / 10)
    readonly property real centre: 289 / (1 + sinus)      // du soleil au milieu du rond
    readonly property real rond: centre * sinus - 4
    readonly property string carreau: {
        const cosinus = Math.cos(Math.PI / 10), v1 = 96 * sinus - 4, u1 = Math.sqrt(96 * 96 - v1 * v1), u2 = centre - rond * sinus, v2 = rond * cosinus
        return `M${-v1} ${-u1}L${-v2} ${-u2}A${rond} ${rond} 0 1 1 ${v2} ${-u2}L${v1} ${-u1}A96 96 0 0 0 ${-v1} ${-u1}Z`
    }
    function demiLune(r) { return `M${-r} 0A${r} ${r} 0 0 1 ${r} 0Z` }
    // Reflets du verre : les mêmes traits de biais sur chaque carreau, coupés à son bord
    readonly property string reflets: {
        const penche = Math.PI / 3, nx = Math.sin(penche), ny = Math.cos(penche)      // normale aux traits
        const garder = (points, d, sens) => {                                         // la part d'un contour d'un côté d'une droite
            const reste = []
            points.forEach((a, i) => {
                const b = points[(i + 1) % points.length], da = sens * (a[0] * nx + a[1] * ny - d), db = sens * (b[0] * nx + b[1] * ny - d), t = da / (da - db)
                if (da >= 0) reste.push(a)
                if (da >= 0 !== db >= 0) reste.push([a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])])
            })
            return reste
        }
        let d = ""
        for (let i = 0; i < 5; i++) {
            const a = (i - 2) * Math.PI / 5, contour = [[4 - 96 * sinus, -92], [96 * sinus - 4, -92]]
            for (let k = 0; k <= 40; k++) {
                const t = Math.PI / 10 - k * 1.2 * Math.PI / 40
                contour.push([(rond - .5) * Math.cos(t), -centre + (rond - .5) * Math.sin(t)])
            }
            const place = contour.map(([x, y]) => [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)])
            const milieu = centre * (Math.sin(a) * nx - Math.cos(a) * ny) - 26
            for (const [de, large] of [[0, 23], [33, 7]]) {
                const bande = garder(garder(place, milieu + de, 1), milieu + de + large, -1)
                if (bande.length > 2) d += "M" + bande.map(q => q[0].toFixed(1) + " " + q[1].toFixed(1)).join("L") + "Z"
            }
        }
        return d
    }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: c.police; font.pixelSize: 12
        color: c.sec; elide: Text.ElideRight
    }
    component Trace: Shape { preferredRendererType: Shape.CurveRenderer }
    component Bouton: Rectangle {
        id: bouton
        property alias text: libelle.text
        property bool plein: false
        signal clic
        width: libelle.implicitWidth + 24; height: 24; radius: 6
        color: plein ? c.danger : zoneBouton.containsMouse ? c.doux : c.papier
        border.width: 1; border.color: plein ? c.danger : c.arete
        Mot { id: libelle; anchors.centerIn: parent; font.pixelSize: 13; font.weight: Font.DemiBold; color: bouton.plein ? c.papier : c.encre }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }

    Item {
        width: 664; height: 360
        scale: p.echelle; transformOrigin: Item.TopLeft
        Item {
            id: fenetre
            x: 332; y: 306 * p.rayons * scale            // le haut de l'arche reste à celui de la pilule
            scale: p.leve + (1 - p.leve) * p.lanceur.largeurPilule / p.echelle / 648
            transformOrigin: Item.TopLeft
            opacity: p.part(p.lanceur.avancement, 0, .1)

            // ── Sous l'arche : le message ou la réponse, attaché à la tablette ──
            Rectangle {
                y: p.descente - height; x: -width / 2
                width: p.repond ? 604 : 420; height: p.panneau + 1
                visible: p.panneau > 0; opacity: p.part(p.descente / Math.max(1, p.panneau), .3, .9)
                color: c.papier; border.width: 1; border.color: c.arete
                Column {
                    visible: p.rien
                    y: 11; width: parent.width; spacing: 3
                    Mot { width: parent.width; leftPadding: 16; rightPadding: 16; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 17; font.weight: Font.DemiBold; color: c.encre
                          text: Reglages.t("Rien pour «\u00a0", "Nothing for “") + p.lanceur.q + Reglages.t("\u00a0»", "”") }
                    Mot { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 13
                          text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans les ", "Try another word, or press Tab to search ")
                                + p.nomEspace(p.lanceur.espaces[(p.lanceur.espaces.indexOf(p.lanceur.espace) + 1) % p.lanceur.espaces.length]).toLowerCase() + "." }
                }
                Mot { objectName: "nc-spotlight-reponse"; visible: p.repond; x: 22; y: 9; width: parent.width - 44; text: p.lanceur.titreReponse
                      font.pixelSize: 14; font.weight: Font.DemiBold; color: c.accentTexte }
                Flickable {
                    visible: p.repond
                    x: 22; y: 30; width: parent.width - 44; height: parent.height - 38
                    contentHeight: texteReponse.implicitHeight; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; font.pixelSize: 13; color: c.encre; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.08 }
                }
                MouseArea { anchors.fill: parent; z: -1 }
            }

            // ── L'arche et ses cinq carreaux ──
            Item {
                scale: p.rayons
                transformOrigin: Item.TopLeft
                Trace {                      // son ombre
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: RadialGradient {
                            centerX: 0; centerY: 6; centerRadius: 318; focalX: 0; focalY: 6
                            GradientStop { position: .93; color: Qt.alpha(c.noir, .24) }
                            GradientStop { position: .965; color: Qt.alpha(c.noir, .08) }
                            GradientStop { position: 1; color: Qt.alpha(c.noir, 0) }
                        }
                        PathSvg { path: "M-318 6A318 318 0 0 1 318 6Z" }
                    }
                }
                Trace {
                    ShapePath { fillColor: c.papier; strokeColor: c.arete; PathSvg { path: p.demiLune(305.5) } }
                    ShapePath {
                        fillColor: c.melange(c.rose, c.jour ? .45 : .6, c.melange(c.accent, c.jour ? .30 : .12, c.papier)); strokeColor: c.moulure
                        PathSvg { path: p.demiLune(298) }
                    }
                }
                MouseArea { x: -306; y: -306; width: 612; height: 306; onWheel: e => p.rouler(e) }

                Item {
                    x: -298; y: -298; width: 596; height: 298
                    clip: rotationTour.running           // un rayon se couche derrière la tablette
                    Repeater {
                        // Sept places qui tournent : une sous l'horizon de chaque côté, pour que rien ne soit recréé
                        model: 7
                        Trace {
                            id: rayon
                            required property int index
                            readonly property int rang: p.premier - 1 + ((index - p.premier + 1) % 7 + 7) % 7
                            readonly property real dehors: Math.abs(rang - p.tour - 2) - 2
                            x: 298; y: 298
                            visible: dehors < 1; opacity: 1 - Math.max(0, dehors)
                            rotation: p.angle(rang); transformOrigin: Item.TopLeft
                            ShapePath { fillColor: "transparent"; strokeColor: c.papier; strokeWidth: 10; joinStyle: ShapePath.RoundJoin; PathSvg { path: p.carreau } }
                            ShapePath {
                                strokeColor: c.arete; joinStyle: ShapePath.RoundJoin
                                fillGradient: RadialGradient {
                                    centerX: 0; centerY: 0; centerRadius: 285; focalX: 0; focalY: 0
                                    GradientStop { position: .3; color: c.melange(c.soleil, .62, c.papier) }
                                    GradientStop { position: .62; color: c.melange(c.rose, .34, c.papier) }
                                    GradientStop { position: 1; color: c.melange(c.ciel, .62, c.papier) }
                                }
                                PathSvg { path: p.carreau }
                            }
                        }
                    }
                }
                Trace {
                    opacity: (c.jour ? .34 : .07) * p.part(p.eventail, .97, 1) * (1 - 2 * Math.abs(p.tour - Math.round(p.tour)))
                    ShapePath { strokeWidth: -1; fillColor: "white"; PathSvg { path: p.reflets } }
                }
                Trace {                      // le rayon plein de lumière
                    visible: p.nombre > 0
                    rotation: p.angle(p.lumiere); transformOrigin: Item.TopLeft
                    opacity: p.part(p.eventail, .3, .8)
                    ShapePath {
                        strokeColor: p.confirme ? c.danger : c.accent; strokeWidth: 2; joinStyle: ShapePath.RoundJoin
                        fillGradient: RadialGradient {
                            centerX: 0; centerY: 0; centerRadius: 285; focalX: 0; focalY: 0
                            GradientStop { position: .3; color: c.melange(c.soleilVif, .55, c.soleil) }
                            GradientStop { position: .68; color: c.soleil }
                            GradientStop { position: 1; color: c.melange(c.rose, .75, c.soleil) }
                        }
                        PathSvg { path: p.carreau }
                    }
                }

                Repeater {                   // ce que porte chaque rayon, toujours droit
                    model: 7
                    Item {
                        id: place
                        required property int index
                        readonly property int rang: p.premier - 1 + ((index - p.premier + 1) % 7 + 7) % 7
                        readonly property var resultat: p.lanceur.resultats[rang] ?? null
                        readonly property bool choisi: rang === p.lanceur.sel
                        readonly property real tourne: p.angle(rang) * Math.PI / 180
                        readonly property color petit: choisi ? c.encre : c.sec
                        x: p.centre * Math.sin(tourne) - 56; y: -p.centre * Math.cos(tourne) - 56
                        width: 112; height: 112
                        opacity: p.textes * (1 - 2 * Math.max(0, Math.abs(rang - p.tour - 2) - 2))
                        visible: !!resultat && opacity > 0
                        LanceurZone { id: zone; anchors.fill: parent; enabled: !p.confirme; lanceur: p.lanceur; rang: place.rang }
                        Column {
                            anchors.centerIn: parent
                            width: 112; spacing: 1
                            Item {
                                x: 44; width: 24; height: 25
                                Image {
                                    id: icone
                                    width: 24; height: 24
                                    source: (place.resultat?.icone || "").toLowerCase().endsWith(".jxl") ? "" : (place.resultat?.icone || "")
                                    sourceSize: Qt.size(48, 48); visible: status === Image.Ready
                                }
                                Ico { width: 24; height: 24; visible: !icone.visible && !place.resultat?.emoji; nom: place.resultat?.glyphe || "search"; taille: 22
                                      color: place.choisi ? c.accentTexte : c.sec }
                                Mot { objectName: "nc-spotlight-emoji"; anchors.centerIn: parent; visible: !!place.resultat?.emoji; text: place.resultat?.emoji || ""; font.pixelSize: 21 }
                            }
                            Mot {
                                id: nom
                                width: parent.width; horizontalAlignment: Text.AlignHCenter
                                text: (place.resultat?.titre ?? "").replace(/« /g, "«\u00a0").replace(/ ([»?!:])/g, "\u00a0$1")
                                wrapMode: Text.Wrap; maximumLineCount: 2; lineHeight: .92
                                font.pixelSize: 14; font.weight: Font.DemiBold; color: c.encre
                            }
                            Mot {
                                x: 8; width: 96; horizontalAlignment: Text.AlignHCenter
                                text: (place.choisi && place.resultat ? p.aide(place.resultat) : "") || (place.resultat?.sous ?? ""); visible: text !== ""
                                wrapMode: Text.Wrap; maximumLineCount: 3 - nom.lineCount; lineHeight: .92; color: place.petit
                            }
                        }
                        Rectangle {          // la suppression à la souris, sur les résultats qui en ont une
                            objectName: "nc-spotlight-moins"
                            visible: !!place.resultat?.suppr && !p.confirme && (place.choisi || zone.containsMouse || zoneMoins.containsMouse)
                            x: 82; y: 6; width: 20; height: 20; radius: 10
                            color: zoneMoins.containsMouse ? c.danger : c.papier; border.width: 1; border.color: c.danger
                            Rectangle { anchors.centerIn: parent; width: 9; height: 2; radius: 1; color: zoneMoins.containsMouse ? c.papier : c.danger }
                            MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(place.rang) }
                        }
                    }
                }
            }

            // ── Le soleil : il porte ce que tu tapes ──
            Trace {
                ShapePath { strokeWidth: -1; fillColor: c.papier; PathSvg { path: p.demiLune(95.5) } }
                ShapePath {
                    strokeColor: c.melange(PetalePanneaux.ambre, .45, c.soleil)
                    fillGradient: LinearGradient {
                        y1: -86; y2: 0
                        GradientStop { position: 0; color: c.melange(c.soleil, .7, c.papier) }
                        GradientStop { position: 1; color: c.soleil }
                    }
                    PathSvg { path: p.demiLune(86) }
                }
            }
            Ico { x: -10; y: -75; width: 20; height: 20; nom: "search"; taille: 18; color: c.accentTexte }
            Item {
                id: saisie
                width: Math.min(140, Math.ceil(mesureInvite.advanceWidth) + 5); height: 40
                x: -width / 2; y: -50
                Keys.onLeftPressed: e => p.tourner(e, -1)
                Keys.onRightPressed: e => p.tourner(e, 1)
            }

            // ── La tablette : les trois espaces, ou une suppression à confirmer ──
            Item {
                y: p.descente
                Item {
                    transform: Scale { xScale: p.repond ? 1 : .72 + .28 * (p.rayons - p.court) / (1 - p.court) }
                    OmbreSakura { x: -314; y: 16; width: 628; height: 28; flou: 6; force: .3; rayon: 6 }
                    Rectangle { x: -312; y: 30; width: 624; height: 14; radius: 4; color: c.melange(c.accent, .26, c.papier); border.width: 1; border.color: c.arete }
                    Rectangle {
                        x: -324; width: 648; height: 36; radius: 6; border.width: 1; border.color: c.arete
                        gradient: Gradient {
                            GradientStop { position: 0; color: c.papier }
                            GradientStop { position: 1; color: c.melange(c.papier, .5, c.doux) }
                        }
                    }
                    MouseArea { x: -324; width: 648; height: 44; onWheel: e => p.rouler(e) }
                }
                Row {
                    objectName: "nc-lanceur-onglets"
                    visible: !p.confirme
                    x: -width / 2; opacity: p.textes
                    Repeater {
                        model: p.lanceur.espaces
                        Item {
                            id: onglet
                            required property string modelData
                            readonly property bool actif: modelData === p.lanceur.espace
                            objectName: "nc-lanceur-onglet-" + modelData
                            width: 116; height: 36
                            Mot { id: nomOnglet; anchors.horizontalCenter: parent.horizontalCenter; y: 7; text: p.nomEspace(onglet.modelData); font.pixelSize: 14
                                  font.weight: onglet.actif ? Font.DemiBold : Font.Normal; color: onglet.actif || zoneOnglet.containsMouse ? c.encre : c.sec }
                            Rectangle { visible: onglet.actif; anchors.horizontalCenter: parent.horizontalCenter; y: 27; width: nomOnglet.width; height: 2; radius: 1; color: c.accent }
                            MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                        }
                    }
                }
                Repeater {                   // il y en a d'autres, de ce côté
                    model: [[-1, "chevron_left", -312, p.premier > 0], [5, "chevron_right", 288, p.nombre > p.premier + 5]]
                    Ico {
                        id: suite
                        required property var modelData
                        x: modelData[2]; width: 24; height: 36; nom: modelData[1]; taille: 20; color: c.accentTexte
                        visible: modelData[3] && !p.confirme; opacity: p.textes
                        MouseArea { anchors.fill: parent; onClicked: p.choisir(p.premier + suite.modelData[0]) }
                    }
                }
                Item {
                    visible: p.confirme
                    x: -324; width: 648; height: 36
                    Mot {
                        objectName: "nc-spotlight-confirmation"
                        x: 18; width: choix.x - x - 14; height: 36; verticalAlignment: Text.AlignVCenter
                        text: p.confirme ? p.lanceur.resultats[p.lanceur.confirmer].suppr.libelle : ""
                        font.pixelSize: 14; font.weight: Font.DemiBold; color: c.encre
                    }
                    Row {
                        id: choix
                        anchors.right: parent.right; anchors.rightMargin: 10; y: 6; spacing: 8
                        Bouton { text: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                        Bouton { text: Reglages.t("Supprimer", "Delete"); plein: true; onClic: p.lanceur.valider(p.lanceur.confirmer, false) }
                    }
                }
            }
        }
    }
}
