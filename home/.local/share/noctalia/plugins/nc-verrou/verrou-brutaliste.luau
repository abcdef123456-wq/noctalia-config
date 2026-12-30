-- Écran de verrouillage du thème Brut, « la maquette au soleil » : l'heure est un quartier de béton vu du ciel, et le soleil
-- tourne pour de vrai ; ses ombres vont à droite le matin et à gauche le soir. La nuit, les toits passent à l'accent. Rien ne
-- dépend du fond d'écran. Le champ du mot de passe est celui de Noctalia, posé sur la dalle (verrou-brutaliste.json).
local M = { largeur = 1214, hauteur = 794, photo = { x = 572, y = 564, taille = 88 } }

-- Vu du ciel, chaque « # » est un immeuble
local PLANS = {
  ["0"] = { "###", "#.#", "#.#", "#.#", "###" }, ["1"] = { "##.", ".#.", ".#.", ".#.", "###" },
  ["2"] = { "###", "..#", "###", "#..", "###" }, ["3"] = { "###", "..#", ".##", "..#", "###" },
  ["4"] = { "#.#", "#.#", "###", "..#", "..#" }, ["5"] = { "###", "#..", "###", "..#", "###" },
  ["6"] = { "###", "#..", "###", "#.#", "###" }, ["7"] = { "###", "..#", "..#", "..#", "..#" },
  ["8"] = { "###", "#.#", "###", "#.#", "###" }, ["9"] = { "###", "#.#", "###", "..#", "###" },
}

-- Les taches du béton : une petite image étirée (148 × 90, noir plus ou moins transparent). Un filtre feTurbulence donnait le
-- même dessin, mais occupait le processeur une seconde et demie à chaque minute
local TACHES = "data:image/png;base64,"
  .. "iVBORw0KGgoAAAANSUhEUgAAAJQAAABaBAMAAACs8GIjAAAAMFBMVEUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
  .. "AABaPxwLAAAAEHRSTlMADRsoNUJQXWp3hZKfrLrHuUP0hwAAEBZJREFUeNpleE1zJEly3fNEGVEF2iDdo+bQhZGIisjhYXtkxkZVGw9c04H78Rf0D/Qr"
  .. "tTM6SRc2CnPR9IGoiBweGljbrnDPpllXYm2RrkOhh7JVnjIP8Swj/Pl7z4PYAJCk9bAB7PJ/trcWEtezN2bb9f77T9f7HgBttwy/LeH3X93uCrD8baw5"
  .. "F3z93yNL3d8Bez0bAYAWaaUXc8XTfOGPCzn/48qVjvbTA0xHAHi6Yjk+La4246jHERdyfPA7YLF+9A/lcbGYf3h/BgDAfIQsXpW/5bg6t8cFq/70uIA/"
  .. "4Un4EQCtvrsSf5JVmD8c3wNjNf9pBEYjuNnx+LS32QlKzQNxYJZKMjDF4qZQhIADAIAmuFrCQTWDWlM6GAARp27v2bzHCxSAzIiHLNMgJEJegdYkTA3j"
  .. "DvCya66tiv9rrz0YgraAWqNw7eCi/SUwA4R7YS6Bqtc+2saJBH8yYCmDeJhgBXDUVmzKuQBQinBRYYBJVJ19YJshRBBtaoFOezLWHcNt3SRia0XQVpMC"
  .. "OEyRDkYAALbJCA4St67dg9yAGTEoibQGrsgA1yystUk0HabGoX3NAMSdIL7JUw+QqMEZCOx9rIAbgLOuO//m6lcYH9JqxAMuvms/PIk/DOtRy+PnR30Y"
  .. "R8KqSfHitYTouYwgWUUYxjFs/GG5otcYzx8Js+6mDrGakjnJ1j9xDSF6IWrfGWp/Uz9tN/te0EQoTTUbgBAYSsFT1Ca9xVrE0fssiVhinVoF9wl1P3SR"
  .. "JliZXliyFG4SAJVfii0JERY4IKRIl8UQYMNMRCiyeR8hBOJ8lpy1/jgZAEwZDZsIKkDRoAYQO7pr2fcBcMChkEApn/1XF4COO+h7ulqxPYBkPh7ejydm"
  .. "AhdzYBxJjRb+8P5x/tT9GnTxq+PTIlzNx7Dg8XPvD1P/YVYPUPGqqnt6e61h87N5+WUrDvBB4564UH77BvI7xfI36oMOMjA7kd96Hi57VZuVtWquA8O6"
  .. "qK0of+1OXNm+oBlPtyC4qlaXILEJMt39+KZqkurqxYvfmxvOSNym909tabavj8P8YTHK1evjw8Npg6C38aq+x1E+/xHHoibzpSygxgRceP35eHxctMV0"
  .. "BGZeq2cLkC6CB4ha6K6nW8Hpt8KWvbJ5WZvBdehE2R1SC6u6Du0wZZgDwIwCT3ulSJwBctVlxCDR+O4EFdY1ZQsxea8AZAOCllpovXML7d2kRkzJ1WbS"
  .. "tVPsNQfdFxFRNOr1vmc97S9yeNZgKURfVi0ARbq8v98NqVWlZSxqoO2yrXl39l/meDAd9ZvWHy/mD+PFq/H8Q3mPcpLXcG7V6JurXzUJKyxfv5atjFp3"
  .. "w/mDj+EVLf7mkd7+evvKzWY81UybH5abls+kvR2k6h7SZoiwqe+rcNhSageeBlDHPKxrl4UyutQkW39EisSuFGfGSM1ETVrffs0O1WFtJFvop4C1HHr1"
  .. "8HsJUZTd2JSxfzZI3AHDb+GufUgi4TkWOvsdQDJfLLesF+EqzbVZXIldcRmnxwUPPuL4t69XD49yfFp4fuQy6iDjvBjGNM/Hn/64albd+kFpfvb7z/pE"
  .. "8z93m3E1diu9GxcCtafVhfiwfHUsAK2+efXhjzwSjh8eZf9g88V8fhwNT7z4fEd2/E8bzo9zzFSNBOxFEsnlHqHqvmdtwyYvSRWA76m2S5BMFbq73pVQ"
  .. "YUKBffjnf4GD/FZBbmfdoWCBY1ksFnN8+N+wbFn1YehEwrmqARg/DFehVVodd7qwsaOVPzzMF0+pW+8KJKz8w0jyN7Pyp56ozZ9EKzyjKJ3aWJL3kU1q"
  .. "D0Cr3nPvJupKfvh+nVFa62IlNmK9/KGT8J9nleC7N9A9VafCYKsGEFO4JKUE7yHm74bEX7dgA8SNplsULKtPAFSleI74yxnrCPGGcXx4nM/pFezDCDT/"
  .. "1KxMMAfNxyadj0e92K5W56ZPW9D8+OG9AceH40/ZgMDAsZjPCgndFLCbQrdAqUYpBr7MIjKhcPwRoJZEnChsCxS1nLqqVpBAK6ORYocZPHhhI0CFGFM1"
  .. "Ct1veGh/5mFd3aUykbRfb2LOrRYvrFX/Q+XbZmMC3sNtBpRWgxs7pQGclSQlYXK3b1sJ3aRq01kMwTHdmrnYyVNf9LrZrgvQKoAZMCkAnQwlAC5N6m7Q"
  .. "RFXzTx2QXSEiYe2uRYXU1QCjdQHgLiHAUKUHGoApcGQDlI2EQhLAlUTcFV4NJJGECQ5WfLGwFxEixG4TQQzMBIkYroqT17H74UDrYU1MXiYtBYk11qKB"
  .. "i2kQtmlnYD8pYwSo3SFUwyyE7ZudgL2H736jkzWu9cco+yAOey4OUPspk4oX1CCpDkECsWcDYCwkl3EyADMR6WS4nHIPeHHVpuihVpIUy43vsgKHGvdD"
  .. "4r3BkiqmvktqzwaAUuAmXuZ6q8Cskha3FgLA93sA70gB1z1ieTYQm5I6MNmpg9ZKBJFpZ8DyRvggl3WnAGbE063rff7FRklOr4Kqnk0IcLDV02G3+UAd"
  .. "iDFtby2sVd3/cH1aMJNaIf7OfqFdeEFkUAagxAZ8MVg3GDQwvNnKTtrsXsK/7gwAZuBc0v9j7dSeahNDaKcfWZwq/uohEWqJmap+qmrKAEXjWVVGcQDi"
  .. "BgARDADLFMMz2JX8F8tP+fTbwiG1BWFzWzgboLDw7XWd1YGFLns06VRehGsrCBHEhyaq/YJEnLgoAGOCDzEP3VRUh9YAhDXobD6OC1qwhQ1GjKBvN4v6"
  .. "iEX759fzhVzMZTxByWIRlq+vzscRIPbbUcfFeTYQPwLAMmI+CyErNHaJYgGQUrxLd7BmDZIO9987AHQMkKQ36riDZ78fLDY3z0N0+Cm90dpn4mzwklCr"
  .. "cC/bxG1mYxJId11cDZS8W4NY0SSvbJj2IOKvWTdZhlORnJbXM6kA4BWR3WK3TRMoKSlJavWwgwwpJQ6teXXjt9W0iML38t9EoTple2FOeoFCSMy5kRC5"
  .. "StB94SZxzfue5OwNCXsBGj4Ih7decN/Dy/6rDC3VAIQuMerM5AuUdyJUYEFks5Nlau//kEk0Whc9ay9RoS2o23wfbIhNfdfLqZtArSm+mrmeBiiIB6gr"
  .. "g61ri3Be10MftVkXhcGV9wZMJjJBSOB17/mlC2q+pXKYkRhgopQU0x6DCJObEHQqA0CCqexaG9oMt1KSVE4Kg9++zCMAPAOqMwgbvHTiqtNOmqpRQN60"
  .. "5ePOYiQtTUrtuzzdCSCZGCaF++gGJSZ/KSFQZ+X65MZ157qr5VvRXapW//2r21qgEKWYotzXAgWBQAlTzo5mq7U0LKgFPLTmmL1odZu7N+94b/vSVp36"
  .. "9tPHUs/WbobQMTzwSRcEIbQ5VoLD1bprUgBDd6kDz7jtqimVJsRM2aB/2SX33E/VAnEgFomkpx6HsKpWE0qOXHthgvdslG6m3mfGAvKBYrsj2QxRn7VC"
  .. "lQA3b5jSRKL727sXefGSrnEA4G6RGCSxUopvp+ZydgOvQNiIF9DWDHRdJkPAkv89pDQN8qnmdz+caqVr36+neltC3IEA4vCs3iSRKX2cLS+989Kkbes6"
  .. "NLGHagXIc/f37afuZk9++JjvBlCsBvHcTDLtmqDG0WkqgTovEvt/2JeZTqmZOgqbPQgmZmpscEUJNz9j0iJeclmuiaNSeCa/TdWaWhN71tojAp7jW9U8"
  .. "sxuxzeHnAB8EbiSe9NQNKVDN+x/ZcwY6Dqxcb8OkGZiKiLqpIoebPbyPfyo0Y4Cow5CHda2Dk7Qnow6bNcBDfSduJqwisWI/xNMNhgnE4QqT6AS2VmSW"
  .. "W2m0lbtqXO8ChA/EBqHIOHljBgiVAjk55EVIOIS2Z4C2rNYOk7W1zOpu67eHvL/9eVP7OiRtATRvL38OIjjcqQFwY2l1LSolfzGddUYQWybx8vwjL//h"
  .. "e50Bftvd532PXVsrLKLtIewSBV6mk6v5csMtoJRKfeGqNb9jGZitTLnWcq+YhfUB9XCnQK0ApmotoGrRQBLrqQAuYU3Tz9pVOBtAjNBtOKFa4GqAKzAT"
  .. "uTff/eJ1UBjg2hDDSU4xSjzcQK0uoyNsfgDIVSIFgpN7uj2tbqzCq/2V/3IJ25baSmIAQkwJwiZxkLAJGwBC5mYQ1nqbT4eH2ZSz+V87OX9iiQCJxDuA"
  .. "ROu7ph1itZYtCCgkiahRuHruDwbQTcZMDwX//+OAoonOBqDu2rNnw1LaWsNaLSSSyK6ZaXKbDGhuWGjmBoRWXxLvi6uVxlS8tofCANxL+Dh4waUO20ul"
  .. "jZpwbnNotd5RqwaRwLsZHB0LDnegDfGXdO+1dOtiQgygi1ycMuzalvt7CyhkWlq0/VTE7wH4sKmYKQ8sIX20fpuiFzllNvJaWeDycqRGH4GDu9R+va9K"
  .. "/3IvNey1lHi4U0AHKGYghi3j9Nu7TZNUSvxeDXAEsHmp9EJu3AOo2DHcCyuCxfy8M0ynjr3caTjDw7gYr2JYXH333T+tiOdExxH486/lXMfPu4dxJMZT"
  .. "HU/XoxhHc4M+RQDFgCce5yNorhfxbASUwtV8nF98s12sx1HnOI5YHR/yvvyfu3k4NxyLP83tC1EMI2j+Zz7khZw/8tmvbGwYF3wGgK4EczejcF4ex/nx"
  .. "6bNBcfwp73b6JOOwos9Px4cvnFv5CIp1nGfTkS5e0ZV4SIhyBlAMqwWOw9wc9RGLhRx1BLk+jsC4QPj2ZnF8/IVyYTUu5kc7Po7AaNKtH2Qe0gLnZ5DF"
  .. "4jgeRxtDHD8v1BZX8zkKjnY6HFt221fhfMTpM0mIOv5HPpUFN2m+fEN8PAtyDn+y+YWsjg/vx2N5Wh0pzPGyFOG7bVw9uMm5AaDu6vXx2K9+CahCFyl9"
  .. "86o+HocZWKEN90nkvrfJqEGzNfYvOZ5iWh/44ESiAMCQkOJpOheLITIF/vjO1GeJhaC52YCtln1zUwubxBf/X75pyGtv3ERWt+ZGkoqElxnORCRwYi9Z"
  .. "+2nmJNh8D6jfes1o1kNSUxUZHKDuH//ukw9cCwMFiGEjSZXgUgA4iEnctRa1dqZDFN5kspucC4RoG4l9KnAAwiA3Frazdq9dJyQIzP36nb9cnecmTrf5"
  .. "1hF9hspRdFtEUhFKYRNCdHqGA4Du2aeGFZ0cSGRDIaICrPUOAOhyF4K2+x9UJDzP1DMiBTlbivktDEC/zk2CGeA5RFjzdxbVJIEkwqrJaaYVgVPU/f1t"
  .. "nyLCX87mdhzl4rv03ev5h0f8pMOvXx0VAJ/GlKe4WGxxvnvQwYfA9fF2fDza6O9B86c5he/WH/7XI6XVBR9nBIBUQQySSaqpcM+KLyJtzca1eKlGcd96"
  .. "7resgDINCRTh1BqISJ7zTDTwPmRWJLr5nrnJ9M9lv6PLU3DgcCNTEYcaapC2kLGrVZLlFsTqtQcm91ptJilMqnld6u23k/G/3bj36/vcfGWnUdXC5Z1h"
  .. "yQBgdSI+TA6lZhui4OB5XwCoPPc0A6T9w7Atrmb71oiQlc1PXdbE0Np1W6bTRRYM6flHABSbLSU+/I8CGECodeD/CyTsVGkZeHxLAAAAAElFTkSuQmCC"

local function rvb(c)
  local t = {}
  for i = 2, 6, 2 do table.insert(t, tonumber(string.sub(c, i, i + 1), 16) or 0) end
  return t
end
local function meler(a, b, dose)                                  -- « dose » de a, le reste de b
  local x, y = rvb(a), rvb(b)
  local function v(i) return math.floor(x[i] * dose + y[i] * (1 - dose) + .5) end
  return string.format("#%02x%02x%02x", v(1), v(2), v(3))
end
local function clarte(c)
  local somme = .05
  for i, poids in ipairs({ .2126, .7152, .0722 }) do
    local v = rvb(c)[i] / 255
    somme = somme + poids * (v <= .04045 and v / 12.92 or ((v + .055) / 1.055) ^ 2.4)
  end
  return somme
end
local function contraste(a, b) return math.max(clarte(a), clarte(b)) / math.min(clarte(a), clarte(b)) end
local function lisible(c, clair, sol, seuil)                      -- éclaircie jusqu'à se lire sur le sol
  for dose = 1, 0, -.1 do
    if contraste(meler(c, clair, dose), sol) >= seuil then return meler(c, clair, dose) end
  end
  return clair
end

-- string.upper laisse les lettres accentuées des mois
local function majuscules(s) return (string.gsub(string.gsub(string.upper(s), "é", "É"), "û", "Û")) end

-- Ton message, coupé à ce qui tient sur une ligne. Il arrive déjà échappé : « &amp; » compte pour une lettre
local function uneLigne(s, place)
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2 or string.match(l, "^[%u@%%]") and 1.4 or 1)
    if n <= place - 1 then tient = tient .. l end
    i = i + #l
  end
  return n <= place and s or tient .. "…"
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre, accent = k.mSurface or "#282922", k.mOnSurface or "#f2efd8", k.mPrimary or "#d9cf72"
  local clair, fonce = encre, papier
  if clarte(papier) > clarte(encre) then clair, fonce = papier, encre end     -- palette claire : le béton reste sombre
  if r.VERROU_COULEUR ~= "accent" then accent = clair end

  local h = c.t.hour + c.t.min / 60
  local jour = h >= 6 and h < 18
  local sol = meler(clair, fonce, jour and .36 or .12)
  for dose = .34, 0, -.02 do
    if contraste(clair, sol) >= 4.8 then break end
    sol = meler(clair, fonce, dose)
  end
  accent = lisible(accent, clair, sol, jour and 1.8 or 3.2)       -- le jour, seulement les deux-points
  local toit = jour and meler(clair, fonce, .94) or accent
  local mur = jour and meler(clair, fonce, .17) or meler(accent, fonce, .34)
  local point = jour and accent or clair
  local murPoint = meler(point, fonce, .45)

  -- Le plan : des traits de « a », des vides de « b » (en largeur) et « d » (en hauteur) ; « z », la hauteur des immeubles
  local a, b, d, ecart, z = 62, 62, 62, 38, 62
  if r.VERROU_HORLOGE == "petite" then a, b, d, ecart, z = 46, 46, 46, 28, 46
  elseif r.VERROU_HORLOGE == "fine" then a, b, d, z = 34, 118, 104, 50 end
  local GAUCHE, PIED = 111, 436                                   -- le coin bas gauche de l'heure, au sol
  -- Le soleil passe de gauche (matin) à droite (soir) ; la nuit, un projecteur fixe éclaire de gauche
  local p = (h - 12) / 6
  local sx, sy = jour and -p * 1.75 * z or 1.5 * z, jour and z * (1.02 - .35 * p * p) or .75 * z

  local s, ombres, murs, aretes, toits, points = {}, {}, {}, {}, {}, {}
  local function pose(ou, modele, ...) table.insert(ou, string.format(modele, ...)) end
  local function trace(m, ...) pose(s, m, ...) end
  local function ombre(x, y, l, t, dx, dy)                        -- d'un bloc de l × t, étirée de (dx, dy)
    if dx >= 0 then
      pose(ombres, "M%.1f %.1fh%.1fl%.1f %.1fv%.1fh%.1fl%.1f %.1fZ", x, y, l, dx, dy, t, -l, -dx, -dy)
    else
      pose(ombres, "M%.1f %.1fh%.1fv%.1fl%.1f %.1fh%.1fv%.1fZ", x, y, l, t, dx, dy, -l, -t)
    end
  end
  local colonnes, rangees = { 0, a, a + b }, { 0, a, a + d, a + d + a, a + d + a + d }
  local haut = PIED - (3 * a + 2 * d)
  local x = GAUCHE
  for chiffre in string.gmatch(c.heure .. ":" .. c.minute, ".") do
    if chiffre == ":" then
      local cote = .72 * a
      for _, j in ipairs({ 2, 4 }) do
        local px, py = x + .14 * a, haut + rangees[j] + (d - cote) / 2
        ombre(px, py, cote, cote, sx / 2, sy / 2)
        pose(points, '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/><rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>',
          px, py + cote - z / 2, cote, z / 2, murPoint, px, py - z / 2, cote, cote, point)
      end
      x = x + a + ecart
    else
      local plan = PLANS[chiffre]
      local fin = chiffre == "1" and a ~= b                       -- traits fins : un seul montant, sans pied épais
      if fin then plan = { "#", "#", "#", "#", "#" } end
      for j, ligne in ipairs(plan) do
        for i = 1, 3 do
          if string.sub(ligne, i, i) == "#" then
            local l, t = i == 2 and b or a, j % 2 == 0 and d or a
            local cx, cy = x + colonnes[i], haut + rangees[j]
            ombre(cx, cy, l, t, sx, sy)
            pose(toits, "M%.1f %.1fh%.1fv%.1fh%.1fZ", cx, cy - z, l, t, -l)
            if string.sub(plan[j + 1] or "", i, i) ~= "#" then
              pose(murs, "M%.1f %.1fh%.1fv%.1fh%.1fZ", cx, cy + t - z, l, z, -l)
              pose(aretes, "M%.1f %.1fh%.1fv1.6h%.1fZ", cx, cy + t - z - 1.2, l, -l)
            end
          end
        end
      end
      x = x + (fin and a or a + b + a) + ecart
    end
  end

  trace('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 1214 794" font-family="%sNC Brut Etroit, Archivo, Inter, sans-serif">', c.police and "'" .. c.police .. "', " or "")
  trace('<defs><clipPath id="dalle"><path d="M0 0h1180v720H0Z"/></clipPath></defs>')

  -- La dalle : son ombre sur le mur, sa tranche, le béton, ses joints et ses trous de banche
  trace('<path d="M34 44h1180v750H34Z" fill="#000" fill-opacity=".45"/><path d="M0 719h1180v31H0Z" fill="%s"/><path d="M0 0h1180v720H0Z" fill="%s"/>', meler(sol, "#000000", .55), sol)
  trace('<image width="1180" height="720" preserveAspectRatio="none" opacity="%s" xlink:href="%s"/>', jour and ".28" or ".42", TACHES)
  trace('<path d="M295 0h1.4v720h-1.4ZM590 0h1.4v720h-1.4ZM885 0h1.4v720h-1.4ZM0 240h1180v1.4H0ZM0 480h1180v1.4H0Z" fill="#000" fill-opacity=".3"/>')
  trace('<path d="M296.400 0h1v720h-1ZM591.400 0h1v720h-1ZM886.400 0h1v720h-1ZM0 241.400h1180v1H0ZM0 481.400h1180v1H0Z" fill="#fff" fill-opacity=".1"/>')
  for i = 0, 3 do
    for _, u in ipairs({ .1, .9 }) do
      for _, y in ipairs({ 30, 510, 690 }) do
        trace('<circle cx="%.1f" cy="%d" r="3.6" fill="#fff" fill-opacity=".35"/><circle cx="%.1f" cy="%d" r="3.6" fill="%s" fill-opacity=".85"/>', (i + u) * 295, y + 1, (i + u) * 295, y, fonce)
      end
    end
  end

  -- La dalle noire du mot de passe, à la couleur du papier : l'erreur de Noctalia s'y lit
  local socle = { { 697, 552, 372, 136 } }
  if c.photo then table.insert(socle, { 562, 554, 108, 122 }) end
  for _, q in ipairs(socle) do ombre(q[1], q[2] + 14, q[3], q[4] - 14, sx / 4, sy / 4) end
  trace('<g clip-path="url(#dalle)"><path d="%s" fill="#000" fill-opacity="%s"/></g>', table.concat(ombres), jour and ".62" or ".78")
  for _, q in ipairs(socle) do
    local bas = q[2] + q[4] - 14
    trace('<path d="M%d %dh%dv14h%dZ" fill="%s"/><path d="M%d %dh%dv%dh%dZ" fill="%s"/><path d="M%d %dh%dv1.2h%dZ" fill="#fff" fill-opacity=".28"/>', q[1], bas, q[3], -q[3], meler(papier, "#000000", .6),
      q[1], q[2], q[3], q[4] - 14, -q[3], papier, q[1], bas - 1, q[3], -q[3])
  end

  -- Les immeubles
  trace('<path d="%s" fill="%s"/><path d="%s" fill="%s"/>', table.concat(murs), mur, table.concat(toits), toit)
  trace('<path d="%s" fill="#fff" fill-opacity="%s"/>%s', table.concat(aretes), jour and ".7" or ".35", table.concat(points))

  -- La date, peinte au sol, et ton message au-dessus
  local taille = c.police and .85 or 1                            -- une autre police peut être plus large
  trace('<g fill="%s"><text x="109" y="614" font-size="%.1f" font-weight="900" letter-spacing="-1" font-family="%sNC Brut, Archivo Black, Archivo, Inter, sans-serif">%s</text>', clair, 54 * taille, c.police and "'" .. c.police .. "', " or "", majuscules(c.jour))
  trace('<text x="110" y="662" font-size="%.1f" font-weight="800" letter-spacing="-.5">%s</text>', 38 * taille,
    majuscules(c.tr((c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.mois .. " " .. c.t.day)))
  if c.message ~= "" then trace('<text x="111" y="541" font-size="%.1f" font-weight="800">%s</text>', 24 * taille, uneLigne(c.message, 82)) end
  table.insert(s, "</g></svg>")
  return table.concat(s)
end
return M
