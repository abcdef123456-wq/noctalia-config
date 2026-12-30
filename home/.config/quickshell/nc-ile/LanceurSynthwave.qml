// Lanceur du thème Synthwave, « la route » : la pilule est l'horizon et la route descend d'elle vers toi. Le résultat choisi est
// au premier plan, dans la lumière des phares ; les suivants sont plus loin. Flèche bas : la route avance d'un cran.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes

Item {
    id: r
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(676 * echelle)
    readonly property int hauteurVoulue: Math.ceil((30 + 280 * longueur + panneau + 46) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: c.police, pixelSize: 21, weight: Font.Bold })
    readonly property color encreInvite: c.sec
    readonly property Component curseur: Item { width: 4; Rectangle { x: 2; y: 1; width: 2; height: parent.height - 2; radius: 1; color: c.accent; visible: r.lanceur.actif } }

    PaletteSynthwave { id: c; readonly property string police: PetalePanneaux.titre }
    readonly property real echelle: Math.min(1, (lanceur.place.width - 8) / 676, (lanceur.place.height - 8) / (356 + panneau))

    // ── La route fait le tour : après le dernier résultat, une ligne d'arrivée, puis de nouveau le premier. Ils restent tous en vue ──
    readonly property int nombre: lanceur.resultats.length
    readonly property int montres: Math.min(5, nombre)
    readonly property bool repond: lanceur.reponse !== ""
    property int cible: 0                // rang au premier plan, sans revenir à zéro au tour suivant
    property int avant: 0
    property bool roule: false
    function modulo(a, n) { return n > 0 ? (a % n + n) % n : 0 }
    function choisir(rang) { lanceur.sel = Math.max(0, Math.min(nombre - 1, rang)) }
    function avancer() {
        const pas = lanceur.sel - avant === -1 ? -1 : modulo(lanceur.sel - avant, nombre)
        roule = lanceur.anime && pose && pas < 5
        cible += pas; avant = lanceur.sel
    }
    onNombreChanged: { roule = false; avant = lanceur.sel; cible = lanceur.sel }
    Connections { target: r.lanceur; function onSelChanged() { r.avancer() } }
    property real position: cible
    Behavior on position { enabled: r.roule; NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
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

    // ── Longueur de la route : courte tant qu'il n'y a rien à montrer ──
    property bool rien: false            // « Rien trouvé » : seulement si ça dure (une recherche de fichiers prend un instant)
    readonly property bool plein: nombre > 0 || repond
    property real longueur: .24
    readonly property int panneau: repond ? Math.min(108, 40 + texteReponse.implicitHeight) : 0
    onPleinChanged: suivre()
    Component.onCompleted: { glisse = lanceur.transform[0] ?? null; avant = lanceur.sel; cible = lanceur.sel; suivre() }
    function suivre() {
        if (plein) { rien = false; longueur = 1 }
        else if (lanceur.q === "") { rien = false; longueur = .24 }
    }
    Connections { target: r.lanceur; function onQChanged() { r.suivre() } }
    Timer { interval: 250; running: !r.plein && !r.rien && r.lanceur.q !== ""; onTriggered: { r.rien = true; r.longueur = .5 } }

    // Ile.qml grossit et descend encore l'ancienne recherche de Synthwave ; la pilule, elle, ne bouge pas : on l'annule
    property var glisse: null
    scale: 1 / lanceur.scale
    transform: Translate { y: -(r.glisse?.y ?? 0) / r.lanceur.scale }

    // ── Mouvement (330 ms) : la route arrive de l'horizon et s'élargit jusqu'à toi ; à rebours à la fermeture ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    readonly property bool pose: lanceur.avancement === 1
    readonly property real venue: 1 - Math.pow(1 - part(lanceur.avancement, 0, .82), 3)
    property real etendue: longueur
    Behavior on etendue { enabled: r.lanceur.anime && r.pose; NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
    property real descente: panneau
    Behavior on descente { enabled: r.lanceur.anime && r.pose; NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }

    // ── Perspective, sous l'horizon (0, 0) : le point de fuite est 188 px plus haut ; un cran plus loin, tout est réduit à .87 ──
    readonly property real cran: .87
    readonly property real fuite: 188
    readonly property real profondeur: 468
    function hauteurDe(p) { return profondeur * Math.pow(cran, p) - fuite }
    readonly property real haut: 310 * fuite / profondeur       // demi-largeur de la route à l'horizon

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 13
        color: c.sec; elide: Text.ElideRight
    }
    component Bouton: Rectangle {
        id: bouton
        property alias text: libelle.text
        property bool vif: false
        signal clic
        width: libelle.implicitWidth + 26; height: 26; radius: 13
        color: vif ? c.danger : zoneBouton.containsMouse ? PetalePanneaux.rose : c.papier
        border.width: 1; border.color: vif ? c.danger : c.filet
        Mot { id: libelle; anchors.centerIn: parent; font.weight: Font.DemiBold; color: bouton.vif ? c.papier : c.encre }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }

    Item {
        width: 676; height: 356
        scale: r.echelle; transformOrigin: Item.TopLeft
        Item {
            id: route
            x: 338; y: 30
            opacity: r.part(r.lanceur.avancement, 0, .1)
            transform: Scale {
                xScale: r.venue + (1 - r.venue) * r.lanceur.largeurPilule / r.echelle / 676
                yScale: .02 + .98 * r.venue
            }

            // ── La plaine, ses rangs qui défilent, puis la route et ses néons ──
            Item {
                transform: Scale { yScale: r.etendue }
                Image {
                    x: -338; width: 676; height: 280
                    asynchronous: true
                    sourceSize: Qt.size(1352, 560)
                    source: {
                        const s = (o, x) => (338 + o * x / 468).toFixed(1), n = String, vif = c.jour ? .75 : .5
                        let g = "", d = ""
                        for (let j = 1; j < 6; j++) {
                            const o = 310 + 118 * j
                            g += `M${s(-o, 188)} 0L${s(-o, 468)} 280`; d += `M${s(o, 188)} 0L${s(o, 468)} 280`
                        }
                        return "data:image/svg+xml," + (`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 676 280"><defs><linearGradient id="c"><stop offset="0" stop-color="#fff" stop-opacity="0"/>`
                            + `<stop offset=".05" stop-color="#fff" stop-opacity=".4"/><stop offset=".13" stop-color="#fff"/><stop offset=".87" stop-color="#fff"/><stop offset=".95" stop-color="#fff" stop-opacity=".4"/>`
                            + `<stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient><linearGradient id="f" x2="0" y2="1"><stop offset=".55" stop-opacity="0"/><stop offset=".97"/></linearGradient><linearGradient id="b" x2="0" y2="1"><stop offset="0" stop-color="${n(c.melange(c.accent, .42, c.papier))}"/>`
                            + `<stop offset=".22" stop-color="${n(c.melange(c.papier, .88, c.ombre))}"/><stop offset="1" stop-color="${n(c.melange(c.papier, c.jour ? .82 : .66, c.ombre))}"/></linearGradient>`
                            + `<mask id="m" maskUnits="userSpaceOnUse" x="0" y="0" width="676" height="280"><rect width="676" height="280" fill="url(#c)"/><rect width="676" height="280" fill="url(#f)"/></mask></defs><g mask="url(#m)">`
                            + `<rect width="676" height="280" fill="url(#b)" opacity=".94"/><g fill="none" stroke-width="1.1" opacity="${vif}"><path d="${g}" stroke="${n(c.gauche)}"/><path d="${d}" stroke="${n(c.accent)}"/></g>`
                            + "</g></svg>").replace(/#/g, "%23")
                    }
                }
                Repeater {
                    model: 14
                    Rectangle {
                        required property int index
                        readonly property real loin: (index - (r.position * 2 - Math.floor(r.position * 2))) / 2
                        readonly property color g: Qt.alpha(c.gauche, c.jour ? .6 : .36)
                        readonly property color d: Qt.alpha(c.accent, c.jour ? .6 : .36)
                        x: -338; y: r.hauteurDe(loin); width: 676; height: 1.1; antialiasing: true
                        visible: y > 3 && loin >= 0
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.alpha(g, 0) }
                            GradientStop { position: .13; color: g }
                            GradientStop { position: .5; color: g }
                            GradientStop { position: .501; color: d }
                            GradientStop { position: .87; color: d }
                            GradientStop { position: 1; color: Qt.alpha(d, 0) }
                        }
                    }
                }
                Shape {
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            y1: 0; y2: 280
                            GradientStop { position: 0; color: c.melange(c.papier, c.jour ? .96 : .84, c.ombre) }
                            GradientStop { position: 1; color: c.papier }
                        }
                        PathSvg { path: `M${-r.haut} 0H${r.haut}L310 280H-310Z` }
                    }
                }
                Repeater {                 // un néon de chaque côté, plus large vers toi, et sa lueur
                    model: [[-1, c.gauche], [1, c.accent]]
                    Shape {
                        id: neon
                        required property var modelData
                        readonly property real cote: modelData[0]
                        preferredRendererType: Shape.CurveRenderer
                        transform: Scale { xScale: neon.cote }
                        ShapePath {
                            strokeWidth: -1
                            fillGradient: LinearGradient {
                                x1: 208; y1: 147; x2: 230; y2: 133
                                GradientStop { position: 0; color: Qt.alpha(neon.modelData[1], 0) }
                                GradientStop { position: .5; color: Qt.alpha(neon.modelData[1], .34) }
                                GradientStop { position: 1; color: Qt.alpha(neon.modelData[1], 0) }
                            }
                            PathSvg { path: `M${r.haut - 16} 0H${r.haut + 18}L328 280H294Z` }
                        }
                        ShapePath { strokeWidth: -1; fillColor: neon.modelData[1]; PathSvg { path: `M${r.haut} 0h2.2L317 280H310Z` } }
                    }
                }
                Shape {                    // la lumière des phares ; éteints quand il n'y a rien à éclairer
                    preferredRendererType: Shape.CurveRenderer
                    visible: r.nombre > 0
                    readonly property real loin: r.hauteurDe(1)
                    readonly property real demi: 310 * r.cran
                    id: phares
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            y1: phares.loin; y2: 280
                            GradientStop { position: 0; color: Qt.alpha(r.confirme ? c.danger : c.accent, .16) }
                            GradientStop { position: 1; color: Qt.alpha(r.confirme ? c.danger : c.accent, .42) }
                        }
                        PathSvg { path: `M${-phares.demi} ${phares.loin}H${phares.demi}L310 280H-310Z` }
                    }
                }
            }
            Rectangle {                // l'horizon
                x: -338; width: 676; height: 1.6
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(c.accent, 0) }
                    GradientStop { position: .13; color: c.melange("white", .45, c.accent) }
                    GradientStop { position: .87; color: c.melange("white", .45, c.accent) }
                    GradientStop { position: 1; color: Qt.alpha(c.accent, 0) }
                }
            }
            MouseArea { x: -338; width: 676; height: 280 * r.longueur; onWheel: e => r.rouler(e) }

            // ── Les résultats, posés sur la route : une borne tous les crans ──
            Repeater {
                model: 8                   // huit places qui tournent : rien n'est recréé quand la route avance
                Item {
                    id: borne
                    required property int index
                    readonly property int premier: Math.floor(r.position) - 1
                    readonly property int tour: premier + r.modulo(index - premier, 8)
                    readonly property real loin: tour - r.position
                    readonly property int arret: tour - r.cible        // sa place une fois la route arrêtée
                    readonly property int rang: r.modulo(tour, r.nombre)
                    readonly property var resultat: loin < r.montres ? r.lanceur.resultats[rang] ?? null : null
                    readonly property bool choisi: arret === 0
                    readonly property real taille: Math.pow(r.cran, loin)
                    readonly property real visibilite: r.part(r.etendue, .6, 1) * Math.max(0, Math.min(1, 1 + 1.6 * loin))
                    y: r.profondeur * taille * (1 + r.cran) / 2 - r.fuite
                    visible: visibilite > 0 && loin < 6
                    opacity: visibilite * Math.min(1, 6 - loin)
                    scale: taille

                    // La ligne au sol devant lui : un joint, ou l'arrivée avant de retrouver le premier
                    readonly property bool arrivee: r.nombre > 1 && rang === 0 && tour > 0
                    Rectangle { visible: !borne.arrivee && borne.loin > .5; x: -308; y: 30; width: 616; height: 1.4; antialiasing: true; color: c.filet; opacity: .8 }
                    Shape {
                        visible: borne.arrivee && borne.loin > .5 && borne.loin <= r.nombre
                        ShapePath {
                            strokeWidth: -1; fillColor: c.melange(c.encre, .7, c.papier)
                            PathSvg { path: { let d = ""; for (let i = 0; i < 88; i++) d += `M${-308 + 7 * i} ${i % 2 ? 26 : 30}h7v4h-7z`; return d } }
                        }
                    }
                    Rectangle { x: -3.5; y: -14; width: 7; height: 28; radius: 1; antialiasing: true; color: borne.choisi && borne.resultat ? c.phare : c.melange(c.encre, .62, c.papier) }

                    Item {
                        visible: !!borne.resultat && borne.loin < r.montres
                        opacity: Math.min(1, r.montres - borne.loin)
                        LanceurZone { id: zone; x: -282; y: -30; width: 564; height: 60; enabled: !r.confirme && borne.loin > -.5; lanceur: r.lanceur; rang: borne.rang }
                        Item {
                            x: -20 - nom.width * nom.scale - 38; y: -14; width: 28; height: 28
                            Image {
                                id: icone
                                anchors.fill: parent
                                source: (borne.resultat?.icone || "").toLowerCase().endsWith(".jxl") ? "" : (borne.resultat?.icone || "")
                                sourceSize: Qt.size(56, 56); visible: status === Image.Ready
                            }
                            Ico { anchors.fill: parent; visible: !icone.visible && !borne.resultat?.emoji; nom: borne.resultat?.glyphe || "search"; taille: 27; color: c.lire(c.accent, c.papier); renderType: Text.QtRendering }
                            Mot { objectName: "nc-spotlight-emoji"; anchors.centerIn: parent; visible: !!borne.resultat?.emoji; text: borne.resultat?.emoji || ""; font.pixelSize: 24 }
                        }
                        Mot {
                            id: nom
                            // Un long titre rapetisse avant d'être coupé, jamais sous 14 px
                            readonly property real ajuste: Math.min(1, Math.max(14 / 25 / Math.pow(r.cran, Math.max(0, borne.arret)), 216 / Math.max(1, implicitWidth)))
                            scale: ajuste; transformOrigin: Item.Right
                            Behavior on scale { enabled: r.roule; NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
                            x: -20 - width; anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, 216 / ajuste)
                            text: borne.resultat?.titre ?? ""
                            font.family: c.police; font.pixelSize: 25; font.weight: Font.Bold; color: c.encre
                        }
                        Mot {
                            // Lisible jusqu'au bout de la route : il rapetisse moins vite que le titre
                            id: detail
                            x: 20; y: -height / 2 + 1
                            readonly property real loupe: Math.pow(borne.taille, -.6)
                            scale: loupe; transformOrigin: Item.Left
                            width: Math.min(implicitWidth, (bouton.visible ? 226 : 258) / Math.pow(r.cran, -.6 * Math.max(0, borne.arret)))
                            text: (borne.choisi && borne.resultat ? r.aide(borne.resultat) : "") || (borne.resultat?.sous ?? "")
                            font.pixelSize: 15; color: borne.choisi ? c.encre : c.sec
                        }
                        Rectangle {        // la suppression à la souris, sur les résultats qui en ont une
                            id: bouton
                            objectName: "nc-spotlight-moins"
                            visible: !!borne.resultat?.suppr && !r.confirme && (borne.choisi || zone.containsMouse || zoneMoins.containsMouse)
                            x: 250; y: -11; width: 22; height: 22; radius: 11
                            color: zoneMoins.containsMouse ? c.danger : c.papier; border.width: 1; border.color: c.danger
                            Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: zoneMoins.containsMouse ? c.papier : c.danger }
                            MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: r.lanceur.demanderSuppr(borne.rang) }
                        }
                    }
                }
            }
            Column {
                visible: r.rien; opacity: r.part(r.etendue, .4, .5)
                x: -190; y: 52; width: 380; spacing: 4
                Mot { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Reglages.t("Rien trouvé", "Nothing found"); font.family: c.police; font.pixelSize: 24; font.weight: Font.Bold; color: c.encre }
                Mot {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    text: Reglages.t("Tab pour chercher dans les ", "Press Tab to search ") + r.nomEspace(r.lanceur.espaces[(r.lanceur.espaces.indexOf(r.lanceur.espace) + 1) % r.lanceur.espaces.length]).toLowerCase()
                }
            }

            // ── La réponse d'aide, un panneau au-dessus du pupitre ──
            Rectangle {
                y: 280 * r.etendue + r.descente - height; x: -319; width: 638; height: r.panneau + 2
                visible: r.panneau > 0; opacity: r.part(r.descente / Math.max(1, r.panneau), .3, .9)
                color: c.papier; border.width: 1; border.color: c.filet
                Mot { objectName: "nc-spotlight-reponse"; x: 34; y: 9; width: parent.width - 68; text: r.lanceur.titreReponse; font.pixelSize: 14; font.weight: Font.Bold; color: c.lire(c.accent, c.papier) }
                Flickable {
                    x: 34; y: 30; width: parent.width - 68; height: parent.height - 38
                    contentHeight: texteReponse.implicitHeight; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Mot { id: texteReponse; width: parent.width; text: r.lanceur.reponse; color: c.encre; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.08 }
                }
                MouseArea { anchors.fill: parent; z: -1 }
            }

            // ── Le pupitre : ce que tu tapes, les trois espaces ; ou une suppression à confirmer ──
            Item {
                x: -338; y: 280 * r.etendue + r.descente; width: 676; height: 46
                Shape {
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { fillColor: c.papier; strokeColor: c.filet; strokeWidth: 1.2; joinStyle: ShapePath.RoundJoin; PathSvg { path: c.trapeze(676, 46, 24, 10) } }
                }
                MouseArea { anchors.fill: parent; onWheel: e => r.rouler(e) }
                Item {
                    anchors.fill: parent
                    visible: !r.confirme
                    Shape {
                        x: 40; y: 11.5; width: 15; height: 15; scale: 1.5; transformOrigin: Item.TopLeft
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath { strokeWidth: -1; fillColor: c.accent; PathSvg { path: c.soleil } }
                    }
                    Mot {
                        x: onglets.x - width - 14; height: 46; verticalAlignment: Text.AlignVCenter
                        visible: r.nombre > r.montres
                        text: (r.lanceur.sel + 1) + " / " + r.nombre
                        font.pixelSize: 12; font.features: ({ "tnum": 1 })
                    }
                    Row {
                        id: onglets
                        objectName: "nc-lanceur-onglets"
                        anchors.right: parent.right; anchors.rightMargin: 34
                        Repeater {
                            model: r.lanceur.espaces
                            Item {
                                id: onglet
                                required property string modelData
                                readonly property bool actif: modelData === r.lanceur.espace
                                objectName: "nc-lanceur-onglet-" + modelData
                                width: nomOnglet.implicitWidth + 18; height: 46
                                Mot { id: nomOnglet; anchors.centerIn: parent; text: r.nomEspace(onglet.modelData)
                                      font.weight: onglet.actif ? Font.Bold : Font.Medium; color: onglet.actif || zoneOnglet.containsMouse ? c.encre : c.sec }
                                Rectangle { visible: onglet.actif; anchors.horizontalCenter: parent.horizontalCenter; y: 34; width: nomOnglet.width; height: 2; radius: 1; color: c.accent }
                                MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: r.lanceur.changerEspace(onglet.modelData) }
                            }
                        }
                    }
                }
                Item {
                    id: saisie
                    visible: !r.confirme
                    x: 72; y: 8; width: onglets.x - x - 70; height: 30
                }
                Item {
                    visible: r.confirme
                    anchors.fill: parent
                    Mot {
                        objectName: "nc-spotlight-confirmation"
                        x: 34; width: choix.x - x - 14; height: 46; verticalAlignment: Text.AlignVCenter
                        text: r.confirme ? r.lanceur.resultats[r.lanceur.confirmer].suppr.libelle : ""
                        font.pixelSize: 14; font.weight: Font.Bold; color: c.encre
                    }
                    Row {
                        id: choix
                        anchors.right: parent.right; anchors.rightMargin: 34; y: 10; spacing: 8
                        Bouton { text: Reglages.t("Annuler", "Cancel"); onClic: r.lanceur.echap() }
                        Bouton { text: Reglages.t("Supprimer", "Delete"); vif: true; onClic: r.lanceur.valider(r.lanceur.confirmer, false) }
                    }
                }
            }
        }

        // ── L'horizon : la pilule, telle qu'elle était ──
        Item {
            width: r.lanceur.largeurPilule / r.echelle; height: 30; x: 338 - width / 2
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath { fillColor: c.papier; strokeColor: c.filet; PathSvg { path: c.trapeze(r.lanceur.largeurPilule / r.echelle, 30, 16, 7) } }
            }
            Row {
                anchors.centerIn: parent; spacing: 5
                Shape {
                    width: 15; height: 15; anchors.verticalCenter: parent.verticalCenter
                    ShapePath { strokeWidth: -1; fillColor: c.accent; PathSvg { path: c.soleil } }
                }
                Mot { anchors.verticalCenter: parent.verticalCenter; text: Etat.heure; font.pixelSize: 17; font.weight: Font.Bold; font.features: ({ "tnum": 1 }); color: c.encre }
                Mot { anchors.verticalCenter: parent.verticalCenter; text: Etat.dateCourte; font.pixelSize: 12; visible: r.lanceur.largeurPilule > 160 && Reglages.val("ILE_DATE", "oui") !== "non" }
            }
        }
    }
}
