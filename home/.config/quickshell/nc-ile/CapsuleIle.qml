import QtQuick

Item {
    required property string variante
    required property string page
    required property int largeurMax
    signal basculerPage(string nom)
    signal replier()
    signal ouvrirControle()
    signal basculerAgents(Item source)
    signal ouvrirAppel()

    property bool integrerAgents: true
    readonly property bool aAgents: !!(Agents.aActivite ?? false)
    readonly property bool montreAgentsIntegre: aAgents && integrerAgents && largeurMax >= 220
    readonly property bool aAppel: Appel.enCours
    readonly property bool montreAppelIntegre: aAppel && largeurMax >= 220
    property bool badgeAgentsIntegre: false
    property Item ancreAgents: null

    readonly property string libelleHorloge: page === ""
        ? Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
        : Reglages.t("Replier l’île", "Collapse island")

    function activerHorloge() {
        if (page === "") ouvrirControle()
        else replier()
    }
}
