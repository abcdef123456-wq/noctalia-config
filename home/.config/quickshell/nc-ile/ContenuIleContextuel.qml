pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Widgets

Item {
    id: racine
    required property string variante
    required property string page
    property bool roseAube: false
    property bool terminalRetro: false
    property bool pluieVerte: false
    property bool penombre: false
    property bool papierEditorial: false
    property bool ocean: false
    property bool matrice: false
    property bool foret: false
    property bool cyberJaune: false
    property bool neutre: false
    property bool brut: false
    property bool kanagawa: false
    property bool gruvbox: false
    property bool dracula: false
    property bool catppuccin: false
    property bool nord: false
    property bool oled: false
    property bool apple: false
    property bool noctalia: false
    property bool vapeur: false
    property bool tokyo: false
    property bool synthwave: false
    property bool soleil: false

    readonly property bool paletteEtendue: roseAube || terminalRetro || pluieVerte || penombre || papierEditorial || ocean || matrice || foret || cyberJaune || neutre || brut || kanagawa || gruvbox || dracula || catppuccin || nord || oled || apple || noctalia || vapeur || tokyo || synthwave || soleil
    readonly property bool tube: terminalRetro && variante === "tube"
    readonly property bool dos: terminalRetro && variante === "dos"
    readonly property bool vumetre: terminalRetro && variante === "vumetre"
    readonly property bool averse: pluieVerte && variante === "averse"
    readonly property bool journal: pluieVerte && variante === "journal"
    readonly property bool colonnes: pluieVerte && variante === "colonnes"
    readonly property bool pli: penombre && variante === "pli"
    readonly property bool sceau: penombre && variante === "sceau"
    readonly property bool fichePapier: papierEditorial && variante === "fiche"
    readonly property bool epreuvePapier: papierEditorial && variante === "epreuve"
    readonly property bool oceanArchipel: ocean && variante === "archipel"
    readonly property bool oceanSonar: ocean && variante === "sonar"
    readonly property bool matriceTrame: matrice && variante === "trame"
    readonly property bool matriceConsole: matrice && variante === "console"
    readonly property bool matriceNoeuds: matrice && variante === "noeuds"
    readonly property bool sentier: foret && variante === "sentier"
    readonly property bool clairiere: foret && variante === "clairiere"
    readonly property bool cyberBalise: cyberJaune && variante === "balise"
    readonly property bool cyberCircuit: cyberJaune && variante === "circuit"
    readonly property bool neutreCartouche: neutre && variante === "cartouche"
    readonly property bool neutreGalerie: neutre && variante === "galerie"
    readonly property bool brutDoubleFilet: brut && variante === "double-filet"
    readonly property bool brutSocle: brut && variante === "socle"
    readonly property bool kanagawaCartouche: kanagawa && variante === "cartouche"
    readonly property bool cassette: gruvbox && variante === "cassette"
    readonly property bool cadran: gruvbox && variante === "cadran"
    readonly property bool kraft: gruvbox && variante === "kraft"
    readonly property bool sceauNocturne: dracula && variante === "sceau-nocturne"
    readonly property bool velours: dracula && variante === "velours"
    readonly property bool macaron: catppuccin && variante === "macaron"
    readonly property bool confettis: catppuccin && variante === "confettis"
    readonly property bool glacier: nord && variante === "glacier"
    readonly property bool isobare: nord && variante === "isobare"
    readonly property bool banquise: nord && variante === "banquise"
    readonly property bool pixelsJumeaux: oled && variante === "pixels-jumeaux"
    readonly property bool encocheApple: apple && variante === "encoche"
    readonly property bool verreDouble: apple && variante === "verre-double"
    readonly property bool prisme: noctalia && variante === "prisme-adaptatif"
    readonly property bool satellites: noctalia && variante === "satellites"
    readonly property bool vhs: vapeur && variante === "fenetre-vhs"
    readonly property bool prismePastel: vapeur && variante === "prisme-pastel"
    readonly property bool arcade: vapeur && variante === "arcade-flottante"
    readonly property bool quaiTokyo: tokyo && variante === "quai-de-nuit"
    readonly property bool ticketTokyo: tokyo && variante === "ticket-shinjuku"
    readonly property bool ligneTokyo: tokyo && variante === "panneau-de-ligne"
    readonly property bool horizon84: synthwave && variante === "horizon-84"
    readonly property bool grilleMagnetique: synthwave && variante === "grille-magnetique"
    readonly property bool echoRose: synthwave && variante === "echo-rose"
    readonly property bool millimetre: soleil && variante === "papier-millimetre"
    readonly property bool tableSolaire: soleil && variante === "table-solaire"
    readonly property bool heliographe: soleil && variante === "heliographe"
    readonly property bool heureReception: journal || catppuccin || nord || oled || apple || noctalia || vapeur || tokyo || synthwave || soleil
    readonly property bool ligneDense: terminalRetro || pluieVerte || penombre || papierEditorial || ocean || matrice || foret || cyberJaune || (neutre && !neutreGalerie) || brut || kanagawa || gruvbox || dracula || catppuccin || nord || oled || apple || noctalia || vapeur || tokyo || synthwave || soleil
    readonly property bool actionsFlexibles: pluieVerte || penombre || papierEditorial || ocean || matrice || foret || cyberJaune || neutre || brut || kanagawa || gruvbox || dracula || catppuccin || nord || oled || apple || noctalia || vapeur || tokyo || synthwave || soleil
    readonly property bool ligneCarree: dos || journal || matriceConsole || sentier || cyberJaune || brut || cadran || isobare || grilleMagnetique
    readonly property bool barreSegmentee: tube || vumetre || averse || matriceTrame || matriceConsole || cyberBalise || cadran || isobare || ligneTokyo || grilleMagnetique || millimetre

    readonly property string prefixe: soleil ? "nc-soleil-" : synthwave ? "nc-synthwave-" : tokyo ? "nc-tokyo-" : vapeur ? "nc-vapeur-" : noctalia ? "nc-noctalia-" : apple ? "nc-apple-" : oled ? "nc-oled-" : nord ? "nc-nord-" : catppuccin ? "nc-catppuccin-" : dracula ? "nc-dracula-" : gruvbox ? "nc-gruvbox-" : kanagawa ? "nc-kanagawa-" : brut ? "nc-brut-" : neutre ? "nc-neutre-" : cyberJaune ? "nc-cyberjaune-" : foret ? "nc-foret-" : matrice ? "nc-matrice-" : ocean ? "nc-ocean-" : papierEditorial ? "nc-papier-" : penombre ? "nc-penombre-" : pluieVerte ? "nc-pluie-verte-"
        : terminalRetro ? "nc-retro-" : roseAube ? "nc-rose-aube-" : "nc-sakura-"
    objectName: prefixe + "contenu"
    implicitHeight: corps.item?.implicitHeight ?? 0

    readonly property bool ticket: variante === "ticket"
    readonly property bool petale: variante === "petale"
    readonly property color encre: paletteEtendue || Couleurs.couleursFond ? PetalePanneaux.encre : "#4A1F2C"
    readonly property color encreDouce: paletteEtendue || Couleurs.couleursFond ? PetalePanneaux.secondaire : "#74505A"
    readonly property color accent: paletteEtendue || Couleurs.couleursFond ? PetalePanneaux.accent : "#A32F57"
    readonly property color rose: paletteEtendue || Couleurs.couleursFond ? PetalePanneaux.rose : "#FDE4EC"
    readonly property color rosePale: paletteEtendue || Couleurs.couleursFond ? PetalePanneaux.fondDoux : "#FBEBEB"
    readonly property color papier: paletteEtendue || Couleurs.couleursFond ? PetalePanneaux.papier : "#FFF8F5"

    Loader {
        id: corps
        width: racine.width
        sourceComponent: racine.page === "notifications" ? reception : racine.page === "musique" ? musique : null
    }

    component Libelle: Texte {
        color: racine.encre
        font.family: racine.paletteEtendue ? PetalePanneaux.corps : Couleurs.police
        font.capitalization: Font.MixedCase
    }

    component Vignette: Rectangle {
        id: vignette
        required property string illustration
        required property string symbole
        property string repli: ""
        property int resolution: 64
        color: racine.rose
        radius: Math.min(racine.soleil ? (racine.heliographe ? 6 : 3) : racine.synthwave ? (racine.grilleMagnetique ? 2 : 7) : racine.tokyo ? 4 : racine.vapeur ? (racine.vhs ? 3 : 6) : racine.prisme ? 3 : racine.oled ? 4 : racine.nord ? (racine.glacier ? 5 : 3) : racine.gruvbox ? (racine.kraft ? 6 : 3) : racine.kanagawa ? 4 : racine.brut ? 0 : racine.cyberJaune ? 1 : racine.sentier ? 3 : racine.matrice ? (racine.matriceNoeuds ? 4 : 2) : racine.ocean ? (racine.oceanSonar ? 4 : 8) : racine.papierEditorial ? (racine.epreuvePapier ? 2 : 5)
            : racine.pluieVerte ? (racine.colonnes ? 4 : 2)
            : racine.terminalRetro ? (racine.tube ? 5 : 2) : racine.pli ? 3 : 10, width / 3)
        Accessible.ignored: true
        ClippingRectangle {
            anchors.fill: parent; radius: vignette.radius; color: "transparent"
            visible: image.status === Image.Ready
            Image {
                id: image
                anchors.fill: parent
                source: vignette.illustration
                sourceSize: Qt.size(vignette.resolution, vignette.resolution)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Image {
            id: imageRepli
            anchors.centerIn: parent
            width: parent.width * .6; height: width
            source: image.status === Image.Ready ? "" : vignette.repli
            sourceSize: Qt.size(40, 40)
            visible: status === Image.Ready
        }
        Ico {
            anchors.centerIn: parent
            nom: vignette.symbole
            taille: Math.max(1, Math.min(23, vignette.width * .58))
            color: racine.accent
            visible: image.status !== Image.Ready && !imageRepli.visible
        }
    }

    Component {
        id: reception
        ColumnLayout {
            spacing: 6
            GridLayout {
                id: enTete
                visible: !racine.paletteEtendue
                Layout.fillWidth: true
                // Titre et boutons sur une ligne s'ils tiennent, sinon les boutons dessous (jamais un titre coupé)
                columns: titreReception.implicitWidth + columnSpacing + actionsReception.implicitWidth <= width ? 2 : 1
                columnSpacing: 8; rowSpacing: 2
                Libelle {
                    id: titreReception
                    Layout.fillWidth: true
                    text: Reglages.t("Notifications", "Notifications")
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
            }
            ListView {
                id: liste
                objectName: racine.prefixe + "notifs-liste"
                readonly property int hauteurLigne: racine.neutreCartouche || racine.isobare ? 40 : racine.ligneDense ? 36 : 44
                readonly property bool aDesNotifications: count > 0 && !Partage.silence
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(count, 2) * hauteurLigne + (count > 1 ? spacing : 0)
                visible: aDesNotifications
                model: Partage.silence ? null : Notifs.liste
                spacing: (racine.soleil && !racine.heliographe) || racine.ligneTokyo || racine.ticketTokyo || racine.arcade || racine.satellites || racine.encocheApple || racine.ticket || racine.ligneCarree || racine.averse || racine.pli || racine.neutreCartouche || racine.neutreGalerie || racine.velours || racine.confettis
                    || (racine.papierEditorial && !racine.fichePapier)
                    || (racine.matrice && !racine.matriceNoeuds) || racine.oceanSonar || (racine.roseAube && racine.variante === "medaillon") ? 0 : 4
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                activeFocusOnTab: true
                keyNavigationEnabled: true
                Accessible.role: Accessible.List
                Accessible.name: Reglages.t("Notifications", "Notifications")
                Keys.onReturnPressed: event => ouvrirCourante(event)
                Keys.onEnterPressed: event => ouvrirCourante(event)
                Keys.onDeletePressed: event => {
                    if (!event.isAutoRepeat && !Partage.silence && currentItem) Notifs.fermer(currentItem.modelData)
                }

                function ouvrirCourante(event) {
                    if (!event.isAutoRepeat && !Partage.silence && currentItem) { Notifs.ouvrir(currentItem.modelData); Etat.fermer() }
                }

                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }
                delegate: Item {
                    id: carte
                    required property var modelData
                    required property int index
                    readonly property bool nonLue: !Notifs.lus[modelData.id]
                    readonly property string appli: Notifs.nomAppli(modelData)
                    readonly property string quand: {
                        if (!racine.heureReception) return Notifs.quand(modelData, Etat.minute.getTime())
                        const instant = Notifs.heures[modelData.id]
                        return instant ? Qt.formatTime(new Date(instant), "hh:mm") : ""
                    }
                    readonly property string text: modelData.summary || appli
                    readonly property string message: racine.paletteEtendue ? Notifs.corps(modelData) : ""
                    readonly property bool surlignee: ouvrir.contientPointeur || retirer.contientPointeur
                        || (liste.activeFocus && ListView.isCurrentItem)

                    width: Math.max(0, liste.width - (liste.count > 2 ? 8 : 0))
                    height: liste.hauteurLigne
                    Rectangle {
                        anchors.fill: parent
                        radius: racine.soleil ? (racine.heliographe ? 3 : 0) : racine.synthwave ? (racine.grilleMagnetique ? 0 : 4) : racine.tokyo ? 3 : racine.vapeur ? (racine.vhs ? 2 : 8) : racine.prisme ? 3 : racine.noctalia ? 8 : racine.apple ? 6 : racine.oled ? 3 : racine.nord ? (racine.banquise ? 5 : 3) : racine.macaron ? 4 : racine.dracula ? (racine.sceauNocturne ? 3 : 7) : racine.gruvbox ? (racine.kraft ? 6 : racine.cassette ? 2 : 0) : racine.kanagawa ? 4 : racine.brut || racine.cyberJaune || racine.sentier ? 0 : racine.matrice ? (racine.matriceNoeuds ? 3 : 0) : racine.ocean ? (racine.oceanSonar ? 0 : 8) : racine.papierEditorial ? (racine.fichePapier ? 2 : 0)
                            : racine.pluieVerte ? (racine.colonnes ? 4 : 0)
                            : racine.terminalRetro ? (racine.tube ? 5 : 0)
                            : racine.pli || racine.ticket || (racine.roseAube && racine.variante === "medaillon") ? 0 : 10
                        topLeftRadius: racine.neutreGalerie && carte.index > 0 ? 0 : radius
                        topRightRadius: topLeftRadius
                        bottomLeftRadius: racine.neutreGalerie && carte.index < liste.count - 1 ? 0 : radius
                        bottomRightRadius: bottomLeftRadius
                        color: carte.surlignee ? racine.rose
                            : racine.soleil ? (racine.heliographe ? racine.rosePale : "transparent")
                            : racine.synthwave ? (racine.horizon84 || (racine.echoRose && carte.nonLue) ? racine.rosePale : "transparent")
                            : racine.tokyo ? (racine.quaiTokyo ? racine.rosePale : "transparent")
                            : racine.vapeur ? (racine.vhs || (racine.prismePastel && carte.nonLue) ? racine.rosePale : "transparent")
                            : racine.noctalia ? (racine.prisme || (!racine.satellites && carte.nonLue) ? racine.rosePale : "transparent")
                            : racine.apple ? (!racine.encocheApple && carte.nonLue ? racine.rosePale : "transparent")
                            : racine.oled ? (racine.pixelsJumeaux ? racine.rosePale : "transparent")
                            : racine.nord ? (racine.glacier || (racine.banquise && carte.nonLue) ? racine.rosePale : "transparent")
                            : racine.catppuccin ? (racine.macaron || (!racine.confettis && carte.nonLue) ? racine.rosePale : "transparent")
                            : racine.dracula ? (racine.sceauNocturne || (!racine.velours && carte.nonLue) ? racine.rosePale : "transparent")
                            : racine.gruvbox ? (racine.cassette || (racine.kraft && carte.nonLue) ? racine.rosePale : "transparent")
                            : racine.kanagawaCartouche ? racine.rosePale
                            : racine.brut || racine.kanagawa ? (carte.nonLue ? racine.rosePale : "transparent")
                            : racine.neutre ? (racine.neutreGalerie ? racine.rosePale : "transparent")
                            : racine.cyberJaune ? (!racine.cyberBalise || carte.nonLue ? racine.rosePale : "transparent")
                            : racine.foret ? (!racine.sentier || carte.nonLue ? racine.rosePale : "transparent")
                            : racine.matrice ? (racine.matriceNoeuds || carte.nonLue ? racine.rosePale : "transparent")
                            : racine.ocean ? (!racine.oceanSonar || carte.nonLue ? racine.rosePale : "transparent")
                            : racine.papierEditorial ? (racine.fichePapier ? racine.rosePale : "transparent")
                            : racine.pluieVerte ? (racine.colonnes ? racine.rosePale : "transparent")
                            : racine.terminalRetro ? (racine.vumetre || (racine.tube && carte.nonLue) ? racine.rosePale : "transparent")
                            : racine.penombre ? (!racine.pli && carte.nonLue ? racine.rosePale : "transparent")
                            : racine.roseAube
                              ? (carte.nonLue && racine.variante !== "medaillon" ? racine.rosePale : "transparent")
                              : racine.ticket ? "transparent" : racine.rosePale
                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            anchors.leftMargin: racine.neutreGalerie ? 8 : 0
                            anchors.rightMargin: racine.neutreGalerie ? 8 : 0
                            height: 1; color: PetalePanneaux.filet
                            visible: ((racine.soleil && !racine.heliographe) || racine.ligneTokyo || racine.arcade || racine.satellites || racine.encocheApple || racine.ligneCarree || racine.averse || racine.pli || racine.neutre || racine.velours || racine.confettis || (racine.oled && !racine.pixelsJumeaux)
                                || (racine.papierEditorial && !racine.fichePapier) || (racine.matrice && !racine.matriceNoeuds) || racine.oceanSonar || (racine.roseAube && racine.variante === "medaillon"))
                                && carte.index < liste.count - 1
                        }
                        Shape {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            anchors.margins: 3
                            height: 1
                            visible: (racine.ticket || racine.ticketTokyo) && carte.index < liste.count - 1
                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: Qt.alpha(racine.accent, .32)
                                strokeStyle: ShapePath.DashLine
                                dashPattern: [3, 3]
                                capStyle: ShapePath.FlatCap
                                startX: 0; startY: .5
                                PathLine { x: Math.max(0, carte.width - 6); y: .5 }
                            }
                        }
                    }
                    RowLayout {
                        anchors.fill: parent
                        spacing: 6
                        Rectangle {
                            visible: (racine.soleil && (!racine.heliographe || carte.width < 124)) || racine.tokyo || racine.echoRose || (racine.horizon84 && carte.width < 124) || racine.arcade || racine.prismePastel || (racine.vhs && carte.width < 124)
                                || (racine.noctalia && (!racine.prisme || carte.width < 124)) || racine.apple || (racine.papierEditorial && (!racine.fichePapier || carte.width < 124))
                                || (racine.matrice && (!racine.matriceNoeuds || carte.width < 124))
                                || (racine.foret && (!racine.clairiere || carte.width < 124))
                                || (racine.neutre && (!racine.neutreGalerie || carte.width < 124))
                                || racine.kraft || (racine.cassette && carte.width < 124)
                                || (racine.dracula && (!racine.sceauNocturne || carte.width < 124))
                                || (racine.catppuccin && (!racine.macaron || carte.width < 124))
                                || (racine.oled && (!racine.pixelsJumeaux || carte.width < 124))
                                || racine.banquise || (racine.glacier && carte.width < 124)
                                || racine.oceanSonar || racine.roseAube || racine.tube || (racine.ligneCarree && !(racine.cyberCircuit && carte.width >= 124)) || racine.averse || (racine.penombre && !racine.sceau)
                            Layout.leftMargin: racine.neutreCartouche ? 0 : 7
                            Layout.preferredWidth: racine.neutreCartouche ? 2 : 4
                            Layout.preferredHeight: racine.neutreCartouche ? 16 : 4
                            radius: (racine.ligneCarree && !racine.grilleMagnetique) || racine.quaiTokyo ? 0 : width / 2
                            color: carte.nonLue ? (racine.soleil ? racine.encre : racine.accent) : "transparent"
                        }
                        Vignette {
                            visible: !racine.paletteEtendue || racine.vumetre || racine.colonnes || racine.sceau
                                || ((racine.heliographe || racine.fichePapier || racine.matriceNoeuds || racine.clairiere || racine.cyberCircuit || racine.neutreGalerie) && carte.width >= 124)
                                || ((racine.horizon84 || racine.quaiTokyo || racine.ticketTokyo || racine.vhs || racine.prisme || racine.cassette || racine.sceauNocturne || racine.macaron || racine.glacier || racine.pixelsJumeaux) && carte.width >= 124)
                            Layout.leftMargin: 6
                            Layout.preferredWidth: Math.min(racine.heliographe || racine.horizon84 || racine.tokyo || racine.prisme || racine.pixelsJumeaux ? 24 : racine.macaron || racine.glacier ? 20 : 30, carte.width * .25)
                            Layout.preferredHeight: Layout.preferredWidth
                            illustration: Notifs.icone(carte.modelData)
                            symbole: "notifications"
                            color: racine.neutreGalerie ? racine.papier : racine.rose
                            Rectangle {
                                visible: (racine.neutreGalerie || racine.prisme) && carte.nonLue
                                anchors.right: parent.right; anchors.bottom: parent.bottom
                                width: 5; height: width; radius: racine.prisme ? 0 : width / 2; color: racine.accent
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 1
                            Libelle {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: racine.paletteEtendue && carte.appli !== "" && carte.text !== carte.appli
                                    ? carte.text + " · " + carte.appli : carte.text
                                maximumLineCount: racine.ligneDense ? 1 : 2147483647
                                font.pixelSize: 13
                                font.weight: carte.nonLue ? Font.DemiBold : Font.Normal
                            }
                            Libelle {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: racine.paletteEtendue ? carte.message
                                    : carte.quand ? carte.quand + " · " + carte.appli : carte.appli
                                visible: !racine.paletteEtendue || text !== ""
                                maximumLineCount: racine.ligneDense ? 1 : 2147483647
                                font.pixelSize: 10
                                color: racine.encreDouce
                            }
                        }
                        Rectangle {
                            visible: racine.colonnes || racine.sceau || (racine.vumetre && carte.nonLue) || (racine.sceauNocturne && carte.width >= 124)
                                || ((racine.heliographe || racine.horizon84 || racine.vhs || racine.fichePapier || racine.cassette || racine.macaron || racine.glacier || racine.pixelsJumeaux) && carte.width >= 124)
                            Layout.preferredWidth: 4; Layout.preferredHeight: 4; radius: racine.sceau ? 2 : 0
                            color: carte.nonLue ? (racine.soleil ? racine.encre : racine.accent) : "transparent"
                        }
                        Libelle {
                            objectName: racine.pluieVerte || racine.heureReception ? racine.prefixe + "notif-heure-" + carte.modelData.id : ""
                            visible: racine.paletteEtendue && (racine.journal || carte.quand !== "") && carte.width >= 140
                            Layout.preferredWidth: racine.heureReception ? 36 : implicitWidth
                            horizontalAlignment: racine.heureReception ? Text.AlignRight : Text.AlignLeft
                            font.features: racine.heureReception ? ({ "tnum": 1 }) : ({})
                            text: carte.quand; font.pixelSize: 10; color: racine.encreDouce
                        }
                        Rectangle {
                            visible: !racine.paletteEtendue
                            Layout.preferredWidth: 5
                            Layout.preferredHeight: 5
                            radius: width / 2
                            color: carte.nonLue ? racine.accent : "transparent"
                        }
                        ControleAction {
                            id: retirer
                            objectName: racine.prefixe + "notif-retirer-" + carte.modelData.id
                            Layout.preferredWidth: 30
                            Layout.fillHeight: true
                            Layout.rightMargin: 3
                            text: Reglages.t("Supprimer la notification", "Dismiss notification")
                            Accessible.name: text + " : " + carte.text
                            onClicked: if (!Partage.silence) Notifs.fermer(carte.modelData)
                            background: Rectangle {
                                anchors.centerIn: parent
                                width: 26; height: 26
                                radius: racine.cyberJaune || racine.papierEditorial || racine.pluieVerte || racine.pli || (racine.terminalRetro && !racine.tube) ? 2 : 13
                                color: retirer.contientPointeur ? racine.rose : "transparent"
                            }
                            contentItem: Ico { nom: "close"; taille: 16; color: racine.accent }
                        }
                    }
                    ControleAction {
                        id: ouvrir
                        anchors.fill: parent
                        anchors.rightMargin: retirer.width + 3
                        objectName: racine.prefixe + "notif-" + carte.modelData.id
                        text: carte.text
                        Accessible.name: text
                        Accessible.description: carte.appli + (carte.quand ? ", " + carte.quand : "")
                            + (carte.message ? ", " + carte.message : "")
                            + (carte.nonLue ? Reglages.t(", non lue", ", unread") : "")
                        onClicked: if (!Partage.silence) { Notifs.ouvrir(carte.modelData); Etat.fermer() }
                    }
                }
            }
            Libelle {
                objectName: racine.prefixe + "notifs-vide"
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                visible: !liste.aDesNotifications
                text: Partage.silence ? Reglages.t("Notifications masquées", "Notifications hidden")
                    : Reglages.t("Aucune notification", "No notifications")
                color: racine.encreDouce
                horizontalAlignment: Text.AlignHCenter
            }
            ColumnLayout {
                id: pied
                Layout.fillWidth: true
                visible: racine.paletteEtendue
                spacing: 2
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: PetalePanneaux.filet
                }
            }
            RowLayout {
                id: actionsReception
                parent: racine.paletteEtendue ? pied : enTete
                Layout.fillWidth: racine.paletteEtendue
                Layout.alignment: Qt.AlignRight
                spacing: 2
                ActionReception {
                    objectName: racine.prefixe + "notifs-tout-lire"
                    visible: liste.aDesNotifications
                    Layout.minimumWidth: racine.paletteEtendue ? 0 : implicitWidth
                    Layout.fillWidth: racine.actionsFlexibles
                    alignement: racine.actionsFlexibles ? Text.AlignLeft : Text.AlignHCenter
                    text: racine.actionsFlexibles && racine.width < 280 ? Reglages.t("Tout lire", "Read all")
                        : Reglages.t("Marquer comme lues", "Mark as read")
                    onClicked: if (!Partage.silence) Notifs.toutLire()
                }
                Item { visible: racine.paletteEtendue && !racine.actionsFlexibles; Layout.fillWidth: true }
                // La page complète (groupes, reports, applis masquées, mises à jour) : utile même sans notification à lire ici
                ActionReception {
                    objectName: racine.prefixe + "notifs-tout-voir"
                    Layout.minimumWidth: racine.paletteEtendue ? 0 : implicitWidth
                    Layout.fillWidth: racine.actionsFlexibles
                    text: Reglages.t("Tout voir", "See all")
                    onClicked: Etat.notifsCompletes = true
                }
                Item { visible: racine.paletteEtendue && !racine.actionsFlexibles; Layout.fillWidth: true }
                ActionReception {
                    objectName: racine.prefixe + "notifs-tout-effacer"
                    visible: liste.aDesNotifications
                    surFond: racine.heliographe || racine.horizon84 || racine.vhs || racine.prisme || racine.fichePapier || racine.cassette || racine.sceauNocturne || racine.macaron || racine.glacier || racine.pixelsJumeaux
                    Layout.minimumWidth: racine.paletteEtendue ? 0 : implicitWidth
                    Layout.fillWidth: racine.actionsFlexibles && !racine.glacier
                    alignement: racine.actionsFlexibles && !racine.glacier ? Text.AlignRight : Text.AlignHCenter
                    text: racine.actionsFlexibles && racine.width < 210 ? Reglages.t("Effacer", "Clear")
                        : Reglages.t("Tout effacer", "Clear all")
                    onClicked: if (!Partage.silence) Notifs.toutEffacer()
                }
            }
        }
    }

    component ActionReception: ControleAction {
        id: action
        property bool surFond: false
        property int alignement: Text.AlignHCenter
        implicitWidth: contentItem.implicitWidth + 12
        implicitHeight: 27
        padding: 0
        opacity: enabled ? 1 : .58
        Accessible.name: text
        background: Rectangle {
            color: action.contientPointeur ? racine.rose : action.surFond ? racine.rosePale : "transparent"
            radius: racine.soleil || racine.tokyo || racine.vhs || racine.prisme || racine.oled || racine.nord ? 3 : racine.gruvbox ? 2 : racine.kanagawa ? 4 : racine.brut ? 0 : racine.matrice || racine.sentier ? 2 : racine.ocean ? (racine.oceanSonar ? 3 : 8) : racine.papierEditorial || racine.pluieVerte || racine.pli || (racine.terminalRetro && !racine.tube) ? 2 : height / 2
        }
        contentItem: Libelle {
            text: action.text
            color: racine.soleil || racine.dracula || racine.nord ? PetalePanneaux.accentTexte : racine.accent
            font.pixelSize: 11
            font.weight: Font.DemiBold
            horizontalAlignment: action.alignement
        }
    }

    Component {
        id: musique
        GridLayout {
            id: lecteurIle
            readonly property var lecteur: Etat.lecteur
            readonly property bool coteACote: width >= 220 && !racine.brut && (racine.soleil ? racine.tableSolaire : racine.synthwave ? racine.echoRose : racine.tokyo ? racine.ticketTokyo : racine.vapeur ? racine.vhs : racine.noctalia ? racine.satellites : racine.apple ? racine.encocheApple : racine.oled ? racine.variante === "obturateur" : racine.nord ? racine.banquise : racine.catppuccin ? racine.confettis : racine.dracula ? racine.velours : racine.gruvbox ? racine.cassette : racine.neutre ? racine.neutreGalerie : racine.cyberJaune ? racine.cyberCircuit : racine.foret ? racine.clairiere : racine.matrice ? racine.matriceNoeuds : racine.ocean ? racine.oceanArchipel : racine.papierEditorial ? racine.fichePapier
                : racine.pluieVerte ? racine.journal
                : racine.terminalRetro ? racine.dos : racine.roseAube ? racine.variante === "medaillon"
                : racine.penombre ? racine.pli : racine.kanagawa ? racine.variante === "ecume" : !racine.petale)
            readonly property bool positionConnue: !!lecteur && lecteur.positionSupported
            readonly property real duree: lecteur && lecteur.lengthSupported ? Math.max(0, lecteur.length) : 0
            readonly property real position: positionConnue ? borner(lecteur.position) : 0
            readonly property bool peutChercher: positionConnue && duree > 0 && lecteur.canSeek
            columns: 3
            columnSpacing: racine.neutreGalerie ? 12 : 8; rowSpacing: 7

            function borner(s) { return Math.max(0, duree > 0 ? Math.min(duree, s) : s) }
            function chercher(s) { if (peutChercher) lecteur.position = borner(s) }
            function temps(s) {
                const secondes = Math.floor(s)
                return Math.floor(secondes / 60) + ":" + String(secondes % 60).padStart(2, "0")
            }

            Vignette {
                objectName: racine.prefixe + "musique-pochette"
                Layout.row: 0; Layout.column: 0
                Layout.rowSpan: racine.neutreGalerie && lecteurIle.coteACote ? 2 : 1
                Layout.alignment: racine.neutreGalerie ? Qt.AlignTop : Qt.AlignVCenter
                Layout.preferredWidth: Math.min(racine.matrice ? (racine.matriceNoeuds ? 42 : 46) : racine.ocean ? (racine.oceanArchipel ? 42 : 48)
                    : racine.papierEditorial ? (racine.fichePapier ? 42 : racine.epreuvePapier ? 48 : 54)
                    : racine.pluieVerte ? (racine.journal ? 42 : 48)
                    : racine.terminalRetro ? (racine.dos ? 40 : 44)
                    : racine.roseAube ? (racine.variante === "medaillon" ? 42 : 48)
                    : racine.penombre ? (racine.sceau ? 52 : 44)
                    : racine.foret ? (racine.clairiere ? 44 : 50)
                    : racine.cyberJaune ? (racine.cyberCircuit ? 44 : 50)
                    : racine.neutre ? (racine.neutreGalerie ? 66 : racine.neutreCartouche ? 40 : 38)
                    : racine.soleil ? (racine.heliographe ? 54 : racine.millimetre ? 48 : 42)
                    : racine.synthwave ? (racine.horizon84 ? 56 : racine.grilleMagnetique ? 48 : 42)
                    : racine.tokyo ? (racine.ticketTokyo ? 42 : racine.ligneTokyo ? 50 : 56)
                    : racine.vapeur ? (racine.prismePastel ? 56 : racine.arcade ? 48 : 43)
                    : racine.noctalia ? (racine.satellites ? 42 : racine.prisme ? 52 : 47)
                    : racine.apple ? (racine.encocheApple ? 44 : 52)
                    : racine.oled ? (racine.pixelsJumeaux ? 54 : 44)
                    : racine.nord ? (racine.glacier ? 54 : racine.isobare ? 48 : 42)
                    : racine.catppuccin ? (racine.confettis ? 42 : racine.macaron ? 46 : 54)
                    : racine.dracula ? (racine.velours ? 42 : racine.sceauNocturne ? 52 : 46)
                    : racine.gruvbox ? (racine.kraft ? 54 : 44)
                    : racine.petale ? 54 : 42, racine.width * .28)
                Layout.preferredHeight: Layout.preferredWidth
                color: racine.soleil ? Qt.tint(racine.rosePale, Qt.alpha(PetalePanneaux.sarcelle, .22))
                    : racine.vapeur || racine.tokyo || racine.synthwave ? Qt.tint(racine.rosePale, Qt.alpha(PetalePanneaux.sarcelle, .20))
                    : racine.apple ? Qt.tint(racine.rosePale, Qt.alpha(PetalePanneaux.indigoApple, .28))
                    : racine.prisme ? Qt.tint(racine.rosePale, Qt.alpha(PetalePanneaux.sarcelle, .20))
                    : racine.neutreGalerie ? racine.rosePale : racine.rose
                illustration: Etat.pochette
                repli: Etat.iconeLecteur
                symbole: "music_note"
                resolution: 160
            }
            ColumnLayout {
                Layout.row: 0; Layout.column: 1
                Layout.columnSpan: lecteurIle.coteACote ? 1 : 2
                Layout.fillWidth: true; Layout.minimumWidth: 0
                spacing: 2
                Libelle {
                    objectName: racine.prefixe + "musique-titre"
                    Layout.fillWidth: true; Layout.minimumWidth: 0
                    text: Etat.titre || (lecteurIle.lecteur ? Reglages.t("Sans titre", "Untitled") : Reglages.t("Aucun lecteur", "No player"))
                    font.family: racine.paletteEtendue ? PetalePanneaux.titre : Couleurs.police
                    font.pixelSize: racine.paletteEtendue || racine.petale ? 17 : 14
                    font.weight: Font.DemiBold
                }
                Libelle {
                    objectName: racine.prefixe + "musique-artiste"
                    Layout.fillWidth: true; Layout.minimumWidth: 0
                    text: Etat.artiste || (lecteurIle.lecteur?.identity ?? "")
                    visible: text !== ""
                    font.pixelSize: 11
                    color: racine.encreDouce
                }
            }
            ColumnLayout {
                Layout.row: 1
                Layout.column: racine.neutreGalerie && lecteurIle.coteACote ? 1 : 0
                Layout.columnSpan: racine.neutreGalerie && lecteurIle.coteACote ? 2 : 3
                Layout.fillWidth: true
                spacing: 0
                Item {
                    id: progression
                    readonly property real value: geste.pressed && geste.memePiste ? geste.apercu : lecteurIle.position
                    readonly property real minimumValue: 0
                    readonly property real maximumValue: lecteurIle.duree
                    readonly property real stepSize: 5
                    readonly property real fraction: maximumValue > 0 ? value / maximumValue : 0
                    objectName: racine.prefixe + "musique-progression"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 17
                    enabled: lecteurIle.peutChercher
                    activeFocusOnTab: enabled
                    Accessible.role: enabled ? Accessible.Slider : Accessible.ProgressBar
                    Accessible.name: Reglages.t("Position de lecture", "Playback position")
                    Accessible.focusable: enabled
                    Accessible.ignored: !lecteurIle.positionConnue || maximumValue <= 0
                    Accessible.onIncreaseAction: lecteurIle.chercher(value + stepSize)
                    Accessible.onDecreaseAction: lecteurIle.chercher(value - stepSize)
                    Keys.onRightPressed: lecteurIle.chercher(value + stepSize)
                    Keys.onLeftPressed: lecteurIle.chercher(value - stepSize)
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Home) lecteurIle.chercher(0)
                        else if (event.key === Qt.Key_End) lecteurIle.chercher(maximumValue)
                        else return
                        event.accepted = true
                    }

                    Item {
                        id: segments
                        objectName: racine.prefixe + "musique-segments"
                        anchors.fill: parent
                        visible: racine.barreSegmentee
                        readonly property int compte: Math.max(1, Math.min(racine.isobare || racine.cadran || racine.tube ? 23 : racine.grilleMagnetique ? 27 : racine.millimetre ? 23 : racine.averse || racine.ligneTokyo ? 24 : 14,
                            Math.floor(width / (racine.vumetre ? 14 : 10))))
                        readonly property real pas: width / compte
                        readonly property color allume: racine.millimetre ? racine.encre : racine.vumetre ? PetalePanneaux.terracotta : racine.accent
                        Repeater {
                            model: segments.visible ? segments.compte : 0
                            Rectangle {
                                id: segment
                                required property int index
                                x: index * segments.pas
                                width: Math.max(0, segments.pas - (index < segments.compte - 1 ? 2 : 0))
                                height: racine.vumetre ? 6 : 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: racine.millimetre ? PetalePanneaux.filet : Qt.alpha(segments.allume, .24)
                                Rectangle {
                                    width: segment.width * Math.max(0, Math.min(1, progression.fraction * segments.compte - segment.index))
                                    height: parent.height
                                    color: segments.allume
                                }
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: progression.activeFocus
                            color: "transparent"
                            border.color: segments.allume
                        }
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !racine.barreSegmentee
                        width: parent.width; height: racine.paletteEtendue ? 3 : 4
                        radius: racine.ligneCarree || racine.epreuvePapier || racine.oceanSonar ? 0 : height / 2
                        color: racine.paletteEtendue ? PetalePanneaux.filet : Qt.alpha(racine.accent, .22)
                        Rectangle {
                            width: parent.width * progression.fraction; height: parent.height
                            radius: racine.ligneCarree || racine.epreuvePapier || racine.oceanSonar ? 0 : 2
                            color: racine.soleil ? racine.encre : racine.apple ? PetalePanneaux.bleuApple : racine.accent
                        }
                    }
                    Rectangle {
                        visible: !racine.barreSegmentee && progression.enabled
                            && (geste.containsMouse || progression.activeFocus || geste.pressed
                                || (racine.papierEditorial && racine.variante === "feuillet") || (racine.ocean && !racine.oceanSonar)
                                || racine.heliographe || racine.horizon84 || racine.quaiTokyo || racine.prismePastel || racine.prisme || racine.verreDouble || racine.pixelsJumeaux || racine.glacier || (racine.catppuccin && racine.variante === "mousse")
                                || racine.colonnes || racine.sceau || racine.sceauNocturne || racine.matriceNoeuds || racine.clairiere || racine.cyberCircuit || racine.kraft || (racine.roseAube && racine.variante === "carnet"))
                        width: Math.min(racine.paletteEtendue ? 7 : 9, parent.width); height: width
                        radius: racine.ligneCarree ? 0 : width / 2
                        x: Math.min(parent.width - width, Math.max(0, parent.width * progression.fraction - width / 2))
                        anchors.verticalCenter: parent.verticalCenter
                        color: racine.soleil ? racine.encre : racine.apple ? PetalePanneaux.bleuApple : racine.accent
                    }
                    MouseArea {
                        id: geste
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        property var lecteurDepart: null
                        property var pisteDepart
                        property real apercu: 0
                        readonly property bool memePiste: !!lecteurIle.lecteur && lecteurDepart === lecteurIle.lecteur
                            && pisteDepart === lecteurIle.lecteur.uniqueId
                        function valeur(x) { return lecteurIle.borner(lecteurIle.duree * x / Math.max(1, width)) }
                        onPressed: event => {
                            progression.forceActiveFocus(Qt.MouseFocusReason)
                            lecteurDepart = lecteurIle.lecteur
                            pisteDepart = lecteurIle.lecteur.uniqueId
                            apercu = valeur(event.x)
                        }
                        onPositionChanged: event => { if (pressed) apercu = valeur(event.x) }
                        onReleased: event => {
                            if (memePiste) lecteurIle.chercher(valeur(event.x))
                            lecteurDepart = null
                        }
                        onCanceled: lecteurDepart = null
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Libelle {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: lecteurIle.positionConnue ? lecteurIle.temps(progression.value) : "—:—"
                        font.pixelSize: 10
                        color: racine.encreDouce
                    }
                    Libelle {
                        text: lecteurIle.positionConnue && lecteurIle.duree > 0
                            ? racine.paletteEtendue ? lecteurIle.temps(lecteurIle.duree)
                              : "−" + lecteurIle.temps(lecteurIle.duree - progression.value) : "—:—"
                        font.pixelSize: 10
                        color: racine.encreDouce
                    }
                }
            }
            RowLayout {
                id: transport
                Layout.row: lecteurIle.coteACote ? 0 : 2
                Layout.column: lecteurIle.coteACote ? 2 : 0
                Layout.columnSpan: lecteurIle.coteACote ? 1 : 3
                Layout.alignment: Qt.AlignHCenter
                spacing: racine.petale ? 9 : 2
                Repeater {
                    model: 3
                    delegate: ControleAction {
                        id: touche
                        required property int index
                        objectName: racine.prefixe + "transport-" + ["precedent", "lecture", "suivant"][index]
                        readonly property bool lecture: index === 1
                        enabled: !!lecteurIle.lecteur && (index === 0 ? lecteurIle.lecteur.canGoPrevious
                            : lecture ? lecteurIle.lecteur.canTogglePlaying : lecteurIle.lecteur.canGoNext)
                        opacity: enabled ? 1 : .45
                        implicitWidth: Math.min(racine.petale ? (lecture ? 40 : 34)
                            : (racine.tableSolaire || racine.fichePapier || racine.oceanArchipel || racine.matriceNoeuds || racine.cyberCircuit || racine.neutreGalerie || racine.cassette || racine.velours || racine.confettis || racine.banquise || racine.oled || racine.apple || racine.noctalia || racine.vapeur || racine.tokyo || racine.echoRose) && lecteurIle.coteACote ? 25 : 30,
                            Math.max(0, (racine.width - 2 * transport.spacing) / 3))
                        implicitHeight: implicitWidth
                        padding: 0
                        text: index === 0 ? Reglages.t("Précédent", "Previous")
                            : lecture ? (Etat.joue ? "Pause" : Reglages.t("Lecture", "Play")) : Reglages.t("Suivant", "Next")
                        Accessible.name: text
                        background: Rectangle {
                            radius: (racine.soleil && !racine.heliographe) || racine.grilleMagnetique || racine.tokyo || racine.vhs || racine.prisme || (racine.oled && racine.variante !== "noir-sur-noir") || racine.isobare || racine.banquise || racine.cassette || racine.cadran ? 4 : racine.brut ? 0 : racine.kanagawaCartouche ? 4 : racine.matrice ? 2 : racine.oceanSonar ? 4 : racine.epreuvePapier ? 3 : racine.pluieVerte ? (racine.colonnes || racine.averse ? 4 : 2)
                                : racine.pli ? 3 : racine.terminalRetro && !racine.tube ? (racine.dos ? 2 : 4) : height / 2
                            color: touche.lecture && !racine.neutreCartouche
                                ? (racine.soleil ? racine.encre : racine.neutreGalerie && touche.contientPointeur ? PetalePanneaux.encre : racine.accent)
                                : (touche.lecture || touche.contientPointeur || racine.petale || (racine.apple && touche.activeFocus) ? racine.rose : "transparent")
                        }
                        contentItem: Ico {
                            nom: touche.index === 0 ? "skip_previous"
                                : touche.lecture ? (Etat.joue ? "pause" : "play_arrow") : "skip_next"
                            taille: Math.max(1, Math.min(touche.lecture ? 22 : 19, touche.width - 4))
                            color: touche.lecture && !racine.neutreCartouche
                                ? (Couleurs.couleursFond ? (racine.soleil || (racine.neutreGalerie && touche.contientPointeur)
                                        ? racine.papier : PetalePanneaux.surAccent)
                                   : racine.noctalia ? Couleurs.v("surAccent", "#131318") : racine.papier)
                                : racine.soleil ? racine.encre : racine.accent
                        }
                        onClicked: {
                            if (index === 0 && lecteurIle.lecteur?.canGoPrevious) lecteurIle.lecteur.previous()
                            else if (index === 1) Etat.lecturePause()
                            else if (index === 2 && lecteurIle.lecteur?.canGoNext) lecteurIle.lecteur.next()
                        }
                    }
                }
            }
        }
    }
}
