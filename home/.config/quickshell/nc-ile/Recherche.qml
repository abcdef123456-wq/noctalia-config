// Lanceur de l'île (Super + R) : la pilule s'étire et les résultats s'ajoutent sous la saisie.
// ↑ ↓ pour choisir, Entrée pour lancer, Échap pour refermer.
// Trois espaces stricts, jamais mêlés : Applis (applis, fenêtres ouvertes, dock), Fichiers (nc-apps files, lancé
// seulement dans cet espace), Actions (tout le reste : préfixes, calculs, pages, réglages, IA…). Tab / Maj + Tab ou un
// clic changent d'espace ; ← → aussi quand la saisie est vide (ou avec Ctrl). Un préfixe tapé mène aux Actions, un
// calcul aussi quand aucune appli ne correspond vraiment (sauf espace choisi à la main).
// Appli déjà ouverte : Entrée en ouvre une nouvelle fenêtre, Ctrl + Entrée amène sur celle qui est ouverte (inversé avec
// SPOTLIGHT_ENTREE=aller dans nc-reglages).
// On trouve : fenêtres ouvertes, applications (les plus utilisées d'abord), actions (verrouiller, mode jeu…), pages
// de l'île (son, Wi-Fi…), calculs et conversions (« 1,5 h en min », « 100 € en $ »), fichiers du dossier personnel.
// Préfixes : « g » Google, « yt » YouTube, « w » Wikipédia, « > » commande dans le terminal, « ? » question à une IA
// (réponse dans le Spotlight ; sa commande proposée se lance avec Entrée, un choix proposé par JARVIS part comme question
// suivante : nc-demander), « ! » l'IA sur le texte
// sélectionné ou copié (résumer, traduire, corriger… ou une consigne libre : nc-ia texte), « @ » l'IA qui agit (un plan
// d'actions permises, chacune faite seulement avec Entrée : nc-ia agir, réglage IA_ACTIONS), « + » logiciel à installer
// (dépôts de la distribution, AUR avec paru ou yay, Flatpak : nc-logiciels ; Entrée ouvre un terminal qui l'installe).
// Sans préfixe, deux logiciels à installer dont le nom commence par la saisie s'ajoutent en bas (SPOTLIGHT_PAQUETS).
// Une saisie qui commence par un programme (htop, ping…) propose aussi de la lancer dans le terminal.
// Emoji : « : » puis un mot (« :coeur », « :rire », « :heart ») ; Entrée copie l'emoji (wl-copy) et referme. Les récents d'abord.
// Liste lue à la première frappe de « : » seulement (Emoji.qml). Réglage SPOTLIGHT_EMOJI.
// Action secondaire d'un résultat (champ facultatif suppr: { libelle, f }, une session par exemple) : Suppr (curseur en fin
// de saisie) ou Maj + Suppr, ou le rond « − » de la ligne, demande confirmation sur la ligne même ; Entrée la fait, Échap
// ou une autre ligne l'annule, le Spotlight reste ouvert.
// Questions sur la config (« ? question », ou une phrase comme « comment changer le fond d'écran ») : réponses
// instantanées de l'index de nc-aide-config (réglages, raccourcis, commandes, documentation), sans IA ; « Demander à
// l'IA » reste en dernier. Réglage SPOTLIGHT_AIDE.
// Dock (issue #16) : sur une appli, clic droit ou Alt + P l'épingle au dock de Noctalia, ou l'en retire (nc-dock) ; un
// bref retour en tête des résultats, le Spotlight reste ouvert.
// « Que se passe-t-il ? » (ou « ça marche pas », « diagnostic », « what's wrong »…, et sous « ? » vide) : le bilan du
// bureau (nc-diag --json --rapide), expliqué par l'IA si elle est permise (nc-ia diagnostic --json), et des réparations
// tirées de la table de nc-diag, chacune faite seulement avec Entrée ou un clic (nc-diag reparer ID) : Diagnostic.qml.
// « port 8080 » (qui écoute, TCP et UDP) et « processus firefox » (tes processus) : nc-processus, en lecture seule ;
// leurs lignes s'ajoutent en tête des actions ordinaires (calculs, réglages restent dessous).
// Applications et fichiers : ~/.local/bin/nc-apps ; historique partagé avec le lanceur Noctalia (usage.json).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.UPower
import "AideConfig.js" as Aide
import "Saisies.js" as Saisies

Item {
    id: r
    property bool actif: false
    property bool atlas: false
    readonly property bool chenal: atlas && PetalePanneaux.kanagawa
    readonly property bool atelier: atlas && PetalePanneaux.gruvbox
    readonly property bool cour: atlas && PetalePanneaux.dracula
    readonly property bool salon: atlas && PetalePanneaux.catppuccin
    readonly property bool aluminium: atlas && PetalePanneaux.apple
    readonly property bool regieVideo: atlas && PetalePanneaux.vapeur
    readonly property bool enseigne: atlas && PetalePanneaux.tokyo
    readonly property bool pointDeFuite: atlas && PetalePanneaux.synthwave
    readonly property bool planDeCoupe: atlas && PetalePanneaux.soleil
    readonly property QtObject paletteAtlas: PetalePanneaux.paletteLanceur
    property bool ongletsEnLigne: false
    readonly property int hauteurLigne: atlas ? 29 : 42
    readonly property int marge: cour || salon || aluminium ? Math.min(17, width / 10) : atlas ? 10 : 18
    readonly property int espaceResultats: atlas ? 4 : 8
    readonly property int espaceReponse: atlas ? 6 : 10
    readonly property int hauteurVoulue: barre.height + (ongletsEnLigne ? 0 : onglets.height)
                                         + (zoneReponse.visible ? zoneReponse.height + espaceReponse : 0)
                                         + (resultats.length > 0 ? espaceResultats + resultats.length * hauteurLigne
                                           + (resultats.length - 1) * liste.spacing + (atlas ? 5 : 11) : 0) + pied.height
    readonly property string invite: !atlas ? "" : PetalePanneaux.retro || PetalePanneaux.pluieVerte ? ">"
        : atelier || PetalePanneaux.themePapier || PetalePanneaux.matrice ? "/" : ""

    // Les espaces (Fichiers seulement avec SPOTLIGHT_FICHIERS) ; espaceManuel : choisi au clavier ou à la souris,
    // espaceChoisi : lequel (retrouvé dès qu'un préfixe passager, « note » de « notebook », est dépassé)
    readonly property bool fichiersActifs: Reglages.val("SPOTLIGHT_FICHIERS", "oui") !== "non"
    readonly property var espaces: fichiersActifs ? ["applis", "fichiers", "actions"] : ["applis", "actions"]
    property string espace: "applis"
    property bool espaceManuel: false
    // Une Entrée en attente des applis visait l'espace quitté : jamais rejouée sur un autre, que le changement vienne
    // d'une touche, d'un clic, d'un calcul ou de liens lus en retard
    onEspaceChanged: entreeEnAttente = false
    property string espaceChoisi: "applis"
    function changerEspace(nom) {
        if (espaces.indexOf(nom) < 0) return
        espace = nom; espaceChoisi = nom; espaceManuel = true; sel = 0; annulerSuppr()
        attente.restart(); attentePaquets.restart()
        chercher()
    }
    function espaceSuivant(d) { changerEspace(espaces[(espaces.indexOf(espace) + d + espaces.length) % espaces.length]) }
    // Une saisie qui ne vit que dans les Actions : préfixes, raccourcis web, note, mdp, session, heure d'une ville connue, port,
    // question… (« time machine » : ville inconnue, une recherche ordinaire)
    function estPrefixeAction(t) {
        return /^([?!@>+;:]|(g|yt|w)\s|(notes?|rappels?|reminders?|sessions?|mdp|password)(\s|$))/i.test(t)
               || !!Saisies.lienWeb(t, liensWeb) || !!Saisies.demandeProcessus(t) || Saisies.zoneVille(Saisies.villeHeure(t), zonesHeure) !== ""
               || Saisies.demandeHorloges(t) || Aide.estQuestion(t) || estDiag(t)
    }
    // Une saisie que qalc peut calculer (« 2+2 », « 1,5 h en min », « jours jusqu'au 25/12 »)
    function estCalcul(t) {
        return Reglages.val("SPOTLIGHT_CALCULS", "oui") !== "non"
               && (Saisies.dateQalc(t, Date.now()) !== "" || /\d/.test(t) && /[-+*/^%()√]|\s(en|to|in)\s|sqrt|sin|cos|log/.test(t))
    }
    // Un préfixe mène aux Actions ; sinon le calcul est le seul à pouvoir déroger à l'espace de départ.
    function routerEspace() {
        if (estPrefixeAction(q)) espace = "actions"
        else if (espaceManuel) espace = espaces.indexOf(espaceChoisi) >= 0 ? espaceChoisi : "applis"
        // un calcul déjà passé dans Actions y reste pendant qu'on le tape (pas d'aller-retour des onglets à chaque touche)
        else if (!(espace === "actions" && (calculEnAttente || calcul !== ""))) espace = "applis"
    }
    // Liens web ou zones lus après la saisie : le préfixe qu'ils reconnaissent change l'espace
    function rerouter() {
        var avant = espace
        routerEspace()
        if (espace !== avant) sel = 0
        chercher()
    }

    // Question à une IA (« ? … ») : réponse, et la commande qu'elle propose
    property var execs: Object.create(null)  // programmes du PATH (saisie qui commence par une commande) ; sans prototype : « constructor » n'en est pas un
    property string nomIA: ""
    // L'IA de « ! » et « @ » (usage texte de nc-ia : toujours sans outils, jamais JARVIS) : peut différer de celle de « ? »
    property string nomIATexte: ""
    property string agentIA: "claude"        // logo (Etincelle) de l'IA qui répondrait à la prochaine question
    property string iaReponse: ""            // l'IA qui a vraiment répondu (repli compris) et son logo
    property string agentReponse: "claude"
    property bool iaCoupee: false            // aucune IA (réglage général, ou « IA du Spotlight : Aucune »)
    property bool modeTexte: false           // la réponse en cours est celle d'une action sur le texte (« ! »)
    property string texteSource: ""          // « ! » sur ce texte-là (une entrée du presse-papiers de l'île), sinon la sélection
    property string texteEnvoi: ""           // le texte écrit sur l'entrée standard de nc-ia au démarrage de la demande
    readonly property bool texteActif: !Reglages.iaCoupee && Reglages.val("IA_TEXTE", "oui") !== "non"
    readonly property var actionsTexte: [
        { id: "resumer", t: Reglages.t("Résumer", "Summarize"), k: "résumer résumé synthèse summarize summary tldr", g: "short_text" },
        { id: "traduire", t: Reglages.t("Traduire", "Translate"), k: "traduire traduction anglais français translate translation english french", g: "translate" },
        { id: "corriger", t: Reglages.t("Corriger l'orthographe", "Fix Spelling and Grammar"), k: "corriger orthographe grammaire fautes fix spelling grammar typos", g: "spellcheck" },
        { id: "reformuler", t: Reglages.t("Reformuler", "Rephrase"), k: "reformuler simplifier clarifier réécrire rephrase rewrite simplify", g: "edit_note" },
        { id: "expliquer", t: Reglages.t("Expliquer", "Explain"), k: "expliquer comprendre code erreur explain understand error", g: "lightbulb" },
        { id: "repondre", t: Reglages.t("Rédiger une réponse", "Draft a Reply"), k: "répondre réponse mail courriel message reply answer email", g: "reply" }
    ]
    property string questionPosee: ""
    property string reponse: ""
    property string commandeIA: ""
    // Réponse en échec (ligne {"erreur": true} du flux, ou code de sortie ≠ 0) : l'erreur à part, jamais proposée à la
    // copie ni comme commande à lancer (revue B2-08)
    property string erreurIA: ""
    // Choix proposés par JARVIS (ligne {"choices": […]} du flux, issue #7) : des lignes de résultat ; Entrée en envoie un
    // comme question suivante
    property var choixIA: []
    function repondreChoix(c) { champ.text = "? " + c; champ.cursorPosition = champ.text.length; demander(c) }
    // Connexion internet (NetworkManager, suivie sans rien lancer) : hors ligne, l'IA disparaît et revient toute seule.
    // Inconnue (pas de NetworkManager) : considérée comme là.
    readonly property bool enLigne: Connexion.enLigne
    onEnLigneChanged: if (actif) lireIA.running = true          // l'IA disponible change avec la connexion
    // Pas d'IA joignable parce que la connexion manque (une IA locale, Ollama, reste proposée : nomIA n'est pas « - »)
    readonly property bool horsLigne: nomIA === "-" && !enLigne
    readonly property var ligneHorsLigne: ({ titre: Reglages.t("Pas de connexion internet", "No internet connection"),
                                             sous: Reglages.t("L'IA revient dès que la connexion revient", "AI comes back as soon as the connection does"),
                                             glyphe: "wifi_off", garder: true, f: () => {} })
    // Pourquoi l'IA ne répond pas : coupée dans les réglages
    readonly property string motifCoupee: Reglages.t("L'IA est désactivée", "AI is turned off")
    readonly property bool reflechit: demandeur.running || agent.running
    // « @ » : le plan de l'IA (nc-ia agir --json), puis chaque action confirmée par Entrée (nc-ia executer)
    property var plan: null
    property bool ignoreDemandeur: false
    property bool ignoreAgent: false
    property var pointeur: null          // dernière position de la souris dans la fenêtre (null : inconnue)
    // Position de la souris en coordonnées de la fenêtre : la sélection ne suit que si elle a bougé
    function survol(i, p) {
        if (pointeur !== null && (pointeur.x !== p.x || pointeur.y !== p.y)) sel = i
        pointeur = { x: p.x, y: p.y }
    }
    property bool modeAgent: false
    property string porteeAgent: ""      // « Organiser ce bureau » : le plan ne peut toucher que ce bureau
    readonly property bool agentPermis: !Reglages.iaCoupee && Reglages.val("IA_ACTIONS", "non") === "confirmer"
    function lancerAgent(demande) {
        if (demande === "" || agent.running) return
        questionPosee = q; reponse = ""; commandeIA = ""; modeTexte = false; modeAgent = true; plan = null
        iaReponse = nomIATexte; agentReponse = agentIA
        agent.command = [Etat.bin + "nc-ia", "agir", "--json"].concat(porteeAgent !== "" ? ["--bureau", porteeAgent] : []).concat([demande])
        agent.running = true
        chercher()
    }
    Timer { id: relireAgent; interval: 700; onTriggered: r.chercher() }      // après l'autorisation : le fichier relu
    function executerPlan(n) {
        if (!plan || executeur.running) return
        executeur.command = [Etat.bin + "nc-ia", "executer", plan.id].concat(n === null ? [] : [String(n)]).concat(["--json"])
        executeur.running = true
    }
    Process {
        id: agent
        stdout: StdioCollector { id: sortieAgent }
        stderr: StdioCollector { id: erreurAgent }
        onExited: code => {
            if (r.ignoreAgent) { r.ignoreAgent = false; return }
            var d = null
            try { d = JSON.parse(sortieAgent.text) } catch (e) {}
            if (code === 0 && d) { r.plan = d; r.reponse = d.reponse || Reglages.t("Plan prêt.", "Plan ready."); r.iaReponse = d.ia || r.iaReponse; r.agentReponse = d.agent || r.agentReponse }
            else { r.plan = { actions: [], refus: [] }; r.reponse = erreurAgent.text.trim() || Reglages.t("L'IA n'a pas pu proposer de plan.", "The AI couldn't propose a plan.") }
            r.chercher()
        }
    }
    Process {
        id: lireNotes
        command: [Etat.bin + "nc-note", "liste", "20"]
        stdout: StdioCollector {
            onStreamFinished: {
                var d = null
                try { d = JSON.parse(text) } catch (e) {}
                r.notes = d && Array.isArray(d.notes) ? d.notes.filter(x => x && typeof x.texte === "string").slice(0, 20) : []
                r.notesLues = true
                r.chercher()
            }
        }
    }
    Process {
        id: noteur
        command: [Etat.bin + "nc-note", "ajouter"]
        stdout: StdioCollector { id: sortieNote }
        onStarted: { write(r.noteEnvoi); r.noteEnvoi = ""; stdinEnabled = false }
        onExited: code => {
            var d = {}
            try { d = JSON.parse(sortieNote.text) || {} } catch (e) {}
            if (code === 0) { r.notesLues = false; champ.text = "notes"; return }    // la liste, avec la nouvelle en tête
            r.noteErreur = d.erreur === "trop_long" ? Reglages.t("Note trop longue (1000 caractères au plus) : rien n'est noté.", "Note too long (1000 characters at most): nothing noted.")
                         : d.erreur === "vide" ? Reglages.t("Note vide : rien n'est noté.", "Empty note: nothing noted.")
                         : Reglages.t("Note non enregistrée (", "Note not saved (") + (typeof d.message === "string" ? d.message.slice(0, 120) : "code " + code) + ")"
            r.chercher()
        }
    }
    Process {
        id: executeur
        stdout: StdioCollector { id: sortieExec }
        stderr: StdioCollector { id: erreurExec }
        onExited: code => {
            // Coupé en route (IA ou ses actions) : le plan gardé arrive quand même (ce qui est fait est montré fait),
            // et l'erreur dit pourquoi le reste ne s'est pas fait
            var lu = true
            try { r.plan = JSON.parse(sortieExec.text) } catch (e) { lu = false }
            if (!lu || code !== 0) r.reponse = erreurExec.text.trim() || r.reponse
            r.chercher()
        }
    }
    function demander(question) {
        if (question === "" || demandeur.running) return
        questionPosee = question; reponse = ""; commandeIA = ""; erreurIA = ""; choixIA = []; modeTexte = false; modeAgent = false; iaReponse = nomIA; agentReponse = agentIA
        demandeur.command = [Etat.bin + "nc-demander", "--flux", question]
        demandeur.running = true
        chercher()
    }
    // « ! » : une action (ou une consigne libre) sur le texte sélectionné, sinon copié ; le résultat se copie avec Entrée
    function demanderTexte(action) {
        if (action === "" || demandeur.running) return
        questionPosee = q; reponse = ""; commandeIA = ""; erreurIA = ""; choixIA = []; modeTexte = true; modeAgent = false; iaReponse = nomIATexte; agentReponse = agentIA
        demandeur.command = [Etat.bin + "nc-ia", "texte", action, "--flux"].concat(texteSource !== "" ? ["--stdin"] : [])
        texteEnvoi = texteSource
        demandeur.stdinEnabled = texteSource !== ""
        demandeur.running = true
        chercher()
    }
    // « Que se passe-t-il ? » : le bilan affiché tant que la saisie ne change pas (diagPour)
    property bool modeDiag: false
    property string diagPour: ""
    Diagnostic {
        id: diag
        iaPermise: !Reglages.iaCoupee && !r.iaCoupee && r.nomIA !== "-"
        onChange: r.chercher()
    }
    function lancerDiagnostic() { diagPour = q; modeDiag = true; sel = 0; diag.lancer(); chercher() }
    // Une saisie qui demande ce qui cloche (sans accents ni majuscules ; « diag » et le début de « diagnostic » aussi)
    function estDiag(t) {
        let s = sansAccents(t).replace(/[’‘`]/g, "'").replace(/[?!.,;:«»"]+/g, " ").replace(/\s+/g, " ").trim()
        if (/(^| )que se passe|qu'?est[- ]ce qui (cloche|va pas|ne va pas|se passe)|(^| )ca (ne )?marche (pas|plus)|rien ne marche|reparer le bureau|what'?s (wrong|going on)|what is (wrong|going on)|troubleshoot/.test(s)) return true
        return s.split(" ").some(m => m.length >= 4 && ("diagnostic".startsWith(m) || "diagnostique".startsWith(m)))
    }
    readonly property var ligneDiag: ({ titre: Reglages.t("Que se passe-t-il ?", "What's going on?"),
                                        sous: Reglages.t("Vérifier le bureau, proposer des réparations", "Check the desktop, suggest fixes"),
                                        glyphe: "monitor_heart", garder: true, f: () => r.lancerDiagnostic() })
    // Les lignes du bilan : les réparations (Entrée pour chacune), ce qui n'a pas de réparation, puis le bilan complet
    function lignesDiag() {
        if (diag.etape === "verif")
            return [{ titre: Reglages.t("Vérification du bureau…", "Checking the desktop…"), sous: "nc-diag", glyphe: "hourglass_top", garder: true, f: () => {} }]
        let l = [], tab = diag.table(), restantes = diag.restantes()
        if (diag.ordre.length >= 2)
            l.push(restantes.length === 0
                   ? { titre: Reglages.t("✓ Tout est réparé", "✓ Everything is fixed"), sous: diag.ordre.length + Reglages.t(" réparations", " fixes"), glyphe: "check_circle", garder: true, f: () => {} }
                   : diag.reparationEnCours
                   ? { titre: Reglages.t("Tout réparer", "Fix Everything"), sous: Reglages.t("En cours…", "In progress…"), glyphe: "hourglass_top", garder: true, f: () => {} }
                   : { titre: Reglages.t("Tout réparer", "Fix Everything"), glyphe: "done_all", garder: true, aide: Reglages.t("↵ confirmer", "↵ confirm"),
                       sous: restantes.length + Reglages.t(" réparations", " fixes") + (restantes.some(id => diag.fermeIle(id)) ? Reglages.t(" · l'île en dernier", " · the island last") : ""),
                       f: () => diag.toutReparer() })
        diag.ordre.forEach(id => {
            let x = tab[id], fait = diag.faits[id]
            let libelle = String(x.libelle || id)
            if (fait && fait.ok)
                l.push({ titre: "✓ " + libelle, sous: fait.deja ? Reglages.t("Déjà en ordre", "Already fine") : (fait.texte || Reglages.t("Fait", "Done")).slice(0, 60),
                         glyphe: "check_circle", garder: true, f: () => {} })
            else if (diag.enCours === id)
                l.push({ titre: libelle, sous: Reglages.t("En cours…", "In progress…"), glyphe: "hourglass_top", garder: true, f: () => {} })
            else if (diag.file.indexOf(id) >= 0)
                l.push({ titre: libelle, sous: Reglages.t("En attente", "Waiting"), glyphe: "schedule", garder: true, f: () => {} })
            else if (fait)
                l.push({ titre: "✗ " + libelle, sous: (fait.texte || Reglages.t("Échec, réessaie", "Failed, try again")).slice(0, 60), glyphe: "error", garder: true,
                         aide: Reglages.t("↵ réessayer", "↵ try again"), f: () => diag.reparer(id) })
            else
                l.push({ titre: libelle, glyphe: "build", garder: true,
                         sous: x.ferme_ile ? Reglages.t("⚠ L'île se ferme et revient", "⚠ The island closes and comes back")
                                           : x.danger ? Reglages.t("⚠ À confirmer", "⚠ To confirm") : Reglages.t("À confirmer", "To confirm"),
                         f: () => diag.reparer(id) })
        })
        // Ce que nc-diag ne sait pas réparer (une erreur de config…) : dit tel quel, 4 au plus
        let sans = diag.constats().filter(c => !(Array.isArray(c.reparations) && c.reparations.some(id => diag.permis(id))))
        sans.slice(0, 4).forEach(c => {
            let quoi = String(c.quoi || "")
            l.push({ titre: String(c.texte || ""), glyphe: c.niveau === "faux" ? "error" : "warning", garder: true, f: () => {},
                     sous: quoi !== "" ? (quoi.length > 60 ? quoi.slice(0, 58) + "…" : quoi)
                                       : c.niveau === "faux" ? Reglages.t("À corriger", "To fix") : Reglages.t("À améliorer", "To improve") })
        })
        l.push({ titre: Reglages.t("Voir le bilan complet", "See the Full Check"), glyphe: "list_alt",
                 sous: Reglages.t("Dans le terminal", "In the terminal") + (sans.length > 4 ? " · " + (sans.length - 4) + Reglages.t(" autre(s)", " more") : ""),
                 f: () => r.lancerCommande("nc-diag") })
        l.push({ titre: Reglages.t("Copier le rapport", "Copy the Report"), glyphe: "content_copy",
                 sous: Reglages.t("Pour demander de l'aide", "To ask for help"), f: () => Quickshell.execDetached([Etat.bin + "nc-diag", "rapport"]) })
        return l
    }
    // Dans le terminal, avec le PATH de l'utilisateur (l'île n'a que celui du système)
    function lancerCommande(c) { Quickshell.execDetached(["kitty", "--hold", "sh", "-c", "PATH=\"$HOME/.local/bin:$HOME/bin:$PATH\"; " + c]) }

    property var applis: []
    property var sessions: []                // dispositions enregistrées (nc-session) : « session NOM » ou leur nom
    // Note rapide (nc-note) : « note TEXTE » l'ajoute, « note » ou « notes » seul montre les dernières ; le texte passe
    // par l'entrée standard de nc-note, jamais par argv ni par un shell
    property var notes: []
    property bool notesLues: false
    property string noteErreur: ""
    property string noteEnvoi: ""
    function noter(t) {
        if (noteur.running || t.trim() === "") return
        noteEnvoi = t; noteErreur = ""
        noteur.stdinEnabled = true
        noteur.running = true
    }
    function ouvrirNotes() { Quickshell.execDetached([Etat.bin + "nc-note", "ouvrir"]) }
    property var fenetres: []
    property var usage: ({})
    property var fichiers: []
    property string calcul: ""
    property bool calculEnAttente: false     // dès la frappe, jusqu'à la réponse de qalc pour cette saisie (même vide)
    // « heure tokyo » : les zones de zone1970.tab (lues au premier « heure … »), puis la réponse de date pour la zone demandée
    property bool zonesVoulues: false
    // Raccourcis web de l'utilisateur (liens-web.conf) : lus une seule fois, à la première ouverture
    property bool liensVoulus: false
    property var liensWeb: []
    // Snippets (snippets.conf) : lus seulement quand la saisie commence par « ; », oubliés dès qu'elle n'y commence plus
    property var snippets: []
    property bool retourSnippet: false             // vrai : la dernière copie a échoué
    property var zonesHeure: []
    property string heureZone: ""
    property string heureSortie: ""
    readonly property string heureVille: Saisies.villeHeure(q)
    readonly property bool horloges: Saisies.demandeHorloges(q)
    property string horlogesCle: ""
    property var horlogesSorties: []
    property var resultats: []
    // Aide sur la config : l'index (nc-aide-config index, refait seulement si une source a changé), et la réponse affichée
    readonly property bool aideActive: Reglages.val("SPOTLIGHT_AIDE", "oui") !== "non"
    property var aide: null
    property string reponseAide: ""
    property string titreAide: ""
    FileView {
        id: indexAide
        path: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/nc/aide-config.json"
        printErrors: false
        onLoaded: { try { r.aide = Aide.preparer(JSON.parse(text())) } catch (e) { r.aide = null } r.chercher() }
    }
    Process { id: majAide; command: [Etat.bin + "nc-aide-config", "index"]; onExited: indexAide.reload() }
    function reponsesAide(question, nombre) { return aideActive && aide ? Aide.chercher(aide, question, nombre) : [] }
    function itemAide(e, s) {
        var court = t => t.length > 80 ? t.slice(0, 78) + "…" : t
        if (e.type === "reglage")
            return { titre: e.titre, sous: Reglages.t("Réglage · ", "Setting · ") + e.section + (e.valeur ? " · " + e.valeur : ""), glyphe: "tune", s: s,
                     aide: Reglages.t("↵ ouvrir le réglage", "↵ open the setting"), f: () => r.ouvrirReglage(e.titre) }
        if (e.type === "raccourci")
            return { titre: e.titre, sous: Reglages.t("Raccourci · ", "Shortcut · ") + e.touches, glyphe: "keyboard", s: s,
                     aide: Reglages.t("↵ le changer", "↵ change it"), f: () => r.ouvrirReglage(e.titre) }
        if (e.type === "commande")
            return { titre: e.titre, sous: court(e.texte), glyphe: "terminal", s: s, aide: Reglages.t("↵ son aide", "↵ its help"),
                     f: () => r.lancerCommande("nc-aide " + e.titre) }
        return { titre: e.titre, sous: court(e.texte), glyphe: "menu_book", s: s, garder: true, aide: Reglages.t("↵ lire", "↵ read"),
                 f: () => { r.titreAide = e.titre; r.reponseAide = e.texte } }
    }
    // La fenêtre des réglages, cherchant ce réglage (ou ce raccourci)
    function ouvrirReglage(nom) { Quickshell.execDetached(["qs", "-c", "nc-ile", "ipc", "call", "ile", "reglagesChercher", nom]) }

    // Logiciels à installer (nc-logiciels) : la liste et le terme qu'elle concerne
    property var paquets: []
    property string paquetsPour: ""
    // Emoji (« : coeur ») : la liste est lue à la première frappe de « : » (Emoji.qml)
    readonly property bool emojiActif: Reglages.val("SPOTLIGHT_EMOJI", "oui") !== "non"
    Emoji { id: emojis; onDonnees: if (r.emojiActif && r.q.startsWith(":")) r.chercher() }
    function copierEmoji(em) { Quickshell.execDetached(["wl-copy", "--", em]); emojis.noter(em) }
    readonly property string modePaquets: Reglages.val("SPOTLIGHT_PAQUETS", "auto")
    // Nombre de lignes de résultats (nc-reglages : SPOTLIGHT_RESULTATS, 3 à 10)
    readonly property int nbResultats: Math.max(3, Math.min(10, parseInt(Reglages.val("SPOTLIGHT_RESULTATS", "6")) || 6))
    property int sel: 0
    readonly property string q: champ.text.trim()
    // Suppression demandée sur la ligne confirmer (son titre retenu : une liste refaite entre-temps l'annule) ; -1 : aucune
    property int confirmer: -1
    property string titreConfirme: ""
    onSelChanged: annulerSuppr()                 // changer de ligne annule
    function demanderSuppr(i) {
        let x = resultats[i]
        if (!x || !x.suppr) return
        sel = i; confirmer = i; titreConfirme = x.titre
    }
    function annulerSuppr() { confirmer = -1; titreConfirme = "" }
    function confirmerSuppr() {
        let x = resultats[confirmer]
        annulerSuppr()
        if (x && x.suppr) x.suppr.f()
    }
    // Touche Suppr : sur la ligne choisie si elle se supprime et que la touche n'a rien à effacer dans la saisie (curseur
    // à la fin, rien de sélectionné) ; Maj + Suppr toujours. Faux : la touche revient à la saisie
    function toucheSuppr(maj) {
        let x = resultats[sel]
        if (!x || !x.suppr) return false
        if (!maj && (champ.cursorPosition < champ.text.length || champ.selectedText !== "")) return false
        demanderSuppr(sel)
        return true
    }
    // Échap : annule d'abord une suppression demandée, sinon referme
    // (ou, pendant que l'IA explique le bilan, coupe l'IA : le bilan reste)
    function echap() { if (confirmer >= 0) annulerSuppr(); else if (modeDiag && diag.iaEnCours) diag.couperIA(); else Etat.fermer() }

    // Chargée à la demande : déjà active à sa création (une seule initialisation, une fois tout créé) ; rouverte avant
    // d'être déchargée : réinitialisée au changement de « actif »
    property bool cree: false
    onActifChanged: { if (!actif) entreeEnAttente = false; else if (cree) demarrer() }     // fermé : une Entrée en attente ne vaut plus
    Component.onCompleted: { cree = true; if (actif) demarrer() }
    function demarrer() {
        texteSource = Etat.texteIA || ""; if (texteSource !== "") Etat.texteIA = ""
        var agirTout = !!Etat.agirAuto; if (agirTout) Etat.agirAuto = false
        porteeAgent = agirTout ? Etat.agirPortee : ""; Etat.agirPortee = ""
        modeDiag = false; diag.annuler()
        // Restes de la session d'avant (rouverte sans avoir été déchargée) : réponse, plan et questions repartent de zéro
        // (jamais l'exécuteur ni le bilan : une réparation en cours continue)
        // Leur fin arrive après : le résultat de l'ancien processus est ignoré (drapeaux lus par leurs gestionnaires de fin)
        pointeur = null
        ignoreDemandeur = demandeur.running; ignoreAgent = agent.running
        demandeur.running = false; agent.running = false
        reponse = ""; questionPosee = ""; plan = null; choixIA = []; erreurIA = ""; modeAgent = false; modeTexte = false
        commandeIA = ""; reponseAide = ""; confirmer = -1
        espaceManuel = false; espaceChoisi = "applis"
        champ.text = Etat.saisie; Etat.saisie = ""; sel = 0; fichiers = []; calcul = ""; calculEnAttente = estCalcul(q); entreeEnAttente = false; retourSession = null
        routerEspace()      // saisie inchangée depuis la dernière ouverture : onQChanged ne passe pas
        attente.restart()
        retourDock = null
        applisLues = false
        lireApplis.running = true
        lireDock.running = true
        lireFenetres.running = true
        lireSessions.running = true
        notesLues = false; noteErreur = ""
        liensVoulus = true
        if (fichierLiens.path !== "") fichierLiens.reload()      // un lien ajouté depuis la dernière ouverture
        if (fichierSnippets.path !== "") fichierSnippets.reload()
        if (Object.keys(execs).length === 0) lireExecs.running = true
        lireIA.running = true
        if (aideActive && !majAide.running) majAide.running = true
        // Demandé par un raccourci (organiser les fenêtres) : le plan tout de suite si l'IA a le droit d'agir, sinon la
        // ligne qui propose de l'autoriser
        if (agirTout && agentPermis && champ.text.startsWith("@")) Qt.callLater(() => r.lancerAgent(champ.text.slice(1).trim()))
        fichierUsage.reload()
        champ.forceActiveFocus()
        prendreClavier.essais = 0
        prendreClavier.restart()
    }
    // Curseur directement dans la barre : l'île ne reçoit le clavier de Hyprland qu'un instant après s'être ouverte,
    // la demande est donc répétée jusqu'à ce que la barre l'ait vraiment (1 s au plus)
    Timer {
        id: prendreClavier
        property int essais: 0
        interval: 60; repeat: true
        onTriggered: {
            if (!r.actif || champ.activeFocus || ++essais > 16) { stop(); return }
            champ.forceActiveFocus()
        }
    }

    Connections { target: Etat; function onValiderRecherche() { if (r.actif) r.valider(r.sel, false) } }

    // ── Sources ──
    Process {
        id: lireExecs
        command: ["sh", "-c", "IFS=:; for d in $HOME/.local/bin:$HOME/bin:$PATH; do ls -1 \"$d\" 2>/dev/null; done | sort -u"]
        stdout: StdioCollector { onStreamFinished: { var e = Object.create(null); text.split("\n").forEach(x => { if (x) e[x] = true }); r.execs = e; r.chercher() } }
    }
    Process {
        id: lireIA
        command: [Etat.bin + "nc-demander", "--ia", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                // Ancien nc-demander (pendant une mise à jour) : le nom seul, en texte
                try { let d = JSON.parse(text); r.nomIA = d.nom || "-"; r.nomIATexte = d.nom_texte || "-"; r.agentIA = d.agent || "claude"; r.iaCoupee = !!d.coupee }
                catch (e) { r.nomIA = text.trim() || "-"; r.nomIATexte = r.nomIA }
            }
        }
    }
    // Réponse affichée pendant qu'elle s'écrit ; à la fin, la ligne « $ … » devient la commande à lancer
    property string brut: ""
    Process {
        id: demandeur
        onStarted: if (demandeur.stdinEnabled) { write(r.texteEnvoi); r.texteEnvoi = ""; stdinEnabled = false }
        // Le code de sortie arrive avant la fin de running : l'échec est connu quand la réponse est mise en forme
        onExited: code => { if (!r.ignoreDemandeur && code !== 0 && r.erreurIA === "") r.erreurIA = Reglages.t("L'IA a échoué (code ", "The AI failed (code ") + code + ")" }
        onRunningChanged: {
            if (running) { r.brut = "" }
            else if (r.ignoreDemandeur) { r.ignoreDemandeur = false; r.brut = "" }
            else if (r.erreurIA !== "") {
                r.reponse = (r.brut.trim() ? r.brut.trim() + "\n\n" : "") + r.erreurIA
                r.commandeIA = ""
            }
            else if (r.modeTexte) {
                r.reponse = r.brut.trim() || Reglages.t("Pas de réponse.", "No answer.")
            }
            else {
                let l = r.brut.trim().split("\n")
                let c = l.length && l[l.length - 1].trim().startsWith("$ ") ? l.pop().trim().slice(2).trim() : ""
                r.reponse = l.join("\n").trim() || Reglages.t("Pas de réponse.", "No answer.")
                r.commandeIA = c
            }
            if (!running) lireIA.running = true      // la prochaine question peut aller à une autre IA (repli, choix)
            r.chercher()
        }
        stdout: SplitParser {
            onRead: ligne => {
                if (r.ignoreDemandeur) return      // l'IA arrêtée peut encore vider son tube avant sa fin
                try {
                    let d = JSON.parse(ligne)
                    if (d.ia) { r.iaReponse = d.ia; r.agentReponse = d.agent || r.agentReponse }    // repli compris
                    if (Array.isArray(d.choices))          // 5 au plus, de 80 caractères au plus, sans doublon
                        r.choixIA = d.choices.filter(x => typeof x === "string" && x.trim() !== "").map(x => x.trim().slice(0, 80))
                                             .filter((x, i, l) => l.indexOf(x) === i).slice(0, 5)
                    if (d.erreur === true) r.erreurIA = String(d.t || "").trim() || Reglages.t("L'IA a échoué", "The AI failed")
                    else r.brut += d.t || ""
                } catch (e) { return }
                r.reponse = r.brut
            }
        }
    }
    Process {
        id: lireApplis
        command: [Etat.bin + "nc-apps", "list"]
        onExited: r.applisLues = true
        stdout: StdioCollector {
            onStreamFinished: {
                try { r.applis = JSON.parse(text) } catch (e) {}
                r.applisLues = true
                r.chercher()
                // Entrée tapée avant que les applis soient chargées : validée maintenant, sur la liste complète
                if (r.entreeEnAttente) { r.entreeEnAttente = false; if (r.actif) r.valider(r.sel, false) }
            }
        }
    }
    Process {
        id: lireSessions
        command: [Etat.bin + "nc-session", "liste", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { r.sessions = JSON.parse(text) } catch (e) { r.sessions = [] } r.chercher() } }
    }
    function itemSession(x, s) {
        let nom = x.nom
        return { titre: Reglages.t("Session « ", "Session “") + nom + Reglages.t(" »", "”"), glyphe: "view_quilt", s: s,
                 sous: x.fenetres + Reglages.t(" fenêtre(s) · ", " window(s) · ") + (x.applis || []).join(", "),
                 aide: Reglages.t("↵ l'ouvrir · Suppr la supprimer", "↵ open it · Del delete it"),
                 f: () => Quickshell.execDetached([Etat.bin + "nc-session", "ouvrir", nom]),
                 suppr: { libelle: Reglages.t("Supprimer la session « ", "Delete the session “") + nom + Reglages.t(" » ?", "”?"),
                          f: () => r.supprimerSession(nom) } }
    }
    // Nom accepté par nc-session (\w de Python : lettres accentuées comprises, ce que \w ne fait pas en JavaScript)
    function nomSessionValide(n) {
        let c = Array.from(n || "")
        let lettre = x => /[0-9A-Za-z_]/.test(x) || x.toLowerCase() !== x.toUpperCase()
        return c.length >= 1 && c.length <= 40 && lettre(c[0]) && c.every(x => lettre(x) || " .-".indexOf(x) >= 0)
    }
    // Retour d'un enregistrement ou d'une suppression, en tête des résultats jusqu'à la prochaine saisie : { titre, sous, ok }
    // (nc-session envoie aussi sa notification, gardée dans l'historique et en bannière si le Spotlight est refermé)
    property var retourSession: null
    function ligneRetour() {
        let x = retourSession
        return { titre: x.titre, sous: x.sous || "Sessions", glyphe: x.ok === undefined ? "hourglass_top" : (x.ok ? "check_circle" : "error"),
                 garder: true, f: () => { r.retourSession = null; r.chercher() } }
    }
    // « mdp 20 » : rien n'est généré en tapant ; à la validation nc-mdp copie le mot de passe (seul N passe en argument,
    // jamais affiché ni journalisé ici) et le retour dit seulement copié ou non
    property var retourMdp: null
    function copierMdp(n) {
        if (copieurMdp.running) return
        copieurMdp.n = n
        copieurMdp.command = [Etat.bin + "nc-mdp", String(n)]
        copieurMdp.parti = false
        copieurMdp.running = true
    }
    Process {
        id: copieurMdp
        property int n: 0
        property bool parti: false
        onStarted: parti = true
        // commande absente : onExited n'arrive jamais, seul running repasse à false
        onRunningChanged: if (!running && !parti) { r.retourMdp = { ok: false, titre: Reglages.t("Copie impossible", "Copy failed") }; r.chercher() }
        onExited: code => {
            r.retourMdp = code === 0
                ? { ok: true, titre: Reglages.t("Mot de passe de ", "Password of ") + n + Reglages.t(" caractères copié", " characters copied") }
                : { ok: false, titre: Reglages.t("Copie impossible", "Copy failed") }
            r.chercher()
        }
    }
    // « ;mot » : le texte d'un snippet passe par l'ENTRÉE STANDARD (jamais argv, jamais un shell) : wl-copy, ou nc-mdp
    // --stdin pour un secret (marque nc-secret-copie, --sensitive). L'île se referme une fois la copie finie
    function copierSnippet(mot) {
        var s = snippets.find(x => x.mot === mot)
        if (!s || copieurSnippet.running) return
        copieurSnippet.texte = s.texte
        copieurSnippet.command = s.secret ? [Etat.bin + "nc-mdp", "--stdin"] : ["wl-copy", "--type", "text/plain;charset=utf-8"]
        copieurSnippet.stdinEnabled = true
        copieurSnippet.parti = false
        copieurSnippet.running = true
    }
    Process {
        id: copieurSnippet
        property string texte: ""
        property bool parti: false
        onStarted: { parti = true; write(texte); texte = ""; stdinEnabled = false }
        // commande absente (wl-copy, nc-mdp) : onExited n'arrive jamais ; on vide le texte et on le dit
        onRunningChanged: if (!running && !parti) { texte = ""; stdinEnabled = false; r.retourSnippet = true; r.chercher() }
        onExited: code => { texte = ""; if (code === 0) Etat.fermer(); else { r.retourSnippet = true; r.chercher() } }
    }
    // « port 8080 » / « processus firefox » : la saisie passe par la liste blanche de Saisies.js, puis nc-processus la
    // revérifie. Lecture seule : aucune ligne n'agit sur un processus
    readonly property var demandeProc: Saisies.demandeProcessus(q)
    property var procRetour: null              // { pour, ss, lignes } : la réponse de nc-processus pour la saisie « pour »
    Process {
        id: lireProc
        property string pour: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (lireProc.pour !== r.q) return
                var d = null
                try { d = JSON.parse(text) } catch (e) {}
                r.procRetour = { pour: lireProc.pour, ss: !d || d.ss !== false, lignes: d && Array.isArray(d.lignes) ? d.lignes : [] }
                r.chercher()
            }
        }
        onRunningChanged: if (!running && r.demandeProc && pour !== r.q) attente.restart()      // la saisie a changé entre-temps
    }
    // Les lignes de la réponse pour cette saisie ; [] tant qu'elle n'est pas là, et pour un port sans ss
    function lignesProc(dp) {
        let pr = procRetour
        if (!pr || pr.pour !== q || dp.port && !pr.ss) return []
        let lignes = pr.lignes.map(p => {
            let ou = p.proto ? "Port " + p.port + " · " + String(p.proto).toUpperCase() : ""
            if (p.autre) return { titre: ou, sous: Reglages.t("Utilisé par un autre compte", "Used by another account"), glyphe: "lock", s: 1000, garder: true, f: () => {} }
            let cmd = String(p.commande || "")
            return { titre: p.nom + " · pid " + p.pid, sous: (ou ? ou + " · " : "") + (cmd.length > 70 ? cmd.slice(0, 68) + "…" : cmd),
                     glyphe: p.proto ? "lan" : "memory", s: 1000, garder: true, f: () => {} }
        })
        if (!lignes.length) lignes = [{ titre: dp.port ? Reglages.t("Rien n'écoute sur le port ", "Nothing listens on port ") + dp.port
                                                       : Reglages.t("Aucun de tes processus ne s'appelle ", "None of your processes is named ") + nomGuillemets(dp.nom),
                                        sous: Reglages.t("Processus", "Process"), glyphe: "search_off", s: 1000, garder: true, f: () => {} }]
        return lignes
    }
    function nomGuillemets(nom) { return Reglages.t("« ", "“") + nom + Reglages.t(" »", "”") }
    // Enregistrer la disposition actuelle : le Spotlight reste ouvert, la ligne de la nouvelle session y apparaît
    // (running ne passe à vrai qu'un instant après le lancement : « en cours » se lit aussi dans le retour)
    readonly property bool enregistrementEnCours: enregistreur.running || (retourSession !== null && retourSession.ok === undefined)
    function enregistrerSession(nom) {
        if (enregistrementEnCours) return
        enregistreur.nom = nom
        enregistreur.command = [Etat.bin + "nc-session", "enregistrer", nom]
        retourSession = { titre: Reglages.t("Enregistrement de la session ", "Saving the session ") + nomGuillemets(nom) + "…" }
        enregistreur.running = true
        chercher()
    }
    Process {
        id: enregistreur
        property string nom: ""
        stdout: StdioCollector { id: sortieEnr }
        stderr: StdioCollector { id: erreurEnr }
        onExited: code => {
            let n = (sortieEnr.text.match(/\d+/) || [""])[0]
            r.retourSession = code === 0
                ? { ok: true, titre: Reglages.t("Session ", "Session ") + r.nomGuillemets(enregistreur.nom) + Reglages.t(" enregistrée", " saved")
                                     + (n !== "" ? " (" + n + (n === "1" ? Reglages.t(" fenêtre)", " window)") : Reglages.t(" fenêtres)", " windows)")) : "") }
                : { ok: false, titre: Reglages.t("Session ", "Session ") + r.nomGuillemets(enregistreur.nom) + Reglages.t(" non enregistrée", " not saved"),
                    sous: erreurEnr.text.trim().split("\n").pop() || Reglages.t("Erreur de nc-session", "nc-session error") }
            lireSessions.running = true                 // la nouvelle ligne, sans rouvrir le Spotlight
        }
    }
    // Supprimer une session, puis relire la liste (et la recherche avec elle) : le Spotlight reste ouvert
    function supprimerSession(nom) {
        if (supprimeur.running) return
        supprimeur.nom = nom
        supprimeur.command = [Etat.bin + "nc-session", "supprimer", nom]
        supprimeur.running = true
    }
    Process {
        id: supprimeur
        property string nom: ""
        stderr: StdioCollector { id: erreurSuppr }
        onExited: code => {
            r.retourSession = code === 0
                ? { ok: true, titre: Reglages.t("Session ", "Session ") + r.nomGuillemets(supprimeur.nom) + Reglages.t(" supprimée", " deleted") }
                : { ok: false, titre: Reglages.t("Session ", "Session ") + r.nomGuillemets(supprimeur.nom) + Reglages.t(" non supprimée", " not deleted"),
                    sous: erreurSuppr.text.trim().split("\n").pop() || Reglages.t("Erreur de nc-session", "nc-session error") }
            lireSessions.running = true
        }
    }
    // ── Dock de Noctalia : les applis épinglées (nc-dock), épingler ou retirer celle de la ligne ──
    property var dock: []                    // identifiants épinglés, dans l'ordre du dock
    property bool dockLu: false
    // Retour d'un épinglage, en tête des résultats quelques secondes (ou jusqu'à la prochaine saisie) : { titre, ok }
    property var retourDock: null
    readonly property bool dockOccupe: modifDock.running || (retourDock !== null && retourDock.ok === undefined)
    Process {
        id: lireDock
        command: [Etat.bin + "nc-dock", "liste", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { r.dock = JSON.parse(text).map(x => x.id) } catch (e) {}
                r.dockLu = true
                r.chercher()
                // Après un épinglage : la ligne de l'appli reste choisie (sous le retour), Alt + P la rebascule
                if (modifDock.ident !== "") {
                    let i = r.resultats.findIndex(x => x.dock === modifDock.ident)
                    if (i >= 0) r.sel = i
                    modifDock.ident = ""
                }
            }
        }
    }
    // Clic droit ou Alt + P sur la ligne i : épingler son appli au dock, ou l'en retirer. Faux : pas une appli (ou un
    // épinglage déjà en cours), la touche revient à la saisie
    function actionDock(i) {
        let x = resultats[i]
        if (!x || !x.dock || dockOccupe) return false
        sel = i
        modifDock.ident = x.dock
        modifDock.nom = x.titre
        modifDock.command = [Etat.bin + "nc-dock", x.epingle ? "retirer" : "epingler", x.dock]
        retourDock = { titre: (x.epingle ? Reglages.t("Retrait du dock : ", "Removing from the dock: ")
                                         : Reglages.t("Épinglage au dock : ", "Pinning to the dock: ")) + x.titre + "…" }
        modifDock.running = true
        chercher()
        return true
    }
    function toucheDock(e) {
        if (e.key === Qt.Key_P && (e.modifiers & Qt.AltModifier) && !(e.modifiers & (Qt.ControlModifier | Qt.ShiftModifier | Qt.MetaModifier)))
            e.accepted = actionDock(sel)
    }
    function ligneRetourDock() {
        let x = retourDock
        return { titre: x.titre, sous: x.sous || "Dock", glyphe: x.ok === undefined ? "hourglass_top" : (x.ok ? "push_pin" : "error"),
                 garder: true, f: () => { r.retourDock = null; r.chercher() } }
    }
    Process {
        id: modifDock
        property string ident: ""
        property string nom: ""
        stdout: StdioCollector { id: sortieDock }
        stderr: StdioCollector { id: erreurDock }
        onExited: code => {
            if (!r.actif) return
            r.retourDock = code === 0
                ? { ok: true, titre: sortieDock.text.trim().split("\n").pop() || Reglages.t("Dock mis à jour", "Dock updated") }
                : { ok: false, titre: Reglages.t("Dock inchangé : ", "Dock unchanged: ") + modifDock.nom,
                    sous: erreurDock.text.trim().split("\n").pop() || Reglages.t("nc-dock introuvable", "nc-dock not found") }
            effacerRetourDock.restart()
            lireDock.running = true                     // la liste relue : la ligne dit ce qu'Alt + P fera ensuite
        }
    }
    // Le retour reste 3 s, puis s'efface de lui-même
    Timer { id: effacerRetourDock; interval: 3000; onTriggered: { if (r.actif && r.retourDock && r.retourDock.ok !== undefined) { r.retourDock = null; r.chercher() } } }

    Process {
        id: lireFenetres
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { r.fenetres = JSON.parse(text).filter(c => c.mapped && c.title !== "" && c.workspace && c.workspace.id > 0) } catch (e) {}
                r.chercher()
            }
        }
    }
    FileView {
        id: fichierUsage
        // Données des plugins dans l'état de Noctalia, comme lui : NOCTALIA_STATE_HOME, puis XDG_STATE_HOME, puis ~/.local/state
        path: (Quickshell.env("NOCTALIA_STATE_HOME") || Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/noctalia/plugins/data/nc/launcher/usage.json"
        printErrors: false
        onLoaded: { try { r.usage = JSON.parse(text()) } catch (e) { r.usage = ({}) } }
    }
    Process {
        id: lireFichiers
        property string pour: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (lireFichiers.pour !== r.q) return
                try { r.fichiers = JSON.parse(text).slice(0, r.nbResultats) } catch (e) { r.fichiers = [] }
                r.chercher()
            }
        }
        // Saisie changée pendant la recherche (frappe rapide) : relancée pour la dernière, sinon ses fichiers ne venaient jamais
        onRunningChanged: if (!running && r.espace === "fichiers" && pour !== r.q) attente.restart()
    }
    FileView {
        id: fichierZones
        // lu une seule fois, au premier « heure … » tapé ; TZDIR d'abord (NixOS), comme glibc pour « date » ensuite
        path: r.zonesVoulues ? (Quickshell.env("TZDIR") || "/usr/share/zoneinfo") + "/zone1970.tab" : ""
        printErrors: false
        onLoaded: { r.zonesHeure = Saisies.listeZones(text()); if (r.q !== "") r.rerouter(); attente.restart() }
    }
    FileView {
        id: fichierLiens
        path: r.liensVoulus ? (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/nc/liens-web.conf" : ""
        printErrors: false
        onLoaded: { r.liensWeb = Saisies.analyseLiens(text()); if (r.q !== "") r.rerouter() }
    }
    FileView {
        id: fichierSnippets
        path: r.q.startsWith(";") ? (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/nc/snippets.conf" : ""
        printErrors: false
        onPathChanged: if (path === "") r.snippets = []
        onLoaded: { r.snippets = Saisies.analyseSnippets(text()); if (r.q !== "") r.chercher() }
    }
    Process {
        id: lireHorloges
        property string cle: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (lireHorloges.cle !== r.horlogesCle) return
                r.horlogesSorties = text.split("\n")
                r.chercher()
            }
        }
    }
    Process {
        id: lireHeure
        property string zone: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (lireHeure.zone !== r.heureZone) return
                r.heureSortie = text.trim()
                r.chercher()
            }
        }
    }
    Process {
        id: calculer
        property string pour: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (calculer.pour !== r.q) return
                var t = text.trim().split("\n").pop().replace(/^"(\d{4}-\d{2}-\d{2})"$/, "$1")      // date de qalc : sans guillemets
                // Rien d'utile (texte non compris, même chose que la saisie) : pas de ligne de calcul
                r.calcul = t === "" || t === calculer.pour || /[A-Za-z]·|rem\(|^\(/.test(t) ? "" : t
                r.calculEnAttente = false
                r.chercher()
            }
        }
        // Une ancienne saisie calculée finit après la frappe : ne pas lui attribuer la nouvelle, puis la calculer.
        // qalc absent, non exécutable ou sans sortie : plus rien n'arrivera pour cette saisie, l'attente est levée (après
        // la lecture de la sortie, qui la lève elle-même quand elle existe)
        onRunningChanged: if (!running && r.calculEnAttente) {
            if (pour !== r.q) attente.restart()
            else Qt.callLater(r.calculAbandonne)
        }
    }
    // qalc fini ou jamais lancé sans réponse lue pour la saisie actuelle : le calcul n'est plus attendu
    function calculAbandonne() {
        if (!calculer.running && calculEnAttente && calculer.pour === q) { calculEnAttente = false; chercher() }
    }
    // Logiciels à installer : « + terme » cherche partout (dépôts, AUR, Flatpak) ; sans préfixe, les dépôts seulement
    function termePaquets() {
        if (modePaquets === "non") return ""
        if (q.startsWith("+")) return q.slice(1).trim()
        return modePaquets === "auto" && q.length >= 3 && !/^(>|\?|!|@|;|g |yt |w |\/|sessions? |(rappels?|reminders?|notes?|mdp|password)(\s|$))/i.test(q) ? q : ""
    }
    Process {
        id: chercheurPaquets
        property string pour: ""
        stdout: StdioCollector {
            onStreamFinished: {
                var p = []
                try { p = JSON.parse(text) } catch (e) {}
                r.paquets = Array.isArray(p) ? p : []
                r.paquetsPour = chercheurPaquets.pour
                r.chercher()
            }
        }
        // La saisie a changé pendant la recherche : la suivante part tout de suite
        onRunningChanged: if (!running && r.termePaquets() !== "" && r.termePaquets() !== pour) attentePaquets.restart()
    }
    Timer {
        id: attentePaquets
        interval: 320
        onTriggered: {
            var t = r.termePaquets()
            if (r.espace !== "actions" || t.length < 2 || chercheurPaquets.running || t === r.paquetsPour) return
            chercheurPaquets.pour = t
            chercheurPaquets.command = [Etat.bin + "nc-logiciels", "chercher", t].concat(r.q.startsWith("+") ? ["--max", "12"] : ["--rapide", "--max", "6"])
            chercheurPaquets.running = true
        }
    }
    function installer(p) {
        Quickshell.execDetached([Etat.bin + "nc-logiciels", "installer", p.source, p.nom].concat(p.source === "flatpak" ? [p.depot] : []))
    }
    // Icône d'un logiciel à installer : celle du catalogue de la distribution ou de Flatpak, sinon du thème d'icônes ;
    // aucune en Économie (réglage ECO_IMAGES)
    function iconePaquet(p) {
        if (Reglages.imagesLegeres) return ""
        if (p.icone) return "file://" + p.icone
        var n = p.noms_icone || []
        for (let i = 0; i < n.length; i++) { let c = Quickshell.iconPath(n[i], true); if (c) return c }
        return ""
    }
    function itemPaquet(p, s) {
        var origine = p.source === "aur" ? "AUR" : p.source === "flatpak" ? "Flatpak" : Reglages.t("Dépôt ", "Repo ") + p.depot
        var desc = (p.description || "").length > 70 ? p.description.slice(0, 68) + "…" : (p.description || "")
        return { titre: p.titre || p.nom, sous: origine + (desc ? " · " + desc : ""), glyphe: p.installe ? "check_circle" : "download", s: s,
                 icone: iconePaquet(p),
                 aide: p.installe ? Reglages.t("déjà installé", "already installed") : Reglages.t("↵ installer", "↵ install"),
                 garder: p.installe, f: p.installe ? (() => {}) : (() => r.installer(p)) }
    }

    // Fichiers et calcul : lancés un instant après la dernière touche
    Timer {
        id: attente
        interval: 120
        onTriggered: {
            var q = r.q
            // Recherche encore en cours : on ne change pas sa requête (ses résultats passeraient pour ceux de la nouvelle
            // saisie) ; elle relance attente en finissant (onRunningChanged)
            if (r.espace === "fichiers" && q.length >= 3 && !r.estPrefixeAction(q) && r.fichiersActifs && !lireFichiers.running) {
                lireFichiers.pour = q
                lireFichiers.command = [Etat.bin + "nc-apps", "files", q]
                lireFichiers.running = true
            }
            if (r.demandeProc && !lireProc.running) {        // une liste d'arguments, jamais de shell ; la saisie a déjà passé la liste blanche
                lireProc.pour = q
                lireProc.command = [Etat.bin + "nc-processus"].concat(r.demandeProc.port ? ["port", String(r.demandeProc.port)] : ["processus", r.demandeProc.nom])
                lireProc.running = true
            }
            if (r.heureVille !== "") {
                r.zonesVoulues = true
                // La zone vient toujours de la liste lue ; la commande est une liste (jamais de shell), TZ n'est qu'un argument de env
                let zone = Saisies.zoneVille(r.heureVille, r.zonesHeure)
                if (zone !== "") {
                    r.heureZone = zone; r.heureSortie = ""
                    lireHeure.zone = zone
                    lireHeure.command = ["env", "TZ=" + zone, "date", "+%H:%M|%u|%d|%m|%z"]
                    lireHeure.running = true
                }
            }
            if (r.horloges) {       // une seule commande pour toutes les villes ; les zones (prises dans la liste lue) sont des arguments, pas du texte de script
                r.zonesVoulues = true
                let zs = Saisies.zonesHorloges(Saisies.villesHorloges(Reglages.val("HORLOGES_VILLES", "")), r.zonesHeure).map(x => x.zone)
                if (zs.length) {
                    r.horlogesCle = zs.join(","); r.horlogesSorties = []
                    lireHorloges.cle = r.horlogesCle
                    lireHorloges.command = ["sh", "-c", 'for z; do TZ="$z" date "+%H:%M|%u|%d|%m|%z"; done', "sh"].concat(zs)
                    lireHorloges.running = true
                }
            }
            let date = Saisies.dateQalc(q, Date.now())      // « jours jusqu'au 25/12 », « dans 45 jours » : réécrits pour qalc
            if (r.estCalcul(q) && !calculer.running) {
                calculer.pour = q
                calculer.command = ["qalc", "-t", date !== "" ? date : q.replace(/\s+en\s+/g, " to ")]      // pas d'option « mix » : inconnue de qalc 5.5 à 5.13
                calculer.running = true
                // qalc introuvable : le processus ne démarre pas, aucune réponse ne viendra
                if (!calculer.running) Qt.callLater(r.calculAbandonne)
            }
        }
    }

    // ── Actions et pages ──
    readonly property var actions: [
        { t: Reglages.t("Verrouiller", "Lock"), k: "verrouiller lock écran screen", g: "lock", f: () => Etat.faire(["noctalia", "msg", "session", "lock"]) },
        { t: Reglages.t("Mettre en veille", "Sleep"), k: "veille suspend dormir sleep", g: "bedtime", f: () => Etat.faire(["systemctl", "suspend"]) },
        { t: Reglages.t("Éteindre, redémarrer…", "Shut Down, Restart…"), k: "éteindre redémarrer arrêt shutdown reboot quitter session shut power off restart log out logout", g: "power_settings_new", f: () => Etat.faire(["noctalia", "msg", "panel-toggle", "session"]) },
        { t: Reglages.t("Mode jeu", "Game Mode"), k: "mode jeu game gaming", g: "sports_esports", f: () => Etat.faire(["hyprctl", "eval", "nc.mode_jeu()"]) },
        { t: Reglages.t("Économie d'énergie", "Power saver"), k: "économie batterie eco énergie power saver low battery energy", g: "battery_saver", ppd: true, f: () => Etat.choisirProfil(PowerProfile.PowerSaver) },
        { t: Reglages.t("Équilibré", "Balanced"), k: "équilibré énergie normal balanced power energy", g: "battery_full", ppd: true, f: () => Etat.choisirProfil(PowerProfile.Balanced) },
        { t: "Performance", k: "performance énergie puissance nvidia power energy", g: "bolt", ppd: true, f: () => Etat.choisirProfil(PowerProfile.Performance) },
        { t: Reglages.t("Activer ou couper le Wi-Fi", "Turn Wi-Fi On or Off"), k: "wifi wi-fi réseau internet network", g: "wifi", wifi: true, f: () => Etat.inverser("wifi", ["noctalia", "msg", "wifi-toggle"]) },
        { t: Reglages.t("Activer ou couper le Bluetooth", "Turn Bluetooth On or Off"), k: "bluetooth", g: "bluetooth", f: () => Etat.inverser("bluetooth", ["noctalia", "msg", "bluetooth-toggle"]) },
        { t: Reglages.t("Concentration", "Do Not Disturb"), k: "concentration ne pas déranger dnd notifications focus do not disturb", g: "dark_mode", f: () => Notifs.basculerConcentration() },
        { t: Reglages.t("Nuit (tons chauds)", "Night Light (Warm Tones)"), k: "nuit night lumière bleue blue light warm shift", g: "wb_twilight", f: () => { Etat.nuit = !Etat.nuit; Etat.faire(["noctalia", "msg", "nightlight-force-toggle"]) } },
        { t: Reglages.t("Thème clair ou sombre", "Light or Dark Theme"), k: "thème clair sombre dark light theme mode appearance", g: "contrast", f: () => Etat.faire(["noctalia", "msg", "theme-mode-toggle"]) },
        { t: Reglages.t("Rester éveillé", "Stay Awake"), k: "rester éveillé café caféine veille stay awake caffeine coffee", g: "coffee", f: () => Etat.basculerCafe() },
        { t: Reglages.t("Mode Présentation", "Presentation Mode"), k: "présentation presentation projecteur cours réunion café ne pas déranger meeting slides", g: "co_present", f: () => Quickshell.execDetached(["sh", "-c", "~/.local/bin/nc-presentation basculer"]) },
        { t: Reglages.t("Capture d'une zone", "Capture an Area"), k: "capture écran screenshot screen area region", g: "screenshot_region", f: () => Quickshell.execDetached(["sh", "-c", "sleep 0.4; ~/.local/bin/nc-capture zone"]) },
        { t: "Pomodoro", k: "pomodoro minuteur travail concentration pause tomate timer work focus break tomato", g: "psychology", f: () => { Etat.lancerPomodoro(); Etat.basculer(Etat.ecranOuvert, false) } },
        { t: Reglages.t("Copier le texte de l'écran", "Copy Text from Screen"), k: "texte ocr lire image copier capture extraire text copy read screen extract", g: "text_select_start", f: () => Quickshell.execDetached(["sh", "-c", "sleep 0.4; ~/.local/bin/nc-capture texte"]) },
        { t: Reglages.t("Thèmes", "Themes"), k: "themes theme thème look allure apparence style carrousel", g: "palette", f: () => Quickshell.execDetached(["qs", "-c", "nc-ile", "ipc", "call", "ile", "themes"]) },
        { t: Reglages.t("Pipette à couleur", "Color Picker"), k: "pipette couleur color picker eyedropper hex", g: "colorize", f: () => Quickshell.execDetached(["sh", "-c", "sleep 0.4; ~/.local/bin/nc-pipette"]) },
        { t: Reglages.t("Presse-papiers", "Clipboard"), k: "presse-papiers clipboard copier coller copy paste history", g: "content_paste", f: () => Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "launcher", "/clipboard"]) },
        { t: Reglages.t("Fond d'écran suivant", "Next Wallpaper"), k: "fond écran wallpaper suivant next background", g: "wallpaper", f: () => Etat.faire(["noctalia", "msg", "wallpaper-next"]) },
        { t: Reglages.t("Toutes les sessions…", "All sessions…"), k: "sessions dispositions carrousel enregistrées layouts saved all", g: "view_carousel", f: () => Etat.faire([Etat.bin + "nc-shell-msg", "sessions"]) },
        // Cloud JARVIS : seulement avec CLOUD_JARVIS=oui et ce PC associé (fichier local, aucun appel réseau)
        { t: "Cloud JARVIS", k: "cloud jarvis drive fichiers envoyer télécharger files upload download", g: "cloud", cloud: true,
          f: () => Quickshell.execDetached(["qs", "-c", "nc-ile", "ipc", "call", "ile", "cloud"]) },
        { t: Reglages.t("Raccourcis clavier", "Keyboard Shortcuts"), k: "raccourcis clavier touches aide keyboard shortcuts keys help", g: "keyboard", f: () => Quickshell.execDetached([Etat.bin + "nc-shell-msg", "keys"]) },
        // IA (cachées quand elle est coupée)
        { t: Reglages.t("IA sur le texte copié", "AI on Copied Text"), k: "ia ai résumer traduire corriger reformuler texte summarize translate fix rephrase text", g: "auto_awesome",
          ia: "IA_TEXTE", garder: true, f: () => { champ.text = "! "; champ.cursorPosition = 2 } },
        { t: Reglages.t("Expliquer une zone de l'écran", "Explain an Area of the Screen"), k: "ia ai capture écran expliquer erreur image screenshot explain error", g: "center_focus_strong",
          ia: "IA_CAPTURE", f: () => Quickshell.execDetached(["sh", "-c", "sleep 0.4; exec \"$HOME/.local/bin/nc-ia\" capture"]) },
        { t: Reglages.t("Tester les IA", "Test the AIs"), k: "ia ai tester essai clé api claude openai gemini ollama test key", g: "science", ia: "IA_MODE",
          f: () => Quickshell.execDetached([Etat.bin + "nc-ia", "fenetre-test"]) },
        { t: Reglages.t("Demander à l'IA d'agir", "Ask the AI to Act"), k: "ia ai agir gérer service redémarrer réparer act manage restart fix", g: "smart_toy", ia: "IA_ACTIONS", garder: true,
          f: () => { champ.text = "@ "; champ.cursorPosition = 2 } },
        { t: Reglages.t("Couper l'IA partout", "Turn AI Off Everywhere"), k: "ia ai couper désactiver aucune arrêter intelligence artificielle turn off disable none", g: "block", ia: "IA_MODE",
          f: () => Quickshell.execDetached([Etat.bin + "nc-reglages", "set", "IA_MODE", "non"]) },
        { t: Reglages.t("Rallumer l'IA", "Turn AI Back On"), k: "ia ai rallumer activer intelligence artificielle turn on enable", g: "auto_awesome", siCoupee: true,
          f: () => Quickshell.execDetached([Etat.bin + "nc-reglages", "set", "IA_MODE", "auto"]) }
    ]
    readonly property var pagesIle: [
        { t: "JARVIS", k: "jarvis assistant chat ia distant conversation question", g: "chat", p: "assistant" },
        { t: Reglages.t("Son", "Sound"), k: "son volume audio sortie micro haut-parleurs casque sound output speakers headphones microphone", g: "volume_up", p: "son" },
        { t: "Wi-Fi", k: "wifi wi-fi réseau internet réseaux network networks", g: "wifi", wifi: true, p: "reseau" },
        { t: "Bluetooth", k: "bluetooth appareils casque souris devices headphones mouse", g: "bluetooth", p: "bluetooth" },
        { t: "Notifications", k: "notifications messages", g: "notifications", p: "notifications" },
        { t: Reglages.t("Système", "System"), k: "système processeur mémoire batterie température disque énergie system cpu processor memory ram battery temperature disk power", g: "memory", p: "systeme" },
        { t: Reglages.t("Calendrier", "Calendar"), k: "calendrier date agenda calendar", g: "calendar_month", p: "calendrier" },
        { t: Reglages.t("Météo", "Weather"), k: "météo temps température pluie weather forecast temperature rain", g: "partly_cloudy_day", p: "meteo" },
        { t: Reglages.t("Minuteur", "Timer"), k: "minuteur timer chrono stopwatch countdown", g: "timer", p: "minuteur" },
        { t: Reglages.t("Centre de contrôle", "Control Center"), k: "centre contrôle réglages luminosité control center settings brightness", g: "toggle_on", p: "centre" }
    ]

    // ── Recherche ──
    function sansAccents(s) { s = (s || "").toLowerCase(); try { return s.normalize("NFD").replace(/[̀-ͯ]/g, "") } catch (e) { return s } }
    // Score d'un nom : début 100, début d'un mot 80, dedans 55 (seulement si large), sinon 0.
    // Mots : séparés par espace, tiret, point, tiret bas (« org.gnome.Nautilus », « Wi-Fi »).
    function score(q, texte, large) {
        var t = sansAccents(texte)
        if (t === "" || q === "") return 0
        if (t.startsWith(q)) return 100
        var mots = t.split(/[\s._\-/]+/)
        for (let i = 0; i < mots.length; i++) if (mots[i].startsWith(q)) return 80
        return large && t.indexOf(q) >= 0 ? 55 : 0
    }
    // Icône d'un fichier selon son extension (icônes du thème NC)
    function iconeFichier(nom, dossier) {
        if (dossier) return "folder"
        var e = (nom.split(".").pop() || "").toLowerCase()
        var t = { mp4: "video-x-generic", mkv: "video-x-generic", webm: "video-x-generic", mov: "video-x-generic", avi: "video-x-generic",
                  mp3: "audio-x-generic", flac: "audio-x-generic", ogg: "audio-x-generic", wav: "audio-x-generic", m4a: "audio-x-generic",
                  png: "image-x-generic", jpg: "image-x-generic", jpeg: "image-x-generic", webp: "image-x-generic", gif: "image-x-generic", svg: "image-x-generic",
                  pdf: "application-pdf", zip: "package-x-generic", tar: "package-x-generic", gz: "package-x-generic", xz: "package-x-generic", "7z": "package-x-generic", rar: "package-x-generic",
                  py: "text-x-script", js: "text-x-script", ts: "text-x-script", sh: "text-x-script", c: "text-x-script", cpp: "text-x-script", h: "text-x-script",
                  rs: "text-x-script", go: "text-x-script", lua: "text-x-script", qml: "text-x-script", java: "text-x-script", css: "text-x-script",
                  json: "application-json", jsonl: "application-json", toml: "application-json", yaml: "application-json", yml: "application-json", xml: "application-json",
                  md: "text-markdown", html: "text-html", htm: "text-html", odt: "x-office-document", docx: "x-office-document", doc: "x-office-document",
                  ods: "x-office-spreadsheet", xlsx: "x-office-spreadsheet", csv: "x-office-spreadsheet", odp: "x-office-presentation", pptx: "x-office-presentation",
                  ttf: "font-x-generic", otf: "font-x-generic", iso: "application-x-cd-image" }[e]
        return t || "text-x-generic"
    }
    // Fenêtre déjà ouverte d'une appli (la plus récemment utilisée), sinon null
    function fenetreDe(ap) {
        var noms = [ap.wmclass, ap.id, ap.exe === "env" ? "" : ap.exe].filter(x => x).map(x => x.toLowerCase())
        var meilleure = null
        for (let i = 0; i < fenetres.length; i++) {
            let c = (fenetres[i].class || "").toLowerCase()
            if (noms.indexOf(c) >= 0 && (!meilleure || fenetres[i].focusHistoryID < meilleure.focusHistoryID)) meilleure = fenetres[i]
        }
        return meilleure
    }
    // Aller sur une fenêtre ; réduite (Super + M), elle revient d'abord sur le bureau affiché (nc-fenetre)
    function allerA(adresse) { Etat.faire([Etat.bin + "nc-fenetre", "aller", adresse]) }
    function bureauNom(f) { return f.workspace.name === "special:reduites" ? Reglages.t("Réduite", "Minimized") : Reglages.t("Ouverte · bureau ", "Open · Desktop ") + f.workspace.name }
    function poidsUsage(id) {
        var u = usage[id]
        if (!u) return 1
        var h = (Date.now() / 1000 - (u.t || 0)) / 3600
        return 1 + Math.min(1.2, (u.n || 0) / 15) * (h < 24 ? 1.4 : (h < 168 ? 1.1 : 0.8))
    }

    // Saisie changée : une Entrée en attente des applis visait l'ancienne
    onQChanged: { if (modeDiag && q !== diagPour) { modeDiag = false; diag.annuler() }
                  calcul = ""; calculEnAttente = estCalcul(q)
                  routerEspace()
                  sel = 0; entreeEnAttente = false; annulerSuppr(); retourSession = null; retourMdp = null; retourSnippet = false; if (!dockOccupe) retourDock = null; fichiers = []; reponseAide = ""; attente.restart(); attentePaquets.restart(); chercher() }

    function chercher() {
        var q = r.q, qa = sansAccents(q), out = [], act = espace === "actions"     // act : préfixes et cartes, Actions seulement
        if (q === "") { resultats = []; return }
        if (act && modeDiag && q === diagPour) {
            resultats = lignesDiag()
            if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
            return
        }

        // Préfixes : web et commande
        // « g … » : le moteur choisi (SPOTLIGHT_MOTEUR)
        var moteur = ({ google: ["Google", "https://www.google.com/search?q="], duckduckgo: ["DuckDuckGo", "https://duckduckgo.com/?q="],
                        qwant: ["Qwant", "https://www.qwant.com/?q="], startpage: ["Startpage", "https://www.startpage.com/do/search?q="],
                        brave: ["Brave Search", "https://search.brave.com/search?q="], ecosia: ["Ecosia", "https://www.ecosia.org/search?q="] })[Reglages.val("SPOTLIGHT_MOTEUR", "google")]
                     || ["Google", "https://www.google.com/search?q="]
        var web = [["g ", moteur[0], moteur[1]], ["yt ", "YouTube", "https://www.youtube.com/results?search_query="],
                   ["w ", Reglages.t("Wikipédia", "Wikipedia"), Reglages.t("https://fr.wikipedia.org/w/index.php?search=", "https://en.wikipedia.org/w/index.php?search=")]]
        for (let w = 0; w < web.length; w++) {
            if (act && q.startsWith(web[w][0]) && q.length > web[w][0].length) {
                let terme = q.slice(web[w][0].length)
                let url = web[w][2] + encodeURIComponent(terme)
                resultats = [{ titre: terme, sous: Reglages.t("Rechercher sur ", "Search ") + web[w][1], glyphe: "travel_explore", f: () => Qt.openUrlExternally(url) }]
                return
            }
        }
        let lienUtil = Saisies.lienWeb(q, liensWeb)
        if (act && lienUtil) {
            resultats = [{ titre: lienUtil.terme, sous: Reglages.t("Rechercher sur ", "Search ") + lienUtil.nom, glyphe: "travel_explore", f: () => Qt.openUrlExternally(lienUtil.url) }]
            return
        }
        if (act && q.startsWith(";")) {
            let cartes = Saisies.cartesSnippets(q, snippets, Reglages.t("secret", "secret"))
            resultats = retourSnippet ? [{ titre: Reglages.t("Copie impossible", "Copy failed"), sous: "Snippets", glyphe: "error", garder: true, f: () => { r.retourSnippet = false; r.chercher() } }]
                      : cartes.length ? cartes.map(c => ({ titre: Reglages.t("Copier : ", "Copy: ") + c.titre, sous: c.sous, glyphe: "content_paste", garder: true, f: () => r.copierSnippet(c.mot) }))
                      : [{ titre: Reglages.t("Aucun snippet pour ce mot", "No snippet for this word"), sous: Reglages.t("Réglages · Ajouter un snippet", "Settings · Add a snippet"),
                           glyphe: "content_paste", f: () => r.ouvrirReglage(Reglages.t("Ajouter un snippet", "Add a snippet")) }]
            sel = 0
            return
        }
        if (act && q.startsWith("?")) {
            let question = q.slice(1).trim()
            // D'abord les réponses de la config (instantanées), puis l'IA en dernier
            let deLaConfig = question.length >= 2 ? reponsesAide(question, nbResultats - 1).map(e => itemAide(e, 0)) : []
            if (r.reponse !== "" && question === r.questionPosee) {
                let cmdIA = r.commandeIA
                let choix = r.choixIA.map(c => ({ titre: c, sous: Reglages.t("Répondre à ", "Reply to ") + r.iaReponse, glyphe: "chevron_right",
                                                   garder: true, f: () => r.repondreChoix(c) }))
                resultats = (cmdIA === "" ? [] : [{ titre: cmdIA, sous: Reglages.t("Lancer dans le terminal", "Run in Terminal"), glyphe: "terminal", f: () => r.lancerCommande(cmdIA) }])
                            .concat(choix, deLaConfig)
            } else {
                let ia = r.reflechit ? []
                          : iaCoupee ? [{ titre: r.motifCoupee, sous: Reglages.t("Réglages · Intelligence artificielle", "Settings · Artificial intelligence"),
                                          glyphe: "block", f: () => r.ouvrirReglage(Reglages.t("IA du bureau", "Desktop AI")) }]
                          : horsLigne ? [ligneHorsLigne]
                          : nomIA === "-" ? [{ titre: Reglages.t("Aucune IA disponible pour répondre", "No AI available to answer"),
                                               sous: Reglages.t("Ajouter une clé d'API, Claude Code, Ollama…", "Add an API key, Claude Code, Ollama…"),
                                               glyphe: "key", f: () => Quickshell.execDetached([Etat.bin + "nc-ia", "configurer"]) }]
                          : [{ titre: question || Reglages.t("Pose ta question", "Ask your question"),
                               sous: r.reflechit ? (nomIA + Reglages.t(" réfléchit…", " is thinking…")) : Reglages.t("Demander à ", "Ask ") + (nomIA || Reglages.t("l'IA", "the AI")),
                               glyphe: "auto_awesome", garder: true, f: () => r.demander(question) }]
                // « ? » seul, ou « ? ça marche pas » : « Que se passe-t-il ? » en tête. Sinon la ligne de l'IA d'abord,
                // sauf si une réponse de la config porte exactement le titre de la question : elle reste en tête, avec le rappel.
                // Aucune IA à qui demander (coupée, hors ligne, aucune) : les réponses de la config d'abord, elles marchent sans IA
                let iaVraie = !r.reflechit && !iaCoupee && nomIA !== "-"      // horsLigne suppose déjà nomIA === "-"
                let norm = t => sansAccents(t).trim().toLowerCase()
                let exacte = deLaConfig.findIndex(e => norm(e.titre) === norm(question))
                if (question === "" || estDiag(question)) resultats = [ligneDiag].concat(deLaConfig, ia)
                else if (!iaVraie) resultats = deLaConfig.concat(ia)
                else if (exacte >= 0) {
                    let rappel = Object.assign({}, deLaConfig[exacte], { aide: deLaConfig[exacte].aide + Reglages.t("  ·  ↓ pour demander à l'IA", "  ·  ↓ to ask the AI") })
                    resultats = [rappel].concat(deLaConfig.filter((e, i) => i !== exacte), ia)
                }
                else resultats = ia.concat(deLaConfig)
            }
            if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
            return
        }
        if (act && q.startsWith("!")) {
            let consigneT = q.slice(1).trim()
            if (!texteActif) {
                resultats = [{ titre: Reglages.iaCoupee ? r.motifCoupee : Reglages.t("L'IA sur le texte est désactivée", "AI on text is turned off"),
                               sous: Reglages.t("Réglages · Intelligence artificielle", "Settings · Artificial intelligence"), glyphe: "block",
                               f: () => r.ouvrirReglage(Reglages.iaCoupee ? Reglages.t("IA du bureau", "Desktop AI") : Reglages.t("IA sur le texte sélectionné", "AI on the selected text")) }]
                return
            }
            // demandeur.running plutôt que reflechit : à la fin de la réponse, sa liaison n'est pas encore à jour
            if (r.modeTexte && q === r.questionPosee && (demandeur.running || r.reponse !== "")) {
                let resultat = r.reponse
                resultats = demandeur.running ? []
                          : r.erreurIA !== "" ? [{ titre: r.erreurIA, sous: Reglages.t("Échec · rien à copier", "Failed · nothing to copy"), glyphe: "error", garder: true, f: () => {} }]
                          : [{ titre: Reglages.t("Copier le résultat", "Copy the Result"), sous: r.iaReponse, glyphe: "content_copy",
                               f: () => Quickshell.execDetached(["wl-copy", "--", resultat]) }]
                sel = 0
                return
            }
            if (horsLigne) { resultats = [ligneHorsLigne]; return }
            let qt = sansAccents(consigneT)
            let lignesT = actionsTexte.filter(a => qt === "" || score(qt, a.t, true) > 0 || score(qt, a.k, false) > 0).map(a => {
                let id = a.id
                return { titre: a.t, sous: (texteSource !== "" ? Reglages.t("Texte du presse-papiers · ", "Clipboard text · ") : Reglages.t("Texte sélectionné ou copié · ", "Selected or copied text · "))
                                           + (nomIATexte === "-" ? Reglages.t("aucune IA sans outils", "no AI without tools") : nomIATexte),
                         glyphe: a.g, garder: true, f: () => r.demanderTexte(id) }
            })
            // Une consigne qui n'est pas une action connue : appliquée telle quelle (« ! en liste à puces »)
            if (consigneT.length >= 3 && !lignesT.some(l => sansAccents(l.titre) === qt))
                lignesT.push({ titre: "« " + consigneT + " »", sous: Reglages.t("Consigne libre sur le texte sélectionné ou copié", "Free instruction on the selected or copied text"),
                               glyphe: "auto_awesome", garder: true, f: () => r.demanderTexte(consigneT) })
            resultats = lignesT
            if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
            return
        }
        if (act && q.startsWith("@")) {
            let demandeA = q.slice(1).trim()
            if (Reglages.iaCoupee) {
                resultats = [{ titre: r.motifCoupee, sous: Reglages.t("Réglages · Intelligence artificielle", "Settings · Artificial intelligence"),
                               glyphe: "block", f: () => r.ouvrirReglage(Reglages.t("IA du bureau", "Desktop AI")) }]
                return
            }
            // Pas encore permis : l'autoriser ici même (rien ne se fera pour autant sans ta confirmation, action par action)
            if (!agentPermis) {
                resultats = [{ titre: Reglages.t("Autoriser l'IA à proposer des actions", "Allow the AI to propose actions"),
                               sous: Reglages.t("Tu confirmeras chacune · ↵", "You'll confirm each one · ↵"), glyphe: "lock_open", garder: true,
                               f: () => { Quickshell.execDetached([Etat.bin + "nc-reglages", "set", "IA_ACTIONS", "confirmer"]); relireAgent.restart() } }]
                return
            }
            if (horsLigne) { resultats = [ligneHorsLigne]; return }
            if (r.modeAgent && q === r.questionPosee && (agent.running || r.plan)) {
                if (agent.running || !r.plan) { resultats = []; return }
                let lignesA = [], restantes = r.plan.actions.filter(a => !a.fait)
                if (restantes.length > 1)
                    lignesA.push({ titre: Reglages.t("Tout faire", "Do everything"), sous: restantes.length + Reglages.t(" actions", " actions"), glyphe: "done_all",
                                   garder: true, aide: Reglages.t("↵ confirmer", "↵ confirm"), f: () => r.executerPlan(null) })
                r.plan.actions.forEach(a => {
                    let n = a.n
                    lignesA.push(a.fait ? { titre: (a.ok ? "✓ " : "✗ ") + a.libelle, sous: a.ok ? Reglages.t("Fait", "Done") + (a.note ? " · " + a.note : "") : (a.resultat || "").slice(0, 60), glyphe: a.ok ? "check_circle" : "error", garder: true, f: () => {} }
                                        : { titre: a.libelle, sous: a.danger ? Reglages.t("⚠ à confirmer", "⚠ to confirm") : Reglages.t("À confirmer", "To confirm"), glyphe: "play_arrow",
                                            garder: true, aide: Reglages.t("↵ le faire", "↵ do it"), f: () => r.executerPlan(n) })
                })
                ;(r.plan.refus || []).forEach(t => lignesA.push({ titre: t, sous: Reglages.t("Refusé", "Refused"), glyphe: "block", garder: true, f: () => {} }))
                resultats = lignesA
                if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
                return
            }
            resultats = [{ titre: demandeA || Reglages.t("Dis ce que l'IA doit faire", "Say what the AI should do"),
                           sous: Reglages.t("Elle propose, tu confirmes · ", "It proposes, you confirm · ") + (nomIATexte === "-" ? Reglages.t("aucune IA sans outils", "no AI without tools") : nomIATexte),
                           glyphe: "smart_toy", garder: true, f: () => r.lancerAgent(demandeA) }]
            return
        }
        // « note acheter du pain » : une ligne dans le fichier local des notes ; « note » ou « notes » seul : les dernières
        if (act && /^\s*notes?(\s|$)/i.test(champ.text)) {
            let texteN = champ.text.replace(/^\s*notes?\s*/i, "").trim()
            let lignesN = noteErreur !== "" ? [{ titre: noteErreur, sous: "", glyphe: "error", garder: true, f: () => {} }] : []
            if (texteN !== "") {
                lignesN.push({ titre: Reglages.t("Noter : ", "Note: ") + texteN,
                               sous: Reglages.t("Entrée pour noter · fichier local, rien n'est envoyé", "Enter to note · local file, nothing is sent"),
                               glyphe: "edit_note", garder: true, f: () => r.noter(texteN) })
            } else {
                if (!notesLues && !lireNotes.running) lireNotes.running = true
                lignesN.push({ titre: Reglages.t("Ouvrir mes notes", "Open my notes"),
                               sous: Reglages.t("« note » puis le texte pour en ajouter une", "“note” then the text to add one"),
                               glyphe: "description", garder: false, f: () => r.ouvrirNotes() })
                notes.forEach(x => lignesN.push({ titre: x.texte, sous: typeof x.date === "string" ? x.date : "", glyphe: "sticky_note_2",
                                                  garder: false, f: () => r.ouvrirNotes() }))
            }
            resultats = lignesN
            if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
            return
        }
        // « rappel 15h appeler le garage » / « rappels » : l'heure comprise est montrée AVANT Entrée ; texte brut, jamais interprété
        if (act && /^\s*(rappels?|reminders?)(\s|$)/i.test(champ.text)) {
            let saisie = champ.text.replace(/^\s*(rappels?|reminders?)\s*/i, "")
            let lignesR = []
            if (saisie === "" || /^(rappels|reminders)$/i.test(champ.text.trim())) {
                lignesR = Rappels.liste.slice().sort((a, b) => a.due - b.due).map(x => ({
                    titre: x.texte, sous: Rappels.quand(x.due) + Reglages.t(" · Entrée pour supprimer", " · Enter to delete"), glyphe: "alarm", garder: true,
                    f: () => { Rappels.supprimer(x.id); r.chercher() } }))
                if (!lignesR.length) lignesR = [{ titre: Reglages.t("Aucun rappel · rappel 15h appeler le garage", "No reminders · reminder 3pm call the garage"),
                                                   sous: Reglages.t("Aussi : rappel 20 min sortir le linge, rappel demain 9h…", "Also: reminder 20 min take out laundry, reminder tomorrow 9am…"),
                                                   glyphe: "alarm", garder: true, f: () => {} }]
            } else {
                let a = Rappels.analyser(saisie)
                if (a.ok) {
                    lignesR = [{ titre: Reglages.t("Rappel à ", "Reminder at ") + Rappels.quand(a.due) + " · " + a.texte,
                                 sous: Reglages.t("Entrée pour créer", "Enter to create"), glyphe: "alarm_add", garder: false,
                                 f: () => Rappels.creer(a.texte, a.due) }]
                    if (Rappels.plein) lignesR = [{ titre: Reglages.t("Trop de rappels (50 au plus) : supprime-en un avec « rappels »", "Too many reminders (50 at most): delete one with “reminders”"),
                                                     sous: "", glyphe: "error", garder: true, f: () => {} }]
                } else {
                    lignesR = [{ titre: a.raison === "texte" ? Reglages.t("Que faut-il te rappeler ? (rappel 15h appeler le garage)", "What should I remind you of? (reminder 3pm call the garage)")
                                                              : Reglages.t("Je n'ai pas compris l'heure (15h, 15h30, 20 min, demain 9h…)", "I did not understand the time (3pm, 15:30, 20 min, tomorrow 9am…)"),
                                 sous: saisie, glyphe: "error", garder: true, f: () => {} }]
                }
            }
            resultats = lignesR
            if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
            return
        }
        // « mdp 20 » / « mdp » (20) / « password 20 » : une seule ligne, la copie se fait à la validation
        let mm = /^\s*(mdp|password)(?:\s+(\d+))?\s*$/i.exec(champ.text)
        if (act && mm) {
            let nm = mm[2] === undefined ? 20 : parseInt(mm[2])
            resultats = [retourMdp ? { titre: retourMdp.titre, sous: Reglages.t("Mot de passe", "Password"), glyphe: retourMdp.ok ? "check_circle" : "error",
                                       garder: true, f: () => { r.retourMdp = null; r.chercher() } }
                         : nm >= 8 && nm <= 64
                         ? { titre: Reglages.t("Copier un mot de passe de ", "Copy a password of ") + nm + Reglages.t(" caractères", " characters"),
                             sous: Reglages.t("Généré à la validation, jamais affiché", "Generated on Enter, never shown"), glyphe: "key",
                             garder: true, f: () => r.copierMdp(nm) }
                         : { titre: Reglages.t("Longueur : 8 à 64 caractères", "Length: 8 to 64 characters"), sous: Reglages.t("Mot de passe", "Password"),
                             glyphe: "error", garder: true, f: () => {} }]
            sel = 0
            return
        }
        // « session NOM » : ouvrir une disposition enregistrée, ou enregistrer celle d'aujourd'hui sous ce nom
        if (act && /^\s*sessions?\s/i.test(champ.text)) {          // le texte brut : « session » seul reste la recherche (déconnexion…)
            let nomS = q.replace(/^sessions?\s*/i, "").trim(), qs = sansAccents(nomS)
            let lignesS = sessions.filter(x => qs === "" || sansAccents(x.nom).indexOf(qs) >= 0).map(x => itemSession(x, 0))
            if (nomS !== "" && nomSessionValide(nomS) && !sessions.some(x => x.nom === nomS) && !enregistrementEnCours) {
                let n = nomS
                lignesS.push({ titre: Reglages.t("Enregistrer la disposition actuelle sous « ", "Save the current layout as “") + n + Reglages.t(" »", "”"),
                               sous: Reglages.t("Applis ouvertes, leurs bureaux et leur place", "Open apps, their desktops and places"), glyphe: "save",
                               garder: true, f: () => r.enregistrerSession(n) })
            }
            // Un nom refusé (« a/b », 41 caractères…) : dire pourquoi, plutôt qu'une ligne qui ne fait rien
            if (nomS !== "" && !nomSessionValide(nomS) && !lignesS.length)
                lignesS = [{ titre: Reglages.t("Nom de session : lettres, chiffres, espaces, - . _ (40 au plus)", "Session name: letters, digits, spaces, - . _ (40 at most)"),
                             sous: nomS, glyphe: "error", garder: true, f: () => {} }]
            if (!lignesS.length && !retourSession) lignesS = [{ titre: Reglages.t("Tape un nom pour enregistrer la disposition actuelle", "Type a name to save the current layout"),
                                             sous: "Sessions", glyphe: "view_quilt", garder: true, f: () => {} }]
            if (retourSession) lignesS.unshift(ligneRetour())
            resultats = lignesS
            if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
            return
        }
        if (act && q.startsWith("+") && modePaquets !== "non") {
            let tp = q.slice(1).trim()
            if (tp.length < 2) resultats = [{ titre: Reglages.t("Tape le nom d'un logiciel à installer", "Type the name of an app to install"),
                                              sous: Reglages.t("Dépôts, AUR et Flatpak", "Repos, AUR and Flatpak"), glyphe: "download", garder: true, f: () => {} }]
            else if (paquetsPour !== tp) resultats = [{ titre: tp, sous: Reglages.t("Recherche dans les logiciels…", "Searching apps…"), glyphe: "hourglass_top", garder: true, f: () => {} }]
            else if (!paquets.length) resultats = [{ titre: Reglages.t("Aucun logiciel ne correspond", "No app matches"), sous: tp, glyphe: "search_off", garder: true, f: () => {} }]
            else resultats = paquets.slice(0, nbResultats + 1).map(p => itemPaquet(p, p.score))
            if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
            return
        }
        if (act && q.startsWith(">")) {
            let c = q.slice(1).trim()
            resultats = c === "" ? [] : [{ titre: c, sous: Reglages.t("Commande dans le terminal", "Command in Terminal"), glyphe: "terminal",
                                          f: () => r.lancerCommande(c) }]
            return
        }

        // « heure tokyo » : l'heure et la date de la ville, l'écart avec ici ; Entrée copie le texte. Ville que la liste ne connaît pas, ou
        // fichier des zones absent : aucune carte (« time machine » reste une recherche ordinaire)
        if (heureVille !== "") {
            let zone = zonesHeure.length ? Saisies.zoneVille(heureVille, zonesHeure) : ""
            let li = zone !== "" && zone === heureZone
                ? Saisies.ligneHeure(heureSortie, Saisies.nomAffiche(heureVille), Reglages.val("ILE_HEURE", "24") === "12", Reglages.t("fr", "en") === "en", -new Date().getTimezoneOffset()) : null
            if (li) out.push({ titre: li.texte, sous: Reglages.t("Heure · ", "Time · ") + li.ecart + Reglages.t(" par rapport à ici · Entrée pour copier", " from here · Enter to copy"),
                               glyphe: "schedule", s: 1000, f: () => Quickshell.execDetached(["wl-copy", "--", li.texte]) })
        }
        // Calcul en tête
        if (calcul !== "") {
            let res = calcul
            out.push({ titre: "= " + res, sous: Reglages.t("Calcul · Entrée pour copier", "Calculation · Enter to copy"), glyphe: "calculate", s: 1000,
                       f: () => Quickshell.execDetached(["wl-copy", res.replace(/^≈?\s*/, "")]) })
        }
        // Applications : déjà ouverte → Entrée en ouvre une nouvelle (Ctrl + Entrée : y aller), sinon Entrée la lance
        var prises = {}
        for (let a = 0; a < applis.length; a++) {
            let ap = applis[a]
            let sa = Math.max(score(qa, ap.name, true), score(qa, ap.generic, false) - 20, score(qa, ap.id, false) - 15, score(qa, ap.keywords, false) - 30)
            if (sa > 0) {
                let id = ap.id, fen = fenetreDe(ap)
                let item = { titre: ap.name, icone: Quickshell.iconPath(ap.icon, true), glyphe: "apps", s: sa * poidsUsage(id) + (fen ? 15 : 0), e: "applis" }
                if (fen) {
                    let adresse = fen.address
                    prises[adresse] = true
                    item.sous = bureauNom(fen)
                    if (Reglages.val("SPOTLIGHT_ENTREE", "nouvelle") === "aller") {
                        item.aide = Reglages.t("↵ y aller · Ctrl ↵ nouvelle", "↵ go to it · Ctrl ↵ new")
                        item.f = () => r.allerA(adresse)
                        item.nouveau = () => r.lancer(id)
                    } else {
                        item.aide = Reglages.t("↵ nouvelle · Ctrl ↵ y aller", "↵ new · Ctrl ↵ go to it")
                        item.f = () => r.lancer(id)
                        item.nouveau = () => r.allerA(adresse)
                    }
                } else {
                    item.sous = ap.generic || "Application"
                    item.f = () => r.lancer(id)
                }
                // Dock : clic droit ou Alt + P (actionDock)
                item.dock = id
                item.epingle = dock.indexOf(id) >= 0
                item.aide = (item.aide || "↵") + "  ·  " + (item.epingle ? Reglages.t("Alt P retirer du dock", "Alt P unpin from dock")
                                                                       : Reglages.t("Alt P épingler au dock", "Alt P pin to dock"))
                out.push(item)
            }
        }
        // Fenêtres ouvertes (celles qui ne sont pas déjà proposées par leur appli)
        for (let i = 0; i < (Reglages.val("SPOTLIGHT_FENETRES", "oui") !== "non" ? fenetres.length : 0); i++) {
            let fe = fenetres[i]
            if (prises[fe.address]) continue
            let sf = Math.max(score(qa, fe.class, false), score(qa, fe.initialTitle, false), score(qa, fe.title, false) - 25)
            if (sf > 0) {
                let adr = fe.address
                out.push({ titre: fe.title, sous: fe.workspace.name === "special:reduites" ? Reglages.t("Fenêtre réduite · Entrée pour la ramener", "Minimized window · Enter to bring it back")
                                                                  : Reglages.t("Fenêtre ouverte · bureau ", "Open window · Desktop ") + fe.workspace.name,
                           icone: Quickshell.iconPath(fe.class, true) || Quickshell.iconPath(fe.class.toLowerCase(), true),
                           glyphe: "select_window", s: sf + 30, e: "applis", f: () => r.allerA(adr) })
            }
        }
        // Pages de l'île et actions
        for (let p = 0; p < pagesIle.length; p++) {
            let pg = pagesIle[p], sp = Math.max(score(qa, pg.t, true), score(qa, pg.k, false) - 15)
            const dansIle = Reglages.pageActive(pg.p)
            if ((!dansIle && !Etat.estPageControle(pg.p)) || (pg.wifi && (Etat.sys || {}).filaire !== undefined)) continue
            if (sp > 0) { let nom = pg.p; out.push({ titre: pg.t, sous: dansIle ? Reglages.t("Dans l'île", "In the island") : Reglages.t("Au Centre de contrôle", "In Control Center"), glyphe: pg.g, s: sp - 5, page: nom }) }
        }
        // Sessions enregistrées : par leur nom (« dev » trouve la session « Dev »)
        for (let ss = 0; ss < sessions.length; ss++) {
            let sc2 = Math.max(score(qa, sessions[ss].nom, true), score(qa, "session " + sessions[ss].nom, false) - 10)
            if (sc2 > 0) out.push(itemSession(sessions[ss], sc2 - 4))
        }
        for (let k = 0; k < actions.length; k++) {
            let ac = actions[k], sc = Math.max(score(qa, ac.t, true), score(qa, ac.k, false) - 15)
            if (ac.ia && (Reglages.iaCoupee || (ac.ia !== "IA_MODE" && horsLigne) || (ac.ia === "IA_ACTIONS" ? !agentPermis : Reglages.val(ac.ia, "oui") === "non"))) continue
            if (ac.siCoupee && !Reglages.iaCoupee) continue
            if (ac.cloud && !(CloudEtat.actif && CloudEtat.associe)) continue
            if ((ac.ppd && Etat.profilsAbsents) || (ac.wifi && (Etat.sys || {}).filaire !== undefined)) continue
            if (sc > 0) out.push({ titre: ac.t, sous: "Action", glyphe: ac.g, s: sc - 8, f: ac.f, garder: ac.garder })
        }
        // Fichiers
        for (let n = 0; n < fichiers.length; n++) {
            let fi = fichiers[n], chemin = fi.path
            out.push({ titre: fi.name, sous: (fi.dir ? Reglages.t("Dossier · ", "Folder · ") : Reglages.t("Fichier · ", "File · ")) + fi.parent,
                       icone: Quickshell.iconPath(iconeFichier(fi.name, fi.dir), true), glyphe: "description",
                       s: Math.min(70, Math.max(15, score(qa, fi.name, true) * 0.75)), e: "fichiers",
                       f: () => Quickshell.execDetached([Etat.bin + "nc-apps", "open", chemin]) })
        }
        // Une question en langage naturel (« comment changer le fond d'écran ») : les réponses de la config en tête
        if (Aide.estQuestion(q)) reponsesAide(q, 3).forEach(e => out.push(itemAide(e, 500 + e.score)))
        // « Que se passe-t-il ? », « ça marche pas »… : le bilan du bureau en tête (même l'IA coupée : nc-diag suffit)
        if (estDiag(q)) out.push(Object.assign({ s: 1000 }, ligneDiag))
        // Attendre la liste des applis : un résultat de calcul ne prime pas sur une appli qui commence par la saisie.
        if (applisLues && !espaceManuel && !estPrefixeAction(q)) {
            const calculPrioritaire = calcul !== "" && !out.some(x => x.e === "applis" && x.s >= 80)
            const voulu = calculPrioritaire || (espace === "actions" && calculEnAttente) ? "actions" : "applis"
            if (espace !== voulu) {
                espace = voulu; sel = 0
                if (voulu === "actions") attentePaquets.restart()
            }
            act = espace === "actions"
        }
        out = out.filter(x => (x.e || "actions") === espace)     // jamais deux espaces mêlés
        out.sort((x, y) => y.s - x.s)
        out = out.slice(0, nbResultats)
        // « port 8080 » / « processus firefox » : leurs lignes en tête, les résultats ordinaires gardés dessous (3 au moins)
        let cartes = act && demandeProc ? lignesProc(demandeProc).slice(0, Math.max(2, nbResultats - 3)) : []
        if (cartes.length) out = cartes.concat(out.slice(0, Math.max(3, nbResultats - cartes.length)))
        // « heure », « horloges » : une carte par ville du réglage HORLOGES_VILLES, devant les résultats ordinaires (« Horloges » l'appli reste)
        if (act && horloges) {
            let zh = Saisies.zonesHorloges(Saisies.villesHorloges(Reglages.val("HORLOGES_VILLES", "")), zonesHeure)
            let cartesH = []
            if (zh.length && zh.map(x => x.zone).join(",") === horlogesCle)
                for (let i = 0; i < zh.length; i++) {
                    let lh = Saisies.ligneHeure(horlogesSorties[i], zh[i].ville, Reglages.val("ILE_HEURE", "24") === "12", Reglages.t("fr", "en") === "en", -new Date().getTimezoneOffset())
                    if (lh) cartesH.push({ titre: lh.texte, sous: Reglages.t("Heure · ", "Time · ") + lh.ecart + Reglages.t(" par rapport à ici · Entrée pour copier", " from here · Enter to copy"),
                                           glyphe: "schedule", s: 1000, f: () => Quickshell.execDetached(["wl-copy", "--", lh.texte]) })
                }
            if (cartesH.length) out = cartesH.concat(out.slice(0, Math.max(3, nbResultats - cartesH.length)))
        }
        // Logiciels à installer dont le nom commence par la saisie : deux au plus, en bas (pas ceux déjà là)
        if (act && q.startsWith(":") && emojiActif) {
            emojis.demander()
            let motE = q.slice(1).trim()
            let trouves = emojis.pret ? emojis.chercher(motE).slice(0, Math.max(8, nbResultats)) : []     // 24 au plus trouvés, 8 à 10 montrés
            resultats = trouves.length ? trouves.map(x => ({ titre: Reglages.t(x.fr, x.en), sous: (x.recent ? Reglages.t("Récent · ", "Recent · ") : "") + Reglages.t("Copier ", "Copy ") + x.e,
                                                             emoji: x.e, f: () => r.copierEmoji(x.e) }))
                      : [{ titre: emojis.echec ? Reglages.t("Liste d'emoji introuvable", "Emoji list not found")
                                  : !emojis.pret ? Reglages.t("Chargement des emoji…", "Loading emoji…")
                                  : motE === "" ? Reglages.t("Tape un mot : :coeur, :rire, :heart", "Type a word: :heart, :laugh, :coeur")
                                  : Reglages.t("Aucun emoji pour « ", "No emoji for “") + motE + Reglages.t(" »", "”"),
                          sous: "", glyphe: "mood", garder: true, f: () => {} }]
            if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
            return
        }
        if (act && modePaquets === "auto" && paquetsPour === q && q.length >= 3) {
            const noms = applis.map(a => (a.id || "").toLowerCase().replace(/\.desktop$/, ""))
            const aInstaller = paquets.filter(p => !p.installe && p.score >= 85 && noms.indexOf(p.nom.toLowerCase()) < 0).slice(0, 2)
            if (aInstaller.length) out = out.slice(0, nbResultats - aInstaller.length).concat(aInstaller.map(p => itemPaquet(p, 0)))
        }
        // Saisie qui commence par un programme (« htop », « ping google.fr ») : la lancer dans le terminal
        const prog = q.split(/\s+/)[0]
        if (act && execs[prog] && !q.startsWith("/")) {
            let commande = q
            out = out.slice(0, out.length && out[0].s >= 90 && q.indexOf(" ") < 0 ? nbResultats - 1 : nbResultats - 2)
            let lancerItem = { titre: commande, sous: Reglages.t("Lancer dans le terminal", "Run in Terminal"), glyphe: "terminal", aide: "↵", f: () => r.lancerCommande(commande) }
            // Avec des arguments, ou si rien ne lui correspond vraiment : en tête
            if (q.indexOf(" ") >= 0 || !out.length || out[0].s < 90) out.unshift(lancerItem); else out.push(lancerItem)
        }
        if (act && retourSession) out.unshift(ligneRetour())     // une session supprimée depuis la recherche ordinaire
        if (espace === "applis" && retourDock) out.unshift(ligneRetourDock())    // une appli épinglée (ou retirée) à l'instant
        // Sources arrivées après coup (fichiers, calcul) : la ligne choisie reste la même, même si elle change de rang
        let choisie = sel > 0 ? resultats[sel] : null
        resultats = out
        if (choisie) { let i = out.findIndex(x => x.titre === choisie.titre && x.sous === choisie.sous); if (i >= 0) sel = i }
        if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
    }
    // Liste refaite (sources arrivées, saisie changée) : la suppression demandée ne vaut que pour la même ligne
    onResultatsChanged: {
        if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)
        let x = confirmer >= 0 ? resultats[confirmer] : null
        if (confirmer >= 0 && (!x || !x.suppr || x.titre !== titreConfirme)) annulerSuppr()
    }

    function lancer(id) {
        Quickshell.execDetached([Etat.bin + "nc-apps", "launch", id])
        // Suivre l'appli : sa fenêtre peut s'ouvrir sur un autre bureau (Discord réduit dans la zone de notification
        // ressort là où il était) ; dès qu'elle apparaît, on y va
        var ap = applis.find(x => x.id === id)
        if (ap) {
            suivi.noms = [ap.wmclass, ap.id, ap.exe === "env" ? "" : ap.exe].filter(x => x).map(x => x.toLowerCase())
            suivi.avant = fenetres.map(f => f.address)
            suivi.fin = Date.now() + 10000
            suivi.restart()
        }
        try {
            let u = Object.assign({}, usage)
            let e = u[id] || { n: 0 }
            u[id] = { n: (e.n || 0) + 1, t: Math.floor(Date.now() / 1000) }
            usage = u
            fichierUsage.setText(JSON.stringify(u))
        } catch (err) {}
    }
    Timer {
        id: suivi
        property var noms: []
        property var avant: []
        property real fin: 0
        interval: 400; repeat: true
        onTriggered: { if (Date.now() > fin) stop(); else if (!chercheFenetre.running) chercheFenetre.running = true }
    }
    Process {
        id: chercheFenetre
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                var l = []
                try { l = JSON.parse(text) } catch (e) { return }
                var f = l.find(c => c.mapped && suivi.noms.indexOf((c.class || "").toLowerCase()) >= 0 && suivi.avant.indexOf(c.address) < 0)
                if (f) { r.allerA(f.address); suivi.stop() }    // arrêter le suivi peut décharger le Spotlight : après
            }
        }
    }
    property bool entreeEnAttente: false
    property bool applisLues: false          // la liste d'applis a été lue (vide ou non) ou a échoué : plus d'attente
    // Encore du travail après la fermeture (suivre la fenêtre d'une appli lancée, Entrée en attente) : reste chargée
    // Un enregistrement ou une suppression de session en cours aussi : décharger le Spotlight arrêterait nc-session
    // (running seul : un nc-session introuvable, jamais lancé, ne garderait pas le Spotlight chargé pour rien)
    // Un épinglage au dock aussi (nc-dock arrêté en route : rien d'écrit, mais rien de fait non plus)
    // Des actions confirmées en cours aussi : arrêtées au milieu, elles seraient notées « interrompues » (revue B2-01)
    // Une réparation du bilan aussi (nc-diag reparer), et celles de « Tout réparer » qui attendent leur tour
    readonly property bool occupe: suivi.running || entreeEnAttente || enregistreur.running || supprimeur.running || modifDock.running
                                   || executeur.running || diag.reparationEnCours
    function valider(i, nouveau) {
        if (i === confirmer && resultats[i]) { confirmerSuppr(); return }     // ↵ oui : la suppression demandée sur cette ligne
        // Applis pas encore chargées (on tape vite juste après Super + R) : on attend la liste avant de choisir
        // (pas pour « ? », « ! », « > », « + » ni une question : leurs réponses ne dépendent pas des applis)
        if (!applisLues && espace === "applis" && !/^([?>+!@:;]|sessions? |(mdp|password)(\s|$))/i.test(q) && !Aide.estQuestion(q) && !estDiag(q)
            && !(modeDiag && q === diagPour)) { entreeEnAttente = true; return }
        var x = resultats[i]
        if (!x) return
        if (x.page) { Etat.ouvrirPage(Etat.ecranOuvert, x.page); return }
        if (x.garder) { x.f(); return }        // question à l'IA : le Spotlight reste ouvert pour la réponse
        // Action d'abord : fermer l'île décharge le Spotlight tout de suite (ses fonctions n'existeraient plus)
        if (nouveau && x.nouveau) x.nouveau(); else x.f()
        Etat.fermer()
    }

    // ── Dessin ──
    Rectangle {
        objectName: r.planDeCoupe ? "nc-spotlight-plan-de-coupe" : r.pointDeFuite ? "nc-spotlight-point-de-fuite" : r.enseigne ? "nc-spotlight-enseigne" : r.regieVideo ? "nc-spotlight-regie-video" : PetalePanneaux.noctalia ? "nc-spotlight-profil-origine" : "nc-spotlight-horizon"
        visible: r.atlas && (r.planDeCoupe || r.pointDeFuite || r.enseigne || r.regieVideo || PetalePanneaux.nord || PetalePanneaux.noctalia)
        anchors.fill: parent
        radius: Math.min(r.planDeCoupe ? 3 : r.regieVideo ? 14 : PetalePanneaux.noctalia ? 15 : r.pointDeFuite ? 8 : 9, width / 2, height / 2)
        color: PetalePanneaux.papier
        border.color: PetalePanneaux.filet
    }
    Rectangle {
        objectName: "nc-spotlight-aluminium"
        visible: r.aluminium
        anchors.fill: parent
        radius: Math.min(17, width / 2, height / 2)
        color: r.paletteAtlas.papier
        border.color: r.paletteAtlas.filet
        gradient: Gradient {
            GradientStop { position: 0; color: Couleurs.couleursFond ? r.paletteAtlas.fondDoux : "#edf1fa" }
            GradientStop { position: .45; color: r.paletteAtlas.papier }
        }
    }
    // Un clic sur une zone sans rien dedans (loupe, marges) garde le Spotlight ouvert et rend le focus au champ
    MouseArea {
        objectName: "nc-spotlight-fond"
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: champ.forceActiveFocus()
    }
    // Les modèles éditoriaux et les consoles de l'atlas ouvrent la saisie comme une ligne de texte.
    Item {
        id: barre
        width: parent.width; height: r.atlas ? 40 : 64
        Rectangle {
            height: 2; gradient: PetalePanneaux.filetVideo
            visible: r.regieVideo
            x: r.marge; y: 1
            width: Math.max(0, parent.width - 2 * x)
            opacity: .65
        }
        Rectangle {
            visible: r.enseigne
            x: r.marge; anchors.bottom: parent.bottom
            width: Math.max(0, parent.width - 2 * x); height: 1
            color: PetalePanneaux.filet
            Rectangle { width: Math.min(46, parent.width); height: 1; color: PetalePanneaux.accent }
        }
        Rectangle {
            visible: r.pointDeFuite
            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
            width: Math.max(0, parent.width - 2 * r.marge); height: 1; color: PetalePanneaux.filet
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(42, parent.width); height: 1; color: PetalePanneaux.accent
            }
        }
        Rectangle {
            visible: r.planDeCoupe
            x: r.marge; anchors.bottom: parent.bottom
            width: Math.max(0, parent.width - 2 * x); height: 1
            color: PetalePanneaux.filet
        }
        Rectangle {
            visible: r.atelier
            anchors.top: parent.top; anchors.topMargin: 2
            x: r.marge; width: 30; height: 2; color: PetalePanneaux.ambre
        }
        Rectangle {
            visible: r.cour
            anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.top; anchors.topMargin: 6
            width: 36; height: 1; color: PetalePanneaux.filet
        }
        Item {
            id: loupe
            x: r.marge + 2; width: r.atlas ? 15 : 20; height: width
            anchors.verticalCenter: parent.verticalCenter
            Ico { anchors.centerIn: parent; visible: r.invite === ""; nom: "search"; taille: loupe.width
                  color: r.atlas ? r.paletteAtlas.secondaire : Couleurs.texteSec }
            Texte { anchors.centerIn: parent; visible: r.invite !== ""; text: r.invite
                    color: r.atlas ? r.paletteAtlas.accent : Couleurs.texteSec
                    font.family: r.atlas ? PetalePanneaux.titre : Couleurs.police; font.pixelSize: 15 }
        }
        TextInput {
            id: champ
            objectName: "nc-spotlight-champ"
            anchors.left: loupe.right; anchors.leftMargin: r.atlas ? 5 : 18
            anchors.right: r.ongletsEnLigne ? parent.right : echapTouche.left
            anchors.rightMargin: r.ongletsEnLigne ? onglets.width + r.marge : r.atlas ? 8 : 12
            anchors.verticalCenter: parent.verticalCenter
            color: r.atlas ? r.paletteAtlas.encre : Couleurs.texte
            selectionColor: r.atlas ? r.paletteAtlas.rose : Couleurs.accent
            selectedTextColor: r.atlas ? r.paletteAtlas.encre : Couleurs.surAccent
            font.family: r.atlas ? PetalePanneaux.titre : Couleurs.police
            font.pixelSize: r.atlas ? 17 : 27; font.weight: Font.Medium
            clip: true
            cursorVisible: activeFocus
            Keys.onPressed: e => r.toucheDock(e)       // Alt + P : épingler au dock (ou retirer)
            Keys.onEscapePressed: r.echap()
            Keys.onDeletePressed: e => { e.accepted = r.toucheSuppr((e.modifiers & Qt.ShiftModifier) !== 0) }
            Keys.onDownPressed: r.sel = Math.min(r.resultats.length - 1, r.sel + 1)
            Keys.onUpPressed: r.sel = Math.max(0, r.sel - 1)
            Keys.onTabPressed: r.espaceSuivant(1)
            Keys.onBacktabPressed: r.espaceSuivant(-1)
            // ← → : changent d'espace sans texte à parcourir, ou avec Ctrl ; sinon le curseur bouge
            Keys.onLeftPressed: e => { if (champ.text === "" || (e.modifiers & Qt.ControlModifier)) r.espaceSuivant(-1); else e.accepted = false }
            Keys.onRightPressed: e => { if (champ.text === "" || (e.modifiers & Qt.ControlModifier)) r.espaceSuivant(1); else e.accepted = false }
            Keys.onReturnPressed: e => r.valider(r.sel, (e.modifiers & Qt.ControlModifier) !== 0)
            Keys.onEnterPressed: e => r.valider(r.sel, (e.modifiers & Qt.ControlModifier) !== 0)
            Texte {
                visible: champ.text === ""
                anchors.verticalCenter: parent.verticalCenter
                text: Reglages.t("Rechercher", "Search"); secondaire: true
                color: r.atlas ? r.paletteAtlas.secondaire : Couleurs.texteSec
                font.family: champ.font.family; font.pixelSize: champ.font.pixelSize
            }
        }
        Rectangle {
            id: echapTouche
            objectName: "nc-lanceur-echap"
            visible: !r.ongletsEnLigne
            anchors.right: parent.right; anchors.rightMargin: r.marge; anchors.verticalCenter: parent.verticalCenter
            width: r.atlas ? 40 : 49; height: r.atlas ? 18 : 21
            radius: r.aluminium ? 6 : r.atlas ? (PetalePanneaux.angulaire || PetalePanneaux.themePapier ? 0 : 3) : Couleurs.rayon(5, width, height)
            color: r.atlas ? "transparent" : Qt.alpha(Couleurs.voile, 0.06)
            border.width: 1; border.color: r.atlas ? r.paletteAtlas.filet : Qt.alpha(Couleurs.voile, 0.22)
            Texte { anchors.centerIn: parent; text: Reglages.t("Échap", "Esc")
                    font.pixelSize: r.atlas ? 10 : 11; secondaire: true
                    font.family: r.atlas ? PetalePanneaux.corps : Couleurs.police
                    color: r.atlas ? r.paletteAtlas.secondaire : Couleurs.texteSec }
            MouseArea { anchors.fill: parent; onClicked: r.echap() }
        }
    }
    LanceurOnglets {
        id: onglets
        objectName: "nc-lanceur-onglets"
        anchors.top: r.ongletsEnLigne ? barre.top : barre.bottom
        anchors.topMargin: r.ongletsEnLigne ? barre.height - height : 0
        x: r.ongletsEnLigne ? parent.width - width - r.marge : 0
        width: r.ongletsEnLigne ? 164 : parent.width
        atlas: r.atlas
        marge: r.ongletsEnLigne ? 0 : r.marge
        espace: r.espace
        espaces: r.espaces
        onChoisir: nom => { r.changerEspace(nom); champ.forceActiveFocus() }
    }
    Rectangle {
        visible: r.ongletsEnLigne
        anchors.bottom: onglets.bottom
        x: r.marge; width: Math.max(0, r.width - 2 * r.marge); height: 1
        color: r.paletteAtlas.filet; z: -1
    }

    // Réponse de l'IA (« ? … »), ou le résumé du bilan (« Que se passe-t-il ? » : celui de nc-diag, puis celui de l'IA)
    Rectangle {
        id: zoneReponse
        objectName: "nc-spotlight-reponse"
        readonly property bool enDiag: r.modeDiag && r.q === r.diagPour && r.reponseAide === ""
        // Seulement dans les Actions : Tab vers Applis ou Fichiers la cache (la réponse reste pour le retour)
        visible: r.espace === "actions" && (r.reponseAide !== "" || (enDiag && diag.resume !== "") || ((r.q.startsWith("?") || ((r.q.startsWith("!") && r.modeTexte || r.q.startsWith("@") && r.modeAgent) && r.q === r.questionPosee)) && (r.reflechit || r.reponse !== "")))
        readonly property bool attend: !enDiag && r.reflechit && r.reponse === ""
        // Plan de rangement en zones (« me montrer le plan d'abord ») : une mini-carte de l'écran plutôt qu'une liste
        readonly property var zones: !enDiag && r.plan && r.plan.actions ? r.plan.actions.filter(a => a.outil === "fenetre_zone" && a.args) : []
        anchors.top: onglets.bottom; anchors.topMargin: r.espaceReponse
        x: r.marge; width: parent.width - 2 * x
        radius: r.aluminium ? 11 : r.atlas ? (PetalePanneaux.angulaire || PetalePanneaux.themePapier ? 0 : 6) : Couleurs.rayon(16, width, height)
        color: r.atlas ? r.paletteAtlas.rose : Couleurs.gris2
        height: Math.min(12 + enTete.height + (texteReponse.visible ? 6 + texteReponse.implicitHeight : 0)
                         + (miniCarte.visible ? 10 + miniCarte.height : 0) + 14, 420)
        clip: true
        Row {
            id: enTete
            x: 14; y: 12; spacing: 8
            // Le bilan : l'Etincelle de l'IA pendant qu'elle l'explique, sinon le cœur du bilan
            Etincelle {
                visible: !zoneReponse.enDiag || diag.iaEnCours
                anchors.verticalCenter: parent.verticalCenter; taille: 15; tourne: zoneReponse.enDiag || r.reflechit
                agent: zoneReponse.enDiag ? diag.agent : r.agentReponse
            }
            Ico {
                objectName: "nc-spotlight-bilan"
                visible: zoneReponse.enDiag && !diag.iaEnCours
                anchors.verticalCenter: parent.verticalCenter; nom: "monitor_heart"; taille: 16
                color: r.atlas ? r.paletteAtlas.accent : Couleurs.accent
            }
            Texte { anchors.verticalCenter: parent.verticalCenter; secondaire: true; font.pixelSize: 12
                    width: r.atlas ? zoneReponse.width - 2 * enTete.x - 16 - enTete.spacing : implicitWidth
                    font.family: r.atlas ? PetalePanneaux.corps : Couleurs.police
                    color: r.atlas ? r.paletteAtlas.secondaire : Couleurs.texteSec
                    text: r.reponseAide !== "" ? Reglages.t("Aide de la config · ", "Config help · ") + r.titreAide
                        : zoneReponse.enDiag ? (diag.iaEnCours ? (r.nomIA || Reglages.t("L'IA", "The AI")) + Reglages.t(" regarde le bilan…  ·  Échap l'arrête", " is reading the check…  ·  Esc stops it")
                                                : diag.source === "ia" ? Reglages.t("Bilan · expliqué par ", "Check · explained by ") + diag.ia : Reglages.t("Bilan", "Check"))
                        : zoneReponse.attend ? r.iaReponse + Reglages.t(" réfléchit…", " is thinking…") : r.iaReponse }
        }
        Text {
            id: texteReponse
            anchors.top: enTete.bottom; anchors.topMargin: 6
            x: 14; width: parent.width - 28
            // Filtré quel que soit le format : text et textFormat sont deux liaisons, Qt peut lire l'un avec l'ancien état de l'autre
            text: AssistantEtat.sansReseau(r.reponseAide !== "" ? r.reponseAide : zoneReponse.enDiag ? diag.resume : AssistantEtat.formater(r.reponse))
            visible: !zoneReponse.attend || r.reponseAide !== ""
            color: r.atlas ? r.paletteAtlas.encre : Couleurs.texte
            font.family: r.atlas ? PetalePanneaux.corps : Couleurs.police; font.pixelSize: 14; wrapMode: Text.Wrap
            textFormat: r.reponseAide !== "" || zoneReponse.enDiag ? Text.PlainText : Text.MarkdownText
        }
        // Mini-carte : l'écran aux proportions 16:10, chaque zone en carte arrondie avec le nom de son appli
        Rectangle {
            id: miniCarte
            objectName: "nc-spotlight-mini-carte"
            visible: zoneReponse.zones.length > 0 && !zoneReponse.attend && r.reponseAide === ""
            anchors.top: texteReponse.bottom; anchors.topMargin: 10
            x: 14; width: Math.min(parent.width - 28, 300); height: Math.round(width * 10 / 16)
            radius: r.atlas ? zoneReponse.radius : Couleurs.rayon(12, width, height)
            color: r.atlas ? r.paletteAtlas.papier : Qt.alpha(Couleurs.fond, 0.6)
            Repeater {
                model: zoneReponse.zones
                Rectangle {
                    required property var modelData
                    required property int index
                    readonly property real e: 3
                    x: miniCarte.width * Number(modelData.args.x) / 100 + e
                    y: miniCarte.height * Number(modelData.args.y) / 100 + e
                    width: Math.max(4, miniCarte.width * Number(modelData.args.largeur) / 100 - 2 * e)
                    height: Math.max(4, miniCarte.height * Number(modelData.args.hauteur) / 100 - 2 * e)
                    radius: r.atlas ? zoneReponse.radius : Math.min(9, Math.min(width, height) / 3)
                    color: r.atlas ? r.paletteAtlas.rose : index % 2 ? Couleurs.carteSurvol : Couleurs.carte
                    border.width: modelData.fait ? 1.5 : 0; border.color: r.atlas ? r.paletteAtlas.accent : Couleurs.accent
                    Texte {
                        anchors.centerIn: parent; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter
                        text: String(modelData.libelle || "").split(" :")[0]; font.pixelSize: 11; secondaire: true
                        font.family: r.atlas ? PetalePanneaux.corps : Couleurs.police
                        color: r.atlas ? r.paletteAtlas.secondaire : Couleurs.texteSec
                    }
                }
            }
        }
    }

    // Résultats : un seul espace à la fois
    Column {
        id: liste
        anchors.top: zoneReponse.visible ? zoneReponse.bottom : onglets.bottom; anchors.topMargin: r.espaceResultats
        x: r.marge + (r.chenal ? 8 : 0); width: Math.max(0, parent.width - x - r.marge - (apercuVideo.active ? apercuVideo.width + 6 : 0)); spacing: r.atlas ? 1 : 2
        Repeater {
            model: r.resultats
            LanceurLigne {
                width: liste.width; height: r.hauteurLigne
                atlas: r.atlas
                numerote: atlas && r.espace === "applis" && (r.atelier || PetalePanneaux.themePapier || PetalePanneaux.matrice)
                choisi: index === r.sel
                confirme: index === r.confirmer
                onSurvol: p => r.survol(index, p)
                onValider: nouveau => r.valider(index, nouveau)
                onClicDroit: r.actionDock(index)
                onSupprimer: r.demanderSuppr(index)
            }
        }
    }
    Loader {
        id: apercuVideo
        active: r.regieVideo && r.width >= 340 && r.espace === "applis" && r.resultats.length > 0
        readonly property var selection: active ? r.resultats[r.sel] : null
        anchors.top: liste.top; anchors.right: parent.right; anchors.rightMargin: r.marge
        width: active ? Math.floor(r.width * .35) : 0
        height: Math.min(liste.height, 94)
        sourceComponent: Rectangle {
            objectName: "nc-spotlight-apercu-video"
            radius: 8
            border.color: r.paletteAtlas.filet
            color: PetalePanneaux.fondDoux
            Accessible.ignored: true
            Column {
                width: parent.width - 16
                anchors.centerIn: parent
                spacing: 3
                Ico {
                    visible: apercuVideo.height >= 76
                    nom: apercuVideo.selection?.glyphe || "apps"
                    taille: 18; color: PetalePanneaux.sarcelle
                }
                Texte {
                    objectName: "nc-spotlight-apercu-titre"
                    width: parent.width
                    text: apercuVideo.selection?.titre ?? ""
                    textFormat: Text.PlainText
                    font.family: PetalePanneaux.titre; font.weight: Font.DemiBold; font.pixelSize: 13
                    color: r.paletteAtlas.encre
                }
                Texte {
                    visible: apercuVideo.height >= 54 && text !== ""
                    width: parent.width
                    text: apercuVideo.selection?.sous ?? ""
                    textFormat: Text.PlainText
                    font.family: PetalePanneaux.corps; font.pixelSize: 10
                    color: r.paletteAtlas.secondaire
                }
            }
        }
    }
    Rectangle {
        visible: r.chenal && liste.height > 0
        anchors.top: liste.top
        anchors.right: liste.left; anchors.rightMargin: 5
        width: 1; height: liste.height
        color: PetalePanneaux.filet
    }
    LanceurPied {
        id: pied
        y: r.hauteurVoulue - height; width: parent.width; total: r.resultats.length
        atlas: r.atlas
        marge: r.marge
    }
}
