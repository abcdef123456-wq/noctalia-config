// Lanceur du thème Tokyo, « La ligne de train » : la pilule s'étire en tête de quai, le tableau descend dessous. Chaque
// résultat est une gare ; le panneau allumé glisse sur la ligne et s'arrête sur celui qui est choisi.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(680 * echelle)
    readonly property int hauteurVoulue: Math.ceil((ouvert ? basCorps + 30 : 40) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: PetalePanneaux.mono, weight: Font.DemiBold, pixelSize: 17 })
    readonly property color encreInvite: c.sec
    readonly property Component curseur: Item {
        width: 2; visible: p.lanceur.actif && p.lanceur.q !== ""
        Rectangle { y: 2; width: 2; height: parent.height - 4; color: c.accent }
    }
    PaletteTokyo { id: c }

    // ── Taille : 664 px de tableau et la lueur du panneau, moins sur un petit écran ; cinq gares, les suivantes défilent ──
    readonly property real echelle: Math.min(1, (lanceur.place.width - 12) / 680, lanceur.place.height / 400)
    readonly property int rangs: 5
    readonly property int pas: 90
    readonly property int hautCorps: 36
    readonly property int voie: 157 + decalage           // le milieu de la ligne
    readonly property int hauteurAvis: lanceur.reponse === "" ? 0 : Math.min(texteReponse.lineCount * 18 + 50, nombre > 0 ? 134 : 310)
    readonly property int decalage: hauteurAvis > 0 ? hauteurAvis + 12 : 0
    readonly property int basCorps: hautCorps + (nombre > 0 || rien ? 188 : 12) + decalage

    // ── Résultats ──
    readonly property int nombre: lanceur.resultats.length
    readonly property var choix: lanceur.resultats[lanceur.sel] ?? null
    readonly property bool confirme: lanceur.confirmer >= 0 && lanceur.confirmer === lanceur.sel
    property int premier: 0                  // première gare montrée, quand toutes ne tiennent pas
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - rangs, Math.max(lanceur.sel - rangs + 1, Math.min(premier, lanceur.sel))))
    }
    onNombreChanged: cadrer()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } function onQChanged() { p.suivre() } }
    function choisir(rang) { lanceur.sel = Math.max(0, Math.min(nombre - 1, rang)) }
    // ← → suivent la ligne quand le champ n'en veut pas : le curseur est déjà au bout du texte de ce côté
    function glisser(e, sens) {
        e.accepted = nombre > 0 && !(e.modifiers & ~Qt.KeypadModifier)
        if (e.accepted) choisir(lanceur.sel + sens)
    }
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }
    function image(x) { const i = x?.icone || ""; return i.toLowerCase().endsWith(".jxl") ? "" : i }
    // Ce que font les touches, quand ce n'est pas seulement « Entrée » (« ↵ nouvelle · Ctrl ↵ y aller »)
    readonly property string consigne: confirme ? Reglages.t("Entrée : supprimer. Échap : annuler.", "Enter: delete. Esc: cancel.")
        : (choix?.aide || "").split("·").map(x => x.trim()).filter(x => x !== "" && x !== "↵" && !x.startsWith("Alt P")).join(" · ")

    // ── Le tableau : descendu dès qu'il y a quelque chose à montrer, rentré quand la saisie est vide ──
    readonly property bool plein: nombre > 0 || lanceur.reponse !== ""
    property bool ouvert: false
    property bool rien: false                // « Rien pour… » : seulement si ça dure (une recherche de fichiers prend un instant)
    onPleinChanged: suivre()
    // Ile.qml fait encore glisser l'ancienne recherche de Tokyo depuis la droite ; la tête, elle, sort de la pilule : on l'annule
    property Translate poussee: null
    Component.onCompleted: { poussee = lanceur.transform[0] ?? null; cadrer(); suivre() }
    function suivre() {
        if (plein) { rien = false; ouvert = true }
        else if (lanceur.q === "") { rien = false; ouvert = false }
    }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.ouvert = true } }

    // ── Mouvement : la tête s'étire (240 ms), le tableau descend, le panneau s'allume, la ligne part ; à rebours à la fermeture ──
    component Glisse: NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    component Fondu: NumberAnimation { duration: 130 }
    function phase(v, debut, fin) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, (v - debut) / (fin - debut))), 3) }
    readonly property real etire: phase(lanceur.avancement, 0, .6)
    property real descente: ouvert ? 1 : 0
    Behavior on descente { enabled: p.lanceur.anime; NumberAnimation { duration: 300 } }
    readonly property real ouverture: Math.min(descente, (lanceur.avancement - .2) / .8)
    readonly property real deroule: phase(ouverture, 0, .55)
    readonly property real allume: phase(ouverture, .3, .75)
    readonly property real parcours: phase(ouverture, .35, 1)

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: c.rond; font.weight: Font.Medium; font.pixelSize: 12
        color: c.sec; elide: Text.ElideRight
    }
    component Panneau: Rectangle {           // un panneau de gare : cadre de métal, plaque lumineuse
        id: panneau
        property bool lumineux: true
        property color teinte: c.lueur
        property color centre: c.lueurVive
        radius: 8; color: c.metal; border.width: 1; border.color: c.filet
        Rectangle {
            anchors.fill: parent; anchors.margins: 4; radius: 5
            gradient: Gradient {
                GradientStop { position: 0; color: panneau.teinte }
                GradientStop { position: .42; color: panneau.centre }
                GradientStop { position: 1; color: panneau.teinte }
            }
        }
    }
    component Icone: Item {                  // l'icône d'un résultat, dans une gare ou en grand
        id: icone
        property var resultat: null
        property int taille: 16
        property color ton: c.nuit
        width: taille; height: taille
        Image {
            id: dessin
            anchors.fill: parent
            source: p.image(icone.resultat); sourceSize: Qt.size(2 * icone.taille, 2 * icone.taille); visible: status === Image.Ready
        }
        Ico { anchors.centerIn: parent; visible: !dessin.visible && !icone.resultat?.emoji; nom: icone.resultat?.glyphe || "search"; taille: icone.taille; color: icone.ton }
        Text { objectName: "nc-spotlight-emoji"; textFormat: Text.PlainText; anchors.centerIn: parent; visible: !!icone.resultat?.emoji; text: icone.resultat?.emoji || ""; font.pixelSize: icone.taille - 1 }
    }
    component Touche: Rectangle {            // les deux touches d'une suppression à confirmer
        id: touche
        property string texte
        property bool forte: false
        signal clic()
        width: 104; height: 26; radius: 6
        color: forte ? PetalePanneaux.danger : appui.containsMouse ? Qt.alpha(c.nuit, .14) : "transparent"
        border.width: forte && !appui.containsMouse ? 0 : 1.5; border.color: c.nuit
        Mot { anchors.centerIn: parent; text: touche.texte; font.pixelSize: 13; font.weight: Font.ExtraBold; color: touche.forte ? c.surPlein(PetalePanneaux.danger) : c.nuit }
        MouseArea { id: appui; anchors.fill: parent; hoverEnabled: true; onClicked: touche.clic() }
    }

    Item {
        width: 680; height: p.basCorps + 30
        scale: p.echelle; transformOrigin: Item.TopLeft
        transform: Translate { x: -(p.poussee?.x ?? 0) }

        // ── Le tableau ──
        Shape {
            id: corps
            readonly property int h: p.basCorps - p.hautCorps
            x: 8; y: p.hautCorps; width: 664; height: h
            visible: p.deroule > 0
            opacity: Math.min(1, 8 * p.deroule)
            transform: Scale { origin.x: 332; xScale: .73 + .27 * p.deroule; yScale: .1 + .9 * p.deroule }
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: c.papier; strokeColor: c.filet; strokeWidth: 1
                PathSvg { path: `M.5 6.5A6 6 0 0 1 6.5 .5H657.5A6 6 0 0 1 663.5 6.5V${corps.h - 8.5}L655.5 ${corps.h - .5}H8.5L.5 ${corps.h - 8.5}Z` }
            }
            ShapePath {
                fillColor: c.fond; strokeWidth: -1
                PathSvg { path: `M1 6H663V${corps.h - 8.7}L655.3 ${corps.h - 1}H8.7L1 ${corps.h - 8.7}Z` }
            }
        }
        MouseArea {                          // un clic sur le tableau ne ferme pas le lanceur ; la molette suit la ligne
            property real cumul: 0
            x: 8; y: p.hautCorps; width: 664; height: corps.h; enabled: p.ouvert
            onWheel: e => {
                cumul += e.angleDelta.y || e.angleDelta.x
                const crans = Math.trunc(cumul / 120)
                cumul -= crans * 120
                if (p.nombre > 0) p.choisir(p.lanceur.sel - crans)
            }
        }

        // ── La tête : les deux bouts du toit de la pilule s'écartent, le milieu s'étire ──
        Item {
            id: tete
            readonly property real l: p.lanceur.largeurPilule / p.echelle * (1 - p.etire) + 484 * p.etire
            readonly property real h: p.lanceur.hauteurPilule / p.echelle
            readonly property real y1: h - .5
            readonly property real s: Math.min(9, y1 / 6)
            readonly property real b: .5 + .9 * s
            readonly property real coin: Math.min(12, y1 / 4)
            MouseArea { x: 98; width: 484; height: tete.h }
            Rectangle {
                x: 340 - tete.l / 2 + 59; width: 1; y: tete.b - .5; height: tete.h - y; color: c.filet
                transform: Scale { xScale: tete.l - 88 }
                Rectangle { y: 1; width: 1; height: parent.height - 2; color: c.papier }
            }
            Shape {
                x: 340 - tete.l / 2; width: 60; height: tete.h
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: c.papier; strokeColor: c.filet; strokeWidth: 1
                    PathSvg { path: `M60 ${tete.y1}H${tete.coin}L.5 ${tete.y1 - tete.coin}V${tete.b}H${2 * tete.s}v${-tete.s * .55}h${2 * tete.s}v${tete.s * .55}h${tete.s}V.5h${3 * tete.s}V${tete.b}h${tete.s}v${-tete.s * .4}h${2 * tete.s}v${tete.s * .4}H60` }
                }
            }
            Shape {
                x: 340 + tete.l / 2 - 30; width: 30; height: tete.h
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: c.papier; strokeColor: c.filet; strokeWidth: 1
                    PathSvg { path: `M0 ${tete.b}H${29.5 - 3 * tete.s}v${-tete.s * .4}h${2 * tete.s}v${tete.s * .4}H29.5V${tete.y1 - tete.coin}L${29.5 - tete.coin} ${tete.y1}H0` }
                }
            }
        }
        Rectangle {                          // la tête et le tableau ne font qu'un
            x: 98; y: Math.floor(tete.y1 - tete.coin); width: 484; height: p.hautCorps + 2 - y
            opacity: corps.opacity
            color: c.papier
            transform: Scale { origin.x: 242; xScale: tete.l / 484 }
            Rectangle { width: 1; height: parent.height - 1; color: c.filet }
            Rectangle { x: 483; width: 1; height: parent.height - 1; color: c.filet }
        }

        Item {
            x: 98; width: 484; height: tete.h
            opacity: Math.max(0, 4 * p.etire - 3)
            readonly property real rentre: (484 - tete.l) / 2      // la saisie suit un bout du toit, les onglets l'autre
            Ico { x: 17 + parent.rentre; y: 2; height: parent.height; nom: "linear_scale"; taille: 17; color: c.accent }
            Rectangle { x: 41 + parent.rentre; y: 7; width: 2; height: 19; color: c.accent; visible: p.lanceur.actif && p.lanceur.q === "" }     // devant l'invite, pas dessus
            Item { id: saisie; x: 46 + parent.rentre; y: 4; width: 426 - onglets.width; height: parent.height - 5
                   Keys.onLeftPressed: e => p.glisser(e, -1)
                   Keys.onRightPressed: e => p.glisser(e, 1) }
            Row {
                id: onglets
                objectName: "nc-lanceur-onglets"
                x: 472 - parent.rentre - width; y: 6; spacing: 2
                Repeater {
                    model: p.lanceur.espaces
                    Rectangle {
                        id: onglet
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        width: nomOnglet.implicitWidth + 32; height: 22; radius: 11
                        color: actif ? PetalePanneaux.fondDoux : "transparent"
                        Rectangle { x: 6; y: 5; width: 12; height: 12; radius: 6; color: "transparent"; border.width: 3
                                    border.color: onglet.modelData === "applis" ? c.accent : onglet.modelData === "fichiers" ? PetalePanneaux.sarcelle : PetalePanneaux.ambre }
                        Mot { id: nomOnglet; x: 23; height: 22; verticalAlignment: Text.AlignVCenter; text: p.nomEspace(onglet.modelData)
                              font.family: PetalePanneaux.mono; font.weight: onglet.actif ? Font.Bold : Font.Medium; color: onglet.actif || zoneOnglet.containsMouse ? c.encre : c.sec }
                        MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                    }
                }
            }
        }

        // ── La réponse de l'aide : un panneau d'information au-dessus de la ligne ──
        Panneau {
            visible: p.hauteurAvis > 0
            opacity: p.allume
            x: 22; y: 48; width: 636; height: p.hauteurAvis
            Ico { x: 15; y: 13; nom: "info"; taille: 20; color: c.nuit }
            Mot { objectName: "nc-spotlight-reponse"; x: 45; y: 12; width: 570; height: 22; verticalAlignment: Text.AlignVCenter
                  text: p.lanceur.titreReponse; font.pixelSize: 16; font.weight: Font.ExtraBold; color: c.nuit }
            Flickable {
                id: defilement
                x: 45; y: 37; width: 570; height: Math.floor((parent.height - 48) / 18) * 18      // des lignes entières
                contentHeight: texteReponse.lineCount * 18; clip: true
                boundsBehavior: Flickable.StopAtBounds
                Mot { id: texteReponse; width: 562; text: p.lanceur.reponse; font.pixelSize: 13; color: c.nuit; wrapMode: Text.Wrap; elide: Text.ElideNone
                      lineHeightMode: Text.FixedHeight; lineHeight: 18 }
            }
            Rectangle {                      // où l'on en est, quand tout ne tient pas
                visible: defilement.visibleArea.heightRatio < 1
                x: 621; y: 37; width: 3; height: defilement.height; radius: 1.5; color: Qt.alpha(c.nuit, .2)
                Rectangle { width: 3; radius: 1.5; color: c.nuit; height: parent.height * defilement.visibleArea.heightRatio; y: parent.height * defilement.visibleArea.yPosition }
            }
        }

        // ── La ligne et ses gares : rien n'y bouge, sauf quand elle défile ; le panneau couvre la gare choisie ──
        Item {
            x: 9; y: p.hautCorps + 1; width: 662; height: corps.h - 2
            visible: p.nombre > 0
            opacity: panneauChoix.opacity
            clip: true
            Item {
                id: ligne
                readonly property int axe: 160 + p.lanceur.sel * p.pas              // le milieu du panneau, d'où part la ligne
                readonly property int depart: p.lanceur.sel > 0 ? 62 : axe
                readonly property int fin: 243 + Math.max(0, p.nombre - 1) * p.pas
                readonly property real tracee: axe + (fin - axe) * p.parcours
                x: (p.rangs - Math.min(p.rangs, p.nombre)) * p.pas / 2 - p.premier * p.pas - 9; y: -p.hautCorps - 1
                Behavior on x { enabled: p.lanceur.anime && p.ouverture === 1; Glisse {} }
                Rectangle {
                    x: ligne.depart; y: p.voie - 7; width: ligne.fin - x; height: 14; color: c.accent
                    transform: Scale { xScale: (ligne.tracee - ligne.depart) / (ligne.fin - ligne.depart) }
                }
                Repeater {
                    model: p.lanceur.resultats
                    Item {
                        id: gare
                        required property var modelData
                        required property int index
                        readonly property bool montree: index >= p.premier && index < p.premier + p.rangs
                        readonly property real eclaire: p.phase(p.ouverture, .4 + .1 * Math.min(4, Math.abs(index - p.lanceur.sel)), .65 + .1 * Math.min(4, Math.abs(index - p.lanceur.sel)))
                        Repeater {           // chaque gare a deux places : avant le panneau, et après
                            model: 2
                            Item {
                                id: arret
                                required property int index
                                readonly property bool apres: index === 1
                                // le nom monte à 45° : jusqu'au haut du tableau, au panneau ou au bord
                                readonly property int place: !apres && gare.index === p.lanceur.sel - 1 ? 74 : gare.index === p.premier + p.rangs - 1 ? 86 : 112
                                x: (apres ? 243 : 62) + gare.index * p.pas; y: p.voie
                                opacity: gare.montree && (apres ? gare.index > p.lanceur.sel : gare.index < p.lanceur.sel) ? 1 : 0
                                visible: opacity > 0
                                Behavior on opacity { enabled: p.lanceur.anime; Fondu {} }
                                Item {
                                    opacity: gare.eclaire
                                    Rectangle { x: -17; y: -17; width: 34; height: 34; radius: 17; color: c.fond }
                                    Rectangle { x: -14.5; y: -14.5; width: 29; height: 29; radius: 14.5; color: c.lueur; border.width: 3.5; border.color: c.accent }
                                    Icone { x: -8; y: -8; resultat: gare.modelData }
                                    Mot {
                                        x: 5; y: -27 - height / 2; width: arret.place; height: 20; verticalAlignment: Text.AlignVCenter
                                        transformOrigin: Item.Left; rotation: -45
                                        text: gare.modelData.titre; font.pixelSize: 14; font.weight: Font.ExtraBold; color: c.encre
                                    }
                                    Mot { x: -43; y: 23; width: 86; text: gare.modelData.sous || ""; horizontalAlignment: Text.AlignHCenter
                                          wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 15 }
                                }
                                LanceurZone { x: -43; y: -108; width: 86; height: 166; lanceur: p.lanceur; rang: gare.index }
                            }
                        }
                    }
                }
            }
        }

        // ── Le panneau de gare, allumé sur le résultat choisi ──
        Item {
            id: panneauChoix
            x: 35 + ((p.rangs - Math.min(p.rangs, p.nombre)) / 2 + p.lanceur.sel - p.premier) * p.pas; y: 48 + p.decalage
            Behavior on x { enabled: p.lanceur.anime && p.ouverture === 1; Glisse {} }
            width: 250; height: 186
            visible: p.nombre > 0
            opacity: Math.min(1, 2.5 * p.allume)
            readonly property color ton: p.confirme ? PetalePanneaux.danger : c.accent
            Repeater {                       // sa lueur sur le tableau
                model: 9
                Rectangle {
                    required property int index
                    readonly property int bord: 2 * index + 2
                    x: -bord; y: -bord; width: 250 + 2 * bord; height: 186 + 2 * bord; radius: 8 + bord
                    color: Qt.alpha(panneauChoix.ton, .075 * Math.exp(-bord * bord / 150))
                }
            }
            Panneau { anchors.fill: parent }
            LanceurZone { anchors.fill: parent; lanceur: p.lanceur; rang: p.lanceur.sel }

            Rectangle {
                x: 15; y: 15; width: 48; height: 48; radius: 11; color: Qt.alpha("#ffffff", .5); border.width: 4; border.color: panneauChoix.ton
                Icone { anchors.centerIn: parent; resultat: p.choix; taille: 28 }
            }
            Mot {
                objectName: p.confirme ? "nc-spotlight-confirmation" : ""
                x: 74; y: p.confirme ? 13 : p.choix?.sous ? 14 : 23; width: (moins.visible ? moins.x - 4 : 238) - x; height: p.confirme ? 52 : 32; verticalAlignment: Text.AlignVCenter
                text: p.confirme ? p.choix?.suppr?.libelle ?? "" : p.choix?.titre ?? ""
                font.pixelSize: p.confirme ? 15 : 28; font.weight: Font.ExtraBold; color: c.nuit
                fontSizeMode: p.confirme ? Text.FixedSize : Text.HorizontalFit; minimumPixelSize: 16
                wrapMode: p.confirme ? Text.Wrap : Text.NoWrap; maximumLineCount: p.confirme ? 3 : 1; lineHeight: p.confirme ? .8 : 1
            }
            Mot { x: 75; y: 46; width: 163; visible: !p.confirme; text: p.choix?.sous || ""; font.pixelSize: 13; color: c.nuit }
            Mot { x: 16; y: 74; width: 218; text: p.consigne; color: c.nuit }
            Ico {
                id: moins
                objectName: "nc-spotlight-moins"
                visible: !!p.choix?.suppr && !p.confirme
                x: 214; y: 12; width: 24; height: 24; nom: "delete"; taille: 18; color: zoneMoins.containsMouse ? PetalePanneaux.danger : c.nuit
                MouseArea { id: zoneMoins; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(p.lanceur.sel) }
            }

            Repeater {                       // la ligne passe devant la plaque, sauf au terminus
                model: 2
                Rectangle {
                    required property int index
                    x: index ? 125 : -1; y: 102; width: 126; height: 14; color: c.accent
                    opacity: (index ? p.lanceur.sel < p.nombre - 1 : p.lanceur.sel > 0) ? 1 : 0
                    Behavior on opacity { enabled: p.lanceur.anime; Fondu {} }
                    transform: Scale { xScale: index ? Math.min(1, (ligne.tracee - ligne.axe) / 126) : 1 }
                }
            }
            Rectangle { x: 111; y: 95; width: 28; height: 28; radius: 8; color: c.lueurVive
                        Rectangle { x: 3; y: 3; width: 22; height: 22; radius: 5.5; color: c.nuit } }

            Repeater {                       // la gare d'avant, celle d'après
                model: p.confirme ? [] : [-1, 1]
                Item {
                    id: voisine
                    required property int modelData
                    readonly property var resultat: p.lanceur.resultats[p.lanceur.sel + modelData] ?? null
                    readonly property bool avant: modelData < 0
                    visible: !!resultat
                    x: avant ? 10 : 240 - width; y: 144; width: Math.min(114, nomVoisine.implicitWidth + 22); height: 26
                    Ico { x: voisine.avant ? 0 : parent.width - 18; height: 26; width: 18; nom: voisine.avant ? "chevron_left" : "chevron_right"; taille: 18; color: c.nuit }
                    Mot { id: nomVoisine; x: voisine.avant ? 18 : 2; width: parent.width - 20; height: 26; verticalAlignment: Text.AlignVCenter
                          horizontalAlignment: voisine.avant ? Text.AlignLeft : Text.AlignRight
                          text: voisine.resultat?.titre ?? ""; font.pixelSize: 13; font.weight: Font.ExtraBold; color: Qt.alpha(c.nuit, zoneVoisine.containsMouse ? 1 : .86) }
                    MouseArea { id: zoneVoisine; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: p.choisir(p.lanceur.sel + voisine.modelData) }
                }
            }
            Touche { visible: p.confirme; x: 15; y: 142; texte: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
            Touche { visible: p.confirme; x: 131; y: 142; forte: true; texte: Reglages.t("Supprimer", "Delete"); onClic: p.lanceur.valider(p.lanceur.confirmer, false) }

            Rectangle { anchors.fill: parent; radius: 8; color: c.metal; opacity: .75 * (1 - p.allume); visible: opacity > 0 }        // pas encore allumé
        }

        // ── Rien trouvé : la ligne en pointillé, le panneau éteint ──
        Item {
            visible: p.rien
            opacity: p.allume
            x: 9; y: p.voie - 7; width: 662
            Repeater {
                model: 27
                Rectangle { required property int index; x: 11 + 24 * index; width: 16; height: 14; color: c.filet }
            }
            Panneau {
                x: 151; y: 48 - p.voie + 7; width: 360; height: 186
                teinte: c.mel(c.lueur, .72, c.nuit); centre: c.mel(c.lueur, .8, c.nuit)
                Mot { x: 16; y: 18; width: 328; height: 36; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                      text: Reglages.t("Rien pour «\u00a0", "Nothing for “") + p.lanceur.q + Reglages.t("\u00a0»", "”")
                      font.pixelSize: 26; font.weight: Font.ExtraBold; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 16; color: c.nuit }
                Repeater {
                    model: 14
                    Rectangle { required property int index; x: 16 + 24 * index; y: 102; width: 16; height: 14; color: Qt.alpha(c.nuit, .4) }
                }
                Mot { x: 16; y: 131; width: 328; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; font.pixelSize: 13; color: c.nuit
                      lineHeightMode: Text.FixedHeight; lineHeight: 18
                      text: Reglages.t("Essaie un autre mot, ou change de ligne\navec Tab\u00a0: ", "Try another word, or change lines\nwith Tab: ")
                            + p.lanceur.espaces.filter(x => x !== p.lanceur.espace).map(p.nomEspace).join(", ") + "." }
            }
        }
    }
}
