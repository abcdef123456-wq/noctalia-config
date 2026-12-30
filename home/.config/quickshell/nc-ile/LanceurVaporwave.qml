// Lanceur du thème Vaporwave, « Étagère de vidéoclub » : la fenêtre de la pilule s'élargit pour la saisie ; dessous, les
// résultats sont des cassettes empilées, vues par la tranche. Celle qu'on choisit sort de la pile et sa jaquette pivote à droite.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(920 * echelle)
    readonly property int hauteurVoulue: Math.ceil((ouverte ? sol + 10 : 58) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: teinte.incrustation, pixelSize: 38 })
    readonly property color encreInvite: teinte.sec
    readonly property Component curseur: Rectangle { width: 3; color: teinte.accent; visible: p.lanceur.actif }

    PaletteVaporwave { id: teinte }

    // ── Taille : dessinée sur 920 px, montrée aux quatre cinquièmes (736 px), moins sur un petit écran ; l'étagère porte 5 cassettes, ou ton nombre de résultats ──
    readonly property real echelle: Math.min(.8, (lanceur.place.width - 12) / 920, lanceur.place.height / 456)
    readonly property int pas: 70
    readonly property int rangsPossibles: Math.max(5, Math.floor((lanceur.place.height / echelle - 104) / pas))
    readonly property int rangsReponse: lanceur.reponse === "" ? 0 : Math.min(rangsPossibles - Math.min(2, nombre), Math.ceil((texteReponse.implicitHeight + 72) / pas))
    readonly property int rangsListe: Math.min(nombre, Math.max(5, lanceur.nbResultats), rangsPossibles - rangsReponse)
    readonly property int sol: 94 + Math.max(5, rangsListe + rangsReponse) * pas          // dessus de l'étagère

    // ── Résultats ──
    readonly property int nombre: lanceur.resultats.length
    readonly property var choix: lanceur.resultats[lanceur.sel] ?? null
    readonly property bool confirme: lanceur.confirmer >= 0
    property int premier: 0              // premier résultat montré, quand tous ne tiennent pas
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - rangsListe, Math.max(lanceur.sel - rangsListe + 1, Math.min(premier, lanceur.sel))))
    }
    onNombreChanged: cadrer()
    onRangsListeChanged: cadrer()
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // ── L'étagère : là dès qu'il y a quelque chose à montrer, partie quand la saisie est vide ──
    readonly property bool plein: nombre > 0 || lanceur.reponse !== ""
    property bool ouverte: false
    property bool rien: false            // « Rien sur l'étagère » : seulement si ça dure (une recherche de fichiers prend un instant)
    property var montre: null            // ce que montre la jaquette ; gardé pendant cet instant
    onPleinChanged: suivre()
    onChoixChanged: if (choix || lanceur.reponse !== "") montre = choix
    Component.onCompleted: suivre()
    function suivre() {
        saisieVue = lanceur.q
        if (plein) { rien = false; ouverte = true; montre = choix }
        else if (lanceur.q === "") { rien = false; ouverte = false }
    }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.ouverte = true } }

    // ── La jaquette pivote quand on change de cassette, pas quand on tape. Touche tenue : elle suit de face, sans file d'attente ──
    property string saisieVue: ""
    property real tour: 0
    NumberAnimation { id: tourne; target: p; property: "tour"; from: 52; to: 0; duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: [.2, .8, .2, 1, 1, 1] }
    Timer { id: calme; interval: 260 }
    Connections {
        target: p.lanceur
        function onSelChanged() {
            p.cadrer()
            if (p.lanceur.q !== p.saisieVue) return
            if (p.lanceur.anime && p.temps === 436 && !calme.running) tourne.restart()
            calme.restart()
        }
        function onQChanged() { p.suivre() }
    }

    // ── Mouvement (ms de la maquette) : la fenêtre s'élargit, les cassettes tombent une à une, celle du bas d'abord ──
    function phase(v, debut, duree, force) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, (v - debut) / duree)), force) }
    property real pile: ouverte ? 1 : 0
    Behavior on pile { enabled: p.lanceur.anime; NumberAnimation { duration: 400 } }
    readonly property real temps: Math.min(pile, lanceur.avancement) * 436
    readonly property real enTaille: phase(lanceur.avancement, 0, .5, 3)
    readonly property real deCote: 1 - phase(temps, 60, 300, 3)                             // jaquette : de profil et au loin au départ

    component Libelle: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 16; font.weight: Font.DemiBold
        color: teinte.encre; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    component Titre: Text {
        property int taille: 25
        textFormat: Text.PlainText
        font.family: teinte.titre; font.italic: true; font.weight: 850; font.pixelSize: taille; font.letterSpacing: -.025 * taille
        color: teinte.sombre; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    component Pointille: Shape {
        id: vide
        property real rayon: 0
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: teinte.papier; strokeColor: teinte.sec; strokeWidth: 2
            strokeStyle: ShapePath.DashLine; dashPattern: [4.5, 3.5]
            PathRectangle { x: 1; y: 1; width: vide.width - 2; height: vide.height - 2; radius: vide.rayon }
        }
    }
    // Une cassette vue par la tranche : coque, stries sur les côtés, étiquette
    component Cassette: Rectangle {
        id: boite
        property color etiquette: teinte.clair
        width: 560; height: 67; radius: 4; color: teinte.coque
        Rectangle { x: 4; y: 1; width: parent.width - 8; height: 1; color: teinte.trait }
        Repeater {
            model: [7, 13, 545, 551]
            Rectangle { required property int modelData; x: modelData; y: 14; width: 2; height: boite.height - 27; color: teinte.trait }
        }
        Rectangle { x: 24; y: 8; width: 512; height: boite.height - 17; radius: 2; color: boite.etiquette }
    }

    Item {
        width: 920; height: p.sol + 10
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── L'étagère ──
        Rectangle {
            y: p.sol; width: 914; height: 4; radius: 2
            visible: p.temps > 0
            transform: Scale { origin.x: 457; xScale: p.phase(p.temps, 0, 200, 3) }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: .6; color: teinte.accent }
                GradientStop { position: 1; color: teinte.accent2 }
            }
        }

        // ── La réponse de l'aide ou du bilan : une grande étiquette, posée sur la pile ──
        Cassette {
            visible: p.rangsReponse > 0
            y: p.sol - 2 - (p.rangsListe + p.rangsReponse) * p.pas; height: Math.max(1, p.rangsReponse) * p.pas - 3
            opacity: Math.min(1, p.temps / 300)
            Titre { x: 44; y: 18; width: 472; height: 28; taille: 21; text: p.lanceur.titreReponse; objectName: "nc-spotlight-reponse" }
            Flickable {
                x: 44; y: 50; width: 472; height: parent.height - 73
                contentHeight: texteReponse.implicitHeight; clip: true
                boundsBehavior: Flickable.StopAtBounds
                Libelle { id: texteReponse; width: 472; text: p.lanceur.reponse; color: teinte.sombre; font.pixelSize: 17; font.weight: Font.Medium
                          wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.15 }
            }
            Rectangle {
                x: 24; y: parent.height - 15; width: 512; height: 6; bottomLeftRadius: 2; bottomRightRadius: 2
                gradient: teinte.filet
            }
        }

        // ── La pile ──
        Item {
            id: pileCassettes
            readonly property bool deborde: p.nombre > p.rangsListe
            y: p.sol - 2 - p.rangsListe * p.pas; width: 600; height: p.rangsListe * p.pas
            clip: deborde && p.temps === 436
            MouseArea {                  // la molette, quand la pile déborde
                property real cumul: 0
                anchors.fill: parent; acceptedButtons: Qt.NoButton
                onWheel: e => {
                    cumul += e.angleDelta.y
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    p.premier = Math.max(0, Math.min(p.nombre - p.rangsListe, p.premier - crans))
                }
            }
            Item {
                y: -p.premier * p.pas
                Behavior on y { enabled: p.lanceur.anime; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Repeater {
                    model: p.lanceur.resultats
                    Cassette {
                        id: rangee
                        required property var modelData
                        required property int index
                        readonly property bool choisie: index === p.lanceur.sel
                        readonly property bool demande: index === p.lanceur.confirmer
                        readonly property color ecrit: demande ? teinte.danger : choisie ? PetalePanneaux.surAccent : teinte.sombre
                        readonly property int dessous: Math.max(0, p.premier + p.rangsListe - 1 - index)
                        readonly property real chute: p.temps === 436 ? 1 : p.phase(p.temps, 40 + dessous * Math.min(34, 136 / Math.max(1, p.rangsListe - 1)), 260, 3)
                        etiquette: demande ? teinte.fondDanger : choisie ? teinte.accent : teinte.clair
                        x: choisie ? 34 : 0; y: index * p.pas
                        Behavior on x { enabled: p.lanceur.anime; NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: [.2, .85, .25, 1, 1, 1] } }
                        opacity: Math.min(1, chute * 2)
                        transform: ReliefVaporwave {
                            cx: 280; cy: 33; rx: 78 * (1 - rangee.chute); ty: -70 * (1 - rangee.chute); tz: -260 * (1 - rangee.chute)
                            fx: 460 - rangee.x; fy: 260 - pileCassettes.y - rangee.y
                        }
                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                x: 28 + index * 14; y: 8; width: 9; height: 50
                                antialiasing: true
                                color: rangee.demande ? Qt.alpha(teinte.danger, 1 - index * .22)
                                    : rangee.choisie ? teinte.melange(teinte.papier, [1, .7, .45, .22][index], teinte.accent) : teinte.raies[index]
                                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -.56, 0, 28, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                            }
                        }
                        Text { textFormat: Text.PlainText; x: 112; height: 65; visible: !!rangee.modelData.emoji && !rangee.demande; text: rangee.modelData.emoji || ""
                               font.pixelSize: 26; verticalAlignment: Text.AlignVCenter }
                        Titre {
                            id: nom
                            x: rangee.modelData.emoji ? 154 : 112; height: 63
                            width: rangee.demande ? 526 - x : Math.max(0, sous.x - x - 16)
                            objectName: rangee.demande ? "nc-spotlight-confirmation" : ""
                            text: rangee.demande ? rangee.modelData.suppr.libelle : rangee.modelData.titre
                            color: rangee.ecrit; taille: rangee.demande ? 20 : 25
                        }
                        Libelle {
                            id: sous
                            anchors.right: parent.right; anchors.rightMargin: moins.visible ? 74 : 34
                            // le titre d'abord : le sous-titre se coupe en premier, sans disparaître
                            width: Math.min(implicitWidth, Math.max(110, parent.width - anchors.rightMargin - nom.x - nom.implicitWidth - 16)); height: 63; visible: !rangee.demande
                            text: rangee.modelData.sous || ""; color: teinte.melange(rangee.ecrit, .78, rangee.etiquette)
                        }
                        LanceurZone { id: zone; anchors.fill: parent; lanceur: p.lanceur; rang: rangee.index }
                        // La suppression à la souris, sur les résultats qui en ont une
                        Rectangle {
                            id: moins
                            objectName: "nc-spotlight-moins"
                            visible: !!rangee.modelData.suppr && !rangee.demande && (rangee.choisie || zone.containsMouse || zoneMoins.containsMouse)
                            x: 496; y: 19; width: 28; height: 28; radius: 2; color: "transparent"
                            border.width: 2; border.color: rangee.ecrit
                            Rectangle { anchors.centerIn: parent; width: 12; height: 2; color: rangee.ecrit }
                            MouseArea { id: zoneMoins; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(rangee.index) }
                        }
                    }
                }
            }
        }
        Rectangle {                      // où l'on en est, quand la pile déborde
            visible: pileCassettes.deborde
            x: 608; width: 4; radius: 2; color: teinte.accent
            height: pileCassettes.height * p.rangsListe / Math.max(1, p.nombre)
            y: pileCassettes.y + (pileCassettes.height - 3) * p.premier / Math.max(1, p.nombre)
            opacity: p.temps / 436
            Behavior on y { enabled: p.lanceur.anime; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }
        Pointille {
            visible: p.rien
            y: p.sol - 72; width: 560; height: 67; rayon: 4
            Titre { x: 28; width: 504; height: 64; color: teinte.encre
                    text: Reglages.t("Rien sur l’étagère pour «\u00a0", "Nothing on the shelf for “") + p.lanceur.q + Reglages.t("\u00a0»", "”") }
        }

        // ── La jaquette : la tranche, puis la face ; posée sur l'étagère ──
        Item {
            id: jaquette
            readonly property real angle: 22 + 52 * p.deCote + p.tour       // jamais au-delà de 76° : on verrait son dos
            visible: p.ouverte && p.temps > 60 && (p.rien || p.plein || p.montre !== null)
            x: 656; y: p.sol - 352; width: 250; height: 352
            Rectangle {
                visible: !p.rien
                width: 46; height: 352; color: teinte.coque
                antialiasing: true
                Rectangle { width: 9; height: 352; color: teinte.accent; antialiasing: true }
                transform: ReliefVaporwave {
                    readonly property real b: jaquette.angle * Math.PI / 180
                    cy: 176; ry: jaquette.angle + 90; tx: 125 * (1 - Math.cos(b)); tz: 125 * Math.sin(b) - 500 * p.deCote
                    fx: -196; fy: 168
                }
            }
            Item {
                anchors.fill: parent
                transform: ReliefVaporwave { cx: 125; cy: 176; ry: jaquette.angle; tz: -500 * p.deCote; fx: -196; fy: 168 }
                Pointille {
                    visible: p.rien
                    anchors.fill: parent
                    Libelle {
                        x: 22; y: 140; width: 188; font.pixelSize: 17; lineHeight: 1.12; wrapMode: Text.Wrap; color: teinte.sec
                        text: Reglages.t("Boîtier vide. Essaie un autre titre, ou Tab pour les ", "Empty box. Try another title, or Tab for ") + p.nomEspace(p.suivant).toLowerCase() + "."
                    }
                }
                Rectangle {
                    visible: !p.rien
                    anchors.fill: parent; color: teinte.clair
                    antialiasing: true
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath { fillColor: teinte.melange(teinte.sombre, .8, "black"); strokeWidth: -1; PathSvg { path: "M0 290L250 230V352H0Z" } }
                        ShapePath { fillColor: teinte.raies[0]; strokeWidth: -1; PathSvg { path: "M0 228L250 168v17.5L0 245.5Z" } }
                        ShapePath { fillColor: teinte.raies[1]; strokeWidth: -1; PathSvg { path: "M0 245L250 185v17.5L0 262.5Z" } }
                        ShapePath { fillColor: teinte.raies[2]; strokeWidth: -1; PathSvg { path: "M0 262L250 202v17.5L0 279.5Z" } }
                        ShapePath { fillColor: teinte.raies[3]; strokeWidth: -1; PathSvg { path: "M0 279L250 219v17L0 296Z" } }
                    }
                    Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: teinte.melange(teinte.sombre, .3, teinte.clair); antialiasing: true }
                    LanceurZone { anchors.fill: parent; lanceur: p.lanceur; rang: p.lanceur.sel }

                    Item {
                        x: 19; y: 24; width: 66; height: 66
                        Image {
                            id: icone
                            anchors.fill: parent; anchors.margins: 3
                            source: (p.montre?.icone || "").toLowerCase().endsWith(".jxl") ? "" : (p.montre?.icone || "")
                            sourceSize: Qt.size(128, 128); visible: status === Image.Ready
                        }
                        Ico { anchors.centerIn: parent; visible: !icone.visible && !p.montre?.emoji; nom: p.montre?.glyphe || (p.montre ? "search" : "menu_book"); taille: 66; color: teinte.sombre }
                        Text { textFormat: Text.PlainText; anchors.centerIn: parent; visible: !!p.montre?.emoji; text: p.montre?.emoji || ""; font.pixelSize: 54 }
                    }
                    Titre {
                        id: grand
                        objectName: "nc-spotlight-apercu-titre"
                        readonly property bool tient: mesure.advanceWidth <= 204 * 33 / 23      // sinon sur deux lignes
                        x: 22; y: tient ? 138 - height : 94; width: 216
                        text: p.montre ? p.montre.titre : p.lanceur.titreReponse
                        taille: Math.max(23, Math.min(33, Math.floor(33 * 204 / Math.max(1, mesure.advanceWidth)))); font.letterSpacing: -.035 * taille
                        wrapMode: tient ? Text.NoWrap : Text.Wrap; maximumLineCount: 2; lineHeight: .95
                    }
                    TextMetrics { id: mesure; text: grand.text; font.family: teinte.titre; font.italic: true; font.weight: 850; font.pixelSize: 33; font.letterSpacing: -1.155 }
                    Libelle {
                        x: 22; y: grand.tient ? 142 : grand.y + grand.height + 3; width: 188
                        text: p.confirme ? Reglages.t("Échap : annuler", "Esc: cancel") : p.montre?.sous || ""
                        color: teinte.melange(teinte.sombre, .8, teinte.clair); font.pixelSize: 17; lineHeight: 1.1
                        wrapMode: Text.Wrap; maximumLineCount: grand.tient ? 2 : 1
                        MouseArea { anchors.fill: parent; enabled: p.confirme; onClicked: p.lanceur.echap() }
                    }
                    // Ce que fait Entrée : « ↵ » seul, ou suivi de ce qu'il fait (« ↵ installer »)
                    Rectangle {
                        id: entree
                        readonly property string aide: (p.montre?.aide || "↵").split(" · ")[0]
                        visible: !!p.montre && (p.confirme || aide[0] === "↵")
                        x: 22; y: 294; width: mot.implicitWidth + 20; height: 38; color: p.confirme ? teinte.danger : teinte.accent
                        antialiasing: true
                        Text { textFormat: Text.PlainText; id: mot; anchors.centerIn: parent; anchors.verticalCenterOffset: -1; text: Reglages.t("ENTRÉE", "ENTER")
                               font.family: teinte.incrustation; font.pixelSize: 30; color: p.confirme ? teinte.papier : PetalePanneaux.surAccent }
                    }
                    Libelle {
                        visible: !!p.montre
                        x: entree.visible ? entree.x + entree.width + 10 : 22; y: 294; width: 236 - x; height: 38; color: teinte.clair
                        text: p.confirme ? Reglages.t("Supprimer", "Delete") : entree.visible ? entree.aide.slice(2) : entree.aide
                    }
                }
            }
        }

        // ── La fenêtre de saisie : celle de la pilule, élargie ──
        Shape {
            id: fenetre
            readonly property real cote: 13 + 7 * p.enTaille
            readonly property real marche: 5 + 4 * p.enTaille
            width: p.lanceur.largeurPilule / p.echelle * (1 - p.enTaille) + 620 * p.enTaille
            height: p.lanceur.hauteurPilule / p.echelle * (1 - p.enTaille) + 58 * p.enTaille
            x: (920 - width) / 2
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: teinte.papier; strokeColor: PetalePanneaux.filet; strokeWidth: 1; joinStyle: ShapePath.MiterJoin
                PathSvg {
                    readonly property real l: fenetre.width - .5
                    readonly property real h: fenetre.height - .5
                    readonly property real c: fenetre.cote
                    readonly property real m: fenetre.marche
                    path: `M.5 .5H${l - c}V${m}H${l}V${h - m}H${l - c}V${h}H${c + .5}V${h - m}H.5Z`
                }
            }
            Rectangle {
                x: 10 + 6 * p.enTaille; width: fenetre.width - x - fenetre.cote; height: 2 + p.enTaille
                gradient: teinte.filet
            }
        }
        Item {
            anchors.fill: fenetre; anchors.margins: 1
            clip: p.enTaille < 1
            Item {
                x: 149 - fenetre.x; y: -1; width: 620; height: 58
                Shape {
                    visible: fenetre.x < 176     // sans carte graphique, le clip du parent ne coupe pas une Shape
                    x: 26; y: 17; width: 20; height: 24
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { fillColor: teinte.accent; strokeWidth: -1; PathSvg { path: "M1 1L19 12L1 23Z" } }
                }
                Item { id: saisie; x: 58; width: onglets.x - x - 14; height: 58 }
                Row {
                    id: onglets
                    objectName: "nc-lanceur-onglets"
                    anchors.right: parent.right; anchors.rightMargin: 26
                    y: 19; spacing: 15
                    Repeater {
                        model: p.lanceur.espaces
                        Libelle {
                            required property string modelData
                            readonly property bool actif: modelData === p.lanceur.espace
                            objectName: "nc-lanceur-onglet-" + modelData
                            height: 20; text: p.nomEspace(modelData); color: actif ? teinte.encre : teinte.sec
                            Rectangle { visible: parent.actif; y: 19; width: parent.width; height: 2; color: teinte.accent }
                            MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: p.lanceur.changerEspace(parent.modelData) }
                        }
                    }
                }
            }
        }
    }
}
