-- Écran de verrouillage du thème Synthwave, « le tableau de bord » : on est au volant, face au fond d'écran. Le compte-tours
-- montre les minutes, l'afficheur l'heure ; le mot de passe est sur le volant (le champ est celui de Noctalia, posé dessus par
-- verrou-synthwave.json). Dessin en pixels d'un écran 1600 × 1000 ; il continue sous le bord pour les écrans plus hauts.
local M = { largeur = 1600, hauteur = 840, photo = { x = 464, y = 471, taille = 52 } }

-- Couleurs
local function rvb(c) return tonumber(string.sub(c, 2, 3), 16), tonumber(string.sub(c, 4, 5), 16), tonumber(string.sub(c, 6, 7), 16) end
local function mix(a, b, part)                          -- « part » de a, le reste de b
  local r, v, l = rvb(a)
  local R, V, L = rvb(b)
  local function m(x, y) return math.floor(x * part + y * (1 - part) + .5) end
  return string.format("#%02x%02x%02x", m(r, R), m(v, V), m(l, L))
end
local function clarte(c)
  local r, v, b = rvb(c)
  local function lin(x) x = x / 255 return x <= .04045 and x / 12.92 or ((x + .055) / 1.055) ^ 2.4 end
  return .2126 * lin(r) + .7152 * lin(v) + .0722 * lin(b)
end
local function lire(c, fond, seuil)                     -- la couleur, éclaircie jusqu'à se lire sur ce fond sombre
  for i = 0, 9 do
    local x = mix("#ffffff", c, i / 10)
    if (clarte(x) + .05) / (clarte(fond) + .05) >= seuil then return x end
  end
  return "#ffffff"
end

-- Ton message : une ligne, ou deux plus petites. Il arrive déjà échappé : « &amp; » compte pour une lettre
local function mesurer(s, max)                          -- largeur en lettres moyennes ; et ce qui tient, avec « … »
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
  if message == "" then return {}, 0 end
  if mesurer(message, 72) <= 72 then return { message }, 17 end
  local l = { "" }
  for mot in string.gmatch(message, "%S+") do
    local essai = l[#l] == "" and mot or l[#l] .. " " .. mot
    if #l == 2 or l[#l] == "" or mesurer(essai, 82) <= 82 then l[#l] = essai else table.insert(l, mot) end
  end
  for i, x in ipairs(l) do
    local _, tient = mesurer(x, 82)
    l[i] = tient
  end
  return l, 15
end

-- Un chiffre à sept segments biseautés, 70 × 118 ; les éteints restent à peine visibles, comme sur un vrai afficheur
local ALLUMES = { ["0"] = "1110111", ["1"] = "0010010", ["2"] = "1011101", ["3"] = "1011011", ["4"] = "0111010", ["5"] = "1101011", ["6"] = "1101111", ["7"] = "1010010",
  ["8"] = "1111111", ["9"] = "1111011" }                -- haut, gauche haute, droite haute, milieu, gauche basse, droite basse, bas
local function chiffre(n, x, y, e)
  local l, h, b, g = 70, 118, e / 2, 1.6
  local function H(yy) return string.format("M%.2f %.2fL%.2f %.2fH%.2fL%.2f %.2fL%.2f %.2fH%.2fZ", b + g, yy, e + g, yy - b, l - e - g, l - b - g, yy, l - e - g, yy + b, e + g) end
  local function V(xx, a, z)
    return string.format("M%.2f %.2fL%.2f %.2fV%.2fL%.2f %.2fL%.2f %.2fV%.2fZ", xx, a + g, xx + b, a + b + g, z - b - g, xx, z - g, xx - b, z - b - g, a + b + g)
  end
  local vif, mort = "", ""
  for i, d in ipairs({ H(b), V(b, b, h / 2), V(l - b, b, h / 2), H(h / 2), V(b, h / 2, h - b), V(l - b, h / 2, h - b), H(h - b) }) do
    if string.sub(ALLUMES[n], i, i) == "1" then vif = vif .. d else mort = mort .. d end
  end
  return string.format('<path transform="translate(%d %d)" d="%s"/>', x, y, vif), string.format('<path transform="translate(%d %d)" d="%s"/>', x, y, mort)
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre, doux = k.mSurface or "#241b2f", k.mOnSurface or "#f0e6ff", k.mSurfaceVariant or "#2f2440"
  local noir, blanc = "#000000", "#ffffff"
  local jour = clarte(papier) > clarte(encre)
  -- Derrière la glace il fait toujours nuit : les voyants s'éclaircissent si la palette est sombre sur clair
  local fond = mix(papier, noir, jour and .14 or .26)
  local gauche, phare, accent = lire(k.mSecondary or "#36f9f6", fond, 4.5), lire(k.mTertiary or "#fede5d", fond, 4.5), lire(k.mPrimary or "#ff7edb", fond, 4.5)
  local clair, sec = lire(jour and papier or encre, fond, 7), lire(k.mOnSurfaceVariant or "#b6a3cc", fond, 4.5)
  local mienne = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function arrets(...) local l, t = { ... }, "" for i = 1, #l, 3 do t = t .. string.format('<stop offset="%s" stop-color="%s" stop-opacity="%s"/>', l[i], l[i + 1], l[i + 2]) end return t end
  local function fondu(id, y1, y2, ...) p('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="%d" y2="%d">%s</linearGradient>', id, y1, y2, arrets(...)) end
  local function flou(id, ecart, x, y, l, h) p('<filter id="%s" filterUnits="userSpaceOnUse" x="%d" y="%d" width="%d" height="%d"><feGaussianBlur stdDeviation="%s"/></filter>', id, x, y, l, h, ecart) end

  local CY = 1090                                       -- le milieu du volant et du compte-tours
  local CAPOT = "M8 1000C30 885 96 826 186 802C262 782 306 770 336 722C368 670 384 592 432 554C450 540 472 536 502 536H1098C1128 536 1150 540 1168 554C1216 592 1232 670 1264 722C1294 770 1338 782 1414 802C1504 826 1570 885 1592 1000"
  local bas = jour and .72 or .46

  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 460 1600 840" font-family="%sInter, Noto Sans, sans-serif"><defs>', mienne)
  fondu("planche", 536, 1000, 0, mix(doux, k.mPrimary or accent, .9), 1, .3, papier, 1, 1, mix(papier, noir, bas), 1)
  fondu("glace", 545, 852, 0, fond, 1, 1, mix(papier, noir, jour and .24 or .46), 1)
  fondu("cuir", 510, 1000, 0, mix(papier, blanc, .84), 1, .10, mix(papier, noir, jour and .82 or .7), 1, 1, mix(papier, noir, jour and .5 or .34), 1)
  fondu("coussin", 866, 1000, 0, mix(papier, blanc, .9), 1, .5, mix(papier, noir, jour and .96 or .8), 1, 1, mix(papier, noir, jour and .86 or .52), 1)
  fondu("fin", 1160, 1300, 0, blanc, 1, 1, blanc, 0)
  p('<linearGradient id="neon" gradientUnits="userSpaceOnUse" x1="8" x2="1592" y1="0" y2="0">%s</linearGradient>',
    arrets(0, gauche, 0, .16, gauche, 1, .5, mix(gauche, accent, .5), 1, .84, accent, 1, 1, accent, 0))
  flou("om", 17, 0, 460, 1600, 840) flou("lu", 6, 0, 500, 1600, 520) flou("oc", 9, 200, 840, 1200, 460) flou("ov", 7, 180, 480, 1240, 820) flou("lc", 9, -240, -40, 480, 200)
  p('<mask id="m" maskUnits="userSpaceOnUse" x="0" y="460" width="1600" height="840"><rect y="460" width="1600" height="840" fill="url(#fin)"/></mask></defs><g mask="url(#m)">')

  -- La planche de bord et son néon
  p('<path d="%sV1300H8Z" transform="translate(0 -8)" fill="#000" opacity=".4" filter="url(#om)"/><path d="%sV1300H8Z" fill="url(#planche)"/>', CAPOT, CAPOT)
  p('<g fill="none" stroke="url(#neon)"><path d="%s" stroke-width="5" opacity=".6" filter="url(#lu)"/><path d="%s" stroke-width="2.5"/></g>', CAPOT, CAPOT)

  -- La glace, le compte-tours : une barre par minute
  p('<circle cx="800" cy="%d" r="545" fill="url(#glace)"/>', CY)
  local minutes = tonumber(c.minute) or 0
  local function pol(rayon, i)
    local a = math.rad(-47 + 94 * i / 59)
    return 800 + rayon * math.sin(a), CY - rayon * math.cos(a)
  end
  for i = 0, 59 do
    local long = 13 + 21 * (i / 59) ^ 1.2
    local x1, y1 = pol(520, i)
    local x2, y2 = pol(520 - long, i)
    p('<path d="M%.1f %.1fL%.1f %.1f" stroke="%s" stroke-width="9.6"%s/>', x1, y1, x2, y2, i < 30 and gauche or i < 45 and phare or accent, i < minutes and "" or ' opacity=".15"')
  end
  for _, m in ipairs({ 0, 15, 30, 45, 60 }) do
    local i = math.min(59, m)
    local x, y = pol(520 - 27 - 21 * (i / 59) ^ 1.2, i)
    p('<text x="%.1f" y="%.1f" font-size="14" font-weight="600" text-anchor="middle" fill="%s">%d</text>', x, y + 5, sec, m)
  end

  -- L'heure : sept segments, ou ta police
  local lignes, corps = enLignes(c.message)
  local haut = 682 - #lignes * 16
  local ech = (r.VERROU_HORLOGE == "petite" and .76 or 1) * (1 - .07 * #lignes)
  local vifs, morts = "", ""
  local chiffres = { string.sub(c.heure, 1, 1), string.sub(c.heure, 2, 2), string.sub(c.minute, 1, 1), string.sub(c.minute, 2, 2) }
  for i, x in ipairs({ -190, -96, 26, 120 }) do
    if c.police then
      vifs = vifs .. string.format('<text x="%d" y="108" font-size="140"%s text-anchor="middle">%s</text>', x + 35, r.VERROU_HORLOGE == "fine" and "" or ' font-weight="700"', chiffres[i])
    else
      local vif, mort = chiffre(chiffres[i], x, 0, r.VERROU_HORLOGE == "fine" and 8 or 14.5)
      vifs, morts = vifs .. vif, morts .. mort
    end
  end
  vifs = vifs .. '<rect x="-6.5" y="34" width="13" height="13" rx="2"/><rect x="-6.5" y="75" width="13" height="13" rx="2"/>'
  p('<g transform="translate(800 %.2f) scale(%s) translate(0 59) skewX(%d) translate(0 -59)" fill="%s"><g opacity=".5" filter="url(#lc)">%s</g><g opacity=".08">%s</g>%s</g>',
    haut + (1 - ech) * 59, ech, c.police and 0 or -7, gauche, vifs, morts, vifs)

  -- Le jour, puis ton message
  local jourDate = c.tr((c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.mois .. " " .. c.t.day)
  p('<text x="800" y="%d" font-size="21" font-weight="700" text-anchor="middle" fill="%s"><tspan%s fill="%s">%s</tspan>%s%s</text>', haut + 148, clair,
    c.police and "" or ' font-family="NC Inter Italique, Inter, Noto Sans, sans-serif" font-style="italic"', accent, c.jour,
    c.tr(" ", ", "), jourDate)
  for i, l in ipairs(lignes) do
    p('<text x="800" y="%d" font-size="%d" font-weight="500" text-anchor="middle" fill="%s">%s</text>', haut + 153 + i * (corps == 17 and 25 or 21), corps, clair, l)
  end

  -- Le volant : le coussin et ses branches, puis la couronne
  local COUSSIN = "M596 866H1004Q1023 866 1030 883L1044 916C1130 922 1230 930 1334 970V1030C1230 1060 1130 1070 1060 1150Q1040 1175 1005 1175H595Q560 1175 540 1150C470 1070 370 1060 266 1030V970C370 930 470 922 556 916L570 883Q577 866 596 866Z"
  p('<path d="%s" transform="translate(0 -4)" fill="#000" opacity=".5" filter="url(#oc)"/><path d="%s" fill="url(#coussin)"/><path d="M598 867H1002" stroke="#fff" stroke-opacity=".26" stroke-width="1.6"/>', COUSSIN, COUSSIN)
  p('<g fill="none"><circle cx="800" cy="%d" r="559" stroke="#000" stroke-width="42" opacity=".6" filter="url(#ov)"/><circle cx="800" cy="%d" r="559" stroke="url(#cuir)" stroke-width="42"/>', CY + 5, CY)
  p('<circle cx="800" cy="%d" r="579" stroke="url(#neon)" stroke-width="1.8" opacity=".75"/></g></g></svg>', CY)
  return table.concat(s)
end
return M
