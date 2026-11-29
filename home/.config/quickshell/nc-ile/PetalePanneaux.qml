pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property bool roseAube: Couleurs.themeActif === "rose-aube"
    readonly property bool retro: Couleurs.themeActif === "retro"
    readonly property bool pluieVerte: Couleurs.themeActif === "pluie-verte"
    readonly property bool penombre: Couleurs.themeActif === "penombre"
    readonly property bool angulaire: retro || pluieVerte
    readonly property bool paletteEtendue: roseAube || angulaire || penombre
    readonly property bool actif: paletteEtendue || Couleurs.themeActif === "sakura"
    readonly property color papier: penombre ? "#2a1917" : pluieVerte ? "#04100d" : retro ? "#0a0f0a" : roseAube ? "#fffaf3" : "#fff8f5"
    readonly property color rose: penombre ? "#4a2d28" : pluieVerte ? "#15372d" : retro ? "#192f20" : roseAube ? "#f6ece8" : "#fde4ec"
    readonly property color fondDoux: penombre ? "#37211e" : pluieVerte ? "#0a1c17" : retro ? "#112016" : roseAube ? "#f2e9e1" : "#fcf0f2"
    readonly property color filet: penombre ? "#755046" : pluieVerte ? "#17463a" : retro ? "#1f5f2f" : roseAube ? "#dfdad9" : "#ebcad2"
    readonly property color encre: penombre ? "#f3ddd0" : pluieVerte ? "#a8d8c0" : retro ? "#b8ffc8" : roseAube ? "#575279" : "#4a1f2c"
    // Les couleurs secondaires des planches sombres sont éclaircies pour les petits libellés sur les cartes.
    readonly property color secondaire: penombre ? "#d3b0a0" : pluieVerte ? "#82bba6" : retro ? "#85b994" : roseAube ? "#6b6175" : "#74505a"
    readonly property color secondaireConnexion: penombre ? "#ebc8b6" : pluieVerte ? "#a1d3bb" : retro ? "#a0d7ae" : roseAube ? "#4b4358" : "#5c3645"
    readonly property color accent: penombre ? "#e1977e" : pluieVerte ? "#5fd4a0" : retro ? "#33ff66" : roseAube ? "#8c5d67" : "#a32f57"
    readonly property color terracotta: penombre ? accent : pluieVerte ? sarcelle : retro ? ambre : "#a1625f"
    readonly property color sarcelle: penombre ? "#9ec7bc" : pluieVerte ? "#3a9d8a" : retro ? "#7bcab4" : "#56949f"
    readonly property color boisRose: penombre ? "#d6afc6" : pluieVerte ? "#81c4b1" : retro ? "#82c6a7" : roseAube ? "#69577c" : "#744868"
    readonly property color sauge: penombre ? fondDoux : pluieVerte ? "#0f2a22" : retro ? "#162a1e" : roseAube ? "#e5eeed" : "#e8efe7"
    // La sarcelle de la planche convient aux graphismes, pas aux petits libellés.
    readonly property color vert: penombre ? "#bdd0a1" : angulaire ? accent : roseAube ? "#37646c" : "#4f6958"
    readonly property color ambre: penombre ? "#e9c28c" : pluieVerte ? "#e6bf83" : retro ? "#ffb000" : roseAube ? "#795226" : "#794c24"
    readonly property color danger: penombre ? "#f3a5a8" : pluieVerte ? "#ffa7a5" : retro ? "#ff9090" : roseAube ? "#8b3d4e" : "#973749"
    readonly property string titre: angulaire ? corps : (roseAube || penombre) && Qt.fontFamilies().includes("Source Serif 4") ? "Source Serif 4" : "Noto Serif"
    readonly property string corps: angulaire ? (Qt.fontFamilies().includes("JetBrains Mono") ? "JetBrains Mono" : "DejaVu Sans Mono") : "Noto Sans"
}
