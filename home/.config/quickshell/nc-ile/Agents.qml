pragma Singleton
// Claude Code et Antigravity dans l'île (comme l'appli coucou) : sessions suivies par ~/.local/bin/nc-claude, que leurs
// hooks appellent à chaque étape (agent: "antigravity" pour celles d'Antigravity) ; relues dès qu'elles changent. Les réponses aux demandes (autoriser, refuser, choix
// d'une question) sont écrites dans …/nc-claude/reponses/ID, où le hook les attend.
// Réglages (nc-reglages, Agents IA) : CLAUDE_ILE et ANTIGRAVITY_ILE (oui/non), CLAUDE_DEMANDES (ile/terminal)
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: a
    readonly property string dossier: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/nc-claude"
    readonly property color couleur: "#d97757"           // l'orange de Claude
    readonly property color couleurAgy: "#4c8df6"        // le bleu d'Antigravity
    // Toutes les IA suivies : nom affiché, couleur (celle de leur logo), réglage qui les coupe
    readonly property var ias: ({
        claude: { nom: "Claude", titre: "Claude Code", couleur: "#d97757", reglage: "CLAUDE_ILE" },
        antigravity: { nom: "Antigravity", titre: "Antigravity", couleur: "#4c8df6", reglage: "ANTIGRAVITY_ILE" },
        opencode: { nom: "OpenCode", titre: "OpenCode", couleur: "#c9cdd4", reglage: "OPENCODE_ILE" },
        codex: { nom: "Codex", titre: "Codex", couleur: "#7c8cff", reglage: "CODEX_ILE" },
        gemini: { nom: "Gemini", titre: "Gemini CLI", couleur: "#6f8ff0", reglage: "GEMINI_ILE" },
        cursor: { nom: "Cursor", titre: "Cursor", couleur: "#dfe3ea", reglage: "CURSOR_ILE" },
        copilot: { nom: "Copilot", titre: "Copilot", couleur: "#a371f7", reglage: "COPILOT_ILE" },
        qwen: { nom: "Qwen", titre: "Qwen Code", couleur: "#7a6cf2", reglage: "QWEN_ILE" },
        omp: { nom: "Oh My Pi", titre: "Oh My Pi", couleur: "#e8b04b", reglage: "OMP_ILE" },
        kiro: { nom: "Kiro", titre: "Kiro", couleur: "#9b5cff", reglage: "KIRO_ILE" },
        amp: { nom: "Amp", titre: "Amp", couleur: "#f2624f", reglage: "AMP_ILE" }
    })
    function agent(s) { return s && ias[s.agent] ? s.agent : "claude" }
    function nom(s) { return ias[agent(s)] ? ias[agent(s)].nom : "Claude" }
    function couleurDe(s) { return ias[agent(s)] ? ias[agent(s)].couleur : couleur }
    function suivie(s) {
        if (!s || s.agent === "assistant") return false
        var k = agent(s)
        return !!ias[k] && Reglages.val(ias[k].reglage, "oui") !== "non"
    }
    property var donnees: ({ sessions: {}, demandes: {} })

    readonly property var sessions: {
        var l = Object.values(donnees.sessions || {}).filter(s => suivie(s))
        l.sort((x, y) => (y.maj || 0) - (x.maj || 0))
        return l
    }
    // Plus de 600 s (timeout des hooks) : son hook est mort, et aucun événement ni clic n'est venu la retirer de l'état
    readonly property var demandes: Object.values(donnees.demandes || {}).filter(d =>
        suivie((donnees.sessions || {})[d.session] || d) && Etat.maintenant.getTime() / 1000 - (d.t || 0) < 600).sort((x, y) => (x.t || 0) - (y.t || 0))
    // La demande montrée : celle de la session voulue (notification « Voir »), sinon la plus ancienne
    readonly property var demande: demandes.find(d => d.session === cible) || (demandes.length ? demandes[0] : null)
    // Session montrée en premier dans la page (notification « Voir », clic sur la pilule) ; oubliée à la fermeture
    property string cible: ""
    property bool allerCible: false
    // Garder les transitions de fin pour la pilule, sans conserver leurs cartes dans la page.
    readonly property var sessionsVisibles: sessions.filter(s => s.etat !== "fini")
    // Celles de la page : la session voulue d'abord
    readonly property var sessionsPage: sessionsVisibles.filter(s => s.id === cible).concat(sessionsVisibles.filter(s => s.id !== cible))
    readonly property int borneTravail: 120
    readonly property int borneTravailOutil: 900
    readonly property int borneAttenteDemande: 600
    readonly property int borneAttenteTerminal: 900
    readonly property int borneQuestion: 6 * 3600

    function borneTravailPour(s) {
        return s && s.outil_actif === true ? borneTravailOutil : borneTravail
    }

    property var sessionsActives: []
    property string _signatureActives: ""

    function calculerSessionsActives() {
        var brutSessions = (a.donnees && a.donnees.sessions) || {}
        var brutDemandes = (a.donnees && a.donnees.demandes) || {}
        var maintenant = Etat.maintenant.getTime() / 1000
        var listeDemandes = Object.values(brutDemandes).filter(d =>
            d && suivie(brutSessions[d.session] || d) && maintenant - (d.t || 0) < 600
        ).sort((x, y) => (x.t || 0) - (y.t || 0))
        var listeSessions = Object.values(brutSessions).filter(s => suivie(s))
        listeSessions.sort((x, y) => (y.maj || 0) - (x.maj || 0))
        var parId = {}
        var demandesParSession = {}
        for (let i = 0; i < listeDemandes.length; i++) {
            let d = listeDemandes[i]
            if (d && d.session && !demandesParSession[d.session]) demandesParSession[d.session] = d
        }
        for (let i = 0; i < listeSessions.length; i++) {
            let s = listeSessions[i]
            if (!s || !s.id || s.etat === "fini" || s.etat === "pret") continue
            let k = agent(s), info = ias[k]
            let dem = demandesParSession[s.id] || null
            let maj = Number(s.maj) || 0
            let age = maj > 0 ? maintenant - maj : 1e9
            let qTitre = s.question && s.question.titre ? String(s.question.titre) : ""
            let qTexte = s.question && s.question.texte ? String(s.question.texte) : ""
            let aQuestion = qTexte.trim() !== ""
            let statut = ""
            if (dem !== null) statut = "waiting"
            else if (s.etat === "demande" && maj > 0 && age < borneAttenteDemande) statut = "waiting"
            else if ((s.etat === "terminal" || s.etat === "attente") && maj > 0
                     && (age < borneAttenteTerminal || (aQuestion && age < borneQuestion))) statut = "waiting"
            else if (s.etat === "travail" && maj > 0 && age < borneTravailPour(s)) statut = "working"
            if (statut === "") continue
            let etapes = Array.isArray(s.etapes) ? s.etapes : []
            let derniere = etapes.length ? etapes[etapes.length - 1] : null
            let etapeTexte = String(s.etape || (derniere && derniere.texte) || "")
            let etapeTemps = Number((derniere && derniere.t) || maj || (dem && dem.t) || 0)
            let horodatageAttente = Number((dem && dem.t) || (s.question && s.question.t) || maj || 0)
            parId[s.id] = {
                id: String(s.id),
                agent: k,
                marque: info ? info.titre : "Claude Code",
                projet: String(s.projet || (info ? info.nom : k)),
                statut: statut,
                etatBrut: String(s.etat),
                etape: etapeTexte,
                etapeIcone: String(s.icone || (derniere && derniere.icone) || ""),
                etapeTemps: etapeTemps,
                horodatageAttente: horodatageAttente,
                questionTitre: qTitre || (dem ? String(dem.titre || "") : ""),
                questionTexte: qTexte || (dem ? String(dem.detail || "") : ""),
                demande: dem,
                terminal: Number(s.terminal) || 0,
                shell: Number(s.shell) || 0,
                classe: String(s.classe || ""),
                ecrire: s.ecrire === true,
                ajouts: Number(s.ajouts) || 0,
                retraits: Number(s.retraits) || 0,
                etapes: etapes,
                session: s
            }
        }
        for (let i = 0; i < listeDemandes.length; i++) {
            let d = listeDemandes[i]
            let sid = d && d.session ? String(d.session) : ""
            if (!sid || parId[sid]) continue
            let k = agent(d), info = ias[k]
            let t = Number(d.t) || 0
            parId[sid] = {
                id: sid,
                agent: k,
                marque: info ? info.titre : "Claude Code",
                projet: String(d.projet || (info ? info.nom : k)),
                statut: "waiting",
                etatBrut: "demande",
                etape: String(d.titre || ""),
                etapeIcone: d.genre === "question" ? "help" : "pan_tool",
                etapeTemps: t,
                horodatageAttente: t,
                questionTitre: String(d.titre || ""),
                questionTexte: String(d.detail || ""),
                demande: d,
                terminal: Number(d.terminal) || 0,
                shell: 0,
                classe: "",
                ecrire: false,
                ajouts: 0,
                retraits: 0,
                etapes: [],
                session: null
            }
        }
        var liste = Object.values(parId)
        liste.sort((x, y) => {
            if (x.statut !== y.statut) return x.statut === "waiting" ? -1 : 1
            if (x.statut === "waiting") {
                let d = (x.horodatageAttente || 0) - (y.horodatageAttente || 0)
                if (d !== 0) return d
            } else {
                let d = (y.etapeTemps || 0) - (x.etapeTemps || 0)
                if (d !== 0) return d
            }
            return String(x.id).localeCompare(String(y.id))
        })
        var sig = liste.map(x => [
            x.id, x.agent, x.projet, x.statut, x.etatBrut, x.etape, x.etapeIcone,
            x.etapeTemps, x.horodatageAttente, x.questionTitre, x.questionTexte,
            x.demande ? x.demande.id : "", x.terminal, x.shell, x.classe, x.ecrire,
            x.ajouts, x.retraits, x.etapes.map(e => (e.texte || "") + ":" + (e.diff || "")).join("\x1d")
        ].join("\x1f")).join("\x1e")
        return { liste: liste, sig: sig }
    }

    function synchroniserSessionsActives() {
        var res = calculerSessionsActives()
        if (res.sig !== _signatureActives) {
            _signatureActives = res.sig
            sessionsActives = res.liste
        }
    }

    function sessionActiveOuVisible(sid) {
        if (!sid) return false
        return sessionsActives.some(s => s.id === sid)
            || Object.values((a.donnees && a.donnees.sessions) || {}).some(s => s && s.id === sid && s.etat !== "fini" && suivie(s))
    }

    Component.onCompleted: synchroniserSessionsActives()
    onDonneesChanged: synchroniserSessionsActives()
    onDemandesChanged: synchroniserSessionsActives()
    Connections {
        target: Reglages
        ignoreUnknownSignals: true
        function onValeursChanged() { a.synchroniserSessionsActives() }
    }
    Connections {
        target: Etat
        ignoreUnknownSignals: true
        function onMaintenantChanged() { a.synchroniserSessionsActives() }
    }
    readonly property bool aActivite: sessionsActives.length > 0
    readonly property int nbActives: sessionsActives.length
    readonly property int nbEnAttente: sessionsActives.filter(s => s.statut === "waiting").length
    readonly property int nbEnCours: sessionsActives.filter(s => s.statut === "working").length
    readonly property int nbAutres: Math.max(0, nbActives - 1)
    readonly property var principaleActive: sessionsActives.length ? sessionsActives[0] : null

    property string panneauEcran: ""
    property var panneauAncre: null
    property string panneauBord: "top"
    property string selectionId: ""
    property bool selectionManuelle: false
    property string ciblePanneau: ""
    readonly property bool panneauOuvert: panneauEcran !== "" && aActivite
    readonly property var sessionSelectionnee: sessionsActives.find(s => s.id === selectionId) || principaleActive
    signal panneauFerme(string ecran, bool rendreFocus)

    onSessionsActivesChanged: {
        if (sessionsActives.length === 0) {
            if (panneauEcran !== "" && ciblePanneau === "") fermerPanneau(false)
            selectionId = ""
            selectionManuelle = false
            return
        }
        if (ciblePanneau !== "" && sessionsActives.some(s => s.id === ciblePanneau)) {
            selectionId = ciblePanneau
            selectionManuelle = true
            ciblePanneau = ""
            oubliPanneau.stop()
            return
        }
        if (selectionManuelle && sessionsActives.some(s => s.id === selectionId)) return
        selectionId = sessionsActives[0].id
        selectionManuelle = false
    }

    function ouvrirPanneau(ecran, ancre, bord, sid) {
        Etat.fermer()
        Etat.fermerControle()
        panneauAncre = ancre || null
        panneauBord = bord || "top"
        panneauEcran = ecran || ""
        if (sid && sessionsActives.some(s => s.id === sid)) {
            selectionId = sid
            selectionManuelle = true
        } else if (!selectionManuelle || !sessionsActives.some(s => s.id === selectionId)) {
            selectionId = principaleActive ? principaleActive.id : ""
            selectionManuelle = false
        }
        lecture.reload()
    }
    function montrerDansPanneau(ecran, sid, ancre, bord) {
        Etat.fermer()
        Etat.fermerControle()
        cible = sid
        ciblePanneau = sid
        panneauAncre = ancre || null
        panneauBord = bord || "top"
        panneauEcran = ecran || ""
        oubliPanneau.restart()
        lecture.reload()
        if (sessionsActives.some(s => s.id === sid)) {
            selectionId = sid
            selectionManuelle = true
            ciblePanneau = ""
            oubliPanneau.stop()
        }
    }
    function basculerPanneau(ecran, ancre, bord) {
        if (panneauOuvert && panneauEcran === ecran) { fermerPanneau(false); return }
        ouvrirPanneau(ecran, ancre, bord, "")
    }
    function fermerPanneau(rendreFocus) {
        var ecran = panneauEcran
        panneauEcran = ""
        panneauAncre = null
        selectionManuelle = false
        cible = ""
        ciblePanneau = ""
        oubliPanneau.stop()
        if (ecran !== "") panneauFerme(ecran, !!rendreFocus)
    }
    function selectionnerSession(sid) {
        if (!sid) return
        cible = ""
        selectionId = String(sid)
        selectionManuelle = true
    }
    Timer { id: oubliPanneau; interval: 4000; onTriggered: { a.ciblePanneau = ""; if (!a.aActivite && a.panneauEcran !== "") a.fermerPanneau(false) } }

    function ageCourt(t) {
        var s = Math.max(0, Math.round(Etat.maintenant.getTime() / 1000 - (t || 0)))
        if (s < 2) return Reglages.t("maint.", "now")
        if (s < 60) return s + " s"
        if (s < 3600) return Math.floor(s / 60) + " min"
        return Math.floor(s / 3600) + " h"
    }

    function sessionActive(s) {
        if (!s || s.agent === "assistant") return false
        var age = Etat.maintenant.getTime() / 1000 - (s.maj || 0)
        if (s.etat === "travail") return age < borneTravailPour(s)
        if (s.etat === "demande" || s.etat === "terminal") return age < 900
        return false
    }
    readonly property var enCours: sessions.filter(s => sessionActive(s))
    readonly property bool travaille: enCours.length > 0
    readonly property var principale: enCours.length ? enCours[0] : (sessions.length ? sessions[0] : null)
    // Page de l'île : tant qu'une session a fait quelque chose il y a moins de 30 min, attend ta réponse (aussi vieille
    // soit la question), ou vient d'être demandée (notification « Voir »)
    readonly property bool aPage: attendTerminal || sessionsVisibles.some(s => s.etat !== "pret"
        && (s.id === cible || Etat.maintenant.getTime() / 1000 - (s.maj || 0) < 1800))
    // Une question laissée dans le terminal ne quitte pas la pilule tant qu'elle n'est pas traitée (6 h au plus, comme
    // nc-claude, au cas où l'agent aurait été tué sans prévenir)
    function attendReponse(s) { return !!s && s.etat === "terminal" && Etat.maintenant.getTime() / 1000 - (s.maj || 0) < 6 * 3600 }
    readonly property bool attendTerminal: sessions.some(s => attendReponse(s))

    FileView {
        id: lecture
        path: a.dossier + "/etat.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            var t = text()
            if (t === a.brut) return                     // inchangé : rien à redessiner (texte en cours de saisie gardé)
            a.brut = t
            try { a.donnees = JSON.parse(t) } catch (e) {}
            Qt.callLater(() => {
                if (lecture.watchChanges) {
                    lecture.watchChanges = false
                    lecture.watchChanges = true
                }
            })
            Qt.callLater(a.versCible)
        }
    }
    property string brut: ""
    // Le fichier est remplacé d'un coup à chaque étape, et la surveillance de Quickshell finit par le perdre (l'île ne
    // voyait plus du tout Claude) : relu aussi régulièrement, vite pendant le travail
    // Écran éteint ou verrouillé : suspendu (relu dès le réveil) ; au repos, un filet lent suffit (la surveillance voit les changements)
    Timer { interval: a.travaille || a.aActivite || a.demande !== null ? 1200 : 10000; repeat: true; running: Etat.ecranVu; triggeredOnStart: true; onTriggered: lecture.reload() }

    // Fin d'une session (« Claude a terminé ») et demande dans le terminal : réaction de la pilule
    property var avant: ({})
    property string dernierFini: ""
    property string dernierFiniAgent: "claude"
    // Titre de la page : selon les agents suivis
    readonly property string titreAgent: sessionsVisibles.length && sessionsVisibles.every(s => agent(s) === agent(sessionsVisibles[0])) ? agent(sessionsVisibles[0]) : ""
    readonly property string titre: titreAgent !== "" ? ias[titreAgent].titre : Reglages.t("Agents IA", "AI Agents")
    readonly property var attend: sessions.find(s => attendReponse(s)) || null
    onSessionsChanged: {
        var n = {}
        for (let i = 0; i < sessions.length; i++) {
            let s = sessions[i], e = avant[s.id]
            n[s.id] = s.etat
            if (e && e !== s.etat && s.etat === "fini") { dernierFini = s.projet; dernierFiniAgent = agent(s); Etat.activite("claude-fini", 4500) }
        }
        avant = n
    }

    // L'île sur cette session (notification « Voir » d'un agent qui t'attend) : sa demande avec ses choix en haut de la
    // page, sinon sa carte en premier, avec le texte entier de sa question. L'état est relu (la notification est
    // souvent plus récente que la dernière lecture) : la page s'ouvre dès que la session y est
    function montrer(sid) {
        cible = sid
        allerCible = true
        oubli.restart()
        lecture.reload()
        versCible()
    }
    function versCible() {
        if (!allerCible || Etat.ecranOuvert === "" || Etat.vues.indexOf("claude") < 0) return
        allerCible = false
        Etat.aller("claude")
    }
    Timer { id: oubli; interval: 4000; onTriggered: a.allerCible = false }
    // Clic sur la pilule fermée pendant qu'un agent attend dans son terminal : sa question, directement ; faux sinon
    function ouvrirAttente(ecran) {
        if (!attend) return false
        var sid = attend.id
        Etat.basculer(ecran, false)
        cible = sid
        Etat.aller("claude")
        return true
    }
    Connections { target: Etat; function onEcranOuvertChanged() { if (Etat.ecranOuvert === "") { a.cible = ""; a.allerCible = false } } }

    function repondre(id, choix) {
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$1\" && printf %s \"$2\" > \"$1/$3\"; exec \"$4\" purger", "sh", dossier + "/reponses", choix, id,
                                 Quickshell.env("HOME") + "/.local/bin/nc-claude"])
    }
    // Écrire à l'agent depuis l'île : tapé dans son terminal kitty, puis Entrée (nc-claude ecrire). Un refus (autorisation qui
    // attend, agent parti) est écrit sur stderr : la page rend alors le texte avec la raison.
    signal ecritureRefusee(string id, string texte, string raison)
    readonly property bool ecritureEnCours: ecriture.running
    function ecrire(id, texte) {
        if (texte.trim() === "" || ecriture.running) return
        ecriture.envoi = { id: id, texte: texte }
        ecriture.command = [Quickshell.env("HOME") + "/.local/bin/nc-claude", "ecrire", id, texte]
        ecriture.running = true
    }
    Process {
        id: ecriture
        property var envoi: ({})
        stderr: StdioCollector {
            onStreamFinished: {
                var raison = text.trim().split("\n").pop().replace(/^nc-(claude|agents) ?: /, "")
                if (raison !== "") a.ecritureRefusee(ecriture.envoi.id, ecriture.envoi.texte, raison)
            }
        }
    }
    // Son terminal, et dans kitty son onglet ; ramené s'il est réduit (nc-claude aller)
    function allerTerminal(pid, shell) {
        if (pid > 0) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/nc-claude", "aller", String(pid), String(shell || 0)])
    }
    function depuis(t) {
        var s = Math.max(0, Math.round(Etat.maintenant.getTime() / 1000 - (t || 0)))
        if (Reglages.en) return s < 60 ? "just now" : (s < 3600 ? Math.floor(s / 60) + " min ago" : Math.floor(s / 3600) + " h ago")
        return s < 60 ? "à l'instant" : (s < 3600 ? "il y a " + Math.floor(s / 60) + " min" : "il y a " + Math.floor(s / 3600) + " h")
    }
    function libelle(s) {
        if (Reglages.en)
            return ({ travail: "Working", demande: "Waiting for your answer", terminal: "Waiting in the terminal", attente: "Your turn",
                      fini: "Finished " + depuis(s.fin), pret: "Ready" })[s.etat] || s.etat
        return ({ travail: "Travaille", demande: "Attend ta réponse", terminal: "T'attend dans le terminal", attente: "À toi",
                  fini: "Terminé " + depuis(s.fin), pret: "Prêt" })[s.etat] || s.etat
    }
}
