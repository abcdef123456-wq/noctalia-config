import QtQuick
import "ThemeAgents.js" as ThemeAgents

Item {
    id: vue

    property bool dansPanneau: true
    property real largeurContenu: 320
    property bool focusListe: false
    property var brouillons: ({})
    property string sessionSaisieId: ""
    property bool _syncBrouillon: false
    readonly property bool brouillonOrphelin: msg.text !== "" && sessionSaisieId !== "" && !Agents.sessionActiveOuVisible(sessionSaisieId)
    // Une autorisation attend : un texte suivi d'Entrée la validerait, rien ne part (nc-claude refuse aussi)
    readonly property bool autorisationAttend: detailCarte.s !== null && (detailCarte.s.etatBrut === "demande" || detailCarte.s.etatBrut === "terminal")
    property var refus: ({ id: "", raison: "" })             // dernier envoi : sa session, et la raison s'il est refusé
    readonly property string avisSaisie: autorisationAttend && msg.text !== ""
        ? Reglages.t("Une autorisation attend : réponds-y d'abord", "A permission is waiting: answer it first")
        : refus.id === sessionSaisieId ? refus.raison : ""
    readonly property bool cibleSaisieValide: !autorisationAttend && !Agents.ecritureEnCours && sessionSaisieId !== "" && detailCarte.s !== null && String(detailCarte.s.id) === sessionSaisieId && vue.sessions.some(x => x.id === sessionSaisieId && x.ecrire === true)
    signal fermerDemande()
    signal ouvrirTerminalDemande()

    function synchroniserBrouillonCarte(force) {
        var sid = detailCarte.s ? String(detailCarte.s.id) : ""
        var prec = vue.sessionSaisieId
        if (!force && sid === prec) return
        if (!force && prec !== "" && !Agents.sessionActiveOuVisible(prec) && msg.text !== "") {
            // Session disparue pendant la saisie : garder le texte affiché sans changer le destinataire ni permettre l'envoi.
            return
        }
        if (prec !== "" && prec !== sid) {
            var copie = Object.assign({}, vue.brouillons)
            if (msg.text !== "") copie[prec] = msg.text
            else delete copie[prec]
            vue.brouillons = copie
        }
        vue.sessionSaisieId = sid
        vue._syncBrouillon = true
        msg.text = sid !== "" ? (vue.brouillons[sid] || "") : ""
        vue._syncBrouillon = false
    }

    function choisirSession(sid) {
        if (!sid) return
        var suivant = String(sid)
        if (vue.sessionSaisieId !== "" && vue.sessionSaisieId !== suivant) {
            var copie = Object.assign({}, vue.brouillons)
            if (msg.text !== "") copie[vue.sessionSaisieId] = msg.text
            else delete copie[vue.sessionSaisieId]
            vue.brouillons = copie
        }
        vue.sessionSaisieId = suivant
        vue._syncBrouillon = true
        msg.text = vue.brouillons[suivant] || ""
        vue._syncBrouillon = false
        Agents.selectionnerSession(suivant)
    }

    function envoyerBrouillon() {
        if (!vue.cibleSaisieValide || msg.text.trim() === "") return
        var cible = vue.sessionSaisieId
        var texte = msg.text
        var copie = Object.assign({}, vue.brouillons)
        delete copie[cible]
        vue.brouillons = copie
        vue._syncBrouillon = true
        msg.text = ""
        vue._syncBrouillon = false
        vue.sessionSaisieId = detailCarte.s ? String(detailCarte.s.id) : ""
        vue.refus = { id: cible, raison: "" }
        Agents.ecrire(cible, texte)
    }
    // Envoi refusé : le texte revient (sans effacer ce qui a été tapé depuis), avec la raison
    Connections {
        target: Agents
        ignoreUnknownSignals: true
        function onEcritureRefusee(id, texte, raison) {
            if (vue.refus.id !== id) return
            vue.refus = { id: id, raison: raison }
            if (!vue.brouillons[id]) {
                var copie = Object.assign({}, vue.brouillons)
                copie[id] = texte
                vue.brouillons = copie
            }
            if (vue.sessionSaisieId === id) {
                vue._syncBrouillon = true
                msg.text = vue.brouillons[id]
                vue._syncBrouillon = false
            }
        }
    }

    onSessionsChanged: {
        if (!focusListe || boutonFermer.activeFocus || boutonTerminal.activeFocus) return
        Qt.callLater(() => {
            var liste = vue.sessions
            var cibleId = vue.sessionCourante ? vue.sessionCourante.id : ""
            var idx = liste.findIndex(s => s.id === cibleId)
            var item = idx >= 0 ? repSessions.itemAt(idx) : null
            if (item) item.forceActiveFocus(Qt.OtherFocusReason)
        })
    }

    readonly property bool etendue: PetalePanneaux.actif
    readonly property bool animer: !Reglages.sobre
    readonly property color papier: etendue ? PetalePanneaux.papier : Couleurs.fond
    readonly property color fondDoux: etendue ? PetalePanneaux.fondDoux : Couleurs.carte
    readonly property color filet: etendue ? PetalePanneaux.filet : Couleurs.bordureSubtile
    readonly property color encre: etendue ? PetalePanneaux.encre : Couleurs.texte
    readonly property color secondaire: ThemeAgents.lisible(etendue ? PetalePanneaux.secondaire : Couleurs.texteSec, papier, encre)
    readonly property color accent: etendue ? PetalePanneaux.accent : Couleurs.accent
    readonly property color ambre: etendue ? PetalePanneaux.ambre : Couleurs.orange
    readonly property string police: etendue ? PetalePanneaux.corps : Couleurs.police
    readonly property string policeTitre: etendue ? PetalePanneaux.titre : Couleurs.police
    readonly property real rayonPanneau: ThemeAgents.rayonPanneau(Couleurs.themeActif, PetalePanneaux.angulaire)

    readonly property var sessions: {
        var actives = Agents.sessionsActives || []
        if (vue.dansPanneau) return actives
        var vus = {}
        var out = []
        for (let i = 0; i < actives.length; i++) {
            vus[actives[i].id] = true
            out.push(actives[i])
        }
        var page = Agents.sessionsPage || []
        for (let i = 0; i < page.length; i++) {
            let s = page[i]
            if (!s || !s.id || vus[s.id]) continue
            let k = Agents.agent(s), info = Agents.ias[k]
            let etapes = Array.isArray(s.etapes) ? s.etapes : []
            let derniere = etapes.length ? etapes[etapes.length - 1] : null
            let att = s.etat === "demande" || s.etat === "terminal" || s.etat === "attente"
            out.push({
                id: String(s.id),
                agent: k,
                marque: info ? info.titre : "Claude Code",
                projet: String(s.projet || (info ? info.nom : k)),
                statut: att ? "waiting" : "working",
                etatBrut: String(s.etat || ""),
                etape: String(s.etape || (derniere && derniere.texte) || ""),
                etapeIcone: String(s.icone || (derniere && derniere.icone) || ""),
                etapeTemps: Number((derniere && derniere.t) || s.maj || 0),
                horodatageAttente: Number((s.question && s.question.t) || s.maj || 0),
                questionTitre: String((s.question && s.question.titre) || ""),
                questionTexte: String((s.question && s.question.texte) || ""),
                demande: null,
                terminal: Number(s.terminal) || 0,
                shell: Number(s.shell) || 0,
                classe: String(s.classe || ""),
                ecrire: s.ecrire === true,
                ajouts: Number(s.ajouts) || 0,
                retraits: Number(s.retraits) || 0,
                etapes: etapes,
                session: s
            })
        }
        return out
    }

    readonly property var sessionCourante: {
        var liste = vue.sessions
        if (!liste.length) return null
        if (!vue.dansPanneau && Agents.cible !== "") {
            var parCible = liste.find(s => s.id === Agents.cible)
            if (parCible) return parCible
        }
        var sel = liste.find(s => s.id === Agents.selectionId)
        return sel || liste[0]
    }
    readonly property int nbSessions: sessions.length
    readonly property int nbAttente: sessions.filter(s => s.statut === "waiting").length
    readonly property int nbTravail: sessions.length - nbAttente
    readonly property string texteCompteurs: {
        if (nbSessions === 0) return Reglages.t("Aucune session active", "No active session")
        if (nbSessions === 1) {
            return nbAttente === 1
                ? Reglages.t("1 en attente", "1 waiting")
                : Reglages.t("1 en cours", "1 working")
        }
        var parties = [nbSessions + " sessions"]
        if (nbAttente > 0) parties.push(nbAttente + " " + Reglages.t("en attente", "waiting"))
        if (nbTravail > 0) parties.push(nbTravail + " " + Reglages.t("en cours", "working"))
        return parties.join("  /  ")
    }

    readonly property real hauteurEntete: 54
    readonly property real hauteurListe: Math.min(dansPanneau ? 176 : 220, listeCol.implicitHeight)
    readonly property real hauteurDetail: detailCarte.visible ? detailCarte.implicitHeight : 0
    readonly property real hauteurIdeale: hauteurEntete + (sessions.length ? hauteurListe + 8 : 24) + (hauteurDetail > 0 ? hauteurDetail + 10 : 0)

    implicitWidth: largeurContenu
    implicitHeight: hauteurIdeale

    function defiler(dy) {
        var maxY = Math.max(0, listeDefil.contentHeight - listeDefil.height)
        if (maxY <= 0.5) return false
        var n = Math.max(0, Math.min(maxY, listeDefil.contentY + (dy > 0 ? -1 : 1) * Math.max(36, listeDefil.height * 0.7)))
        if (Math.abs(n - listeDefil.contentY) < 0.5) return false
        listeDefil.contentY = n
        return true
    }

    function deplacerSelection(delta) {
        var liste = vue.sessions
        if (!liste.length) return
        var idx = liste.findIndex(s => s.id === (vue.sessionCourante ? vue.sessionCourante.id : ""))
        if (idx < 0) idx = 0
        var suivant = Math.max(0, Math.min(liste.length - 1, idx + delta))
        vue.choisirSession(liste[suivant].id)
        var item = repSessions.itemAt(suivant)
        if (item) item.forceActiveFocus(Qt.TabFocusReason)
    }

    Rectangle {
        visible: vue.dansPanneau
        x: 14
        y: 2
        width: 26
        height: 2
        radius: 1
        color: vue.accent
    }

    Item {
        id: entete
        x: 14
        y: 8
        width: Math.max(0, vue.width - 28)
        height: 40

        Column {
            anchors.left: parent.left
            anchors.right: boutonFermer.visible ? boutonFermer.left : parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                width: parent.width
                text: vue.dansPanneau ? Reglages.t("Activité des agents", "Agent activity") : Agents.titre
                textFormat: Text.PlainText
                font.family: vue.policeTitre
                font.pixelSize: 15
                font.weight: Font.Bold
                color: vue.encre
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: vue.texteCompteurs
                textFormat: Text.PlainText
                font.family: vue.police
                font.pixelSize: 10
                color: vue.secondaire
                elide: Text.ElideRight
            }
        }

        ControleAction {
            id: boutonFermer
            objectName: "nc-agents-fermer"
            visible: vue.dansPanneau
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 24
            padding: 0
            text: Reglages.t("Fermer l’activité des agents", "Close agent activity")
            onActiveFocusChanged: if (activeFocus) vue.focusListe = false
            onClicked: vue.fermerDemande()
            background: Rectangle {
                radius: Math.min(4, vue.rayonPanneau)
                color: boutonFermer.contientPointeur ? Qt.lighter(vue.fondDoux, 1.08) : vue.fondDoux
                border.width: 1
                border.color: vue.filet
                Behavior on color { enabled: vue.animer; ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
            }
            contentItem: Text {
                text: "×"
                textFormat: Text.PlainText
                font.family: vue.police
                font.pixelSize: 15
                font.weight: Font.Bold
                color: vue.encre
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    Rectangle {
        id: separateur
        x: 13
        y: 52
        width: Math.max(0, vue.width - 26)
        height: 1
        color: vue.filet
    }

    Flickable {
        id: listeDefil
        objectName: "nc-agents-liste"
        x: 12
        y: 57
        width: Math.max(0, vue.width - 24)
        height: vue.hauteurListe
        contentWidth: width
        contentHeight: listeCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        property real memoireY: 0
        property bool restaurationEnCours: false
        onContentYChanged: if (!restaurationEnCours) memoireY = contentY
        onContentHeightChanged: {
            restaurationEnCours = true
            contentY = Math.max(0, Math.min(memoireY, Math.max(0, contentHeight - height)))
            restaurationEnCours = false
        }

        Column {
            id: listeCol
            width: listeDefil.width
            spacing: 4

            Repeater {
                id: repSessions
                model: vue.sessions

                ControleAction {
                    id: ligne
                    required property var modelData
                    required property int index
                    readonly property var s: modelData
                    readonly property bool attente: s.statut === "waiting"
                    readonly property bool selectionnee: vue.sessionCourante && vue.sessionCourante.id === s.id
                    readonly property string libelleStatut: attente ? Reglages.t("En attente", "Waiting") : Reglages.t("En cours", "Working")
                    readonly property color fondLigne: selectionnee
                        ? ThemeAgents.melanger(attente ? vue.ambre : vue.accent, 0.13, vue.fondDoux)
                        : (contientPointeur ? ThemeAgents.melanger(vue.fondDoux, 0.45, vue.papier) : "transparent")
                    readonly property color couleurStatut: ThemeAgents.lisible(attente ? vue.ambre : vue.accent,
                        selectionnee ? fondLigne : vue.papier, vue.encre)
                    readonly property color couleurProjet: ThemeAgents.lisible(vue.secondaire,
                        selectionnee ? fondLigne : vue.papier, vue.encre)

                    objectName: "nc-agents-ligne-" + s.id
                    width: listeCol.width
                    height: 36
                    padding: 0
                    Accessible.role: Accessible.ListItem
                    Accessible.name: s.marque + ", " + s.projet + ", " + libelleStatut
                        + (s.etape ? " : " + s.etape : "")

                    onClicked: vue.choisirSession(s.id)
                    onActiveFocusChanged: if (activeFocus) vue.focusListe = true
                    Keys.onUpPressed: event => { vue.deplacerSelection(-1); event.accepted = true }
                    Keys.onDownPressed: event => { vue.deplacerSelection(1); event.accepted = true }

                    background: Rectangle {
                        radius: Math.min(4, vue.rayonPanneau)
                        color: ligne.fondLigne
                        border.width: ligne.selectionnee ? 1 : 0
                        border.color: ligne.attente ? vue.ambre : vue.filet
                        Behavior on color { enabled: vue.animer; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        Behavior on border.color { enabled: vue.animer; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }

                    contentItem: Item {
                        LogoAgent {
                            x: 6
                            y: 5
                            taille: 13
                            agent: ligne.s.agent
                            couleur: vue.encre
                            fondDecoupe: ligne.selectionnee ? ligne.fondLigne : vue.papier
                        }
                        Text {
                            id: txtMarque
                            x: 24
                            y: 3
                            text: ligne.s.marque
                            textFormat: Text.PlainText
                            font.family: vue.police
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            color: vue.encre
                            width: Math.min(implicitWidth, 95)
                            elide: Text.ElideRight
                        }
                        Text {
                            x: txtMarque.x + txtMarque.width + 6
                            y: 4
                            width: Math.max(0, txtEtat.x - x - 6)
                            text: ligne.s.projet
                            textFormat: Text.PlainText
                            font.family: vue.police
                            font.pixelSize: 10
                            color: ligne.couleurProjet
                            elide: Text.ElideRight
                        }
                        Text {
                            id: txtEtat
                            anchors.right: parent.right
                            anchors.rightMargin: 7
                            y: 4
                            text: ligne.libelleStatut
                            textFormat: Text.PlainText
                            font.family: vue.police
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: ligne.couleurStatut
                        }
                        Text {
                            x: 24
                            y: 18
                            width: Math.max(0, txtTemps.x - x - 6)
                            text: ligne.s.etape || ligne.libelleStatut
                            textFormat: Text.PlainText
                            font.family: vue.police
                            font.pixelSize: 10
                            color: vue.encre
                            elide: Text.ElideRight
                        }
                        Text {
                            id: txtTemps
                            anchors.right: parent.right
                            anchors.rightMargin: 7
                            y: 19
                            text: Agents.ageCourt(ligne.s.etapeTemps)
                            textFormat: Text.PlainText
                            font.family: vue.police
                            font.pixelSize: 9
                            color: ligne.couleurProjet
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: detailCarte
        objectName: "nc-agents-detail"
        readonly property var s: vue.sessionCourante
        readonly property bool attente: !!s && s.statut === "waiting"
        readonly property color couleurLabel: ThemeAgents.lisible(attente ? vue.ambre : vue.accent, vue.fondDoux, vue.encre)
        readonly property color couleurMeta: ThemeAgents.lisible(vue.secondaire, vue.fondDoux, vue.encre)
        readonly property bool aDemande: !!s && s.demande !== null
        readonly property string messageQuestion: s ? (s.questionTexte || "") : ""
        readonly property string texteDetail: {
            if (!s) return ""
            if (attente) {
                if (messageQuestion !== "") return messageQuestion
                if (s.questionTitre !== "") return s.questionTitre
                return s.terminal > 0
                    ? Reglages.t("Répondre dans le terminal", "Answer in the terminal")
                    : Reglages.t("En attente d’une décision dans l’application", "Waiting for a decision in the app")
            }
            return s.etape || Reglages.t("Session en cours", "Session working")
        }

        visible: s !== null || (!vue.dansPanneau && msg.text !== "")
        onSChanged: vue.synchroniserBrouillonCarte(false)
        x: 12
        y: listeDefil.y + listeDefil.height + 6
        width: Math.max(0, vue.width - 24)
        implicitHeight: detailCol.implicitHeight + 16
        height: implicitHeight
        radius: Math.min(4, vue.rayonPanneau)
        color: vue.fondDoux
        border.width: attente ? 1 : 0
        border.color: vue.ambre
        Behavior on height { enabled: vue.animer; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on border.color { enabled: vue.animer; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

        Column {
            id: detailCol
            x: 8
            y: 8
            width: Math.max(0, detailCarte.width - 16)
            spacing: 5

            Row {
                width: parent.width
                spacing: 6
                Text {
                    text: (detailCarte.attente
                        ? Reglages.t("QUESTION EN ATTENTE", "WAITING QUESTION")
                        : Reglages.t("DERNIÈRE ACTIVITÉ", "LATEST ACTIVITY"))
                        + (detailCarte.s && detailCarte.s.etapeTemps > 0
                           ? "  /  " + Qt.formatTime(new Date(detailCarte.s.etapeTemps * 1000), "HH:mm:ss")
                           : "")
                    textFormat: Text.PlainText
                    font.family: vue.police
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    color: detailCarte.couleurLabel
                    width: Math.min(implicitWidth, parent.width)
                    elide: Text.ElideRight
                }
            }

            Loader {
                id: chargeurDemande
                width: parent.width
                active: detailCarte.aDemande
                height: active && item ? item.implicitHeight : 0
                sourceComponent: DemandeClaude {
                    demandeForcee: detailCarte.s ? detailCarte.s.demande : null
                    width: chargeurDemande.width
                }
            }

            Column {
                objectName: detailCarte.s ? "nc-question-" + detailCarte.s.id : ""
                visible: !detailCarte.aDemande
                width: parent.width
                spacing: 4

                Text {
                    visible: detailCarte.attente && detailCarte.s && detailCarte.s.questionTitre !== ""
                             && detailCarte.s.questionTitre !== detailCarte.texteDetail
                    width: parent.width
                    text: detailCarte.s ? detailCarte.s.questionTitre : ""
                    textFormat: Text.PlainText
                    font.family: vue.police
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: detailCarte.couleurLabel
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Flickable {
                    width: parent.width
                    height: Math.min(vue.dansPanneau ? 88 : 160, txtDetail.implicitHeight)
                    contentWidth: width
                    contentHeight: txtDetail.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Text {
                        id: txtDetail
                        objectName: detailCarte.attente && detailCarte.messageQuestion !== "" ? "nc-question-texte" : ""
                        width: parent.width
                        text: detailCarte.texteDetail
                        textFormat: Text.PlainText
                        font.family: vue.police
                        font.pixelSize: 11
                        color: vue.encre
                        wrapMode: Text.Wrap
                    }
                }
            }

            // Étapes récentes conservées sur la page complète (~dansPanneau === false)
            Column {
                visible: !vue.dansPanneau && detailCarte.s !== null && (detailCarte.s.etapes || []).length > 1
                width: parent.width
                spacing: 3
                Repeater {
                    model: !vue.dansPanneau && detailCarte.s ? (detailCarte.s.etapes || []).slice(-4) : []
                    Row {
                        required property var modelData
                        width: parent.width
                        spacing: 6
                        Ico {
                            anchors.verticalCenter: parent.verticalCenter
                            nom: parent.modelData.icone || "build"
                            taille: 13
                            color: detailCarte.couleurMeta
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, parent.width - 70)
                            text: parent.modelData.texte || ""
                            textFormat: Text.PlainText
                            font.family: vue.police
                            font.pixelSize: 11
                            color: vue.encre
                            elide: Text.ElideRight
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: (parent.modelData.diff || "") !== ""
                            text: parent.modelData.diff || ""
                            textFormat: Text.PlainText
                            font.family: vue.police
                            font.pixelSize: 11
                            color: vue.etendue ? PetalePanneaux.vert : Couleurs.vert
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: Math.max(22, piedMeta.implicitHeight)

                Text {
                    id: piedMeta
                    anchors.left: parent.left
                    anchors.right: boutonTerminal.visible ? boutonTerminal.left : parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        if (!detailCarte.s) return ""
                        var txt = detailCarte.s.marque + "  /  " + detailCarte.s.projet
                        var diffTotal = (detailCarte.s.ajouts || 0) + (detailCarte.s.retraits || 0)
                        if (diffTotal > 0) txt += "  ·  +" + detailCarte.s.ajouts + " −" + detailCarte.s.retraits
                        return txt
                    }
                    textFormat: Text.PlainText
                    font.family: vue.police
                    font.pixelSize: 10
                    color: detailCarte.couleurMeta
                    elide: Text.ElideRight
                }

                ControleAction {
                    id: boutonTerminal
                    objectName: "nc-agents-terminal"
                    visible: detailCarte.s !== null && (detailCarte.s.terminal || 0) > 0
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: contenuTerm.implicitWidth + 14
                    height: 22
                    padding: 0
                    text: Reglages.t("Aller au terminal", "Go to the terminal")
                    onActiveFocusChanged: if (activeFocus) vue.focusListe = false
                    onClicked: {
                        if (!detailCarte.s) return
                        Agents.allerTerminal(detailCarte.s.terminal, detailCarte.s.shell)
                        vue.ouvrirTerminalDemande()
                    }
                    background: Rectangle {
                        radius: Math.min(4, vue.rayonPanneau)
                        color: boutonTerminal.contientPointeur ? Qt.lighter(vue.papier, 1.12) : vue.papier
                        border.width: 1
                        border.color: detailCarte.attente ? vue.ambre : vue.filet
                        Behavior on color { enabled: vue.animer; ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on border.color { enabled: vue.animer; ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    }
                    contentItem: Item {
                        Row {
                            id: contenuTerm
                            anchors.centerIn: parent
                            spacing: 4
                            Ico {
                                anchors.verticalCenter: parent.verticalCenter
                                nom: detailCarte.s && /kitty|term|foot|alacritty|ghostty|konsole|wezterm|tilix|ptyxis/i.test(detailCarte.s.classe || "kitty") ? "terminal" : "code"
                                taille: 12
                                color: vue.encre
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Reglages.t("Terminal", "Terminal")
                                textFormat: Text.PlainText
                                font.family: vue.police
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: vue.encre
                            }
                        }
                    }
                }
            }

            // Envoi direct uniquement dans la page complète de l'île (jamais dans la pastille/panneau d'activité)
            Text {
                objectName: "nc-agents-brouillon-orphelin"
                visible: !vue.dansPanneau && (vue.brouillonOrphelin || vue.avisSaisie !== "")
                width: parent.width
                text: vue.brouillonOrphelin ? Reglages.t("Session terminée — brouillon conservé", "Session ended — draft kept") : vue.avisSaisie
                wrapMode: Text.Wrap
                maximumLineCount: 2
                textFormat: Text.PlainText
                font.family: vue.police
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: detailCarte.couleurLabel
                elide: Text.ElideRight
            }
            Rectangle {
                visible: !vue.dansPanneau && ((detailCarte.s !== null && detailCarte.s.ecrire === true) || msg.text !== "")
                width: parent.width
                height: 34
                radius: Math.min(17, vue.rayonPanneau)
                color: vue.papier
                border.width: msg.activeFocus ? 1.5 : 1
                border.color: msg.activeFocus ? vue.accent : vue.filet

                TextInput {
                    id: msg
                    objectName: "nc-agents-msg"
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.right: envoi.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: vue.encre
                    selectionColor: vue.accent
                    font.family: vue.police
                    font.pixelSize: 12
                    clip: true
                    onTextChanged: {
                        if (vue._syncBrouillon) return
                        vue.refus = { id: vue.refus.id, raison: "" }
                        if (vue.sessionSaisieId === "" && detailCarte.s)
                            vue.sessionSaisieId = String(detailCarte.s.id)
                        if (vue.sessionSaisieId !== "") {
                            var copie = Object.assign({}, vue.brouillons)
                            if (text !== "") copie[vue.sessionSaisieId] = text
                            else delete copie[vue.sessionSaisieId]
                            vue.brouillons = copie
                            if (text === "") vue.sessionSaisieId = detailCarte.s ? String(detailCarte.s.id) : ""
                        }
                    }
                    onAccepted: vue.envoyerBrouillon()
                    Keys.onEscapePressed: {
                        text = ""
                        vue.sessionSaisieId = detailCarte.s ? String(detailCarte.s.id) : ""
                        focus = false
                    }
                    Text {
                        visible: msg.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: Reglages.t("Répondre…", "Reply…")
                        textFormat: Text.PlainText
                        font.family: vue.police
                        font.pixelSize: 12
                        color: detailCarte.couleurMeta
                    }
                }
                ControleAction {
                    id: envoi
                    objectName: "nc-agents-envoi"
                    anchors.right: parent.right
                    anchors.rightMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    padding: 0
                    enabled: vue.cibleSaisieValide && msg.text.trim() !== ""
                    text: Reglages.t("Envoyer", "Send")
                    onActiveFocusChanged: if (activeFocus) vue.focusListe = false
                    onClicked: vue.envoyerBrouillon()
                    background: Rectangle {
                        radius: 13
                        color: (msg.text !== "" && vue.cibleSaisieValide) ? vue.accent : vue.filet
                    }
                    contentItem: Item {
                        Ico {
                            anchors.centerIn: parent
                            nom: "arrow_upward"
                            taille: 14
                            color: (msg.text !== "" && vue.cibleSaisieValide) ? vue.papier : vue.encre
                        }
                    }
                }
            }
        }
    }
}
