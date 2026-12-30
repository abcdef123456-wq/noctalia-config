-- Écran de verrouillage du thème Nord : le soleil de minuit, vingt-quatre poses sur un même tirage. Un disque par heure : plein
-- quand elle est passée, vide quand elle est à venir ; le grand soleil est à l'heure qu'il est. Le mot de passe se tape dans
-- l'eau libre. L'image commence à 150, 138 de la maquette ; tout est placé dans le cadre, à 40, 32 de l'image.
local L, H, HORIZON = 1220, 640, 412
local M = { largeur = 1300, hauteur = 736, photo = { x = 842, y = 556, taille = 72 } }

local function part(c, i) return tonumber(string.sub(c, 2 * i, 2 * i + 1), 16) end
local function melange(a, b, dose)                      -- dose : celle de a
  local c = "#"
  for i = 1, 3 do c = c .. string.format("%02x", math.floor(part(a, i) * dose + part(b, i) * (1 - dose) + .5)) end
  return c
end
local function clarte(c)
  local s = 0
  for i, poids in ipairs({ .2126, .7152, .0722 }) do
    local v = part(c, i) / 255
    s = s + poids * (v <= .04045 and v / 12.92 or ((v + .055) / 1.055) ^ 2.4)
  end
  return s + .05
end
-- Noctalia écrit « Échec de l'authentification » au-dessus du champ, avec sa couleur d'erreur : celle de Nord n'a que 3:1 sur le
-- papier. La mer est assez sombre pour 4,5:1
local function eauProfonde(papier, erreur)
  for dose = 1, 0, -.05 do
    local eau = melange(papier, "#000000", dose)
    if clarte(erreur) / clarte(eau) >= 4.5 then return eau end
  end
  return "#000000"
end
local function hasard(graine) return function() graine = graine * 16807 % 2147483647 return graine / 2147483647 end end
local function ligne(points)
  local t = {}
  for i, q in ipairs(points) do t[i] = string.format("%.1f %.1f", q[1], q[2]) end
  return "M" .. table.concat(t, "L")
end

-- Crête gauche, arête du milieu, crête droite d'un sommet (les mêmes que SommetsNord.js) : parts de largeur et de hauteur
local SOMMETS = {
  { g = { .07,.09, .13,.13, .24,.30, .31,.34, .45,.53, .56,.60, .75,.82, 1,1 }, m = { .03,.10, -.06,.22, .05,.36, -.08,.52, .06,.70, -.05,.86, .02,1 }, d = { .06,.12, .16,.20, .22,.33, .36,.44, .44,.58, .62,.70, .72,.84, 1,1 }, neige = .46 },
  { g = { .10,.05, .20,.16, .27,.18, .42,.42, .58,.52, .72,.74, 1,1 }, m = { .05,.14, .14,.30, .02,.46, .12,.64, -.02,.82, .05,1 }, d = { .12,.03, .20,.10, .30,.30, .45,.38, .60,.62, .78,.76, 1,1 }, neige = .40 },
  { g = { .05,.10, .14,.22, .20,.24, .33,.46, .50,.58, .64,.78, .82,.86, 1,1 }, m = { -.03,.14, .07,.28, -.05,.44, .08,.60, -.04,.80, .03,1 }, d = { .09,.08, .17,.24, .28,.30, .38,.50, .56,.60, .70,.80, 1,1 }, neige = .50 },
  { g = { .12,.12, .22,.17, .36,.40, .52,.48, .70,.72, 1,1 }, m = { .02,.16, .12,.34, .0,.50, .10,.72, .0,1 }, d = { .06,.14, .18,.22, .26,.40, .44,.50, .60,.72, .80,.82, 1,1 }, neige = .42 },
  { g = { .08,.07, .15,.20, .29,.28, .38,.48, .55,.56, .68,.76, 1,1 }, m = { .04,.12, -.07,.26, .06,.42, -.05,.58, .05,.78, -.03,1 }, d = { .10,.10, .20,.14, .30,.36, .46,.44, .55,.62, .76,.74, 1,1 }, neige = .48 },
}
local function crete(valeurs, sens)
  local t = { { 0, 0 } }
  for i = 1, #valeurs, 2 do table.insert(t, { valeurs[i] * sens, valeurs[i + 1] }) end
  return t
end
local function sommet(n, x, h, l, teintes, graine)
  local S, tirage = SOMMETS[n], hasard(graine)
  local g, m, d, s = crete(S.g, -1), crete(S.m, 1), crete(S.d, 1), {}
  local function pose(points)
    local t = {}
    for i, q in ipairs(points) do t[i] = { x + q[1] * l, HORIZON - h * (1 - q[2]) } end
    return t
  end
  local function facettes(a, b, cote)
    local i, j = 1, 1
    while i < #a or j < #b do
      local t
      if j >= #b or (i < #a and a[i + 1][2] <= b[j + 1][2]) then t = { a[i], a[i + 1], b[j] } i = i + 1 else t = { a[i], b[j + 1], b[j] } j = j + 1 end
      local enneige = (t[1][2] + t[2][2] + t[3][2]) / 3 < S.neige - .1 + (tirage() - .5) * .1
      local c = enneige and melange(teintes.neige[cote], teintes.neige[cote + 2], .45 + tirage() * .55) or melange(teintes.roche[cote], teintes.roche[cote + 2], tirage())
      table.insert(s, string.format('<path d="%sZ" fill="%s" stroke="%s" stroke-width=".7" stroke-linejoin="round"/>', ligne(pose(t)), c, c))
    end
  end
  facettes(m, g, 1)
  facettes(m, d, 2)
  local bord = {}
  for i = #g, 1, -1 do table.insert(bord, g[i]) end
  for i = 2, #d do table.insert(bord, d[i]) end
  table.insert(s, string.format('<path d="%s" fill="none" stroke="%s" stroke-width="1.2" stroke-linejoin="round"/>', ligne(pose(bord)), teintes.bord))
  return table.concat(s)
end

local GLACES = { { -62,3, -40,-8, 4,-12, 48,-9, 66,-1, 40,8, -14,11 }, { -56,-1, -22,-10, 26,-9, 58,-3, 52,5, 6,12, -38,9 } }
local function glace(x, y, taille, n, sens, k)
  local v, points, s = GLACES[n], {}, {}
  for i = 1, #v, 2 do table.insert(points, { v[i], v[i + 1] }) end
  for i, a in ipairs(points) do
    local b = points[i % #points + 1]
    if b[1] < a[1] then
      local c = melange(k.accent, k.papier, i % 2 == 0 and .5 or .66)
      table.insert(s, string.format('<path d="%sZ" fill="%s" stroke="%s" stroke-width=".5"/>', ligne({ a, b, { b[1], b[2] + 6 }, { a[1], a[2] + 6 } }), c, c))
    end
  end
  return string.format('<g transform="translate(%d %d) scale(%g %g)">%s<path d="%sZ" fill="%s"/><rect x="-44" y="22" width="80" height="1.6" fill="%s" opacity=".35"/><rect x="-20" y="27" width="46" height="1.4" fill="%s" opacity=".2"/></g>',
    x, y, taille * sens, taille, table.concat(s), ligne(points), melange(k.encre, k.accent, .5), k.accent, k.accent)
end

-- Ton message, sur une ligne au bas du cadre. Il arrive déjà échappé : « &amp; » compte pour une lettre
local function mesurer(s, place)                       -- largeur en lettres (chinois, emoji : 2) ; et ce qui tient, avec « … »
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2 or 1)
    if n <= place - 1 then tient = tient .. l end
    i = i + #l
  end
  return n, n <= place and s or tient .. "…"
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local surface, erreur = k.mSurface or "#2e3440", k.mError or "#bf616a"
  local papier, encre, sec = surface, k.mOnSurface or "#eceff4", k.mOnSurfaceVariant or "#d8dee9"
  local clair = clarte(papier) > clarte(encre)
  if clair then papier, encre = melange(encre, papier, .88), papier sec = melange(encre, papier, .8) end       -- le soleil de minuit se voit au crépuscule
  local accent, second = k.mPrimary or "#8fbcbb", k.mSecondary or "#88c0d0"
  if clair then accent, second = melange(encre, accent, .45), melange(encre, second, .45) end
  local filet = clair and melange(encre, papier, .22) or k.mOutline or "#505a70"
  local t = { papier = papier, encre = encre, accent = accent }
  local lueur = melange(second, accent, .6)
  local horizon, mer = melange(lueur, papier, .43), eauProfonde(melange(papier, "#000000", .78), erreur)
  local h = c.t.hour + c.t.min / 60
  local function course(x) return 62 + (L - 124) * x / 24, HORIZON - 68 - 228 * (1 - math.cos(2 * math.pi * x / 24)) / 2 end
  local police = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function cadre(bas)
    local b, d = 20, bas or 0
    return ligne({ { 0, b + 3 + d }, { b, 3 + d }, { b * 1.65, 6 + d }, { b * 2.85, d - 3 }, { b * 4.25, 5 + d }, { b * 5.2, 3 + d }, { L - b, 3 + d }, { L, b + 3 + d }, { L, H - b + d }, { L - b, H + d }, { b, H + d }, { 0, H - b + d } }) .. "Z"
  end
  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="-40 -32 1300 736" text-anchor="middle" font-family="%sNC Fjord, IBM Plex Sans, Noto Sans, sans-serif">', police)
  p('<defs><linearGradient id="c" x1="0" y1="0" x2="0" y2="1"><stop stop-color="%s"/><stop offset=".4" stop-color="%s"/><stop offset=".8" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>', papier,
    melange(lueur, papier, .06), melange(lueur, papier, .27), horizon)
  p('<linearGradient id="m" x1="0" y1="0" x2="0" y2="1"><stop stop-color="%s"/><stop offset=".26" stop-color="%s"/></linearGradient>', melange(lueur, mer, .30), mer)
  p('<clipPath id="k"><path d="%s"/></clipPath><filter id="o" x="-10%%" y="-10%%" width="120%%" height="125%%"><feGaussianBlur stdDeviation="15"/></filter></defs>', cadre())
  p('<path d="%s" fill="#000" opacity=".5" filter="url(#o)"/><g clip-path="url(#k)"><rect y="-4" width="%d" height="%d" fill="url(#c)"/><rect y="%d" width="%d" height="%d" fill="url(#m)"/>', cadre(14), L, HORIZON + 4, HORIZON, L, H - HORIZON)

  -- Côtes basses, toujours sous la course du soleil
  local loin = melange(lueur, papier, .26)
  p('<path d="M-2 412V380L60 370L110 382L190 374L260 390L330 386L420 403L500 412Z" fill="%s"/><path d="M1222 412V378L1170 370L1110 384L1040 376L960 392L890 388L800 404L730 412Z" fill="%s"/>', loin, loin)
  local neige = melange(sec, second, .6)
  local teintes = { neige = { melange(neige, papier, .66), melange(neige, papier, .36), melange(neige, papier, .52), melange(neige, papier, .28) }, bord = melange(neige, papier, .5),
    roche = { melange(filet, papier, .95), melange(filet, papier, .42), melange(filet, papier, .68), melange(filet, papier, .18) } }
  for i, q in ipairs({ { 4, 250, 24, 64 }, { 2, 182, 36, 74 }, { 3, 34, 46, 92 }, { 1, 108, 52, 84 }, { 2, L - 262, 22, 62 }, { 5, L - 44, 50, 90 }, { 4, L - 196, 32, 72 }, { 3, L - 120, 44, 84 } }) do
    table.insert(s, sommet(q[1], q[2], q[3], q[4], teintes, 31 + i * 7))
  end

  -- La course : un disque plein par heure passée, un cercle par heure à venir
  local arc = {}
  for i = 0, 96 do arc[i + 1] = { course(i / 4) } end
  p('<path d="%s" fill="none" stroke="%s" opacity=".28"/>', ligne(arc), sec)
  for i = 0, 24 do
    local passee = i <= h
    local x, y = course(i)
    if math.abs(i - h) >= .92 then
      p('<circle cx="%.1f" cy="%.1f" r="%s" fill="%s" stroke="%s" stroke-width="1.5"/>', x, y, i % 6 == 0 and "10.5" or passee and "8.5" or "8", passee and melange(accent, encre, .72) or melange(papier, accent, .86),
        melange(accent, papier, passee and 1 or .72))
    end
  end
  for _, q in ipairs({ { 6, -22, "end", c.tr("6 h", "6 am") }, { 18, 22, "start", c.tr("18 h", "6 pm") } }) do
    local x, y = course(q[1])
    if math.abs(h - q[1]) > 1.7 then p('<text x="%.1f" y="%.1f" font-size="14" text-anchor="%s" fill="%s">%s</text>', x + q[2], y + 5, q[3], encre, q[4]) end
  end
  local x, y = course(h)
  p('<g fill="%s"><circle cx="%.1f" cy="%.1f" r="62" opacity=".07"/><circle cx="%.1f" cy="%.1f" r="44" opacity=".13"/><circle cx="%.1f" cy="%.1f" r="29"/></g>', encre, x, y, x, y, x, y)
  for i, q in ipairs({ { 3, 54, .95 }, { 11, 40, .8 }, { 20, 58, .6 }, { 30, 30, .6 }, { 41, 46, .42 }, { 54, 24, .38 }, { 68, 36, .26 }, { 84, 18, .2 } }) do      -- son chemin de lumière sur l'eau
    if q[1] < 50 or math.abs(x - 610) > 250 then p('<rect x="%.1f" y="%d" width="%d" height="%.1f" rx="1.5" fill="%s" opacity="%g"/>', x - q[2] + (i % 2 == 0 and 7 or -5), HORIZON + q[1], q[2] * 2, 2.5 + q[1] / 40, melange(encre, accent, .55), q[3]) end          -- jamais sous le message d'échec
  end
  p('<rect y="411.5" width="%d" height="1" fill="%s" opacity=".6"/>', L, melange(encre, accent, .4))
  for _, q in ipairs({ { 176, 462, .5, 2, 1 }, { 300, 506, .8, 1, 1 }, { 112, 552, 1.35, 1, -1 }, { 1010, 466, .46, 1, 1 }, { 1118, 520, .95, 2, 1 }, { 932, 548, .7, 2, -1 } }) do table.insert(s, glace(q[1], q[2], q[3], q[4], q[5], t)) end

  -- L'heure et la date
  local taille = r.VERROU_HORLOGE == "petite" and 112 or c.police and 136 or 158
  p('<text x="610" y="%.1f" font-size="%d" letter-spacing="-3" fill="%s" font-family="%sNC Fjord Fine, IBM Plex Sans, Noto Sans, sans-serif">%s:%s</text>', 342 - (158 - taille) * .3, taille, encre, police, c.heure, c.minute)
  p('<text x="610" y="384" font-size="21" font-weight="600" fill="%s">%s %s</text>', encre, c.jour, (c.t.day == 1 and c.tr("1er", "1") or c.t.day) .. " " .. c.mois)

  -- La place du mot de passe, entre les glaces ; l'échec s'écrit au-dessus, sur l'eau
  p('<path d="M430 539L444 525H776L790 539V581L776 595H444L430 581Z" fill="%s" stroke="%s" stroke-width="1.5"/>', surface, melange(accent, papier, .6))
  if c.photo then p('<circle cx="838" cy="560" r="40" fill="%s" stroke="%s" stroke-width="1.5"/>', papier, melange(accent, papier, .6)) end
  if c.message ~= "" then
    local n, tient = mesurer(c.message, c.police and 96 or 124)
    p('<text x="610" y="622" font-size="%d" fill="%s">%s</text>', n > 90 and 16 or 19, encre, tient)
  end
  p('</g><path d="%s" fill="none" stroke="%s" stroke-width="1.5"/></svg>', cadre(), melange(sec, papier, .45))
  return table.concat(s)
end
return M
