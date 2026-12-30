// Lanceur du thème Brut, « la tour » : la pilule devient une poutre noire où ce que tu tapes s'écrit en très gros ; un noyau de
// béton en descend, et chaque résultat est une dalle qui en sort, à gauche puis à droite. Le résultat choisi avance, à l'accent.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(680 * echelle)
    readonly property int hauteurVoulue: Math.ceil((Math.max(poutreBas + 16, basVoulu + 28)) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: police, weight: Font.Black, pixelSize: 40 })
    readonly property color encreInvite: discret
    readonly property Component curseur: Item {
        width: 9; visible: p.lanceur.actif && p.champ?.text !== ""
        Rectangle { x: 3; y: 5; width: 9; height: parent.height - 10; color: p.trait }
    }

    readonly property string police: Qt.fontFamilies().includes("NC Brut") ? "NC Brut" : PetalePanneaux.titre
    readonly property color clair: noyau.clair
    readonly property color fonce: noyau.fonce
    readonly property color trait: noyau.droit ? PetalePanneaux.accent : clair      // le curseur : l'accent d'une palette claire est trop foncé sur la poutre
    readonly property color discret: noyau.beton(.68)

    // ── Cotes, pour 680 de large ; tout rétrécit ensemble sur un petit écran ──
    readonly property real echelle: Math.min(1, (lanceur.place.width - 12) / 680, lanceur.place.height / 400)
    readonly property real barre: lanceur.hauteurPilule / echelle + 9      // le noyau sort de sous la barre
    readonly property int nx: 304                // le noyau
    readonly property int nl: 72
    readonly property int ld: 290                // une dalle, choisie ; les autres rentrent de 36 dans le noyau
    readonly property int retrait: 36
    readonly property int hd: 60
    readonly property int pas: 40                // d'un résultat au suivant, de l'autre côté du noyau
    readonly property real poutreHaut: barre + 17
    readonly property real poutreBas: poutreHaut + 50
    readonly property real hautListe: poutreBas + 20 + (lanceur.reponse !== "" ? hauteurReponse + 20 : 0)

    // ── Résultats ──
    readonly property int nombre: lanceur.resultats.length
    readonly property int hauteurReponse: lanceur.reponse === "" ? 0 : Math.min(texteReponse.implicitHeight + 44, 190)
    readonly property int rangs: Math.min(nombre, Math.max(5, lanceur.nbResultats), Math.floor((lanceur.place.height / echelle - hautListe - hd - 41) / pas) + 1)
    property int premier: 0                      // premier résultat montré, quand tous ne tiennent pas
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - rangs, Math.max(lanceur.sel - rangs + 1, Math.min(premier, lanceur.sel))))
    }
    onRangsChanged: cadrer()
    onNombreChanged: cadrer()
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }
    // Ce que font les touches (« ↵ nouvelle · Ctrl ↵ y aller »), seulement quand Entrée ne fait pas qu'ouvrir
    function consigne(c) {
        const aide = (c.aide || "↵").split(" · ").map(x => x.trim()).filter(x => !x.startsWith("Alt P"))
        return aide.join("") === "↵" ? "" : aide.join(" · ")
    }

    // ── Le pied du noyau suit ce qu'il y a à montrer ; il remonte derrière la poutre quand la saisie est vide ──
    readonly property bool plein: nombre > 0 || lanceur.reponse !== ""
    readonly property real basPlein: nombre > 0 ? hautListe + (rangs - 1) * pas + hd + 13 : hautListe - 6
    property bool rien: false                    // « Rien pour… » : seulement si ça dure (une recherche de fichiers prend un instant)
    property real basVoulu: poutreBas - 16
    property real bas: basVoulu
    Behavior on bas { enabled: p.anime; Sec { duration: 200 } }
    onPleinChanged: suivre()
    onBasPleinChanged: suivre()
    Component.onCompleted: { cadrer(); suivre() }
    function suivre() {
        if (plein) { rien = false; basVoulu = basPlein }
        else if (lanceur.q === "") { rien = false; basVoulu = poutreBas - 16 }
    }
    Connections {
        target: p.lanceur
        function onSelChanged() { p.cadrer() }
        function onQChanged() { p.suivre() }
    }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.basVoulu = p.poutreBas + 20 + p.hd + 50 } }

    // ── L'arrivée : 350 ms ; la poutre s'allonge, le noyau descend, les dalles sortent l'une après l'autre ──
    readonly property bool anime: lanceur.anime && lanceur.avancement === 1
    readonly property real t: Math.min(1, lanceur.avancement / .87)
    function bout(x, a, b) { return Math.max(0, Math.min(1, (x - a) / (b - a))) }
    function freine(x) { return 1 - Math.pow(1 - x, 3) }
    readonly property real longe: freine(bout(t, 0, .34))
    readonly property real descend: freine(bout(t, .12, .60))
    readonly property real ecrit: bout(t, .28, .55)
    function sort(rang) { const d = .28 + .07 * Math.max(0, Math.min(4, rang)); return freine(bout(t, d, d + .44)) }

    component Sec: NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 12
        elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    component Ombre: Rectangle { color: "#57000000" }
    component Joint: Rectangle { height: 1; color: "#2b000000"; Rectangle { y: 1; width: parent.width; height: 1; color: "#38ffffff" } }
    component Trou: Rectangle { width: 5; height: 5; radius: 2.5; color: Qt.alpha(p.fonce, .78) }
    component Bouton: Rectangle {
        id: bouton
        property string texte
        property bool plein: false
        signal clic()
        width: motBouton.implicitWidth + 22; height: 30
        color: zoneBouton.containsMouse ? p.clair : plein ? p.fonce : "transparent"
        border.width: 2; border.color: PetalePanneaux.papier
        Mot { id: motBouton; anchors.centerIn: parent; text: bouton.texte; font.weight: Font.Bold; font.capitalization: Font.AllUppercase
              color: zoneBouton.containsMouse ? p.fonce : bouton.plein ? p.clair : PetalePanneaux.papier }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }

    Item {
        width: 680; height: p.hauteurVoulue / p.echelle
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── Ombres franches sur le mur : bord à bord, jamais l'une sur l'autre ──
        Ombre { x: poutre.x + 12; y: poutre.y + poutre.height; width: poutre.width + 6; height: 16 }
        Ombre { x: p.nx + p.nl; y: p.poutreBas + 16; width: 12; height: Math.max(0, noyau.pied - y) }
        Ombre { x: semelle.x + 12; y: semelle.y + 12; width: semelle.width + 14; height: 16; visible: semelle.visible }

        // ── Le noyau : dessiné en entier, il descend de sous la barre ──
        Item {
            x: p.nx; y: p.barre; width: p.nl; height: Math.max(0, noyau.pied - y); clip: true
            BlocBrut {
                id: noyau
                readonly property real pied: p.barre + (p.bas - p.barre) * p.descend
                y: pied - p.barre - height; width: p.nl; height: 1024
                dessus: false; cote: false; grain: 0
                Repeater { model: 4; Rectangle { required property int index; x: 14.4 * (index + 1); width: 1; height: noyau.height; color: "#29000000"; Rectangle { x: 1; width: 1; height: parent.height; color: "#33ffffff" } } }
                Repeater { model: 24; Trou { required property int index; x: index % 2 ? p.nl - 10 : 5; y: noyau.height - 34 - 62 * Math.floor(index / 2) } }
            }
        }

        MouseArea {                              // la molette, quand la liste déborde
            property real cumul: 0
            y: p.hautListe; width: parent.width; height: Math.max(0, p.basVoulu - y); acceptedButtons: Qt.NoButton
            enabled: p.nombre > p.rangs
            onWheel: e => {
                cumul += e.angleDelta.y
                const crans = Math.trunc(cumul / 120)
                cumul -= crans * 120
                p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
            }
        }

        // ── Les dalles ──
        Repeater {
            model: p.lanceur.resultats
            Item {
                id: rangee
                required property var modelData
                required property int index
                readonly property bool gauche: index % 2 === 0
                readonly property bool choisi: index === p.lanceur.sel
                readonly property bool montre: index >= p.premier && index < p.premier + p.rangs
                readonly property color encre: choisi ? PetalePanneaux.surAccent : p.fonce
                property real avance: choisi ? 1 : 0
                Behavior on avance { enabled: p.anime; Sec {} }
                property real dehors: montre ? 1 : 0
                Behavior on dehors { enabled: p.anime; Sec {} }
                x: gauche ? 0 : p.nx + p.nl; y: p.hautListe + (index - p.premier) * p.pas - 10
                Behavior on y { enabled: p.anime; Sec {} }
                width: gauche ? p.nx : p.ld + 14; height: p.hd + 24
                clip: true                       // rien ne dépasse de l'autre côté du noyau
                visible: dehors > 0

                Item {
                    id: dalle
                    readonly property real rentre: (1 - rangee.avance) * p.retrait + p.ld * (1 - p.sort(rangee.index - p.premier) * rangee.dehors)
                    x: rangee.gauche ? p.nx - p.ld + rentre : -rentre
                    y: 10; width: p.ld; height: p.hd
                    Ombre { x: 12 - (rangee.gauche ? 0 : dalle.x); y: 14; width: p.ld + (rangee.gauche ? 0 : dalle.x); height: p.hd }
                    BlocBrut { id: brut; anchors.fill: parent; grain: rangee.index + 1; cote: !rangee.gauche }
                    BlocBrut { id: dore; anchors.fill: parent; genre: "choix"; cote: !rangee.gauche; opacity: rangee.avance; visible: opacity > 0 }
                    Joint { y: 7; width: parent.width }
                    Joint { y: 37; width: parent.width }

                    LanceurZone { id: zone; anchors.fill: parent; lanceur: p.lanceur; rang: rangee.index }

                    // Une fenêtre percée au bout de la dalle, avec l'épaisseur du béton
                    Rectangle {
                        id: fenetre
                        readonly property var tons: (rangee.choisi ? dore : brut).tons
                        x: rangee.gauche ? 11 : p.ld - 11 - width; y: 12; width: 38; height: 38
                        color: p.fonce; clip: true
                        Rectangle { x: -1; width: 6; height: 38; color: fenetre.tons[3]; antialiasing: true
                                    transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0, 0, 0, -.8, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) } }
                        Rectangle { y: 33; width: 44; height: 5; color: fenetre.tons[0]; antialiasing: true
                                    transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -1, 0, 5, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) } }
                        Image {
                            id: icone
                            x: 8; y: 4; width: 26; height: 26
                            source: (rangee.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (rangee.modelData.icone || "")
                            sourceSize: Qt.size(52, 52); visible: status === Image.Ready
                        }
                        Ico { anchors.centerIn: icone; visible: !icone.visible && !rangee.modelData.emoji; nom: rangee.modelData.glyphe || "search"; taille: 23; color: rangee.choisi ? fenetre.tons[1] : p.clair }
                        Text { objectName: "nc-spotlight-emoji"; anchors.centerIn: icone; visible: !!rangee.modelData.emoji; text: rangee.modelData.emoji || ""; textFormat: Text.PlainText; font.pixelSize: 23 }
                    }
                    Item {
                        x: rangee.gauche ? 60 : p.retrait * (1 - rangee.avance) + 14; width: 180 + (rangee.choisi ? p.retrait : 0); height: p.hd
                        Mot {
                            x: -1; y: 10; width: parent.width + 1; height: 25
                            text: rangee.modelData.titre; color: rangee.encre
                            font.family: p.police; font.weight: Font.Black; font.letterSpacing: -.3; font.capitalization: Font.AllUppercase
                            font.pixelSize: Math.max(14, Math.min(23, Math.floor(23 * 180 / mesure.advanceWidth)))      // choisi ou non, la même taille
                            TextMetrics { id: mesure; text: rangee.modelData.titre.toUpperCase(); font.family: p.police; font.weight: Font.Black; font.pixelSize: 23 }
                        }
                        Mot { y: 38; width: parent.width - (moins.visible ? 24 : 0); height: 17; color: rangee.encre; font.weight: rangee.choisi ? Font.Bold : Font.Normal
                              text: rangee.choisi && p.consigne(rangee.modelData) || rangee.modelData.sous || "" }
                    }
                    Repeater {
                        model: 2
                        Trou { required property int index; x: rangee.gauche ? p.ld - p.retrait - 11 : 226; y: index ? p.hd - 9 : 5; opacity: 1 - rangee.avance; visible: opacity > 0 && !moins.visible && !(!rangee.gauche && index) }
                    }
                    Rectangle {                  // la suppression à la souris, sur les résultats qui en ont une
                        id: moins
                        objectName: "nc-spotlight-moins"
                        visible: !!rangee.modelData.suppr && (rangee.choisi || zone.containsMouse || zoneMoins.containsMouse)
                        x: rangee.gauche ? p.ld - 27 - (rangee.choisi ? 0 : p.retrait) : 210; y: 34; width: 22; height: 22
                        color: zoneMoins.containsMouse ? PetalePanneaux.danger : p.fonce
                        Ico { anchors.centerIn: parent; nom: "delete"; taille: 15; color: zoneMoins.containsMouse ? PetalePanneaux.papier : p.clair }
                        MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(rangee.index) }
                    }
                }
            }
        }

        BlocBrut { id: semelle; genre: "noir"; e: 18; x: p.nx + p.nl / 2 - 75; y: noyau.pied; width: 150; height: 16; visible: y > poutre.y + poutre.height - 16 }

        // ── Supprimer ? Un bloc en travers de la tour, à la place de la dalle choisie ──
        BlocBrut {
            genre: "danger"
            visible: p.lanceur.confirmer >= 0
            x: 14; y: p.hautListe + (p.lanceur.confirmer - p.premier) * p.pas; width: 652; height: p.hd
            MouseArea { anchors.fill: parent }
            Mot {
                objectName: "nc-spotlight-confirmation"
                x: 20; width: choix.x - x - 14; height: parent.height
                text: p.lanceur.resultats[p.lanceur.confirmer]?.suppr?.libelle ?? ""; color: PetalePanneaux.papier
                font.family: p.police; font.weight: Font.Black; font.pixelSize: 16; wrapMode: Text.Wrap; maximumLineCount: 2
            }
            Row {
                id: choix
                anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Bouton { texte: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                Bouton { texte: Reglages.t("Supprimer", "Delete"); plein: true; onClic: p.lanceur.valider(p.lanceur.confirmer, false) }
            }
        }

        // ── Rien trouvé : les fers attendent leur dalle, et un panneau dit quoi faire ──
        Item {
            visible: p.rien
            x: 40; y: p.poutreBas + 20
            Repeater {
                model: 6
                Rectangle {
                    required property int index
                    readonly property bool gauche: index % 2 === 0
                    width: index % 4 < 2 ? 68 : 54; height: 5
                    x: (gauche ? p.nx - width : p.nx + p.nl) - 40; y: p.hd + 15 + 11 * Math.floor(index / 2)
                    color: noyau.beton(.26)
                    Rectangle { y: 1; width: parent.width; height: 1; color: "#59ffffff" }
                }
            }
            Ombre { x: 12; y: p.hd; width: 594; height: 14 }
            BlocBrut {
                width: 600; height: p.hd; grain: 2
                Joint { y: 7; width: parent.width }
                Joint { y: 37; width: parent.width }
                Mot { x: 21; y: 10; width: parent.width - 42; height: 25; color: p.fonce; font.family: p.police; font.weight: Font.Black; font.pixelSize: 21; font.capitalization: Font.AllUppercase
                      text: Reglages.t("Rien pour «\u00a0", "Nothing for “") + p.lanceur.q + Reglages.t("\u00a0»", "”") }
                Mot { x: 22; y: 38; width: parent.width - 44; height: 17; color: p.fonce
                      text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans les ", "Try another word, or press Tab to search ") + p.nomEspace(p.suivant).toLowerCase() + "." }
            }
        }

        // ── La réponse de l'aide : une dalle entière, avant les résultats ──
        BlocBrut {
            objectName: "nc-spotlight-reponse"
            visible: p.lanceur.reponse !== ""
            x: 40; y: p.poutreBas + 20; width: 600; height: p.hauteurReponse; grain: 0
            opacity: p.ecrit
            Mot { x: 22; y: 10; width: parent.width - 44; height: 18; color: p.fonce; font.weight: Font.Bold; font.capitalization: Font.AllUppercase; text: p.lanceur.titreReponse }
            Flickable {
                x: 22; y: 32; width: parent.width - 44; height: parent.height - 42
                contentHeight: texteReponse.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; color: p.fonce; font.pixelSize: 13; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.15 }
            }
        }

        // ── La poutre : la pilule, allongée ; ce que tu tapes, en très gros ──
        Rectangle { x: p.nx; y: poutre.y + poutre.height; width: p.nl; height: Math.max(0, Math.min(12, noyau.pied - y)); color: "#80000000" }
        BlocBrut {
            id: poutre
            readonly property real depart: p.lanceur.largeurPilule / p.echelle
            genre: "noir"; e: 18 * p.longe
            width: depart + (600 - depart) * p.longe; height: p.barre - 9 + (59 - p.barre) * p.longe
            x: 340 - width / 2; y: p.poutreHaut * p.longe
            MouseArea { anchors.fill: parent }
        }
        Item {
            x: 40; y: p.poutreHaut; width: 600; height: 50
            opacity: p.ecrit
            Rectangle { x: 20; y: 8; width: 9; height: 34; color: p.trait; visible: p.lanceur.actif && p.champ?.text === "" }      // devant l'invite, pas dessus
            Item { id: saisie; x: 34; width: onglets.x - x - 14; height: 50 }
            Row {
                id: onglets
                objectName: "nc-lanceur-onglets"
                anchors.right: parent.right; anchors.rightMargin: 14; y: 14; spacing: 2
                Repeater {
                    model: p.lanceur.espaces
                    Rectangle {
                        id: onglet
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        width: Math.ceil(nomOnglet.implicitWidth) + 16; height: 22
                        color: actif ? PetalePanneaux.accent : "transparent"
                        Mot { id: nomOnglet; anchors.centerIn: parent; text: p.nomEspace(onglet.modelData); font.capitalization: Font.AllUppercase; font.weight: onglet.actif ? Font.Bold : Font.Normal
                              color: onglet.actif ? PetalePanneaux.surAccent : zoneOnglet.containsMouse ? p.clair : p.discret }
                        MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                    }
                }
            }
        }
    }

    // L'encre du champ, sur la poutre, qui reste noire même quand la palette est claire
    readonly property Item champ: saisie.children[0] ?? null
    Binding { target: p.champ; property: "color"; value: p.clair }
    Binding { target: p.champ; property: "selectionColor"; value: PetalePanneaux.accent }
    Binding { target: p.champ; property: "selectedTextColor"; value: PetalePanneaux.surAccent }
}
