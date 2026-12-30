// Lanceur du thème Apple, « la loupe du Dock » : une goutte de verre se détache de la pilule et s'ouvre en plaque ; le
// résultat choisi grossit comme une icône sous la souris dans le dock, ses voisins un peu.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml ; 26 px autour de la plaque pour son ombre ──
    readonly property int largeurVoulue: Math.ceil((largeur + 52) * echelle)
    readonly property int hauteurVoulue: Math.ceil((haut + hauteurPlaque + 38) * echelle)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: police, weight: Font.Medium, pixelSize: 22 })
    readonly property color encreInvite: verre.doux
    readonly property Component curseur: Item {
        width: 2; visible: p.lanceur.actif && p.champ?.text !== ""
        Rectangle { y: 1; width: 2; height: parent.height - 2; radius: 1; color: p.accent }
    }

    readonly property color encre: PetalePanneaux.encre
    readonly property color accent: PetalePanneaux.accent
    readonly property color danger: PetalePanneaux.danger
    readonly property color vif: Qt.tint(PetalePanneaux.papier, Qt.alpha(encre, .92))      // texte secondaire du résultat choisi
    readonly property string police: PetalePanneaux.corps

    // ── Taille : 564 px de large, moins sur un petit écran ──
    readonly property int largeur: 564
    readonly property int haut: hautPilule + 13
    readonly property real hautPilule: lanceur.hauteurPilule / echelle
    readonly property real echelle: Math.min(1, (lanceur.place.width - 12) / (largeur + 52), lanceur.place.height / 400)
    readonly property int tete: 60               // la ligne de saisie
    readonly property int grand: 74              // le résultat choisi
    readonly property int petit: 42              // les autres
    readonly property int axe: 48                // le milieu des icônes, le début des textes
    readonly property int textes: 86
    readonly property real place: lanceur.place.height / echelle - haut - tete - 38 - 16
    readonly property int hauteurReponse: lanceur.reponse === "" ? 0
        : Math.min(texteReponse.implicitHeight + 42, Math.max(90, place - (nombre > 0 ? grand + Math.min(2, nombre - 1) * petit : 0)))
    readonly property int rangs: Math.min(nombre, Math.max(5, lanceur.nbResultats), Math.floor((place - hauteurReponse - grand) / petit) + 1)
    property int hauteurListe: 0                 // sous la saisie ; 0 : rien à montrer
    readonly property int hauteurPlaque: tete + hauteurListe
    property real hauteur: hauteurPlaque
    Behavior on hauteur { enabled: p.lanceur.anime && p.lanceur.avancement === 1; Glisse { duration: 240 } }

    // ── Résultats ──
    readonly property int nombre: lanceur.resultats.length
    property int premier: 0                      // premier résultat montré, quand tous ne tiennent pas
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - rangs, Math.max(lanceur.sel - rangs + 1, Math.min(premier, lanceur.sel))))
    }
    onRangsChanged: cadrer()
    onNombreChanged: cadrer()
    // Le milieu d'un rang : ceux d'après s'écartent pour le résultat choisi
    function milieu(i, sel) { return (i - premier) * petit + (i < sel ? petit / 2 : i === sel ? grand / 2 + 3 : grand + 6 - petit / 2) }
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }
    // Ce que font les touches (« ↵ nouvelle · Ctrl ↵ y aller »), seulement quand Entrée ne fait pas qu'ouvrir
    function consigne(c) {
        const aide = (c.aide || "↵").split(" · ").map(x => x.trim()).filter(x => !x.startsWith("Alt P"))
        return aide.join("") === "↵" ? "" : aide.join(" · ")
    }

    // ── La plaque suit ce qu'il y a à montrer, et revient à la seule saisie quand elle est vide ──
    readonly property bool plein: nombre > 0 || lanceur.reponse !== ""
    readonly property int hauteurPleine: hauteurReponse + (nombre > 0 ? grand + (rangs - 1) * petit + 6 : 0) + 9
    property bool rien: false                    // « Aucun résultat » : seulement si ça dure (une recherche de fichiers prend un instant)
    onPleinChanged: suivre()
    onHauteurPleineChanged: suivre()
    Component.onCompleted: { cadrer(); suivre() }
    function suivre() {
        if (plein) { rien = false; hauteurListe = hauteurPleine }
        else if (lanceur.q === "") { rien = false; hauteurListe = 0 }
    }
    Connections {
        target: p.lanceur
        function onSelChanged() { p.cadrer() }
        function onQChanged() { p.suivre() }
    }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: { p.rien = true; p.hauteurListe = 62 } }

    component Glisse: NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
    component Mot: Text {
        textFormat: Text.PlainText
        font.family: p.police; font.pixelSize: 15
        color: p.encre; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    component Bouton: Rectangle {
        id: bouton
        property string texte
        property bool plein: false
        signal clic()
        width: motBouton.implicitWidth + 26; height: 30; radius: 15
        color: plein ? p.danger : verre.choix
        Mot { id: motBouton; anchors.centerIn: parent; text: bouton.texte; font.pixelSize: 13; font.weight: Font.DemiBold; color: bouton.plein ? PetalePanneaux.papier : p.encre }
        Rectangle { anchors.fill: parent; radius: 15; color: p.encre; opacity: zoneBouton.pressed ? .16 : zoneBouton.containsMouse ? .08 : 0 }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }

    // Recherche.qml grossit son contenu à l'arrivée pour l'ancien lanceur Apple : ici tout naît à sa taille
    scale: 1 / lanceur.scale

    Item {
        width: p.largeur + 52; height: p.haut + p.hauteur
        scale: p.echelle; transformOrigin: Item.TopLeft

        VerreApple {
            id: verre
            x: parent.width / 2; y: p.hautPilule
            largeur: p.largeur; hauteur: p.hauteur; ecart: 13
            t: Math.min(1, p.lanceur.avancement / .92)
        }

        // La pilule reste là : Ile.qml cache la sienne pendant que le lanceur est ouvert
        Loader {
            anchors.horizontalCenter: parent.horizontalCenter
            width: p.lanceur.largeurPilule / p.echelle; height: p.hautPilule
            active: width > 0
            enabled: false
            sourceComponent: IleApple { variante: Reglages.val("ILE_APPLE_VARIANTE", ""); page: ""; largeurMax: 800; hauteurRepos: height; agrandie: false }
        }

        Item {
            x: 26; y: p.haut; width: p.largeur; height: p.hauteur
            opacity: verre.arrivee; scale: verre.part; transformOrigin: Item.Top
            MouseArea { anchors.fill: parent }           // un clic sur le verre ne ferme pas le lanceur

            // ── Saisie ──
            Ico { x: p.axe - width / 2; y: 9; height: 46; nom: "search"; taille: 23; color: verre.doux }
            Rectangle { x: p.textes - 4; y: 19; width: 2; height: 26; radius: 1; color: p.accent; visible: p.lanceur.actif && p.champ?.text === "" }      // devant l'invite, pas dessus
            Item { id: saisie; x: p.textes; y: 9; width: piste.x - x - 14; height: 46 }

            // ── Espaces : une piste, un curseur de verre ──
            Rectangle {
                id: piste
                objectName: "nc-lanceur-onglets"
                anchors.right: parent.right; anchors.rightMargin: 14
                y: 17; width: noms.width + 6; height: 30; radius: 15
                color: Qt.alpha(verre.sombre ? "white" : p.encre, .08)
                Rectangle {
                    readonly property Item cible: { noms.children.length; return onglets.count ? onglets.itemAt(Math.max(0, p.lanceur.espaces.indexOf(p.lanceur.espace))) : null }
                    x: 3 + (cible?.x ?? 0); y: 3; width: cible?.width ?? 0; height: 24; radius: 12
                    color: Qt.alpha(verre.sombre ? "white" : PetalePanneaux.papier, verre.sombre ? .20 : .85)
                    Behavior on x { enabled: p.lanceur.anime && p.lanceur.avancement === 1; Glisse {} }
                    Behavior on width { enabled: p.lanceur.anime && p.lanceur.avancement === 1; Glisse {} }
                }
                Row {
                    id: noms
                    x: 3; height: 30
                    Repeater {
                        id: onglets
                        model: p.lanceur.espaces
                        Item {
                            id: onglet
                            required property string modelData
                            readonly property bool actif: modelData === p.lanceur.espace
                            objectName: "nc-lanceur-onglet-" + modelData
                            width: Math.round(nomOnglet.implicitWidth) + 24; height: 30
                            Mot { id: nomOnglet; anchors.centerIn: parent; text: p.nomEspace(onglet.modelData); font.pixelSize: 12; font.weight: Font.DemiBold
                                  color: onglet.actif || zoneOnglet.containsMouse ? p.encre : verre.doux }
                            MouseArea { id: zoneOnglet; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                        }
                    }
                }
            }

            // ── Rien trouvé : la même plaque, courte, avec quoi faire ensuite ──
            Column {
                visible: p.rien
                x: p.textes; y: p.tete + 2; width: p.largeur - x - 26; spacing: 3
                Mot { width: parent.width; font.pixelSize: 18; font.weight: Font.DemiBold
                      text: Reglages.t("Aucun résultat pour «\u00a0", "No results for “") + p.lanceur.q + Reglages.t("\u00a0»", "”") }
                Mot { width: parent.width; font.pixelSize: 13; color: verre.doux
                      text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans les ", "Try another word, or press Tab to search ") + p.nomEspace(p.suivant).toLowerCase() + "." }
            }

            // ── La réponse de l'aide, avant les résultats ──
            Item {
                objectName: "nc-spotlight-reponse"
                visible: p.lanceur.reponse !== ""
                y: p.tete; width: p.largeur; height: p.hauteurReponse
                Ico { x: p.axe - width / 2; y: 2; nom: "menu_book"; taille: 20; color: p.accent }
                Mot { x: p.textes; y: 2; width: p.largeur - x - 26; text: p.lanceur.titreReponse; font.pixelSize: 13; font.weight: Font.DemiBold; color: verre.doux }
                Flickable {
                    x: p.textes; y: 24; width: p.largeur - x - 26; height: p.hauteurReponse - 36
                    contentHeight: texteReponse.implicitHeight; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; font.pixelSize: 14; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.15 }
                }
            }

            // ── Les résultats ──
            Item {
                y: p.tete + p.hauteurReponse; width: p.largeur; height: Math.max(0, p.hauteur - y - 6)
                clip: p.nombre > p.rangs || p.hauteur !== p.hauteurPlaque
                visible: p.nombre > 0
                MouseArea {                      // la molette, quand la liste déborde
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
                Repeater {                       // la plaque du choix ; refaite avec les résultats : elle ne glisse qu'au clavier et à la souris
                    model: [p.lanceur.resultats]
                    Rectangle {
                        x: 10; y: p.milieu(p.lanceur.sel, p.lanceur.sel) - p.grand / 2
                        width: p.largeur - 20; height: p.grand; radius: 17
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.alpha(verre.choix, verre.choix.a * 1.25) }
                            GradientStop { position: 1; color: Qt.alpha(verre.choix, verre.choix.a * .75) }
                        }
                        Behavior on y { enabled: p.lanceur.anime; Glisse {} }
                        Rectangle { anchors.fill: parent; radius: 17; color: Qt.alpha(p.danger, .20); visible: p.lanceur.confirmer >= 0 }
                    }
                }
                Repeater {
                    model: p.lanceur.resultats
                    Item {
                        id: rangee
                        required property var modelData
                        required property int index
                        readonly property int loin: Math.abs(index - p.lanceur.sel)
                        readonly property bool choisi: loin === 0
                        readonly property bool confirme: index === p.lanceur.confirmer
                        readonly property string consigne: p.consigne(modelData)
                        // Le grossissement, seule valeur animée : 1 le choisi, .71 ses voisins, .57 les autres
                        property real loupe: loin === 0 ? 1 : loin === 1 ? .71 : .57
                        Behavior on loupe { enabled: p.lanceur.anime; Glisse {} }
                        readonly property real ouvert: Math.max(0, (loupe - .71) / .29)
                        y: p.milieu(index, p.lanceur.sel); width: p.largeur
                        Behavior on y { enabled: p.lanceur.anime; Glisse {} }
                        opacity: index >= p.premier && index < p.premier + p.rangs ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { enabled: p.lanceur.anime; Glisse {} }

                        LanceurZone { id: zone; x: 10; y: -height / 2; width: p.largeur - 20; height: rangee.choisi ? p.grand : p.petit; lanceur: p.lanceur; rang: rangee.index }

                        Item {                   // dessinée en grand, montrée à la taille de la loupe
                            x: p.axe - 25; y: -25; width: 50; height: 50
                            scale: rangee.loupe
                            Image {
                                id: icone
                                anchors.fill: parent
                                source: (rangee.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (rangee.modelData.icone || "")
                                sourceSize: Qt.size(100, 100); mipmap: true; visible: status === Image.Ready
                            }
                            Rectangle {          // une action n'a pas d'icône d'appli : son dessin sur une tuile
                                anchors.fill: parent; radius: 12
                                visible: !icone.visible && !rangee.modelData.emoji
                                gradient: Gradient {
                                    GradientStop { position: 0; color: Qt.tint(PetalePanneaux.fondDoux, Qt.alpha(p.encre, .42)) }
                                    GradientStop { position: 1; color: Qt.tint(PetalePanneaux.fondDoux, Qt.alpha(p.encre, .20)) }
                                }
                                Rectangle {
                                    anchors.fill: parent; radius: 12; opacity: rangee.ouvert
                                    gradient: Gradient {
                                        GradientStop { position: 0; color: Qt.tint(PetalePanneaux.bleuApple, Qt.alpha("white", .22)) }
                                        GradientStop { position: 1; color: PetalePanneaux.bleuApple }
                                    }
                                }
                                Ico { anchors.centerIn: parent; nom: rangee.modelData.glyphe || "search"; taille: 30; renderType: Text.QtRendering; style: Text.Outline; styleColor: color      // sinon la jointure de ses formes se voit
                                      color: rangee.choisi && PetalePanneaux.couleursFond ? PetalePanneaux.surAccent : verre.sombre || rangee.choisi ? "white" : p.encre }
                            }
                            Mot { objectName: "nc-spotlight-emoji"; anchors.centerIn: parent; visible: !!rangee.modelData.emoji; text: rangee.modelData.emoji || ""; font.pixelSize: 42 }
                        }

                        // Le nom : petit et seul sur sa ligne, puis grand au-dessus de sa description
                        Mot {
                            x: p.textes; y: -height / 2 - 11 * rangee.ouvert; width: Math.max(0, aDroite.x - x - 16); height: 24
                            opacity: 1 - rangee.ouvert * 1.6; visible: opacity > 0
                            scale: (rangee.loupe < .71 ? .94 + .06 * (rangee.loupe - .57) / .14 : 1) + .4 * rangee.ouvert; transformOrigin: Item.Left
                            text: rangee.modelData.titre; font.weight: Font.Medium
                        }
                        Mot {
                            id: aDroite
                            anchors.right: parent.right; anchors.rightMargin: 26; y: -height / 2; height: 24
                            width: Math.min(implicitWidth, 230)
                            opacity: 1 - rangee.ouvert * 1.6; visible: opacity > 0
                            text: rangee.modelData.sous || ""; font.pixelSize: 13; color: verre.doux; horizontalAlignment: Text.AlignRight
                        }
                        Item {
                            x: p.textes; y: -p.grand / 2; width: (actions.visible ? actions.x : touche.x) - x - 16; height: p.grand
                            opacity: (rangee.ouvert - .3) / .7; visible: opacity > 0
                            Mot {
                                objectName: rangee.confirme ? "nc-spotlight-confirmation" : ""
                                y: rangee.confirme ? 0 : (rangee.modelData.sous ? 13 : 23) + 9 * (1 - rangee.ouvert); width: parent.width; height: rangee.confirme ? p.grand : 28
                                scale: .72 + .28 * rangee.ouvert; transformOrigin: Item.Left
                                text: rangee.confirme ? rangee.modelData.suppr.libelle : rangee.modelData.titre
                                font.pixelSize: rangee.confirme ? 16 : 21; font.weight: Font.DemiBold; font.letterSpacing: -.25
                                wrapMode: rangee.confirme ? Text.Wrap : Text.NoWrap; maximumLineCount: rangee.confirme ? 2 : 1
                            }
                            Mot { visible: !rangee.confirme; y: 41; width: parent.width; height: 20; font.pixelSize: 13; color: p.vif; text: rangee.modelData.sous || "" }
                        }
                        Item {
                            id: touche
                            anchors.right: parent.right; anchors.rightMargin: 26 + (moins.visible ? 34 : 0)
                            y: -12; width: rangee.consigne ? aide.width : 20; height: 24
                            opacity: rangee.confirme ? 0 : (rangee.ouvert - .3) / .7; visible: opacity > 0
                            Mot { id: aide; width: Math.min(implicitWidth, 190); height: 24; text: rangee.consigne; font.pixelSize: 12; color: p.vif }
                            Ico { visible: !rangee.consigne; anchors.centerIn: parent; nom: "keyboard_return"; taille: 20; color: p.vif }
                        }
                        Rectangle {              // la suppression à la souris, sur les résultats qui en ont une
                            id: moins
                            objectName: "nc-spotlight-moins"
                            visible: !!rangee.modelData.suppr && !rangee.confirme && (rangee.choisi || zone.containsMouse || zoneMoins.containsMouse)
                            anchors.right: parent.right; anchors.rightMargin: 24
                            y: -13; width: 26; height: 26; radius: 13
                            color: zoneMoins.containsMouse ? p.danger : verre.choix
                            Ico { anchors.centerIn: parent; nom: "delete"; taille: 16; color: zoneMoins.containsMouse ? PetalePanneaux.papier : p.vif }
                            MouseArea { id: zoneMoins; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(rangee.index) }
                        }
                        Row {
                            id: actions
                            visible: rangee.confirme
                            anchors.right: parent.right; anchors.rightMargin: 24; y: -15; spacing: 8
                            Bouton { texte: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                            Bouton { texte: Reglages.t("Supprimer", "Delete"); plein: true; onClic: p.lanceur.valider(rangee.index, false) }
                        }
                    }
                }
            }
        }
    }

    // Ce qui reste de l'ancien lanceur Apple dans Recherche.qml : sa plaque claire, et l'encre foncée du champ qui allait avec
    Binding { target: Array.from(p.lanceur.children).find(x => x.objectName === "nc-spotlight-aluminium") ?? null; property: "visible"; value: false }
    readonly property Item champ: saisie.children[0] ?? null
    Binding { target: p.champ; property: "color"; value: p.encre }
    Binding { target: p.champ; property: "selectionColor"; value: Qt.alpha(p.accent, .45) }
    Binding { target: p.champ; property: "selectedTextColor"; value: p.encre }
}
