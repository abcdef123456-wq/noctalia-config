pragma Singleton
import QtQuick
import Quickshell

Singleton {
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
    readonly property bool angulaire: retro || pluieVerte || matrice || cyberJaune || brut
    readonly property bool paletteEtendue: roseAube || angulaire || penombre || themePapier || ocean || foret || neutre
    readonly property bool actif: paletteEtendue || Couleurs.themeActif === "sakura"
    readonly property color papier: brut ? "#282922" : neutre ? "#eef0f2" : cyberJaune ? "#161616" : foret ? "#1f352b" : matrice ? "#0e1c17" : ocean ? "#0e3143" : themePapier ? "#fbf0db" : penombre ? "#2a1917" : pluieVerte ? "#071911" : retro ? "#22160c" : roseAube ? "#23322a" : "#f9e9e7"
    readonly property color rose: brut ? "#45462f" : neutre ? "#e0e8eb" : cyberJaune ? "#363822" : foret ? "#355246" : matrice ? "#143423" : ocean ? "#164356" : themePapier ? "#e5d3b5" : penombre ? "#4a2d28" : pluieVerte ? "#173629" : retro ? "#4e341f" : roseAube ? "#36503e" : "#f1d1d3"
    readonly property color fondDoux: brut ? "#333427" : neutre ? "#e7edf0" : cyberJaune ? "#26271c" : foret ? "#2d453b" : matrice ? "#142920" : ocean ? "#133e4f" : themePapier ? "#efe4ca" : penombre ? "#37211e" : pluieVerte ? "#0f2519" : retro ? "#392817" : roseAube ? "#2d4337" : "#f3dcdd"
    readonly property color filet: brut ? "#88834e" : neutre ? "#bec9ce" : cyberJaune ? "#6e7042" : foret ? "#516e60" : matrice ? "#3e6650" : ocean ? "#466778" : themePapier ? "#C9BFA5" : penombre ? "#755046" : pluieVerte ? "#315641" : retro ? "#785b3e" : roseAube ? "#607867" : "#c8aeb1"
    readonly property color encre: brut ? "#f2efd8" : neutre ? "#1c232a" : cyberJaune ? "#f1eac9" : foret ? "#ece6d1" : matrice ? "#d4efdf" : ocean ? "#e2f1ff" : themePapier ? "#1C1A17" : penombre ? "#f3ddd0" : pluieVerte ? "#c6dfcd" : retro ? "#f5dfbf" : roseAube ? "#e4eadb" : "#4a1f2c"
    // Les couleurs secondaires des planches sombres sont éclaircies pour les petits libellés sur les cartes.
    readonly property color secondaire: brut ? "#cfcbbb" : neutre ? "#505b65" : cyberJaune ? "#cec39a" : foret ? "#cbd2b8" : matrice ? "#9fcbb0" : ocean ? "#b0cddb" : themePapier ? "#5A5347" : penombre ? "#d3b0a0" : pluieVerte ? "#9cbca9" : retro ? "#d9bb95" : roseAube ? "#b9cab9" : "#74505a"
    readonly property color secondaireConnexion: brut ? "#e6e6e1" : neutre ? "#39434d" : cyberJaune ? "#e8dcae" : foret ? "#f5f2da" : matrice ? "#a2deb3" : ocean ? "#e3f6ff" : themePapier ? "#393327" : penombre ? "#ebc8b6" : pluieVerte ? "#a1d3bb" : retro ? "#e8cfaf" : roseAube ? "#f1f4e9" : "#5c3645"
    // Pour le jaune de la planche, accent sert de fond contrasté et rose de sélection douce.
    readonly property color accent: brut ? "#d9cf72" : neutre ? "#334658" : cyberJaune ? "#e4dd5f" : foret ? "#b6ca8b" : matrice ? "#85d7a1" : ocean ? "#90d4f5" : themePapier ? "#8B1A1A" : penombre ? "#e1977e" : pluieVerte ? "#83cd9b" : retro ? "#ebba7a" : roseAube ? "#a8d5b0" : "#a32f57"
    readonly property color terracotta: foret || cyberJaune ? ambre : matrice || ocean ? sarcelle : brut || neutre || themePapier || penombre ? accent : pluieVerte ? sarcelle : retro ? ambre : roseAube ? boisRose : "#a1625f"
    readonly property color sarcelle: brut ? "#91d9db" : neutre ? "#265554" : cyberJaune ? "#91decf" : foret ? "#9acdbb" : matrice ? "#79d6a0" : ocean ? "#64ddce" : themePapier ? boisRose : penombre ? "#9ec7bc" : pluieVerte ? "#79c3aa" : retro ? "#96caad" : roseAube ? "#9ccfc1" : "#56949f"
    readonly property color boisRose: brut ? "#dbd8cc" : neutre ? "#4d5269" : cyberJaune ? "#dcc58e" : foret ? "#deb7a5" : matrice ? "#97d8ad" : ocean ? "#8cc8f2" : themePapier ? "#2B4A6F" : penombre ? "#d6afc6" : pluieVerte ? "#91cbb6" : retro ? "#cec7a0" : roseAube ? "#e8b9ac" : "#744868"
    readonly property color sauge: brut ? "#303a34" : neutre ? "#e5eeea" : cyberJaune ? "#272d20" : foret ? "#304639" : matrice ? "#0f2418" : ocean ? "#143d47" : themePapier ? "#E1E5D4" : penombre ? fondDoux : pluieVerte ? "#0f2a22" : retro ? "#302215" : roseAube ? "#2a3e33" : "#e8efe7"
    // La sarcelle de la planche convient aux graphismes, pas aux petits libellés.
    readonly property color vert: brut ? "#a8e5b4" : neutre ? "#2b533d" : cyberJaune || retro ? sarcelle : foret ? accent : ocean ? "#8bdfae" : themePapier ? "#38563B" : penombre ? "#bdd0a1" : angulaire ? accent : roseAube ? "#b3d8b6" : "#465f4f"
    readonly property color ambre: brut ? "#ffbd83" : neutre ? "#634716" : cyberJaune ? "#ffc16b" : foret ? "#e4c58b" : matrice ? "#e8c65e" : ocean ? "#f0cd67" : themePapier ? "#76501F" : penombre ? "#e9c28c" : pluieVerte ? "#e6bf83" : retro ? "#ffcd87" : roseAube ? "#e4bd87" : "#794c24"
    readonly property color danger: brut ? "#ffa39a" : neutre ? "#802b36" : cyberJaune ? "#ff9d98" : foret ? "#f1b0ab" : matrice ? "#ff8f8f" : ocean ? "#ff9a9a" : themePapier ? accent : penombre ? "#f3a5a8" : pluieVerte ? "#ffa7a5" : retro ? "#ff9090" : roseAube ? "#f3a7ad" : "#973749"
    readonly property string titre: angulaire || ocean || foret || neutre ? corps : (roseAube || penombre || themePapier) && Qt.fontFamilies().includes("Source Serif 4") ? "Source Serif 4" : "Noto Serif"

    readonly property string corps: angulaire ? (Qt.fontFamilies().includes("JetBrains Mono") ? "JetBrains Mono" : "DejaVu Sans Mono")
        : (ocean || neutre) && Qt.fontFamilies().includes("Inter") ? "Inter" : "Noto Sans"
}
