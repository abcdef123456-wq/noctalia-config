// Lanceur du thème Solarized clair, « Le viseur » : la pilule s'agrandit en page d'éditeur, puis ses quatre coins bleus se
// resserrent sur la ligne choisie et la suivent. Les lettres tapées sont en bleu dans chaque nom.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import Quickshell

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(largeur * echelle)
    readonly property int hauteurVoulue: Math.ceil((tete + voulue + 2) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: PetalePanneaux.mono, weight: Font.Medium, pixelSize: 20 })
    readonly property color encreInvite: sec
    readonly property Component curseur: Item {
        visible: p.lanceur.actif
        readonly property bool dessous: !parent || parent.length === 0 || parent.cursorPosition < parent.length          // un bloc cacherait la lettre
        Rectangle { x: 1; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: parent.dessous ? 10 : 0; width: 10.5; height: parent.dessous ? 2 : 22; color: p.vif }
    }

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color fort: encre.hslLightness < .5 ? Qt.hsla(Math.max(0, encre.hslHue), Math.min(1, 3.2 * encre.hslSaturation), .45 * encre.hslLightness, 1) : encre        // les noms
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property color vif: PetalePanneaux.bleuSoleil
    readonly property color danger: PetalePanneaux.danger

    readonly property int largeur: 500
    readonly property int tete: 58
    readonly property int pas: 40                // une ligne
    readonly property int marge: 52              // où commencent la saisie et les noms
    readonly property real chasse: 9             // une lettre de JetBrains Mono de 15 px
    readonly property real echelle: Math.min(1, (lanceur.place.width - 12) / largeur, lanceur.place.height / 280)
    readonly property real finesse: (QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio) * echelle
    function pose(v) { return Math.round(v * finesse) / finesse }        // les coins au repos : des traits nets

    // ── Résultats : au plus SPOTLIGHT_RESULTATS lignes à la fois, trois sous une réponse d'aide ──
    readonly property int nombre: lanceur.resultats.length
    readonly property bool repond: lanceur.reponse !== ""
    readonly property int rangs: Math.min(nombre, repond ? 3 : Math.max(5, lanceur.nbResultats),
                                          Math.floor((lanceur.place.height / echelle - tete - 11 - decalage) / pas))
    readonly property int hauteurReponse: repond ? Math.min(texteReponse.implicitHeight, nombre > 0 ? 108 : 200) : 0
    readonly property int decalage: repond ? 34 + hauteurReponse : 0
    property int premier: 0
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - rangs, Math.max(lanceur.sel - rangs + 1, Math.min(premier, lanceur.sel))))
    }
    onRangsChanged: cadrer()
    onNombreChanged: { cadrer(); suivre() }
    onRepondChanged: suivre()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } function onQChanged() { p.suivre() } }
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // « Rien pour… » : seulement si ça dure (une recherche de fichiers prend un instant) ; d'ici là, la page garde sa place
    property bool rien: false
    property bool ouvert: false
    function suivre() {
        if (nombre > 0 || repond) { rien = false; ouvert = true }
        else if (lanceur.q === "") { rien = false; ouvert = false }
    }
    Timer { interval: 250; running: p.nombre === 0 && !p.repond && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.ouvert = true } }
    property int voulue: 0                       // hauteur sous la tête
    Binding on voulue {
        when: p.rien || p.nombre > 0 || p.repond || !p.ouvert
        value: !p.ouvert ? 0 : p.rien ? 78 : p.decalage + p.rangs * p.pas + 9
        restoreMode: Binding.RestoreNone
    }

    // ── Les noms (une police à lettres de même largeur) : ce qui est tapé en bleu, les descriptions sur une même colonne ──
    function coupe(t, n) { return t.length > n ? t.slice(0, Math.max(0, n - 1)).replace(/ +$/, "") + "…" : t }
    readonly property string tape: lanceur.sansAccents(lanceur.q).replace(/^[^a-z0-9]+/, "").trim()
    function trois(titre) {                      // avant, ce qui est tapé, après
        const t = lanceur.sansAccents(titre), i = tape !== "" && t.length === titre.length ? t.indexOf(tape) : -1
        return i < 0 ? ["", "", titre] : [titre.slice(0, i), titre.slice(i, i + tape.length), titre.slice(i + tape.length)]
    }
    readonly property int colonne: {
        let n = 0
        for (let i = premier; i < premier + rangs && i < nombre; i++) n = Math.max(n, String(lanceur.resultats[i]?.titre ?? "").length)
        return Math.max(172, Math.min(290, Math.ceil(marge + 16 + n * chasse)))
    }

    // ── Mouvement (340 ms) : la page s'ouvre, le texte paraît, le viseur se resserre ──
    Component.onCompleted: { cadrer(); suivre() }
    function phase(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function adouci(v) { return 1 - (1 - v) * (1 - v) * (1 - v) }
    readonly property real temps: lanceur.avancement * 1.17
    readonly property real page: adouci(phase(temps, 0, .55))
    readonly property real ecrit: phase(temps, .36, .64)
    readonly property bool enPlace: lanceur.anime && lanceur.avancement === 1
    component Glisse: NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
    property real hauteur: voulue
    Behavior on hauteur { enabled: p.enPlace; Glisse {} }
    readonly property real large: lanceur.largeurPilule / echelle * (1 - page) + largeur * page
    readonly property real haut: (lanceur.hauteurPilule / echelle - 2) * (1 - page) + (tete + hauteur) * page

    property real ligne: tete + decalage + Math.max(0, lanceur.sel - premier) * pas        // haut de la ligne choisie
    Behavior on ligne { enabled: p.enPlace && p.vise > 0; Glisse {} }
    property real vise: nombre > 0 ? 1 : 0       // 1 : sur la ligne ; 0 : autour de la page
    Behavior on vise { enabled: p.enPlace; Glisse {} }
    readonly property real serre: vise * adouci(phase(temps, .45, 1))

    component Mono: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.mono; font.pixelSize: 15; font.weight: Font.Medium; font.features: ({ "liga": 0, "calt": 0 })
        color: p.fort
    }
    component Texte14: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 14
        color: p.sec; elide: Text.ElideRight
    }
    component Bouton: Rectangle {
        id: bouton
        property string texte
        property bool plein: false
        signal clic()
        width: libelle.implicitWidth + 20; height: 26; radius: 3
        color: plein ? p.danger : zoneBouton.containsMouse ? PetalePanneaux.rose : p.papier
        border.width: 1; border.color: plein ? p.danger : p.sec
        Texte14 { id: libelle; anchors.centerIn: parent; text: bouton.texte; font.pixelSize: 13; font.weight: bouton.plein ? Font.Bold : Font.Medium; color: bouton.plein ? p.papier : p.fort }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }

    Item {
        width: p.largeur; height: p.tete + p.voulue + 2
        scale: p.echelle; transformOrigin: Item.TopLeft

        // La page, comme la pilule : un trait, une ombre nette de deux points
        Rectangle { x: (p.largeur - p.large) / 2; y: 2; width: p.large; height: p.haut; radius: 3; color: Qt.tint(PetalePanneaux.filet, Qt.alpha(p.encre, .3)) }
        Rectangle { x: (p.largeur - p.large) / 2; width: p.large; height: p.haut; radius: 3; color: p.papier; border.width: 1; border.color: PetalePanneaux.filet }
        MouseArea { width: p.largeur; height: p.tete + p.voulue }        // un clic sur la page ne ferme pas le lanceur
        Rectangle { x: 1; y: p.ligne; width: p.largeur - 2; height: p.pas; color: PetalePanneaux.fondDoux; opacity: Math.min(p.serre, p.phase(p.hauteur, 0, p.pas)) }

        // ── La tête : la saisie et les espaces ──
        Item {
            width: p.largeur; height: p.tete; opacity: p.ecrit
            Ico { x: 18; y: 19; width: 20; height: 20; nom: "search"; taille: 19; color: p.sec }
            Item { id: saisie; x: p.marge; y: 11; width: onglets.x - x - 16; height: 36 }
            Row {
                id: onglets
                objectName: "nc-lanceur-onglets"
                anchors.right: parent.right; anchors.rightMargin: 22
                spacing: 18
                Repeater {
                    model: p.lanceur.espaces
                    Texte14 {
                        id: onglet
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        height: p.tete + 4; verticalAlignment: Text.AlignVCenter
                        text: p.nomEspace(modelData); font.pixelSize: 13; font.weight: actif ? Font.Bold : Font.Normal
                        color: actif || zoneOnglet.containsMouse ? p.fort : p.sec
                        MouseArea { id: zoneOnglet; anchors.fill: parent; anchors.leftMargin: -6; anchors.rightMargin: -6; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                    }
                }
            }
        }

        Item {
            y: p.tete; width: p.largeur; height: p.voulue; opacity: p.ecrit

            // ── Rien trouvé, ou la réponse de l'aide ──
            Item {
                x: p.marge; visible: p.rien; opacity: p.phase(p.hauteur, 40, 78)
                Mono { y: 9; font.weight: Font.DemiBold; text: p.coupe(Reglages.t("Rien pour «\u00a0", "Nothing for “") + p.lanceur.q, 42) + Reglages.t("\u00a0»", "”") }
                Texte14 { y: 33; text: Reglages.t("Tab cherche dans : ", "Tab searches: ") + p.nomEspace(p.suivant).toLowerCase() }
            }
            Item {
                visible: p.repond; x: p.marge; width: p.largeur - p.marge - 22; height: p.decalage
                Texte14 { objectName: "nc-spotlight-reponse"; width: parent.width; text: p.lanceur.titreReponse; font.weight: Font.Bold; color: p.accent }
                Flickable {
                    id: defilement
                    y: 24; width: parent.width; height: p.hauteurReponse
                    contentHeight: texteReponse.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                    Texte14 { id: texteReponse; width: parent.width - 12; text: p.lanceur.reponse; color: p.fort; wrapMode: Text.Wrap; elide: Text.ElideNone
                              lineHeightMode: Text.FixedHeight; lineHeight: 20 }
                }
                Rectangle { visible: defilement.visibleArea.heightRatio < 1; anchors.right: parent.right; y: 24 + p.hauteurReponse * defilement.visibleArea.yPosition
                            width: 3; height: p.hauteurReponse * defilement.visibleArea.heightRatio; color: p.vif }
            }

            MouseArea {                      // la molette passe d'une ligne à l'autre
                property real cumul: 0
                anchors.fill: parent; anchors.topMargin: p.decalage; acceptedButtons: Qt.NoButton
                enabled: p.nombre > 0
                onWheel: e => {
                    cumul += e.angleDelta.y
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
                }
            }

            // ── Les lignes ──
            Repeater {
                model: p.lanceur.resultats
                Item {
                    id: rangee
                    required property var modelData
                    required property int index
                    readonly property int rang: index - p.premier
                    readonly property bool montre: rang >= 0 && rang < p.rangs
                    readonly property bool choisi: index === p.lanceur.sel
                    readonly property bool confirme: index === p.lanceur.confirmer
                    readonly property string titre: String(modelData.titre ?? "")
                    readonly property var parts: p.trois(p.coupe(titre, Math.floor((p.colonne - p.marge - 12) / p.chasse)))
                    property real present: montre ? 1 : 0
                    y: p.decalage + rang * p.pas; width: p.largeur; height: p.pas
                    opacity: present * p.phase(p.hauteur, y + 4, y + 34); visible: opacity > 0
                    Behavior on y { enabled: p.enPlace; Glisse {} }
                    Behavior on present { enabled: p.enPlace; Glisse {} }

                    LanceurZone { anchors.fill: parent; lanceur: p.lanceur; rang: rangee.index }
                    Image {
                        id: icone
                        x: 17; y: 9; width: 22; height: 22; visible: status === Image.Ready && !rangee.modelData.emoji
                        source: (rangee.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (rangee.modelData.icone || "")
                        sourceSize: Qt.size(66, 66); fillMode: Image.PreserveAspectFit; asynchronous: true
                    }
                    Ico { x: 18; y: 10; width: 20; height: 20; visible: !icone.visible && !rangee.modelData.emoji; nom: rangee.modelData.glyphe || "search"; taille: 19; color: rangee.choisi ? p.accent : p.sec }
                    Text { objectName: "nc-spotlight-emoji"; textFormat: Text.PlainText; x: 18; width: 20; height: p.pas; visible: !!rangee.modelData.emoji; text: rangee.modelData.emoji || ""
                           font.pixelSize: 18; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    Row {
                        x: p.marge; anchors.verticalCenter: parent.verticalCenter; visible: !rangee.confirme
                        width: p.colonne - p.marge - 8; clip: implicitWidth > width            // des lettres plus larges (chinois) : rien ne déborde
                        Mono { text: rangee.parts[0]; font.weight: rangee.choisi ? Font.Bold : Font.Medium }
                        Mono { text: rangee.parts[1]; font.weight: Font.Bold; color: p.accent }
                        Mono { text: rangee.parts[2]; font.weight: rangee.choisi ? Font.Bold : Font.Medium }
                    }
                    Texte14 {
                        x: p.colonne; width: outils.x - x - 8; height: p.pas; verticalAlignment: Text.AlignVCenter; visible: !rangee.confirme && width > 40
                        text: String(rangee.modelData.sous || ""); color: rangee.choisi ? p.encre : p.sec
                    }
                    Texte14 {                // la question, à la place du nom
                        objectName: rangee.confirme ? "nc-spotlight-confirmation" : ""
                        x: p.marge; width: outils.x - x - 8; height: p.pas; verticalAlignment: Text.AlignVCenter; visible: rangee.confirme
                        text: String(rangee.modelData.suppr?.libelle ?? ""); wrapMode: Text.Wrap; maximumLineCount: 2
                        font.weight: Font.Bold; font.pixelSize: 13; color: p.danger; lineHeightMode: Text.FixedHeight; lineHeight: 16
                    }
                    Row {
                        id: outils
                        anchors.right: parent.right; anchors.rightMargin: 22; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        visible: rangee.choisi
                        Bouton {
                            objectName: "nc-spotlight-moins"
                            visible: !!rangee.modelData.suppr
                            texte: Reglages.t("Supprimer", "Delete"); plein: rangee.confirme
                            onClic: if (rangee.confirme) p.lanceur.valider(rangee.index, false); else p.lanceur.demanderSuppr(rangee.index)
                        }
                        Bouton { visible: rangee.confirme; texte: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                        Ico { height: 26; visible: !rangee.modelData.suppr; nom: "keyboard_return"; taille: 17; color: p.sec }
                    }
                }
            }
            Rectangle {                      // plus de résultats que de lignes : où l'on est
                visible: p.nombre > p.rangs && p.rangs > 0
                x: p.largeur - 6; width: 3; y: p.decalage + p.rangs * p.pas * p.premier / Math.max(1, p.nombre)
                height: Math.max(12, p.rangs * p.pas * p.rangs / Math.max(1, p.nombre)); color: PetalePanneaux.filet
            }
        }

        // ── Le viseur : quatre coins de deux traits, de la page à la ligne choisie ──
        Repeater {
            model: 4
            Item {
                id: coin
                required property int index
                readonly property bool droite: index % 2 === 1
                readonly property bool bas: index > 1
                readonly property real trait: Math.max(1, Math.round(2 * p.finesse)) / p.finesse
                readonly property real bras: p.pose(8)
                function entre(a, b) { return a * (1 - p.serre) + b * p.serre }
                x: droite ? entre((p.largeur + p.large) / 2 - 3 - bras, p.pose(p.largeur - 4) - bras) : entre((p.largeur - p.large) / 2 + 3, p.pose(4))
                y: bas ? entre(p.haut - 3 - bras, p.ligne + p.pose(p.pas - 3) - bras) : entre(3, p.ligne + p.pose(3))
                Rectangle { width: coin.bras; height: coin.trait; y: coin.bas ? coin.bras - height : 0; color: p.vif }
                Rectangle { width: coin.trait; height: coin.bras; x: coin.droite ? coin.bras - width : 0; color: p.vif }
            }
        }
    }
}
