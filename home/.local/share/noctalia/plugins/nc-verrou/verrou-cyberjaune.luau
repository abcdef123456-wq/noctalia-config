-- Verrou du thème Cyberjaune, « Scellé » : deux portes fermées, les heures sur l'une, les minutes sur l'autre ; le mot de passe
-- est le scellé posé à cheval sur les deux. Appelé par heure.luau (verrouDuTheme) ; places : verrou-cyberjaune.json
-- Le cadre commence à 240, 150 dans l'écran de 1600 × 1000 : les marges laissent la place des ombres
local M = { largeur = 1120, hauteur = 680, photo = { x = 938, y = 428, taille = 66 } }

-- Mois abrégés et largeur de chacun en NC Rajdhani de 50 : le numéro de semaine se pose juste après
local MOIS = {
  fr = { { "JAN", 83 }, { "FÉV", 73 }, { "MAR", 92 }, { "AVR", 81 }, { "MAI", 78 }, { "JUIN", 97 }, { "JUIL", 90 }, { "AOÛT", 106 },
    { "SEP", 77 }, { "OCT", 77 }, { "NOV", 83 }, { "DÉC", 79 } },
  en = { { "JAN", 83 }, { "FEB", 74 }, { "MAR", 92 }, { "APR", 82 }, { "MAY", 90 }, { "JUN", 83 }, { "JUL", 77 }, { "AUG", 83 },
    { "SEP", 77 }, { "OCT", 77 }, { "NOV", 83 }, { "DEC", 79 } },
}

-- Plaque aux coins coupés : haut gauche, haut droit, bas droit, bas gauche
local function plaque(x, y, l, h, a, b, c, d)
  return string.format("M%g %gH%gL%g %gV%gL%g %gH%gL%g %gV%gZ", x + a, y, x + l - b, x + l, y + b, y + h - c, x + l - c, y + h,
    x + d, x, y + h - d, y + a)
end

-- Ton message sur trois lignes au plus, sous les heures ; une entité (&amp;) compte pour une lettre, un accent aussi
local function lignes(message, large)
  local sortie, ligne, longueur = {}, "", 0
  for mot in string.gmatch(message, "%S+") do
    local n = #string.gsub(string.gsub(mot, "&#?%w+;", "x"), "[\128-\191]", "")
    if longueur > 0 and longueur + 1 + n > large then
      table.insert(sortie, ligne)
      ligne, longueur = "", 0
    end
    ligne = ligne .. (longueur > 0 and " " or "") .. mot
    longueur = longueur + n + (longueur > 0 and 1 or 0)
  end
  table.insert(sortie, ligne)
  if #sortie > 3 then sortie[3] = sortie[3] .. " …" end
  return sortie
end

function M.svg(c)
  local k = c.couleurs
  local papier, encre, sec = k.mSurface or "#15150e", k.mOnSurface or "#fff5ca", k.mOnSurfaceVariant or "#cec39a"
  local accent, sur, filet = k.mPrimary or "#fbe14b", k.mOnPrimary or "#15150e", k.mOutline or "#71612b"
  local s = {}
  local function trace(chemin, reste) table.insert(s, '<path d="' .. chemin .. '" ' .. reste .. "/>") end
  local function rect(x, y, l, h, couleur) trace(string.format("M%g %gh%gv%gh%gZ", x, y, l, h, -l), 'fill="' .. couleur .. '"') end
  local function texte(x, y, taille, couleur, t, reste)
    table.insert(s, string.format('<text x="%g" y="%g" font-size="%g" fill="%s" %s>%s</text>', x, y, taille, couleur, reste or "", t))
  end
  local milieu = 'text-anchor="middle"'
  local cadre = string.format('fill="%s" stroke="%s" stroke-width="2"', papier, filet)

  -- Chiffres : VERROU_HORLOGE (grande, fine, petite), VERROU_COULEUR, VERROU_POLICE (souvent plus large : réduite)
  local chiffres = c.reglages.VERROU_COULEUR == "blanc" and encre or c.accentTexte or accent
  local taille = (c.police and 250 or 330) * (c.reglages.VERROU_HORLOGE == "petite" and 0.66 or 1)
  local trait = milieu .. ' letter-spacing="-.02em"' .. (c.police and string.format(" font-family=\"'%s', sans-serif\"", c.police) or "")
  if c.reglages.VERROU_HORLOGE == "fine" then trait = trait .. string.format(' stroke="%s" stroke-width="%g"', papier, taille * 0.045) end

  -- ── Les deux portes, sur une seule ombre (un flou coûte plus que tout le reste) ──
  trace(plaque(90, 50, 940, 480, 0, 40, 0, 40), 'fill="' .. papier .. '" filter="url(#ombre)"')
  trace(plaque(90, 50, 440, 480, 0, 0, 0, 40), cadre)
  trace(plaque(590, 50, 440, 480, 0, 40, 0, 0), cadre)
  for i, x in ipairs({ 90, 590 }) do
    local barres, contenu = x + (i == 1 and 380 or 28), x + (i == 1 and 26 or 92)
    rect(barres + 6, 50, 9, 480, sec)
    rect(barres + 24, 50, 9, 480, sec)
    for _, y in ipairs({ 68, 478 }) do
      trace(plaque(barres - 3, y, 40, 28, 6, 6, 6, 6), string.format('fill="%s" stroke="%s" stroke-width="3"', papier, sec))
    end
    rect(contenu, 136, 322, 3, filet)
    texte(contenu + (i == 1 and 164 or 158), 296 + taille * 0.3215, taille, chiffres, i == 1 and c.heure or c.minute, trait)
  end
  texte(116, 116, 50, encre, string.upper(string.sub(c.jour, 1, 3)) .. " " .. c.t.day)
  local mois = c.tr(MOIS.fr, MOIS.en)[c.t.month]
  local semaine = c.tr("S", "W") .. string.format("%02d", c.semaine)
  local x, large = 682 + mois[2] + 7, c.tr(98, 112)
  texte(682, 116, 50, encre, mois[1])
  trace(string.format("M%g 78h%gv50h%gZ", x + 2, large - 4, 4 - large), string.format('fill="none" stroke="%s" stroke-width="4"', encre))
  texte(x + large / 2, 118, 50, encre, semaine, milieu)
  if c.message ~= "" then
    for i, ligne in ipairs(lignes(c.message, 28)) do
      if i <= 3 then texte(116, 426 + 24 * i, 19, sec, ligne, 'font-family="NC Tech Mono, monospace" font-weight="400" clip-path="url(#porte)"') end
    end
  end

  -- ── Entre les portes, puis le scellé (la fente du mot de passe est le champ de Noctalia) ──
  rect(530, 50, 60, 480, papier)
  rect(550, 50, 20, 480, "url(#hachures)")
  trace(plaque(320, 506, 480, 88, 0, 18, 0, 18), 'fill="' .. accent .. '" filter="url(#ombre2)"')
  trace(plaque(326, 512, 468, 76, 0, 15, 0, 15), 'fill="none" stroke="' .. sur .. '" stroke-width="2"')
  for _, trou in ipairs({ 354, 766 }) do
    table.insert(s, string.format('<circle cx="%d" cy="550" r="9" fill="%s"/>', trou, papier))
  end
  texte(405, 559, 29, sur, "CODE", milieu)

  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1120 680" font-family="NC Rajdhani, Rajdhani, sans-serif" font-weight="700"><defs>'
    .. '<pattern id="hachures" width="30" height="30" patternUnits="userSpaceOnUse" patternTransform="translate(530 50) rotate(45)">'
    .. '<rect width="15" height="30" fill="' .. accent .. '"/></pattern>'
    .. '<filter id="ombre" color-interpolation-filters="sRGB" x="-10%" y="-10%" width="120%" height="135%"><feDropShadow dx="0" dy="18" stdDeviation="26" flood-opacity=".53"/></filter>'
    .. '<filter id="ombre2" color-interpolation-filters="sRGB" x="-10%" y="-40%" width="120%" height="200%"><feDropShadow dx="0" dy="8" stdDeviation="12" flood-opacity=".53"/></filter>'
    .. '<clipPath id="porte"><path d="M116 426h322v90h-322Z"/></clipPath>'
    .. "</defs>" .. table.concat(s) .. "</svg>"
end
return M
