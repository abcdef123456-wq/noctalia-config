// Lanceur du thème Sakura, « Tanzaku » : la pilule s'élargit pour la saisie, une tringle se déploie dessous et chaque
// résultat y pend sur une bande de papier. La bande choisie descend et se teinte ; cinq bandes à la fois.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(1000 * echelle)
    readonly property int hauteurVoulue: Math.ceil((deploye ? 410 : 46) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: titre, weight: Font.DemiBold, pixelSize: 23 })
    readonly property color encreInvite: sec
    readonly property Component curseur: Rectangle { width: 2; color: PetalePanneaux.accent; visible: p.lanceur.actif }

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    // L'accent d'un fond d'écran n'est garanti qu'à 3:1 (icônes, traits) ; mêlé d'encre, il passe 4,5:1 pour un petit texte
    readonly property color accentTexte: PetalePanneaux.couleursFond ? Qt.tint(accent, Qt.alpha(encre, .3)) : accent
    readonly property string titre: Qt.fontFamilies().includes("NC Serif JP") ? "NC Serif JP" : PetalePanneaux.titre
    readonly property string corps: Qt.fontFamilies().includes("Inter") ? "Inter" : PetalePanneaux.corps
    readonly property real echelle: Math.min(.8, (lanceur.place.width - 12) / 1000, lanceur.place.height / 440)

    // ── Résultats : cinq places de 180 px, dont deux ou trois pour une réponse ──
    readonly property int nombre: lanceur.resultats.length
    readonly property bool repond: lanceur.reponse !== ""
    readonly property int placesReponse: !repond ? 0 : nombre > 2 ? 2 : 3
    readonly property int visibles: Math.min(nombre, 5 - placesReponse)
    property int premier: 0              // première bande montrée, quand toutes ne tiennent pas
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - visibles, Math.max(lanceur.sel - visibles + 1, Math.min(premier, lanceur.sel))))
    }
    onNombreChanged: cadrer()
    onVisiblesChanged: cadrer()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } }
    function choisir(rang) { lanceur.sel = Math.max(0, Math.min(nombre - 1, rang)) }
    // ← → parcourent la rangée quand le champ n'en veut pas : le curseur est déjà au bout du texte de ce côté
    function glisser(e, sens) {
        e.accepted = nombre > 0 && !(e.modifiers & ~Qt.KeypadModifier)
        if (e.accepted) choisir(lanceur.sel + sens)
    }
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // ── La tringle : sortie dès qu'il y a quelque chose à y pendre, rentrée quand la saisie est vide ──
    readonly property bool plein: nombre > 0 || repond
    property bool deploye: false
    property bool rien: false            // « Rien au nom de » : seulement si ça dure (une recherche de fichiers prend un instant)
    onPleinChanged: suivre()
    Component.onCompleted: suivre()
    function suivre() {
        if (plein) { rien = false; deploye = true }
        else if (lanceur.q === "") { rien = false; deploye = false }
    }
    Connections { target: p.lanceur; function onQChanged() { p.suivre() } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.deploye = true } }

    // ── Mouvement : la pilule (0 à 230 ms), la tringle, puis les bandes, du milieu vers les bords ; à rebours à la fermeture ──
    function phase(v, debut, fin) { const x = Math.max(0, Math.min(1, (v - debut) / (fin - debut))); return x * x * (3 - 2 * x) }
    readonly property real largeur: phase(lanceur.avancement, 0, .575)
    property real pose: deploye ? 1 : 0
    Behavior on pose { enabled: p.lanceur.anime; NumberAnimation { duration: 400 } }
    readonly property real tenue: Math.min(pose, lanceur.avancement)
    readonly property real tringle: phase(tenue, .05, .45)
    // Une bande bascule depuis le fond, passe devant, revient, se pose : un seul balancement
    function balance(x) {
        return x < .55 ? -84 + 101 * Math.sin(x / .55 * Math.PI / 2) : x < .8 ? 17 - 23 * phase(x, .55, .8) : -6 + 6 * phase(x, .8, 1)
    }

    component Corps: Text {
        textFormat: Text.PlainText
        font.family: p.corps; font.pixelSize: 16
        lineHeightMode: Text.FixedHeight; lineHeight: 19
        color: p.sec; elide: Text.ElideRight
    }
    component Titre: Text {
        textFormat: Text.PlainText
        font.family: p.titre; font.weight: Font.DemiBold
        lineHeightMode: Text.FixedHeight; lineHeight: Math.round(font.pixelSize * 1.2)
        color: p.encre; elide: Text.ElideRight; wrapMode: Text.Wrap
    }
    component Bouton: Rectangle {
        property alias text: libelle.text
        property alias encre: libelle.color
        signal clic
        height: 31; radius: 15.5
        Corps {
            id: libelle
            width: parent.width - 16; height: parent.height; anchors.horizontalCenter: parent.horizontalCenter
            lineHeightMode: Text.ProportionalHeight; lineHeight: 1
            font.weight: Font.DemiBold; color: PetalePanneaux.surAccent
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        }
        MouseArea { anchors.fill: parent; onClicked: parent.clic() }
    }

    // Une feuille pendue à la tringle : son cordon, son papier dégradé, ses brumes. L'origine est au bas de la tringle
    component Bande: Item {
        id: bande
        property real entree: 1          // 0 : repliée derrière la tringle ; 1 : posée
        property real choix: 0           // 0 à 1 : descendue et teintée
        property color teinte: p.accent
        property var brumes: [[0, 84, 26], [46, 158, 38], [0, 126, 50], [62, 158, 62], [0, 158, 74]]      // [début, fin, y] sur 158 × 84
        property bool miroir: false
        property real hauteur: 292
        default property alias contenu: feuille.data
        readonly property real fil: 20 + 26 * choix
        width: 158
        opacity: Math.min(1, entree / .18)
        transform: Rotation { origin.x: bande.width / 2; axis { x: 1; y: 0; z: 0 } angle: p.balance(bande.entree) }
        OmbreSakura { anchors.fill: feuille; anchors.topMargin: 10 + 12 * bande.choix; anchors.bottomMargin: -anchors.topMargin
                      flou: 24 + 16 * bande.choix; force: .2 + .1 * bande.choix }
        OmbreSakura { anchors.fill: feuille; anchors.topMargin: 1; anchors.bottomMargin: -1; flou: 4; force: .26; voiles: 4 }
        Rectangle {
            id: feuille
            y: bande.fil; width: bande.width; height: bande.hauteur; radius: 3
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.tint(p.papier, Qt.alpha(bande.teinte, .17 + .29 * bande.choix)) }
                GradientStop { position: .3 + .04 * bande.choix; color: p.papier }
                GradientStop { position: .74; color: p.papier }
                GradientStop { position: 1; color: PetalePanneaux.rose }
            }
            Repeater {
                model: bande.brumes
                Rectangle {
                    required property var modelData
                    readonly property real k: bande.width / 158
                    readonly property bool gauche: bande.miroir ? modelData[1] === 158 : modelData[0] === 0
                    readonly property bool droite: bande.miroir ? modelData[0] === 0 : modelData[1] === 158
                    readonly property real bas: modelData[2] === 74 ? 3 : 0
                    x: (bande.miroir ? 158 - modelData[1] : modelData[0]) * k; y: feuille.height - (84 - modelData[2]) * k
                    width: (modelData[1] - modelData[0]) * k; height: (bande.brumes.length > 2 ? 10 : 12) * k; radius: height / 2
                    topLeftRadius: gauche ? 0 : radius; bottomLeftRadius: gauche ? bas : radius
                    topRightRadius: droite ? 0 : radius; bottomRightRadius: droite ? bas : radius
                    color: Qt.tint(p.papier, Qt.alpha(p.accent, .15))
                }
            }
        }
        Rectangle { x: bande.width / 2 - 4.5; y: bande.fil + 9; width: 9; height: 9; radius: 4.5; color: Qt.tint(p.papier, Qt.alpha(p.encre, .62)) }
        Rectangle { x: bande.width / 2 - .8; width: 1.6; height: bande.fil + 13; color: p.encre; antialiasing: true }
    }

    // Entre les bandes il n'y a que le fond d'écran : y cliquer referme, comme à côté du lanceur
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: e => e.accepted = !pilule.contains(mapToItem(pilule, e.x, e.y))
        onClicked: p.lanceur.echap()
    }

    Item {
        width: 1000; height: 410
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── Bandes ──
        Item {
            id: rangee
            y: 72; width: 1000; height: 338
            visible: p.tenue > 0
            // Position du centre d'une place (0 à gauche) quand il y en a n
            readonly property real occupees: p.placesReponse + p.visibles
            function centre(place) { return 500 + (place - (occupees - 1) / 2) * 180 }
            function entree(x) { return Math.max(0, Math.min(1, (p.tenue - .15 - Math.abs(x - 500) / 360 * .15) / .7)) }
            property real decalage: p.premier
            Behavior on decalage { enabled: p.lanceur.anime; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            MouseArea {                  // la molette passe d'une bande à l'autre
                property real cumul: 0
                anchors.fill: parent; acceptedButtons: Qt.NoButton
                onWheel: e => {
                    cumul += e.angleDelta.y || e.angleDelta.x
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    if (crans !== 0) p.choisir(p.lanceur.sel - crans)
                }
            }

            Bande {
                visible: p.repond
                width: p.placesReponse * 180 - 22
                x: rangee.centre((p.placesReponse - 1) / 2) - width / 2
                entree: rangee.entree(x + width / 2)
                brumes: []
                Corps {
                    id: titreReponse
                    objectName: "nc-spotlight-reponse"
                    x: 24; y: 40; width: parent.width - 48; text: p.lanceur.titreReponse; font.weight: Font.DemiBold; color: p.accentTexte
                }
                Flickable {
                    x: 24; y: 66; width: parent.width - 48; height: 292 - y - 18
                    contentHeight: texteReponse.implicitHeight; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Corps { id: texteReponse; width: parent.width; text: p.lanceur.reponse; color: p.encre; lineHeight: 20
                            wrapMode: Text.Wrap; elide: Text.ElideNone }
                }
            }

            Repeater {
                model: p.lanceur.resultats
                Item {
                    id: resultat
                    required property var modelData
                    required property int index
                    readonly property bool choisi: index === p.lanceur.sel
                    readonly property bool confirme: index === p.lanceur.confirmer
                    readonly property real rangVu: index - rangee.decalage
                    readonly property string aide: (modelData.aide || "↵").split(" · ")[0].trim()      // « ↵ installer » : ce que fait Entrée
                    property real choix: choisi ? 1 : 0
                    Behavior on choix { enabled: p.lanceur.anime; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    x: rangee.centre(p.placesReponse + rangVu) - 79; width: 158; height: 338; z: -choix
                    // Une bande qui quitte la rangée s'efface au bout de la tringle
                    opacity: Math.max(0, 1 - Math.max(-rangVu, rangVu - p.visibles + 1, 0) * 1.6)
                    visible: opacity > 0

                    // La zone ne bouge pas avec la bande : la souris au bord ne la perd pas quand elle descend
                    LanceurZone { id: zone; y: 20; width: 158; height: 292 + 26 * resultat.choix; lanceur: p.lanceur; rang: resultat.index }
                    Bande {
                        entree: rangee.entree(resultat.x + 79)
                        choix: resultat.choix
                        miroir: resultat.index % 2 === 1
                        teinte: resultat.confirme ? PetalePanneaux.danger : p.accent

                        Item {
                            visible: !resultat.confirme
                            x: 15; y: 44; width: 128; height: 52
                            Image {
                                id: icone
                                y: 2; width: 48; height: 48
                                source: (resultat.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (resultat.modelData.icone || "")
                                sourceSize: Qt.size(96, 96); visible: status === Image.Ready
                            }
                            Ico { x: -4; width: 52; height: 52; visible: !icone.visible && !resultat.modelData.emoji
                                  nom: resultat.modelData.glyphe || "search"; taille: 52; graisse: 400; color: p.accent }
                            Text { textFormat: Text.PlainText; height: 52; visible: !!resultat.modelData.emoji
                                   text: resultat.modelData.emoji || ""; font.pixelSize: 42; verticalAlignment: Text.AlignVCenter }
                        }
                        Titre {
                            id: nom
                            // Deux lignes en grand si ça tient, sans couper un mot ; sinon trois lignes en plus petit (noms de fichiers)
                            readonly property bool petit: essai.lineCount > 2 || essai.contentWidth > 130 * 22 / 17
                            Titre { id: essai; visible: false; width: 130; font.pixelSize: 22; wrapMode: Text.WordWrap; elide: Text.ElideNone; text: nom.text }
                            visible: !resultat.confirme
                            x: 15; y: 112; width: 130
                            text: resultat.modelData.titre
                            font.pixelSize: petit ? 17 : Math.min(22, Math.floor(22 * 130 / Math.max(1, essai.contentWidth)))
                            maximumLineCount: petit ? 3 : 2
                        }
                        Corps {
                            visible: !resultat.confirme && text !== ""
                            x: 15; y: nom.y + nom.height + 3; width: 130
                            text: resultat.modelData.sous || ""
                            wrapMode: Text.Wrap; maximumLineCount: nom.lineCount > 2 ? 2 : 3
                        }
                        Bouton {
                            // Sans « ↵ », l'aide est un état (« déjà installé »), pas une action
                            readonly property bool action: resultat.aide[0] === "↵"
                            readonly property string verbe: resultat.aide.slice(action ? 1 : 0).trim()
                            visible: opacity > 0 && !resultat.confirme
                            opacity: resultat.choix
                            x: 12; y: 248 + 7 * (1 - resultat.choix); width: 134
                            color: action ? p.accent : PetalePanneaux.rose; encre: action ? PetalePanneaux.surAccent : p.sec
                            text: verbe === "" ? Reglages.t("Entrée", "Enter") : verbe[0].toUpperCase() + verbe.slice(1)
                            onClic: p.lanceur.valider(resultat.index, false)
                        }
                        // La suppression à la souris, sur les résultats qui en ont une
                        Rectangle {
                            objectName: "nc-spotlight-moins"
                            visible: !!resultat.modelData.suppr && !resultat.confirme && (resultat.choisi || zone.containsMouse || zoneMoins.containsMouse)
                            x: 121; y: 59; width: 22; height: 22; radius: 11
                            color: zoneMoins.containsMouse ? PetalePanneaux.danger : p.papier
                            border.width: 1; border.color: PetalePanneaux.danger
                            Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: zoneMoins.containsMouse ? p.papier : PetalePanneaux.danger }
                            MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(resultat.index) }
                        }

                        Titre {
                            objectName: "nc-spotlight-confirmation"
                            visible: resultat.confirme
                            x: 15; y: 44; width: 130; font.pixelSize: 17; maximumLineCount: 7; color: PetalePanneaux.danger
                            text: resultat.confirme ? resultat.modelData.suppr.libelle.replace(/« /g, "«\u00a0").replace(/ ([»?!:])/g, "\u00a0$1") : ""
                        }
                        Bouton {
                            visible: resultat.confirme
                            x: 12; y: 209; width: 134; color: PetalePanneaux.danger; encre: p.papier
                            text: Reglages.t("Entrée : oui", "Enter: yes"); onClic: p.lanceur.valider(resultat.index, false)
                        }
                        Bouton {
                            visible: resultat.confirme
                            x: 12; y: 248; width: 134; color: p.papier; encre: p.encre; border.width: 1; border.color: PetalePanneaux.filet
                            text: Reglages.t("Échap : non", "Esc: no"); onClic: p.lanceur.echap()
                        }
                    }
                }
            }

            Bande {
                visible: p.rien
                width: 310; hauteur: 252; x: 345; choix: 1
                entree: rangee.entree(500)
                brumes: [[0, 72, 50], [40, 158, 62]]
                Titre {
                    id: absent
                    x: 28; y: 52; width: 254; font.pixelSize: 25; maximumLineCount: 3
                    text: Reglages.t("Rien au nom de «\u00a0", "Nothing named “") + p.lanceur.q + Reglages.t("\u00a0»", "”")
                }
                Corps {
                    x: 28; y: absent.y + absent.height + 8; width: 254; wrapMode: Text.Wrap
                    text: Reglages.t("Essaie un autre mot, ou passe à ", "Try another word, or go to ")
                          + p.nomEspace(p.lanceur.espaces[(p.lanceur.espaces.indexOf(p.lanceur.espace) + 1) % p.lanceur.espaces.length])
                          + Reglages.t(" avec Tab.", " with Tab.")
                }
            }
        }

        // ── Tringle, pendue à la pilule par deux cordons ; à chaque bout, une étiquette compte les bandes qui n'y tiennent pas ──
        Item {
            y: 40; width: 1000; height: 33
            visible: p.tringle > 0
            opacity: p.tringle
            transform: Scale { origin.x: 500; xScale: .3 + .7 * p.tringle }
            Repeater {
                model: [300, 700]
                Rectangle { required property int modelData; x: modelData - .75; width: 1.5; height: 27; color: p.encre }
            }
            Rectangle {
                x: 44; y: 25; width: 912; height: 8; radius: 4; color: Qt.tint(p.papier, Qt.alpha(p.encre, .72))
                Rectangle { y: 1; x: 1; width: 910; height: 2.5; radius: 1.2; color: Qt.tint(p.papier, Qt.alpha(p.encre, .38)) }
            }
            Repeater {
                model: [p.premier, p.nombre - p.visibles - p.premier]
                Rectangle {
                    id: etiquette
                    required property int modelData
                    required property int index
                    visible: modelData > 0
                    x: index === 0 ? 38 - width : 962; y: 19; width: 32; height: 20; radius: 3
                    color: p.papier; border.width: 1; border.color: PetalePanneaux.filet
                    Rectangle { x: etiquette.index === 0 ? 32 : -7; y: 9.5; width: 7; height: 1.5; color: p.encre }
                    Corps { anchors.centerIn: parent; lineHeightMode: Text.ProportionalHeight; lineHeight: 1; font.pixelSize: 15; font.weight: Font.DemiBold
                            text: "+" + etiquette.modelData }
                    MouseArea { anchors.fill: parent; onClicked: p.choisir(etiquette.index === 0 ? p.premier - 1 : p.premier + p.visibles) }
                }
            }
        }

        // ── Pilule de saisie ──
        Item {
            id: pilule
            width: p.lanceur.largeurPilule / p.echelle * (1 - p.largeur) + 520 * p.largeur
            height: p.lanceur.hauteurPilule / p.echelle * (1 - p.largeur) + 46 * p.largeur
            x: (1000 - width) / 2
            OmbreSakura { anchors.fill: parent; anchors.topMargin: 6; anchors.bottomMargin: -6; flou: 20; force: .16; rayon: fond.radius; opacity: p.largeur }
            Rectangle { id: fond; anchors.fill: parent; radius: height / 2; color: p.papier; border.width: 1; border.color: PetalePanneaux.filet }
            Ico { x: 12 + 6 * p.largeur; width: 22; height: parent.height; nom: "local_florist"; taille: 16 + 6 * p.largeur; graisse: 400; color: p.accent }
            Item {
                anchors.fill: parent
                opacity: Math.max(0, 2 * p.largeur - 1)
                Item { id: saisie; x: 51; width: Math.max(0, onglets.x - x - 15); height: parent.height
                       Keys.onLeftPressed: e => p.glisser(e, -1)
                       Keys.onRightPressed: e => p.glisser(e, 1) }
                Row {
                    id: onglets
                    objectName: "nc-lanceur-onglets"
                    anchors.right: parent.right; anchors.rightMargin: 21; spacing: 15; height: parent.height
                    Repeater {
                        model: p.lanceur.espaces
                        Corps {
                            id: onglet
                            required property string modelData
                            readonly property bool actif: modelData === p.lanceur.espace
                            objectName: "nc-lanceur-onglet-" + modelData
                            height: parent.height; verticalAlignment: Text.AlignVCenter; elide: Text.ElideNone
                            lineHeightMode: Text.ProportionalHeight; lineHeight: 1
                            text: p.nomEspace(modelData); color: actif ? p.encre : p.sec; font.weight: actif ? Font.DemiBold : Font.Normal
                            Rectangle { visible: onglet.actif; y: 33; width: parent.width; height: 2; color: p.accent }
                            MouseArea { anchors.fill: parent; anchors.leftMargin: -7; anchors.rightMargin: -7; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                        }
                    }
                }
            }
        }
    }
}
