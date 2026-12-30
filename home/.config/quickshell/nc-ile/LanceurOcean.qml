// Lanceur du thème Océan, « La carte marine » : la carte s'étale en rond depuis la pilule, chaque résultat est une île avec ses
// lignes de fond, une route en pointillé va jusqu'à l'île choisie. Plus de résultats que de places : la carte glisse de côté.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg
import "DessinOcean.js" as Mer

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml : une carte de 656 × 306 et son ombre, moins sur un petit écran ──
    readonly property int largeurVoulue: Math.ceil(680 * echelle)
    readonly property int hauteurVoulue: Math.ceil(328 * echelle)
    readonly property real echelle: Math.min(1, (lanceur.place.width - 12) / 680, lanceur.place.height / 328)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: police, weight: Font.Medium, pixelSize: 21 })
    readonly property color encreInvite: sec
    readonly property Component curseur: Item {
        width: 1.5; visible: p.lanceur.actif && p.lanceur.q !== ""
        Rectangle { y: 4; width: 1.5; height: parent.height - 8; color: p.accent }
    }

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property color ambre: PetalePanneaux.ambre
    readonly property color danger: PetalePanneaux.danger
    readonly property string police: Qt.fontFamilies().includes("NC Jost") ? "NC Jost" : PetalePanneaux.titre
    readonly property string terre: Svg.mel(sec, .74, PetalePanneaux.rose)
    readonly property real finesse: (QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio) * echelle
    // Au repos, tout tombe juste sur les pixels de l'écran : un trait d'un pixel reste net à l'échelle 1,25 ou 1,6
    property real decalage: 0
    function cale(v) { return Math.round(v * finesse) / finesse }

    // ── Résultats : cinq îles à la fois (six quand il y en a six), sur deux rangs ; ensuite la carte glisse de deux en deux ──
    readonly property int nombre: lanceur.resultats.length
    readonly property bool lecture: lanceur.reponse !== ""       // la réponse de l'aide prend la moitié gauche
    readonly property int rangs: lecture ? 2 : nombre === 6 ? 6 : 5
    readonly property int pas: rangs === 6 ? 104 : 118
    readonly property int centre: lecture ? 480 : 328
    property int premier: 0                  // toujours pair : une île garde son rang quand la carte glisse
    function cadrer() {
        const fin = Math.max(0, Math.ceil((nombre - rangs) / 2) * 2), s = lanceur.sel
        let v = Math.min(premier, fin)
        while (s < v) v -= 2
        while (s >= v + rangs) v += 2
        premier = Math.max(0, v)
    }
    onNombreChanged: { if (nombre > capacite) capacite = nombre; cadrer() }
    onRangsChanged: cadrer()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } }
    property int capacite: 6                 // îles prêtes ; elles restent d'une frappe à l'autre, seul leur nom change
    function lieu(i) {                       // centre d'une île, dans la fenêtre de la carte
        return Qt.point(cale(centre + (i - premier - (Math.min(nombre, rangs) - 1) / 2) * pas), cale(i % 2 ? 180 : 127))
    }
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }
    readonly property var choisi: lanceur.resultats[lanceur.sel] ?? null
    readonly property bool confirme: lanceur.confirmer >= 0 && lanceur.confirmer === lanceur.sel && !!choisi?.suppr
    // Ce que font les touches, d'après l'aide du résultat (« ↵ l'ouvrir · Suppr la supprimer ») : [touche, action]
    readonly property var consigne: {
        const entree = Reglages.t("Entrée", "Enter")
        if (!choisi) return []
        if (confirme) return [[entree, Reglages.t("supprime", "deletes")], [Reglages.t("Échap", "Esc"), Reglages.t("annule", "cancels")]]
        if (!choisi.aide || choisi.aide === "↵") return [[entree, (lanceur.espace === "actions" ? Reglages.t("valide ", "runs ") : Reglages.t("ouvre ", "opens ")) + choisi.titre]]
        return choisi.aide.split(" · ").slice(0, 3).map(x => {
            const m = /^(Ctrl ↵|↵|Suppr|Del|Alt P) (.*)$/.exec(x.trim())
            return m ? [m[1].replace("↵", entree), m[2]] : ["", x]
        })
    }

    // ── Mer vide, terres en vue, ou rien ──
    property bool rien: false                // « Aucune terre en vue » : seulement si ça dure (une recherche de fichiers prend un instant)
    readonly property bool plein: nombre > 0 || lecture
    onPleinChanged: if (plein) rien = false
    Component.onCompleted: {
        const y = p.mapToItem(null, 0, 0).y * finesse / echelle
        decalage = (Math.round(y) - y) * echelle / finesse
        if (nombre > capacite) capacite = nombre
        cadrer(); tracer()
    }
    Connections { target: p.lanceur; function onQChanged() { if (p.lanceur.q === "") p.rien = false } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: p.rien = true }

    // ── Mouvement : la carte s'étale en rond (0 à 230 ms), les îles sortent de l'eau au passage, puis les noms ; à rebours à la fermeture ──
    component Glisse: NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    function phase(v, debut, fin) { const x = Math.max(0, Math.min(1, (v - debut) / (fin - debut))); return x * x * (3 - 2 * x) }
    readonly property real rayon: 17 + 415 * phase(lanceur.avancement, 0, .58)       // 432 : le cercle touche les coins du bas
    readonly property bool etalee: rayon >= 431.9
    readonly property real tete: phase(lanceur.avancement, .34, .5)
    readonly property real noms: phase(lanceur.avancement, .45, .8)
    property real emerge: nombre > 0 ? 1 : 0       // les îles sortent aussi de l'eau à la première lettre
    Behavior on emerge { enabled: p.lanceur.anime; NumberAnimation { duration: 260 } }
    property real calme: plein ? 0 : 1
    Behavior on calme { enabled: p.lanceur.anime; NumberAnimation { duration: 180 } }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 12
        color: p.sec; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    // Une planche de l × h gravée une seule fois, à la finesse de l'écran ; elle ne fait que bouger. loupe : la taille où elle sera montrée
    component Planche: Image {
        property real l: 0
        property real h: 0
        property real loupe: 1
        asynchronous: true                   // gravée à côté : l'ouverture n'attend pas
        width: 2 * Math.ceil(l * p.finesse / 2) / p.finesse; height: 2 * Math.ceil(h * p.finesse / 2) / p.finesse
        sourceSize: Qt.size(Math.round(width * p.finesse * loupe), Math.round(height * p.finesse * loupe))
    }
    component Bouton: Rectangle {
        id: bouton
        property string texte
        property color ton: p.sec
        signal clic()
        width: motBouton.implicitWidth + 20; height: 22; radius: 11
        color: zoneBouton.containsMouse ? ton : p.papier; border.width: 1; border.color: ton
        Mot { id: motBouton; anchors.centerIn: parent; text: bouton.texte; font.weight: Font.DemiBold; color: zoneBouton.containsMouse ? p.papier : bouton.ton }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }

    Item {
        y: p.decalage; width: 680; height: 328
        scale: p.echelle; transformOrigin: Item.TopLeft

        Planche {                            // l'ombre, quand la carte est presque étalée
            l: 680; h: 328; opacity: p.phase(p.lanceur.avancement, .45, .7)
            source: Svg.image(width, height, Svg.ombre(14, 9, 652, 304, 17, 9, 1))
        }

        Item {
            id: carte
            x: p.cale(12); width: p.cale(656); height: p.cale(306)

            // ── Le papier : un rond qui grandit depuis la pilule, coupé au bord de la carte ──
            Rectangle {
                visible: p.rayon < width / 2
                x: 328 - width / 2; width: p.lanceur.largeurPilule / p.echelle; height: p.lanceur.hauteurPilule / p.echelle; radius: height / 2
                color: p.papier; border.width: 1; border.color: PetalePanneaux.filet
            }
            Repeater {
                model: [Qt.rect(0, 17, 656, 272), Qt.rect(17, 0, 622, 17), Qt.rect(17, 289, 622, 17)]
                Item {
                    id: bande
                    required property rect modelData
                    visible: !p.etalee
                    x: modelData.x; y: modelData.y; width: modelData.width; height: modelData.height
                    clip: true
                    Rectangle {
                        x: 328 - 432 - bande.x; y: 16 - 432 - bande.y; width: 864; height: 864; radius: 432
                        color: p.papier; scale: p.rayon / 432
                    }
                }
            }
            Repeater {                       // les coins, quand le cercle les atteint
                model: 4
                Rectangle { required property int index; visible: !p.etalee && p.rayon > (index > 1 ? 414 : 330); x: index % 2 * 622; y: index > 1 ? carte.height - 34 : 0; width: 34; height: 34; radius: 17; color: p.papier }
            }
            Rectangle { visible: p.etalee; anchors.fill: parent; radius: 17; color: p.papier; border.width: 1; border.color: PetalePanneaux.filet }
            MouseArea { anchors.fill: parent }     // un clic sur la carte ne ferme pas le lanceur

            // ── La mer ──
            Item {
                id: mer
                anchors.fill: parent; anchors.margins: 11
                clip: true

                Item {
                    x: -11; y: -11; width: 656; height: 306

                    Planche {
                        x: p.cale(578); y: p.cale(208); l: 56; h: 56
                        opacity: p.noms * (p.nombre === 6 || p.lecture ? 0 : 1)
                        source: Svg.image(width, height, Mer.rose(27, Svg.mel(p.sec, .55, p.papier), String(p.papier)), `-28 -28 ${width} ${height}`)
                    }

                    // Mer vide : les lignes de fond et le bateau au mouillage
                    Planche {
                        l: 656; h: 306
                        opacity: p.calme * p.tete; visible: opacity > 0
                        source: Svg.image(width, height, [[225, 30, .35], [171, 60, .6], [116, 90, .9]].map(([r, part, o], i) =>
                            `<path transform="translate(328 141) scale(1.25 .5)" d="${Mer.cote(4.4 + i * .02, r, 0)}" fill="${Svg.mel(PetalePanneaux.fondDoux, part / 100, p.papier)}" stroke="${PetalePanneaux.filet}" opacity="${o}"/>`).join(""))
                    }

                    // Les lignes de fond, une nappe par profondeur : le bord de toutes les îles, puis leur eau, pour qu'elles se rejoignent
                    Item { id: nappes; Item {} Item {} Item {} Item {} Item {} Item {} }
                    Repeater {
                        id: iles
                        model: p.capacite
                        Item {
                            id: ile
                            required property int index
                            readonly property bool presente: index < p.nombre
                            readonly property bool voulue: presente && index === p.lanceur.sel
                            readonly property bool alerte: voulue && p.confirme
                            property var donnee: p.lanceur.resultats[index] ?? null
                            property var vue: ({})
                            onDonneeChanged: if (donnee) vue = donnee        // gardée le temps de replonger
                            readonly property real graine: [5.3, 2.1, 8.6, 3.7, 6.4][index % 5]
                            readonly property point lieu: p.lieu(index)
                            property real gx: lieu.x
                            property real choix: voulue ? 1 : 0
                            property real hors: presente ? 1 : 0
                            property real nommee: index >= p.premier && index < p.premier + p.rangs ? 1 : 0     // une île qui dépasse au bord n'a pas de nom
                            Behavior on gx { enabled: p.lanceur.anime && p.emerge > 0; Glisse {} }
                            Behavior on choix { enabled: p.lanceur.anime; Glisse {} }
                            Behavior on nommee { enabled: p.lanceur.anime; NumberAnimation { duration: 160 } }
                            Behavior on hors { enabled: p.lanceur.anime; NumberAnimation { duration: 160 } }
                            // Le cercle de papier vient de passer : elle sort de l'eau
                            readonly property real distance: Math.min(290, Math.hypot(lieu.x - 328, lieu.y - 16))
                            readonly property real passage: Math.max(0, Math.min(1, (p.rayon - distance - 30) / 110))
                            readonly property real levee: Math.max(0, Math.min(1, p.emerge * 1.6 - .6 * Math.min(5, index - p.premier) / 5))
                            readonly property real pose: 1 - Math.pow(1 - Math.min(passage, levee, hors), 3)
                            x: gx; y: lieu.y
                            visible: pose > 0 && gx > -90 && gx < 746

                            Repeater {
                                model: 6
                                Item {
                                    id: fond
                                    required property int index
                                    Planche {
                                    readonly property int index: fond.index
                                    readonly property real k: [50.5, 32.8, 17.8][index >> 1]
                                    parent: nappes.children[index]
                                    x: ile.gx - width / 2; y: ile.y - height / 2
                                    l: (33 + k) * 2.2; h: (33 + k) * 1.76
                                    visible: ile.visible; opacity: Math.min(1, ile.pose * 2)
                                    scale: (.35 + .65 * ile.pose) * (1 + 7.5 * ile.choix / (24.6 + k))
                                    source: Svg.image(width, height, `<path d="${Mer.cote(ile.graine, 24.6, k)}" ` + (index % 2
                                        ? `fill="${[Svg.mel(PetalePanneaux.fondDoux, .42, p.papier), Svg.mel(PetalePanneaux.fondDoux, .95, p.papier), Svg.mel(PetalePanneaux.rose, .75, PetalePanneaux.fondDoux)][index >> 1]}"/>`
                                        : `fill="none" stroke-width="1.8" stroke="${Svg.mel(PetalePanneaux.filet, index ? .85 : .55, p.papier)}"/>`), `${-width / 2} ${-height / 2} ${width} ${height}`)
                                    }
                                }
                            }
                            Item {           // la terre : grise, ou dorée quand elle est choisie
                                scale: (.35 + .65 * ile.pose) * (1 + .3 * ile.choix)
                                opacity: Math.min(1, ile.pose * 2)
                                Repeater {
                                    model: [p.terre, String(ile.alerte ? p.danger : p.ambre)]
                                    Planche {
                                        required property var modelData
                                        required property int index
                                        x: -width / 2; y: -height / 2; l: 88; h: 72; loupe: index ? 1.3 : 1; asynchronous: !index
                                        opacity: index ? ile.choix : 1; visible: opacity > 0
                                        source: Svg.image(width, height, `<path d="${Mer.cote(ile.graine, 24.6, 6.1)}" fill="${Svg.mel(PetalePanneaux.sarcelle, .3, PetalePanneaux.rose)}"/><path d="${Mer.cote(ile.graine, 24.6, 0)}" fill="${modelData}"/>`
                                            + `<path d="${Mer.cote(ile.graine, 19.2, 0)}" fill="none" stroke="${p.papier}" stroke-opacity=".28" stroke-width=".9"/>`, `${-width / 2} ${-height / 2} ${width} ${height}`)
                                    }
                                }
                                Image {
                                    id: icone
                                    x: -10; y: -10; width: 20; height: 20
                                    source: (ile.vue.icone || "").toLowerCase().endsWith(".jxl") ? "" : (ile.vue.icone || "")
                                    sourceSize: Qt.size(52, 52); visible: status === Image.Ready
                                }
                                Ico { x: -12; y: -12; width: 24; height: 24; visible: !icone.visible && !ile.vue.emoji; nom: ile.vue.glyphe || "search"; taille: 19; color: p.papier }
                                Text { objectName: "nc-spotlight-emoji"; textFormat: Text.PlainText; x: -12; y: -12; width: 24; height: 24; visible: !!ile.vue.emoji; text: ile.vue.emoji || ""
                                       font.pixelSize: 17; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                            }

                            Item {           // son nom, dessous ; ramené dans la carte au bord
                                id: nom
                                readonly property int large: p.rangs === 6 ? 132 : 152
                                x: Math.max(16, Math.min(640 - large, ile.lieu.x - large / 2)) - ile.lieu.x
                                y: 31 + 5 * ile.choix
                                width: large
                                opacity: p.noms * ile.pose * ile.nommee
                                Mot {
                                    width: parent.width; height: 18; horizontalAlignment: Text.AlignHCenter
                                    text: ile.vue.titre || ""; color: ile.alerte ? p.danger : p.encre
                                    font.family: p.police; font.pixelSize: ile.voulue ? 16 : 15; font.italic: !ile.voulue; font.weight: ile.voulue ? Font.DemiBold : Font.Medium
                                    style: Text.Outline; styleColor: Qt.alpha(p.papier, .8)
                                }
                                Mot {
                                    y: 17; width: parent.width; height: 16; horizontalAlignment: Text.AlignHCenter
                                    text: ile.vue.sous || ""; color: ile.voulue ? p.encre : p.sec
                                    style: Text.Outline; styleColor: Qt.alpha(p.papier, .8)
                                }
                            }
                            LanceurZone { id: zone; visible: ile.presente; x: -p.pas / 2; y: -44; width: p.pas; height: 110; lanceur: p.lanceur; rang: ile.index }
                            Rectangle {      // la suppression à la souris, sur les résultats qui en ont une
                                objectName: "nc-spotlight-moins"
                                visible: ile.presente && !!ile.vue.suppr && !ile.alerte && (ile.voulue || zone.containsMouse || zoneMoins.containsMouse)
                                x: 24; y: -40; width: 22; height: 22; radius: 11
                                color: zoneMoins.containsMouse ? p.danger : p.papier; border.width: 1; border.color: zoneMoins.containsMouse ? p.danger : p.sec
                                Ico { anchors.centerIn: parent; nom: "delete"; taille: 14; color: zoneMoins.containsMouse ? p.papier : p.sec }
                                MouseArea { id: zoneMoins; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(ile.index) }
                            }
                        }
                    }

                    // La route, de la pilule à l'île choisie : l'ancienne s'efface, la nouvelle paraît
                    Item { opacity: p.tete; Repeater {
                        id: routes
                        model: 2
                        Planche {
                            required property int index
                            l: 656; h: 200; asynchronous: false
                            opacity: index === p.route ? 1 : 0; visible: opacity > 0
                            Behavior on opacity { enabled: p.lanceur.anime; NumberAnimation { duration: 180 } }
                        }
                    } }
                    Ico { x: 303; y: 124; width: 50; height: 50; nom: "sailing"; taille: 37; color: p.encre; opacity: p.calme * p.tete; visible: opacity > 0 }
                    Column {
                        visible: p.rien
                        x: 98; y: 180; width: 460; spacing: 2
                        Mot { width: 460; horizontalAlignment: Text.AlignHCenter; text: Reglages.t("Aucune terre en vue", "No Land in Sight"); font.family: p.police; font.weight: Font.Medium; font.pixelSize: 21; color: p.encre }
                        Mot { width: 460; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 13
                              text: Reglages.t("Rien ne s’appelle «\u00a0", "Nothing is called “") + p.lanceur.q + Reglages.t("\u00a0».", "”.") }
                        Mot { width: 460; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 13
                              text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans les ", "Try another word, or press Tab to search ") + p.nomEspace(p.suivant).toLowerCase() + "." }
                    }
                }
            }
            MouseArea {                      // la molette va d'une île à l'autre
                property real cumul: 0
                anchors.fill: parent; acceptedButtons: Qt.NoButton
                onWheel: e => {
                    cumul += e.angleDelta.y
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
                }
            }

            // ── Le bord gradué, découvert par le même cercle ──
            Repeater {
                id: bords
                readonly property real demi: p.rayon > 330 ? 328 : Math.min(311, p.rayon)
                readonly property real cote: p.rayon > 328 ? 16 + Math.sqrt(p.rayon * p.rayon - 328 * 328) : 0
                readonly property real bas: p.rayon > 414 ? 328 : p.rayon > 290 ? Math.sqrt(p.rayon * p.rayon - 290 * 290) : 0
                model: 5
                Item {
                    id: bord
                    required property int index
                    visible: p.etalee === (index === 4)
                    readonly property rect r: index === 4 ? Qt.rect(0, 0, 656, 306) : index === 0 ? Qt.rect(328 - bords.demi, 0, 2 * bords.demi, 17) : index === 3 ? Qt.rect(328 - bords.bas, 289, 2 * bords.bas, 17)
                        : Qt.rect(index === 1 ? 0 : 639, 17, 17, Math.max(0, Math.min(289, bords.cote) - 17))
                    x: r.x; y: r.y; width: r.width; height: r.height
                    clip: true; opacity: Math.min(1, (p.rayon - 17) / 120)
                    Planche { x: -bord.x; y: -bord.y; l: 656; h: 306; asynchronous: false
                              source: Svg.image(width, height, Mer.bordure(carte.width, carte.height, 8.2, 9, Svg.mel(p.sec, .75, p.papier), String(p.papier))) }
                }
            }
            Rectangle { x: 323.5; y: 16; width: 9; height: 9; radius: 4.5; color: p.papier; border.width: 1.6; border.color: p.ambre }       // le port : là où était la pilule

            // ── La saisie et les espaces ──
            Item {
                anchors.fill: parent
                opacity: p.tete
                Ico { x: 25; y: 22; width: 22; height: 24; nom: "explore"; taille: 20; color: PetalePanneaux.sarcelle }
                Rectangle { x: 52; y: 24; width: 1.5; height: 20; color: p.accent; visible: p.lanceur.actif && p.lanceur.q === "" }      // devant l'invite, pas dessus
                Item { id: saisie; x: 55; y: 19; width: 250; height: 30 }
                Row {
                    objectName: "nc-lanceur-onglets"
                    anchors.right: parent.right; anchors.rightMargin: 27; y: 24; spacing: 18
                    Repeater {
                        model: p.lanceur.espaces
                        Mot {
                            id: onglet
                            required property string modelData
                            readonly property bool actif: modelData === p.lanceur.espace
                            objectName: "nc-lanceur-onglet-" + modelData
                            height: 18; text: p.nomEspace(modelData); font.pixelSize: 13; font.weight: actif ? Font.DemiBold : Font.Medium
                            color: actif || zoneOnglet.containsMouse ? p.encre : p.sec
                            Rectangle { visible: onglet.actif; y: 19; width: parent.width; height: 1.5; color: p.accent }
                            MouseArea { id: zoneOnglet; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                        }
                    }
                }
            }

            // ── La réponse de l'aide : le cartouche de la carte ──
            Rectangle {
                visible: p.lecture
                x: 24; y: 58; width: 288; height: 198; radius: 6
                color: PetalePanneaux.fondDoux; border.width: 1; border.color: PetalePanneaux.filet
                opacity: p.tete
                Mot { objectName: "nc-spotlight-reponse"; x: 14; y: 8; width: 262; height: 20; text: p.lanceur.titreReponse; font.family: p.police; font.weight: Font.DemiBold; font.pixelSize: 15; color: p.encre }
                Flickable {
                    x: 14; y: 32; width: 264; height: 156
                    contentHeight: texteReponse.implicitHeight; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; font.pixelSize: 13; color: p.encre; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.12 }
                }
            }

            // ── Le bas de la carte : ce que font les touches, le nombre de résultats ──
            Item {
                x: 26; y: 267; width: 604; height: 22
                opacity: p.noms; visible: p.nombre > 0
                Row {
                    spacing: 10
                    Mot { objectName: "nc-spotlight-confirmation"; visible: p.confirme; height: 22; width: Math.min(implicitWidth, 330); text: p.confirme ? p.choisi.suppr.libelle : ""; color: p.danger; font.weight: Font.DemiBold }
                    Bouton { visible: p.confirme; texte: Reglages.t("Supprimer", "Delete"); ton: p.danger; onClic: p.lanceur.valider(p.lanceur.confirmer, false) }
                    Bouton { visible: p.confirme; texte: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                    Repeater {
                        model: p.confirme ? [] : p.consigne
                        Row {
                            required property var modelData
                            spacing: 4
                            Mot { height: 22; visible: text !== ""; text: modelData[0]; font.weight: Font.DemiBold; color: p.encre }
                            Mot { height: 22; width: Math.min(implicitWidth, 300); text: modelData[1] }
                        }
                    }
                }
                Mot { objectName: "nc-lanceur-compteur"; anchors.right: parent.right; height: 22
                      text: p.nombre + (p.nombre > 1 ? Reglages.t(" résultats", " results") : Reglages.t(" résultat", " result")) }
            }
        }
    }

    // ── La route ──
    property int route: 0
    readonly property point but: nombre > 0 ? lieu(Math.min(lanceur.sel, nombre - 1)) : Qt.point(0, 0)
    onButChanged: tracer()
    function tracer() {
        const u = Math.sign(but.x - 328) || 1, ecart = but.x - 328
        const x = but.x - u * Math.min(37, Math.abs(ecart) * .5), y = but.y - (Math.abs(ecart) < 41 ? 34 : 23)
        const d = nombre === 0 ? "M328 25V42C328 66 298 66 298 87S329 104 329 126"
            : but.y > 150 ? `M328 25C${328 + ecart * .35} 57 ${x} ${y - 75} ${x} ${y}`
            : `M328 25C328 ${25 + (y - 25) * .62} ${x - ecart * .2} ${y - 31} ${x} ${y}`
        const planche = routes.itemAt(1 - route)
        if (!planche) return                 // tout n'est pas encore créé : onCompleted la trace
        const source = Svg.image(planche.width, planche.height, `<path d="${d}" fill="none" stroke="${ambre}" stroke-width="1.8" stroke-dasharray="5 5" stroke-linecap="round"/>`)
        if (String(routes.itemAt(route)?.source) === source) return
        route = 1 - route
        planche.source = source
    }
}
