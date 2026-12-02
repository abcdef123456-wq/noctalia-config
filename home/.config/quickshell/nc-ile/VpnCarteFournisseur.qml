// La carte d'état d'un fournisseur qui n'est pas prêt, à la place de sa liste (VpnListe.qml) : « bientôt » (NordVPN, tant que nc-vpn ne
// répond pas), « vérification en cours… » (Proton, tant que la première réponse ou la vérification du compte n'est pas là : icône d'attente, aucun bouton ; champ attente), « client absent », « installé, pas de compte » (Proton : bouton « Se connecter au compte »), « se pilote dans son
// application » (Proton sans sa CLI : bouton « Ouvrir Proton VPN », qui lance l'application officielle, rien de caché) et
// « application ouverte » (Proton : la CLI ne tourne pas avec l'application, le message de nc-vpn dit de la fermer), « abonnement inactif » et
// « abonnement à vérifier » (Nord : compte connecté, mais abonnement VPN inactif ou non confirmé ; état sans_compte du contrat, sans pays ni
// bouton de connexion au compte). Un message clair, jamais de faux bouton.
// Le modèle est un élément de VpnEtat.fournisseurs : {id, fournisseur, etat: absent | sans_compte | pilote_appli | pret, bientot, attente, pays}.
import QtQuick

Rectangle {
    id: k
    signal installerClient(string id)             // « Installer » (client absent) : la fenêtre se ferme, un terminal s'ouvre (Vpn.qml)
    signal ouvrirLien(string lien)                // « Ouvrir la page officielle » (parcours guidé)
    signal connecterCompte(string id)             // « Se connecter au compte » / « Ouvrir » : la fenêtre se ferme et lance le login (Vpn.qml)
    property var modele: ({ fournisseur: "", etat: "absent", bientot: false, peutLogin: false, message: "" })
    readonly property string etatTexte: modele.attente ? "attente" : modele.bientot ? "bientot" : modele.etat
    // Compte connecté, abonnement VPN inactif (ou non confirmé) : l'état reste sans_compte (contrat v1), le texte le dit autrement
    readonly property bool abonnement: modele.etat === "sans_compte" && (modele.probleme === "abonnement_inactif" || modele.probleme === "abonnement_inconnu")
    readonly property string titre: {
        if (modele.attente) return modele.fournisseur + " · " + Reglages.t("vérification en cours…", "checking…")
        if (modele.bientot) return modele.fournisseur + " · " + Reglages.t("bientôt", "coming soon")
        if (modele.etat === "pilote_appli")
            return modele.fournisseur + " · " + (modele.probleme === "appli_ouverte" ? Reglages.t("application ouverte", "app is open")
                   : (modele.connecte === true ? Reglages.t("connecté", "connected") : Reglages.t("se pilote dans son application", "driven from its app")))
        if (k.abonnement)
            return modele.fournisseur + " · " + (modele.probleme === "abonnement_inactif" ? Reglages.t("abonnement inactif", "subscription inactive")
                                                                                        : Reglages.t("abonnement à vérifier", "subscription to check"))
        if (modele.etat === "sans_compte") return modele.fournisseur + " · " + Reglages.t("installé, sans compte", "installed, no account")
        return modele.fournisseur + " · " + Reglages.t("client absent", "client not installed")
    }
    readonly property string message: {
        if (modele.attente) return ""
        if (!modele.bientot && modele.probleme === "abonnement_inactif" && modele.etat === "sans_compte")
            return Reglages.t("Ton compte " + modele.fournisseur + " est bien connecté, mais son abonnement VPN est inactif ou expiré : aucun pays ne peut être choisi. Renouvelle-le sur le site du service, puis rouvre cette fenêtre.",
                              "Your " + modele.fournisseur + " account is signed in, but its VPN subscription is inactive or expired: no country can be chosen. Renew it on the service's website, then reopen this window.")
        if (!modele.bientot && modele.probleme === "abonnement_inconnu" && modele.etat === "sans_compte")
            return Reglages.t("Ton compte " + modele.fournisseur + " est connecté, mais l'état de son abonnement VPN n'a pas pu être confirmé : aucun pays n'est proposé tant qu'il ne l'est pas. Vérifie-le dans ton compte, puis rouvre cette fenêtre.",
                              "Your " + modele.fournisseur + " account is signed in, but its VPN subscription status could not be confirmed: no country is offered until it is. Check it in your account, then reopen this window.")
        if (modele.etat === "pilote_appli" && modele.probleme === "appli_ouverte" && typeof modele.message === "string" && modele.message !== "")
            return modele.message                  // l'application est ouverte : la CLI ne peut pas piloter, nc-vpn dit de la fermer
        if (modele.etat === "pilote_appli" && modele.connecte === true)
            return Reglages.t("La connexion est active (voir en haut). Pour changer de pays ou te déconnecter, ouvre l'application " + modele.fournisseur + ".",
                              "The connection is active (see above). To switch country or disconnect, open the " + modele.fournisseur + " app.")
        if (!modele.bientot && typeof modele.message === "string" && modele.message !== "") return modele.message      // le message de nc-vpn, en texte brut
        if (modele.bientot)
            return Reglages.t("La gestion de " + modele.fournisseur + " depuis cette fenêtre arrive bientôt. En attendant, importe un profil WireGuard ou OpenVPN fourni par le service (« Importer un profil ») : il apparaît dans « Profils perso ».",
                              "Managing " + modele.fournisseur + " from this window is coming soon. Meanwhile, bring in a WireGuard or OpenVPN profile from the service (\"Import a profile\"): it shows up in \"My profiles\".")
        if (modele.etat === "sans_compte")
            return Reglages.t("L'application " + modele.fournisseur + " est installée mais pas connectée à un compte. Ouvre-la et connecte ton compte ; l'île ne lit jamais ton numéro de compte.",
                              "The " + modele.fournisseur + " app is installed but not logged in. Open it and log in; the island never reads your account number.")
        return Reglages.t("L'application " + modele.fournisseur + " n'est pas installée. Installe-la avec le gestionnaire de paquets de ta distribution, puis rouvre cette fenêtre.",
                          "The " + modele.fournisseur + " app is not installed. Install it with your distribution's package manager, then reopen this window.")
    }
    height: contenu.implicitHeight + 36; radius: PetalePanneaux.angulaire ? 2 : PetalePanneaux.actif ? 16 : Couleurs.rayon(18, width, height)
    color: PetalePanneaux.actif ? PetalePanneaux.fondDoux : Qt.alpha(Qt.tint(Couleurs.fond, Qt.alpha(Couleurs.texte, 0.08)), 0.85)
    border.width: 1; border.color: PetalePanneaux.actif ? PetalePanneaux.filet : Qt.alpha(Couleurs.texte, 0.09)

    Row {
        id: contenu
        x: 20; y: 18; width: parent.width - 40; spacing: 14
        Ico {
            anchors.top: parent.top
            nom: k.etatTexte === "attente" ? "progress_activity" : k.etatTexte === "bientot" ? "schedule" : k.abonnement ? "credit_card_off" : (k.etatTexte === "sans_compte" ? "person_off" : (k.etatTexte === "pilote_appli" ? "open_in_new" : "download"))
            taille: 26; plein: !PetalePanneaux.actif
            color: !PetalePanneaux.actif ? Couleurs.texteSec
                 : k.etatTexte === "attente" ? PetalePanneaux.accent
                 : k.etatTexte === "bientot" ? PetalePanneaux.boisRose
                 : k.etatTexte === "pilote_appli" ? (k.modele.connecte === true ? PetalePanneaux.vert : PetalePanneaux.boisRose)
                 : PetalePanneaux.ambre
        }
        Column {
            width: parent.width - 40; spacing: 4
            Texte { objectName: "nc-vpn-fournisseur-titre"; width: parent.width; text: k.titre; font.pixelSize: 15; font.weight: Font.DemiBold
                    color: PetalePanneaux.actif ? PetalePanneaux.encre : Couleurs.texte
                    font.family: PetalePanneaux.actif ? PetalePanneaux.titre : Couleurs.police }
            Rectangle {
                objectName: "nc-vpn-fournisseur-login"
                visible: k.modele.peutLogin === true && k.modele.etat === "sans_compte" && !k.modele.bientot && !k.modele.attente && !k.abonnement
                width: libelleLogin.implicitWidth + 32; height: 32; radius: PetalePanneaux.angulaire ? 2 : PetalePanneaux.actif ? height / 2 : Couleurs.rayon(16, width, height)
                color: PetalePanneaux.actif ? (zoneLogin.containsMouse ? PetalePanneaux.papier : PetalePanneaux.rose)
                     : zoneLogin.containsMouse ? Qt.alpha(Couleurs.accent, 0.4) : Qt.alpha(Couleurs.accent, 0.25)
                border.width: PetalePanneaux.actif ? 1 : 0
                border.color: PetalePanneaux.filet
                opacity: VpnEtat.cible === "" || PetalePanneaux.actif ? 1 : 0.6
                Texte { id: libelleLogin; anchors.centerIn: parent; text: Reglages.t("Se connecter au compte", "Log in to the account"); font.pixelSize: 12; font.weight: Font.DemiBold
                        color: PetalePanneaux.actif ? (VpnEtat.cible === "" ? PetalePanneaux.accent : PetalePanneaux.secondaire) : Couleurs.texte
                        font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police }
                MouseArea { id: zoneLogin; anchors.fill: parent; hoverEnabled: true; enabled: VpnEtat.cible === ""; onClicked: k.connecterCompte(k.modele.id) }
            }
            Texte { objectName: "nc-vpn-fournisseur-message"; width: parent.width; text: k.message; wrapMode: Text.Wrap; elide: Text.ElideNone
                    secondaire: true; font.pixelSize: 12
                    color: PetalePanneaux.actif ? PetalePanneaux.secondaire : Couleurs.texteSec
                    font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police }
            VpnInstaller {
                objectName: "nc-vpn-fournisseur-installer"
                visible: k.modele.etat === "absent" && !k.modele.bientot && !k.modele.attente && k.modele.installation !== undefined && k.modele.installation !== null
                width: parent.width
                ident: k.modele.id || ""
                installation: k.modele.installation || null
                onInstaller: id => k.installerClient(id)
                onOuvrirLien: lien => k.ouvrirLien(lien)
            }
            Rectangle {
                objectName: "nc-vpn-fournisseur-ouvrir"
                visible: k.modele.peutLogin === true && k.modele.etat === "pilote_appli" && !k.modele.bientot && !k.modele.attente
                width: libelleOuvrir.implicitWidth + 32; height: 32; radius: PetalePanneaux.angulaire ? 2 : PetalePanneaux.actif ? height / 2 : Couleurs.rayon(16, width, height)
                color: PetalePanneaux.actif ? (zoneOuvrir.containsMouse ? PetalePanneaux.papier : PetalePanneaux.rose)
                     : zoneOuvrir.containsMouse ? Qt.alpha(Couleurs.accent, 0.4) : Qt.alpha(Couleurs.accent, 0.25)
                border.width: PetalePanneaux.actif ? 1 : 0
                border.color: PetalePanneaux.filet
                opacity: VpnEtat.cible === "" || PetalePanneaux.actif ? 1 : 0.6
                Accessible.role: Accessible.Button
                Accessible.name: libelleOuvrir.text
                Texte { id: libelleOuvrir; anchors.centerIn: parent; text: Reglages.t("Ouvrir " + k.modele.fournisseur, "Open " + k.modele.fournisseur)
                        color: PetalePanneaux.actif ? (VpnEtat.cible === "" ? PetalePanneaux.accent : PetalePanneaux.secondaire) : Couleurs.texte
                        font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police
                        font.pixelSize: 12; font.weight: Font.DemiBold }
                MouseArea { id: zoneOuvrir; anchors.fill: parent; hoverEnabled: true; enabled: VpnEtat.cible === ""; onClicked: k.connecterCompte(k.modele.id) }
            }
        }
    }
}
