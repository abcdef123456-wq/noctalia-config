// Lanceur du thème Gruvbox, « le tuner » d’une chaîne hi-fi : chaque résultat est une station du cadran, l’aiguille s’arrête sur
// celle qu’on choisit et le gros bouton tourne avec elle ; les trois espaces sont les touches.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes
import "DessinGruvbox.js" as Dessin

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(680 * echelle)
    readonly property int hauteurVoulue: Math.ceil((bas + 18) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: titre, weight: Font.DemiBold, pixelSize: 24 })
    readonly property color encreInvite: mel(clair, verre, .72)
    readonly property Component curseur: Rectangle { width: 2; color: p.ambre; visible: p.lanceur.actif }
    // Recherche.qml écrit la saisie à l’encre du thème : en mode clair, elle serait foncée sur le cadran foncé
    Binding { target: saisie.children[0] ?? null; property: "color"; value: p.clair; when: saisie.children.length > 0 }
    readonly property real echelle: Math.min(1, (lanceur.place.width - 8) / 680, lanceur.place.height / 400)
    readonly property string titre: Qt.fontFamilies().includes("NC Barlow") ? "NC Barlow" : PetalePanneaux.titre

    // ── Couleurs : façade claire, cadran sombre, bois entre l’ambre et le rouge ; les mêmes rôles en mode clair ──
    function mel(a, b, part) { return Qt.tint(b, Qt.alpha(a, part)) }        // part de a dans b
    readonly property bool nuit: PetalePanneaux.papier.hslLightness < .5
    readonly property color clair: nuit ? PetalePanneaux.encre : PetalePanneaux.papier
    readonly property color fonce: nuit ? PetalePanneaux.papier : PetalePanneaux.encre
    readonly property color accent: PetalePanneaux.accent
    readonly property color ambre: nuit ? PetalePanneaux.ambre : mel(PetalePanneaux.ambre, clair, .45)      // il se lit sur le cadran
    function bois(part) { return mel(mel(PetalePanneaux.ambre, PetalePanneaux.danger, .62), "black", part) }
    readonly property color facade: mel(clair, bois(.8), .9)
    readonly property color verre: mel(fonce, "black", nuit ? .78 : .92)
    readonly property color relief: mel(fonce, facade, .55)

    // ── Les stations : cinq par bande ; au-delà, la bande suivante glisse sous l’aiguille ──
    readonly property int pas: 96
    readonly property int nombre: lanceur.resultats.length
    readonly property int pages: Math.max(1, Math.ceil(nombre / 5))
    readonly property int choix: Math.max(0, Math.min(lanceur.sel, nombre - 1))      // une liste qui raccourcit précède son nouveau choix
    readonly property int page: Math.floor(choix / 5)
    readonly property bool repond: lanceur.reponse !== ""
    readonly property var choisi: lanceur.resultats[lanceur.sel] ?? null
    readonly property bool confirme: !!choisi && lanceur.confirmer === lanceur.sel
    readonly property bool muet: nombre === 0 && !repond && lanceur.q !== ""
    property bool rien: false                // seulement si ça dure (une recherche de fichiers prend un instant)
    onMuetChanged: if (!muet) rien = false
    Timer { interval: 250; running: p.muet && !p.rien; onTriggered: p.rien = true }
    readonly property int bas: repond ? 376 : 246
    function survoler(cran) { if (nombre > 0) lanceur.sel = Math.max(0, Math.min(nombre - 1, lanceur.sel + cran)) }
    function glisser(e, sens) {              // ← → tournent le bouton quand le champ n’en veut pas : curseur déjà au bout du texte
        e.accepted = nombre > 0 && !(e.modifiers & ~Qt.KeypadModifier)
        if (e.accepted) survoler(sens)
    }

    // ── Mouvement : les joues s’écartent de la pilule et découvrent la façade, l’aiguille arrive du bout du cadran. Rien que des
    // positions : deux cadres de taille fixe se croisent, et leur partie commune s’élargit ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(x) { return x * x * (3 - 2 * x) }
    readonly property real ecart: doux(part(lanceur.avancement, 0, .72))
    readonly property real chute: doux(part(lanceur.avancement, .06, .8))
    readonly property real demi: 320 * ecart + (lanceur.largeurPilule / echelle / 2 - 10) * (1 - ecart)       // du milieu à une joue
    readonly property real cache: (bas - lanceur.hauteurPilule / echelle) * (1 - chute)
    readonly property real vu: bas - cache                             // ce qui est découvert ; le reste ne se dessine pas
    readonly property real pose: part(lanceur.avancement, .72, .87)      // l’ombre, une fois tout ouvert
    readonly property bool bouge: lanceur.avancement < 1 || basVu !== bas       // les dessins fixes passent en image le temps du mouvement
    property real basVu: bas
    Behavior on basVu { enabled: p.lanceur.anime && p.lanceur.avancement === 1; Glisse {} }
    component Glisse: NumberAnimation { duration: 240; easing.type: Easing.OutCubic }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.mono; font.weight: Font.Medium; font.pixelSize: 12
        color: p.clair; elide: Text.ElideRight
    }
    component Trace: ShapePath {
        property alias d: chemin.path
        fillColor: "transparent"; strokeColor: "transparent"; strokeWidth: -1
        PathSvg { id: chemin }
    }
    component Dessine: Shape { preferredRendererType: Shape.CurveRenderer }

    component Joue: Item {
        id: joue
        property int graine: 1
        width: 20; height: p.bas; clip: true
        Rectangle { y: p.basVu - 376; width: 20; height: 376; radius: 3; color: p.bois(.47); border.width: 1; border.color: p.bois(.26)
            Dessine { Trace { strokeColor: Qt.alpha(p.bois(.3), .8); strokeWidth: 1.2; d: Dessin.fil(20, 376, joue.graine) } } }
        Rectangle { width: 20; height: 1; color: p.bois(.26) }
    }

    // Une touche de la façade ; enfoncée : l’espace montré
    component Touche: Item {
        id: touche
        property string texte
        property bool enfoncee: false
        signal pressee()
        width: 88; height: 40
        Rectangle { anchors.fill: parent; radius: 3; color: p.relief }
        Rectangle { x: 1.5; y: touche.enfoncee ? 4 : 1; width: parent.width - 3; height: touche.enfoncee ? 34 : 37.5; radius: 2
                    color: touche.enfoncee ? p.accent : p.mel(p.clair, p.bois(.45), .62) }
        Rectangle { x: 1.5; y: touche.enfoncee ? 4 : 1; width: parent.width - 3; height: touche.enfoncee ? 30.5 : 32.5; radius: 2
                    color: p.mel(p.clair, p.bois(.6), touche.enfoncee ? .86 : zone.containsMouse ? 1 : .97) }
        Mot { y: touche.enfoncee ? 3 : 0; width: parent.width; height: 34; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
              text: touche.texte; color: p.fonce; font.family: p.titre; font.pixelSize: 16; font.weight: touche.enfoncee ? Font.Bold : Font.DemiBold }
        MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: touche.pressee() }
    }

    component Station: Item {
        id: station
        property int rang: 0
        readonly property var c: p.lanceur.resultats[rang] ?? null
        readonly property bool vive: rang === p.lanceur.sel
        readonly property color ton: vive ? p.ambre : p.clair
        x: rang * p.pas; visible: !!c
        Rectangle { x: -1.25; y: 62; width: 2.5; height: 15; color: p.clair }
        Image {
            id: icone
            x: 9; y: 53; width: 20; height: 20
            source: (station.c?.icone || "").toLowerCase().endsWith(".jxl") ? "" : (station.c?.icone || "")
            sourceSize: Qt.size(40, 40); visible: status === Image.Ready
        }
        Ico { x: 7; y: 51; width: 24; height: 24; nom: station.c?.glyphe || "search"; taille: 21; color: station.ton
              visible: !!station.c && !icone.visible && !station.c.emoji }
        Mot { objectName: "nc-spotlight-emoji"; x: 8; y: 52; visible: !!station.c?.emoji; text: station.c?.emoji || ""; font.pixelSize: 18 }
        Column {
            x: 8; y: 87; width: 88
            Mot { id: nom; width: parent.width; text: station.c?.titre ?? ""; color: station.ton; font.family: p.titre; font.weight: Font.DemiBold
                  font.pixelSize: mesure.advanceWidth > 84 ? 15 : 19; lineHeightMode: Text.FixedHeight; lineHeight: mesure.advanceWidth > 84 ? 17 : 23
                  wrapMode: mesure.advanceWidth > 84 ? Text.Wrap : Text.NoWrap; maximumLineCount: 2
                  TextMetrics { id: mesure; font.family: p.titre; font.weight: Font.DemiBold; font.pixelSize: 19; text: nom.text } }
            Mot { width: parent.width; text: station.c?.sous ?? ""; color: station.vive ? p.clair : p.mel(p.clair, p.verre, .8)
                  lineHeightMode: Text.FixedHeight; lineHeight: 15; wrapMode: Text.Wrap; maximumLineCount: nom.lineCount > 1 ? 1 : 2 }
        }
        LanceurZone { x: -2; y: 46; width: p.pas; height: 102; lanceur: p.lanceur; rang: station.rang; enabled: !!station.c && !p.confirme }
    }

    Item {
        x: 0; width: 680; height: 400
        scale: p.echelle; transformOrigin: Item.TopLeft
        OmbreSakura { x: 14; y: 8; width: 652; height: p.bas; flou: 9; force: .5; rayon: 4; opacity: p.pose; visible: opacity > 0 }

        Item {                               // ce qui est découvert vers le bas
            y: -p.cache; width: 680; height: p.bas
            clip: p.cache > 0 || p.basVu !== p.bas
            Item {
                y: p.cache; width: 680; height: p.bas

                Item {                       // ce qui est découvert entre les joues
                    x: 340 - p.demi; width: 640; height: p.bas
                    clip: p.ecart < 1
                    Item {
                        x: 2 * p.demi - 640; width: 640; height: p.bas
                        clip: p.ecart < 1
                        Item {
                            x: 300 - p.demi + 20; width: 640; height: p.bas        // la façade elle-même ne bouge pas

                            // ── Le bas : les touches, qui descendent pour laisser lire une réponse de l’aide ──
                            Item {
                                y: p.basVu - 246; width: 640; height: 242
                                layer.enabled: p.bouge; layer.smooth: true
                                Rectangle {
                                    width: 640; height: 242
                                    gradient: Gradient { GradientStop { position: .1; color: p.facade } GradientStop { position: 1; color: p.mel(p.facade, p.fonce, .88) } }
                                }
                                Dessine {
                                    Trace { strokeColor: Qt.alpha(p.fonce, .05); strokeWidth: 1; d: Dessin.brosse(640, 242, 0) }
                                    Trace { strokeColor: Qt.rgba(1, 1, 1, .05); strokeWidth: 1; d: Dessin.brosse(640, 242, 1) }
                                }
                                MouseArea { anchors.fill: parent }
                                Rectangle {
                                    objectName: "nc-spotlight-reponse"
                                    visible: p.repond || p.basVu > 246
                                    x: 18; y: 50; width: 604; height: 126; radius: 4; color: p.relief
                                    Rectangle {
                                        anchors.fill: parent; anchors.margins: 3; radius: 2; color: p.verre
                                        Mot { x: 14; y: 9; width: 570; text: p.lanceur.titreReponse; font.family: p.titre; font.pixelSize: 16; font.weight: Font.DemiBold; color: p.ambre }
                                        Flickable {
                                            x: 14; y: 32; width: 570; height: 82
                                            contentHeight: reponse.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                                            Mot { id: reponse; width: parent.width; text: p.lanceur.reponse; lineHeight: 1.1; wrapMode: Text.Wrap; elide: Text.ElideNone }
                                        }
                                    }
                                }
                                Row {
                                    objectName: "nc-lanceur-onglets"
                                    x: 18; y: 188; spacing: 5; visible: !p.confirme
                                    Repeater {
                                        model: p.lanceur.espaces
                                        Touche {
                                            required property string modelData
                                            objectName: "nc-lanceur-onglet-" + modelData
                                            texte: modelData === "applis" ? Reglages.t("Applis", "Apps") : modelData === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
                                            enfoncee: modelData === p.lanceur.espace
                                            onPressee: p.lanceur.changerEspace(modelData)
                                        }
                                    }
                                }
                                Row {
                                    x: 18; y: 188; spacing: 5; visible: p.confirme
                                    Touche { width: 134; texte: Reglages.t("Entrée : oui", "Enter: yes"); enfoncee: true; onPressee: p.lanceur.valider(p.lanceur.sel, false) }
                                    Touche { width: 134; texte: Reglages.t("Échap : non", "Esc: no"); onPressee: p.lanceur.echap() }
                                }
                                Row {        // ce que fait Entrée, et la suppression quand il y en a une
                                    x: 308; y: 198; spacing: 8; visible: !!p.choisi && !p.confirme
                                    Rectangle {
                                        objectName: "nc-spotlight-moins"
                                        visible: !!p.choisi?.suppr; width: 20; height: 20; radius: 10
                                        color: zoneMoins.containsMouse ? PetalePanneaux.danger : "transparent"; border.width: 1.5; border.color: p.fonce
                                        Rectangle { anchors.centerIn: parent; width: 10; height: 2; color: p.fonce }
                                        MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(p.lanceur.sel) }
                                    }
                                    Mot { height: 20; verticalAlignment: Text.AlignVCenter; color: p.fonce; font.weight: Font.Bold; text: Reglages.t("Entrée", "Enter") }
                                    Mot {
                                        // « ↵ installer · … » : ce que fait Entrée, quand ce n’est pas seulement ouvrir
                                        readonly property string aide: (p.choisi?.aide || "").split(" · ")[0].replace("↵", "").trim()
                                        width: Math.min(implicitWidth, p.choisi?.suppr ? 126 : 154); height: 20; verticalAlignment: Text.AlignVCenter; color: p.fonce
                                        text: aide || Reglages.t("ouvre ", "opens ") + (p.choisi?.titre ?? "")
                                    }
                                }
                                Mot {
                                    x: 514; y: 188; width: 112; horizontalAlignment: Text.AlignHCenter; color: p.fonce; visible: p.nombre > 0 && !p.confirme
                                    text: Reglages.t("Molette : choisir\nClic : ouvrir", "Wheel: choose\nClick: open"); font.family: p.titre; font.weight: Font.DemiBold; font.pixelSize: 13
                                    lineHeightMode: Text.FixedHeight; lineHeight: 17
                                }
                            }

                            // ── Le haut : le cadran et le gros bouton ──
                            Item {
                                width: 640; height: 180
                                clip: true
                                Rectangle {
                                    y: 3; width: 640; height: 239
                                    gradient: Gradient {
                                        GradientStop { position: 0; color: p.mel(p.facade, "white", .88) }
                                        GradientStop { position: .1; color: p.facade }
                                        GradientStop { position: 1; color: p.mel(p.facade, p.fonce, .88) }
                                    }
                                }
                                Dessine {
                                    y: 3
                                    Trace { strokeColor: Qt.alpha(p.fonce, .05); strokeWidth: 1; d: Dessin.brosse(640, 175, 0) }
                                    Trace { strokeColor: Qt.rgba(1, 1, 1, .05); strokeWidth: 1; d: Dessin.brosse(640, 175, 1) }
                                }
                                MouseArea {  // la molette tourne le bouton, partout sur la façade
                                    property real cumul: 0
                                    anchors.fill: parent
                                    onWheel: e => {
                                        cumul += e.angleDelta.y || e.angleDelta.x
                                        const n = Math.trunc(cumul / 120)
                                        cumul -= n * 120
                                        if (n !== 0) p.survoler(-n)
                                    }
                                }
                                Rectangle { x: 18; y: 13; width: 506; height: 164; radius: 5; color: p.mel(p.fonce, p.facade, .7) }
                                Item {
                                    id: cadran
                                    x: 21; y: 16; width: 500; height: 158
                                    clip: true
                                    Rectangle {
                                        anchors.fill: parent
                                        gradient: Gradient {
                                            GradientStop { position: 0; color: p.mel(p.verre, "black", .8) }
                                            GradientStop { position: .2; color: p.verre }
                                            GradientStop { position: 1; color: p.mel(p.verre, p.accent, .94) }
                                        }
                                    }
                                    Rectangle { width: 500; height: 4; color: "black"; opacity: .35 }
                                    Item {               // la bande des stations
                                        x: 14 - p.page * 5 * p.pas; visible: p.vu > 65
                                        Behavior on x { enabled: p.lanceur.anime && p.lanceur.avancement === 1; Glisse { id: defile } }
                                        Rectangle { x: -7; y: 76; width: p.pages * 5 * p.pas + 6; height: 2; color: p.clair }
                                        Repeater {
                                            model: p.pages
                                            Dessine {
                                                required property int index
                                                x: index * 5 * p.pas; y: 76; visible: index === p.page || defile.running
                                                Trace { strokeColor: Qt.alpha(p.clair, .6); strokeWidth: 1.2; d: Dessin.graduations(p.pas, 5, false) }
                                                Trace { strokeColor: Qt.alpha(p.clair, .6); strokeWidth: 1.6; d: Dessin.graduations(p.pas, 5, true) }
                                            }
                                        }
                                        Dessine {        // la lueur de la station choisie
                                            x: aiguille.but + 42; y: 104; visible: p.nombre > 0 && !p.confirme
                                            Behavior on x { enabled: p.lanceur.anime && p.lanceur.avancement === 1; Glisse {} }
                                            Trace {
                                                fillGradient: RadialGradient {
                                                    centerRadius: 74
                                                    GradientStop { position: 0; color: Qt.alpha(p.accent, .24) }
                                                    GradientStop { position: 1; color: Qt.alpha(p.accent, 0) }
                                                }
                                                d: Dessin.rond(74)
                                            }
                                        }
                                        Item {
                                            visible: !p.confirme
                                            Repeater { model: 5; Station { required property int index; rang: index } }       // toujours là : la frappe ne recrée rien
                                            Repeater { model: (p.pages - 1) * 5; Station { required property int index; rang: 5 + index } }
                                        }
                                        Item {
                                            id: aiguille
                                            readonly property real but: p.rien || p.confirme ? (p.page + 1) * 5 * p.pas - 8 : p.choix * p.pas        // au bout du cadran : la place est au texte
                                            property real position: but
                                            Behavior on position { enabled: p.lanceur.anime && p.lanceur.avancement === 1; Glisse {} }
                                            x: position + (480 - position) * (1 - p.doux(p.part(p.lanceur.avancement, .25, .87)))
                                            Rectangle { x: 1; y: 54; width: 3; height: 98; color: "black"; opacity: .5 }
                                            Rectangle { x: -1.5; y: 50; width: 3; height: 102; color: p.ambre; antialiasing: true }
                                            Dessine { Trace { fillColor: p.ambre; d: "M-7 46H7V51.500L0 60L-7 51.500Z" } }
                                        }
                                    }
                                    // À la place des stations : rien trouvé, ou la question avant de supprimer
                                    Column {
                                        x: 15; y: 88; width: 470; visible: p.rien || p.confirme
                                        Mot { objectName: "nc-spotlight-confirmation"; width: parent.width; font.family: p.titre; font.weight: Font.DemiBold; font.pixelSize: 20; color: p.ambre
                                              text: p.confirme ? p.choisi.suppr.libelle : Reglages.t("Rien sur les ondes", "Nothing on the air") }
                                        Mot { width: parent.width; topPadding: 2; lineHeight: 1.1; wrapMode: Text.Wrap; maximumLineCount: 2; visible: !p.confirme
                                              text: Reglages.t("Aucun résultat pour «\u00a0", "No result for “") + p.lanceur.q
                                                    + Reglages.t("\u00a0». Essaie un autre mot, ou Tab pour changer de touche.", "”. Try another word, or press Tab to change key.") }
                                    }
                                    Dessine { Trace { fillColor: Qt.rgba(1, 1, 1, .035); d: "M316 0H400L344 158H260Z" } }        // un reflet sur le verre
                                    Ico { x: 10; y: 8; width: 26; height: 34; nom: "search"; taille: 22; color: p.ambre }
                                    Item {
                                        id: saisie
                                        x: 42; y: 4; width: 350; height: 42
                                        Keys.onLeftPressed: e => p.glisser(e, -1)
                                        Keys.onRightPressed: e => p.glisser(e, 1)
                                    }
                                    Mot { objectName: "nc-lanceur-compteur"; x: 392; y: 8; width: 98; height: 34; horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter; visible: p.nombre > 0
                                          color: p.mel(p.clair, p.verre, .8)
                                          text: p.nombre > 5 ? (p.lanceur.sel + 1) + " / " + p.nombre : p.nombre + (p.nombre > 1 ? Reglages.t(" résultats", " results") : Reglages.t(" résultat", " result")) }
                                }
                                Item {
                                    x: 570; y: 95; visible: p.demi > 200 && p.vu > 46
                                    Item {
                                        x: -62; y: -62; width: 124; height: 126
                                        layer.enabled: p.bouge; layer.smooth: true
                                        Dessine {
                                            x: 62; y: 62
                                            Trace {          // son ombre sur la façade
                                                fillGradient: RadialGradient {
                                                    centerY: 5; focalY: 5; centerRadius: 58
                                                    GradientStop { position: .84; color: Qt.rgba(0, 0, 0, .3) }
                                                    GradientStop { position: 1; color: "transparent" }
                                                }
                                                d: "M-58 5a58 58 0 0 1 116 0a58 58 0 0 1 -116 0Z"
                                            }
                                            Trace { fillColor: p.mel(p.facade, p.fonce, .52); d: Dessin.rond(52) }
                                            Trace { strokeColor: p.mel(p.facade, "white", .84); strokeWidth: 1.7; d: Dessin.crans(46.8, 51.7, 96) }
                                            Trace { fillColor: p.mel(p.facade, p.fonce, .6); d: Dessin.rond(46) }
                                            Trace {
                                                fillGradient: LinearGradient {
                                                    x1: -38; y1: -48; x2: 38; y2: 48
                                                    GradientStop { position: 0; color: p.mel(p.clair, "white", .92) }
                                                    GradientStop { position: .45; color: p.mel(p.facade, p.fonce, .84) }
                                                    GradientStop { position: .6; color: p.mel(p.facade, "white", .94) }
                                                    GradientStop { position: 1; color: p.mel(p.facade, p.fonce, .6) }
                                                }
                                                d: Dessin.rond(44.5)
                                            }
                                            Trace { strokeColor: Qt.alpha(p.fonce, .12); strokeWidth: 1.2; d: Dessin.rond(33) + Dessin.rond(21) }
                                        }
                                    }
                                    MouseArea { x: -52; y: -52; width: 104; height: 104; enabled: p.nombre > 0 && !p.confirme; onClicked: p.lanceur.valider(p.choix, false) }
                                    Item {               // le repère seul tourne : la lumière reste où elle est
                                        rotation: -80 + 40 * aiguille.position / p.pas     // un cran de 40° par station
                                        Rectangle { x: -2.25; y: -40; width: 4.5; height: 16; radius: 2.25; color: p.fonce; antialiasing: true }
                                    }
                                }
                            }
                        }
                    }
                }
                Joue { x: 340 - p.demi - 10; graine: 1 }
                Joue { x: 340 + p.demi - 10; graine: 4 }
            }
        }
    }
}
