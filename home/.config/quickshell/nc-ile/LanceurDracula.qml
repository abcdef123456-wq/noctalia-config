// Lanceur du thème Dracula, « le trousseau du château » : l'arc de la pilule descend en armoire à clés. Chaque résultat est une
// vieille clé ; celle qu'on choisit entre dans sa serrure, et la lumière passe par le trou.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes
import "ClesDracula.js" as Cles

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(712 * echelle)
    readonly property int hauteurVoulue: Math.ceil((hauteurArmoire + 24) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: c.texte, weight: Font.DemiBold, pixelSize: 29 })
    readonly property color encreInvite: c.sec
    readonly property Component curseur: Item { width: 4; Rectangle { x: 2; y: 7; width: 2; height: parent.height - 13; radius: 1; color: c.accent; visible: p.lanceur.actif && p.lanceur.q !== "" } }

    PaletteDracula { id: c }
    // Dessinée sur 712 px, montrée aux 80 % (570 px), moins sur un petit écran
    readonly property int tete: 108          // l'arc, la saisie, les onglets
    readonly property int pas: 64            // d'une clé à la suivante
    readonly property real echelle: Math.min(.8, (lanceur.place.width - 44) / 712, (lanceur.place.height - 12) / 498)

    // ── Résultats ──
    readonly property int nombre: lanceur.resultats.length
    readonly property real place: lanceur.place.height / echelle - tete - 74
    readonly property int hauteurReponse: lanceur.reponse === "" ? 0
        : Math.min(texteReponse.implicitHeight + 58, Math.max(120, place - Math.min(3, nombre) * pas))
    readonly property int rangs: Math.min(nombre, Math.max(5, lanceur.nbResultats), Math.floor((place - hauteurReponse) / pas))
    property int premier: 0                  // premier résultat montré, quand tous ne tiennent pas
    function cadrer() { premier = Math.max(0, Math.min(nombre - rangs, Math.max(lanceur.sel - rangs + 1, Math.min(premier, lanceur.sel)))) }
    onRangsChanged: cadrer()
    onNombreChanged: cadrer()
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // ── L'armoire : ouverte dès qu'il y a une clé à montrer, réduite à son fronton quand la saisie est vide ──
    readonly property bool plein: nombre > 0 || lanceur.reponse !== ""
    property bool rien: false                // la serrure sans clé : seulement si ça dure (une recherche de fichiers prend un instant)
    property int hauteurNiche: 0
    readonly property int hauteurArmoire: tete + (hauteurNiche > 0 ? hauteurNiche + 24 : 0)
    function suivre() {
        if (plein) { rien = false; hauteurNiche = 22 + hauteurReponse + rangs * pas }
        else if (lanceur.q === "") { rien = false; hauteurNiche = 0 }
    }
    onPleinChanged: suivre()
    onHauteurReponseChanged: suivre()
    Component.onCompleted: { cadrer(); suivre() }
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } function onQChanged() { p.suivre() } function onResultatsChanged() { p.suivre() } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.hauteurNiche = 142 } }

    // ── Mouvement (340 ms) : l'arc descend, les clés glissent sur leur tige l'une après l'autre, la choisie entre dans sa serrure ──
    component Glisse: NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(x) { return 1 - Math.pow(1 - x, 3) }
    readonly property real temps: Math.min(1, lanceur.avancement * 1.18)
    readonly property real descente: doux(part(temps, 0, .4))
    readonly property real presence: part(temps, .2, .42)
    readonly property real tour: doux(part(temps, .68, 1))
    readonly property real largeur: lanceur.largeurPilule / echelle / 712 * (1 - descente) + descente       // part de la largeur finale
    property real pleine: hauteurArmoire
    Behavior on pleine { enabled: p.lanceur.anime && p.lanceur.avancement === 1; Glisse {} }
    readonly property real hauteur: lanceur.hauteurPilule / echelle * (1 - descente) + pleine * descente
    readonly property real niche: pleine - tete - 24      // le velours déroulé

    component Mot: Text {
        property real ligne: 0               // où pose l'écriture
        y: ligne - baselineOffset
        textFormat: Text.PlainText
        font.family: c.texte; font.pixelSize: 17
        color: c.sec; elide: Text.ElideRight
    }
    component Titre: Mot { font.family: c.titre(text); font.pixelSize: 24; color: c.encre }
    component Dessin: DessinSvg { finesse: p.echelle }
    component Etiquette: Item {
        id: etiquette
        property alias text: libelle.text
        property bool pleine: false
        property color ton: c.danger
        signal clic
        width: Math.ceil(libelle.implicitWidth) + 34; height: 26
        Dessin { cadre: Qt.rect(-1, -1, etiquette.width + 2, 28)
                 contenu: `<path d="${Cles.cartel(etiquette.width, 26, 9)}" fill="${etiquette.pleine ? etiquette.ton : zoneEtiquette.containsMouse ? c.papier : c.velours}" stroke="${etiquette.ton}" stroke-width="1.5"/>` }
        Mot { id: libelle; anchors.centerIn: parent; font.weight: Font.DemiBold; color: etiquette.pleine ? c.papier : c.encre }
        MouseArea { id: zoneEtiquette; anchors.fill: parent; hoverEnabled: true; onClicked: etiquette.clic() }
    }

    Item {
        width: 712; height: p.hauteurArmoire
        scale: p.echelle; transformOrigin: Item.TopLeft

        OmbreSakura {
            y: 60; width: 712; height: 420; rayon: 18; flou: 13; force: .5
            transform: Scale { origin.x: 356; xScale: p.largeur; yScale: Math.max(0, p.hauteur - 54) / 420 }
        }

        // ── Le meuble : son corps coulisse sous le fronton, rien n'est redessiné pendant le mouvement ──
        Item {
            y: 92 * p.largeur; width: 712; height: 1200
            clip: true
            transform: Scale { origin.x: 356; xScale: p.largeur }
            Rectangle {
                y: p.hauteur - parent.y - height; width: 712; height: 1200
                radius: 18; color: c.papier; border.color: c.filet
                Rectangle { anchors.fill: parent; anchors.margins: 8; radius: 12; color: "transparent"; border.width: 1.5; border.color: c.melange(c.filet, c.papier, .75) }
            }
            MouseArea { width: 712; height: p.hauteurArmoire - 92 }     // un clic sur le meuble ne ferme pas le lanceur
        }
        Item {
            width: 712; height: 94
            scale: p.largeur; transformOrigin: Item.Top
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath { fillColor: c.papier; strokeColor: c.filet; PathSvg { path: "M.5 94V92C.5 -29.7 711.5 -29.7 711.5 92V94" } }
                ShapePath { fillColor: "transparent"; strokeColor: c.melange(c.filet, c.papier, .75); strokeWidth: 1.5; PathSvg { path: "M8.75 94V93C8.75 -20.7 703.25 -20.7 703.25 93V94" } }
            }
            MouseArea { anchors.fill: parent }
        }
        Ico { x: 346; y: 17.5 * (1 - p.descente) + 29 * p.descente - height / 2; width: 20; nom: "dark_mode"; taille: 17; color: c.accent }

        // ── La saisie et les onglets ──
        Item {
            width: 712; height: p.tete
            opacity: p.presence
            Ico { x: 52; y: 58; width: 28; height: 28; nom: "search"; taille: 24; color: c.accent }
            Item { id: saisie; x: 88; y: 52; width: onglets.x - x - 18; height: 40 }
            Row {
                id: onglets
                objectName: "nc-lanceur-onglets"
                anchors.right: parent.right; anchors.rightMargin: 34
                y: 52; height: 40
                Repeater {
                    model: p.lanceur.espaces
                    Item {
                        id: onglet
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        width: nomOnglet.implicitWidth + 28; height: 40
                        Mot { id: nomOnglet; anchors.horizontalCenter: parent.horizontalCenter; ligne: 26; text: p.nomEspace(onglet.modelData); font.pixelSize: 18
                              font.weight: onglet.actif ? Font.DemiBold : Font.Normal; color: onglet.actif || zoneOnglet.containsMouse ? c.encre : c.sec }
                        Rectangle { x: 14; y: 33; width: parent.width - 28; height: 2; radius: 1; color: c.accent; visible: onglet.actif }
                        MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                    }
                }
            }
        }

        // ── Le fond de velours, à losanges ──
        Item {
            x: 22; y: 114; width: 668; height: Math.max(0, p.niche)
            opacity: p.presence
            visible: p.niche > 0
            clip: true

            Rectangle { anchors.fill: parent; radius: 10; color: c.velours }
            Dessin {
                cadre: Qt.rect(0, 0, 668, 342)
                contenu: {
                    let d = ""
                    for (let y = 0; y < 342; y += 38) for (let x = -13; x < 668; x += 26) d += `M${x + 13} ${y}l13 19l-13 19l-13 -19Z`
                    return `<path d="${d}" fill="none" stroke="${c.encre}" stroke-opacity=".045"/>`
                }
            }

            // ── La réponse de l'aide, avant les résultats ──
            Item {
                objectName: "nc-spotlight-reponse"
                visible: p.lanceur.reponse !== ""
                x: 26; width: 616; height: p.hauteurReponse
                Titre { ligne: 36; width: parent.width; text: p.lanceur.titreReponse; font.weight: Font.DemiBold; color: c.accent }
                Flickable {
                    y: 48; width: parent.width; height: parent.height - 50
                    contentHeight: texteReponse.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                    Text { id: texteReponse; width: parent.width; text: p.lanceur.reponse; textFormat: Text.PlainText; wrapMode: Text.Wrap
                           font.family: c.texte; font.pixelSize: 18; lineHeight: .92; color: c.encre }
                }
            }

            // ── Rien trouvé : une serrure sans clé ──
            Item {
                visible: p.rien
                y: 71
                Dessin { cadre: Qt.rect(-19, -31, 38, 62); finesse: p.echelle * 1.75; scale: 1.75; x: 109; contenu: Cles.serrure(c.serrure) }
                Titre { x: 200; ligne: -4; width: 440; font.pixelSize: 28; text: Reglages.t("Aucune clé pour «\u00a0", "No key for “") + p.lanceur.q + Reglages.t("\u00a0»", "”") }
                Mot { x: 200; ligne: 22; width: 440; font.pixelSize: 18
                      text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans : ", "Try another word, or press Tab to search: ") + p.nomEspace(p.suivant) }
            }

            MouseArea {                      // la molette fait défiler le trousseau, quand toutes les clés ne tiennent pas
                property real cumul: 0
                anchors.fill: parent; acceptedButtons: Qt.NoButton
                enabled: p.nombre > p.rangs
                onWheel: e => {
                    cumul += e.angleDelta.y
                    const crans = Math.trunc(cumul / 120)
                    cumul -= crans * 120
                    p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
                }
            }
            Repeater {
                model: p.lanceur.resultats
                Item {
                    id: rangee
                    required property var modelData
                    required property int index
                    readonly property int modele: index % Cles.MODELES
                    readonly property bool choisi: index === p.lanceur.sel
                    readonly property bool confirme: index === p.lanceur.confirmer
                    property real tourne: choisi ? 1 : 0
                    Behavior on tourne { enabled: p.lanceur.anime; Glisse {} }
                    readonly property real entree: tourne * p.tour          // dans la serrure : 0 dehors, 1 au fond
                    readonly property int rang: index - p.premier
                    y: 11 + p.hauteurReponse + rang * p.pas
                    Behavior on y { enabled: p.lanceur.anime; Glisse {} }
                    opacity: rang >= 0 && rang < p.rangs ? 1 : 0
                    Behavior on opacity { enabled: p.lanceur.anime; Glisse {} }
                    visible: opacity > 0
                    width: 668; height: p.pas

                    LanceurZone { anchors.fill: parent; lanceur: p.lanceur; rang: rangee.index }
                    Item {
                        x: 612; y: 32
                        Dessin { cadre: Qt.rect(-88, -62, 176, 124); opacity: rangee.entree; visible: opacity > 0; contenu: Cles.halo(c.lueur) }
                    }
                    Item {                   // la clé, avec son étiquette
                        x: 48 - 580 * (1 - p.doux(p.part(p.temps, .24 + Math.min(4, Math.max(0, rangee.rang)) * .04, .68 + Math.min(4, Math.max(0, rangee.rang)) * .04))) + 48 * rangee.entree
                        y: 32
                        Dessin { cadre: Qt.rect(-34, -34, 566, 68); contenu: Cles.cle(rangee.modele, c.terne, 530) }
                        Dessin { cadre: Qt.rect(-34, -34, 566, 68); opacity: rangee.entree; visible: opacity > 0
                                 contenu: Cles.cle(rangee.modele, rangee.confirme ? c.alerte : c.vif, 530) }
                        Image {
                            id: icone
                            x: -10.5; y: -10.5; width: 21; height: 21
                            source: (rangee.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (rangee.modelData.icone || "")
                            sourceSize: Qt.size(48, 48); visible: status === Image.Ready
                        }
                        Ico { x: -12; y: -12; width: 24; height: 24; visible: !icone.visible && !rangee.modelData.emoji; nom: rangee.modelData.glyphe || "search"; taille: 19
                              color: rangee.choisi ? c.encre : c.sec }
                        Text { objectName: "nc-spotlight-emoji"; x: -12; y: -12; width: 24; height: 24; visible: !!rangee.modelData.emoji; text: rangee.modelData.emoji || ""
                               textFormat: Text.PlainText; font.pixelSize: 18; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        Titre {
                            objectName: rangee.confirme ? "nc-spotlight-confirmation" : ""
                            x: 66; ligne: -10; width: Math.max(0, (aide.visible ? aide.x - 12 : oter.visible ? oter.x - 8 : 488) - x)
                            text: rangee.confirme ? rangee.modelData.suppr.libelle : rangee.modelData.titre
                            font.weight: rangee.choisi ? Font.DemiBold : Font.Normal; color: c.encre
                        }
                        Mot { x: 66; ligne: 20; width: (rangee.confirme ? reponses.x - 12 : 462) - x; text: rangee.confirme ? rangee.modelData.titre : rangee.modelData.sous || ""
                              color: rangee.choisi ? c.encre : c.sec }
                        Mot {                // ce que font les touches, quand ce n'est pas « ouvrir »
                            id: aide
                            anchors.right: parent.left; anchors.rightMargin: oter.visible ? -464 : -488
                            ligne: -10; font.pixelSize: 15
                            visible: rangee.choisi && !rangee.confirme && text !== "↵" && text !== ""
                            text: (rangee.modelData.aide || "").split(" · ").map(x => x.trim()).filter(x => !x.startsWith("Alt P")).join(" · ")
                        }
                        Ico {
                            id: oter
                            objectName: "nc-spotlight-moins"
                            x: 470; y: -27; width: 22; height: 22
                            visible: rangee.choisi && !rangee.confirme && !!rangee.modelData.suppr
                            nom: "delete"; taille: 18; color: zoneOter.containsMouse ? c.danger : c.sec
                            MouseArea { id: zoneOter; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(rangee.index) }
                        }
                        Row {
                            id: reponses
                            x: 460 - width; y: 6; spacing: 8
                            visible: rangee.confirme
                            Etiquette { text: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                            Etiquette { text: Reglages.t("Supprimer", "Delete"); pleine: true; onClic: p.lanceur.valider(rangee.index, false) }
                        }
                    }
                    Item {
                        x: 612; y: 32
                        Dessin { cadre: Qt.rect(-19, -31, 38, 62); contenu: Cles.serrure(c.serrure) }
                        Dessin { cadre: Qt.rect(-19, -31, 38, 62); opacity: rangee.entree; visible: opacity > 0; contenu: Cles.serrure(c.allumee) }
                    }
                }
            }
            Rectangle {                      // où on en est dans le trousseau
                readonly property real course: p.rangs * p.pas
                visible: p.nombre > p.rangs
                x: 657; width: 3; radius: 1.5; color: c.terne.corps
                height: course * p.rangs / Math.max(1, p.nombre)
                y: 11 + p.hauteurReponse + (course - height) * p.premier / Math.max(1, p.nombre - p.rangs)
                Behavior on y { enabled: p.lanceur.anime; Glisse {} }
            }
        }
    }
}
