import QtQuick

Item {
    required property string variante
    required property string page
    required property int largeurMax
    signal basculerPage(string nom)
    signal replier()
    signal ouvrirControle()

    readonly property string libelleHorloge: page === ""
        ? Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
        : Reglages.t("Replier l’île", "Collapse island")

    function activerHorloge() {
        if (page === "") ouvrirControle()
        else replier()
    }
}
