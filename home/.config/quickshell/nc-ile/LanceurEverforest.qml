// Lanceur du thème Forêt, « le tas de bois » : chaque résultat est une bûche vue par le bout ; celle qu’on choisit sort du
// tas, son bois s’éclaire et montre la mousse de son dos. Les petites bûches des creux ne servent qu’à remplir.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes
import "DessinEverforest.js" as Dessin

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(680 * echelle)
    readonly property int hauteurVoulue: Math.ceil((bas + 20) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: police, weight: Font.Medium, pixelSize: 21 })
    readonly property color encreInvite: PetalePanneaux.secondaire
    readonly property Component curseur: Item { width: 2; visible: p.lanceur.actif && p.lanceur.q !== ""; Rectangle { x: 2; width: 2; height: parent.height; radius: 1; color: p.accent } }
    readonly property real echelle: Math.min(1, (lanceur.place.width - 8) / 680, lanceur.place.height / 394)
    readonly property string police: PetalePanneaux.titre

    // ── Couleurs : le bois vient de l’encre et de l’ambre de la palette. Il reste sombre dans l’abri, même en mode clair ──
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color accent: PetalePanneaux.accent
    readonly property color danger: PetalePanneaux.danger
    readonly property bool nuit: papier.hslLightness < .5
    readonly property color clair: nuit ? encre : papier
    readonly property color fonce: nuit ? papier : encre
    function mel(a, b, part) { return Qt.tint(b, Qt.alpha(a, part)) }        // part de a dans b
    readonly property color ambre: nuit ? PetalePanneaux.ambre : Qt.hsla(PetalePanneaux.ambre.hslHue, .8, .58, 1)
    readonly property color mousse: nuit ? accent : mel(accent, clair, .55)
    readonly property color bois: mel(clair, ambre, .56)
    readonly property color brun: mel(mel(bois, PetalePanneaux.couleursFond ? ambre : PetalePanneaux.boisRose, .55), "black", .42)
    readonly property color aubier: mel(clair, ambre, .72)
    readonly property color cerne: mel(mel(bois, brun, .6), bois, .46)
    readonly property color boisSombre: mel(brun, fonce, .62)
    readonly property color lisere: mel(mel(bois, brun, .22), fonce, .72)
    readonly property color ecorce: mel(mel(brun, fonce, .5), "black", .7)
    readonly property color entaille: mel(fonce, "black", .4)
    readonly property color ecorceClaire: mel(mel(brun, fonce, .72), bois, .86)
    readonly property color abri: mel(fonce, "black", .34)
    readonly property color coque: nuit ? mel(papier, "black", .93) : papier

    // ── Le tas : une rangée de trois jusqu’à trois résultats, sinon deux rangées (2 et 3, puis 3 et 4) ; au-delà de sept, des
    // tas entiers se suivent. Une réponse de l’aide prend le haut de l’abri, avec quatre bûches dessous ──
    readonly property int nombre: lanceur.resultats.length
    readonly property bool repond: lanceur.reponse !== ""
    property bool rien: false                // seulement si ça dure (une recherche de fichiers prend un instant)
    readonly property bool plein: nombre > 0 || repond
    readonly property int tas: repond ? 4 : nombre > 5 ? 7 : nombre > 3 ? 5 : nombre > 0 ? 3 : 0
    property int montre: 3                   // le tas dessiné : le dernier reste pendant que l’abri se referme
    onTasChanged: if (tas > 0) montre = tas
    readonly property int pages: Math.max(1, Math.ceil(nombre / montre))
    readonly property int page: Math.max(0, Math.floor(lanceur.sel / montre))
    readonly property int hauteurAbri: rien ? 134 : repond && nombre === 0 ? Math.min(315, texteReponse.implicitHeight + 56) : montre === 3 ? 180 : 315
    readonly property bool ouvert: plein || rien || (lanceur.q !== "" && garde)
    property bool garde: false               // une saisie qui ne donne rien tout de suite ne referme pas l’abri
    readonly property int bas: ouvert ? 59 + hauteurAbri : 50
    function suivre() {
        if (plein) { rien = false; garde = true }
        else if (lanceur.q === "") { rien = false; garde = false }
    }
    onPleinChanged: suivre()
    Component.onCompleted: { if (tas > 0) montre = tas; suivre() }
    Connections { target: p.lanceur; function onQChanged() { p.suivre() } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: p.rien = true }

    // Hauteur d’un tas ; centre d’une bûche dans l’abri, compté depuis le bas du tiroir (elles sont posées au sol)
    readonly property int hauteurTas: montre === 3 || montre === 4 ? 180 : 315
    function place(i) {
        const k = i % montre, haut = montre === 5 ? 2 : montre === 7 ? 3 : 0, n = k < haut ? haut : montre - haut
        // un seul résultat : la bûche du milieu
        const rang = montre === 3 && nombre === 1 ? [1, 0, 2][k] : k < haut ? k : k - haut
        return Qt.point(317 + (rang - (n - 1) / 2) * 158, 363 - (k < haut ? 219.4 : 83) + Math.floor(i / montre) * hauteurTas)
    }
    // ← → parcourent les bûches quand le champ n’en veut pas : le curseur est déjà au bout du texte de ce côté
    function glisser(e, sens) {
        e.accepted = nombre > 0 && !(e.modifiers & ~Qt.KeypadModifier)
        if (e.accepted) lanceur.sel = Math.max(0, Math.min(nombre - 1, lanceur.sel + sens))
    }
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // ── Mouvement : la pilule s’élargit, l’abri descend, les bûches y roulent, puis la choisie avance. Tout est en place à
    // 340 ms ; à rebours à la fermeture. Rien que des positions, des angles et des opacités : aucun dessin n’est refait ──
    function phase(v, debut, fin) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, (v - debut) / (fin - debut))), 3) }
    readonly property real largeur: phase(lanceur.avancement, 0, .4)
    property real tirage: ouvert ? 1 : 0
    Behavior on tirage { enabled: p.lanceur.anime; NumberAnimation { duration: 340 } }
    readonly property real ouverture: Math.min(tirage, Math.max(0, (lanceur.avancement - .08) / .77))
    readonly property real descente: phase(ouverture, 0, .45)
    readonly property real pose: Math.max(0, Math.min(1, (lanceur.avancement - .3) / .2))      // ombre et détails, une fois la coque large
    property real basVu: bas
    Behavior on basVu { enabled: p.lanceur.anime && p.ouverture === 1; Glisse {} }
    readonly property real baisse: (lanceur.hauteurPilule / echelle) * (1 - largeur) + 50 * largeur
    readonly property bool roule: ouverture < 1 || defile.running
    component Glisse: NumberAnimation { duration: 240; easing.type: Easing.OutCubic }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: p.police; font.pixelSize: 12
        color: p.encre; elide: Text.ElideRight
    }
    component Trait: ShapePath {
        property string d
        fillColor: "transparent"; strokeColor: "transparent"; strokeWidth: -1; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        PathSvg { path: parent.d }
    }

    // Une bûche entière, cernes et fentes ; vive : bois clair
    component Bois: Shape {
        id: rond
        property int graine: 1
        property bool vive: false
        readonly property var d: Dessin.buche(78, graine, 80)
        width: 160; height: 160
        preferredRendererType: Shape.CurveRenderer
        ShapePath { fillColor: rond.vive ? p.ecorceClaire : p.ecorce; strokeColor: p.entaille; strokeWidth: .8; PathSvg { path: rond.d.ecorce } }
        ShapePath { fillColor: "transparent"; strokeColor: Qt.alpha(p.entaille, .85); strokeWidth: 1.6; capStyle: ShapePath.RoundCap; PathSvg { path: rond.d.entailles } }
        ShapePath {
            strokeColor: rond.vive ? p.aubier : p.lisere; strokeWidth: 1.5
            fillGradient: RadialGradient {
                centerX: 76; centerY: rond.vive ? 73 : 70; focalX: centerX; focalY: centerY; centerRadius: rond.vive ? 87 : 97
                GradientStop { position: 0; color: rond.vive ? p.mel(p.bois, p.ambre, .82) : p.boisSombre }
                GradientStop { position: rond.vive ? .34 : .7; color: rond.vive ? p.bois : p.boisSombre }
                GradientStop { position: 1; color: rond.vive ? p.aubier : p.mel(p.bois, p.fonce, .12) }
            }
            PathSvg { path: rond.d.bois }
        }
        ShapePath { fillColor: "transparent"; strokeColor: Qt.alpha(rond.vive ? p.cerne : p.mel(p.lisere, p.boisSombre, .62), .62); strokeWidth: .85; PathSvg { path: rond.d.cernes } }
        ShapePath { fillColor: "transparent"; strokeColor: Qt.alpha(rond.vive ? p.cerne : p.mel(p.lisere, p.boisSombre, .62), .85); strokeWidth: 1.35; PathSvg { path: rond.d.gros } }
        ShapePath { fillColor: rond.vive ? p.brun : p.mel(p.boisSombre, "black", .5); strokeWidth: -1; PathSvg { path: rond.d.fentes } }
    }

    // Ce qui est écrit sur une bûche, autour de son centre
    component Etiquette: Item {
        id: mots
        property var c: null                 // le résultat
        property bool vive: false
        readonly property color ton: vive ? p.fonce : p.clair
        // « ↵ installer » : ce que fait Entrée, quand ce n’est pas seulement ouvrir
        readonly property string aide: vive ? (c?.aide || "↵").split(" · ")[0].trim() : "↵"
        Image {
            id: icone
            x: -14; y: -57; width: 28; height: 28
            source: (mots.c?.icone || "").toLowerCase().endsWith(".jxl") ? "" : (mots.c?.icone || "")
            sourceSize: Qt.size(56, 56); visible: status === Image.Ready
        }
        Ico { x: -16; y: -59; width: 32; height: 32; visible: !!mots.c && !icone.visible && !mots.c.emoji; nom: mots.c?.glyphe || "search"
              taille: mots.vive ? 27 : 24; color: mots.vive ? p.mel(p.mousse, p.fonce, .12) : p.mousse }
        Mot { objectName: "nc-spotlight-emoji"; x: -20; y: -60; width: 40; horizontalAlignment: Text.AlignHCenter; visible: !!mots.c?.emoji
              text: mots.c?.emoji || ""; font.pixelSize: 25 }
        Column {
            x: -62; y: -24; width: 124
            Mot {
                id: nom
                // En grand sur une ligne ; un nom long (fichier) passe en plus petit, sur deux
                readonly property bool long: taille.advanceWidth > 122
                TextMetrics { id: taille; font.family: p.police; font.weight: Font.Bold; font.pixelSize: 18; text: nom.text }
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: mots.c?.titre ?? ""; color: mots.ton
                font.pixelSize: long ? 14 : mots.vive ? 18 : 17; font.weight: mots.vive ? Font.Bold : Font.Medium
                lineHeightMode: Text.FixedHeight; lineHeight: long ? 17 : 25
                wrapMode: long ? Text.Wrap : Text.NoWrap; maximumLineCount: 2
            }
            Mot {
                x: 7; width: 110; horizontalAlignment: Text.AlignHCenter; visible: text !== ""
                text: (mots.c?.sous ?? "").replace(/ (d[eu]s?|et|à|en|of|and|to) /g, " $1\u00a0"); color: mots.ton        // pas de « de » seul en bout de ligne
                lineHeightMode: Text.FixedHeight; lineHeight: 15
                wrapMode: Text.Wrap; maximumLineCount: nom.long || mots.aide !== "↵" ? 1 : 2
            }
            Mot {
                x: 7; width: 110; horizontalAlignment: Text.AlignHCenter; visible: mots.aide !== "↵"
                text: mots.aide; color: mots.ton; font.weight: Font.Bold
                lineHeightMode: Text.FixedHeight; lineHeight: 16
            }
        }
    }

    // La bûche choisie, devant le tas et le cadre. Deux se relaient : l’une avance quand l’autre rentre
    component Choisie: Item {
        id: devant
        property bool enTete: false
        property int rang: 0
        readonly property Item fente: rang < 7 && rang < p.montre ? fentes.itemAt(rang) : rang - p.montre < suite.count ? suite.itemAt(rang - p.montre) : null
        readonly property var resultat: p.lanceur.resultats[rang] ?? null
        readonly property bool confirme: !!resultat && rang === p.lanceur.confirmer
        property real sortie: enTete && resultat ? 1 : 0
        Behavior on sortie { enabled: p.lanceur.anime; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        readonly property real v: Math.min(sortie, p.phase(p.ouverture, .72, 1))
        x: fente ? fente.x : 0
        y: (fente ? fente.y : 0) + 7 * v
        z: enTete ? 1 : 0
        visible: v > 0
        opacity: v
        Item {
            x: -100; y: -118; width: 200; height: 226
            scale: 1 + .045 * (devant.v - 1)
            layer.enabled: devant.v < 1 || p.roule; layer.smooth: true
            Shape {
                id: moussu
                readonly property var d: Dessin.dos(81.5, 100, 18)
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {                  // son ombre sur le tas
                    strokeWidth: -1
                    fillGradient: RadialGradient {
                        centerX: 100; centerY: 129; focalX: 100; focalY: 129; centerRadius: 95
                        GradientStop { position: .72; color: Qt.rgba(0, 0, 0, .72) }
                        GradientStop { position: .84; color: Qt.rgba(0, 0, 0, .42) }
                        GradientStop { position: .93; color: Qt.rgba(0, 0, 0, .12) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                    PathSvg { path: "M5 129a95 95 0 0 1 190 0a95 95 0 0 1 -190 0Z" }
                }
                ShapePath { fillColor: p.mel(p.ecorceClaire, p.entaille, .72); strokeWidth: -1; PathSvg { path: moussu.d.flanc } }
                ShapePath { fillColor: "transparent"; strokeColor: Qt.alpha(p.entaille, .7); strokeWidth: 1.4; capStyle: ShapePath.RoundCap; PathSvg { path: moussu.d.veines } }
                ShapePath { fillColor: p.mel(p.mousse, p.fonce, .4); strokeWidth: -1; PathSvg { path: moussu.d.mousse[0] } }
                ShapePath { fillColor: p.mel(p.mousse, p.fonce, .66); strokeWidth: -1; PathSvg { path: moussu.d.mousse[1] } }
                ShapePath { fillColor: p.mel(p.mousse, p.fonce, .92); strokeWidth: -1; PathSvg { path: moussu.d.mousse[2] } }
                ShapePath { fillColor: "transparent"; strokeColor: Qt.alpha(p.mel(p.mousse, p.clair, .75), .6); strokeWidth: 1; capStyle: ShapePath.RoundCap; PathSvg { path: moussu.d.brins } }
            }
            Bois { x: 20; y: 38; scale: 1.045; vive: true }
        }
        LanceurZone { id: zone; x: -78; y: -78; width: 156; height: 156; lanceur: p.lanceur; rang: devant.rang; enabled: devant.enTete
                      containmentMask: QtObject { function contains(q: point): bool { return Math.hypot(q.x - 78, q.y - 78) < 78 } } }
        Etiquette { visible: !devant.confirme; vive: true; c: devant.resultat }
        // La suppression, sur les résultats qui en ont une
        Rectangle {
            objectName: "nc-spotlight-moins"
            visible: !!devant.resultat?.suppr && !devant.confirme && devant.enTete
            x: -10; y: 47; width: 20; height: 20; radius: 10
            color: zoneMoins.containsMouse ? p.danger : "transparent"; border.width: 1.5; border.color: p.fonce
            Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: p.fonce }
            MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(devant.rang) }
        }
        Item {
            visible: devant.confirme
            Mot {
                objectName: "nc-spotlight-confirmation"
                x: -58; y: -58; width: 116; height: 62; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: devant.confirme ? devant.resultat.suppr.libelle.replace(/« /g, "«\u00a0").replace(/ ([»?!:])/g, "\u00a0$1") : ""
                font.pixelSize: 14; font.weight: Font.Bold; color: p.fonce
                lineHeightMode: Text.FixedHeight; lineHeight: 17; wrapMode: Text.Wrap; maximumLineCount: 4
            }
            Repeater {
                model: [Reglages.t("Entrée : oui", "Enter: yes"), Reglages.t("Échap : non", "Esc: no")]
                Rectangle {
                    required property string modelData
                    required property int index
                    x: index ? -44 : -55; y: index ? 37 : 10; width: index ? 88 : 110; height: 23; radius: 11.5
                    color: index ? "transparent" : p.fonce; border.width: 1.2; border.color: p.fonce
                    Mot { anchors.centerIn: parent; text: parent.modelData; font.weight: Font.Bold; color: parent.index ? p.fonce : p.bois }
                    MouseArea { anchors.fill: parent; onClicked: parent.index ? p.lanceur.echap() : p.lanceur.valider(devant.rang, false) }
                }
            }
        }
    }
    property bool releve: false              // laquelle des deux est devant
    Connections {
        target: p.lanceur
        function onSelChanged() {
            (p.releve ? premiere : seconde).rang = p.lanceur.sel
            p.releve = !p.releve
        }
    }

    // Les petites bûches des creux, en trois couches ; un tas qui change se fond dans le suivant
    component Creux: Shape {
        id: petites
        required property int cle
        required property int couche
        property int rangPage: 0
        readonly property int haut: cle === 0 ? 134 : cle === 3 ? 180 : 315
        readonly property var d: Dessin.creux(cle, couche)
        readonly property real e: p.phase(p.ouverture, .06 + .08 * couche, .62 + .08 * couche)
        width: 634; height: 315
        y: 363 - haut + rangPage * p.hauteurTas - (haut + 40) * (1 - e)
        rotation: (couche - 1) * 9 * (1 - e)
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: p.roule || opacity < 1; layer.smooth: true
        ShapePath { fillColor: p.ecorce; strokeColor: p.entaille; strokeWidth: .8; PathSvg { path: petites.d.ecorce } }
        ShapePath {
            readonly property real part: [.115, .15, .09][petites.couche]
            fillColor: p.mel(p.brun, p.mel(p.fonce, "black", .7), part * 2.2 + .04); strokeColor: p.lisere; strokeWidth: .85
            PathSvg { path: petites.d.bois }
        }
        ShapePath { fillColor: "transparent"; strokeColor: Qt.alpha(p.mel(p.lisere, p.boisSombre, .72), .8); strokeWidth: .75; PathSvg { path: petites.d.cernes } }
        ShapePath { fillColor: p.mel(p.boisSombre, "black", .5); strokeWidth: -1; PathSvg { path: petites.d.fentes } }
    }
    // Une grande bûche à sa place dans le tas, avec ou sans résultat
    component Fente: Item {
        id: fente
        property int rang: 0
        readonly property var resultat: p.lanceur.resultats[rang] ?? null
        readonly property bool presente: rang < p.pages * p.montre && !p.rien && !(p.repond && p.nombre === 0)
        readonly property point but: p.place(rang)
        // Arrivée : celles du bas d’abord ; une bûche ajoutée plus tard roule aussi à sa place
        property real naissance: 1
        readonly property real retard: (rang % p.montre < (p.montre === 5 ? 2 : p.montre === 7 ? 3 : 0) ? .18 : 0) + (rang % 5) * .02
        readonly property real e: p.phase(Math.min(naissance, p.ouverture), .08 + retard, .6 + retard)
        property real posX: but.x
        property real posY: but.y
        Behavior on posX { enabled: p.lanceur.anime && p.ouverture === 1 && fente.opacity > 0; Glisse {} }
        Behavior on posY { enabled: p.lanceur.anime && p.ouverture === 1 && fente.opacity > 0; Glisse {} }
        NumberAnimation { id: naitre; target: fente; property: "naissance"; from: 0; to: 1; duration: 340 }
        onPresenteChanged: if (presente && p.lanceur.anime && p.ouverture === 1) naitre.start()
        opacity: presente ? 1 : 0
        Behavior on opacity { enabled: p.lanceur.anime && p.ouverture === 1 && !fente.presente; NumberAnimation { duration: 160 } }
        x: 317 + (posX - 317) * (.4 + .6 * e); y: posY - (posY - 363 + p.hauteurAbri + 110) * (1 - e)
        visible: e > 0 && opacity > 0 && (Math.floor(rang / p.montre) === p.page || defile.running)
        Bois {
            x: -80; y: -80; graine: 1 + fente.rang % 7; rotation: -150 * (1 - fente.e)
            layer.enabled: p.roule || fente.e < 1 || fente.opacity < 1; layer.smooth: true
        }
        Etiquette { c: fente.resultat; visible: !!c && opacity > 0; opacity: Math.max(0, (fente.e - .86) / .14) }
        LanceurZone { x: -78; y: -78; width: 156; height: 156; lanceur: p.lanceur; rang: fente.rang; enabled: !!fente.resultat
                      containmentMask: QtObject { function contains(q: point): bool { return Math.hypot(q.x - 78, q.y - 78) < 78 } } }
    }
    component Coque: Scale { origin.x: 328; xScale: p.lanceur.largeurPilule / p.echelle / 656 * (1 - p.largeur) + p.largeur }
    component Brindille: Shape {
        property alias d: trace.path
        width: 60; height: 10; preferredRendererType: Shape.CurveRenderer
        ShapePath { fillColor: "transparent"; strokeColor: p.accent; strokeWidth: 1; capStyle: ShapePath.RoundCap; PathSvg { id: trace } }
    }

    Item {
        width: 680; height: 394
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── Le tiroir : l’abri à bûches, qui descend de derrière la saisie. Ses dessins ne changent pas de taille, il glisse ──
        Item {
            y: 26; width: 680; height: 374
            clip: true
            Item {
                id: tiroir
                x: 12; y: p.baisse + (p.basVu - 50) * p.descente - 400; width: 656; height: 374
                OmbreSakura { anchors.fill: parent; anchors.topMargin: 8; anchors.bottomMargin: -8; flou: 9; force: .42; rayon: 17; opacity: p.pose }
                Rectangle {
                    anchors.fill: parent; radius: 17
                    color: p.coque; border.width: 1; border.color: PetalePanneaux.filet
                    transform: Coque {}
                    Rectangle { x: 11; y: 1; width: 634; height: 362; color: p.abri; opacity: Math.min(1, p.descente * 2) }
                }
                MouseArea { anchors.fill: parent }       // un clic dans l’abri ne ferme pas le lanceur
                Item {
                    x: 11; width: 634; height: 363
                    clip: true
                    visible: p.ouverture > 0
                    MouseArea {              // la molette passe d’une bûche à l’autre
                        property real cumul: 0
                        anchors.fill: parent; acceptedButtons: Qt.NoButton
                        onWheel: e => {
                            cumul += e.angleDelta.y || e.angleDelta.x
                            const crans = Math.trunc(cumul / 120)
                            cumul -= crans * 120
                            if (crans !== 0 && p.nombre > 0) p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
                        }
                    }
                    Item {
                        id: tasses
                        width: 634; height: 363
                        y: -p.page * p.hauteurTas
                        Behavior on y { enabled: p.lanceur.anime; Glisse { id: defile } }
                        Repeater {
                            model: 15
                            Loader {
                                id: fonds
                                required property int index
                                readonly property int cle: [3, 5, 7, 4, 0][Math.floor(index / 3)]
                                readonly property bool actuel: cle === (p.rien ? 0 : p.montre) && !(p.repond && p.nombre === 0)
                                property bool vu: false
                                onActuelChanged: if (actuel) vu = true
                                Component.onCompleted: if (actuel) vu = true
                                active: vu
                                sourceComponent: Creux {
                                    cle: fonds.cle; couche: fonds.index % 3
                                    opacity: fonds.actuel ? 1 : 0; visible: opacity > 0 && (p.page === 0 || defile.running)
                                    Behavior on opacity { enabled: p.lanceur.anime && p.ouverture === 1; NumberAnimation { duration: 180 } }
                                }
                            }
                        }
                        Repeater {           // les tas suivants, au-delà de sept résultats
                            model: (p.pages - 1) * 3
                            Creux { required property int index; cle: p.montre; couche: index % 3; rangPage: 1 + Math.floor(index / 3)
                                    visible: p.page === rangPage || defile.running }
                        }
                        Repeater { id: fentes; model: 7; Fente { required property int index; rang: index } }      // toujours là : la frappe ne recrée rien
                        Repeater { id: suite; model: (p.pages - 1) * p.montre; Fente { required property int index; rang: p.montre + index } }
                    }
                    // ── Rien trouvé ──
                    Column {
                        x: 100; y: 363 - 134 + 38; width: 434; spacing: 6
                        opacity: p.rien ? p.phase(p.ouverture, .5, 1) : 0; visible: opacity > 0
                        Mot { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 19; font.weight: Font.Medium; color: p.clair
                              text: Reglages.t("Rien dans le tas de bois pour «\u00a0", "Nothing in the woodpile for “") + p.lanceur.q + Reglages.t("\u00a0»", "”") }
                        Mot { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 13; color: p.mel(p.clair, p.fonce, .82)
                              text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans ", "Try another word, or press Tab to search ")
                                    + p.nomEspace(p.lanceur.espaces[(p.lanceur.espaces.indexOf(p.lanceur.espace) + 1) % p.lanceur.espaces.length]) + "." }
                    }
                    // ── La réponse de l’aide, au-dessus des bûches ──
                    Rectangle {
                        objectName: "nc-spotlight-reponse"
                        visible: p.repond
                        y: 363 - p.hauteurAbri; width: 634; height: p.nombre > 0 ? 135 : p.hauteurAbri
                        color: p.abri
                        Mot { x: 22; y: 18; width: 590; text: p.lanceur.titreReponse; font.pixelSize: 14; font.weight: Font.Bold; color: p.mousse }
                        Flickable {
                            x: 22; y: 42; width: 590; height: parent.height - y - 8
                            contentHeight: texteReponse.implicitHeight; clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; font.pixelSize: 13; color: p.clair
                                  lineHeight: 1.05; wrapMode: Text.Wrap; elide: Text.ElideNone }
                        }
                    }
                }
                // Le cadre : deux coins ronds, posés sur les bûches
                Shape {
                    width: 656; height: 374; opacity: p.descente; transform: Coque {}
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { fillColor: p.coque; strokeWidth: -1; PathSvg { path: "M10.5 354V363.5H20V362.5A8.5 8.5 0 0 1 11.5 354ZM645.5 354V363.5H636V362.5A8.5 8.5 0 0 0 644.5 354Z" } }
                    ShapePath { fillColor: "transparent"; strokeColor: p.mel(PetalePanneaux.filet, p.papier, .7); strokeWidth: 1
                                PathSvg { path: "M11.5 2V354A8.5 8.5 0 0 0 20 362.5H636A8.5 8.5 0 0 0 644.5 354V2" } }
                }
                Brindille { x: 584; y: 364; opacity: p.pose; d: "M29 6.5q14 -2.5 27 -.5M37.5 5.8l4.5 -2M45 5.7l4.5 -2" }
            }
        }

        // ── La saisie ──
        Item {
            x: 12; width: 656; height: 26
            clip: true
            Rectangle { width: 656; height: 80; radius: 17; color: p.coque; border.width: 1; border.color: PetalePanneaux.filet; transform: Coque {} }
            Brindille { x: 0; y: 0; opacity: p.pose; d: "M14 3q13 2 27 -.5M20.5 3.7l4.5 -2M28 3.7l4.5 -2" }
        }
        Item {                               // le haut du cadre, d’où sortent les bûches ; il remonte quand l’abri est fermé
            x: 12; y: Math.min(0, tiroir.y + 400 - 72); width: 656; height: 72
            opacity: p.descente; visible: opacity > 0; transform: Coque {}
            Rectangle {
                x: 12; y: 48; width: 632; height: 22; opacity: .5
                gradient: Gradient { GradientStop { position: 0; color: "black" } GradientStop { position: 1; color: "transparent" } }
            }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath { fillColor: p.coque; strokeWidth: -1; PathSvg { path: "M1 26H655V57H645A9 9 0 0 0 636 48H20A9 9 0 0 0 11 57H1Z" } }
                ShapePath { fillColor: "transparent"; strokeColor: p.mel(PetalePanneaux.filet, p.papier, .7); strokeWidth: 1
                            PathSvg { path: "M11.5 57A8.5 8.5 0 0 1 20 48.5H636A8.5 8.5 0 0 1 644.5 57" } }
            }
        }
        Item {
            x: 12; width: 656; height: 50
            opacity: Math.max(0, Math.min(1, (p.lanceur.avancement - .15) / .25))
            MouseArea { anchors.fill: parent }
            Ico { x: 18; width: 24; height: 50; nom: "search"; taille: 21; graisse: 600; color: p.accent }
            Rectangle { x: 46; y: 11; width: 2; height: 28; radius: 1; color: p.accent; visible: p.lanceur.actif && p.lanceur.q === "" }     // devant l’invite, pas dessus
            Item {
                id: saisie
                x: 52; width: compte.x - x - 14; height: 50
                Keys.onLeftPressed: e => p.glisser(e, -1)
                Keys.onRightPressed: e => p.glisser(e, 1)
            }
            Mot {
                id: compte
                visible: p.nombre > p.montre
                anchors.right: onglets.left; anchors.rightMargin: visible ? 22 : 0
                width: visible ? implicitWidth : 0; height: 50; verticalAlignment: Text.AlignVCenter
                text: (p.lanceur.sel + 1) + " / " + p.nombre; color: PetalePanneaux.secondaire
            }
            Row {
                id: onglets
                objectName: "nc-lanceur-onglets"
                anchors.right: parent.right; anchors.rightMargin: 24; spacing: 30; height: 50
                Repeater {
                    model: p.lanceur.espaces
                    Mot {
                        id: onglet
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        height: 50; verticalAlignment: Text.AlignVCenter; elide: Text.ElideNone
                        text: p.nomEspace(modelData); font.pixelSize: 14; font.weight: actif ? Font.Bold : Font.Normal
                        color: actif ? p.encre : PetalePanneaux.secondaire
                        Rectangle { visible: onglet.actif; y: 36; width: parent.width; height: 2; radius: 1; color: p.accent }
                        MouseArea { anchors.fill: parent; anchors.leftMargin: -12; anchors.rightMargin: -12; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                    }
                }
            }
        }

        // ── La bûche choisie, devant tout ──
        Item {
            x: 23; y: 26 + tiroir.y + tasses.y; width: 634; height: 363
            Choisie { id: premiere; enTete: !p.releve; Component.onCompleted: rang = p.lanceur.sel }
            Choisie { id: seconde; enTete: p.releve }
        }
    }
}
