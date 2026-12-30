// Lanceur du thème Matrice, « Les modules » : la pilule se découpe en panneaux de points. L'icône de chaque résultat est vue à
// travers un pochoir de points ; le premier a le grand module, la couleur va au module choisi.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import Quickshell
import "PointsMatrice.js" as Points

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ; la saisie est écrite sur la trame : à 50 px, un point de la police fait 5 px ──
    readonly property int largeurVoulue: Math.ceil(670 * echelle)
    readonly property int hauteurVoulue: Math.ceil(365 * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: police, weight: police === "NC Doto" ? Font.Normal : Font.Black, pixelSize: 50 })
    readonly property color encreInvite: Points.mel(sec, .55, papier)
    readonly property Component curseur: Item {
        width: 5; visible: p.lanceur.actif
        Planche { y: (parent.height - 60) / 2 + 13; width: 5; height: 35; source: Points.image(5, 35, Points.points(1, 7, 0, 0, 5, 2.25, p.accent)) }
    }

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property string police: Qt.fontFamilies().includes("NC Doto") ? "NC Doto" : Qt.fontFamilies().includes("Doto") ? "Doto" : PetalePanneaux.mono
    readonly property var teintes: ({ papier: String(papier), filet: String(PetalePanneaux.filet), eteint: Points.mel(encre, .15, papier) })

    // ── Taille : 640 × 350 et l'ombre, moins sur un petit écran ──
    readonly property real echelle: Math.min(1, (lanceur.place.width - 12) / 670, lanceur.place.height / 365)
    readonly property real finesse: (QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio) * echelle

    // ── Résultats : cinq modules à la fois, trois sous une réponse d'aide ──
    readonly property int nombre: lanceur.resultats.length
    readonly property bool repond: lanceur.reponse !== ""
    readonly property int parPage: repond ? 3 : 5
    readonly property int page: Math.floor(lanceur.sel / parPage)
    readonly property int premier: page * parPage
    readonly property int pages: Math.ceil(nombre / parPage)
    readonly property int choisi: nombre > 0 ? lanceur.sel - premier : -1
    // ← → passent d'un module à l'autre quand le champ n'en veut pas : le curseur est déjà au bout du texte de ce côté
    function glisser(e, sens) {
        e.accepted = nombre > 0 && !(e.modifiers & ~Qt.KeypadModifier)
        if (e.accepted) lanceur.sel = Math.max(0, Math.min(nombre - 1, lanceur.sel + sens))
    }
    function place(i) {                      // x, y, largeur, hauteur du module i
        if (repond) return Qt.rect(215 * i, 210, 210, 140)
        return i === 0 ? Qt.rect(0, 65, 210, 285) : Qt.rect(215 * (1 + (i - 1) % 2), i < 3 ? 65 : 210, 210, 140)
    }
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // « Rien trouvé » : seulement si ça dure (une recherche de fichiers prend un instant) ; d'ici là, les modules restent
    property bool rien: false
    property bool deploye: false
    Component.onCompleted: suivre()
    onNombreChanged: suivre()
    onRepondChanged: suivre()
    Connections { target: p.lanceur; function onQChanged() { p.suivre() } }
    function suivre() {
        if (nombre > 0 || repond) { rien = false; deploye = true }
        else if (lanceur.q === "") { rien = false; deploye = false }
    }
    Timer { interval: 250; running: p.nombre === 0 && !p.repond && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.deploye = true } }

    // ── Mouvement : la pilule s'étale (0 à 280 ms), les modules en sortent l'un après l'autre ; à rebours à la fermeture ──
    function phase(v, debut, fin) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, (v - debut) / (fin - debut))), 3) }
    readonly property real etale: phase(lanceur.avancement, 0, .7)
    readonly property real tete: phase(lanceur.avancement, .2, .7)
    property real sortis: deploye ? 1 : 0
    Behavior on sortis { enabled: p.lanceur.anime && p.lanceur.avancement > 0; NumberAnimation { duration: 280 } }
    readonly property real pose: Math.min(sortis, lanceur.avancement / .85)
    component Glisse: NumberAnimation { duration: 170; easing.type: Easing.OutCubic }

    // Un dessin gravé une seule fois, à la finesse de l'écran : seules sa place et son opacité bougent
    component Planche: Image { sourceSize: Qt.size(Math.round(width * p.finesse), Math.round(height * p.finesse)) }
    component Mono: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.mono; font.weight: Font.Medium; font.pixelSize: 12; font.capitalization: Font.AllUppercase
        color: p.sec; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    component Titre: Text {                  // en points ; un nom long se resserre avant d'être coupé
        textFormat: Text.PlainText
        font.family: p.police; font.weight: p.policeChamp.weight; font.capitalization: Font.AllUppercase
        fontSizeMode: Text.HorizontalFit; minimumPixelSize: 16
        color: p.encre; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    component Sortie: Item {                 // sort de derrière la pilule en grandissant ; q : 0 cachée, 1 en place
        property rect lieu
        property real q
        x: (320 - width / 2) * (1 - q) + lieu.x * q; y: (30 - height / 2) * (1 - q) + lieu.y * q
        width: lieu.width; height: lieu.height; scale: .15 + .85 * q; visible: q > 0
    }
    component Ombre: Planche { property int h; x: -15; y: -15; width: 670; height: h + 30; source: Points.ombre(670, height, [[15, 15, 640, h, 12]]) }
    component Cadre: Planche {               // un module vide : son cadre et ses points éteints
        property int colonnes: 0
        property int lignes: 0
        property real pas: 5
        width: 210; height: 140
        source: Points.module(width, height, p.teintes, colonnes, lignes, pas)
    }

    Item {
        width: 670; height: 365
        scale: p.echelle; transformOrigin: Item.TopLeft
        Item {
            x: 15; y: 4 * p.etale; width: 640; height: 350        // 4 : la trame tombe sur des pixels entiers à 160 %
            Ombre { z: -9; h: p.rien ? 140 : 285; y: 50; opacity: Math.max(0, 4 * p.pose - 3) }
            Ombre { z: -9; h: 60; opacity: Math.max(0, 4 * p.etale - 3) }

            // ── Les modules de résultats, derrière le bandeau dont ils sortent ──
            Repeater {
                model: 5
                Sortie {
                    id: module
                    required property int index
                    readonly property var donnee: p.lanceur.resultats[p.premier + index] ?? null
                    readonly property bool grand: index === 0 && !p.repond
                    readonly property bool choisi: index === p.choisi
                    readonly property bool confirme: donnee !== null && p.premier + index === p.lanceur.confirmer
                    readonly property color ton: choisi ? p.accent : p.encre
                    lieu: p.place(index)
                    z: -index                // les suivants sortent de dessous
                    q: !p.rien && index < p.parPage ? p.phase(p.pose, .07 * index, .65 + .07 * index) : 0

                    Cadre { height: module.height; colonnes: module.grand ? 26 : 40; lignes: module.grand ? 26 : 15; pas: module.grand ? 7.5 : 5 }
                    LanceurZone { id: zone; anchors.fill: parent; visible: module.donnee !== null; lanceur: p.lanceur; rang: p.premier + module.index }
                    IconeMatrice {
                        visible: module.donnee !== null && !module.confirme && !module.donnee.emoji
                        x: module.grand ? 27.5 : 15; y: module.grand ? 20 : 10
                        points: module.grand ? 20 : 13; pas: module.grand ? 7.5 : 5; relief: module.grand ? .3 : 0
                        source: (module.donnee?.icone || "").toLowerCase().endsWith(".jxl") ? "" : (module.donnee?.icone || ""); glyphe: module.donnee?.glyphe || "search"
                        plaque: p.papier; ton: module.ton; echelle: p.echelle
                    }
                    Text {
                        objectName: "nc-spotlight-emoji"
                        visible: !!module.donnee?.emoji && !module.confirme
                        x: 15; y: 10; textFormat: Text.PlainText; text: module.donnee?.emoji || ""; font.pixelSize: module.grand ? 120 : 52
                    }
                    Titre {
                        visible: !module.confirme
                        x: 14; y: module.height - (module.grand ? 72 : 57); width: 184; height: module.grand ? 40 : 30
                        text: module.donnee?.titre ?? ""; font.pixelSize: module.grand ? 34 : 26
                    }
                    Mono { visible: !module.confirme; x: 15; y: module.height - 28; width: 183; height: 16; text: module.donnee?.sous ?? "" }

                    // La suppression : à la souris sur les résultats qui en ont une, puis à confirmer
                    Ico {
                        objectName: "nc-spotlight-moins"
                        visible: !!module.donnee?.suppr && !module.confirme && (module.choisi || zone.containsMouse || zoneMoins.containsMouse)
                        x: 174; y: 8; width: 28; height: 28; nom: "delete"; taille: 18; color: module.ton
                        Rectangle { z: -1; anchors.fill: parent; radius: 14; color: p.papier }
                        MouseArea { id: zoneMoins; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(p.premier + module.index) }
                    }
                    Rectangle {
                        visible: module.confirme
                        anchors.fill: parent; anchors.margins: 3; radius: 10; color: p.papier
                        Mono { objectName: module.confirme ? "nc-spotlight-confirmation" : ""; x: 12; y: 10; width: 180; height: parent.height - 62; wrapMode: Text.Wrap; font.pixelSize: 14; font.capitalization: Font.MixedCase
                               text: module.donnee?.suppr?.libelle ?? ""; color: p.encre }
                        Mono { x: 12; y: parent.height - 48; width: 180; height: 18; text: Reglages.t("Entrée : supprimer", "Enter: delete"); color: Points.lisible(PetalePanneaux.danger, p.papier, p.encre, 4.5) }
                        Mono { x: 12; y: parent.height - 28; width: 180; height: 18; text: Reglages.t("Échap : annuler", "Esc: cancel") }
                    }
                }
            }
            Rectangle {                      // la couleur, qui glisse d'un module à l'autre
                readonly property rect lieu: p.place(Math.max(0, p.choisi))
                x: lieu.x; y: lieu.y; width: lieu.width; height: lieu.height
                visible: p.choisi >= 0 && !p.rien; opacity: p.phase(p.pose, .7, 1)
                color: "transparent"; radius: 12; border.width: 2; border.color: p.lanceur.confirmer >= 0 ? PetalePanneaux.danger : p.accent
                Behavior on x { enabled: p.lanceur.anime; Glisse {} }
                Behavior on y { enabled: p.lanceur.anime; Glisse {} }
                Behavior on height { enabled: p.lanceur.anime; Glisse {} }
            }
            MouseArea {                      // la molette passe d'un résultat à l'autre
                property real cumul: 0
                y: 65; width: 640; height: 285; acceptedButtons: Qt.NoButton
                visible: p.nombre > 0
                onWheel: e => {
                    cumul += e.angleDelta.y
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
                }
            }

            // ── Rien trouvé, ou la réponse de l'aide : un panneau sur toute la largeur ──
            Sortie {
                lieu: Qt.rect(0, 65, 640, 140); q: p.rien || p.repond ? p.phase(p.pose, 0, .7) : 0
                Cadre { width: 640; colonnes: p.repond ? 0 : 126; lignes: 14 }
                MouseArea { anchors.fill: parent }
                Titre { visible: p.rien; x: 14; y: 70; width: 612; height: 40; text: Reglages.t("Rien trouvé", "Nothing found"); font.pixelSize: 34 }
                Mono {
                    visible: p.rien; x: 15; y: 112; width: 610; height: 16
                    text: Reglages.t("Tab pour chercher «\u00a0", "Tab to search “") + p.lanceur.q + Reglages.t("\u00a0» dans les ", "” in ") + p.nomEspace(p.suivant)
                }
                Mono { objectName: "nc-spotlight-reponse"; visible: p.repond; x: 16; y: 10; width: 608; height: 18; text: p.lanceur.titreReponse; font.weight: Font.Bold; color: Points.lisible(p.accent, p.papier, p.encre, 4.5) }
                Flickable {
                    id: defilement
                    visible: p.repond
                    x: 16; y: 32; width: 600; height: 95
                    contentHeight: texteReponse.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                    Mono { id: texteReponse; width: parent.width; text: p.lanceur.reponse; font.pixelSize: 13; font.capitalization: Font.MixedCase; color: p.encre; wrapMode: Text.Wrap; elide: Text.ElideNone
                           lineHeightMode: Text.FixedHeight; lineHeight: 19 }
                }
                Rectangle {
                    visible: p.repond && defilement.visibleArea.heightRatio < 1
                    x: 626; y: 32 + 95 * defilement.visibleArea.yPosition; width: 2; height: 95 * defilement.visibleArea.heightRatio; radius: 1; color: p.accent
                }
            }

            // ── Le bandeau de saisie et les espaces : la pilule, étalée puis découpée ──
            Item {
                width: 640; height: 60
                transform: Scale { origin.x: 320; xScale: p.lanceur.largeurPilule / p.echelle / 640 * (1 - p.etale) + p.etale; yScale: p.lanceur.hauteurPilule / p.echelle / 60 * (1 - p.etale) + p.etale }
                Item {
                    width: 425; height: 60
                    Cadre { width: 425; height: 60; colonnes: 83; lignes: 10 }
                    MouseArea { anchors.fill: parent }
                    Item {
                        id: saisie
                        x: 15; width: 400; height: 55; opacity: p.tete
                        Keys.onLeftPressed: e => p.glisser(e, -1)
                        Keys.onRightPressed: e => p.glisser(e, 1)
                    }
                }
                Item {
                    x: 430; width: 210; height: 60
                    Cadre { height: 60 }
                    MouseArea { anchors.fill: parent }
                    Row {
                        id: onglets
                        objectName: "nc-lanceur-onglets"
                        x: 18; height: 60; spacing: 15; opacity: p.tete
                        Repeater {
                            id: noms
                            model: p.lanceur.espaces
                            Mono {
                                id: onglet
                                required property string modelData
                                readonly property bool actif: modelData === p.lanceur.espace
                                objectName: "nc-lanceur-onglet-" + modelData
                                height: 60; text: p.nomEspace(modelData)
                                font.weight: actif ? Font.Bold : Font.Medium; color: actif || zoneOnglet.containsMouse ? p.encre : p.sec
                                Rectangle { visible: onglet.actif; x: -9; y: 28; width: 6; height: 6; radius: 3; color: p.accent }
                                MouseArea { id: zoneOnglet; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                            }
                        }
                    }
                    Row {                    // un point par page, quand cinq modules ne suffisent pas
                        visible: p.pages > 1 && p.pages <= 20
                        anchors.horizontalCenter: parent.horizontalCenter; y: 46; spacing: 5; opacity: p.tete
                        Repeater { model: visible ? p.pages : 0; Rectangle { required property int index; width: 4; height: 4; radius: 2; color: index === p.page ? p.accent : p.teintes.filet } }
                    }
                }
            }
        }
    }
}
