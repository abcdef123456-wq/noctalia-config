// Ce que partagent les lanceurs des thèmes Noctalia et Noir pur : quels rangs se montrent, le défilement, ce qui se passe
// quand il n'y a rien, et le temps de l'ouverture. Aucun dessin ici ; les résultats et le choix viennent de Recherche.qml.
import QtQuick

Item {
    id: base
    required property var lanceur

    // ── Donné par le thème ──
    property int largeur                         // du panneau
    property int tete                            // hauteur de la ligne de saisie
    property int ligne                           // hauteur d'un résultat
    property int bas                             // sous le dernier résultat
    property int autourX                         // ce que l'ombre ajoute au panneau
    property int autourY
    property int hauteurRien                     // la place de « Rien pour… »
    property int texteReponse                    // hauteur du texte de l'aide, marges comprises

    readonly property int largeurVoulue: Math.ceil((largeur + autourX) * echelle)
    readonly property int hauteurVoulue: Math.ceil((hauteurPanneau + autourY) * echelle)

    // ── Taille : celle du thème, moins sur un petit écran ──
    readonly property real echelle: Math.min(1, (lanceur.place.width - 12) / (largeur + autourX), lanceur.place.height / (tete + 5 * ligne + bas + autourY))
    readonly property real place: lanceur.place.height / echelle - tete - bas - autourY
    readonly property int hauteurReponse: lanceur.reponse === "" ? 0 : Math.min(texteReponse, Math.max(90, place - Math.min(3, nombre) * ligne))
    readonly property int rangs: Math.min(nombre, Math.max(5, lanceur.nbResultats), Math.floor((place - hauteurReponse) / ligne))
    property int hauteurListe: 0                 // sous la saisie ; 0 : rien à montrer
    readonly property int hauteurPanneau: tete + hauteurListe
    property real hauteur: hauteurPanneau
    Behavior on hauteur { enabled: base.pose; Glisse {} }

    // ── Résultats ──
    readonly property int nombre: lanceur.resultats.length
    property int premier: 0                      // premier résultat montré, quand tous ne tiennent pas
    property real defile: premier
    Behavior on defile { enabled: base.pose; Glisse {} }
    function cadrer() {
        premier = Math.max(0, Math.min(nombre - rangs, Math.max(lanceur.sel - rangs + 1, Math.min(premier, lanceur.sel))))
    }
    onRangsChanged: cadrer()
    onNombreChanged: cadrer()
    readonly property string suivant: lanceur.espaces[(lanceur.espaces.indexOf(lanceur.espace) + 1) % lanceur.espaces.length]
    function nomEspace(e) {
        return e === "applis" ? Reglages.t("Applis", "Apps") : e === "fichiers" ? Reglages.t("Fichiers", "Files") : Reglages.t("Actions", "Actions")
    }
    readonly property string phraseRien: Reglages.t("Rien pour «\u00a0", "Nothing for “") + lanceur.q + Reglages.t("\u00a0»", "”")
    readonly property string conseilRien: Reglages.t("Tab cherche dans ", "Tab searches ") + (suivant === "fichiers" ? Reglages.t("tes fichiers.", "your files.")
        : suivant === "actions" ? Reglages.t("les actions.", "actions.") : Reglages.t("les applis.", "your apps."))
    // Ce que font les touches (« ↵ nouvelle · Ctrl ↵ y aller »), seulement quand Entrée ne fait pas qu'ouvrir
    function consigne(c) {
        const aide = (c.aide || "↵").split(" · ").map(x => x.trim()).filter(x => !x.startsWith("Alt P"))
        return aide.join("") === "↵" ? "" : aide.join(" · ")
    }

    // ── Le panneau suit ce qu'il y a à montrer, et revient à la seule saisie quand elle est vide ──
    readonly property bool plein: nombre > 0 || lanceur.reponse !== ""
    readonly property int hauteurPleine: hauteurReponse + rangs * ligne + bas
    property bool rien: false                    // « Rien pour… » : seulement si ça dure (une recherche de fichiers prend un instant)
    onPleinChanged: suivre()
    onHauteurPleineChanged: suivre()
    Component.onCompleted: { cadrer(); suivre() }
    function suivre() {
        if (plein) { rien = false; hauteurListe = hauteurPleine }
        else if (lanceur.q === "") { rien = false; hauteurListe = 0 }
    }
    Connections {
        target: base.lanceur
        function onSelChanged() { base.cadrer() }
        function onQChanged() { base.suivre() }
    }
    Timer { interval: 250; running: !base.plein && !base.rien && base.lanceur.q !== ""; onTriggered: { base.rien = true; base.hauteurListe = base.hauteurRien } }

    // ── Mouvement : l'ouverture suit t (340 ms), le choix suit « choix » ──
    component Glisse: NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
    function bout(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(v) { return 1 - Math.pow(1 - v, 3) }
    readonly property bool pose: lanceur.anime && lanceur.avancement === 1       // ouvert et posé : les changements glissent
    readonly property real t: Math.min(1, lanceur.avancement / .85)
    readonly property real ouvert: doux(bout(t, 0, .7))
    readonly property real enLargeur: 1 - (1 - lanceur.largeurPilule / echelle / largeur) * (1 - ouvert)
    readonly property real enHauteur: 1 - (1 - lanceur.hauteurPilule / echelle / hauteur) * (1 - ouvert)
    readonly property real retrait: largeur / 2 * (1 - enLargeur)                // le contenu suit les bords du panneau

    // Le milieu du choix : le résultat choisi, sinon où le thème le pose
    property real sansChoix
    property real choix: nombre > 0 ? tete + hauteurReponse + (lanceur.sel - premier + .5) * ligne : sansChoix
    Behavior on choix { enabled: base.pose; Glisse {} }
    readonly property real rangChoix: (choix - tete - hauteurReponse) / ligne - .5
    property real eclat: nombre > 0 ? 1 : 0
    Behavior on eclat { enabled: base.pose; Glisse {} }
    // L'opacité d'un résultat : à l'ouverture, une ligne après l'autre ; ensuite, selon la place qu'il a (le panneau grandit, la liste défile)
    function paru(rang) {
        return Math.min(bout(t, .22 + .06 * rang, .52 + .06 * rang), bout(hauteur - tete - hauteurReponse, rang * ligne + 14, (rang + 1) * ligne))
    }
}
