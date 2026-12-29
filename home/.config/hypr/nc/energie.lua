-- Effets selon le profil énergétique (nc.profil, écrit par nc-profile-sync dans nc/profil.lua) :
--   Performance : tout, et bordure animée en rotation continue sur secteur
--   Équilibré   : tout
--   Économie    : ni flou, ni ombres, ni assombrissement, ni animations
-- La fréquence de l'écran interne est réglée dans nc/ecrans.lua.

-- Effets gardés en Économie si tu le choisis (nc-reglages → Énergie)
local eco = nc.profil.profil == "power-saver" and nc.reglage("ECO_EFFETS", true)
-- « Aucun effet » (nc-reglages → Animations → Effets visuels) : comme l'Économie, dans tous les profils
local coupe = eco or nc.reglage("EFFETS", "tous") == "aucun"

-- Tes choix (nc-reglages) s'ajoutent : un effet coupé par toi le reste dans tous les profils
nc.flou_actif = not coupe and nc.reglage("FENETRES_HALO", true)   -- le halo (nc.halo, nc/automatismes.lua)
local flou = not coupe and nc.reglage("FENETRES_FLOU", true)
hl.config({
    animations = { enabled = not coupe and nc.reglage("FENETRES_ANIMATIONS", true) },
    decoration = {
        dim_inactive = not coupe and nc.reglage("FENETRES_ASSOMBRIR", true),
        blur   = { enabled = flou },
        shadow = { enabled = not coupe and nc.reglage("FENETRES_HALO", true) and nc.reglage("FENETRES_OMBRE", 22) > 0 },
    },
})

-- La session est-elle rendue par une carte graphique dédiée (mode Dédiée du BIOS d'un portable à MUX, PC fixe) ?
-- Lu dans /sys pendant le chargement, sans rien lancer : la carte de AQ_DRM_DEVICES (la première), sinon celle de
-- l'écran interne allumé, sinon celle d'un écran branché. Dédiée = NVIDIA, ou AMD / Intel avec au moins 2 Gio de
-- mémoire vidéo (une carte intégrée en annonce peu). Dans le doute : non. NC_SYSFS : un faux /sys, pour les tests.
local function lire(chemin)
    local f = io.open((os.getenv("NC_SYSFS") or "/sys") .. chemin)
    if not f then return nil end
    local t = f:read("*a")
    f:close()
    return t
end
local function carte_de_la_session()
    local premiere = (os.getenv("AQ_DRM_DEVICES") or ""):match("^[^:]+")
    if premiere and premiere ~= "" then
        -- /dev/dri/cardN (env-hyprland) ; un chemin by-path ne peut pas y figurer (ses « : » séparent la liste)
        local n = premiere:match("card(%d+)$")
        return n and ("card" .. n) or nil
    end
    local function branche(prises)
        for i = 0, 7 do
            for _, prise in ipairs(prises) do
                for j = 1, 4 do
                    if (lire("/class/drm/card" .. i .. "-" .. prise .. "-" .. j .. "/status") or ""):match("^connected") then
                        return "card" .. i
                    end
                end
            end
        end
    end
    return branche({ "eDP" }) or branche({ "DP", "HDMI-A", "DVI-D", "DVI-I", "VGA" })
end
function nc.session_sur_carte_dediee()
    local carte = carte_de_la_session()
    if not carte then return false end
    local vendeur = (lire("/class/drm/" .. carte .. "/device/vendor") or ""):match("0x%x+")
    if vendeur == "0x10de" then return true end
    local vram = tonumber((lire("/class/drm/" .. carte .. "/device/mem_info_vram_total") or ""):match("%d+"))
    if not (vram ~= nil and vram >= 2 * 1024 ^ 3) then return false end
    if vendeur == "0x1002" then return (lire("/class/drm/" .. carte .. "/device/pp_dpm_pcie") or "") ~= "" end
    return vendeur == "0x8086"
end

-- Bordure en rotation continue : seulement en Performance sur secteur, et quand la session est rendue par une carte
-- dédiée. Elle fait redessiner tout l'écran à chaque image : sur une carte intégrée (Radeon 610M à 165 Hz), environ la
-- moitié du GPU et des images perdues au changement de bureau. Coupable dans nc-reglages → Énergie
local boucle_permise = nc.profil.profil == "performance" and not nc.profil.batterie and not coupe
    and nc.reglage("BORDURE_PERFORMANCE", true) and nc.session_sur_carte_dediee()
-- Écran éteint : la bordure ne tourne plus (Hyprland continuait à l'animer et à consommer environ 3 % d'un cœur).
-- nc-ecran l'appelle (hyprctl eval) à l'extinction (true) et au rallumage (false). Sans argument (chargement ou
-- rechargement de la config) : l'état noté par nc-ecran dans $XDG_RUNTIME_DIR/nc-ecran-eteint, pour qu'un rechargement
-- écran éteint ne relance pas la boucle.
local function marque(nom)
    local f = io.open((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/" .. nom)
    if f then f:close() end
    return f ~= nil
end
-- Tous les écrans en veille d'après Hyprland : couvre une extinction qui n'est pas passée par nc-ecran (avant son
-- installation, DPMS natif). Aucun écran connu (démarrage) ou API absente : allumé. hl.get_monitors et dpms_status
-- existent dès Hyprland 0.55.0 ; un champ absent ou renommé vaudrait nil, donc « allumé » : sans danger.
local function tous_eteints()
    local ok, ecrans = pcall(function() return hl.get_monitors and hl.get_monitors() end)
    if not ok or type(ecrans) ~= "table" or #ecrans == 0 then return false end
    for _, m in ipairs(ecrans) do
        if m.dpms_status ~= false then return false end
    end
    return true
end
function nc.bordure(ecran_eteint)
    -- Mode jeu : bordure coupée par la section du mode jeu, on n'y touche pas (lu sur la marque, pas sur nc.jeu, que le
    -- chargement de la config ne connaît pas encore ici)
    if marque("nc-mode-jeu") then return end
    if ecran_eteint == nil then ecran_eteint = marque("nc-ecran-eteint") or tous_eteints() end
    if boucle_permise and not ecran_eteint then
        hl.animation({ leaf = "borderangle", enabled = true, speed = 100, bezier = "linear", style = "loop" })
    else
        hl.animation({ leaf = "borderangle", enabled = true, speed = 8, bezier = "standard" })
    end
end
nc.bordure()

-- Mode jeu (Super + Alt + G) : effets coupés et image envoyée sans attendre l'écran (jeux marqués dans nc/regles.lua),
-- notifications en pause (Concentration de l'île, sinon « ne pas déranger » de Noctalia). L'état tient dans un fichier de la session : il survit aux rechargements, pas à la déconnexion.
local fichier_jeu = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/nc-mode-jeu"
local f = io.open(fichier_jeu)
nc.jeu = f ~= nil
if f then f:close() end

if nc.jeu then
    nc.flou_actif = false
    hl.config({
        general    = { allow_tearing = true },
        animations = { enabled = false },
        decoration = { dim_inactive = false, blur = { enabled = false }, shadow = { enabled = false } },
    })
    -- Pointeur sans accélération le temps du jeu ; clavier.lua (chargé avant) remet le réglage du bureau en sortant
    if nc.reglage("JEU_SOURIS_PLATE", true) then hl.config({ input = { accel_profile = "flat" } }) end
    hl.animation({ leaf = "borderangle", enabled = false })
end

-- Plugin nc-gestes (chargé par nc-plugin-sync) : le geste et la transition de bureau du thème (nc.geste_ouverture,
-- nc/apparence.lua), « natif » pour un geste ou une transition native ou « auto ». Coupé avec les animations : réglage,
-- caractère « aucun », Économie ou « Aucun effet », mode jeu, « Aucune sur batterie » de l'île (ILE_ANIM_BATTERIE) ;
-- « Douces » sur batterie : un peu plus court. Durée suivant FENETRES_ANIMATIONS_VITESSE et le caractère, comme les
-- gestes natifs. Appelée à chaque chargement de la config et par nc-plugin-sync une fois le plugin chargé ; plugin
-- absent : hyprctl répond une erreur, jetée, rien n'attend. Un plugin plus ancien encore chargé (nc-plugin-sync n'a pas
-- pu le remplacer) refuse un geste qu'il ne connaît pas et rejette toute la commande, « enabled » compris : il garderait
-- son geste et court-circuiterait le repli natif. Toute réponse autre que « ok » renvoie donc la même configuration en
-- « natif ». La transition part à part, avec le même repli : refusée, elle ne fait pas perdre le geste.
function nc.gestes_sync()
    local g = nc.geste_ouverture or {}
    local batterie = nc.profil.batterie and nc.reglage("ILE_ANIM_BATTERIE", "douces")
    local actif = not coupe and not nc.jeu and nc.reglage("FENETRES_ANIMATIONS", true)
        and nc.reglage("FENETRES_CARACTERE", "auto") ~= "aucun" and batterie ~= "aucune"
    local vitesse = math.max(0.1, math.min(10, (batterie == "douces" and 1.25 or 1) / (g.duree or 1)))
    hl.exec_cmd(string.format("r=$(hyprctl nc-gestes set enabled %d mode %s speed %.2f 2>/dev/null); test \"$r\" = ok || "
        .. "hyprctl nc-gestes set enabled %d mode natif speed %.2f >/dev/null 2>&1; "
        .. "r=$(hyprctl nc-gestes set bureau %s 2>/dev/null); test \"$r\" = ok || hyprctl nc-gestes set bureau natif >/dev/null 2>&1",
        actif and 1 or 0, g.plugin or "natif", vitesse, actif and 1 or 0, vitesse, g.bureau or "natif"))
end
nc.gestes_sync()

function nc.mode_jeu()
    local actif = not nc.jeu
    if actif then
        local w = io.open(fichier_jeu, "w")
        if w then w:close() end
    else
        os.remove(fichier_jeu)
    end
    -- Profil Performance le temps du jeu (nc-reglages, JEU_PERFORMANCE) ; celui d'avant, noté une seule fois, est remis en
    -- sortant, même si le réglage a été coupé entre-temps. Seul endroit qui change le profil pour un jeu.
    local profil = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/nc-mode-jeu-profil"
    local performance = nc.reglage("JEU_PERFORMANCE", true)
    if not actif then
        hl.exec_cmd(": ; [ -s " .. profil .. " ] && noctalia msg power-set \"$(cat " .. profil .. ")\" >/dev/null 2>&1; rm -f " .. profil)
    elseif performance then
        hl.exec_cmd(": ; [ -s " .. profil .. " ] || gdbus call --system --dest net.hadess.PowerProfiles --object-path /net/hadess/PowerProfiles"
            .. " --method org.freedesktop.DBus.Properties.Get net.hadess.PowerProfiles ActiveProfile 2>/dev/null"
            .. " | grep -oE \"'[a-z-]+'\" | tr -d \"'\" > " .. profil
            .. "; [ -s " .. profil .. " ] && noctalia msg power-set performance >/dev/null 2>&1")
    end
    -- Message affiché avant la pause des notifications (en entrant) ou après (en sortant)
    local q = nc.guillemets
    -- « Ne pas déranger » d'avant le jeu (oui/non), noté une seule fois : l'île muette ne laisse rien, donc on coupe comme avant
    local chemin_dnd = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/nc-mode-jeu-dnd"
    local dnd = q(chemin_dnd)
    local en_jeu = "[ -e " .. q(fichier_jeu) .. " ]"
    -- Sérialise le contrôle de la marque et les changements de Concentration avec la restauration à la sortie.
    local function sous_verrou(cmd)
        return "( flock -x 9 || exit; " .. cmd .. " ) 9>" .. q(chemin_dnd .. ".lock")
    end
    local appli = q(nc.t("Mode jeu", "Game Mode"))
    if actif then
        hl.exec_cmd(sous_verrou(en_jeu .. " && { [ -e " .. dnd
            .. " ] || { e=$(timeout 2 qs -c nc-ile ipc call ile concentrationEtat 2>/dev/null) && [ -n \"$e\" ] && echo \"$e\" > " .. dnd .. "; }; }")
            .. ";"
            .. " hyprctl reload; notify-send -a " .. appli .. " -t 2500 " .. q(nc.t("Mode jeu activé", "Game Mode on")) .. " "
            .. q(performance and nc.t("Effets coupés, notifications en pause, profil Performance.", "Effects off, notifications paused, Performance profile.")
                or nc.t("Effets coupés, notifications en pause.", "Effects off, notifications paused.")) .. ";"
            .. " sleep 2.6; " .. sous_verrou(en_jeu .. " && { timeout 2 qs -c nc-ile ipc call ile concentrationRegler true 2>/dev/null || noctalia msg notification-dnd-set on; }"))
    else
        hl.exec_cmd(sous_verrou(en_jeu .. " && exit 0; [ \"$(cat " .. dnd
            .. " 2>/dev/null)\" = oui ] || { timeout 2 qs -c nc-ile ipc call ile concentrationRegler false 2>/dev/null || noctalia msg notification-dnd-set off; };"
            .. " rm -f " .. dnd) .. "; hyprctl reload;"
            .. " notify-send -a " .. appli .. " -t 2500 " .. q(nc.t("Mode jeu désactivé", "Game Mode off")) .. " "
            .. q(nc.t("Effets et notifications rétablis.", "Effects and notifications restored.")))
    end
end

-- Flou coupé le temps d'un panneau plein écran (carrousel des fonds) : appelé par nc-shell-msg via « hyprctl eval »
function nc.flou(actif)
    hl.config({ decoration = { blur = { enabled = actif and flou and not nc.jeu } } })
end
