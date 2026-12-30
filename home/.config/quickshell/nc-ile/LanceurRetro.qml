// Lanceur du thème Rétro terminal, « La carte perforée » : la carte sort de la pilule élargie, un champ par résultat, son nom percé
// lettre par lettre dans le vrai code des cartes. La tête de lecture glisse sur le champ choisi et éclaire ses trous.
// Dessin seulement : résultats, choix, clavier et actions viennent de Recherche.qml (lanceur).
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg
import "DessinRetro.js" as Retro

Item {
    id: p
    required property var lanceur

    // ── Ce que lit Recherche.qml : 680 × 314 avec les ombres, moins sur un petit écran ──
    readonly property int largeurVoulue: Math.ceil(680 * echelle)
    readonly property int hauteurVoulue: Math.ceil(314 * echelle)
    readonly property real echelle: Math.min(1, (lanceur.place.width - 12) / 680, lanceur.place.height / 314)
    readonly property Item placeChamp: saisie
    readonly property font policeChamp: Qt.font({ family: police, weight: Font.DemiBold, pixelSize: 18 })
    readonly property color encreInvite: PetalePanneaux.secondaire
    readonly property Component curseur: Item {      // le pavé des terminaux ; un simple trait sous l'invite
        width: 10; visible: p.lanceur.actif
        Rectangle { y: p.lanceur.q === "" ? parent.height - 3 : 1; width: 10; height: p.lanceur.q === "" ? 2 : parent.height - 2; color: PetalePanneaux.accent }
    }

    readonly property var t: Retro.encres(PetalePanneaux)
    readonly property string police: PetalePanneaux.mono
    readonly property real finesse: (QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio) * echelle

    // ── La carte : cinq champs de quinze colonnes ; le nom y est imprimé au pas des trous ──
    readonly property int hauteurCarte: 254
    readonly property real pas: Math.min(8.4, chasse.advanceWidth("0"))
    readonly property real champ: 15 * pas
    readonly property real bord: (680 - 5 * champ) / 2
    FontMetrics { id: chasse; font.family: p.police; font.weight: Font.DemiBold; font.pixelSize: 14 }

    readonly property int nombre: lanceur.resultats.length
    readonly property bool lecture: lanceur.reponse !== ""       // la réponse de l'aide prend les trois premiers champs
    readonly property int debut: lecture ? 3 : 0
    readonly property int rangs: 5 - debut
    property int premier: 0                  // plus de résultats que de champs : la carte glisse sous la tête
    function cadrer() { premier = Math.max(0, Math.min(Math.max(lanceur.sel - rangs + 1, Math.min(premier, lanceur.sel)), nombre - rangs)) }
    // Neuf champs suffisent : celui qui sort d'un côté resert de l'autre, rien n'est créé en route
    readonly property int champs: 9
    function resultat(i) { return i + champs * Math.round((premier + 2 - i) / champs) }
    onNombreChanged: cadrer()
    onRangsChanged: cadrer()
    Connections { target: p.lanceur; function onSelChanged() { p.cadrer() } }
    readonly property int rang: nombre > 0 ? debut + Math.max(0, Math.min(rangs - 1, lanceur.sel - premier)) : 0
    readonly property var choisi: lanceur.resultats[lanceur.sel] ?? null
    readonly property bool confirme: lanceur.confirmer >= 0 && lanceur.confirmer === lanceur.sel && !!choisi?.suppr

    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }
    // Ce que font les touches, d'après l'aide du résultat (« ↵ l'ouvrir · Suppr la supprimer ») : [touche, action]
    readonly property var consigne: {
        const entree = Reglages.t("Entrée", "Enter")
        if (!choisi) return []
        if (!choisi.aide || choisi.aide === "↵") return [[entree, (lanceur.espace === "actions" ? Reglages.t("valide ", "runs ") : Reglages.t("ouvre ", "opens ")) + choisi.titre]]
        const coupe = choisi.titre.length > 13      // trop long pour son champ : le nom entier est ici
        return (coupe ? [["", choisi.titre]] : []).concat(choisi.aide.split(" · ").slice(0, coupe ? 2 : 3).map(x => {
            const m = /^(Ctrl ↵|↵|Suppr|Del|Alt P)(?: (.*))?$/.exec(x.trim())
            return m ? [m[1].replace("↵", entree), m[2] || Reglages.t("ouvre", "opens")] : ["", x]
        }))
    }
    property bool rien: false                // « Rien pour… » : seulement si ça dure (une recherche de fichiers prend un instant)
    readonly property bool plein: nombre > 0 || lecture
    onPleinChanged: if (plein) rien = false
    Connections { target: p.lanceur; function onQChanged() { if (p.lanceur.q === "") p.rien = false } }
    Timer { interval: 250; running: !p.plein && !p.rien && p.lanceur.q !== ""; onTriggered: p.rien = true }

    // ── Mouvement : la pilule s’élargit, la carte en sort, la tête la suit et s’allume ; à rebours à la fermeture ──
    function phase(v, de, a) { const x = Math.max(0, Math.min(1, (v - de) / (a - de))); return x * x * (3 - 2 * x) }
    readonly property real ouvert: phase(lanceur.avancement, 0, .24)
    readonly property real tete: phase(lanceur.avancement, .22, .38)
    readonly property real sortie: phase(lanceur.avancement, .2, .66)
    readonly property real descente: phase(lanceur.avancement, .32, .74)
    readonly property real lumiere: phase(lanceur.avancement, .64, .88)
    component Glisse: NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    property real decalage: 0                // au repos, tout tombe juste sur les pixels de l'écran
    Component.onCompleted: {
        const y = p.mapToItem(null, 0, 0).y * finesse / echelle
        decalage = (Math.round(y) - y) * echelle / finesse
        cadrer()
    }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: p.police; font.pixelSize: 12; font.weight: Font.Medium
        color: p.t.encre2; elide: Text.ElideRight
    }
    // Une planche gravée une seule fois, à la finesse de l'écran : elle ne fait que bouger
    component Planche: Image {
        property real l: 0
        property real h: 0
        width: Math.ceil(l * p.finesse) / p.finesse; height: Math.ceil(h * p.finesse) / p.finesse
        sourceSize: Qt.size(Math.round(width * p.finesse), Math.round(height * p.finesse))
    }
    component Bouton: Rectangle {
        id: bouton
        property string texte
        property color ton: p.t.encre
        signal clic()
        width: motBouton.implicitWidth + 16; height: 20
        color: zoneBouton.containsMouse ? ton : "transparent"; border.width: 1.5; border.color: ton
        Mot { id: motBouton; anchors.centerIn: parent; text: bouton.texte; font.weight: Font.Bold; color: zoneBouton.containsMouse ? p.t.pale : bouton.ton }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; onClicked: bouton.clic() }
    }

    component Etiquette: Rectangle { color: p.t.pale; border.width: 1; border.color: p.t.encre2 }     // un texte collé sur la carte

    // Un champ : icône, nom imprimé, nom percé, détail. Le même deux fois : sur le papier, et éclairé dans la tête de lecture.
    component Champ: Item {
        id: c
        property var donnee: null
        property bool lu: false
        readonly property var nom: { const l = Array.from((donnee?.titre || "").toUpperCase()); return l.length > 13 ? l.slice(0, 12).concat("…") : l }
        readonly property bool alerte: lu && p.confirme
        readonly property string vif: alerte ? p.t.rouge : p.t.phosphore
        readonly property int trouve: {      // où commence le mot tapé
            const net = s => s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toUpperCase()
            return p.lanceur.q === "" ? -1 : net(nom.join("")).indexOf(net(p.lanceur.q.trim()))
        }
        readonly property int long: trouve < 0 ? 0 : Math.min(p.lanceur.q.trim().length, nom.length - trouve)
        visible: donnee !== null
        width: p.champ; height: 230

        Image {
            id: icone
            x: p.pas; y: 9; width: 18; height: 18
            source: (c.donnee?.icone || "").toLowerCase().endsWith(".jxl") ? "" : (c.donnee?.icone || "")
            sourceSize: Qt.size(36, 36); visible: status === Image.Ready
        }
        Ico { x: p.pas; y: 9; width: 18; height: 18; visible: !icone.visible && !c.donnee?.emoji && !!c.donnee?.glyphe; nom: c.donnee?.glyphe || "search"; taille: 18; color: c.lu ? c.vif : p.t.encre }
        Text { objectName: "nc-spotlight-emoji"; textFormat: Text.PlainText; x: p.pas; y: 8; height: 20; visible: !!c.donnee?.emoji; text: c.donnee?.emoji || ""; font.pixelSize: 16; verticalAlignment: Text.AlignVCenter }
        Repeater {                           // le nom, en trois morceaux : avant, tapé, après
            model: 3
            Mot {
                required property int index
                readonly property int de: index === 0 ? 0 : index === 1 ? Math.max(0, c.trouve) : Math.max(0, c.trouve) + c.long
                x: p.pas * (1 + de); y: 30
                text: c.nom.slice(de, index === 0 ? Math.max(0, c.trouve) : index === 1 ? de + c.long : undefined).join("")
                font.pixelSize: 14; font.weight: index === 1 ? Font.Bold : Font.DemiBold; elide: Text.ElideNone
                color: index === 1 ? (c.lu ? c.vif : p.t.tape) : c.lu ? p.t.jour : p.t.encre
            }
        }
        Planche {
            y: 52; l: p.champ; h: 142
            source: {
                const places = [], net = v => Math.round(v * p.finesse) / p.finesse       // au pixel de l'écran : des trous nets
                c.nom.forEach((x, i) => { for (const ligne of Retro.trous(x)) places.push([net((i + 1.5) * p.pas - 2.5), net(3.5 + ligne * 11.5)]) })
                const perce = (bord, fond, opacite, bas) => `<path d="${places.map(([x, y]) => `M${(x - bord).toFixed(3)} ${(y - bord + (bas || 0)).toFixed(3)}h${net(5) + 2 * bord}v${net(9) + 2 * bord}h${-net(5) - 2 * bord}z`).join("")}" fill="${fond}" fill-opacity="${opacite}"/>`
                return !places.length ? "" : Svg.image(width, height, c.lu
                    ? perce(3.4, c.vif, .06) + perce(2.2, c.vif, .1) + perce(1.1, c.vif, .22) + perce(0, Svg.mel(p.t.jour, .5, c.vif), 1)
                    : perce(0, "#ffffff", .55, 1) + perce(0, p.t.trou, 1))
            }
        }
        Mot { x: p.pas; y: 196; width: p.champ - p.pas - 2; text: c.donnee?.sous || ""; color: c.lu ? p.t.jour : p.t.encre2
              wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 15 }
    }

    Item {
        y: p.decalage; width: 680; height: 314
        scale: p.echelle; transformOrigin: Item.TopLeft

        // ── La carte, qui sort de sous la pilule élargie ──
        Item {
            y: 34; width: 680; height: 280
            clip: true
            visible: p.sortie > 0

            Item {
                id: carte
                y: 9 - (1 - p.sortie) * (p.hauteurCarte + 20)
                width: 680; height: p.hauteurCarte

                Planche {
                    l: 680; h: p.hauteurCarte + 16; asynchronous: true
                    source: {
                        const h = p.hauteurCarte, forme = `M20 0H638L666 31V${h - 6}q0 6 -6 6H20q-6 0 -6 -6V6q0 -6 6 -6Z`
                        let s = Svg.ombre(16, 6, 648, h - 2, 6, 10, 1) + Svg.degrade("p", [[0, Svg.mel(p.t.pale, .86, "#ffffff")], [.5, p.t.pale], [1, Svg.mel(p.t.pale, .93, "#000000")]], 0, 0, 0, h)
                            + `<path d="${forme}" transform="translate(0 1.500)" fill="${Svg.mel(p.t.pale, .7, "#000000")}"/><path d="${forme}" fill="url(#p)"/><path fill="none" stroke="${p.t.nuit}" stroke-opacity=".2" d="`
                        for (let i = 1; i < 5; i++) s += `M${p.bord + i * p.champ} 12V${h - 30}`
                        s += `M${p.bord} ${h - 24.5}H${680 - p.bord}"/><path fill="none" stroke="${p.t.nuit}" stroke-opacity=".17" stroke-width="1.4" stroke-dasharray="3 ${(p.pas - 3).toFixed(3)}" d="`     // les places non percées
                        for (let i = 2; i < 12; i++) s += `M${(p.bord + p.pas / 2 - 1.5).toFixed(2)} ${60 + i * 11.5}H${680 - p.bord}`
                        return Svg.image(width, height, s + '"/>')
                    }
                }
                MouseArea { x: 14; width: 652; height: parent.height }      // un clic sur la carte ne ferme pas le lanceur
                Item {
                    id: fente                // les champs visibles ; les autres attendent de chaque côté
                    x: p.bord + p.debut * p.champ; width: p.rangs * p.champ; height: 230
                    clip: true
                    Item {
                        id: bande
                        x: -p.premier * p.champ
                        Behavior on x { enabled: p.lanceur.anime; Glisse {} }
                        Repeater {
                            model: p.champs
                            Champ {
                                required property int index
                                readonly property int rang: p.resultat(index)
                                x: rang * p.champ; donnee: p.lanceur.resultats[rang] ?? null
                            }
                        }
                    }
                }

                // Rien trouvé : la carte est vierge, seul le mot tapé est percé (dans la tête)
                Etiquette {
                    visible: p.rien
                    x: p.bord + p.champ + 12; y: 88; width: 4 * p.champ - 12; height: 58
                    Mot { x: 12; y: 9; width: parent.width - 24; text: Reglages.t("Rien pour «\u00a0", "Nothing for “").toUpperCase() + p.lanceur.q.toUpperCase() + Reglages.t("\u00a0»", "”"); font.pixelSize: 15; font.weight: Font.Bold; color: p.t.encre }
                    Mot { x: 12; y: 31; width: parent.width - 24
                          text: Reglages.t("Essaie un autre mot, ou Tab pour chercher dans les ", "Try another word, or press Tab to search ") + p.nomEspace(p.suivant).toLowerCase() + "." }
                }

                Etiquette {                  // la réponse de l'aide
                    visible: p.lecture
                    x: p.bord; y: 10; width: 3 * p.champ - 10; height: 214
                    Mot { objectName: "nc-spotlight-reponse"; x: 12; y: 9; width: parent.width - 24; text: p.lanceur.titreReponse; font.pixelSize: 14; font.weight: Font.Bold; color: p.t.encre }
                    Flickable {
                        x: 12; y: 32; width: parent.width - 24; height: 174
                        contentHeight: texteReponse.implicitHeight; clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        Mot { id: texteReponse; width: parent.width; text: p.lanceur.reponse; font.pixelSize: 13; color: p.t.encre; wrapMode: Text.Wrap; elide: Text.ElideNone; lineHeight: 1.1 }
                    }
                }

                // Le bas de la carte : ce que font les touches, le nombre de résultats
                Item {
                    x: p.bord + p.pas; y: p.hauteurCarte - 23; width: 680 - 2 * p.bord - p.pas; height: 20
                    visible: p.nombre > 0
                    Row {
                        spacing: 10
                        Mot { objectName: "nc-spotlight-confirmation"; visible: p.confirme; y: 2; width: Math.min(implicitWidth, 350); text: p.confirme ? p.choisi.suppr.libelle : ""; color: p.t.alerte; font.weight: Font.Bold }
                        Bouton { visible: p.confirme; texte: Reglages.t("Supprimer", "Delete"); ton: p.t.alerte; onClic: p.lanceur.valider(p.lanceur.confirmer, false) }
                        Bouton { visible: p.confirme; texte: Reglages.t("Annuler", "Cancel"); onClic: p.lanceur.echap() }
                        Repeater {
                            model: p.confirme ? [] : p.consigne
                            Row {
                                required property var modelData
                                y: 2; spacing: 7
                                Mot { visible: text !== ""; text: modelData[0]; font.weight: Font.Bold; color: p.t.encre }
                                Mot { width: Math.min(implicitWidth, modelData[0] === "" ? 190 : 330); text: modelData[1] }
                            }
                        }
                    }
                    Mot { objectName: "nc-lanceur-compteur"; anchors.right: parent.right; y: 2; text: p.nombre + (p.nombre > 1 ? Reglages.t(" résultats", " results") : Reglages.t(" résultat", " result")) }
                }
            }
        }

        // ── Le lecteur : la pilule élargie, le même double cadre qu'elle ──
        Rectangle {
            id: lecteur
            readonly property real depart: p.lanceur.largeurPilule / p.echelle
            x: 340 - width / 2; width: depart + (672 - depart) * p.ouvert
            height: p.lanceur.hauteurPilule / p.echelle * (1 - p.ouvert) + 36 * p.ouvert
            radius: Math.min(15.5, height / 2); color: p.t.coque; border.width: 1; border.color: p.t.filet
            Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 11; color: PetalePanneaux.papier; border.width: 1; border.color: p.t.filet }
        }

        // ── La tête de lecture : d'un seul tenant avec lui, elle glisse d'un champ à l'autre ──
        Item {
            y: 34; width: 680; height: 280
            clip: true
            visible: p.descente > 0
            Item {
                id: lunette
                property real place: p.rang * p.champ
                Behavior on place { enabled: p.lanceur.anime; Glisse {} }
                x: p.bord + place; y: -(1 - p.descente) * 250

                Planche {
                    x: -20; l: p.champ + 40; h: 254; asynchronous: true
                    source: {
                        const d = p.champ + 22, b = 242       // bord droit et bas ; congés de 5 vers le lecteur
                        return Svg.image(width, height, Svg.ombre(17, 14, d - 20, b - 14, 10, 8, .8)
                            + `<path d="M9 0H${d + 5}V1.500a5 5 0 0 0 -5 5V${b - 11}a11 11 0 0 1 -11 11H${14 + 11}a11 11 0 0 1 -11 -11V6.500a5 5 0 0 0 -5 -5Z" fill="${p.t.coque}"/>`
                            + `<path d="M${d + 5} 1.500a5 5 0 0 0 -5 5V${b - 11}a11 11 0 0 1 -11 11H25a11 11 0 0 1 -11 -11V6.500a5 5 0 0 0 -5 -5" fill="none" stroke="${p.t.filet}"/>`
                            + `<rect x="18.500" y="6.500" width="${d - 23}" height="${b - 11}" rx="7.500" fill="${p.t.nuit}" stroke="${p.t.filet}"/>`)
                    }
                }
                Item {
                    x: -1; y: 7; width: p.champ - 2; height: 234
                    clip: true
                    opacity: p.lumiere
                    Planche {                // la lampe
                        l: p.champ + 2; h: 234; asynchronous: true
                        source: Svg.image(width, height, `<radialGradient id="r" gradientUnits="userSpaceOnUse" cx="${width / 2 - 8}" cy="108" r="140"><stop stop-color="${p.confirme ? p.t.rouge : p.t.phosphore}" stop-opacity=".26"/><stop offset="1" stop-color="${p.confirme ? p.t.rouge : p.t.phosphore}" stop-opacity="0"/></radialGradient><rect width="${width}" height="${height}" fill="url(#r)"/>`)
                    }
                    Item {                   // les mêmes champs, éclairés, exactement au-dessus de ceux du papier
                        x: 1 - lunette.place + p.debut * p.champ + bande.x; y: 2
                        Repeater {
                            model: p.champs
                            Champ {
                                required property int index
                                readonly property int rang: p.resultat(index)
                                x: rang * p.champ; lu: true
                                donnee: p.lanceur.resultats[rang] ?? (rang === 0 && !p.lecture && p.lanceur.q !== "" ? { titre: p.lanceur.q } : null)
                            }
                        }
                    }
                }
            }
        }

        // ── La saisie et les espaces ──
        Item {
            width: 680; height: 36
            opacity: p.tete
            Ico { x: 17; y: 9; width: 18; height: 18; nom: "search"; taille: 18; color: PetalePanneaux.accent }
            Item { id: saisie; x: 44; y: 3; width: 330; height: 30 }
            Row {
                objectName: "nc-lanceur-onglets"
                anchors.right: parent.right; anchors.rightMargin: 22; y: 10; spacing: 20
                Repeater {
                    model: p.lanceur.espaces
                    Mot {
                        id: onglet
                        required property string modelData
                        readonly property bool actif: modelData === p.lanceur.espace
                        objectName: "nc-lanceur-onglet-" + modelData
                        text: p.nomEspace(modelData).toUpperCase(); font.weight: actif ? Font.Bold : Font.Medium
                        color: actif || zoneOnglet.containsMouse ? PetalePanneaux.encre : PetalePanneaux.secondaire
                        Rectangle { visible: onglet.actif; y: 17; width: parent.width; height: 1.5; color: PetalePanneaux.accent }
                        MouseArea { id: zoneOnglet; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; onClicked: p.lanceur.changerEspace(onglet.modelData) }
                    }
                }
            }
        }

        // ── La souris : un champ, sa suppression, et la molette d'un champ à l'autre ──
        Item {
            x: fente.x; y: 44; width: fente.width; height: 226
            clip: true
            Repeater {
                model: p.champs
                Item {
                    id: prise
                    required property int index
                    readonly property int rang: p.resultat(index)
                    readonly property var donnee: p.lanceur.resultats[rang] ?? null
                    readonly property bool voulu: rang === p.lanceur.sel
                    x: rang * p.champ + bande.x; width: p.champ; height: 226
                    visible: donnee !== null
                    LanceurZone { id: zone; anchors.fill: parent; lanceur: p.lanceur; rang: prise.rang }
                    Rectangle {
                        objectName: "nc-spotlight-moins"
                        visible: !!prise.donnee?.suppr && !(prise.voulu && p.confirme) && (prise.voulu || zone.containsMouse || zoneMoins.containsMouse)
                        opacity: p.lumiere
                        x: p.champ - 26; y: 7; width: 22; height: 22
                        color: zoneMoins.containsMouse ? (prise.voulu ? p.t.rouge : p.t.alerte) : "transparent"
                        border.width: 1; border.color: prise.voulu ? p.t.rouge : p.t.alerte
                        Ico { anchors.centerIn: parent; nom: "delete"; taille: 14; color: zoneMoins.containsMouse ? (prise.voulu ? p.t.nuit : p.t.pale) : parent.border.color }
                        MouseArea { id: zoneMoins; anchors.fill: parent; hoverEnabled: true; onClicked: p.lanceur.demanderSuppr(prise.rang) }
                    }
                }
            }
        }
        MouseArea {
            property real cumul: 0
            x: 14; y: 44; width: 652; height: p.hauteurCarte; acceptedButtons: Qt.NoButton
            enabled: !p.lecture
            onWheel: e => {
                cumul += e.angleDelta.y
                const crans = Math.trunc(cumul / 120)
                cumul -= crans * 120
                p.lanceur.sel = Math.max(0, Math.min(p.nombre - 1, p.lanceur.sel - crans))
            }
        }
    }
}
