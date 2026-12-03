-- Apparence : sombre, épurée, rayons alignés sur Noctalia.
-- Couleurs des bordures et du halo : nc/couleurs.lua (généré). Flou, ombres et animations selon le profil : nc/energie.lua.

-- Famille des fenêtres réglable par un thème (nc-reglages) : « auto », absent ou inconnu = les valeurs d'origine.
local disposition = ({ dwindle = "dwindle", master = "master", scrolling = "scrolling" })[nc.reglage("FENETRES_DISPOSITION", "dwindle")] or "dwindle"
-- Orientation de la grande fenêtre : seulement en master (sinon rien n'est posé)
-- Maître au centre avec de l'air (FENETRES_MAITRE_CENTRE_AIR = oui) : orientation « centre » si aucune n'est choisie
local maitre_air = (disposition == "master") and nc.reglage("FENETRES_MAITRE_CENTRE_AIR", "auto") == "oui"
local maitre_orientation = (disposition == "master")
    and ({ gauche = "left", droite = "right", haut = "top", bas = "bottom", centre = "center" })[nc.reglage("FENETRES_MAITRE_ORIENTATION", "auto")]
    or (maitre_air and "center" or nil)
-- Rangement (nc-reglages) : un nombre dans l'intervalle, sinon nil (« auto », absent ou faux : rien n'est posé)
local function borne(cle, mini, maxi)
    local n = tonumber(nc.reglage(cle, "auto"))
    return (n and n >= mini and n <= maxi) and n or nil
end
local maitre_part = (disposition == "master") and borne("FENETRES_MAITRE_PART", 0.3, 0.8) or nil
local colonne = (disposition == "scrolling") and borne("FENETRES_COLONNE_LARGEUR", 0.3, 1.0) or nil
local coupe = (disposition == "dwindle") and borne("FENETRES_COUPE", 0.3, 1.7) or nil
local seule = ({ ["16:10"] = { 16, 10 }, ["4:3"] = { 4, 3 }, ["1:1"] = { 1, 1 } })[nc.reglage("FENETRES_SEULE_CENTREE", "non")]
local fond = ({ auto = "rgb(0b0d12)", noir = "rgb(000000)" })[nc.reglage("FENETRES_FOND", "auto")] or "rgb(0b0d12)"
local ombre_decalage = ({ auto = { 0, 4 }, aucun = { 0, 0 }, bas = { 0, 8 }, dure = { 8, 8 } })[nc.reglage("FENETRES_OMBRE_DECALAGE", "auto")] or { 0, 4 }

hl.config({
    general = {
        -- Espaces et bordure : réglables avec nc-reglages
        gaps_in                 = nc.reglage("FENETRES_ESPACE", 4),
        gaps_out                = nc.reglage("FENETRES_MARGE", 10),
        border_size             = nc.reglage("FENETRES_BORDURE", 2),
        resize_on_border        = nc.reglage("FENETRES_BORDURE_REDIM", true),
        extend_border_grab_area = 20,
        allow_tearing           = false,
        -- Disposition des fenêtres (nc-reglages) : dwindle (spirale), master (une grande + une pile) ou scrolling
        layout                  = disposition,

        -- Aimantation des fenêtres flottantes aux bords de l'écran et aux autres fenêtres
        snap = {
            enabled      = nc.reglage("FENETRES_AIMANT", true),
            window_gap   = 14,
            monitor_gap  = 14,
            respect_gaps = true,
        },
    },

    decoration = {
        rounding       = math.min(20, nc.reglage("FENETRES_ARRONDI", 14)),   -- Hyprland : 20 au plus (une valeur plus haute = erreur)
        rounding_power = ({ rond = 2, doux = 2.5, carres = 4 })[nc.reglage("FENETRES_COINS_FORME", "doux")] or 2.5,   -- nc-reglages

        active_opacity   = math.max(0.7, math.min(1, nc.reglage("FENETRES_OPACITE_ACTIVE", 100) / 100)),   -- nc-reglages
        inactive_opacity = math.max(0.3, math.min(1, nc.reglage("FENETRES_OPACITE_INACTIVE", 100) / 100)),   -- nc-reglages
        dim_special      = 0.35,

        -- Fenêtres inactives légèrement assombries : la fenêtre active ressort
        dim_inactive = true,
        dim_strength = math.max(0, math.min(0.9, nc.reglage("FENETRES_ASSOMBRIR_FORCE", 10) / 100)),   -- nc-reglages

        shadow = {
            enabled        = true,
            range          = math.max(0, nc.reglage("FENETRES_OMBRE", 22)),   -- nc-reglages (0 : pas d'ombre)
            render_power   = 3,
            offset         = ombre_decalage,   -- nc-reglages
            color          = "rgba(00000088)",
            color_inactive = "rgba(00000044)",
        },

        -- Valeurs modérées : un processeur graphique intégré doit tenir un grand écran à haute fréquence
        blur = {
            enabled           = true,
            -- Force du flou (nc-reglages, FENETRES_FLOU_FORCE) : léger, normal ou fort
            size              = ({ leger = 2, normal = 3, fort = 6 })[nc.reglage("FENETRES_FLOU_FORCE", "normal")] or 3,
            passes            = ({ leger = 1, normal = 2, fort = 3 })[nc.reglage("FENETRES_FLOU_FORCE", "normal")] or 2,
            noise             = 0.015,
            contrast          = 0.9,
            brightness        = 1.0,
            vibrancy          = 0.17,
            popups            = true,
            new_optimizations = true,
            xray              = false,
        },
    },

    animations = {
        enabled = true,
    },

    -- Fenêtres groupées en onglets (Super + G) : onglets arrondis au-dessus du groupe
    group = {
        groupbar = {
            enabled            = true,
            font_family        = "Adwaita Sans",
            font_size          = 11,
            height             = 20,
            indicator_height   = 0,
            rounding           = 8,
            gradients          = true,
            gradient_rounding  = 8,
            gaps_in            = 4,
            gaps_out           = 4,
            keep_upper_gap     = true,
        },
    },

    dwindle = {
        preserve_split = true,
        smart_split    = false,
    },

    master = {
        new_status  = "master",
        orientation = maitre_orientation,   -- nil (rien de posé) hors master ou en auto
    },

    misc = {
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        background_color         = fond,   -- nc-reglages
        animate_manual_resizes   = false,
        focus_on_activate        = nc.reglage("FENETRES_FOCUS_DEMANDE", true),
        middle_click_paste       = nc.reglage("COLLER_CLIC_MILIEU", true),   -- nc-reglages
        key_press_enables_dpms   = true,
        mouse_move_enables_dpms  = true,
        -- Fréquence variable (FreeSync / G-Sync) seulement pour un jeu ou une vidéo en plein écran : plus fluide,
        -- sans scintillement sur le bureau
        vrr                      = ({ auto = 3, ["plein-ecran"] = 2, oui = 1, non = 0 })[nc.reglage("ECRAN_VRR", "auto")] or 3,   -- nc-reglages
        -- Si Noctalia redémarre pendant que l'écran est verrouillé, elle reprend le verrouillage
        -- (au lieu de l'écran rouge « lockscreen app died »)
        allow_session_lock_restore = true,
    },

    -- Jeu ou vidéo en plein écran affiché directement, sans passer par le compositeur : moins de latence
    render = {
        direct_scanout = 2,
    },

    -- Super + chiffre du bureau où l'on est déjà : retour au bureau précédent
    binds = {
        workspace_back_and_forth = nc.reglage("BUREAU_ALLER_RETOUR", true),   -- nc-reglages
        -- Plein écran d'une fenêtre épinglée (Super + Ctrl + P puis Super + F) : sans cela Hyprland le refuse ; avec,
        -- il la désépingle le temps du plein écran et la ré-épingle en sortant (FullscreenController, 0.56)
        allow_pin_fullscreen = true,
    },

    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },

    cursor = {
        inactive_timeout  = math.min(20, nc.reglage("CURSEUR_CACHER", 8)),   -- nc-reglages (0 : jamais caché ; 20 s au plus)
        no_warps          = not nc.reglage("CURSEUR_SUIT_FOCUS", true),   -- nc-reglages
        hide_on_key_press = true,
    },

    xwayland = {
        force_zero_scaling = true,
    },
})

-- Courbes et animations
-- Vitesse (nc-reglages, FENETRES_ANIMATIONS_VITESSE) : durées multipliées ; style d'ouverture (FENETRES_OUVERTURE)
local duree = ({ lente = 1.5, normale = 1, rapide = 0.65 })[nc.reglage("FENETRES_ANIMATIONS_VITESSE", "normale")] or 1
local bureaux = ({ slidefadevert = "slidefadevert 15%", slidefade = "slidefade 15%", slidevert = "slidevert", slide = "slide",
                   fade = "fade" })[nc.reglage("ANIM_BUREAUX", "slidefadevert")] or "slidefadevert 15%"
-- Passage de bureau du thème (nc-reglages, BUREAUX_TRANSITION) : styles de workspacesIn (entree) et workspacesOut
-- (sortie, sinon entree), durées (facteurs de 3,5) et courbe. « auto », absent ou inconnu : ANIM_BUREAUX, comme avant.
-- Styles de bureau d'Hyprland : slide, slidevert, fade, slidefade N%, slidefadevert N% ; « top|bottom|left|right » après
-- le nom fixe le côté d'arrivée (sinon il suit le numéro du bureau) ; un pourcentage négatif inverse le sens.
local transitions = {
    espaces      = { entree = "slide", courbe = { { 0.32, 0.72 }, { 0, 1 } }, duree = 1.15 },          -- apple : Spaces, posé
    coupure      = { entree = "slide", courbe = { { 0.6, 0 }, { 1, 1 } }, duree = 0.6 },               -- brutaliste : file, s'arrête net
    voile        = { entree = "slidefade 20%", courbe = { { 0.25, 0.8 }, { 0.3, 1 } } },                -- catppuccin : un voile glisse
    fondu        = { entree = "fade", duree = 0.7 },                                                    -- clair-neutre : fondu court
    rail         = { entree = "slide", courbe = { { 0.15, 0.95 }, { 0.2, 1.04 } }, duree = 0.8 },      -- cyberjaune : s'enclenche
    crepuscule   = { entree = "slidefadevert -25%", duree = 1.2 },                                      -- dracula : descend de la nuit
    feuillage    = { entree = "slidefade 35%", courbe = { { 0.2, 0.6 }, { 0.3, 1 } }, duree = 1.2 },   -- everforest
    volet        = { entree = "slide top", courbe = { { 0.4, 0.1 }, { 0.6, 0.9 } }, duree = 0.9 },     -- gruvbox : tombe d'en haut
    courant      = { entree = "slide", courbe = { { 0.25, 0.1 }, { 0.25, 1 } }, duree = 1.4 },         -- kanagawa : dans le courant
    horizon      = { entree = "slidefade bottom 12%", courbe = { { 0.2, 0.6 }, { 0.3, 1 } }, duree = 1.25 }, -- nord : monte de l'horizon
    houle        = { entree = "slidefadevert 30%", courbe = { { 0.35, 0 }, { 0.25, 1 } }, duree = 1.4 }, -- ocean : lente houle
    extinction   = { entree = "fade", duree = 1, duree_sortie = 0.45 },                                 -- oled : l'ancien s'éteint d'abord
    ruissellement = { entree = "slidefade top 30%", duree = 1.1 },                                      -- pluie-verte : coule vers le bas
    saccade      = { entree = "slide", courbe = { { 0, 0 }, { 1, 1 } }, duree = 0.55 },                -- retro : à vitesse constante
    rosee        = { entree = "slidefade top 6%", courbe = { { 0.3, 1.25 }, { 0.5, 1 } }, duree = 1.2 }, -- rose-aube : une goutte se pose
    planche      = { entree = "slidevert", courbe = { { 0.4, 0.1 }, { 0.6, 0.9 } }, duree = 0.9 },     -- solarized-clair
    vitesse      = { entree = "slidefade 60%", courbe = { { 0.2, 0.9 }, { 0.2, 1.08 } }, duree = 0.75 }, -- synthwave : élan, léger dépassement
    neon         = { entree = "slide bottom", duree = 0.85 },                                           -- tokyo : sort d'en bas
    vhs          = { entree = "slidefadevert 60%", courbe = { { 0, 0 }, { 1, 1 } } },                   -- vaporwave : la bande défile
    -- Transitions du plugin nc-gestes (mêmes noms) : ici seulement leur repli, quand le plugin n'est pas chargé
    page         = { entree = "slide", sortie = "slidefade 8%", courbe = { { 0.25, 0.1 }, { 0.25, 1 } }, duree = 1.1, plugin = true }, -- papier : feuille posée sur la pile
    pluie        = { entree = "slide top", sortie = "slidefade bottom 40%", duree = 0.9, plugin = true }, -- matrice : tombe en pluie
    paravent     = { entree = "slidefade right 25%", courbe = { { 0.2, 0.6 }, { 0.3, 1 } }, duree = 1.1, plugin = true }, -- sakura
}
local transition = transitions[nc.reglage("BUREAUX_TRANSITION", "auto")]
local ouverture = ({ popin = "popin 90%", slide = "slide", gnomed = "gnomed" })[nc.reglage("FENETRES_OUVERTURE", "popin")] or "popin 90%"
-- Geste d'ouverture du thème (nc-reglages, FENETRES_GESTE) : style de windowsIn et windowsOut, et sa courbe s'il en a
-- une. « auto », absent ou inconnu : FENETRES_OUVERTURE, comme avant. Styles de fenêtre d'Hyprland : « popin N% »,
-- « slide » (bord le plus proche), « slide top|bottom|left|right », « gnomed ». Les gestes natifs ont chacun un style
-- à eux : deux thèmes n'ouvrent pas leurs fenêtres de la même façon.
local gestes = {
    fondu      = { style = "popin 100%" },                                         -- fondu court, sans déplacement
    apparition = { style = "gnomed" },                                             -- clair-neutre : s'ouvre à sa place, depuis sa ligne médiane
    centre     = { style = "popin 82%" },                                          -- apple : grandit autour de son centre
    courant    = { style = "slide right" },                                        -- kanagawa : dans le courant des colonnes
    debouche   = { style = "slide" },                                              -- tokyo : débouche d'un bord, taille fixe
    bloc       = { style = "slide left" },                                         -- brutaliste : glisse de côté, s'arrête net
    volet      = { style = "slide top" },                                          -- gruvbox : coulisse le long de la pile
    -- Gestes du plugin nc-gestes (mêmes noms) : ici seulement leur repli, quand le plugin n'est pas chargé. Ceux de rail
    -- et feuille ont un style qu'aucun geste natif n'a : sans plugin non plus, deux thèmes ne se ressemblent pas.
    rail       = { style = "popin 55%", courbe = { { 0.15, 0.95 }, { 0.2, 1.04 } }, plugin = true },   -- cyberjaune : s'enclenche
    feuille    = { style = "slide bottom", courbe = { { 0.25, 0.1 }, { 0.25, 1 } }, plugin = true }, -- papier : glisse sur la table
    goutte     = { style = "popin 85%", plugin = true },
    paravent   = { style = "popin 92%", plugin = true },
    coupe      = { style = "popin 95%", plugin = true },
    horizon    = { style = "slide bottom", plugin = true },
    maree      = { style = "slide bottom", plugin = true },
    eventail   = { style = "popin 88%", plugin = true },
    rideau     = { style = "popin 92%", plugin = true },
    cathodique = { style = "gnomed", plugin = true },
    fuite      = { style = "popin 78%", plugin = true },
    vantaux    = { style = "popin 92%", plugin = true },
    balayage   = { style = "slide left", plugin = true },
    averse     = { style = "slide top", plugin = true },
    paliers    = { style = "gnomed", plugin = true },
    contour    = { style = "popin 98%", plugin = true },
}
local geste = gestes[nc.reglage("FENETRES_GESTE", "auto")]
if geste then ouverture = geste.style end
-- Caractère (nc-reglages, FENETRES_CARACTERE) : mêmes noms de courbes, autres points ; « auto » = les courbes d'origine.
-- Les points en y hors de [0, 1] font dépasser l'animation (bezier d'Hyprland). Inconnu : auto. Le facteur s'applique à duree.
local caracteres = {
    auto   = { f = 1,    e = { { 0.05, 0.7 }, { 0.1, 1 } },    a = { { 0.3, 0 },  { 0.8, 0.15 } }, s = { { 0.2, 0 },  { 0, 1 } },    l = { { 0, 0 }, { 1, 1 } } },
    doux   = { f = 1.15, e = { { 0.2, 0.6 }, { 0.3, 1 } },     a = { { 0.4, 0 },  { 0.7, 0.3 } },   s = { { 0.25, 0.1 }, { 0.2, 1 } }, l = { { 0.25, 0.1 }, { 0.75, 0.9 } } },
    vif    = { f = 0.75, e = { { 0.2, 0.9 }, { 0.2, 1.08 } },  a = { { 0.5, 0 },  { 0.9, 0.3 } },   s = { { 0.1, 0.8 }, { 0.2, 1.04 } }, l = { { 0.1, 0.1 }, { 0.9, 0.9 } } },
    sec    = { f = 0.55, e = { { 0.4, 0.1 }, { 0.6, 0.9 } },   a = { { 0.5, 0.1 }, { 0.9, 0.5 } },  s = { { 0.4, 0.2 }, { 0.6, 0.8 } },  l = { { 0.33, 0.33 }, { 0.66, 0.66 } } },
    rebond = { f = 1.1,  e = { { 0.3, 1.3 }, { 0.5, 1 } },     a = { { 0.5, -0.2 }, { 0.8, 0.2 } }, s = { { 0.2, 1.25 }, { 0.4, 1 } },  l = { { 0.2, 0.2 }, { 0.8, 0.8 } } },
    aucun  = { f = 0.1,  e = { { 0, 1 }, { 0, 1 } },           a = { { 0, 1 }, { 0, 1 } },          s = { { 0, 1 }, { 0, 1 } },         l = { { 0, 1 }, { 0, 1 } } },
}
local car = caracteres[nc.reglage("FENETRES_CARACTERE", "auto")] or caracteres.auto
duree = duree * car.f
-- Pour nc.gestes_sync (nc/energie.lua) : le geste et la transition de bureau à demander au plugin (false : natif) et
-- le facteur de durée
nc.geste_ouverture = { plugin = geste ~= nil and geste.plugin == true and nc.reglage("FENETRES_GESTE", "auto"),
                       bureau = transition ~= nil and transition.plugin == true and nc.reglage("BUREAUX_TRANSITION", "auto"), duree = duree }
hl.curve("emphasized",      { type = "bezier", points = car.e })
hl.curve("emphasizedAccel", { type = "bezier", points = car.a })
hl.curve("standard",        { type = "bezier", points = car.s })
hl.curve("linear",          { type = "bezier", points = car.l })
-- Courbe propre au repli d'un geste (rail, feuille) : posée seulement pour lui, « auto » ne déclare rien de plus
local courbe_ouverture = "emphasized"
if geste and geste.courbe then
    hl.curve("geste", { type = "bezier", points = geste.courbe })
    courbe_ouverture = "geste"
end
-- Courbe propre à la transition de bureau du thème : posée seulement pour elle
local courbe_bureaux = "emphasized"
if transition and transition.courbe then
    hl.curve("bureaux", { type = "bezier", points = transition.courbe })
    courbe_bureaux = "bureaux"
end

hl.animation({ leaf = "global",           enabled = true, speed = 5 * duree,   bezier = "standard" })
hl.animation({ leaf = "border",           enabled = true, speed = 5 * duree,   bezier = "standard" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 4 * duree,   bezier = courbe_ouverture,  style = ouverture })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2.5 * duree, bezier = "emphasizedAccel", style = ouverture })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 4 * duree,   bezier = "emphasized",      style = "slide" })
-- Disposition scrolling et geste qui glisse : la nouvelle colonne arrive du bord pendant que sa voisine lui fait de la
-- place (windowsIn et windowsMove : même durée, même courbe), un seul mouvement. Le fondu d'entrée de 0,3 s, lent au
-- départ, la laissait à moitié transparente sur ce trajet : on voyait le fond d'écran à travers, comme un vide. Fondu
-- court et rapide au départ : elle entre opaque. Ailleurs (ou un geste sans glissement, que le fondu fait) : inchangé.
local fondu_rapide = disposition == "scrolling" and ouverture:match("^slide") ~= nil
hl.animation({ leaf = "fadeIn",           enabled = true, speed = (fondu_rapide and 1 or 3) * duree,
               bezier = fondu_rapide and "emphasized" or "standard" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 2 * duree,   bezier = "emphasizedAccel" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 3 * duree,   bezier = "emphasized",      style = "fade" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 2 * duree,   bezier = "emphasizedAccel", style = "fade" })
hl.animation({ leaf = "fadeLayersIn",     enabled = true, speed = 2.5 * duree, bezier = "standard" })
hl.animation({ leaf = "fadeLayersOut",    enabled = true, speed = 2 * duree,   bezier = "standard" })
if transition then
    hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 3.5 * duree * (transition.duree or 1), bezier = courbe_bureaux,
                   style = transition.entree })
    hl.animation({ leaf = "workspacesOut", enabled = true, speed = 3.5 * duree * (transition.duree_sortie or transition.duree or 1),
                   bezier = courbe_bureaux, style = transition.sortie or transition.entree })
else
    hl.animation({ leaf = "workspaces",   enabled = true, speed = 3.5 * duree, bezier = "emphasized",      style = bureaux })
end
-- Bureaux cachés (terminal déroulant, bloc-notes) : descendent du haut de l'écran et y remontent
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3.5 * duree, bezier = "emphasized",      style = "slidevert -100%" })
hl.animation({ leaf = "zoomFactor",       enabled = true, speed = 5 * duree,   bezier = "standard" })

-- Rangement : posé à part et sous pcall (option absente d'une ancienne version : ignorée) ; rien si tout est « auto »
if maitre_part or maitre_air or colonne or coupe or seule then
    pcall(hl.config, {
        master    = { mfact = maitre_part, slave_count_for_center_master = maitre_air and 0 or nil },
        scrolling = { column_width = colonne },
        dwindle   = { default_split_ratio = coupe },
        layout    = { single_window_aspect_ratio = seule },
    })
end

-- Hyprland 0.56 et plus : pas de barre d'onglets pour un groupe d'une seule fenêtre (option absente avant : ignorée)
if nc.hypr_min and nc.hypr_min(0, 56, 0) then
    pcall(hl.config, { group = { groupbar = { disable_when_only = true } } })
end
