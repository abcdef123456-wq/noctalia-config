// Tiroirs utilitaires natifs du Centre de contrôle (Système, Batterie, Santé, Concentration, Météo,
// Agenda, Presse-papiers, Minuteur, Fenêtres, Mode jeu) — tous dessinés dans le langage visuel unifié
// du Centre de contrôle (sans recycler d'anciennes pages de l'île).
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower

Item {
    id: vue
    property string section: "systeme"
    signal fermerPanneau()
    signal ouvrirTiroir(string section, Item bouton)
    readonly property alias defileur: defilement

    readonly property bool actif: visible && Etat.controleOuvert && Etat.ecranVu
    readonly property bool masque: Partage.silence
    readonly property bool estBrut: Couleurs.styleBrut || Couleurs.styleTerminal
    readonly property bool estEditorial: Couleurs.styleEditorial
    readonly property bool petale: PetalePanneaux.actif
    readonly property color texte: petale ? PetalePanneaux.encre : Couleurs.texte
    readonly property color secondaire: petale ? PetalePanneaux.secondaire : Couleurs.texteSec
    readonly property color accent: petale ? PetalePanneaux.accentTexte : Couleurs.accent
    readonly property color filet: petale ? PetalePanneaux.filet : Couleurs.bordureSubtile
    readonly property color danger: petale ? PetalePanneaux.danger : Couleurs.rouge
    readonly property color alerte: petale ? PetalePanneaux.ambre : Couleurs.orange
    readonly property color positif: petale ? PetalePanneaux.vert : Couleurs.vert
    readonly property bool meteoActive: Reglages.val("ILE_METEO", "oui") !== "non"
    readonly property bool agendaActif: !masque && Reglages.val("GOOGLE_INTEGRATION", "non") === "oui"
                                         && Reglages.val("GOOGLE_CALENDRIER", "oui") !== "non"
    readonly property string eq: "—"
    readonly property string pc: Reglages.t(" %", "%")

    readonly property var systeme: {
        const m = {}
        if (section === "systeme") for (const e of Etat.liste) m[e.genre] = e.champs[0]
        return m
    }
    property var mesures: ({})
    property var conso: ({})
    readonly property var bat: conso.batterie || null
    readonly property var niveauBat: bat ? bat.pct : Etat.aBatterie ? Etat.pourcent : undefined
    readonly property var santeBat: conso.sante || ({})
    readonly property bool chargeReelle: bat ? bat.statut === "Charging" : Etat.enCharge
    readonly property bool secteur: bat ? bat.statut !== "Discharging" : Etat.branche
    readonly property var profils: [
        { id: PowerProfile.PowerSaver, nom: Reglages.t("Économie", "Power saver") },
        { id: PowerProfile.Balanced, nom: Reglages.t("Équilibré", "Balanced") },
        { id: PowerProfile.Performance, nom: "Performance" }
    ]
    readonly property bool mesuresActives: actif && section === "sante" && Etat.capteursSante
    onMesuresActivesChanged: if (!mesuresActives) mesures = ({})
    Process {
        id: telemetry
        command: [Etat.bin + "nc-ile-etat", "sante"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!vue.mesuresActives) return
                const r = { temperatures: [], ventilateurs: [] }
                for (const ligne of text.split("\n")) {
                    const p = ligne.indexOf("=")
                    if (p < 1) continue
                    const k = ligne.slice(0, p), v = ligne.slice(p + 1)
                    if (k === "temp") r.temperatures.push(v.split("\t"))
                    else if (k === "fan") r.ventilateurs.push(v.split("\t"))
                    else r[k] = v
                }
                vue.mesures = r
            }
        }
    }
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: vue.mesuresActives
        onTriggered: if (!telemetry.running) telemetry.running = true
    }
    Process {
        running: vue.actif && vue.section === "charge" && Etat.batteriePc
        command: [Etat.bin + "nc-conso", "suivre"]
        stdout: SplitParser { onRead: ligne => { try { vue.conso = JSON.parse(ligne) || ({}) } catch (_) {} } }
    }

    function pct(n) { return n !== undefined && n !== "" ? n + pc : eq }
    function nb(x) { const s = Number(x).toFixed(1); return Reglages.en ? s : s.replace(".", ",") }
    function gourmand(p) {
        if (typeof p.watts === "number") return Reglages.t("environ ", "about ") + nb(p.watts) + " W"
        if (typeof p.pct !== "number") return ""
        return (p.pct < 0.1 ? "< " + nb(0.1) : nb(p.pct)) + Reglages.t(" % du processeur", "% of CPU")
    }
    function deg(n) { return n !== undefined && n !== "" ? n + " °C" : eq }
    function go(n) { return n !== undefined && n !== "" ? n + Reglages.t(" Go", " GB") : "" }
    function capteur(n) {
        switch (n) {
        case "cpu": return Reglages.t("Processeur", "Processor")
        case "gpu": return Reglages.t("Carte graphique", "Graphics card")
        case "ram": return Reglages.t("Mémoire", "Memory")
        case "carte": return Reglages.t("Carte mère", "Mainboard")
        default: return n === "wifi" ? "Wi-Fi" : n.toUpperCase()
        }
    }
    function duree(secondes) {
        const m = Math.ceil(secondes / 60)
        return m < 60 ? m + " min" : Math.floor(m / 60) + " h " + String(m % 60).padStart(2, "0")
    }
    // nc-meteo écrit le ciel en français : en anglais, il vient du code de l'OMM
    readonly property var ciel: ({
        0: "Clear", 1: "Mostly Clear", 2: "Partly Cloudy", 3: "Cloudy", 45: "Fog", 48: "Freezing Fog",
        51: "Light Drizzle", 53: "Drizzle", 55: "Heavy Drizzle", 56: "Freezing Drizzle", 57: "Freezing Drizzle",
        61: "Light Rain", 63: "Rain", 65: "Heavy Rain", 66: "Freezing Rain", 67: "Freezing Rain",
        71: "Light Snow", 73: "Snow", 75: "Heavy Snow", 77: "Snow Grains", 80: "Showers", 81: "Showers",
        82: "Heavy Showers", 85: "Snow Showers", 86: "Snow Showers", 95: "Thunderstorm", 96: "Thunderstorm with Hail",
        99: "Thunderstorm with Hail" })
    readonly property string texteCiel: (Reglages.en ? ciel[Etat.meteo.code] : Etat.meteo.texte) || ""
    function lancerMinuteur(minutes) {
        if (Etat.pomodoro) Etat.arreterMinuteur()
        Etat.lancerMinuteur(minutes)
    }

    // Calendrier local : aucune requête tant que l'intégration n'est pas activée et le tiroir visible.
    property int decalageMois: 0
    property int jourChoisi: 0
    readonly property date premier: new Date(Etat.minute.getFullYear(), Etat.minute.getMonth() + decalageMois, 1)
    readonly property int decalageJours: (premier.getDay() + 6) % 7
    readonly property int nbJours: new Date(premier.getFullYear(), premier.getMonth() + 1, 0).getDate()
    readonly property int jourAffiche: jourChoisi || (decalageMois === 0 ? Etat.minute.getDate() : 1)
    readonly property string cleMois: GoogleAgenda.cle(premier)
    readonly property var agenda: agendaActif && section === "calendrier" ? GoogleAgenda.cache[cleMois] || null : null
    readonly property var evenementsJour: evenements(jourAffiche)
    readonly property var prochain: agendaActif && section === "calendrier" && GoogleAgenda.cache ? GoogleAgenda.prochain(Etat.minute) : null
    readonly property bool calendrierOuvert: actif && section === "calendrier" && agendaActif
    onCalendrierOuvertChanged: if (calendrierOuvert) chargerAgenda(false)
    onCleMoisChanged: if (calendrierOuvert) chargerAgenda(false)
    function changerMois(delta) { jourChoisi = 0; decalageMois += delta }
    function chargerAgenda(force) { if (calendrierOuvert) GoogleAgenda.charger(premier, force) }
    function dateMois(jour) { return new Date(premier.getFullYear(), premier.getMonth(), jour) }
    function evenements(jour) {
        if (!agenda) return []
        const d = GoogleAgenda.iso(dateMois(jour))
        return agenda.events.filter(e => e.journee && e.fin ? e.debut <= d && d < e.fin : e.debut.slice(0, 10) === d)
            .sort((a, b) => a.journee !== b.journee ? (a.journee ? -1 : 1) : a.debut < b.debut ? -1 : a.debut > b.debut ? 1 : 0)
    }
    function heureAgenda(e) {
        return e.journee ? Reglages.t("Toute la journée", "All day")
            : e.debut.slice(11, 16) + (e.fin ? " – " + e.fin.slice(11, 16) : "")
    }
    // Demande prête à compléter dans le chat JARVIS (le jour choisi)
    function creerEvenement() {
        const j = GoogleAgenda.iso(dateMois(jourAffiche))
        AssistantEtat.brouillon = Reglages.t("Crée un événement dans mon Google Agenda le " + j + " : ", "Create an event in my Google Calendar on " + j + ": ")
        fermerPanneau()
        Quickshell.execDetached([Etat.bin + "nc-jarvis", "chat"])
    }
    function fenetre(action, t) {
        if (masque || !t || !t.address) return
        const adresse = String(t.address)
        Quickshell.execDetached([Etat.bin + "nc-fenetre", action, adresse.startsWith("0x") ? adresse : "0x" + adresse])
        if (action === "aller") fermerPanneau()
    }
    function masquee(t) { return !!t.workspace && t.workspace.name === "special:reduites" }
    function preparer() {
        if (section === "presse" && PressePapiers.active && !masque) PressePapiers.purger()
        if (section === "fenetres" && !masque) Hyprland.refreshToplevels()
        if (section === "systeme") ModeGraphique.lire()
    }
    onSectionChanged: { if (defilement) defilement.contentY = 0; preparer() }
    onMasqueChanged: if (!masque && section === "presse" && PressePapiers.active) PressePapiers.purger()
    Component.onCompleted: preparer()

    component CarteBloc: Rectangle {
        default property alias contenu: colBloc.data
        width: parent.width
        height: colBloc.implicitHeight + 24
        radius: PetalePanneaux.angulaire ? 2 : PetalePanneaux.roseAube ? Math.min(14, width / 2, height / 2) : Couleurs.rayon(Couleurs.rayonBloc, width, height)
        color: vue.petale ? PetalePanneaux.fondDoux : (vue.estEditorial ? "transparent" : Couleurs.surfaceDouce)
        border.width: 1; border.color: vue.filet
        Column { id: colBloc; x: 12; y: 12; width: parent.width - 24; spacing: 8 }
    }
    component Libelle: Texte {
        color: secondaire ? vue.secondaire : vue.texte
        font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police
    }
    component Entete: Libelle {
        width: parent.width; font.pixelSize: 13; font.weight: Font.DemiBold
        font.family: PetalePanneaux.paletteEtendue ? PetalePanneaux.titre : (vue.petale ? PetalePanneaux.corps : Couleurs.police)
    }
    component Note: Libelle {
        width: parent.width; wrapMode: Text.Wrap; secondaire: true; font.pixelSize: vue.petale ? 12 : 11
    }
    component Valeur: Item {
        id: ligne
        property string libelle: ""
        property string valeur: ""
        property color teinte: vue.texte
        width: parent.width; height: 20
        Libelle {
            anchors.left: parent.left; anchors.right: chiffre.left; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
            text: ligne.libelle; secondaire: true; font.pixelSize: vue.petale ? 12 : 11
        }
        Libelle {
            id: chiffre
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width * 0.60)
            horizontalAlignment: Text.AlignRight
            text: ligne.valeur; color: ligne.teinte; font.pixelSize: 12; font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
        }
    }
    component BarreJauge: Column {
        id: jauge
        property string libelle: ""
        property string valeur: ""
        property real ratio: 0
        property color teinte: vue.accent
        width: parent.width; spacing: 4
        Valeur { libelle: jauge.libelle; valeur: jauge.valeur; teinte: jauge.teinte }
        Rectangle {
            width: parent.width; height: vue.estBrut ? 6 : 8
            radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(vue.estBrut ? 1 : 4, width, height)
            color: PetalePanneaux.paletteEtendue ? PetalePanneaux.filet
                 : vue.petale ? PetalePanneaux.rose : Qt.alpha(Couleurs.voile, 0.10)
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, jauge.ratio))
                height: parent.height; radius: parent.radius; color: jauge.teinte
            }
        }
    }
    component Bouton: ControleAction {
        id: bouton
        property string glyphe: ""
        property string nomAccessible: text
        property bool choisi: false
        property bool critique: false
        Accessible.name: nomAccessible
        width: parent.width; height: 32
        background: Rectangle {
            radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(Couleurs.rayonBouton, width, height)
            color: bouton.choisi || bouton.contientPointeur
                ? (vue.petale ? PetalePanneaux.rose : Couleurs.accentDoux) : "transparent"
            border.width: 1
            border.color: bouton.choisi || (vue.petale && bouton.contientPointeur) ? vue.accent : vue.filet
        }
        contentItem: Item {
            opacity: bouton.enabled ? 1 : 0.5
            Ico {
                id: ic
                anchors.left: parent.left; anchors.leftMargin: bouton.text ? 9 : (parent.width - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                visible: bouton.glyphe !== ""; nom: bouton.glyphe; taille: 15
                color: bouton.critique ? vue.danger : vue.accent
            }
            Libelle {
                anchors.left: bouton.glyphe === "" ? parent.left : ic.right; anchors.leftMargin: 6
                anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: bouton.glyphe === "" ? Text.AlignHCenter : Text.AlignLeft
                text: bouton.text; font.pixelSize: vue.petale ? 12 : 11
                font.weight: bouton.choisi ? Font.Bold : Font.Medium
                color: bouton.critique ? vue.danger : (bouton.choisi ? vue.accent : vue.texte)
            }
        }
    }
    component ChoixProfil: Flow {
        width: parent.width; spacing: 6
        visible: !Etat.profilsAbsents
        Repeater {
            model: parent.visible ? vue.profils : []
            Bouton {
                required property var modelData
                visible: modelData.id !== PowerProfile.Performance || Etat.performanceDisponible
                width: (parent.width - 12) / 3
                choisi: Etat.profil === modelData.id
                text: modelData.nom
                onClicked: Etat.choisirProfil(modelData.id)
            }
        }
    }

    Flickable {
        id: defilement
        anchors.fill: parent
        contentWidth: width; contentHeight: col.implicitHeight + 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: defilement.width; spacing: 10

            CarteBloc {
                visible: vue.section === "systeme"
                Entete { text: vue.systeme.cpu_nom || Reglages.t("Ressources", "Resources") }
                BarreJauge {
                    libelle: Reglages.t("Processeur (CPU)", "Processor (CPU)")
                    valeur: vue.pct(vue.systeme.cpu); ratio: (Number(vue.systeme.cpu) || 0) / 100
                    teinte: ratio > 0.8 ? vue.danger : vue.accent
                }
                BarreJauge {
                    libelle: Reglages.t("Mémoire (RAM)", "Memory (RAM)")
                    valeur: vue.pct(vue.systeme.ram); ratio: (Number(vue.systeme.ram) || 0) / 100
                    teinte: ratio > 0.85 ? vue.alerte : (vue.petale ? PetalePanneaux.boisRose : Couleurs.bleu)
                }
                Valeur {
                    visible: !!vue.systeme.ram_totale
                    libelle: Reglages.t("Mémoire utilisée / totale", "Memory used / total")
                    valeur: vue.go(vue.systeme.ram_utilisee) + " / " + vue.go(vue.systeme.ram_totale)
                }
                BarreJauge {
                    libelle: Reglages.t("Disque principal", "Root disk")
                    valeur: vue.pct(vue.systeme.disque); ratio: (Number(vue.systeme.disque) || 0) / 100
                    teinte: ratio > 0.9 ? vue.danger : vue.positif
                }
                Valeur { visible: !!vue.systeme.disque_libre; libelle: Reglages.t("Espace disponible", "Free space"); valeur: vue.go(vue.systeme.disque_libre) }
            }
            CarteBloc {
                visible: vue.section === "systeme"
                Valeur { libelle: Reglages.t("Température du processeur", "CPU temperature"); valeur: vue.deg(vue.systeme.temperature) }
                Valeur { visible: !!vue.systeme.allume; libelle: Reglages.t("Allumé depuis", "Uptime"); valeur: vue.systeme.allume || "" }
                Valeur { libelle: Reglages.t("Thème actif", "Active theme"); valeur: Couleurs.nomThemeAffiche; teinte: vue.accent }
                // Portable à MUX : ouvre la carte de confirmation dans l'île (le changement redémarre le PC)
                Bouton {
                    objectName: "nc-mode-graphique"
                    visible: ModeGraphique.possible
                    glyphe: "developer_board"; choisi: ModeGraphique.mode === "dediee"
                    text: Reglages.t("Mode graphique : ", "Graphics mode: ") + ModeGraphique.nom(ModeGraphique.mode)
                    onClicked: { vue.fermerPanneau(); ModeGraphique.demander("") }
                }
                Bouton {
                    objectName: "nc-controle-disposition"
                    visible: Number(vue.systeme.clavier_nb) > 1
                    glyphe: "keyboard"; text: Reglages.t("Disposition du clavier : ", "Keyboard layout: ") + (vue.systeme.clavier_disposition || "")
                    onClicked: Etat.faire([Etat.bin + "nc-touches", "disposition"])
                }
            }

            CarteBloc {
                visible: vue.section === "charge"
                Note { visible: vue.niveauBat === undefined; text: Reglages.t("Aucune mesure de batterie disponible.", "Battery information unavailable.") }
                BarreJauge {
                    visible: vue.niveauBat !== undefined
                    libelle: vue.chargeReelle ? Reglages.t("En charge", "Charging")
                        : vue.secteur ? Reglages.t("Branchée sur secteur", "Plugged in") : Reglages.t("Sur batterie", "On battery")
                    valeur: vue.pct(vue.niveauBat); ratio: (vue.niveauBat || 0) / 100
                    teinte: vue.chargeReelle ? vue.positif : ratio <= 0.2 ? vue.danger : vue.accent
                }
                Valeur {
                    visible: typeof (vue.bat && vue.bat.watts) === "number"
                    libelle: vue.chargeReelle ? Reglages.t("Puissance de charge", "Charging power") : Reglages.t("Consommation", "Power use")
                    valeur: visible ? vue.nb(vue.bat.watts) + " W" : ""
                }
                Valeur {
                    readonly property real restant: vue.bat && vue.bat.restant > 0 ? vue.bat.restant
                        : Etat.batterie ? Number(vue.chargeReelle ? Etat.batterie.timeToFull : Etat.batterie.timeToEmpty) || 0 : 0
                    visible: restant > 0
                    libelle: vue.chargeReelle ? Reglages.t("Pleine dans", "Full in") : Reglages.t("Autonomie restante", "Time remaining")
                    valeur: vue.duree(restant)
                }
                Valeur {
                    objectName: "garde"
                    visible: typeof vue.santeBat.garde === "number"
                    libelle: Reglages.t("Capacité d'origine gardée", "Original capacity kept"); valeur: vue.pct(vue.santeBat.garde)
                }
                Valeur {
                    objectName: "cycles"
                    visible: vue.santeBat.cycles > 0
                    libelle: Reglages.t("Cycles de charge", "Charge cycles"); valeur: String(vue.santeBat.cycles)
                }
                Valeur {
                    objectName: "limite"
                    readonly property var lim: vue.santeBat.limite || null
                    visible: lim !== null
                    libelle: Reglages.t("Limite de charge", "Charge limit")
                    valeur: !lim ? "" : !lim.active ? vue.pct(100) : lim.seuil ? vue.pct(lim.seuil) : Reglages.t("Activée", "On")
                }
                // Seulement si l'utilitaire est installé ; son chemin, validé au démarrage, est revérifié avant sudo
                Bouton {
                    objectName: "nc-controle-protection"
                    readonly property var mesure: Etat.mesureDe("protection")
                    readonly property bool allume: Etat.valeur("protection", mesure) === "1"
                    visible: mesure === "0" || mesure === "1"
                    glyphe: "battery_saver"; choisi: allume
                    text: Reglages.t("Protéger la batterie (vers 80 %) · ", "Protect battery (around 80%) · ")
                        + (allume ? Reglages.t("Activé", "On") : Reglages.t("Désactivé", "Off"))
                    onClicked: if (/^\/[A-Za-z0-9._\/-]+\/nc-limite-charge$/.test(Etat.limiteBin))
                        Etat.inverser("protection", ["sudo", "-n", Etat.limiteBin, allume ? "off" : "on"])
                }
                ChoixProfil {}
            }
            CarteBloc {
                visible: vue.section === "charge" && !vue.masque && (programmes.count > 0 || !!vue.conso.rtx)
                Entete { visible: programmes.count > 0; text: Reglages.t("Programmes les plus gourmands (30 s)", "Busiest apps (last 30 s)") }
                Repeater {
                    id: programmes
                    model: vue.section === "charge" && !vue.masque ? vue.conso.top || [] : []
                    Valeur {
                        required property var modelData
                        objectName: "programme"
                        libelle: modelData.nom || "?"; valeur: vue.gourmand(modelData)
                    }
                }
                Note {
                    objectName: "rtx"
                    readonly property var rtx: vue.conso.rtx || null
                    visible: rtx !== null
                    text: !rtx ? "" : rtx.etat === "endormie" ? Reglages.t("Carte NVIDIA : endormie (0 W)", "NVIDIA GPU: asleep (0 W)")
                        : Reglages.t("Carte NVIDIA : allumée", "NVIDIA GPU: on") + (rtx.cause ? " — " + rtx.cause : "")
                }
            }
            Pourquoi {
                width: parent.width
                actif: vue.actif && vue.section === "charge" && !vue.masque && !!vue.bat && vue.bat.statut === "Discharging"
            }

            CarteBloc {
                visible: vue.section === "sante"
                Entete {
                    text: Chaleur.alerte ? Reglages.t("Alerte thermique", "Thermal warning") : Reglages.t("Capteurs & thermique", "Thermal & sensors")
                    color: Chaleur.alerte ? vue.danger : vue.texte
                }
                Note {
                    visible: !(vue.mesures.temperatures || []).length && !(vue.mesures.ventilateurs || []).length
                    text: Etat.capteursSante ? Reglages.t("Aucune mesure de capteur disponible.", "No sensor readings available.")
                        : Reglages.t("Aucun capteur détecté.", "No sensors found.")
                }
                BarreJauge {
                    visible: vue.mesures.cpu !== undefined
                    libelle: Reglages.t("Charge CPU", "CPU load")
                    valeur: vue.pct(vue.mesures.cpu); ratio: (Number(vue.mesures.cpu) || 0) / 100
                }
                Repeater {
                    model: vue.section === "sante" ? vue.mesures.temperatures || [] : []
                    Valeur {
                        required property var modelData
                        libelle: vue.capteur(modelData[0])
                        valeur: vue.deg(modelData[1]) + (modelData[2] ? " / " + vue.deg(modelData[2]) : "")
                        teinte: Number(modelData[1]) >= (Number(modelData[2]) || 90) - 15 ? vue.alerte : vue.texte
                    }
                }
                Valeur { visible: vue.mesures.gpu === "veille"; libelle: vue.capteur("gpu"); valeur: Reglages.t("En veille", "Asleep") }
                Repeater {
                    model: vue.section === "sante" ? vue.mesures.ventilateurs || [] : []
                    Valeur {
                        required property var modelData
                        libelle: Reglages.t("Ventilateur ", "Fan ") + modelData[0]
                        valeur: modelData[1] + Reglages.t(" tr/min", " rpm")
                    }
                }
                Valeur {
                    visible: !vue.masque && !!vue.mesures.top
                    libelle: Reglages.t("Processus le plus actif", "Busiest process")
                    valeur: visible ? vue.mesures.top.split("\t")[0] : ""
                }
                Valeur {
                    visible: !!vue.mesures.profil_firmware
                    libelle: Reglages.t("Profil du micrologiciel", "Firmware profile"); valeur: vue.mesures.profil_firmware || ""
                }
                ChoixProfil {}
            }

            CarteBloc {
                visible: vue.section === "concentration"
                Bouton {
                    glyphe: Notifs.concentration ? "do_not_disturb_on" : "notifications"
                    choisi: Notifs.concentration
                    text: Notifs.concentration ? Reglages.t("Ne pas déranger · Activé", "Do Not Disturb · On") : Reglages.t("Ne pas déranger · Désactivé", "Do Not Disturb · Off")
                    onClicked: Notifs.basculerConcentration()
                }
                Entete { visible: Modes.reglage && !vue.masque; text: Reglages.t("Modes personnalisés", "Custom modes") }
                Note { visible: Modes.reglage && !vue.masque && !Modes.aModes; text: Reglages.t("Aucun mode personnalisé.", "No custom modes.") }
                Repeater {
                    model: vue.section === "concentration" && Modes.reglage && !vue.masque ? Modes.modes : []
                    Bouton {
                        required property var modelData
                        glyphe: modelData.icone || "psychology"; choisi: Modes.actif === modelData.id
                        text: modelData.nom
                        enabled: !Modes.occupe
                        onClicked: Modes.basculer(modelData.id)
                    }
                }
                Note { visible: Modes.reglage && !vue.masque && Modes.message !== ""; text: visible ? Modes.message : "" }
                Bouton {
                    objectName: "nc-controle-modes"
                    visible: Modes.reglage && !vue.masque
                    glyphe: "tune"; text: Reglages.t("Créer et régler mes modes", "Create and edit my modes")
                    onClicked: Modes.ouvrirPage(Etat.controleEcran)
                }
                Bouton {
                    id: pomodoro
                    glyphe: "timer"; text: Reglages.t("Démarrer un Pomodoro", "Start Pomodoro")
                    enabled: !Etat.pomodoro
                    onClicked: { Etat.lancerPomodoro(); vue.ouvrirTiroir("minuteur", pomodoro) }
                }
                Row {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: [15, 25, 45]
                        Bouton {
                            id: duree
                            required property int modelData
                            objectName: "nc-controle-minuteur-" + modelData
                            width: (parent.width - 12) / 3; text: modelData + " min"
                            onClicked: { vue.lancerMinuteur(modelData); vue.ouvrirTiroir("minuteur", duree) }
                        }
                    }
                }
            }

            CarteBloc {
                visible: vue.section === "meteo"
                Note {
                    visible: !vue.meteoActive
                    text: Reglages.t("La météo est désactivée.", "Weather is disabled.")
                }
                Row {
                    width: parent.width; spacing: 12; visible: vue.meteoActive && Etat.meteo.temp !== undefined
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: Etat.meteo.icone || "cloud"; taille: 34; color: vue.accent }
                    Column {
                        width: parent.width - 46; spacing: 3
                        Entete {
                            text: !vue.masque && Etat.meteo.ville ? Etat.meteo.ville + (Etat.meteo.estimee ? Reglages.t(" (estimée)", " (estimated)") : "")
                                : Reglages.t("Météo locale", "Local weather")
                        }
                        Libelle { text: vue.deg(Etat.meteo.temp); color: vue.accent; font.pixelSize: 27; font.weight: Font.Bold }
                        Note { visible: vue.texteCiel !== ""; text: vue.texteCiel }
                        Note { text: Reglages.t("Ressenti ", "Feels like ") + vue.deg(Etat.meteo.ressenti) + " · " + vue.deg(Etat.meteo.min) + " / " + vue.deg(Etat.meteo.max) }
                    }
                }
                Note {
                    visible: vue.meteoActive && (Etat.meteo.temp === undefined || !!Etat.meteo.perime)
                    text: Etat.meteoErreur ? Reglages.t("Ville introuvable.", "City not found.")
                        : Etat.meteo.perime ? Reglages.t("Hors ligne · météo ancienne", "Offline · stale weather")
                        : Reglages.t("Aucune prévision disponible.", "No forecast available.")
                }
                Bouton {
                    objectName: "nc-controle-ville"
                    visible: vue.meteoActive && !vue.masque && (!!Etat.meteo.estimee || Etat.meteoErreur !== "")
                    glyphe: "location_on"; text: Reglages.t("Choisir ma ville", "Choose my city")
                    onClicked: {
                        vue.fermerPanneau()
                        Quickshell.execDetached(["qs", "-c", "nc-ile", "ipc", "call", "ile", "reglagesChercher", Reglages.t("Ville de la météo", "Weather city")])
                    }
                }
                Row {
                    id: previsions
                    visible: vue.meteoActive && modelHeures.count > 0; width: parent.width
                    Repeater {
                        id: modelHeures
                        model: vue.section === "meteo" && vue.meteoActive ? Etat.meteo.heures || [] : []
                        Column {
                            id: heureMeteo
                            required property var modelData
                            width: previsions.width / Math.max(1, modelHeures.count); spacing: 3
                            Libelle { anchors.horizontalCenter: parent.horizontalCenter; text: heureMeteo.modelData.h; secondaire: true; font.pixelSize: vue.petale ? 12 : 11 }
                            Ico { anchors.horizontalCenter: parent.horizontalCenter; nom: heureMeteo.modelData.icone; taille: 18; color: vue.texte }
                            Libelle { anchors.horizontalCenter: parent.horizontalCenter; text: heureMeteo.modelData.t + "°"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        }
                    }
                }
                Repeater {
                    model: vue.section === "meteo" && vue.meteoActive ? (Etat.meteo.jours || []).slice(1) : []
                    Valeur {
                        required property var modelData
                        libelle: Reglages.en
                            ? ({ "lun.": "Mon", "mar.": "Tue", "mer.": "Wed", "jeu.": "Thu", "ven.": "Fri", "sam.": "Sat", "dim.": "Sun" })[modelData.jour] || modelData.jour
                            : modelData.jour
                        valeur: modelData.min + "° / " + modelData.max + "°"
                        Ico { x: 48; anchors.verticalCenter: parent.verticalCenter; nom: modelData.icone || ""; taille: 15; color: vue.texte }
                    }
                }
            }

            CarteBloc {
                visible: vue.section === "calendrier"
                Note { text: Etat.dateLongue + " · " + Etat.heure }
                Entete {
                    text: Reglages.locale.standaloneMonthName(vue.premier.getMonth(), Locale.LongFormat) + " " + vue.premier.getFullYear()
                    font.capitalization: Font.Capitalize; font.pixelSize: 16
                }
                Row {
                    width: parent.width; spacing: 6
                    Bouton {
                        width: 32; glyphe: "chevron_left"; nomAccessible: Reglages.t("Mois précédent", "Previous month")
                        onClicked: vue.changerMois(-1)
                    }
                    Bouton {
                        width: 94; text: Reglages.t("Aujourd’hui", "Today")
                        onClicked: { vue.jourChoisi = 0; vue.decalageMois = 0 }
                    }
                    Bouton {
                        width: 32; glyphe: "chevron_right"; nomAccessible: Reglages.t("Mois suivant", "Next month")
                        onClicked: vue.changerMois(1)
                    }
                    Bouton {
                        objectName: "nc-cal-actualiser"
                        visible: vue.agendaActif; width: 32; glyphe: "refresh"; nomAccessible: Reglages.t("Actualiser Google Agenda", "Refresh Google Calendar")
                        enabled: GoogleAgenda.enCours !== vue.cleMois
                        onClicked: vue.chargerAgenda(true)
                    }
                    Bouton {
                        objectName: "nc-cal-plus"
                        visible: vue.agendaActif && !Reglages.iaCoupee; width: 32; glyphe: "add"
                        nomAccessible: Reglages.t("Créer un événement avec JARVIS", "Create an event with JARVIS")
                        onClicked: vue.creerEvenement()
                    }
                }
                Note {
                    objectName: "nc-cal-prochain"
                    visible: vue.prochain !== null
                    text: vue.prochain ? Reglages.t("Prochain : ", "Next: ") + vue.heureAgenda(vue.prochain) + " · " + vue.prochain.titre + " ("
                        + new Date(vue.prochain.debut.slice(0, 4), vue.prochain.debut.slice(5, 7) - 1, vue.prochain.debut.slice(8, 10)).toLocaleDateString(Reglages.locale, "ddd d") + ")" : ""
                }
                Grid {
                    width: parent.width; columns: 7; spacing: 2
                    readonly property real cellule: (width - 12) / 7
                    Repeater {
                        model: vue.section !== "calendrier" ? [] : Reglages.en ? ["M", "T", "W", "T", "F", "S", "S"] : ["L", "M", "M", "J", "V", "S", "D"]
                        Libelle { required property string modelData; width: parent.cellule; horizontalAlignment: Text.AlignHCenter; text: modelData; secondaire: true }
                    }
                    Repeater { model: vue.section === "calendrier" ? vue.decalageJours : 0; Item { width: parent.cellule; height: 28 } }
                    Repeater {
                        model: vue.section === "calendrier" ? vue.nbJours : 0
                        Bouton {
                            id: jour
                            required property int index
                            readonly property int numero: index + 1
                            readonly property var evenements: vue.evenements(numero)
                            width: parent.cellule; height: 28; text: String(numero)
                            nomAccessible: Qt.formatDate(vue.dateMois(numero), "dd/MM/yyyy")
                            choisi: vue.jourAffiche === numero
                            onClicked: vue.jourChoisi = numero
                            Rectangle {
                                visible: jour.evenements.length > 0
                                width: 4; height: 4; radius: 2; color: vue.accent
                                anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 3
                            }
                        }
                    }
                }
                Note { visible: vue.masque; text: Reglages.t("Agenda masqué pendant le partage d’écran.", "Calendar events hidden during screen sharing.") }
                Note {
                    visible: vue.agendaActif
                    text: visible ? GoogleAgenda.enCours === vue.cleMois ? Reglages.t("Chargement de Google Agenda…", "Loading Google Calendar…")
                        : GoogleAgenda.erreur(vue.cleMois) || (vue.agenda && !vue.evenementsJour.length ? Reglages.t("Aucun événement ce jour.", "No events on this day.") : "") : ""
                }
                Repeater {
                    model: vue.evenementsJour
                    Column {
                        required property var modelData
                        width: parent.width; spacing: 3
                        Entete { text: parent.modelData.titre || Reglages.t("Événement", "Event") }
                        Note {
                            text: [vue.heureAgenda(parent.modelData), parent.modelData.lieu, parent.modelData.calendrier].filter(s => !!s).join(" · ")
                        }
                    }
                }
            }

            CarteBloc {
                id: clips
                visible: vue.section === "presse"
                readonly property bool disponible: visible && PressePapiers.active && !vue.masque
                Entete { text: Reglages.t("Historique récent", "Recent clips") }
                Note {
                    visible: !clips.disponible || !PressePapiers.liste.length
                    text: vue.masque ? Reglages.t("Historique masqué pendant le partage d’écran.", "History hidden during screen sharing.")
                        : !PressePapiers.active ? Reglages.t("Historique désactivé.", "Clipboard history is disabled.")
                        : !PressePapiers.prete ? Reglages.t("Chargement…", "Loading…") : Reglages.t("Presse-papiers vide.", "Clipboard is empty.")
                }
                Repeater {
                    model: clips.disponible ? PressePapiers.liste : []
                    Row {
                        id: clipLigne
                        required property var modelData
                        width: parent.width; spacing: 4
                        Bouton {
                            width: parent.width - 68
                            glyphe: clipLigne.modelData.genre === "image" ? "image" : "content_copy"
                            text: clipLigne.modelData.genre === "image" ? Reglages.t("Image copiée", "Copied image")
                                : String(clipLigne.modelData.texte || "").replace(/\s+/g, " ").slice(0, 140)
                            onClicked: if (clips.disponible) { PressePapiers.recopier(clipLigne.modelData); vue.fermerPanneau() }
                        }
                        Bouton {
                            width: 30; glyphe: "push_pin"; choisi: clipLigne.modelData.epingle
                            nomAccessible: choisi ? Reglages.t("Désépingler", "Unpin") : Reglages.t("Épingler", "Pin")
                            onClicked: if (clips.disponible) PressePapiers.epingler(clipLigne.modelData)
                        }
                        Bouton {
                            width: 30; glyphe: "delete"; critique: true
                            nomAccessible: Reglages.t("Supprimer cette entrée", "Delete this entry")
                            onClicked: if (clips.disponible) PressePapiers.supprimer(clipLigne.modelData)
                        }
                    }
                }
                Bouton {
                    visible: clips.disponible && PressePapiers.liste.some(e => !e.epingle)
                    text: Reglages.t("Effacer les entrées non épinglées", "Clear unpinned clips"); critique: true
                    onClicked: if (clips.disponible) PressePapiers.toutEffacer()
                }
            }

            CarteBloc {
                visible: vue.section === "minuteur"
                Entete {
                    text: !Etat.pomodoro ? Reglages.t("Minuteur", "Timer")
                        : (Etat.pomoPause ? Reglages.t("Pause · ", "Break · ") : "") + "Pomodoro " + Etat.pomoSeance
                }
                Libelle {
                    visible: Etat.minuteurFin > 0; width: parent.width; horizontalAlignment: Text.AlignHCenter
                    text: Etat.duree(Etat.minuteurReste)
                    font.pixelSize: 32; font.weight: Font.Bold; font.features: ({ "tnum": 1 }); color: vue.accent
                }
                Row {
                    visible: Etat.minuteurFin > 0; width: parent.width; spacing: 6
                    Bouton { width: (parent.width - 6) / 2; text: "+1 min"; onClicked: Etat.ajouterMinute() }
                    Bouton { width: (parent.width - 6) / 2; text: Reglages.t("Arrêter", "Stop"); critique: true; onClicked: Etat.arreterMinuteur() }
                }
                Grid {
                    width: parent.width; columns: 3; spacing: 6
                    Repeater {
                        model: [1, 3, 5, 10, 15, 25, 30, 45, 60]
                        Bouton {
                            required property int modelData
                            width: (parent.width - 12) / 3; text: modelData + " min"
                            onClicked: vue.lancerMinuteur(modelData)
                        }
                    }
                }
                Bouton {
                    objectName: "nc-controle-pomodoro"
                    glyphe: Etat.pomodoro ? "skip_next" : "psychology"
                    text: !Etat.pomodoro ? Reglages.t("Pomodoro : 25 min de travail, 5 de pause", "Pomodoro: 25 min focus, 5 min break")
                        : Etat.pomoPause ? Reglages.t("Passer au travail", "Skip to focus") : Reglages.t("Passer à la pause", "Skip to break")
                    onClicked: Etat.pomodoro ? Etat.etapePomodoro() : Etat.lancerPomodoro()
                }
            }

            CarteBloc {
                visible: vue.section === "fenetres"
                Entete { text: Reglages.t("Fenêtres ouvertes", "Open windows") }
                Note { visible: vue.masque; text: Reglages.t("Fenêtres masquées pendant le partage d’écran.", "Windows hidden during screen sharing.") }
                Note { visible: !vue.masque && fenetres.count === 0; text: Reglages.t("Aucune fenêtre ouverte.", "No open windows.") }
                Repeater {
                    id: fenetres
                    model: vue.section === "fenetres" && !vue.masque ? Hyprland.toplevels.values : []
                    Row {
                        id: ligneFenetre
                        required property var modelData
                        readonly property bool masquee: vue.masquee(modelData)
                        width: parent.width; spacing: 4
                        Bouton {
                            width: parent.width - 68
                            glyphe: ligneFenetre.masquee ? "visibility_off" : "web_asset"
                            text: ligneFenetre.modelData.title || (ligneFenetre.modelData.lastIpcObject || {}).class || Reglages.t("Fenêtre", "Window")
                            choisi: Hyprland.activeToplevel === ligneFenetre.modelData
                            onClicked: vue.fenetre("aller", ligneFenetre.modelData)
                        }
                        Bouton {
                            width: 30; glyphe: ligneFenetre.masquee ? "visibility" : "visibility_off"
                            nomAccessible: ligneFenetre.masquee ? Reglages.t("Ramener la fenêtre", "Show window") : Reglages.t("Masquer la fenêtre", "Hide window")
                            onClicked: vue.fenetre("basculer", ligneFenetre.modelData)
                        }
                        Bouton {
                            width: 30; glyphe: "close"; critique: true
                            nomAccessible: Reglages.t("Fermer la fenêtre", "Close window")
                            onClicked: vue.fenetre("fermer", ligneFenetre.modelData)
                        }
                    }
                }
                Row {
                    visible: fenetres.count > 0; width: parent.width; spacing: 6
                    Bouton {
                        width: (parent.width - 6) / 2; text: Reglages.t("Tout masquer", "Hide all")
                        enabled: fenetres.model.some(t => !vue.masquee(t))
                        onClicked: Quickshell.execDetached([Etat.bin + "nc-fenetre", "tout-masquer"])
                    }
                    Bouton {
                        width: (parent.width - 6) / 2; text: Reglages.t("Tout afficher", "Show all")
                        enabled: fenetres.model.some(t => vue.masquee(t))
                        onClicked: Quickshell.execDetached([Etat.bin + "nc-fenetre", "tout-afficher"])
                    }
                }
            }
        }
    }
}
