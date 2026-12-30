// Barre du thème Clair neutre, le fond : une bande de papier, d'un bord à l'autre de l'écran. Sa tranche fait la seule ligne.
import QtQuick

Rectangle {
    required property var bande
    PaletteClairNeutre { id: c }
    color: c.ombre(.05)                      // un rien plus sombre que la lumière des plis et que l'étiquette du bureau affiché
    Rectangle { y: parent.bande.barre.position === "bottom" ? 0 : parent.height - 1; width: parent.width; height: 1; color: c.ombre(.24) }
}
