-- Écran de verrouillage du thème Catppuccin : un grand bol de café. L'heure est peinte sur le bol, ton message sur la
-- soucoupe, ta photo dans la mousse ; le champ du mot de passe est celui de Noctalia, posé dessus par verrou-catppuccin.json.
local M = { largeur = 940, hauteur = 800, photo = { x = 440, y = 197, taille = 60 } }

-- Couleurs
local function rvb(c) return tonumber(string.sub(c, 2, 3), 16), tonumber(string.sub(c, 4, 5), 16), tonumber(string.sub(c, 6, 7), 16) end
local function hex(r, v, b) return string.format("#%02x%02x%02x", math.floor(r + .5), math.floor(v + .5), math.floor(b + .5)) end
local function mix(a, b, part)                          -- « part » de a, le reste de b
  local r, v, l = rvb(a)
  local R, V, L = rvb(b)
  return hex(r * part + R * (1 - part), v * part + V * (1 - part), l * part + L * (1 - part))
end
local function tsl(c)                                   -- teinte en degrés, saturation, clarté
  local r, v, b = rvb(c)
  local haut, bas = math.max(r, v, b), math.min(r, v, b)
  local d, l = haut - bas, (haut + bas) / 510
  if d == 0 then return 0, 0, l end
  local t = haut == r and (v - b) / d + 6 or haut == v and (b - r) / d + 2 or (r - v) / d + 4
  return t % 6 * 60, d / (255 - math.abs(haut + bas - 255)), l
end
local function couleur(t, s, l)
  local function f(n)
    local k = (n + t / 30) % 12
    return 255 * (l - s * math.min(l, 1 - l) * math.max(-1, math.min(k - 3, 9 - k, 1)))
  end
  return hex(f(0), f(8), f(4))
end
local function pastel(c)                                -- une couleur déjà pâle ne change pas
  local t, s, l = tsl(c)
  return l >= .74 and c or couleur(t, math.min(s, .64), .77)
end

-- Ton message : une ligne, ou deux plus petites. Il arrive déjà échappé : « &amp; » compte pour une lettre
local function mesurer(s, max)                          -- largeur en lettres moyennes ; et ce qui tient sur une ligne, avec « … »
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2 or string.match(l, "^[%u@%%]") and 1.4 or 1)
    if n <= max - 1 then tient = tient .. l end
    i = i + #l
  end
  return n, n <= max and s or tient .. "…"
end
local function enLignes(message)                        -- les lignes, et la taille des lettres
  if mesurer(message, 60) <= 60 then return { message }, 20 end
  local l = { "" }
  for mot in string.gmatch(message, "%S+") do
    local essai = l[#l] == "" and mot or l[#l] .. " " .. mot
    if #l == 2 or l[#l] == "" or mesurer(essai, 72) <= 72 then l[#l] = essai else table.insert(l, mot) end
  end
  for i, x in ipairs(l) do
    local _, tient = mesurer(x, 72)
    l[i] = tient
  end
  return l, 16
end

-- Des points semés toujours aux mêmes places
local function semeur(graine)
  return function()
    graine = (graine * 16807) % 2147483647
    return graine / 2147483647
  end
end

-- La mousse a la courbe du dessus de la pilule ; elle déborde du bol
local BOL = "M456 312C452 470 508 672 676 706H924C1092 672 1148 470 1144 312Z"
local MOUSSE = "M446 306C446 268 510 262 573 246C623 232 885 270 956 246C1055 222 1154 262 1154 306C1156 336 1119 346 1090 330"
  .. "C1069 318 1041 322 1027 342C1005 374 966 372 956 340C942 320 835 326 800 332C743 340 701 318 665 330C648 338 641 358 612 358"
  .. "C581 358 581 334 556 328C531 322 517 344 485 340C453 336 446 326 446 306Z"
local FRANGE = ""                                       -- la collerette d'un macaron, sur 116 de large
do
  local l = { 1.1, 1.4, 1, 1.3, 1.2, 1.5, 1, 1.35, 1.15, 1.45, 1.05, 1.3, 1.5, 1.1, 1.25, 1.4, 1, 1.3 }
  local somme = 0
  for _, v in ipairs(l) do somme = somme + v end
  local function rang(v, sens) return string.format("a%.2f 2.6 0 0 1 %.2f 0", v * 58 / somme, sens * v * 116 / somme) end
  local retour = ""
  for _, v in ipairs(l) do FRANGE, retour = FRANGE .. rang(v, 1), rang(v, -1) .. retour end
  FRANGE = FRANGE .. "v3" .. retour .. "Z"
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre = k.mSurface or "#1e1e2e", k.mOnSurface or "#cdd6f4"
  local accent, sec, bol = k.mPrimary or "#cba6f7", k.mOnSurfaceVariant or "#a3b4eb", k.mSurfaceVariant or "#313244"
  local _, _, clartePapier = tsl(papier)
  local jour = clartePapier > .5
  if jour then bol = mix(papier, "#ffffff", .6) end      -- « Échec de l'authentification », en rouge, doit s'y lire
  local noir = mix(jour and encre or papier, "#000000", .55)
  local a = pastel(accent)
  local teinteAccent, satAccent = tsl(a)
  local clair, ombre, creme = mix(bol, jour and "#ffffff" or sec, jour and .4 or .87), jour and mix(bol, sec, .72) or mix(bol, "#000000", .62), "#f7ede3"
  local police = (c.police and "'" .. c.police .. "', " or "") .. "NC Nunito, Nunito, Noto Sans, sans-serif"      -- entre guillemets : « 0xProto » serait refusé

  local s, noms = {}, 0
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function degrade(attributs, ...)                -- place, couleur, place, couleur…
    noms = noms + 1
    p('<linearGradient id="d%d" %s>', noms, attributs)
    local l = { ... }
    for i = 1, #l, 2 do p('<stop offset="%s" stop-color="%s"/>', l[i], l[i + 1]) end
    p('</linearGradient>')
    return "url(#d" .. noms .. ")"
  end
  local DEBOUT = 'x1="0" y1="0" x2="0" y2="1"'
  local function macaron(x, y, l, teinte)               -- (x, y) : milieu du dessous
    local cl, fo = mix(teinte, "#ffffff", .72), mix(teinte, noir, .7)
    local dessus = degrade(DEBOUT, 0, cl, .5, teinte, 1, mix(teinte, fo, .66))
    local dessous = degrade(DEBOUT, 0, mix(teinte, cl, .7), .4, mix(teinte, fo, .86), 1, mix(teinte, fo, .36))
    p('<g transform="translate(%d %d) scale(%.3f)"><path d="M-59 -28C-61 -11 -46 0 -14 0H14C46 0 61 -11 59 -28Z" fill="%s"/>', x, y, l / 120, dessous)
    p('<path d="M-58 -29%s" fill="%s"/><path d="M-58 -31.5%s" fill="%s"/>', FRANGE, mix(teinte, fo, .6), FRANGE, mix(teinte, cl, .55))
    p('<path d="M-53 -46H53V-33H-53Z" fill="%s"/><path d="M-51 -40H51V-37H-51Z" fill="%s"/>', mix(teinte, noir, .52), mix(teinte, noir, .58))
    p('<path d="M-58 -45%s" fill="%s"/><path d="M-58 -47.5%s" fill="%s"/>', FRANGE, mix(teinte, fo, .52), FRANGE, mix(teinte, cl, .42))
    p('<path d="M-59 -48C-62 -70 -44 -86 -8 -86H8C44 -86 62 -70 59 -48C40 -46 -40 -46 -59 -48Z" fill="%s"/>', dessus)
    p('<path d="M-50 -63C-47 -71 -39 -77 -28 -79.5" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="3.6" stroke-linecap="round"/></g>')
  end
  -- « nombre » points de même taille : un seul tracé, des traits sans longueur au bout rond
  local function points(nombre, taille, teinte, opacite, place)
    local d = {}
    for _ = 1, nombre do table.insert(d, string.format("M%.1f %.1fh.01", place())) end
    p('<path d="%s" fill="none" stroke="%s" stroke-opacity="%s" stroke-width="%s" stroke-linecap="round"/>', table.concat(d), teinte, opacite, taille)
  end

  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="330 60 940 800" text-anchor="middle" font-family="%s">', police)
  p('<filter id="o" filterUnits="userSpaceOnUse" x="330" y="680" width="940" height="180"><feGaussianBlur stdDeviation="20"/></filter>')
  p('<filter id="v" filterUnits="userSpaceOnUse" x="600" y="60" width="400" height="220"><feGaussianBlur stdDeviation="7"/></filter>')
  p('<clipPath id="b"><path d="%s"/></clipPath>', BOL)
  p('<linearGradient id="v0" x1="0" y1="1" x2="0" y2="0"><stop stop-color="#fff" stop-opacity="0"/><stop offset=".28" stop-color="#fff" stop-opacity=".6"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>')
  p('<ellipse cx="800" cy="782" rx="410" ry="20" fill="#000" fill-opacity=".5" filter="url(#o)"/>')

  -- La vapeur
  p('<g fill="url(#v0)" filter="url(#v)">')
  for _, v in ipairs({ { 676, 246, 1 }, { 806, 236, 1.05 }, { 930, 250, .92 } }) do
    p('<path transform="translate(%d %d) scale(%s)" d="M-10 0C-44 -34 14 -62 -12 -104C-24 -126 -10 -146 6 -156C-2 -138 6 -124 14 -104C32 -58 -18 -36 14 0Z"/>', v[1], v[2], v[3])
  end
  p('</g>')

  -- L'anse, la soucoupe, trois macarons
  p('<g fill="none" stroke-linecap="round"><path d="M1118 372C1262 336 1278 566 1070 588" stroke="%s" stroke-width="50"/>', ombre)
  p('<path d="M1118 370C1258 336 1272 560 1072 584" stroke="%s" stroke-width="40"/>', mix(bol, ombre, .8))
  p('<path d="M1130 356C1236 338 1252 470 1180 534" stroke="%s" stroke-width="7" stroke-opacity=".8"/></g>', clair)
  local soucoupe = degrade(DEBOUT, 0, mix(a, "#ffffff", .8), .3, a, 1, mix(a, papier, c.message ~= "" and .82 or .52))
  p('<path d="M366 724H1234C1216 754 1108 772 990 772H610C492 772 384 754 366 724Z" fill="%s"/>', soucoupe)
  p('<rect x="364" y="718" width="872" height="10" rx="5" fill="%s"/>', mix(a, "#ffffff", .62))
  p('<ellipse cx="800" cy="719" rx="214" ry="5" fill="%s" fill-opacity=".6"/><path d="M672 700H928L916 720H684Z" fill="%s"/>', mix(a, noir, .4), ombre)
  macaron(478, 720, 104, couleur((teinteAccent + 49) % 360, satAccent, .86))
  macaron(484, 652, 100, pastel(k.mSecondary or "#fab387"))
  macaron(1118, 720, 104, pastel(k.mTertiary or "#94e2d5"))

  -- Le bol, moucheté, et son reflet
  p('<path d="%s" fill="%s"/><g clip-path="url(#b)">', BOL,
    degrade('x1="0" y1="0" x2="1" y2="0"', 0, ombre, .16, clair, .42, bol, .8, mix(bol, ombre, .72), 1, ombre))
  local hasard = semeur(3)
  local function surLeBol() return 456 + hasard() * 688, 330 + hasard() * 376 end
  points(70, 1.8, sec, ".22", surLeBol)
  points(34, 2.8, sec, ".22", surLeBol)
  points(16, 4, accent, ".25", surLeBol)
  p('<path d="M488 372C494 480 530 590 610 652" fill="none" stroke="#fff" stroke-width="9" stroke-linecap="round" stroke-opacity="%s"/>', jour and ".45" or ".13")
  p('<path d="%s" transform="translate(0 7)" fill="#000" fill-opacity="%s"/></g>', MOUSSE, jour and ".12" or ".26")

  -- La mousse, puis le cacao : au milieu, ou autour de ta photo
  p('<path d="%s" fill="%s"/>', MOUSSE, degrade(DEBOUT, 0, "#fcf7f2", .55, creme, 1, mix(creme, a, .62)))
  p('<path d="M495.5 286C538 268 588 256 637 258" fill="none" stroke="#fff" stroke-width="7" stroke-linecap="round" stroke-opacity=".8"/>')
  for _, x in ipairs({ { 150, 1.4, ".6", 1 }, { 120, 2.1, ".5", .85 }, { 50, 3, ".45", .65 } }) do
    points(x[1], x[2], "#7a4a2e", x[3], function()
      local angle, loin = hasard() * 6.283, math.sqrt(hasard()) * x[4]
      return 810 + loin * 180 * math.cos(angle), 288 + loin * 16 * math.sin(angle)
    end)
  end
  if c.photo then p('<circle cx="800" cy="287" r="33.5" fill="%s"/>', "#7a4a2e") end

  -- L'heure, la date, le message. Entre 580 et 675 : le champ et « Échec de l'authentification », rien d'autre
  local petite = r.VERROU_HORLOGE == "petite"
  local corps = petite and 128 or c.police and 144 or 176
  p('<text x="800" y="%d" font-size="%d" font-weight="%d" letter-spacing="%d" fill="%s">%s:%s</text>', petite and 496 or 516, corps,
    r.VERROU_HORLOGE == "fine" and 600 or 800, c.police and 0 or -4, encre, c.heure, c.minute)
  p('<text x="800" y="558" font-size="23" font-weight="700" fill="%s">%s</text>', jour and encre or sec,
    c.tr(c.jour .. " " .. (c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.jour .. ", " .. c.mois .. " " .. c.t.day))
  if c.message ~= "" then
    local l, taille = enLignes(c.message)
    for i, x in ipairs(l) do
      p('<text x="800" y="%d" font-size="%d" font-weight="700" fill="%s">%s</text>', #l == 1 and 756 or 725 + 20 * i, taille, noir, x)
    end
  end
  p('</svg>')
  return table.concat(s)
end
return M
