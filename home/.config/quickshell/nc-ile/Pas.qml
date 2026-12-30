// Horloge des mouvements sans fin de l'île (étincelle qui tourne, logos qui flottent, flèche de téléchargement, point
// d'enregistrement, pochette et titre qui défilent dans la barre) : 60 images par seconde au plus, 30 en Économie, jamais
// au-dessus du plafond choisi (Cadence.qml).
// Pas la fréquence de l'écran : chaque image coûte presque autant, quelle que soit la taille de ce qui bouge, environ
// 1,2 ms de GPU pour Quickshell, plus une recomposition par Hyprland. Une étincelle de 16 px qui tournait à 165 images/s
// prenait à elle seule le cinquième de l'iGPU (mesuré : 19 %, 0,1 % une fois arrêtée). Un Timer, pas une animation : seule
// la fenêtre qui bouge se redessine.
// t : secondes écoulées pendant que l'horloge tourne (elle reprend où elle s'était arrêtée).
import QtQuick

Timer {
    property real t: 0
    interval: typeof Cadence !== "undefined" ? Cadence.pas : 16
    repeat: true
    onTriggered: t += interval / 1000
}
