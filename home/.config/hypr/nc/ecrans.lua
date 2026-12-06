-- Écrans : définition native, placés automatiquement, échelle choisie d'après la taille réelle de l'écran.
--
-- Échelle : mêmes seuils que Hyprland (densité de pixels), mais sans jamais descendre sous 1600 x 900 points
-- utiles. Sans cette limite, un portable 15" en 1920 x 1080 passe à 1,5 : tout paraît zoomé et les panneaux
-- (recherche, fonds d'écran) débordent de l'écran.
-- Fréquence : écran interne selon le profil énergétique (voir nc-profile-sync) ; écran externe à la fréquence
-- la plus haute dans la définition retenue. Le mode « preferred » de l'écran le laisse souvent à 60 Hz.
--
-- Forcer une échelle ou un mode : dans ~/.config/hypr/perso.lua, par exemple
--   hl.monitor({ output = "HDMI-A-1", mode = "preferred", position = "auto", scale = 1 })
-- perso.lua garde le réglage de fond. Les anciens choix de projection règlent le placement ; un profil essayé
-- dans Super + O peut aussi choisir le mode et l'échelle pour la session, sans réécrire perso.lua.

local MIN_W, MIN_H = 1600, 900
nc.ecrans_infos = nc.ecrans_infos or {}         -- Hyprland 0.55 : modes, taille, réservé (lus par hyprctl, plus bas)

-- Modes disponibles : { w, h, hz }, dans l'ordre de Hyprland (le mode préféré de l'écran, puis par définition décroissante)
local function modes(m)
    local liste = {}
    local source = type(m.available_modes) == "table" and m.available_modes or (nc.ecrans_infos[m.name] or {}).modes or {}
    for _, v in ipairs(source) do
        local w, h, hz
        if type(v) == "string" then
            w, h, hz = v:match("^(%d+)x(%d+)@([%d.]+)")
        elseif type(v) == "table" then
            w, h, hz = v.width, v.height, v.refresh_rate or v.refresh or v.refreshRate
        end
        w, h, hz = tonumber(w), tonumber(h), tonumber(hz)
        if w and h and hz then
            if hz > 1000 then hz = hz / 1000 end   -- certaines sources donnent des mHz
            table.insert(liste, { w = w, h = h, hz = hz })
        end
    end
    return liste
end

-- Définition native. Sur un écran à haute fréquence (un mode à 100 Hz ou plus), c'est la plus grande définition qui
-- atteint 100 Hz : beaucoup d'écrans 1440p ou 1080p à 144 Hz annoncent aussi un 3840x2160 à 60 ou 30 Hz, un mode de
-- compatibilité HDMI pour les consoles, qui n'est pas leur dalle (image réduite par l'écran, 60 Hz, échelle calculée
-- sur une fausse définition) — et certains disent préférer un mode à 60 Hz, le 144 Hz venant plus loin dans la liste
-- (revue ECR-01). Sinon (écran 4K à 60 Hz, écran sans liste de modes) : la plus grande proposée.
local function native(m, liste)
    local rapide
    for _, md in ipairs(liste) do
        if md.hz >= 100 and (not rapide or md.w * md.h > rapide.w * rapide.h) then rapide = md end
    end
    if rapide then return rapide.w, rapide.h end
    local w, h = m.width or 0, m.height or 0
    for _, md in ipairs(liste) do
        if md.w * md.h > w * h then w, h = md.w, md.h end
    end
    return w, h
end

-- Une échelle est « propre » si elle donne un nombre entier de points dans les deux sens (calcul de Hyprland, en 1/120)
local function propre(w, h, k)
    return (w * 120) % k == 0 and (h * 120) % k == 0
end

function nc.echelle(m, w, h)
    if not (w and h) then w, h = native(m, modes(m)) end
    if w <= 0 or h <= 0 then return 1 end
    local voulu = 1
    local infos = nc.ecrans_infos[m.name] or {}
    local pw, ph = m.physical_width or infos.pw or 0, m.physical_height or infos.ph or 0
    if pw > 0 and ph > 0 then
        local ppp = math.sqrt(w * w + h * h) / (math.sqrt(pw * pw + ph * ph) / 25.4)
        if ppp > 200 then voulu = 2 elseif ppp > 140 then voulu = 1.5 end
    end
    local plafond = math.max(1, math.min(w / MIN_W, h / MIN_H))
    voulu = math.max(1, math.min(voulu, plafond))
    local base = math.floor(voulu * 120 + 0.5)
    for i = 0, 120 do
        for _, k in ipairs({ base + i, base - i }) do
            if k >= 120 and k / 120 <= plafond + 1e-9 and propre(w, h, k) then return k / 120 end
        end
    end
    return 1
end

-- Mode dans la définition native (avec un repli pour les écrans externes) : « max », « low » (60 Hz) ou un nombre
local function mode_hz(m, voulu, externe)
    local liste = modes(m)
    if not voulu or #liste == 0 then return "preferred" end
    local w, h = native(m, liste)
    local choix
    for _, md in ipairs(liste) do
        if md.w == w and md.h == h then
            local hz = math.floor(md.hz + 0.5)
            if voulu == "max" then
                if not choix or md.hz > choix.hz then choix = md end
            elseif voulu == "low" then
                if hz == 60 then choix = md; break end
                if not choix or md.hz < choix.hz then choix = md end
            elseif tonumber(voulu) then
                -- Un nombre : cette fréquence, sinon la plus proche que l'écran propose
                if not choix or math.abs(md.hz - tonumber(voulu)) < math.abs(choix.hz - tonumber(voulu)) then choix = md end
            end
        end
    end
    if not choix then return "preferred" end
    if externe and voulu == "max" and math.floor(choix.hz + 0.5) < 50 then
        -- Certains projecteurs et téléviseurs annoncent un mode cinéma à 24/30 Hz.
        -- Chercher un mode fluide dans la définition préférée, sinon dans la plus grande définition possible.
        local prefere = liste[1]
        local fluide_prefere, fluide
        for _, md in ipairs(liste) do
            if math.floor(md.hz + 0.5) >= 50 then
                if md.w == prefere.w and md.h == prefere.h then
                    if not fluide_prefere or md.hz > fluide_prefere.hz then fluide_prefere = md end
                else
                    local pixels = md.w * md.h
                    local max_pixels = fluide and fluide.w * fluide.h
                    if not fluide or pixels > max_pixels or (pixels == max_pixels and md.hz > fluide.hz) then
                        fluide = md
                    end
                end
            end
        end
        choix = fluide_prefere or fluide or choix
    end
    return string.format("%dx%d@%.2f", choix.w, choix.h, choix.hz), choix.w, choix.h
end

-- ── Projection, comme Windows + P (fenêtre : Super + O, commande nc-ecrans) ──
-- Ancien ~/.config/nc/ecrans.conf (lecture seule) :
--   PRINCIPAL=nom                                   l'écran du PC (celui du portable, sinon celui choisi)
--   ECRAN<tab>MODE<tab>CÔTÉ<tab>modèle de l'écran   un écran déjà branché et son mode, retenus par son modèle
-- MODE : pc (cet écran éteint), miroir, etendre (vers CÔTÉ : droite, gauche, haut, bas), externe (celui du PC éteint).
-- Un écran jamais vu étend le bureau, à droite.
local proj = { principal = nil, ecrans = {} }
do
    local f = io.open((os.getenv("HOME") or "") .. "/.config/nc/ecrans.conf", "r")
    if f then
        for ligne in f:lines() do
            local p = ligne:match("^PRINCIPAL=(.+)$")
            if p then proj.principal = p end
            local mode, cote, desc = ligne:match("^ECRAN\t([^\t]*)\t([^\t]*)\t(.+)$")
            if mode then proj.ecrans[desc] = { mode = mode, cote = cote } end
        end
        f:close()
    end
end
local COTES = { droite = "auto-right", gauche = "auto-left", haut = "auto-up", bas = "auto-down" }

-- Écran virtuel (partage de bureau) ou de secours (créé par Hyprland quand aucun écran ne reste allumé)
local function nom_virtuel(nom) return nom:match("^HEADLESS") ~= nil or nom:match("^FALLBACK") ~= nil end
local function virtuel(m) return nom_virtuel(m.name) end
-- Un écran est retenu par son modèle (description), sinon par sa prise
local function retenu(m)
    local cle = (m.description or "") ~= "" and m.description or m.name
    return proj.ecrans[cle] or { mode = "etendre", cote = "droite" }
end

-- Écran interne d'un portable : eDP, ou LVDS / DSI (anciens portables, tablettes)
local function est_interne(m)
    return m.name:match("^eDP") ~= nil or m.name:match("^LVDS") ~= nil or m.name:match("^DSI") ~= nil
end

-- Écran principal : celui du portable, sinon celui retenu par nc-ecrans, sinon le premier
local function principal()
    if proj.principal then return proj.principal end
    local premier
    for _, m in ipairs(hl.get_monitors()) do
        if est_interne(m) then return m.name end
        if not premier and not virtuel(m) then premier = m.name end
    end
    return premier
end

-- Un autre écran allumé en « second écran seulement » : celui du PC s'éteint
local function externe_seul(p)
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= p and not virtuel(m) and retenu(m).mode == "externe" then return true end
    end
    return false
end

-- Hyprland 0.55 : tant que « hyprctl monitors -j » n'a pas répondu, l'échelle ne peut pas être calculée (taille
-- physique inconnue : 1), d'où un clignotement à chaque rechargement de la config. La dernière échelle calculée avec
-- les vraies infos est donc gardée par écran dans $XDG_RUNTIME_DIR/nc-ecrans-echelles (« prise<tab>modèle<tab>échelle »,
-- écrit seulement quand elle change) et reprise au rechargement, si c'est le même écran. Dès 0.56 : inutile.
local ECHELLES = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/nc-ecrans-echelles"
local function echelles_gardees()
    local t = {}
    local f = io.open(ECHELLES, "r")
    if not f then return t end
    for ligne in f:lines() do
        local nom, desc, e = ligne:match("^([^\t]*)\t([^\t]*)\t([%d.]+)$")
        if nom and tonumber(e) then t[nom] = { desc = desc, echelle = tonumber(e) } end
    end
    f:close()
    return t
end
local function echelle_retenue(m, w, h)
    if m.available_modes ~= nil then return nc.echelle(m, w, h) end      -- Hyprland 0.56 : tout est connu
    local desc = (m.description or ""):gsub("[\t\n]", " ")
    if not nc.ecrans_infos[m.name] then                                  -- 0.55, infos pas encore arrivées
        local g = echelles_gardees()[m.name]
        if g and g.desc == desc and g.echelle >= 1 then return g.echelle end
        return nc.echelle(m, w, h)
    end
    local e = nc.echelle(m, w, h)
    local gardees = echelles_gardees()
    if not (gardees[m.name] and gardees[m.name].desc == desc and gardees[m.name].echelle == e) then
        gardees[m.name] = { desc = desc, echelle = e }
        local lignes = {}
        for nom, g in pairs(gardees) do lignes[#lignes + 1] = nom .. "\t" .. g.desc .. "\t" .. g.echelle end
        local f = io.open(ECHELLES .. ".tmp", "w")
        if f then
            f:write(table.concat(lignes, "\n"), "\n")
            f:close()
            os.rename(ECHELLES .. ".tmp", ECHELLES)
        end
    end
    return e
end

-- Couvercle du portable fermé (interrupteur ACPI). Sans ce fichier (PC fixe, VM, autre noyau) : faux, rien ne change.
-- NC_LID_DIR : autre dossier que /proc/acpi/button/lid (tests).
local function couvercle_ferme()
    local base = os.getenv("NC_LID_DIR") or "/proc/acpi/button/lid"
    for _, nom in ipairs({ "LID", "LID0", "LID1", "LID2" }) do
        local f = io.open(base .. "/" .. nom .. "/state", "r")
        if f then
            local etat = f:read("*l") or ""
            f:close()
            if etat:find("closed", 1, true) then return true end
        end
    end
    return false
end

-- Un écran externe est allumé (ni interne, ni virtuel, ni éteint par la projection) : l'écran du PC, couvercle fermé,
-- reste alors retiré après un rechargement de la config (nc-couvercle l'avait retiré à la fermeture)
local function externe_allume(p)
    for _, m in ipairs(hl.get_monitors()) do
        local mode = retenu(m).mode
        if m.name ~= p and not virtuel(m) and not est_interne(m) and mode ~= "pc" and mode ~= "miroir" then return true end
    end
    return false
end

-- Règles d'une projection essayée/confirmée pour cette instance seulement. L'ancien ecrans.conf reste lisible.
-- Ne jamais appliquer le plan partiellement : une destination absente ne doit pas laisser l'interne éteint.
local liste_complete = not nc.hypr_min or nc.hypr_min(0, 57, 0)
local retires = {}
local function moniteurs()
    if liste_complete then return hl.get_monitors({ all = true }) end
    return hl.get_monitors()
end

local function charger_projection()
    local instance = os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
    if not instance or not instance:match("^[%w_.-]+$") then return end
    local runtime = os.getenv("XDG_RUNTIME_DIR")
    if not runtime or runtime == "" then runtime = (os.getenv("HOME") or "") .. "/.cache/nc" end
    local f = io.open(runtime .. "/nc-ecrans-" .. instance .. ".conf", "r")
    if not f then return end
    local lignes = {}
    for ligne in f:lines() do lignes[#lignes + 1] = ligne end
    f:close()
    return lignes
end

-- Seul un reload charge les règles du disque. Un réveil différé ne doit pas relire le fichier
-- déjà nettoyé après une annulation, ni écraser l'état que ce reload vient de rétablir.
local projection_chargee = charger_projection()
local function lire_projection(liste)
    if not projection_chargee then return {} end
    local sorties, plan, absents = {}, {}, {}
    for _, m in ipairs(liste) do
        if not virtuel(m) then sorties[m.name] = (m.description or ""):gsub("[\t\r\n]", " ") end
    end
    for _, ligne in ipairs(projection_chargee) do
        local champs = {}
        for v in (ligne .. "\t"):gmatch("([^\t]*)\t") do champs[#champs + 1] = v end
        local genre, nom, desc, off, mode, pos, scale, transform, mirror, cm, depth, vrr = table.unpack(champs)
        if genre ~= "SORTIE" or #champs ~= 12 or (sorties[nom] and sorties[nom] ~= desc)
            or (liste_complete and (sorties[nom] == nil or (mirror ~= "" and sorties[mirror] == nil))) then
            projection_chargee = nil
            return {}
        end
        local s = { output = nom, disabled = off == "1" }
        if not s.disabled then
            s.mode = mode ~= "" and mode or nil
            s.position = pos
            s.scale = tonumber(scale)
            s.transform = tonumber(transform)
            s.mirror = mirror ~= "" and mirror or nil
            s.cm = cm ~= "" and cm or nil
            s.bitdepth = tonumber(depth)
            s.vrr = tonumber(vrr)
        end
        plan[nom] = s
        -- Sur l'ancienne API, seule une sortie de bureau attendue permet de distinguer retrait et extinction.
        if not liste_complete and not sorties[nom] and retires[nom] and not s.disabled and not s.mirror
            and not (est_interne({ name = nom }) and couvercle_ferme()) then
            projection_chargee = nil
            return {}
        end
        if not sorties[nom] then absents[#absents + 1] = { name = nom, description = desc } end
    end
    for nom in pairs(sorties) do
        if not plan[nom] then projection_chargee = nil; return {} end
    end
    -- Un plan de source doit toujours offrir au moins un bureau non miroir.
    for nom, s in pairs(plan) do
        if not s.disabled and not s.mirror and (sorties[nom] ~= nil or not retires[nom]) then return plan, absents end
    end
    projection_chargee = nil
    return {}
end

local dernier = {}
local function poser(spec, changements)
    local avant = dernier[spec.output]
    if changements and avant then
        local identique = true
        for k, v in pairs(spec) do if avant[k] ~= v then identique = false; break end end
        if identique then
            for k in pairs(avant) do if spec[k] == nil then identique = false; break end end
        end
        if identique then return end
    end
    hl.monitor(spec)
    dernier[spec.output] = spec
end

local function materiel(m, perso)
    if perso and perso.mode and perso.scale then return perso.mode, perso.scale end
    local interne = est_interne(m)
    local repli = not interne and not (perso and perso.mode) and not virtuel(m)
    local mode, w, h = mode_hz(m, interne and nc.profil.hz or "max", repli)
    return mode, echelle_retenue(m, w, h)
end

local function regle(m, force, changements)
    -- Écran réglé à la main dans perso.lua (hl.monitor avec son nom, ou « desc:… »).
    -- Comme Hyprland, « desc:… » désigne un écran dont la description COMMENCE par ce texte
    local desc = m.description or ""
    local perso
    for cle, spec in pairs(nc.ecrans_perso or {}) do
        local d = cle:match("^desc:%s*(.-)%s*$")
        if cle == m.name or (d and d ~= "" and desc:sub(1, #d) == d) then perso = spec; break end
    end
    if force then
        if force.disabled then poser(force, changements); return end
        local s = {}
        for k, v in pairs(perso or {}) do s[k] = v end
        for k, v in pairs(force) do s[k] = v end
        -- nil dans la nouvelle disposition signifie « pas de miroir », pas celui de perso.lua.
        s.mirror = force.mirror
        if not (s.mode and s.scale) then
            local mode, scale = materiel(m, perso)
            s.mode, s.scale = s.mode or mode, s.scale or scale
        end
        if force.cm == "srgb" and force.bitdepth == 8 and force.vrr == 0 then
            s.icc, s.supports_hdr, s.supports_wide_color = nil, -1, -1
        end
        poser(s, changements)
        return
    end
    -- Sans entrée dans ecrans.conf (l'écran du PC n'en a jamais : sauf s'il doit s'éteindre), perso.lua passe tel quel
    if perso and not proj.ecrans[desc ~= "" and desc or m.name]
       and not (m.name == principal() and externe_seul(m.name))
       and not (est_interne(m) and couvercle_ferme() and externe_allume(m.name)) then return end
    local interne = est_interne(m)
    local p = principal()
    local mode, scale = materiel(m, perso)
    local spec = {
        output   = m.name,
        mode     = mode,
        position = "auto",
        scale    = scale,
    }
    if virtuel(m) or not p then
        -- écran virtuel (partage de bureau…) : placé automatiquement
    elseif m.name == p then
        if externe_seul(p) then spec = { output = m.name, disabled = true } else spec.position = "0x0" end
    else
        local r = retenu(m)
        if r.mode == "pc" then spec = { output = m.name, disabled = true }
        elseif r.mode == "miroir" then spec.mirror = p
        else spec.position = COTES[r.cote] or "auto-right" end
    end
    if interne and couvercle_ferme() and externe_allume(m.name) then spec = { output = m.name, disabled = true } end
    if perso then      -- le matériel vient de perso.lua, le placement de la projection
        local final = {}
        for k, v in pairs(spec) do final[k] = v end
        if not spec.disabled then
            for k, v in pairs(perso) do
                if k ~= "output" and k ~= "position" and k ~= "mirror" and k ~= "disabled" then final[k] = v end
            end
        end
        spec = final
    end
    poser(spec, changements)
end

-- Tous les écrans, le principal d'abord (les autres se placent par rapport à lui)
local function tout(changements)
    local p = principal()
    local liste = moniteurs()
    local plan, absents = lire_projection(liste)
    -- En 0.55/0.56 seuls les écrans actifs sont visibles en Lua ; le plan vient de « monitors all ».
    -- Poser aussi les règles des sorties désactivées permet de les rallumer au prochain reload.
    if absents and #absents > 0 then
        for _, m in ipairs(liste) do absents[#absents + 1] = m end
        liste = absents
    end
    if next(plan) and couvercle_ferme() then
        local externe = false
        for _, m in ipairs(liste) do
            local s = plan[m.name]
            if s and not est_interne(m) and not s.disabled and not s.mirror then externe = true; break end
        end
        if externe then
            for _, m in ipairs(liste) do
                if plan[m.name] and est_interne(m) then plan[m.name] = { output = m.name, disabled = true } end
            end
        end
    end
    table.sort(liste, function(a, b) return (a.name == p) and b.name ~= p end)
    for _, m in ipairs(liste) do regle(m, plan[m.name], changements) end
end

-- Rappelé par hyprland.lua après perso.lua : la projection se superpose alors aux écrans qu'il règle
nc.ecrans_appliquer = tout

-- Hyprland 0.55 : modes, taille physique et place réservée lus en arrière-plan par « hyprctl monitors -j » (jamais
-- pendant le chargement de la config), puis tout réappliqué ; dès 0.56, Hyprland les donne directement
function nc.ecrans_infos_poser(t)
    nc.ecrans_infos = t or {}
    tout(projection_chargee ~= nil)
end
local function demander_infos()
    for _, m in ipairs(moniteurs()) do
        if m.available_modes == nil then
            hl.exec_cmd([[sh -c 'command -v jq >/dev/null || exit 0; t=$(hyprctl monitors all -j | jq -r '"'"'"nc.ecrans_infos_poser({" + (map("[\"" + .name + "\"] = { modes = {" + ((.availableModes // []) | map("\"" + . + "\"") | join(",")) + "}, pw = " + ((.physicalWidth // 0) | tostring) + ", ph = " + ((.physicalHeight // 0) | tostring) + ", reserved = {" + ((.reserved // []) | map(tostring) | join(",")) + "} }") | join(",")) + "})"'"'"') && hyprctl eval "$t" >/dev/null']])
            return
        end
    end
end

-- Règle par défaut (avant que l'écran ne soit connu), puis une règle précise par écran
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
tout()
demander_infos()
local sequence = 0
local function topologie_changee()
    sequence = sequence + 1
    local ticket = sequence
    hl.timer(function()
        if ticket ~= sequence then return end
        -- Après la rafale, seules les règles qui changent sont reposées. La récupération a son propre verrou.
        tout(true)
        demander_infos()
        hl.exec_cmd("~/.local/bin/nc-ecrans verifier")
    end, { timeout = 350, type = "oneshot" })
end
local function nom_evenement(m)
    if type(m) == "string" then return m end
    local lu, nom = pcall(function() return m.name end)
    return lu and nom or ""
end
hl.on("monitor.added", function(m)
    -- Écran de verrouillage recentré sur l'écran (sa taille réelle, échelle comprise) ; pas pour un écran virtuel
    -- (FALLBACK, HEADLESS-*), que nc-verrou-place ne compte pas
    local nom = nom_evenement(m)
    if nom_virtuel(nom) then return end
    retires[nom] = nil
    topologie_changee()
    hl.exec_cmd("sleep 2; ~/.local/bin/nc-verrou-place")
end)
hl.on("monitor.removed", function(m)
    local nom = nom_evenement(m)
    if nom_virtuel(nom) then return end
    if nom ~= "" then retires[nom] = true end
    topologie_changee()
    hl.exec_cmd("sleep 1; ~/.local/bin/nc-verrou-place")
end)
hl.on("hyprland.start", function() hl.exec_cmd("sleep 3; ~/.local/bin/nc-verrou-place") end)

-- ── XWayland : l'écran primaire suit l'écran actif (bloc lu par tests/test_xwayland_primaire.py) ──
-- Les jeux X11/Proton démarrent aux dimensions de l'écran primaire de XWayland : il suit l'écran où l'on est (pas
-- toujours l'interne, pas toujours l'externe). Rien avec un seul écran ; aucun processus tant que l'écran actif ne
-- change pas (window.active part à chaque changement de fenêtre) ; nc-xwayland-primaire ne fait rien si Xwayland ne
-- tourne pas, et ne rappelle pas xrandr si le primaire est déjà le bon.
local primaire_pose = nil
local function primaire_suivre(force)
    local m = hl.get_active_monitor()
    local nom = m and tostring(m.name or "") or ""
    local n = 0
    for _, x in ipairs(hl.get_monitors()) do
        if not virtuel(x) then n = n + 1 end
    end
    if n < 2 or #nom > 32 or not nom:match("^%a[%w._-]*$") then return end
    if nom == primaire_pose and not force then return end
    primaire_pose = nom
    hl.exec_cmd("~/.local/bin/nc-xwayland-primaire " .. nom)
end
hl.on("hyprland.start", function() primaire_suivre(true) end)
hl.on("monitor.added", function() primaire_suivre(true) end)
hl.on("monitor.removed", function() primaire_suivre(true) end)
hl.on("workspace.active", function() primaire_suivre(false) end)
hl.on("window.active", function() primaire_suivre(false) end)
-- Steam ou un jeu s'ouvre : Xwayland vient peut-être de démarrer (le script dédoublonne par Xwayland)
hl.on("window.open", function(w)
    local c = w and tostring(w.class or ""):lower() or ""        -- « steam » ou « Steam » selon les versions
    if c == "steam" or c == "gamescope" or c:match("^steam_app_") or c:match("%.exe$") then primaire_suivre(true) end
end)
-- ── fin du primaire de XWayland
