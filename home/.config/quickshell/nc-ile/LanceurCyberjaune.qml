// Lanceur du thème Cyberjaune, « Porte de conteneur » : la tête sort de la pilule avec la saisie en très grand, deux
// vantaux s'ouvrent dessous dès qu'il y a quelque chose à montrer, une tôle jaune glisse sur le résultat choisi.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import QtQuick.Shapes

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ──
    readonly property int largeurVoulue: Math.ceil(900 * echelle)
    readonly property int hauteurVoulue: Math.ceil((porteOuverte ? 154 + hauteurVantail : 148) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: titre, weight: Font.Bold, capitalization: casse,
        pixelSize: Math.max(44, Math.floor(Math.min(104, 104 * 640 / Math.max(1, mesure.advanceWidth)))) })
    readonly property color encreInvite: Qt.tint(papier, Qt.alpha(encre, .5))
    readonly property Component curseur: Rectangle { width: 5; color: PetalePanneaux.accent; visible: p.lanceur.actif }

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property string titre: Qt.fontFamilies().includes("NC Rajdhani") ? "NC Rajdhani" : PetalePanneaux.titre
    readonly property string mono: Qt.fontFamilies().includes("NC Tech Mono") ? "NC Tech Mono" : PetalePanneaux.mono
    // Majuscules pour les applis seulement : un nom de fichier, une commande ou une note gardent leur casse
    readonly property int casse: lanceur.espace === "applis" ? Font.AllUppercase : Font.MixedCase
    TextMetrics { id: mesure; font.family: p.titre; font.weight: Font.Bold; font.pixelSize: 104
                  text: p.lanceur.espace === "applis" ? p.lanceur.q.toUpperCase() : p.lanceur.q }

    // ── Taille : dessinée sur 900 px, montrée aux trois quarts (675 px), moins sur un petit écran ; assez de rangs pour ne pas changer à chaque touche ──
    readonly property real echelle: Math.min(.75, (lanceur.place.width - 12) / 900, lanceur.place.height / 470)
    readonly property int pas: 54
    readonly property int rangsPossibles: Math.max(5, Math.floor((lanceur.place.height / echelle - 200) / pas))
    readonly property int rangsReponse: lanceur.reponse === "" ? 0 : Math.min(rangsPossibles - Math.min(2, nombre), Math.ceil((texteReponse.implicitHeight + 40) / pas))
    readonly property int rangs: Math.min(rangsPossibles, Math.max(5, lanceur.nbResultats, rangsReponse + Math.min(4, nombre)))
    readonly property int hauteurVantail: 46 + rangs * pas

    // ── Résultats ──
    readonly property int nombre: lanceur.resultats.length
    readonly property var choix: lanceur.resultats[lanceur.sel] ?? null
    readonly property int rangsListe: rangs - rangsReponse
    property int premier: 0              // premier résultat montré, quand tous ne tiennent pas
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - rangsListe, Math.max(lanceur.sel - rangsListe + 1, Math.min(premier, lanceur.sel))))
    }
    onNombreChanged: cadrer()
    onRangsListeChanged: cadrer()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } }
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }

    // ── La porte : ouverte dès qu'il y a quelque chose à montrer, fermée quand la saisie est vide ──
    readonly property bool plein: nombre > 0 || lanceur.reponse !== ""
    property bool porteOuverte: false
    property bool rien: false            // « Aucun résultat » : seulement si ça dure (une recherche de fichiers prend un instant)
    onPleinChanged: suivrePorte()
    Component.onCompleted: suivrePorte()
    function suivrePorte() {
        if (plein) { rien = false; porteOuverte = true }
        else if (lanceur.q === "") { rien = false; porteOuverte = false }
    }
    Connections { target: p.lanceur; function onQChanged() { p.suivrePorte() } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.porteOuverte = true } }

    // ── Mouvement : la tête de 0 à 210 ms, puis la porte (280 ms, dont les barres à la fin) ; à rebours à la fermeture ──
    function phase(v, debut, fin) { const x = Math.max(0, Math.min(1, (v - debut) / (fin - debut))); return x * x * (3 - 2 * x) }
    readonly property real enLargeur: phase(lanceur.avancement, 0, .29)
    readonly property real enHauteur: phase(lanceur.avancement, .29, .53)
    property real porte: porteOuverte ? 1 : 0
    Behavior on porte { enabled: p.lanceur.anime; NumberAnimation { duration: 280 } }
    readonly property real ouverture: Math.min(porte, Math.max(0, (lanceur.avancement - .3) / .7))
    readonly property real battant: phase(ouverture, 0, .82)
    readonly property real barres: phase(ouverture, .78, 1)

    component Mono: Text {
        textFormat: Text.PlainText
        font.family: p.mono; font.pixelSize: 18; font.capitalization: Font.AllUppercase
        color: p.sec; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }

    Item {
        width: 900; height: 154 + p.hauteurVantail
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── Tête ──
        PlaqueCyberjaune {
            id: tete
            width: p.lanceur.largeurPilule / p.echelle * (1 - p.enLargeur) + 900 * p.enLargeur
            height: p.lanceur.hauteurPilule / p.echelle * (1 - p.enHauteur) + 148 * p.enHauteur
            x: (900 - width) / 2
            hd: Math.min(30, height / 3)
        }
        Item {
            anchors.fill: tete; anchors.margins: 1
            clip: p.enHauteur < 1
            Item {
                x: -tete.x - 1; y: -1; width: 900; height: 148
                Item { id: saisie; x: 30; y: 12; width: Math.min(660, etiquette.x + etiquette.width - etiquette.implicitWidth - x - 16); height: 96 }
                Row {
                    objectName: "nc-lanceur-onglets"
                    x: 32; y: 113; spacing: 8
                    Repeater {
                        model: p.lanceur.espaces
                        Rectangle {
                            required property string modelData
                            readonly property bool actif: modelData === p.lanceur.espace
                            objectName: "nc-lanceur-onglet-" + modelData
                            width: nomOnglet.implicitWidth + 22; height: 30
                            color: actif ? p.encre : "transparent"
                            border.width: 2; border.color: actif ? p.encre : PetalePanneaux.filet
                            Mono { id: nomOnglet; anchors.centerIn: parent; text: p.nomEspace(parent.modelData); color: parent.actif ? p.papier : p.sec }
                            MouseArea { anchors.fill: parent; onClicked: p.lanceur.changerEspace(parent.modelData) }
                        }
                    }
                }
                Rectangle {
                    id: compteur
                    visible: p.plein || p.rien
                    anchors.right: parent.right; anchors.rightMargin: 52
                    y: 22; width: Math.max(82, chiffre.implicitWidth + 32); height: 88
                    color: "transparent"; border.width: 6; border.color: p.encre
                    Text { textFormat: Text.PlainText; id: chiffre; objectName: "nc-lanceur-compteur"; anchors.centerIn: parent; text: p.nombre
                           font.family: p.titre; font.weight: Font.Bold; font.pixelSize: 84; color: p.encre }
                }
                Mono {
                    id: etiquette
                    // « Trouvées sur n » : seulement quand il n'y a que des applis (une fenêtre ouverte n'en est pas une)
                    readonly property bool applis: p.lanceur.espace === "applis" && p.lanceur.resultats.every(x => !!x.dock)
                    readonly property bool plusieurs: p.nombre > 1
                    visible: compteur.visible
                    anchors.right: compteur.left; anchors.rightMargin: 14
                    y: 24; font.pixelSize: 17; lineHeight: 1.12; horizontalAlignment: Text.AlignRight; elide: Text.ElideNone
                    text: applis ? (plusieurs ? Reglages.t("Applis\ntrouvées\nsur ", "Apps\nfound\nof ") : Reglages.t("Appli\ntrouvée\nsur ", "App\nfound\nof ")) + p.lanceur.applis.length
                        : plusieurs ? Reglages.t("Résultats", "Results") : Reglages.t("Résultat", "Result")
                }
                Shape {
                    x: 640; y: 124
                    opacity: p.enHauteur
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: p.accent; strokeWidth: -1
                        PathSvg { path: [0, 1, 2, 3, 4, 5].map(k => `M${13 + k * 35.5} 0h17.7l-13 13h-17.7Z`).join("") }
                    }
                }
            }
        }

        // ── Barres de verrouillage, entre les vantaux ; leurs manchons suivent la liste quand elle défile ──
        Item {
            readonly property real total: p.hauteurVantail + 14
            visible: p.barres > 0
            clip: p.barres < 1
            x: 560; y: 146 + total * (1 - p.barres) / 2
            width: 60; height: total * p.barres
            Item {
                y: 146 - parent.y; width: 60; height: parent.total
                Rectangle { y: 8; width: 60; height: p.hauteurVantail; color: p.papier }
                Repeater {
                    model: [15, 38]
                    Item {
                        id: tige
                        required property int modelData
                        x: modelData - 6; width: 19; height: parent.height
                        Rectangle { x: 6; y: 8; width: 7; height: p.hauteurVantail; color: p.sec }
                        Repeater {
                            model: [16, p.hauteurVantail - 20]
                            PlaqueCyberjaune {
                                required property int modelData
                                visible: p.barres === 1
                                y: modelData; width: 19; height: 20
                                hg: 4; hd: 4; bd: 4; bg: 4; trait: p.sec; epaisseur: 2.5
                            }
                        }
                        Rectangle {
                            readonly property real course: p.hauteurVantail - 98
                            x: 2; width: 15; height: 34; color: p.sec
                            y: 42 + course * (p.nombre > p.rangsListe ? p.premier / (p.nombre - p.rangsListe) : .62)
                            Behavior on y { enabled: p.lanceur.anime; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
        }

        // ── Vantail gauche : la réponse ou le bilan, puis les résultats ──
        Item {
            y: 154; width: 560; height: p.hauteurVantail
            visible: p.battant > 0
            transform: Rotation { origin.x: 0; origin.y: p.hauteurVantail / 2; axis { x: 0; y: 1; z: 0 } angle: -96 * (1 - p.battant) }
            PlaqueCyberjaune { anchors.fill: parent; bg: 30 }

            Column {
                visible: p.rien
                x: 32; y: 30; width: 500; spacing: 16
                Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    text: Reglages.t("Aucun\nrésultat", "No\nresult"); lineHeight: .8
                    font.family: p.titre; font.weight: Font.Bold; font.pixelSize: 66; font.capitalization: Font.AllUppercase; color: p.encre
                }
                Mono {
                    width: parent.width; font.pixelSize: 19; font.capitalization: Font.MixedCase; lineHeight: 1.2
                    wrapMode: Text.Wrap; maximumLineCount: 4
                    text: Reglages.t("Rien ne correspond à « ", "Nothing matches “") + p.lanceur.q + Reglages.t(" ».\nTab : chercher dans les ", "”.\nTab: search ")
                          + p.nomEspace(p.suivant).toLowerCase() + "."
                }
            }

            Item {
                visible: p.rangsReponse > 0
                x: 32; y: 22; width: 500; height: p.rangsReponse * p.pas - 12
                Mono { id: titreReponse; objectName: "nc-spotlight-reponse"; width: parent.width; text: p.lanceur.titreReponse }
                Flickable {
                    anchors.fill: parent; anchors.topMargin: 26
                    contentHeight: texteReponse.implicitHeight; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Mono { id: texteReponse; width: parent.width; text: p.lanceur.reponse; color: p.encre; font.capitalization: Font.MixedCase
                           wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.1 }
                }
            }

            Item {
                visible: p.nombre > 0
                y: 14 + p.rangsReponse * p.pas; width: 600; height: p.rangsListe * p.pas + 8
                clip: p.nombre > p.rangsListe
                MouseArea {              // la molette, quand la liste déborde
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
                    y: 8 - p.premier * p.pas
                    Behavior on y { enabled: p.lanceur.anime; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    PlaqueCyberjaune {
                        id: tole
                        readonly property bool alerte: p.lanceur.confirmer >= 0
                        x: 12; y: p.lanceur.sel * p.pas; width: 560; height: 46
                        hd: 14; bg: 14; epaisseur: alerte ? 2 : 0; trait: PetalePanneaux.danger
                        fond: alerte ? Qt.tint(p.papier, Qt.alpha(PetalePanneaux.danger, .14)) : p.accent
                        Behavior on y { enabled: p.lanceur.anime; NumberAnimation { duration: 150; easing.type: Easing.InOutCubic } }
                    }
                    Repeater {
                        model: p.lanceur.resultats
                        Item {
                            id: rangee
                            required property var modelData
                            required property int index
                            readonly property bool choisi: index === p.lanceur.sel
                            readonly property bool confirme: index === p.lanceur.confirmer
                            readonly property color petit: choisi ? PetalePanneaux.surAccent : p.sec
                            x: 12; y: index * p.pas; width: 548; height: 46
                            Mono { x: 20; width: 34; height: parent.height; visible: !rangee.confirme; color: rangee.petit
                                   text: rangee.modelData.emoji || String(rangee.index + 1).padStart(2, "0"); font.pixelSize: rangee.modelData.emoji ? 22 : 18 }
                            Text {
                                id: nom
                                x: 60; width: Math.max(0, sous.x - x - 14); height: parent.height; visible: !rangee.confirme
                                textFormat: Text.PlainText; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                                text: rangee.modelData.titre; color: rangee.choisi ? PetalePanneaux.surAccent : p.encre
                                font.family: p.titre; font.weight: Font.Bold; font.pixelSize: 29; font.capitalization: p.casse
                            }
                            Mono {
                                id: sous
                                anchors.right: parent.right; anchors.rightMargin: moins.visible ? 62 : 28
                                // le titre d'abord : le sous-titre se coupe en premier, sans disparaître
                                width: Math.min(implicitWidth, Math.max(110, parent.width - anchors.rightMargin - nom.x - nom.implicitWidth - 14)); height: parent.height; visible: !rangee.confirme
                                text: rangee.modelData.sous || ""; color: rangee.petit; font.capitalization: p.casse
                            }
                            Mono {
                                objectName: "nc-spotlight-confirmation"
                                x: 20; width: 500; height: parent.height; visible: rangee.confirme; color: PetalePanneaux.danger
                                text: rangee.confirme ? rangee.modelData.suppr.libelle : ""; font.capitalization: Font.MixedCase
                            }
                            LanceurZone { id: zone; anchors.fill: parent; lanceur: p.lanceur; rang: rangee.index }
                            // La suppression à la souris, sur les résultats qui en ont une
                            PlaqueCyberjaune {
                                id: moins
                                objectName: "nc-spotlight-moins"
                                visible: !!rangee.modelData.suppr && !rangee.confirme && (rangee.choisi || zone.containsMouse || zoneMoins.containsMouse)
                                anchors.right: parent.right; anchors.rightMargin: 24; anchors.verticalCenter: parent.verticalCenter
                                width: 28; height: 28; hd: 7; bg: 7; fond: "transparent"; trait: rangee.petit
                                Rectangle { anchors.centerIn: parent; width: 12; height: 2; color: rangee.petit }
                                MouseArea { id: zoneMoins; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(rangee.index) }
                            }
                        }
                    }
                }
            }
        }

        // ── Vantail droit : le résultat choisi et les touches ──
        Item {
            x: 620; y: 154; width: 280; height: p.hauteurVantail
            visible: p.battant > 0
            transform: Rotation { origin.x: 280; origin.y: p.hauteurVantail / 2; axis { x: 0; y: 1; z: 0 } angle: 96 * (1 - p.battant) }
            PlaqueCyberjaune { anchors.fill: parent; bd: 30 }
            Rectangle {
                x: 24; y: 22; width: 74; height: 74; color: "transparent"; border.width: 4; border.color: p.encre
                Image {
                    id: icone
                    anchors.centerIn: parent; width: 46; height: 46
                    source: (p.choix?.icone || "").toLowerCase().endsWith(".jxl") ? "" : (p.choix?.icone || "")
                    sourceSize: Qt.size(92, 92); visible: status === Image.Ready
                }
                Ico { anchors.centerIn: parent; visible: !icone.visible && !p.choix?.emoji; nom: p.choix?.glyphe || "search"; taille: 46; color: p.accent }
                Text { textFormat: Text.PlainText; anchors.centerIn: parent; visible: !!p.choix?.emoji; text: p.choix?.emoji || ""; font.pixelSize: 42 }
            }
            Column {
                x: 24; y: 116; width: 230; spacing: 9
                Repeater {
                    // [libellé, valeur, clic]
                    model: {
                        const c = p.choix, l = p.lanceur, touche = Reglages.t("Entrée", "Enter")
                        const lignes = [
                            [Reglages.t("Nature", "Kind"), !c ? Reglages.t("Aucune", "None") : l.espace === "fichiers" ? Reglages.t("Fichier", "File")
                                : l.espace === "actions" ? "Action" : c.dock ? Reglages.t("Appli", "App") : Reglages.t("Fenêtre", "Window")],
                            [Reglages.t("Place", "Place"), !c ? "0" : (l.sel + 1) + Reglages.t(" sur ", " of ") + p.nombre]]
                        if (l.confirmer >= 0) return lignes.concat([[Reglages.t("Supprimer", "Delete"), touche, () => l.valider(l.confirmer, false)],
                                                                    [Reglages.t("Annuler", "Cancel"), Reglages.t("Échap", "Esc"), () => l.echap()]])
                        // L'aide du résultat (« ↵ installer ») dit ce que fait Entrée
                        const aide = (c?.aide || "↵").split(" · ")[0]
                        lignes.push(!c ? [Reglages.t("Ouvrir", "Open"), Reglages.t("Impossible", "Unavailable")]
                            : aide[0] !== "↵" ? [aide, ""]
                            : [aide.slice(2) || (l.espace === "actions" ? Reglages.t("Valider", "Run") : Reglages.t("Ouvrir", "Open")), touche])
                        if (c?.suppr) lignes.push([Reglages.t("Supprimer", "Delete"), Reglages.t("Suppr", "Del")])
                        return lignes.concat([[p.nomEspace(p.suivant), "Tab", () => l.changerEspace(p.suivant)],
                                              [Reglages.t("Fermer", "Close"), Reglages.t("Échap", "Esc"), () => l.echap()]])
                    }
                    Item {
                        id: ligne
                        required property var modelData
                        width: 230; height: 19
                        Mono { width: Math.max(0, valeur.x - 12); text: ligne.modelData[0] }
                        Mono { id: valeur; anchors.right: parent.right; text: ligne.modelData[1]; color: p.encre }
                        MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: ligne.modelData.length > 2; onClicked: ligne.modelData[2]() }
                    }
                }
            }
        }
    }
}
