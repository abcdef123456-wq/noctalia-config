pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: panneaux
    readonly property bool roseAube: Couleurs.themeActif === "rose-aube"
    readonly property bool retro: Couleurs.themeActif === "retro"
    readonly property bool pluieVerte: Couleurs.themeActif === "pluie-verte"
    readonly property bool penombre: Couleurs.themeActif === "penombre"
    readonly property bool themePapier: Couleurs.themeActif === "papier"
    readonly property bool ocean: Couleurs.themeActif === "ocean"
    readonly property bool matrice: Couleurs.themeActif === "matrice"
    readonly property bool foret: Couleurs.themeActif === "everforest"
    readonly property bool cyberJaune: Couleurs.themeActif === "cyberjaune"
    readonly property bool neutre: Couleurs.themeActif === "clair-neutre"
    readonly property bool brut: Couleurs.themeActif === "brutaliste"
    readonly property bool kanagawa: Couleurs.themeActif === "kanagawa"
    readonly property bool gruvbox: Couleurs.themeActif === "gruvbox"
    readonly property bool dracula: Couleurs.themeActif === "dracula"
    readonly property bool catppuccin: Couleurs.themeActif === "catppuccin"
    readonly property bool nord: Couleurs.themeActif === "nord"
    readonly property bool oled: Couleurs.themeActif === "oled"
    readonly property bool apple: Couleurs.themeActif === "apple"
    readonly property bool noctalia: Couleurs.themeActif === "noctalia"
    readonly property bool couleursFond: noctalia || Couleurs.couleursFond
    readonly property bool vapeur: Couleurs.themeActif === "vaporwave"
    readonly property bool tokyo: Couleurs.themeActif === "tokyo"
    readonly property bool synthwave: Couleurs.themeActif === "synthwave"
    readonly property bool soleil: Couleurs.themeActif === "solarized-clair"
    // Présentations propres à un thème, une ligne par thème : le dessin du lanceur (Recherche.qml) et de la notification
    // (Banniere.qml) dans un fichier à part, chargé seulement pour lui. Fichier absent ou en erreur : le dessin commun.
    // barre : le dessin d'une pastille (PastilleBarre.qml) ; son nom donne aussi celui des autres dessins de la barre
    readonly property var presentations: ({
        "cyberjaune": { lanceur: "LanceurCyberjaune.qml", banniere: "BanniereCyberjaune.qml", barre: "BarreCyberjaune.qml" },
        "sakura": { lanceur: "LanceurSakura.qml", banniere: "BanniereSakura.qml", barre: "BarreSakura.qml" },
        "vaporwave": { lanceur: "LanceurVaporwave.qml", banniere: "BanniereVaporwave.qml", barre: "BarreVaporwave.qml" },
        "papier": { lanceur: "LanceurPapier.qml", banniere: "BannierePapier.qml", barre: "BarrePapier.qml" },
        "apple": { lanceur: "LanceurApple.qml", banniere: "BanniereApple.qml", barre: "BarreApple.qml" },
        "brutaliste": { lanceur: "LanceurBrutaliste.qml", banniere: "BanniereBrutaliste.qml", barre: "BarreBrutaliste.qml" },
        "catppuccin": { lanceur: "LanceurCatppuccin.qml", banniere: "BanniereCatppuccin.qml", barre: "BarreCatppuccin.qml" },
        "clair-neutre": { lanceur: "LanceurClairNeutre.qml", banniere: "BanniereClairNeutre.qml", barre: "BarreClairNeutre.qml" },
        "dracula": { lanceur: "LanceurDracula.qml", banniere: "BanniereDracula.qml", barre: "BarreDracula.qml" },
        "everforest": { lanceur: "LanceurEverforest.qml", banniere: "BanniereEverforest.qml", barre: "BarreEverforest.qml" },
        "gruvbox": { lanceur: "LanceurGruvbox.qml", banniere: "BanniereGruvbox.qml", barre: "BarreGruvbox.qml" },
        "kanagawa": { lanceur: "LanceurKanagawa.qml", banniere: "BanniereKanagawa.qml", barre: "BarreKanagawa.qml" },
        "matrice": { lanceur: "LanceurMatrice.qml", banniere: "BanniereMatrice.qml", barre: "BarreMatrice.qml" },
        "noctalia": { lanceur: "LanceurNoctalia.qml", banniere: "BanniereNoctalia.qml", barre: "BarreNoctalia.qml" },
        "nord": { lanceur: "LanceurNord.qml", banniere: "BanniereNord.qml", barre: "BarreNord.qml" },
        "ocean": { lanceur: "LanceurOcean.qml", banniere: "BanniereOcean.qml", barre: "BarreOcean.qml" },
        "oled": { lanceur: "LanceurOled.qml", banniere: "BanniereOled.qml", barre: "BarreOled.qml" },
        "pluie-verte": { lanceur: "LanceurPluieVerte.qml", banniere: "BannierePluieVerte.qml", barre: "BarrePluieVerte.qml" },
        "retro": { lanceur: "LanceurRetro.qml", banniere: "BanniereRetro.qml", barre: "BarreRetro.qml" },
        "rose-aube": { lanceur: "LanceurRoseAube.qml", banniere: "BanniereRoseAube.qml", barre: "BarreRoseAube.qml" },
        "solarized-clair": { lanceur: "LanceurSolarizedClair.qml", banniere: "BanniereSolarizedClair.qml", barre: "BarreSolarizedClair.qml" },
        "synthwave": { lanceur: "LanceurSynthwave.qml", banniere: "BanniereSynthwave.qml", barre: "BarreSynthwave.qml" },
        "tokyo": { lanceur: "LanceurTokyo.qml", banniere: "BanniereTokyo.qml", barre: "BarreTokyo.qml" }
    })
    readonly property string lanceurPropre: presentation("lanceur")
    readonly property string bannierePropre: presentation("banniere")
    property string enPanne: ""             // thème dont un dessin se lit mais ne se crée pas : dessin commun
    function presentation(genre) { return lisible(presentations[Couleurs.themeActif]?.[genre] ?? "") }
    function lisible(fichier) {
        return enPanne !== Couleurs.themeActif && fichier !== "" && Qt.createComponent(fichier).status === Component.Ready ? fichier : ""
    }
    // Dessins de la barre (DessinBarre.qml), tous facultatifs : BarreX, FondBarreX (toute la bande), BureauxX, HeureX, BatterieX
    readonly property var barrePropre: {
        const pastille = presentations[Couleurs.themeActif]?.barre ?? "", dessins = {}
        if (pastille !== "")
            for (const genre of ["Barre", "FondBarre", "Bureaux", "Heure", "Batterie"]) dessins[genre] = lisible(pastille.replace("Barre", genre))
        return dessins
    }
    readonly property bool angulaire: retro || pluieVerte || matrice || cyberJaune || brut || gruvbox
    readonly property bool paletteEtendue: roseAube || angulaire || penombre || themePapier || ocean || foret || neutre || kanagawa || dracula || catppuccin || nord || oled || apple || noctalia || vapeur || synthwave || tokyo || soleil
    readonly property bool actif: paletteEtendue || Couleurs.themeActif === "sakura"
    readonly property color fondLanceurBrut: Couleurs.couleursFond ? papier : "#252621"
    readonly property color fondAtelier: Couleurs.couleursFond ? papier : "#322a20"
    readonly property color fondCour: Couleurs.couleursFond ? papier : "#221c2c"
    readonly property color bleuApple: Couleurs.couleursFond ? accent : "#0a84ff"
    readonly property color indigoApple: Couleurs.couleursFond ? Couleurs.v("violet", sarcelle) : "#5e5ce6"
    readonly property color bleuSoleil: Couleurs.couleursFond ? accent : "#268bd2"
    // L'aluminium clair du lanceur contraste avec le verre graphite des autres panneaux.
    readonly property QtObject paletteLanceur: apple && !Couleurs.couleursFond ? lumiereApple : panneaux
    QtObject {
        id: lumiereApple
        readonly property color papier: "#e4e9f4"
        readonly property color rose: "#d0d9eb"
        readonly property color filet: "#8e98ac"
        readonly property color encre: "#192236"
        readonly property color secondaire: "#485468"
        readonly property color accent: "#245da5"
        readonly property color danger: "#8c3341"
    }
    // Noctalia suit déjà le fond ; le réglage applique la même palette aux autres thèmes.
    readonly property color papier: couleursFond ? Couleurs.v("fond", "#131318") : soleil ? "#fdf6e3" : synthwave ? "#241b2f" : tokyo ? "#1a1b26" : vapeur ? "#1a1033"
        : apple ? "#1c1c1e" : oled ? "#000000" : nord ? "#2e3440" : catppuccin ? "#1e1e2e" : dracula ? "#282a36" : gruvbox ? "#282828" : kanagawa ? "#162f32" : brut ? "#282922" : neutre ? "#fafbfc" : cyberJaune ? "#15150e" : foret ? "#242f2a" : matrice ? "#050b07" : ocean ? "#06192e" : themePapier ? "#F5EFE0" : penombre ? "#2a1917" : pluieVerte ? "#04100d" : retro ? "#0a0f0a" : roseAube ? "#fffaf3" : "#fff8f5"
    readonly property color rose: couleursFond ? Qt.tint(fondDoux, Qt.alpha(accent, .10)) : soleil ? "#dce8e7" : synthwave ? Qt.tint(fondDoux, Qt.alpha(accent, .10)) : tokyo ? Qt.tint(fondDoux, Qt.alpha(sarcelle, .10))
        : vapeur ? Qt.tint(fondDoux, Qt.alpha(accent, .20))
        : apple ? "#222c3b" : oled ? "#262626" : nord ? "#434c5e" : catppuccin ? "#413858" : dracula ? "#4a3b61" : gruvbox ? "#504437" : kanagawa ? "#274447" : brut ? "#45462f" : neutre ? "#e4e9ed" : cyberJaune ? "#353018" : foret ? "#394b3a" : matrice ? "#162d1e" : ocean ? "#153a5e" : themePapier ? "#DDD2B5" : penombre ? "#4a2d28" : pluieVerte ? "#15372d" : retro ? "#192f20" : roseAube ? "#f6ece8" : "#fde4ec"
    readonly property color fondDoux: couleursFond ? (Couleurs.couleursFond ? Couleurs.carte : Couleurs.v("carte", "#1f1f25")) : soleil ? "#eee8d5" : synthwave ? "#2f2440" : tokyo ? "#24283b" : vapeur ? "#271651"
        : apple ? "#2c2c2e" : oled ? "#101010" : nord ? "#3b4252" : catppuccin ? "#313244" : dracula ? "#44475a" : gruvbox ? "#3c3836" : kanagawa ? "#1d353b" : brut ? "#333427" : neutre ? "#f0f2f4" : cyberJaune ? "#252315" : foret ? "#2e3d33" : matrice ? "#0c1911" : ocean ? "#0c2844" : themePapier ? "#E9E1CC" : penombre ? "#37211e" : pluieVerte ? "#0a1c17" : retro ? "#112016" : roseAube ? "#f2e9e1" : "#fcf0f2"
    readonly property color filet: couleursFond ? (Couleurs.couleursFond ? Couleurs.gris4 : Couleurs.v("gris4", "#46464f")) : soleil ? "#93a1a1" : synthwave ? "#495495" : tokyo ? "#353d57" : vapeur ? "#5a3a9a"
        : apple ? "#48484a" : oled ? "#424242" : nord ? "#505a70" : catppuccin ? "#4c4f69" : dracula ? "#5a5e77" : gruvbox ? "#57514e" : kanagawa ? "#6c8076" : brut ? "#88834e" : neutre ? "#c7ced4" : cyberJaune ? "#71612b" : foret ? "#506750" : matrice ? "#1e5c31" : ocean ? "#235784" : themePapier ? "#C9BFA5" : penombre ? "#755046" : pluieVerte ? "#17463a" : retro ? "#1f5f2f" : roseAube ? "#dfdad9" : "#ebcad2"
    readonly property color encre: couleursFond ? Couleurs.v("texte", "#e4e1e9") : soleil ? "#485f67" : synthwave ? "#f0e6ff" : tokyo ? "#c0caf5" : vapeur ? "#f3e8ff"
        : apple ? "#f5f5f7" : oled ? "#f4f4f4" : nord ? "#eceff4" : catppuccin ? "#cdd6f4" : dracula ? "#f8f8f2" : gruvbox ? "#fbf1c7" : kanagawa ? "#f1ebd3" : brut ? "#f2efd8" : neutre ? "#1c232a" : cyberJaune ? "#fff5ca" : foret ? "#ece6d1" : matrice ? "#d4ffdf" : ocean ? "#e2f1ff" : themePapier ? "#1C1A17" : penombre ? "#f3ddd0" : pluieVerte ? "#a8d8c0" : retro ? "#b8ffc8" : roseAube ? "#575279" : "#4a1f2c"
    // Les couleurs secondaires des planches sombres sont éclaircies pour les petits libellés sur les cartes.
    readonly property color secondaire: couleursFond ? Couleurs.v("texteSec", Couleurs.couleursFond ? encre : "#c7c5d0") : soleil ? "#4d626a" : synthwave ? "#b6a3cc" : tokyo ? "#9aa5ce" : vapeur ? "#b79ae0"
        : apple ? "#98989d" : oled ? "#adadad" : nord ? "#d8dee9" : catppuccin ? "#a3b4eb" : dracula ? "#d6d8e0" : gruvbox ? "#ebdbb2" : kanagawa ? "#b9c8bc" : brut ? "#cfcbbb" : neutre ? "#505b65" : cyberJaune ? "#cec39a" : foret ? "#cbd2b8" : matrice ? "#86cd9a" : ocean ? "#95bfde" : themePapier ? "#5A5347" : penombre ? "#d3b0a0" : pluieVerte ? "#82bba6" : retro ? "#85b994" : roseAube ? "#6b6175" : "#74505a"
    readonly property color secondaireConnexion: couleursFond ? encre : soleil ? "#32484f" : synthwave || tokyo || vapeur || apple || oled || nord || catppuccin || dracula || gruvbox ? encre : kanagawa ? "#d1dcd0" : brut ? "#e6e6e1" : neutre ? "#39434d" : cyberJaune ? "#e8dcae" : foret ? "#e6e9d2" : matrice ? "#a2deb3" : ocean ? "#b2d3ec" : themePapier ? "#393327" : penombre ? "#ebc8b6" : pluieVerte ? "#a1d3bb" : retro ? "#a0d7ae" : roseAube ? "#4b4358" : "#5c3645"
    readonly property color accent: couleursFond ? Couleurs.v("accent", "#bdc2ff") : soleil ? "#215f85" : synthwave ? "#ff7edb" : tokyo ? "#7aa2f7" : vapeur ? "#ff71ce"
        : apple ? "#2d95fe" : oled ? "#e2e2e2" : nord ? "#8fbcbb" : catppuccin ? "#cba6f7" : dracula ? "#bd93f9" : gruvbox ? "#b8bb26" : kanagawa ? "#d5ca9e" : brut ? "#d9cf72" : neutre ? "#334658" : cyberJaune ? "#fbe14b" : foret ? "#b6ca8b" : matrice ? "#2ee866" : ocean ? "#58bcff" : themePapier ? "#8B1A1A" : penombre ? "#e1977e" : pluieVerte ? "#5fd4a0" : retro ? "#33ff66" : roseAube ? "#8c5d67" : "#a32f57"
    readonly property color surAccent: Couleurs.couleursFond ? Couleurs.surAccent : papier
    readonly property color accentTexte: Couleurs.couleursFond ? accent : soleil ? encre : nord ? "#a3cdcc" : dracula ? "#c9a7f8" : accent
    readonly property color terracotta: couleursFond ? ambre : soleil || synthwave || tokyo || vapeur || apple ? ambre : oled ? accent : catppuccin ? ambre : dracula ? "#ff79c6" : gruvbox || foret || cyberJaune ? ambre : matrice || ocean || nord ? sarcelle : kanagawa || brut || neutre || themePapier || penombre ? accent : pluieVerte ? sarcelle : retro ? ambre : "#a1625f"
    readonly property color sarcelle: couleursFond ? (Couleurs.couleursFond ? Couleurs.v("cyan", accent) : (Couleurs.terminal ? Qt.tint(accent, Qt.alpha(secondaire, .45)) : "#c5c4dd")) : soleil ? "#2aa198" : synthwave ? "#36f9f6" : tokyo ? "#bb9af7" : vapeur ? "#01cdfe"
        : apple ? "#78cee7" : oled ? "#a2a2a2" : nord ? "#88c0d0" : catppuccin ? "#94e2d5" : dracula ? "#91d4cf" : gruvbox ? "#8ec07c" : kanagawa ? "#99c5be" : brut ? "#91d9db" : neutre ? "#265554" : cyberJaune ? "#91decf" : foret ? "#9acdbb" : matrice ? "#59d999" : ocean ? "#48d1c4" : themePapier ? boisRose : penombre ? "#9ec7bc" : pluieVerte ? "#3a9d8a" : retro ? "#7bcab4" : "#56949f"
    readonly property Gradient filetVideo: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: panneaux.accent }
        GradientStop { position: .7; color: panneaux.accent }
        GradientStop { position: 1; color: panneaux.sarcelle }
    }
    readonly property color boisRose: couleursFond ? sarcelle : soleil ? "#2e6561" : synthwave || tokyo || vapeur || oled || nord ? sarcelle : apple ? "#bcbaff" : catppuccin ? "#f5c2e7" : dracula ? "#ddb2d9" : gruvbox ? "#d8a657" : kanagawa ? "#b6c8cb" : brut ? "#dbd8cc" : neutre ? "#4d5269" : cyberJaune ? "#dcc58e" : foret ? "#deb7a5" : matrice ? "#8cd9a8" : ocean ? "#8cc8f2" : themePapier ? "#2B4A6F" : penombre ? "#d6afc6" : pluieVerte ? "#81c4b1" : retro ? "#82c6a7" : roseAube ? "#69577c" : "#744868"
    readonly property color sauge: couleursFond ? fondDoux : soleil ? "#e2e8d4" : synthwave || tokyo || vapeur || apple || oled || nord || catppuccin ? fondDoux : dracula ? "#343745" : gruvbox ? "#383a2c" : kanagawa ? "#203b38" : brut ? "#303a34" : neutre ? "#e5eeea" : cyberJaune ? "#272d20" : foret ? "#334637" : matrice ? "#0f2418" : ocean ? "#0d2e45" : themePapier ? "#E1E5D4" : penombre ? fondDoux : pluieVerte ? "#0f2a22" : retro ? "#162a1e" : roseAube ? "#e5eeed" : "#e8efe7"
    // La sarcelle de la planche convient aux graphismes, pas aux petits libellés.
    readonly property color vert: couleursFond ? (Couleurs.couleursFond ? Couleurs.vert : Couleurs.v("vert", "#9bd5ac")) : soleil ? "#276147" : synthwave ? "#87e6b6" : tokyo ? "#9ece6a" : vapeur ? "#8ce9c9" : apple ? "#7ada94" : oled ? accent : nord ? "#aac699" : catppuccin ? "#a6e3a1" : dracula ? "#abe4bd" : kanagawa ? "#aac9a5" : brut ? "#a8e5b4" : neutre ? "#2b533d" : cyberJaune ? sarcelle : foret ? accent : ocean ? "#6ee096" : themePapier ? "#38563B" : penombre ? "#bdd0a1" : angulaire ? accent : roseAube ? "#37646c" : "#4f6958"
    readonly property color ambre: couleursFond ? (Couleurs.couleursFond ? Couleurs.orange : Couleurs.v("orange", "#e8c08a")) : soleil ? "#765218" : synthwave ? "#ffd27d" : tokyo ? "#e0af68" : vapeur ? "#ffc888" : apple ? "#ffd480" : oled ? "#ccc" : nord ? "#ebcb8b" : catppuccin ? "#fab387" : dracula ? "#e9cb9b" : gruvbox ? "#fabd2f" : kanagawa ? "#e4bd87" : brut ? "#ffbd83" : neutre ? "#634716" : cyberJaune ? "#ffc16b" : foret ? "#e4c58b" : matrice ? "#e8c65e" : ocean ? "#f0cd67" : themePapier ? "#76501F" : penombre ? "#e9c28c" : pluieVerte ? "#e6bf83" : retro ? "#ffb000" : roseAube ? "#795226" : "#794c24"
    readonly property color danger: couleursFond ? (Couleurs.couleursFond ? Couleurs.rouge : Couleurs.v("rouge", "#ffa5af")) : soleil ? "#93382b" : synthwave ? "#ff9da7" : tokyo ? "#f7768e" : vapeur ? "#ff9caf" : apple ? "#ff9b9f" : oled ? encre : nord ? "#ebacb3" : catppuccin ? "#f38ba8" : dracula ? "#f2a7c5" : gruvbox ? "#fb9187" : kanagawa ? "#edaaa3" : brut ? "#ffa39a" : neutre ? "#802b36" : cyberJaune ? "#ff9d98" : foret ? "#eca6a1" : matrice ? "#ff8f8f" : ocean ? "#ff8585" : themePapier ? accent : penombre ? "#f3a5a8" : pluieVerte ? "#ffa7a5" : retro ? "#ff9090" : roseAube ? "#8b3d4e" : "#973749"
    // La police du thème, ou celle choisie dans les réglages, quand elle est installée ; sinon ces remplaçantes
    readonly property string titre: Couleurs.policeTheme ? Couleurs.policeTheme : angulaire || tokyo || soleil ? mono : ocean || neutre || catppuccin || nord || oled || apple || noctalia || vapeur || synthwave ? corps
        : kanagawa && Qt.fontFamilies().includes("Noto Serif JP") ? "Noto Serif JP"
        : (roseAube || penombre || themePapier || foret || dracula) && Qt.fontFamilies().includes("Source Serif 4") ? "Source Serif 4" : "Noto Serif"
    readonly property real rayonChenal: 7
    readonly property string mono: Qt.fontFamilies().includes("JetBrains Mono") ? "JetBrains Mono" : "DejaVu Sans Mono"
    // Onglets du lanceur sur la ligne de recherche (Recherche.qml) : 164 px en tout, dont 36 de marges
    readonly property TextMetrics mesureOnglets: TextMetrics { font.family: Couleurs.policeTheme; font.pixelSize: 11; font.bold: true
        text: "ApplisFichiersActions" }                     // le français, plus long que l'anglais
    readonly property bool policeTropLarge: (catppuccin || nord || oled || apple || soleil) && mesureOnglets.advanceWidth > 128
    readonly property string corps: Couleurs.policeTheme && !policeTropLarge ? Couleurs.policeTheme : angulaire && !gruvbox ? mono
        : apple || noctalia || vapeur ? Couleurs.police
        : catppuccin && Qt.fontFamilies().includes("Nunito") ? "Nunito"
        : (ocean || neutre || catppuccin || nord || oled || synthwave) && Qt.fontFamilies().includes("Inter") ? "Inter" : "Noto Sans"
}
