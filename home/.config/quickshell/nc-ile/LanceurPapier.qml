// Lanceur du thème Papier, « Tiroir à fiches » : la pilule devient la fiche-guide où l'on écrit, les résultats sont des
// fiches de bibliothèque qui se recouvrent, celle qu'on choisit s'ouvre ; les façades du meuble sont les espaces.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(744 * echelle)
    readonly property int hauteurVoulue: Math.ceil((tete + hauteurFiches + 96) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: police, weight: Font.DemiBold, pixelSize: 32 })
    readonly property color encreInvite: sec
    readonly property Component curseur: Item {
        width: 2; visible: p.lanceur.actif && p.lanceur.q !== ""
        Rectangle { y: 7; width: 2; height: parent.height - 13; color: p.accent }
    }

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property color danger: PetalePanneaux.danger
    readonly property color bois: PetalePanneaux.rose
    readonly property color ferrure: Qt.tint(bois, Qt.alpha(encre, .62))
    readonly property color ombre: papier.hslLightness < .5 ? "black" : encre
    readonly property string police: Qt.fontFamilies().includes("NC Papier") ? "NC Papier" : PetalePanneaux.titre

    // ── Taille : dessinée sur 744 px, montrée aux 85 % (632 px), moins sur un petit écran ; autant de fiches que de résultats ──
    readonly property int tete: 66           // la fiche-guide au-dessus des autres
    readonly property int pas: 40            // ce qui dépasse d'une fiche fermée
    readonly property int ouverte: 162       // la fiche choisie
    readonly property real echelle: Math.min(.85, (lanceur.place.width - 12) / 744, lanceur.place.height / 444)
    readonly property real place: lanceur.place.height / echelle - tete - 96
    readonly property int hauteurReponse: lanceur.reponse === "" ? 0
        : Math.min(texteReponse.implicitHeight + 66, Math.max(120, place - (nombre > 0 ? ouverte + Math.min(2, nombre - 1) * pas : 0)))
    readonly property int rangs: Math.min(nombre, Math.max(5, lanceur.nbResultats), Math.floor((place - hauteurReponse - ouverte) / pas) + 1)
    property int hauteurFiches: 0            // tiroir ouvert de cette hauteur ; 0 : fermé
    property real hauteur: hauteurFiches
    Behavior on hauteur { enabled: p.lanceur.anime && p.lanceur.avancement === 1; Glisse {} }

    // ── Résultats ──
    readonly property int nombre: lanceur.resultats.length
    property int premier: 0                  // première fiche montrée ; les précédentes sont rangées derrière elle
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - rangs, Math.max(lanceur.sel - rangs + 1, Math.min(premier, lanceur.sel))))
    }
    onRangsChanged: cadrer()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } }
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }
    // « Fichier · Documents », « Dossier · Projets » : la nature à droite, la place dans la fiche
    function nature(c) {
        return c.emoji ? "emoji" : lanceur.espace === "fichiers" ? c.sous.split(" · ")[0].toLowerCase()
            : lanceur.espace === "actions" ? "action" : c.dock ? Reglages.t("appli", "app") : Reglages.t("fenêtre", "window")
    }
    function corps(c) {
        const sous = c.sous || ""
        return lanceur.espace === "fichiers" ? sous.split(" · ").slice(1).join(" · ") : sous === "Action" ? "" : c.dock ? sous + "." : sous
    }
    // Ce que font les touches, d'après l'aide du résultat (« ↵ nouvelle · Ctrl ↵ y aller »)
    function consigne(c) {
        const entree = Reglages.t("Entrée", "Enter")
        const touches = { "↵": entree, "Ctrl ↵": "Ctrl + " + entree, "Suppr": "Suppr", "Del": "Del" }
        const aide = (c.aide || "↵").split(" · ").map(x => x.trim()).filter(x => !x.startsWith("Alt P"))
        if (aide.join("") !== "↵")
            return aide.map(x => x.replace(/^(Ctrl ↵|↵|Suppr|Del) /, (_, t) => touches[t] + Reglages.t("\u00a0: ", ": "))).join(" · ")
        const tab = Reglages.t("Tab pour chercher dans les ", "Tab to search ") + nomEspace(suivant).toLowerCase() + "."
        return (c.sous || "").includes(entree) ? tab        // « Calcul · Entrée pour copier » le dit déjà
            : (lanceur.espace === "actions" ? Reglages.t("Entrée pour valider, ", "Enter to run, ") : Reglages.t("Entrée pour ouvrir, ", "Enter to open, ")) + tab
    }

    // ── Le tiroir : ouvert dès qu'il y a une fiche à montrer, fermé quand la saisie est vide ──
    readonly property bool plein: nombre > 0 || lanceur.reponse !== ""
    readonly property int hauteurPleine: hauteurReponse + (nombre > 0 ? (rangs - 1) * pas + ouverte : 0)
    property bool rien: false                // « Fantôme » : seulement si ça dure (une recherche de fichiers prend un instant)
    onPleinChanged: suivreTiroir()
    onHauteurPleineChanged: suivreTiroir()
    Component.onCompleted: { cadrer(); suivreTiroir() }
    function suivreTiroir() {
        if (plein) { rien = false; hauteurFiches = hauteurPleine }
        else if (lanceur.q === "") { rien = false; hauteurFiches = 0 }
    }
    Connections { target: p.lanceur; function onQChanged() { p.suivreTiroir() } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.hauteurFiches = p.ouverte } }

    // ── Mouvement : la pilule s'agrandit en fiche-guide, le meuble descend, les fiches se redressent l'une après l'autre ──
    component Glisse: NumberAnimation { duration: 270; easing.type: Easing.BezierSpline; easing.bezierCurve: [.25, .8, .25, 1, 1, 1] }
    function phase(v, debut, fin) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, (v - debut) / (fin - debut))), 3) }
    readonly property real guide: phase(lanceur.avancement, 0, .42)
    readonly property real descente: phase(lanceur.avancement, .15, .75)
    property real tirage: hauteurFiches > 0 ? 1 : 0
    Behavior on tirage { enabled: p.lanceur.anime; NumberAnimation { duration: 340 } }
    readonly property real ouverture: Math.min(tirage, (lanceur.avancement - .18) / .82)

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: p.police; font.pixelSize: 18
        color: p.encre; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    component Fiche: Rectangle {
        id: fiche
        property int rang: 0
        property color trait: p.accent
        readonly property real pose: p.phase(p.ouverture, Math.min(6, rang) * .055, Math.min(6, rang) * .055 + .62)
        x: 25; width: 694; height: 215
        radius: 3; color: p.papier; border.width: 1; border.color: p.filetFiche
        opacity: Math.min(1, pose * 5)
        transform: [
            Rotation { origin.x: 347; origin.y: 215; axis { x: 1; y: 0; z: 0 }
                       angle: fiche.pose < .75 ? 74 - 79 * fiche.pose / .75 : -20 * (1 - fiche.pose) },
            Translate { y: 70 * (1 - fiche.pose) }
        ]
        Repeater {                           // son ombre sur la fiche de derrière, adoucie aux deux bouts
            model: [2, 6, 11]
            Rectangle {
                required property int modelData
                x: modelData; width: 694 - 2 * x; y: -18; height: 18
                opacity: fiche.rang <= 0 && p.premier > 0 ? .35 : 1        // tranches serrées : une seule ombre pour toutes
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(p.ombre, 0) }
                    GradientStop { position: .44; color: Qt.alpha(p.ombre, .011) }
                    GradientStop { position: .67; color: Qt.alpha(p.ombre, .027) }
                    GradientStop { position: .83; color: Qt.alpha(p.ombre, .045) }
                    GradientStop { position: 1; color: Qt.alpha(p.ombre, .066) }
                }
            }
        }
        Repeater {
            model: [63, 68]
            Rectangle { required property int modelData; x: modelData; y: 1; width: 1; height: 213; color: Qt.alpha(fiche.trait, .55) }
        }
    }
    readonly property color filetFiche: Qt.tint(PetalePanneaux.filet, Qt.alpha(ombre, .08))
    component Trou: Rectangle {              // celui de la tringle du tiroir ; toujours plus sombre que le papier
        readonly property color creux: p.papier.hslLightness < .5 ? Qt.darker(p.papier, 1.7) : Qt.tint(PetalePanneaux.fondDoux, Qt.alpha(p.encre, .55))
        x: 337; y: 118; width: 19; height: 19; radius: 9.5; color: Qt.darker(creux, 1.4)
        Rectangle { x: .5; y: 2; width: 18; height: 17; radius: 8.5; color: parent.creux }
    }
    component Bouton: Rectangle {
        id: bouton
        property string texte
        property bool plein: false
        signal clic()
        width: motBouton.implicitWidth + 26; height: 28; radius: 2
        color: plein ? p.danger : zoneBouton.containsMouse ? PetalePanneaux.fondDoux : p.papier
        border.width: 1; border.color: plein ? p.danger : p.sec
        Mot { id: motBouton; anchors.centerIn: parent; text: bouton.texte; font.pixelSize: 15; font.weight: Font.DemiBold; color: bouton.plein ? p.papier : p.encre }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }

    Item {
        width: 744; height: p.tete + p.hauteur + 96
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── Fiche-guide : la saisie, le nombre de fiches, le coin plié de la pilule ──
        Shape {
            id: feuille
            readonly property real pli: 11 + 23 * p.guide
            width: Math.round(p.lanceur.largeurPilule / p.echelle * (1 - p.guide) + 720 * p.guide)
            height: Math.round(p.lanceur.hauteurPilule / p.echelle * (1 - p.guide) + (p.tete + p.hauteur + 28) * p.guide)
            x: (744 - width) / 2
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: p.papier; strokeColor: PetalePanneaux.filet; strokeWidth: 1
                PathSvg { path: `M.5 .5H${feuille.width - .5 - feuille.pli}l${feuille.pli} ${feuille.pli}V${feuille.height - .5}H.5Z` }
            }
            ShapePath {
                fillColor: p.bois; strokeColor: PetalePanneaux.filet; strokeWidth: 1; joinStyle: ShapePath.RoundJoin
                PathSvg { path: `M${feuille.width - .5 - feuille.pli} .5v${feuille.pli}h${feuille.pli}Z` }
            }
            MouseArea { anchors.fill: parent }         // un clic sur le papier ne ferme pas le lanceur
        }
        Item {
            x: 12; width: 720; height: p.tete
            opacity: Math.max(0, p.guide * 10 - 9)       // pas avant que la fiche passe dessous
            Rectangle { x: 20; y: 15; width: 2; height: 30; color: p.accent; visible: p.lanceur.actif && p.lanceur.q === "" }     // devant l'invite, pas dessus
            Item { id: saisie; x: 26; y: 8; width: compteur.x - x - 16; height: 44 }
            Mot {
                id: compteur
                objectName: "nc-lanceur-compteur"
                visible: p.plein || p.rien
                anchors.right: parent.right; anchors.rightMargin: 46
                y: 28; height: 21; font.pixelSize: 16; font.italic: true; color: p.sec
                text: p.nombre + (p.nombre > 1 ? Reglages.t(" fiches", " cards") : p.nombre === 1 ? Reglages.t(" fiche", " card") : Reglages.t(" fiche", " cards"))
            }
        }

        // ── Les fiches, coupées au bord du meuble ──
        Item {
            y: p.tete - 30; width: 744; height: 30 + p.hauteur + 2
            clip: true
            visible: p.hauteur > 0

            Fiche {                          // la réponse de l'aide, avant les résultats
                objectName: "nc-spotlight-reponse"
                visible: p.lanceur.reponse !== ""
                y: 29; height: p.hauteurReponse + 50
                Ico { x: 22; height: 40; nom: "menu_book"; taille: 23; color: p.accent }
                Mot { x: 85; y: 5; width: 587; height: 36; text: p.lanceur.titreReponse; font.pixelSize: 23; font.weight: Font.DemiBold; color: p.accent }
                Flickable {
                    x: 85; y: 46; width: 587; height: p.hauteurReponse - 58
                    contentHeight: texteReponse.implicitHeight; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.12 }
                }
            }

            Fiche {
                visible: p.rien
                y: 29; trait: PetalePanneaux.surAccent
                color: p.accent; border.color: p.accent
                Ico { x: 22; height: 40; nom: "search"; taille: 23; color: PetalePanneaux.surAccent }
                Mot { x: 85; y: 5; height: 36; text: Reglages.t("Fantôme", "Ghost Card"); font.pixelSize: 23; font.weight: Font.DemiBold; color: PetalePanneaux.surAccent }
                Mot { anchors.right: parent.right; anchors.rightMargin: 23; y: 7; height: 30; text: Reglages.t("rien ici", "nothing here")
                      font.pixelSize: 16; font.italic: true; color: PetalePanneaux.surAccent }
                Mot { x: 85; y: 46; width: 587; height: 28; color: PetalePanneaux.surAccent
                      text: Reglages.t("Aucune fiche au nom de «\u00a0", "No card filed under “") + p.lanceur.q + Reglages.t("\u00a0».", "”.") }
                Mot { x: 85; y: 74; width: 587; height: 28; color: PetalePanneaux.surAccent
                      text: Reglages.t("Essaie un autre mot, ou ouvre le tiroir ", "Try another word, or open the ") + p.nomEspace(p.suivant) + Reglages.t(".", " drawer.") }
                Trou {}
            }

            MouseArea {                      // la molette feuillette, quand toutes les fiches ne tiennent pas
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
                Fiche {
                    id: carte
                    required property var modelData
                    required property int index
                    readonly property bool choisi: index === p.lanceur.sel
                    readonly property bool confirme: index === p.lanceur.confirmer
                    readonly property color ton: confirme ? p.danger : p.accent
                    rang: index - p.premier
                    // Déjà passées : rangées derrière la première, deux tranches qui dépassent
                    y: 29 + p.hauteurReponse + (rang < 0 ? 5 * Math.max(-2, rang) : rang * p.pas + (index > p.lanceur.sel ? p.ouverte - p.pas - 4 : 0))
                    visible: rang >= -2 && y < 32 + p.hauteur
                    color: confirme ? Qt.tint(p.papier, Qt.alpha(p.danger, .12)) : p.papier
                    trait: ton
                    Behavior on y { enabled: p.lanceur.anime; Glisse {} }

                    LanceurZone { anchors.fill: parent; lanceur: p.lanceur; rang: carte.index }
                    Image {
                        id: icone
                        x: 21; y: 8; width: 24; height: 24
                        source: (carte.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (carte.modelData.icone || "")
                        sourceSize: Qt.size(48, 48); visible: status === Image.Ready
                    }
                    Ico { x: 22; height: 40; visible: !icone.visible && !carte.modelData.emoji; nom: carte.modelData.glyphe || "search"; taille: 23
                          color: carte.choisi ? carte.ton : p.sec }
                    Mot { objectName: "nc-spotlight-emoji"; x: 21; y: 5; height: 36; visible: !!carte.modelData.emoji; text: carte.modelData.emoji || ""; font.pixelSize: 21 }
                    Mot {
                        objectName: carte.confirme ? "nc-spotlight-confirmation" : ""
                        x: 85; y: 5; width: Math.max(0, genre.x - x - 16); height: 36
                        text: carte.confirme ? carte.modelData.suppr.libelle : carte.modelData.titre
                        font.pixelSize: 23; font.weight: Font.DemiBold; color: carte.choisi ? carte.ton : p.encre
                    }
                    Mot {
                        id: genre
                        anchors.right: parent.right; anchors.rightMargin: 23; y: 7; height: 30
                        text: carte.confirme ? "" : p.nature(carte.modelData); font.pixelSize: 16; font.italic: true; color: p.sec
                    }
                    Item {
                        width: parent.width; height: p.ouverte
                        opacity: carte.choisi ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { enabled: p.lanceur.anime; NumberAnimation { duration: 160 } }
                        Column {
                            x: 85; y: 46; width: 587
                            Mot { width: parent.width; height: 28; visible: text !== ""; text: carte.confirme ? carte.modelData.titre : p.corps(carte.modelData) }
                            Mot {
                                width: parent.width; height: 28; font.italic: true; color: p.sec
                                text: carte.confirme ? Reglages.t("Entrée pour supprimer, Échap pour annuler.", "Enter to delete, Esc to cancel.") : p.consigne(carte.modelData)
                            }
                        }
                        Trou {}
                        Row {
                            anchors.right: parent.right; anchors.rightMargin: 23; y: 115; spacing: 10
                            Bouton { visible: carte.confirme; texte: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                            Bouton {
                                objectName: "nc-spotlight-moins"
                                visible: !!carte.modelData.suppr
                                texte: Reglages.t("Supprimer", "Delete"); plein: carte.confirme
                                onClic: if (carte.confirme) p.lanceur.valider(carte.index, false); else p.lanceur.demanderSuppr(carte.index)
                            }
                        }
                    }
                }
            }
        }

        // ── Le meuble : une façade par espace ──
        Rectangle {
            objectName: "nc-lanceur-onglets"
            y: p.tete + p.hauteur - Math.min(120, p.hauteur + 30) * (1 - p.descente)
            width: 744; height: 96
            opacity: Math.min(1, p.descente * 2.5)
            color: Qt.tint(p.bois, Qt.alpha(p.encre, .18))
            Rectangle { width: parent.width; height: 2; color: Qt.tint(p.bois, Qt.alpha(p.papier, .7)) }
            MouseArea { anchors.fill: parent }
            Row {
                x: 8; y: 9; spacing: 4
                Repeater {
                    model: p.lanceur.espaces
                    Rectangle {
                        id: facade
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        width: (732 - 4 * p.lanceur.espaces.length) / p.lanceur.espaces.length; height: 78
                        color: p.bois; border.width: 1; border.color: Qt.tint(p.bois, Qt.alpha(p.encre, .3))
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 12; width: 144; height: 42; radius: 3; color: p.ferrure
                            Rectangle {
                                x: 6; y: 6; width: 132; height: 30; color: facade.actif ? p.papier : PetalePanneaux.fondDoux
                                Mot { anchors.centerIn: parent; text: p.nomEspace(facade.modelData); font.weight: facade.actif ? Font.DemiBold : Font.Normal
                                      color: facade.actif || zoneFacade.containsMouse ? p.encre : p.sec }
                            }
                        }
                        Shape {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 64; width: 40; height: 11
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath { fillColor: p.ferrure; strokeWidth: -1; PathSvg { path: "M0 0a20 11 0 0 0 40 0Z" } }
                        }
                        MouseArea { id: zoneFacade; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(facade.modelData) }
                    }
                }
            }
        }
    }
}
