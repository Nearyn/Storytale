-- Storytale - Storytale_Core.lua
-- Affichage : la roue de choix, le popup de texte, les themes, les polices, les boutons de
-- recompense, la compatibilite DialogueUI / Spoken et le panneau d'options.
-- La logique des evenements (PNJ, quetes, livres, touches) est dans Storytale.lua.

local L = DWE.L
local ADDON_PATH = "Interface\\AddOns\\Storytale\\"

--------------------------------------------------------------------------------
-- Mesure de performance (/dwe perf) : temps passe dans chaque partie de l'addon
--------------------------------------------------------------------------------
DWE.perf = { on = false, t = {}, n = {} }

-- Identifiant du PNJ a qui l'on parle, ou nil. Dans un donjon le jeu peut le rendre "secret" :
-- illisible et impossible a comparer (erreur vue le 30/11, ecran de quete en donjon).
function DWE.NpcGUID()
    if not UnitGUID then return nil end
    local ok, g = pcall(UnitGUID, "npc")
    if not ok or g == nil or (issecretvalue and issecretvalue(g)) then return nil end
    return g
end

--------------------------------------------------------------------------------
-- Erreurs (/storytale errors) : une erreur Lua dans un code qui tourne en continu (a chaque image)
-- peut passer inapercue et s'accumuler (memoire, ralentissements). Les fonctions surveillees
-- (DWE.Guard) gardent une trace de chaque erreur : combien de fois, ou, quand. La premiere de
-- chaque sorte est aussi montree au gestionnaire d'erreurs du jeu (et a BugSack s'il est la).
-- Une partie qui echoue en boucle (plus de 30 fois en 5 s) est coupee jusqu'au /reload.
--------------------------------------------------------------------------------
DWE.errors = { byKey = {}, order = {}, total = 0, off = {}, notified = false }
function DWE.ReportError(where, err)
    local E = DWE.errors
    local msg = tostring(err)
    local key = where .. "|" .. msg
    local e = E.byKey[key]
    local now = GetTime and GetTime() or 0
    if not e then
        e = { where = where, msg = msg, count = 0, first = now }
        E.byKey[key] = e
        E.order[#E.order + 1] = e
        local handler = geterrorhandler and geterrorhandler()
        if handler then pcall(handler, "Storytale (" .. where .. "): " .. msg) end
    end
    e.count, e.last = e.count + 1, now
    E.total = E.total + 1
    if not E.notified then
        E.notified = true
        print("|cff33ff99Storytale|r: " .. (L.ERR_NOTICE or "an error occurred. Type /storytale errors for details."))
    end
    -- Rafale : partie coupee (seulement pour ce qui tourne en continu, pas les evenements).
    local burst = E.burst or {}
    E.burst = burst
    local b = burst[where]
    if not b or now - b.t > 5 then b = { t = now, n = 0 }; burst[where] = b end
    b.n = b.n + 1
    return b.n
end
function DWE.Guard(where, fn, canStop)
    if type(fn) ~= "function" then return fn end
    return function(...)
        if DWE.errors.off[where] then return end
        local ok, err = pcall(fn, ...)
        if not ok then
            local n = DWE.ReportError(where, err)
            if canStop and n > 30 and not DWE.errors.off[where] then
                DWE.errors.off[where] = true
                print("|cff33ff99Storytale|r: " .. string.format(L.ERR_LOOP or "%s keeps failing and was stopped until /reload.", where))
            end
        end
    end
end
-- Surveille les scripts d'une fenetre (OnUpdate : coupe si erreur en boucle ; OnEvent : jamais).
function DWE.GuardScripts(frame, name)
    if type(frame) ~= "table" or not frame.GetScript then return end
    for _, s in ipairs({ "OnUpdate", "OnEvent" }) do
        local fn = frame:GetScript(s)
        if fn and not (frame.dweGuarded and frame.dweGuarded[s]) then
            frame.dweGuarded = frame.dweGuarded or {}
            frame.dweGuarded[s] = true
            local g, key = DWE.Guard(name .. ":" .. s, fn, s == "OnUpdate"), name .. ":" .. s
            -- Mesure aussi ces scripts pendant /storytale perf (temps par seconde, appels).
            frame:SetScript(s, function(...)
                local perf = DWE.perf
                if not (perf and perf.on and debugprofilestop) then return g(...) end
                local t0 = debugprofilestop()
                g(...)
                local dt = debugprofilestop() - t0
                -- Evenements : detail par evenement (lequel coute a l'ouverture d'un livre).
                local k = key
                if s == "OnEvent" then k = name .. ":" .. tostring((select(2, ...))) end
                perf.t[k] = (perf.t[k] or 0) + dt
                perf.n[k] = (perf.n[k] or 0) + 1
                perf.mx = perf.mx or {}
                if dt > (perf.mx[k] or 0) then perf.mx[k] = dt end
            end)
        end
    end
end
function DWE.ErrorsReport(arg)
    local E = DWE.errors
    if arg == "clear" then
        E.byKey, E.order, E.total, E.off, E.notified = {}, {}, 0, {}, false
        print("|cff33ff99Storytale|r: " .. (L.ERR_CLEARED or "errors cleared."))
        return
    end
    if #E.order == 0 then
        print("|cff33ff99Storytale|r: " .. (L.ERR_NONE or "no error this session."))
        return
    end
    local list = {}
    for _, e in ipairs(E.order) do list[#list + 1] = e end
    table.sort(list, function(a, b) return a.count > b.count end)
    print(string.format("|cff33ff99Storytale|r: %d (%d)", E.total, #list))
    local now = GetTime and GetTime() or 0
    for i, e in ipairs(list) do
        if i > 10 then break end
        print(string.format("  |cffff6060x%d|r %s%s - %s (%ds)", e.count, e.where,
            E.off[e.where] and " |cffff6060[off]|r" or "", e.msg, math.floor(now - (e.last or now))))
    end
end
function DWE.Prof(name, fn)
    fn = DWE.Guard and DWE.Guard(name, fn, true) or fn
    return function(...)
        local perf = DWE.perf
        if not perf.on or not debugprofilestop then return fn(...) end
        local t0 = debugprofilestop()
        fn(...)
        perf.t[name] = (perf.t[name] or 0) + (debugprofilestop() - t0)
        perf.n[name] = (perf.n[name] or 0) + 1
    end
end

-- Mesure pendant `seconds` secondes, puis affiche les images/s, la pire image (a-coup) et
-- les ms par seconde de chaque partie de l'addon. `baseline` : images/s juste avant.
do
-- Pendant la mesure : chaque fonction de DWE (et de ses modules) est chronometree, puis remise
-- telle quelle. Temps "inclusif" : une fonction compte aussi ce qu'elle appelle.
local perfWrapped
local function PerfWrapAll(perf)
    perfWrapped = {}
    local mods = { [""] = DWE }
    for _, m in ipairs({ "SpokenFocus", "Bubble", "Native" }) do
        if type(DWE[m]) == "table" then mods[m .. "."] = DWE[m] end
    end
    for prefix, t in pairs(mods) do
        for k, fn in pairs(t) do
            if type(fn) == "function" and k ~= "StartPerf" and k ~= "Guard" then
                local key = "f:" .. prefix .. k
                local w = { t, k, fn }
                perfWrapped[#perfWrapped + 1] = w
                w[4] = function(...)
                    if not perf.on then return fn(...) end
                    local t0 = debugprofilestop()
                    local r = { n = 0 }
                    local function keep(...) r.n = select("#", ...); for i = 1, r.n do r[i] = (select(i, ...)) end end
                    keep(fn(...))
                    local dt = debugprofilestop() - t0
                    perf.t[key] = (perf.t[key] or 0) + dt
                    perf.n[key] = (perf.n[key] or 0) + 1
                    if dt > (perf.mx[key] or 0) then perf.mx[key] = dt end
                    return unpack(r, 1, r.n)
                end
                t[k] = w[4]
            end
        end
    end
end
local function PerfUnwrapAll()
    for _, w in ipairs(perfWrapped or {}) do
        -- Remplacee entre-temps par l'addon : on garde la nouvelle.
        if w[1][w[2]] == w[4] then w[1][w[2]] = w[3] end
    end
    perfWrapped = nil
end

function DWE.StartPerf(out, seconds, baseline, deep)
    local perf = DWE.perf
    perf.t, perf.n, perf.mx, perf.on = {}, {}, {}, true
    if deep and debugprofilestop then PerfWrapAll(perf) end
    local f = DWE.perfFrame or CreateFrame("Frame")
    DWE.perfFrame = f
    local total, frames, worst, slow = 0, 0, 0, 0
    f:SetScript("OnUpdate", function(_, elapsed)
        total, frames = total + elapsed, frames + 1
        if elapsed > worst then worst = elapsed end
        if elapsed > 0.05 then slow = slow + 1 end
        if total < (seconds or 8) then return end
        f:SetScript("OnUpdate", nil)
        perf.on = false
        PerfUnwrapAll()
        local spoken = type(rawget(_G, "Spoken")) == "table"
        out(("Theme : %s | Spoken detecte : %s | bulle affichee : %s"):format(tostring(DialogueWheelE_Theme),
            spoken and "oui" or "non", (DWE.bubble and DWE.bubble:IsShown()) and "oui" or "non"))
        out(("Pendant l'ecriture : %.0f images/s%s | pire image : %.0f ms | images > 50 ms : %d"):format(
            frames / total, baseline and (" (avant : %.0f)"):format(baseline) or "", worst * 1000, slow))
        local names = {}
        for k in pairs(perf.t) do names[#names + 1] = k end
        table.sort(names, function(a, b) return perf.t[a] > perf.t[b] end)
        for i, k in ipairs(names) do
            if i > 18 then break end
            -- Total sur la mesure, nombre d'appels et le plus long (un seul gros appel = saccade).
            out(("  %s : %.0f ms en tout, %d appels, le plus long %.0f ms"):format(k, perf.t[k], perf.n[k], perf.mx[k] or 0))
        end
    end)
end
end

-- /dwe perf : on attend le debut d'une ecriture (bulle ou popup) pour mesurer pile pendant
-- qu'elle defile, en notant les images/s des 2 secondes d'avant pour comparer.
function DWE.ArmPerf(out)
    local perf = DWE.perf
    perf.armed, perf.out = true, out
    local f = DWE.perfFrame or CreateFrame("Frame")
    DWE.perfFrame = f
    local hist = {}
    f:SetScript("OnUpdate", function(_, elapsed)
        hist[#hist + 1] = elapsed
        local sum = 0
        for i = #hist, 1, -1 do sum = sum + hist[i] end
        while sum > 2 and #hist > 1 do sum = sum - table.remove(hist, 1) end
        perf.baseline = #hist / math.max(sum, 0.001)
    end)
end

function DWE.PerfTypingStarted()
    local perf = DWE.perf
    if not perf.armed or perf.on then return end
    perf.armed = false
    perf.out("Ecriture detectee : mesure pendant 8 s...")
    DWE.StartPerf(perf.out, 8, perf.baseline, true)
end

--------------------------------------------------------------------------------
-- Cadres principaux
--------------------------------------------------------------------------------

-- La roue de choix.
local choiceBox = CreateFrame("Frame", "DialogueWheelEChoiceFrame", UIParent)
choiceBox:SetSize(360, 40)
choiceBox:SetFrameStrata("DIALOG")
choiceBox:SetMovable(true)
choiceBox:SetClampedToScreen(true)
choiceBox:EnableMouse(true)
-- (le bord de la roue, entre les choix, la deplace aussi : seuls les choix le faisaient)
choiceBox:RegisterForDrag("LeftButton", "RightButton")
choiceBox:SetScript("OnDragStart", function() if DWE.DragStart then DWE.DragStart("wheel") end end)
choiceBox:SetScript("OnDragStop", function() if DWE.DragStop then DWE.DragStop("wheel") end end)
choiceBox:Hide()
DWE.choiceBox = choiceBox

-- Le popup de texte (titre + dialogue). Clic droit maintenu pour le deplacer.
local textBox = CreateFrame("Frame", "DialogueWheelETextFrame", UIParent)
textBox:SetSize(380, 60)
textBox:SetFrameStrata("DIALOG")
textBox:SetMovable(true)
textBox:SetClampedToScreen(true)
textBox:EnableMouse(true)
textBox:RegisterForDrag("LeftButton", "RightButton")
textBox:SetScript("OnDragStart", function() DWE.DragStart("text") end)
textBox:SetScript("OnDragStop", function() DWE.DragStop("text") end)
textBox:Hide()
DWE.textBox = textBox

local questFontObj = QuestFont or GameFontNormal

-- Hauteur d'un texte, sans jamais declencher d'erreur (le jeu peut interdire de mesurer
-- un cadre attache a une plaque de nom).
local function TextHeight(fs, default)
    local ok, h = pcall(fs.GetStringHeight, fs)
    return (ok and type(h) == "number") and h or default
end

-- Largeur d'un texte sur une seule ligne (nil si le jeu refuse la mesure).
local function MeasureWidth(fs)
    local fn = fs.GetUnboundedStringWidth or fs.GetStringWidth
    local ok, w = pcall(fn, fs)
    return (ok and type(w) == "number" and w > 0) and w or nil
end

-- Plus petite largeur qui garde le texte de `fs` sur autant de lignes qu'a la largeur `maxW`
-- (mesuree sur un texte cache, meme police) ; nil si le jeu ne donne pas de mesure fiable.
function DWE.FitWrapWidth(fs, maxW, minW)
    local m = DWE.measureFS
    if not m then
        m = UIParent:CreateFontString(nil, "BACKGROUND")
        m:SetAlpha(0)
        m:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -4000, 4000)
        DWE.measureFS = m
    end
    local ok = pcall(function()
        local f, sz, fl = fs:GetFont()
        m:SetFont(f, sz, fl)
        if fs.GetSpacing then m:SetSpacing(fs:GetSpacing() or 0) end
        m:SetWordWrap(true)
        m:SetText(fs:GetText() or "")
    end)
    if not ok then return nil end
    local function H(w)
        m:SetWidth(w)
        local okH, v = pcall(m.GetStringHeight, m)
        return okH and type(v) == "number" and v or nil
    end
    local h0 = H(maxW)
    if not h0 or h0 <= 0 then return nil end
    local lo, hi = math.max(minW or 0, maxW * 0.5), maxW
    if lo >= hi then return nil end
    for _ = 1, 8 do
        local mid = (lo + hi) / 2
        local h = H(mid)
        if not h then return nil end
        if h > h0 + 0.5 then lo = mid else hi = mid end
    end
    return math.min(maxW, math.ceil(hi) + 2)
end

local function StyleText(fs, r, g, b)
    fs:SetJustifyH("LEFT")
    fs:SetTextColor(r, g, b)
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(1, -1)
end

local textHeader = textBox:CreateFontString(nil, "OVERLAY")
textHeader:SetFontObject(GameFontNormalLarge or questFontObj)
textHeader:SetPoint("TOPLEFT", textBox, "TOPLEFT", 0, -2)
textHeader:SetPoint("TOPRIGHT", textBox, "TOPRIGHT", 0, -2)
StyleText(textHeader, 1, 0.85, 0.15)
DWE.textHeader = textHeader

local textBody = textBox:CreateFontString(nil, "OVERLAY")
textBody:SetFontObject(questFontObj)
textBody:SetPoint("TOPLEFT", textHeader, "BOTTOMLEFT", 0, -8)
textBody:SetPoint("TOPRIGHT", textHeader, "BOTTOMRIGHT", 0, -8)
textBody:SetSpacing(5)
textBody.dweSpacing = 5 -- (lu par l'ecriture de Storytale si le jeu ne donne pas GetSpacing)
StyleText(textBody, 0.95, 0.92, 0.85)
DWE.textBody = textBody

-- Lignes d'apercu de quete sous la roue (objectifs, objets requis, recompenses).
local objLine = choiceBox:CreateFontString(nil, "OVERLAY")
objLine:SetFontObject(questFontObj)
objLine:SetPoint("TOPLEFT", choiceBox, "BOTTOMLEFT", 6, -12)
objLine:SetPoint("TOPRIGHT", choiceBox, "BOTTOMRIGHT", -4, -12)
objLine:SetSpacing(3)
StyleText(objLine, 1, 1, 1)
DWE.objLine = objLine
-- Repere invisible au haut de l'apercu (sans objectifs, le reste s'y aligne : meme largeur et
-- meme centrage que le cadre, au lieu de coller au bord gauche des choix).
DWE.questTop = CreateFrame("Frame", nil, choiceBox)
DWE.questTop:SetPoint("TOPLEFT", objLine, "TOPLEFT", 0, 0)
DWE.questTop:SetPoint("TOPRIGHT", objLine, "TOPRIGHT", 0, 0)
DWE.questTop:SetHeight(1)

local reqHeader = choiceBox:CreateFontString(nil, "OVERLAY")
reqHeader:SetFontObject(questFontObj)
StyleText(reqHeader, 1, 0.82, 0)
reqHeader:Hide()
DWE.reqHeader = reqHeader

local rewLine = choiceBox:CreateFontString(nil, "OVERLAY")
rewLine:SetFontObject(questFontObj)
rewLine:SetPoint("TOPLEFT", objLine, "BOTTOMLEFT", 0, -10)
rewLine:SetPoint("TOPRIGHT", objLine, "BOTTOMRIGHT", 0, -10)
rewLine:SetSpacing(3)
StyleText(rewLine, 1, 1, 1)
DWE.rewLine = rewLine

local chooseHeader = choiceBox:CreateFontString(nil, "OVERLAY")
chooseHeader:SetFontObject(questFontObj)
StyleText(chooseHeader, 1, 0.82, 0)
chooseHeader:Hide()
DWE.chooseHeader = chooseHeader
-- L'apercu de quete n'est plus aussi etroit que les bulles de choix : au moins QUEST_MIN_W,
-- etendu du cote oppose au PNJ (vers la droite, ou la gauche si la roue est a gauche).
DWE.QUEST_MIN_W, DWE.QUEST_MAX_W, DWE.QUEST_LINES = 320, 460, 6
DWE.FRAMED_DETAILS_X = 6 -- bord gauche des icones des choix dans la roue (themes en cadre)
-- Bord gauche du contenu de la roue : une valeur fixe, jamais mesuree sur les choix (mesure,
-- le bord du cadre bougeait de quelques pixels d'un dialogue a l'autre selon les icones, et le
-- cadre ne restait plus aligne sur celui du texte, Nearyn 08/12).
function DWE.FramedIconX()
    return DWE.FRAMED_DETAILS_X
end
-- Largeur automatique selon le texte : peu de texte -> aussi etroit que la roue ; beaucoup ->
-- s'elargit (jusqu'a QUEST_MAX_W) pour tenir en environ QUEST_LINES lignes.
function DWE.AutoQuestWidth()
    -- Largeur du contenu : lignes courtes (recompenses, objets) a leur taille, objectifs longs
    -- repartis sur environ QUEST_LINES lignes. Jamais plus que QUEST_MAX_W.
    local function Full(fs)
        if not (fs and fs:IsShown()) then return 0 end
        local t = fs:GetText()
        if type(t) ~= "string" or t == "" then return 0 end
        local ok, w = pcall(fs.GetUnboundedStringWidth or fs.GetStringWidth, fs)
        return (ok and type(w) == "number") and w or 0
    end
    local need = 0
    local obj = Full(objLine)
    if obj > 0 then need = math.max(need, math.min(obj, math.max(obj / DWE.QUEST_LINES + 24, 220))) end
    for _, fs in ipairs({ rewLine, reqHeader, chooseHeader }) do need = math.max(need, Full(fs)) end
    for _, b in ipairs(DWE.rewardButtonsList or {}) do
        if b:IsShown() and b.text then need = math.max(need, Full(b.text) + 40) end
    end
    if need <= 0 then return math.max((choiceBox:GetWidth() or 0) - 10, 180) end
    -- Le cadre epouse le contenu (centre sous les choix) : pas de vide a droite.
    return math.floor(math.max(60, math.min(DWE.QUEST_MAX_W, need + 2)))
end
function DWE.SizeQuestInfo()
    -- Largeur choisie avec la poignee de l'apercu, sinon automatique.
    local auto = DialogueWheelE_QuestAuto ~= false
    local w = (not auto and tonumber(DialogueWheelE_QuestWidth)) or DWE.AutoQuestWidth()
    -- Largeur automatique : pas de poignee ; decochee : poignee pour la regler a la main.
    if DWE.questHost then DWE.questHost.dweNoGrip = auto or nil end
    objLine:ClearAllPoints()
    local framed = auto and DWE.FramedFixed and DWE.FramedFixed() and not (DWE.WheelMirrorNow and DWE.WheelMirrorNow())
        and not (DWE.WheelPillStyle and DWE.WheelPillStyle())
    if framed then
        -- Theme en cadre : details alignes sur les icones des choix (un seul bord gauche), sur la
        -- largeur du cadre, resserres sur leur plus longue ligne (Nearyn 08/12).
        local x = DWE.FramedIconX()
        local bw = choiceBox:GetWidth() or 0
        local maxW = math.max(bw - x - 8, w)
        objLine:SetPoint("TOPLEFT", choiceBox, "BOTTOMLEFT", x, -18)
        objLine:SetWidth(maxW)
        return
    end
    if w <= (choiceBox:GetWidth() or 0) then
        -- Pas plus large que les choix : centre sous eux.
        objLine:SetPoint("TOP", choiceBox, "BOTTOM", 1, -18)
    elseif DWE.WheelMirrorNow and DWE.WheelMirrorNow() then
        objLine:SetPoint("TOPRIGHT", choiceBox, "BOTTOMRIGHT", -4, -18)
    else
        objLine:SetPoint("TOPLEFT", choiceBox, "BOTTOMLEFT", 6, -18)
    end
    objLine:SetWidth(w)
end

--------------------------------------------------------------------------------
-- Themes du popup
--------------------------------------------------------------------------------

-- Chaque theme : fond uni + bordure (bg/border), ou texture en 3 bandes (haut / milieu
-- etire / bas) decrites par leurs coordonnees verticales dans la texture (bands).
-- cap = hauteur affichee des bandes haut et bas. inset = marges autour du texte.
-- Themes DialogueUI : ils utilisent les images de l'addon DialogueUI installe chez le joueur
-- (lues dans son dossier, jamais copiees dans Storytale) et n'existent que s'il est charge.
DWE.DUI_ART = "Interface\\AddOns\\DialogueUI\\Art\\"
do
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    DWE.DUI_ON = loaded and loaded("DialogueUI") and true or false
    DWE.GW2_ON = loaded and loaded("GW2_UI") and true or false
end
-- Habillage GW2 UI : les images de bulle de GW2 UI installe chez le joueur (lues dans son
-- dossier, jamais copiees dans Storytale), posees comme GW2 UI pose les siennes : un fond et
-- huit morceaux de bord autour. Seulement si GW2 UI est charge.
DWE.GW2_ART = "Interface\\AddOns\\GW2_UI\\textures\\chat\\chatbubbles\\"
DWE.GW2_PIECES = {
    -- cle, image, coordonnees, largeur, hauteur, point, point du fond
    { "top", "borderhori-inverted", { 0, 0.8515625, 0, 0.34375 }, nil, 5.5 },
    { "bottom", "borderhori-inverted", { 0, 0.8515625, 0.6875, 1 }, nil, 5 },
    { "right", "border-inverted", { 0.1484375, 0.3515625, 0, 0.58203125 }, 13, nil },
    { "left", "border-inverted", { 0, 0.1171875, 0, 0.58203125 }, 7.5, nil },
    { "tr", "border-inverted", { 0.484375, 0.609375, 0, 0.021484375 }, 8, 5.5, "BOTTOMLEFT", "TOPRIGHT" },
    { "tl", "border-inverted", { 0.328125, 0.4453125, 0, 0.021484375 }, 7.5, 5.5, "BOTTOMRIGHT", "TOPLEFT" },
    { "bl", "border-inverted", { 0.671875, 0.7890625, 0, 0.01953125 }, 7.5, 5, "TOPRIGHT", "BOTTOMLEFT" },
    { "br", "border-inverted", { 0.828125, 1, 0, 0.01953125 }, 11, 5, "TOPLEFT", "BOTTOMRIGHT" },
}
DWE.GW2_INSET = { 7.5, 5.5, 13, 5 } -- place des bords autour du fond (gauche, haut, droite, bas)
function DWE.Gw2Decor(owner, layer, sub)
    local d = { list = {}, borders = {} }
    local bg = owner:CreateTexture(nil, layer or "BACKGROUND", nil, sub or -6)
    bg:SetTexture(DWE.GW2_ART .. "background-inverted.png")
    bg:SetTexCoord(0, 0.8515625, 0, 0.58203125)
    d.bg = bg
    d.list[1] = bg
    for _, p in ipairs(DWE.GW2_PIECES) do
        local t = owner:CreateTexture(nil, layer or "BACKGROUND", nil, sub or -6)
        t:SetTexture(DWE.GW2_ART .. p[2] .. ".png")
        t:SetTexCoord(p[3][1], p[3][2], p[3][3], p[3][4])
        t.dweW, t.dweH = p[4], p[5]
        local k = p[1]
        if k == "top" then
            t:SetPoint("BOTTOMLEFT", bg, "TOPLEFT"); t:SetPoint("BOTTOMRIGHT", bg, "TOPRIGHT")
        elseif k == "bottom" then
            t:SetPoint("TOPLEFT", bg, "BOTTOMLEFT"); t:SetPoint("TOPRIGHT", bg, "BOTTOMRIGHT")
        elseif k == "right" then
            t:SetPoint("TOPLEFT", bg, "TOPRIGHT"); t:SetPoint("BOTTOMLEFT", bg, "BOTTOMRIGHT")
        elseif k == "left" then
            t:SetPoint("TOPRIGHT", bg, "TOPLEFT"); t:SetPoint("BOTTOMRIGHT", bg, "BOTTOMLEFT")
        else
            t:SetPoint(p[6], bg, p[7])
        end
        d[k] = t
        d.list[#d.list + 1] = t
        d.borders[#d.borders + 1] = t
    end
    return d
end
-- Echelle des bulles de GW2 UI par rapport a `frame` : elles sont dans le monde (WorldFrame), pas
-- dans l'interface. A notre echelle (souvent reduite par GW2 UI), leurs filets faisaient moins
-- d'un pixel et scintillaient quand la roue suivait le PNJ.
function DWE.Gw2Scale(frame)
    local okW, ws = pcall(function() return WorldFrame:GetEffectiveScale() end)
    local okF, fs = pcall(frame.GetEffectiveScale, frame)
    if okW and okF and type(ws) == "number" and type(fs) == "number" and fs > 0 then
        local k = ws / fs
        if k >= 0.5 and k <= 4 then return k end
    end
    return 1
end
-- Pose le fond a l'interieur de `rel` (marges gauche, haut, droite, bas ; `inset` : plus la place
-- des bords). Les bords sont a l'echelle des bulles de GW2 UI.
function DWE.Gw2Place(d, rel, l, t, r, b, inset)
    -- Taille du fond fixee en pixels : a refaire quand `rel` change de taille (largeur du choix
    -- donnee apres l'habillage, bulle ajustee au texte).
    d.last = { rel, l, t, r, b, inset }
    if not d.sizeHooked and rel.HookScript then
        d.sizeHooked = true
        rel:HookScript("OnSizeChanged", function()
            local a = d.last
            if a and a[1] == rel and d.bg:IsShown() then DWE.Gw2Place(d, a[1], a[2], a[3], a[4], a[5], a[6]) end
        end)
    end
    local k = DWE.Gw2Scale(rel)
    if inset then
        local g = DWE.GW2_INSET
        -- (marges a la taille d'origine : le fond garde sa place, les bords agrandis debordent un peu)
        l, t, r, b = (l or 0) + g[1], (t or 0) + g[2], (r or 0) + g[3], (b or 0) + g[4]
    end
    -- Bords en pixels entiers (et accroches aux pixels, comme le jeu le fait par defaut) : une
    -- epaisseur fractionnaire changeait d'un pixel a l'autre quand la roue suivait le PNJ, et
    -- les filets clairs scintillaient.
    local px = 1
    local okS, es = pcall(rel.GetEffectiveScale, rel)
    local okP, _, ph = pcall(function() return GetPhysicalScreenSize() end)
    if okS and okP and type(es) == "number" and type(ph) == "number" and es > 0 and ph > 0 then
        px = 768 / ph / es -- taille d'un pixel de l'ecran, en points de `rel`
    end
    local function Snap(v) return math.max(1, math.floor(v / px + 0.5)) * px end
    -- Fond a une taille fixe en pixels entiers (sinon, en suivant le PNJ au zoom, il gagnait ou
    -- perdait un pixel d'une image a l'autre et les filets colles a lui scintillaient).
    d.bg:ClearAllPoints()
    local okW, w = pcall(rel.GetWidth, rel)
    local okH, h = pcall(rel.GetHeight, rel)
    if okW and okH and type(w) == "number" and type(h) == "number" and w > l + r and h > t + b then
        d.bg:SetPoint("TOPLEFT", rel, "TOPLEFT", Snap(l), -Snap(t))
        d.bg:SetSize(Snap(w - l - r), Snap(h - t - b))
    else
        d.bg:SetPoint("TOPLEFT", rel, "TOPLEFT", l, -t)
        d.bg:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT", -r, b)
    end
    for _, x in ipairs(d.list) do
        if x.dweW then x:SetWidth(Snap(x.dweW * k)) end
        if x.dweH then x:SetHeight(Snap(x.dweH * k)) end
        -- Accroche aux pixels demandee explicitement : la roue suit la plaque du PNJ, dont le jeu
        -- ne donne pas la position (zone protegee) ; on ne peut donc pas caler la roue elle-meme.
        -- Chaque morceau saute d'un pixel entier, a taille fixe : les filets ne changent plus d'eclat.
        if x.SetSnapToPixelGrid then pcall(x.SetSnapToPixelGrid, x, true) end
        if x.SetTexelSnappingBias then pcall(x.SetTexelSnappingBias, x, 1) end
        x:Show()
    end
end
function DWE.Gw2Hide(d)
    if d then for _, x in ipairs(d.list) do x:Hide() end end
end
-- Couleurs : fond (multiplie), bords (teinte, comme GW2 UI teinte les siens), opacite.
function DWE.Gw2Color(d, bgMul, edge, alpha)
    local m = bgMul or 1
    d.bg:SetVertexColor(m, m, m, alpha or 1)
    local e = edge or { 1, 1, 1 }
    for _, t in ipairs(d.borders) do t:SetVertexColor(e[1], e[2], e[3], alpha or 1) end
end
-- Taille d'un pixel de l'ecran en points de `frame`, et arrondi a un pixel entier.
function DWE.PixelSize(frame)
    local okS, es = pcall(frame.GetEffectiveScale, frame)
    local okP, _, ph = pcall(function() return GetPhysicalScreenSize() end)
    if okS and okP and type(es) == "number" and type(ph) == "number" and es > 0 and ph > 0 then
        return 768 / ph / es
    end
    return nil
end
function DWE.PixelRound(frame, v)
    local u = DWE.PixelSize(frame)
    if not u or type(v) ~= "number" then return v end
    return math.floor(v / u + 0.5) * u
end
-- La roue qui suit le PNJ : posee sur un pixel entier de l'ecran. Au milieu de deux pixels, les
-- traits fins (bords des choix, filets) changeaient d'eclat a chaque image : ils scintillaient.
function DWE.SnapToPixels(frame)
    local okL, l = pcall(frame.GetLeft, frame)
    local okT, t = pcall(frame.GetTop, frame)
    if not (okL and okT and type(l) == "number" and type(t) == "number") then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", DWE.PixelRound(frame, l), DWE.PixelRound(frame, t))
end
-- Theme GW2 UI dessine avec les vraies images de GW2 UI (sinon : dessin propre a Storytale).
function DWE.Gw2Native(style)
    return style == "gw2" and DWE.GW2_ON and true or false
end

-- Theme "GW2 UI" range apres Ambre dans la liste des options.
function DWE.AddGw2Theme(list)
    for i = 1, #list do
        if list[i].id == "amber" then table.insert(list, i + 1, { id = "gw2", key = "THEME_GW2", thumb = "Gw2" }) return end
    end
end
local THEME_STYLES = {
    dark = {
        bg = { 0.05, 0.05, 0.07, 0.82 },
        border = { 0.4, 0.4, 0.45, 0.9 },
        hdr = { 1, 0.85, 0.15 },
        body = { 0.95, 0.92, 0.85 },
        shadow = 1,
    },
    parchment = {
        tex = ADDON_PATH .. "Parchment.png",
        bands = { 0, 96 / 512, 416 / 512, 1 },
        cap = 34,
        inset = { 30, 0, 30, 0 },
        tint = { 1, 1, 1, 1 },
        div = { 0.36, 0.22, 0.09, 0.45 },
        hdr = { 0.55, 0.20, 0.0 }, -- (rouge de la roue : titres a l'encre rouge, Nearyn 08/12)
        body = { 0.13, 0.08, 0.03 },
        shadow = 0,
    },
    -- Themes "enlumines" : une image decoupee en 9 (coins et ornements intacts, bords et
    -- centre etires). slice = marges de decoupe (pixels), pad = espace cadre -> texte.
    -- decor : motif centre derriere le texte (taille suivant le cadre).
    velin = {
        tex = ADDON_PATH .. "ThemeVelin.png", slice = { 44, 44, 44, 44 }, pad = { 30, 26, 30, 26 },
        tint = { 1, 1, 1, 1 }, div = { 0.62, 0.45, 0.15, 0.6 },
        hdr = { 0.55, 0.20, 0.0 }, body = { 0.17, 0.10, 0.04 }, shadow = 0,
    },
    arcane = {
        tex = ADDON_PATH .. "ThemeArcane.png", slice = { 44, 44, 44, 44 }, pad = { 30, 26, 30, 26 },
        decor = { tex = ADDON_PATH .. "ThemeArcaneSigil.png", alpha = 0.16, size = 0.95 },
        tint = { 1, 1, 1, 1 }, div = { 0.35, 0.50, 0.85, 0.55 },
        hdr = { 0.16, 0.24, 0.47 }, body = { 0.16, 0.13, 0.12 }, shadow = 0,
    },
    sylvan = {
        tex = ADDON_PATH .. "ThemeSylvan.png", slice = { 44, 44, 44, 44 }, pad = { 30, 26, 30, 26 },
        tint = { 1, 1, 1, 1 }, div = { 0.35, 0.45, 0.15, 0.55 },
        hdr = { 0.24, 0.31, 0.08 }, body = { 0.16, 0.12, 0.05 }, shadow = 0,
    },
    -- Verre fume : fond sombre translucide, fin filet dore.
    glass = {
        tex = ADDON_PATH .. "ThemeGlass.png", slice = { 14, 14, 14, 14 }, pad = { 14, 11, 14, 11 },
        tint = { 1, 1, 1, 1 }, div = { 0.90, 0.75, 0.45, 0.45 },
        hdr = { 1, 0.84, 0.50 }, body = { 0.94, 0.92, 0.88 }, shadow = 1,
    },
    -- Themes experimentaux.
    -- Halo d'ombre : sans cadre, une ombre douce derriere le texte pour le garder lisible.
    halo = {
        -- (marges plus grandes que le fondu de 48 px de l'image : le texte reste dans la partie
        -- sombre, sinon il debordait sur le bord flou, 01/12)
        tex = ADDON_PATH .. "ThemeHalo.png", slice = { 48, 48, 48, 48 }, pad = { 58, 52, 58, 52 }, gripIn = 24,
        tint = { 1, 1, 1, 1 }, div = { 1, 0.85, 0.4, 0 },
        hdr = { 1, 0.84, 0.27 }, body = { 0.95, 0.93, 0.89 }, shadow = 1,
    },
    -- Encre et or : ombre legere, filet dore a gauche, police a empattements.
    inkgold = {
        tex = ADDON_PATH .. "ThemeInk.png", slice = { 24, 20, 24, 20 }, pad = { 22, 14, 26, 14 },
        tint = { 1, 1, 1, 1 }, div = { 0.83, 0.67, 0.31, 0.35 },
        hdr = { 1, 0.84, 0.47 }, body = { 0.96, 0.93, 0.84 }, shadow = 1, font = "baskerville",
    },
    -- Cinematique : bandes noires en haut et en bas de l'ecran, replique en sous-titre.
    cinema = {
        none = true, center = true, font = "baskerville",
        hdr = { 0.85, 0.66, 0.32 }, body = { 0.95, 0.91, 0.82 }, shadow = 1,
    },
    -- Page du livre peint (lecteur Spoken et sous-titres pendant un livre).
    bookpaper = {
        tex = ADDON_PATH .. "BookStrip.png", slice = { 28, 28, 28, 28 }, pad = { 26, 22, 26, 22 },
        tint = { 1, 1, 1, 1 }, div = { 0.45, 0.30, 0.12, 0.5 },
        hdr = { 0.40, 0.16, 0.04 }, body = { 0.17, 0.10, 0.04 }, shadow = 0,
    },
    bookpaper_dark = {
        tex = ADDON_PATH .. "BookStrip.png", slice = { 28, 28, 28, 28 }, pad = { 30, 16, 30, 16 },
        tint = { 0.42, 0.34, 0.26, 0.95 }, div = { 0.45, 0.30, 0.12, 0 },
        hdr = { 1, 0.84, 0.47 }, body = { 0.95, 0.92, 0.85 }, shadow = 1,
    },
    starry = {
        tex = ADDON_PATH .. "ThemeStarry.png", slice = { 44, 44, 44, 44 }, pad = { 30, 26, 30, 26 },
        tint = { 1, 1, 1, 1 }, div = { 0.85, 0.68, 0.30, 0.55 },
        hdr = { 1, 0.84, 0.43 }, body = { 0.92, 0.89, 0.84 }, shadow = 1,
    },
    parchment_dark = {
        -- Texture d'origine (moitie droite de themes.tga), reglages d'origine.
        tex = ADDON_PATH .. "themes.tga",
        xcoord = { 0.52, 0.96 },
        bands = { 0.05, 0.21, 0.79, 0.95 },
        cap = 26,
        inset = { 36, -8, 20, -8 },
        tint = { 1, 1, 1, 0.96 },
        div = { 0.70, 0.72, 0.78, 0.35 },
        hdr = { 1, 0.85, 0.15 },
        body = { 0.95, 0.92, 0.85 },
        shadow = 1,
    },
    folio = {
        tex = ADDON_PATH .. "Folio.png",
        bands = { 0, 96 / 512, 416 / 512, 1 }, cap = 34, inset = { 30, 0, 30, 0 },
        tint = { 1, 1, 1, 1 }, div = { 0.42, 0.27, 0.13, 0.5 },
        hdr = { 0.55, 0.20, 0.0 }, body = { 0.16, 0.10, 0.05 }, shadow = 0,
    },
    folio_dark = {
        tex = ADDON_PATH .. "FolioDark.png",
        bands = { 0, 96 / 512, 416 / 512, 1 }, cap = 34, inset = { 30, 0, 30, 0 },
        tint = { 1, 1, 1, 1 }, div = { 0.70, 0.72, 0.78, 0.35 },
        hdr = { 1, 0.82, 0 }, body = { 0.95, 0.92, 0.85 }, shadow = 1,
    },
    dui_brown = {
        tex = DWE.DUI_ART .. "Theme_Brown\\Parchment.png", -- image de DialogueUI installe (non distribuee)
        coord = { 0, 1, 0, 0.53 },
        -- Part transparente de chaque bord de l'image (gauche, haut, droite, bas) : le cadre
        -- est calcule pour laisser `margin` de papier autour du texte, quelle que soit sa taille.
        clear = { 0.129, 0.116, 0.13, 0.053 },
        margin = { 24, 20 },
        tint = { 1, 1, 1, 0.98 },
        div = { 0.35, 0.22, 0.10, 0.45 },
        hdr = { 0.55, 0.20, 0.0 },
        body = { 0.10, 0.05, 0.02 },
        shadow = 0,
    },
    dui_dark = {
        tex = DWE.DUI_ART .. "Theme_Dark\\Parchment.png",
        coord = { 0, 1, 0, 0.53 },
        -- Part transparente de chaque bord de l'image (gauche, haut, droite, bas) : le cadre
        -- est calcule pour laisser `margin` de papier autour du texte, quelle que soit sa taille.
        clear = { 0.129, 0.116, 0.13, 0.053 },
        margin = { 24, 20 },
        tint = { 1, 1, 1, 0.96 },
        div = { 0.70, 0.72, 0.78, 0.35 },
        hdr = { 1, 0.85, 0.15 },
        body = { 0.95, 0.92, 0.85 },
        shadow = 1,
    },
}
DWE.THEME_STYLES = THEME_STYLES
-- Fond sombre de la roue (option), hors Cinematique : un voile noir sans contour, neutre, qui va
-- avec tous les themes (Nearyn 07/12 : le cadre Voile, avec son contour, faisait tache).
-- (bords en fondu doux, sans coins carres : image WheelVeil.png decoupee en 9 ; Nearyn 07/12)
THEME_STYLES.wheel_veil = {
    tex = ADDON_PATH .. "WheelVeil.png", slice = { 44, 44, 44, 44 }, pad = { 34, 26, 34, 26 },
    tint = { 1, 1, 1, 0.8 },
    hdr = { 1, 0.82, 0 }, body = { 1, 1, 1 }, mark = "|cffffd100", shadow = 1,
}
for id, m in pairs({ parchment = "|cff9c1a1a", folio = "|cff9c1a1a", dui_brown = "|cff9c1a1a",
    velin = "|cffa8280f", arcane = "|cff2a55c8", sylvan = "|cff3f7d0c" }) do
    if THEME_STYLES[id] then THEME_STYLES[id].lightMark = m end
end
-- Couleur du mot lu par Spoken dans un theme : la sienne, sinon celle de son titre.
function DWE.ThemeMark(cfg)
    if type(cfg) ~= "table" then return nil end
    if cfg.mark then return cfg.mark end
    -- Papier clair : le titre est presque de la couleur du texte, le mot lu ne se verrait pas.
    -- Une encre franche, propre a chaque papier.
    if cfg.lightMark then return cfg.lightMark end
    local c = cfg.hdr
    if type(c) ~= "table" then return nil end
    -- Page claire (plaques, page de livre...) dont le titre se confond avec le texte : le rouge
    -- profond de Spoken pour les pages claires.
    local t = cfg.body
    if cfg.shadow == 0 and type(t) == "table"
        and math.abs(c[1] - t[1]) + math.abs(c[2] - t[2]) + math.abs(c[3] - t[3]) < 0.6 then
        return "|cff9c1a1a"
    end
    return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

-- Themes qui conviennent a un livre ; les autres (bulles, sans cadre, voile) sont remplaces
-- par le Velin dore pendant la lecture d'un livre.
local BOOK_THEMES = {
    velin = true, arcane = true, sylvan = true, starry = true,
    parchment = true, parchment_dark = true, folio = true, folio_dark = true, dui_brown = true, dui_dark = true, glass = true,
}

local function CurrentTheme()
    if DialogueWheelE_Theme == "scroll" then DialogueWheelE_Theme = "parchment" end -- theme retire
    local t = DialogueWheelE_Theme or "bubble"
    -- Theme DialogueUI : le parchemin vient de DialogueUI, la roue de choix reste sans cadre.
    if t == "dui" then
        t = (DWE.ConvToDUI and DWE.ConvToDUI() and not DWE.bookMode) and "transparent" or "dui_brown"
    end
    if (t == "dui_brown" or t == "dui_dark") and not DWE.DUI_ON then t = "bubble" end
    if DWE.bookMode and not BOOK_THEMES[t] then return "velin" end
    return t
end

DWE.CurrentThemeId = CurrentTheme

-- Lecture d'un livre ou non : change le theme affiche si besoin.
function DWE.SetBookMode(on)
    on = on and true or false
    if DWE.bookMode == on then return end
    local function Look() return CurrentTheme() .. tostring(DWE.BubbleSkin and DWE.BubbleSkin() ~= nil) end
    local before = Look()
    -- Livre de l'addon referme : DialogueUI joue l'animation de fermeture de son propre livre
    -- (le parchemin) ; il reste cache le temps qu'elle se termine.
    if not on and DWE.BookByAddon() then
        DWE.duiHoldUntil = (GetTime and GetTime() or 0) + 1.5
        if C_Timer and C_Timer.After then
            C_Timer.After(1.6, function() if DWE.RefreshHiddenFrames then DWE.RefreshHiddenFrames() end end)
        end
    end
    if (DWE.bookMode and true or false) ~= (on and true or false) then DWE.LookLog("mode livre " .. tostring(on)) end
    DWE.bookMode = on
    if DWE.ApplyConvStrata then DWE.ApplyConvStrata() end
    if DWE.RefreshBindings then DWE.RefreshBindings() end -- croix gauche/droite : pages ou jeu
    if not on then DWE.bookTurnLast = nil end -- livre ferme : le prochain s'ouvre sans bruit de page
    if Look() ~= before and DWE.OnThemeChanged then DWE.OnThemeChanged() end
    if DWE.RefreshSpoken then DWE.RefreshSpoken() end
    if DWE.RefreshHiddenFrames then DWE.RefreshHiddenFrames() end
end

--------------------------------------------------------------------------------
-- Couleurs de la roue et de l'apercu de quete
--------------------------------------------------------------------------------
-- WHEEL_DEFAULT = les couleurs habituelles (texte clair). WHEEL_INK = encre foncee, utilisee
-- seulement si l'option "theme sur la roue" est cochee avec un parchemin clair.

local WHEEL_DEFAULT = {
    normal = { 0.95, 0.92, 0.85 }, selected = { 1, 0.88, 0.15 }, disabled = { 0.5, 0.5, 0.5 },
    goodbye = { 0.67, 0.67, 0.67 }, goodbyeSel = { 1, 0.3, 0.3 }, dim = { 0.75, 0.72, 0.65 },
    common = nil, shadow = 1,
    hex = { hdr = "|cffffd700", body = "|cfff2ebda", num = "|cffffffff", rep = "|cff80ff80", ok = "|cff40ff40", bad = "|cffff5555" },
}
local WHEEL_INK = {
    normal = { 0.16, 0.09, 0.03 }, selected = { 0.55, 0.20, 0.0 }, disabled = { 0.42, 0.36, 0.30 },
    -- (« Au revoir » : gris-brun, plus fonce qu'avant pour les parchemins sombres, mais distinct
    -- de l'encre des autres choix, 08/12)
    goodbye = { 0.34, 0.29, 0.25 }, goodbyeSel = { 0.62, 0.08, 0.05 }, dim = { 0.34, 0.27, 0.19 },
    common = { 0.16, 0.09, 0.03 }, qualityDim = 0.80, shadow = 0,
    hex = { hdr = "|cff8c3300", body = "|cff0a0400", num = "|cff2b1a0b", rep = "|cff7a5214", ok = "|cff8a4b14", bad = "|cff9e1b1b" },
    ink = true,
}
-- Arcane et Sylvestre : la surbrillance et les intitulés de la roue dans la couleur de leur
-- titre (bleu, vert) plutot que le rouge des autres parchemins (Nearyn 08/12).
DWE.INK_BY = {}
for id, col in pairs({ arcane = { 0.16, 0.24, 0.47 }, sylvan = { 0.24, 0.31, 0.08 } }) do
    local p = {}
    for k, v in pairs(WHEEL_INK) do p[k] = v end
    p.selected = col
    p.hex = {}
    for k, v in pairs(WHEEL_INK.hex) do p.hex[k] = v end
    p.hex.hdr = string.format("|cff%02x%02x%02x", math.floor(col[1] * 255 + 0.5), math.floor(col[2] * 255 + 0.5), math.floor(col[3] * 255 + 0.5))
    DWE.INK_BY[id] = p
end
-- Murmure : couleurs des chuchotements du jeu (rose / violet).
local WHEEL_WHISPER = {
    normal = { 0.96, 0.88, 0.98 }, selected = { 1, 0.62, 1 }, disabled = { 0.55, 0.48, 0.58 },
    goodbye = { 0.75, 0.66, 0.78 }, goodbyeSel = { 1, 0.45, 0.6 }, dim = { 0.82, 0.74, 0.86 },
    common = nil, shadow = 1,
    hex = { hdr = "|cffff9cff", body = "|cfff5e6f8", num = "|cffffffff", rep = "|cffc0a0ff", ok = "|cffb0ff9c", bad = "|cffff6080" },
}
-- Murmure en d'autres couleurs (Emeraude, Rubis, Saphir, Ambre) : memes formes, autre teinte.
DWE.WHISPER_COLORS = {
    emerald = { art = "Emerald", text = { 0.66, 1, 0.76 }, palette = {
        normal = { 0.88, 0.98, 0.89 }, selected = { 0.62, 1, 0.73 }, disabled = { 0.48, 0.58, 0.48 },
        goodbye = { 0.66, 0.78, 0.67 }, goodbyeSel = { 1, 0.45, 0.45 }, dim = { 0.74, 0.86, 0.74 },
        common = nil, shadow = 1,
        hex = { hdr = "|cff9cffba", body = "|cffe6f7e8", num = "|cffffffff", rep = "|cffc2ffa1", ok = "|cffb0ff9c", bad = "|cffff6080" },
    } },
    ruby = { art = "Ruby", text = { 1, 0.66, 0.67 }, palette = {
        normal = { 0.98, 0.88, 0.9 }, selected = { 1, 0.62, 0.64 }, disabled = { 0.58, 0.48, 0.51 },
        goodbye = { 0.78, 0.66, 0.69 }, goodbyeSel = { 1, 0.45, 0.45 }, dim = { 0.86, 0.74, 0.78 },
        common = nil, shadow = 1,
        hex = { hdr = "|cffff9ca1", body = "|cfff7e6eb", num = "|cffffffff", rep = "|cffffa1e3", ok = "|cffb0ff9c", bad = "|cffff6080" },
    } },
    sapphire = { art = "Sapphire", text = { 0.66, 0.79, 1 }, palette = {
        normal = { 0.88, 0.94, 0.98 }, selected = { 0.62, 0.76, 1 }, disabled = { 0.48, 0.55, 0.58 },
        goodbye = { 0.66, 0.74, 0.78 }, goodbyeSel = { 1, 0.45, 0.45 }, dim = { 0.74, 0.83, 0.86 },
        common = nil, shadow = 1,
        hex = { hdr = "|cff9cc2ff", body = "|cffe6f0f7", num = "|cffffffff", rep = "|cffa1fffa", ok = "|cffb0ff9c", bad = "|cffff6080" },
    } },
    amber = { art = "Amber", text = { 1, 0.87, 0.66 }, palette = {
        normal = { 0.98, 0.92, 0.88 }, selected = { 1, 0.86, 0.62 }, disabled = { 0.58, 0.51, 0.48 },
        goodbye = { 0.78, 0.7, 0.66 }, goodbyeSel = { 1, 0.45, 0.45 }, dim = { 0.86, 0.77, 0.74 },
        common = nil, shadow = 1,
        hex = { hdr = "|cffffd99c", body = "|cfff7ede6", num = "|cffffffff", rep = "|cffffa1a3", ok = "|cffb0ff9c", bad = "|cffff6080" },
    } },
    -- GW2 UI : bande bleu nuit et texte blanc, dans l'esprit des bulles de GW2 UI (dessin propre a
    -- Storytale, aucune image de GW2 UI). Propose dans la liste seulement si GW2 UI est charge.
    gw2 = { art = "Gw2", text = { 0.96, 0.97, 0.98 }, palette = {
        normal = { 0.90, 0.92, 0.95 }, selected = { 1, 0.82, 0.42 }, disabled = { 0.50, 0.54, 0.60 },
        goodbye = { 0.70, 0.74, 0.80 }, goodbyeSel = { 1, 0.45, 0.45 }, dim = { 0.76, 0.80, 0.86 },
        common = nil, shadow = 1,
        hex = { hdr = "|cffffd16b", body = "|cfff2f4f7", num = "|cffffffff", rep = "|cffa1d2ff", ok = "|cffb0ff9c", bad = "|cffff6080" },
    } },
}
-- Verre fume, Encre et or : palette par defaut, mais surbrillance or pale (couleur du nom du PNJ).
DWE.HDR_PALETTE = {
    glass = setmetatable({ selected = { 1, 0.84, 0.50 } }, { __index = WHEEL_DEFAULT }),
    inkgold = setmetatable({ selected = { 1, 0.84, 0.47 } }, { __index = WHEEL_DEFAULT }),
    -- Cinematique : les couleurs de la replique (texte creme, titre dore), Nearyn 06/12.
    cinema = setmetatable({
        normal = { 0.95, 0.91, 0.82 }, selected = { 0.85, 0.66, 0.32 }, dim = { 0.72, 0.68, 0.60 },
        goodbye = { 0.67, 0.64, 0.58 }, goodbyeSel = { 0.85, 0.52, 0.32 },
        iconGold = { 1, 0.80, 0.42 }, iconGoodbye = { 0.90, 0.55, 0.33 },
        hex = { hdr = "|cffd9a852", body = "|cfff2e8d1", num = "|cfff2e8d1", rep = "|cff80ff80", ok = "|cff40ff40", bad = "|cffff5555" },
    }, { __index = WHEEL_DEFAULT }),
}
local LIGHT_BACKGROUND = { parchment = true, folio = true, dui_brown = true, velin = true, arcane = true, sylvan = true }

-- Habillage du lecteur Spoken pour les themes sans cadre "bloc" (bulles, Sans cadre, Cinematique) :
-- chacun le sien, dans ses propres couleurs. Les bulles prennent leur image de bulle en cadre.
do
    local function RGB(hex)
        local r, g, b = tostring(hex):match("|c%x%x(%x%x)(%x%x)(%x%x)")
        if not r then return { 1, 1, 1 } end
        return { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
    end
    local function Gem(art, hex)
        local hdr = RGB(hex.hdr)
        return {
            tex = ADDON_PATH .. "Bubble" .. art .. ".png", slice = { 16, 16, 16, 16 }, pad = { 16, 14, 16, 14 },
            tint = { 1, 1, 1, 1 }, div = { hdr[1], hdr[2], hdr[3], 0.35 },
            hdr = hdr, body = RGB(hex.body), mark = hex.hdr, shadow = 1, matchBubble = true,
        }
    end
    THEME_STYLES.spk_whisper = Gem("Whisper", WHEEL_WHISPER.hex)
    for id, c in pairs(DWE.WHISPER_COLORS) do THEME_STYLES["spk_" .. id] = Gem(c.art, c.palette.hex) end
    THEME_STYLES.spk_gw2.gw2native = true
    THEME_STYLES.spk_fantasy = {
        tex = ADDON_PATH .. "BubbleFantasy.png", slice = { 24, 24, 24, 24 }, pad = { 22, 18, 22, 18 },
        tint = { 1, 1, 1, 1 }, div = { 0.40, 0.22, 0.08, 0.45 },
        hdr = { 0.40, 0.16, 0.04 }, body = { 0.18, 0.10, 0.04 }, mark = "|cff9c1a1a", shadow = 0, matchBubble = true,
    }
    -- Bulle d'Azeroth : la bulle de discussion du jeu.
    THEME_STYLES.spk_bubble = {
        chatbubble = true, hdr = { 1, 0.82, 0 }, body = { 1, 1, 1 }, mark = "|cffffd100", shadow = 1,
    }
    -- Sans cadre et Cinematique : un simple voile, sans bordure.
    -- Sans cadre : comme les conversations, pas de fond, le texte et son ombre seulement.
    THEME_STYLES.spk_transparent = {
        none = true, hdr = { 1, 0.82, 0 }, body = { 1, 1, 1 }, mark = "|cffffd100", shadow = 1,
    }
    -- Cinematique : une bande noire de film, deux filets dores fins en haut et en bas.
    THEME_STYLES.spk_cinema = {
        bg = { 0, 0, 0, 0.92 }, noBorder = true, rules = { 0.85, 0.66, 0.32, 0.3 },
        hdr = { 0.85, 0.66, 0.32 }, body = { 0.95, 0.91, 0.82 }, mark = "|cffd9a852", shadow = 1,
    }
end

-- Themes en bulle : la replique du PNJ dans une bulle au-dessus de lui et, avec l'option
-- "habiller la roue", chaque choix dans sa petite bulle. Les trois bulles d'origine le sont
-- toujours ; les autres themes (sauf Sans cadre et Cinematique) aussi, sauf si l'option
-- "Afficher les themes en cadre" est cochee.
-- bubble = style de Bubble.lua, pill = images Pill<pill>*.png, palette = couleurs des choix.
local BUBBLE_SKINS = {
    bubble = { bubble = "game", pill = "game", palette = WHEEL_DEFAULT, always = true },
    bubble_npc = { bubble = "game_npc", pill = "game", palette = WHEEL_DEFAULT, always = true },
    bubble_fantasy = { bubble = "fantasy", pill = "fantasy", palette = WHEEL_INK, always = true, optFont = true },
    whisper = { bubble = "whisper", pill = "whisper", palette = WHEEL_WHISPER, always = true },
}
for id, c in pairs(DWE.WHISPER_COLORS) do
    BUBBLE_SKINS[id] = { bubble = id, pill = id, palette = c.palette, always = true }
end
local BUBBLE_ART = {
    dark = "Veil", glass = "Glass", halo = "Halo", inkgold = "Ink", velin = "Velin", arcane = "Arcane",
    sylvan = "Sylvan", starry = "Starry", parchment = "Parch", parchment_dark = "ParchDark",
    dui_brown = "Folio", dui_dark = "FolioDark", folio = "Folio", folio_dark = "FolioDark",
}
for id, art in pairs(BUBBLE_ART) do
    BUBBLE_SKINS[id] = { bubble = id, pill = art, art = art, optFont = true,
        palette = LIGHT_BACKGROUND[id] and (DWE.INK_BY[id] or WHEEL_INK) or DWE.HDR_PALETTE[id] or WHEEL_DEFAULT }
end
DWE.BUBBLE_SKINS = BUBBLE_SKINS

-- Theme Personnalise : quatre couleurs au choix du joueur (fond, contour, texte, choix surligne).
-- Ses images sont blanches, en deux calques (remplissage, contour) teintes en jeu.
do
    DWE.CUSTOM_DEFAULT = {
        bg = { 0.07, 0.07, 0.09 }, border = { 0.45, 0.45, 0.50 }, text = { 0.95, 0.92, 0.85 }, sel = { 1, 0.85, 0.25 },
    }
    DWE.CUSTOM_FILL_ALPHA = 0.86
    local function Hex(c)
        return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
    end
    local function Mix(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t } end
    local function Valid(c)
        return type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number"
    end
    -- Couleur `key` du theme Personnalise (reglage du joueur, sinon celle par defaut).
    function DWE.CustomColor(key)
        local saved = type(DialogueWheelE_CustomColors) == "table" and DialogueWheelE_CustomColors[key]
        local c = Valid(saved) and saved or DWE.CUSTOM_DEFAULT[key]
        return { c[1], c[2], c[3] }
    end
    -- Couleur du mot lu par la voix de Spoken dans la bulle (pastille "Mot lu"), nil : automatique
    -- (or sur texte clair, rouge fonce sur texte sombre).
    function DWE.CustomWordColor()
        local saved = type(DialogueWheelE_CustomColors) == "table" and DialogueWheelE_CustomColors.word
        return Valid(saved) and { saved[1], saved[2], saved[3] } or nil
    end
    THEME_STYLES.custom = { bg = { 0, 0, 0, 0.86 }, border = { 1, 1, 1, 1 }, hdr = { 1, 1, 1 }, body = { 1, 1, 1 }, shadow = 1 }
    -- Lecteur Spoken quand le theme Personnalise est en bulle : la meme bulle (remplissage et
    -- contour blancs, teintes aux couleurs choisies).
    THEME_STYLES.spk_custom = {
        tex = ADDON_PATH .. "BubbleCustomFill.png", edgeTex = ADDON_PATH .. "BubbleCustomEdge.png",
        slice = { 16, 16, 16, 16 }, pad = { 16, 14, 16, 14 }, tint = { 0, 0, 0, 0.86 }, edgeTint = { 1, 1, 1, 1 },
        div = { 1, 1, 1, 0.45 }, hdr = { 1, 1, 1 }, body = { 1, 1, 1 }, shadow = 1, matchBubble = true,
    }
    DWE.CUSTOM_PALETTE = { common = nil, shadow = 1, hex = {} }
    BUBBLE_SKINS.custom = { bubble = "custom", pill = "custom", palette = DWE.CUSTOM_PALETTE, optFont = true, custom = true }
    -- Recalcule le theme, la palette des choix et la bulle a partir des couleurs choisies.
    function DWE.CustomRefresh()
        local bg, bd, tx, sl = DWE.CustomColor("bg"), DWE.CustomColor("border"), DWE.CustomColor("text"), DWE.CustomColor("sel")
        local st = THEME_STYLES.custom
        st.bg = { bg[1], bg[2], bg[3], DWE.CUSTOM_FILL_ALPHA }
        st.border = { bd[1], bd[2], bd[3], 1 }
        st.div = { bd[1], bd[2], bd[3], 0.45 }
        st.hdr, st.body, st.mark = sl, tx, Hex(sl)
        local sp = THEME_STYLES.spk_custom
        sp.tint = { bg[1], bg[2], bg[3], DWE.CUSTOM_FILL_ALPHA }
        sp.edgeTint = { bd[1], bd[2], bd[3], 1 }
        sp.div, sp.hdr, sp.body, sp.mark = st.div, sl, tx, Hex(sl)
        local pal = DWE.CUSTOM_PALETTE
        pal.normal, pal.selected = tx, sl
        pal.disabled = Mix(tx, bg, 0.5)
        pal.goodbye, pal.dim = Mix(tx, bg, 0.25), Mix(tx, bg, 0.2)
        pal.goodbyeSel = { 1, 0.35, 0.35 }
        pal.hex = { hdr = Hex(sl), body = Hex(tx), num = Hex(tx), rep = Hex(Mix(sl, tx, 0.5)), ok = "|cff80ff80", bad = "|cffff6060" }
        if DWE.Bubble and DWE.Bubble.RefreshCustom then DWE.Bubble.RefreshCustom() end
    end
    DWE.CustomRefresh()
    -- Themes Personnalises enregistres (DialogueWheelE_CustomPresets) : a part des options, un
    -- "Reinitialiser les options" ne les efface pas. Liste de { name, bg, border, text, sel }.
    local PRESET_KEYS = { "bg", "border", "text", "sel", "word" }
    -- Themes Personnalises d'exemple (faits par Nearyn), proposes a tous les joueurs.
    DWE.CUSTOM_EXAMPLES = {
        { name = "Bloodwine", bg = { 0.0902, 0.0000, 0.0588 }, border = { 0.5020, 0.0000, 0.2941 }, text = { 0.9490, 0.0000, 0.3804 },
            sel = { 1.0000, 0.0000, 0.5333 }, word = { 1.0000, 0.0000, 0.5333 }, font = "lora", fontSize = 14, choiceSize = 15, opacity = 0.8 },
        { name = "Cthulhu", bg = { 0.0431, 0.0549, 0.0902 }, border = { 0.2941, 0.5020, 0.4314 }, text = { 0.9176, 0.9961, 1.0000 },
            sel = { 0.2941, 0.9843, 1.0000 }, word = { 0.2941, 0.9843, 1.0000 }, font = "lora", fontSize = 14, choiceSize = 15, opacity = 0.8 },
    }
    function DWE.CustomPresets()
        if type(DialogueWheelE_CustomPresets) ~= "table" then DialogueWheelE_CustomPresets = {} end
        local list = DialogueWheelE_CustomPresets
        for i = #list, 1, -1 do
            local pr = list[i]
            if type(pr) ~= "table" or type(pr.name) ~= "string" then table.remove(list, i) end
        end
        -- Exemples offerts une seule fois (list.examples) : supprimes, ils ne reviennent pas.
        if list.examples ~= 1 then
            list.examples = 1
            -- Les themes du joueur ne sont jamais touches : un theme a lui du meme nom (et d'autres
            -- couleurs) fait arriver l'exemple sous "Nom (Storytale)" ; le meme theme : rien.
            local function Taken(name)
                for _, pr in ipairs(list) do if pr.name:lower() == name:lower() then return pr end end
            end
            local function Same(a, b)
                for _, k in ipairs({ "bg", "border", "text", "sel" }) do
                    local x, y = a[k], b[k]
                    if type(x) ~= "table" or type(y) ~= "table" then return false end
                    for c = 1, 3 do if math.abs((tonumber(x[c]) or -1) - y[c]) > 0.01 then return false end end
                end
                return true
            end
            for _, ex in ipairs(DWE.CUSTOM_EXAMPLES) do
                local mine = Taken(ex.name)
                local name = ex.name
                if mine and not Same(mine, ex) then name = ex.name .. " (Storytale)" end
                if not (mine and Same(mine, ex)) and not Taken(name) then
                    local pr = {}
                    for k, v in pairs(ex) do pr[k] = type(v) == "table" and { v[1], v[2], v[3] } or v end
                    pr.name = name
                    list[#list + 1] = pr
                end
            end
        end
        return list
    end
    -- Enregistre les couleurs actuelles sous `name` (remplace un theme du meme nom). Renvoie son rang.
    function DWE.CustomPresetSave(name)
        name = type(name) == "string" and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
        if name == "" then return nil end
        name = name:sub(1, 40)
        local list = DWE.CustomPresets()
        local pr = { name = name }
        for _, k in ipairs(PRESET_KEYS) do
            if k == "word" then pr[k] = DWE.CustomWordColor() else pr[k] = DWE.CustomColor(k) end
        end
        -- (police, tailles et opacite font partie du theme)
        if type(DialogueWheelE_Font) == "string" then pr.font = DialogueWheelE_Font end
        pr.fontSize = tonumber(DialogueWheelE_FontSize)
        pr.choiceSize = tonumber(DialogueWheelE_ChoiceSize)
        pr.opacity = tonumber(DialogueWheelE_Opacity)
        for i, old in ipairs(list) do
            if old.name:lower() == name:lower() then list[i] = pr return i end
        end
        list[#list + 1] = pr
        return #list
    end
    -- Applique le theme enregistre n. i (les couleurs manquantes reprennent celles par defaut).
    function DWE.CustomPresetApply(i)
        local pr = DWE.CustomPresets()[i]
        if not pr then return false end
        local c = {}
        for _, k in ipairs(PRESET_KEYS) do
            local v = pr[k]
            if Valid(v) then c[k] = { v[1], v[2], v[3] } end
        end
        DialogueWheelE_CustomColors = c
        if type(pr.font) == "string" then DialogueWheelE_Font = pr.font end
        if tonumber(pr.fontSize) then DialogueWheelE_FontSize = tonumber(pr.fontSize) end
        if tonumber(pr.choiceSize) then DialogueWheelE_ChoiceSize = tonumber(pr.choiceSize) end
        if tonumber(pr.opacity) then DialogueWheelE_Opacity = tonumber(pr.opacity) end
        if pr.font or pr.fontSize then
            if DWE.ApplyFont then DWE.ApplyFont() end
        end
        if pr.opacity and DWE.ApplyBubbleOpacity then DWE.ApplyBubbleOpacity() end
        -- (police, tailles et opacite : leurs controles dans les options suivent, sinon on voyait
        -- encore les anciennes valeurs, vu en jeu le 29/11)
        for _, f in ipairs(DWE.presetRefreshers or {}) do pcall(f) end
        DWE.CustomRefresh()
        return true
    end
    function DWE.CustomPresetDelete(i)
        local list = DWE.CustomPresets()
        if list[i] then table.remove(list, i) return true end
        return false
    end
    -- Couleurs de depart prises sur un autre theme (bouton "Partir du theme actuel").
    local FROM = {
        dark = { { 0.06, 0.06, 0.07 }, { 0.39, 0.39, 0.43 } }, glass = { { 0.06, 0.07, 0.08 }, { 0.73, 0.61, 0.38 } },
        halo = { { 0, 0, 0 }, { 0.2, 0.2, 0.2 } }, inkgold = { { 0.03, 0.03, 0.02 }, { 0.59, 0.48, 0.22 } },
        velin = { { 0.93, 0.84, 0.64 }, { 0.68, 0.51, 0.19 } }, arcane = { { 0.97, 0.92, 0.79 }, { 0.33, 0.44, 0.75 } },
        sylvan = { { 0.95, 0.90, 0.72 }, { 0.37, 0.46, 0.18 } }, starry = { { 0.17, 0.16, 0.30 }, { 0.80, 0.64, 0.29 } },
        parchment = { { 0.91, 0.77, 0.57 }, { 0.48, 0.33, 0.17 } }, parchment_dark = { { 0.27, 0.29, 0.30 }, { 0.53, 0.55, 0.60 } },
        folio = { { 0.81, 0.66, 0.49 }, { 0.56, 0.40, 0.26 } }, folio_dark = { { 0.03, 0.03, 0.04 }, { 0.50, 0.50, 0.55 } },
        whisper = { { 0.15, 0.06, 0.18 }, { 0.82, 0.53, 0.88 } }, emerald = { { 0.06, 0.18, 0.07 }, { 0.53, 0.88, 0.57 } },
        ruby = { { 0.18, 0.06, 0.09 }, { 0.88, 0.53, 0.60 } }, sapphire = { { 0.06, 0.13, 0.18 }, { 0.53, 0.72, 0.88 } },
        amber = { { 0.18, 0.11, 0.06 }, { 0.88, 0.69, 0.53 } }, gw2 = { { 0.10, 0.17, 0.25 }, { 0.90, 0.92, 0.95 } }, bubble_fantasy = { { 0.87, 0.77, 0.58 }, { 0.30, 0.18, 0.08 } },
    }
    function DWE.CustomFromTheme(id)
        local f = FROM[id]
        local sk = BUBBLE_SKINS[id]
        local pal = (sk and sk.palette) or (LIGHT_BACKGROUND[id] and (DWE.INK_BY[id] or WHEEL_INK)) or DWE.HDR_PALETTE[id] or WHEEL_DEFAULT
        if id == "custom" then return end
        DialogueWheelE_CustomColors = {
            bg = f and f[1] or DWE.CUSTOM_DEFAULT.bg, border = f and f[2] or DWE.CUSTOM_DEFAULT.border,
            text = { pal.normal[1], pal.normal[2], pal.normal[3] }, sel = { pal.selected[1], pal.selected[2], pal.selected[3] },
        }
        DWE.CustomRefresh()
    end
end

-- Le theme `id` s'affiche-t-il en bulle ? (sans tenir compte d'un livre ouvert)
function DWE.ThemeIsBubble(id)
    local sk = BUBBLE_SKINS[id]
    return sk ~= nil and (sk.always or DialogueWheelE_ThemeFrames ~= true)
end

-- Habillage bulle en cours (nil = pas de bulle : theme en cadre, Sans cadre ou livre ouvert).
-- Habillage bulle du theme choisi, meme en mode cadre (la bulle du chat des options).
-- Opacite du fond : celle du curseur, sauf pour les themes papier en cadre si la case "Le papier
-- reste opaque" est cochee (les bulles suivent toujours le curseur).
-- (Night Folio et Grimoire sombre n'y sont pas : ils suivent le curseur, demande de Nearyn 01/12)
DWE.PAPER_THEMES = { parchment = true, folio = true, velin = true,
    bookpaper = true, bookpaper_dark = true, dui_brown = true, dui_dark = true, arcane = true, sylvan = true }
function DWE.ThemeIsPaper(id)
    id = id or CurrentTheme()
    return DWE.PAPER_THEMES[id] == true
end
function DWE.ThemeOpacity(id)
    if DialogueWheelE_PaperOpaque == true and DWE.ThemeIsPaper(id) then return 1 end
    return tonumber(DialogueWheelE_Opacity) or 1
end
function DWE.ThemeBubbleSkin()
    return BUBBLE_SKINS[CurrentTheme()]
end
function DWE.BubbleSkin()
    if DWE.bookMode then return nil end
    local t = CurrentTheme()
    return DWE.ThemeIsBubble(t) and BUBBLE_SKINS[t] or nil
end

-- Style des bulles de choix (nil = pas de bulles : option decochee ou theme non-bulle).
function DWE.WheelPillStyle()
    if DialogueWheelE_WheelTheme ~= true then return nil end
    local sk = DWE.BubbleSkin()
    return sk and sk.pill or nil
end

-- Theme "bloc" dessine derriere la roue (nil = aucun : option decochee, Transparent ou bulle).
function DWE.WheelThemeId()
    if DialogueWheelE_WheelTheme ~= true then return nil end
    if DWE.BubbleSkin() then return nil end
    local t = CurrentTheme()
    return THEME_STYLES[t] and t or nil
end

-- Fond sombre de la roue (option) derriere des choix qui n'ont aucun fond. Ni sur les bulles de
-- choix, ni dans le bandeau Cinematique (deja sombre).
function DWE.WheelShadeId()
    if DialogueWheelE_WheelShade ~= true or DWE.WheelPillStyle() then return nil end
    -- (un theme "none" ne dessine rien derriere la roue : Cinematique a l'ancienne)
    local own = DWE.WheelThemeId()
    if own and not (THEME_STYLES[own] and THEME_STYLES[own].none) then return nil end
    if DWE.CineBand and DWE.CineBand() then return nil end
    -- Cinematique a l'ancienne : l'habillage du narrateur (bande noire, filets dores fins).
    if DWE.IsCinema and DWE.IsCinema() then return "spk_cinema" end
    return "wheel_veil"
end

function DWE.WheelPalette()
    if DWE.IsCinema and DWE.IsCinema() then return DWE.HDR_PALETTE.cinema end
    local pill = DWE.WheelPillStyle()
    if pill then return DWE.BubbleSkin().palette end
    local id = DWE.WheelThemeId()
    -- Personnalise en cadre : ses couleurs aussi (avant, surbrillance et barre restaient en or).
    if id == "custom" then return DWE.CUSTOM_PALETTE end
    if id and DWE.HDR_PALETTE[id] then return DWE.HDR_PALETTE[id] end
    return (id and LIGHT_BACKGROUND[id]) and (DWE.INK_BY[id] or WHEEL_INK) or WHEEL_DEFAULT
end

-- Fabrique les morceaux d'un fond de theme sur `owner`. Partage par le popup et Spoken.
-- Trait qui s'efface : de transparent a la couleur (rising), ou l'inverse, de gauche a droite.
function DWE.FadeTexture(t, r, g, b, a, rising)
    t:SetColorTexture(1, 1, 1, 1)
    local mk = rawget(_G, "CreateColor")
    local ok = false
    if t.SetGradient and mk then
        ok = pcall(t.SetGradient, t, "HORIZONTAL", mk(r, g, b, rising and 0 or a), mk(r, g, b, rising and a or 0))
    end
    if not ok and t.SetGradientAlpha then
        ok = pcall(t.SetGradientAlpha, t, "HORIZONTAL", r, g, b, rising and 0 or a, r, g, b, rising and a or 0)
    end
    if not ok then t:SetColorTexture(r, g, b, a * 0.6) end
    t:SetVertexColor(1, 1, 1, 1)
end
local function CreateThemeParts(owner, level)
    local parts = {
        bg = owner:CreateTexture(nil, "BACKGROUND", nil, -6),
        top = owner:CreateTexture(nil, "BACKGROUND", nil, -6),
        bot = owner:CreateTexture(nil, "BACKGROUND", nil, -6),
        top2 = owner:CreateTexture(nil, "BACKGROUND", nil, -6),
        bot2 = owner:CreateTexture(nil, "BACKGROUND", nil, -6),
        div = owner:CreateTexture(nil, "BORDER"),
        border = CreateFrame("Frame", nil, owner, "BackdropTemplate"),
        slice = owner:CreateTexture(nil, "BACKGROUND", nil, -6),
        decor = owner:CreateTexture(nil, "BACKGROUND", nil, -5),
    }
    parts.owner = owner
    parts.border:SetFrameLevel(level or owner:GetFrameLevel())
    parts.border:EnableMouse(false)
    parts.list = { parts.bg, parts.top, parts.bot, parts.top2, parts.bot2, parts.div, parts.border, parts.slice, parts.decor }
    return parts
end

DWE.CreateThemeParts = CreateThemeParts
-- Dessine le theme `id` autour de `content`. `divAnchor` : region sous laquelle placer le
-- trait de titre. Renvoie la config du theme (nil pour Transparent).
local PaintThemeParts

-- Les themes dont le dessin depend de la taille du cadre (marges calculees, motif centre)
-- sont redessines quand le texte change la taille du cadre.
local function WatchSize(parts, content)
    if parts.sizeHooked then return end
    parts.sizeHooked = true
    content:HookScript("OnSizeChanged", function()
        local cfg = parts.lastId and THEME_STYLES[parts.lastId]
        if cfg and (cfg.clear or cfg.decor) then
            PaintThemeParts(parts, content, parts.lastDiv, parts.lastId)
        end
    end)
end

-- Efface un fond de theme. Oublie aussi le theme : sinon un changement de taille du cadre
-- (WatchSize) redessinerait l'ancien theme, et deux themes se retrouveraient melanges.
function DWE.PaintThemeParts(...) return PaintThemeParts(...) end
local function ClearThemeParts(parts)
    parts.lastId, parts.lastDiv = nil, nil
    for _, r in ipairs(parts.list) do r:Hide() end
end
DWE.ClearThemeParts = ClearThemeParts

-- Trait sous le titre : fondu aux deux bouts (comme le filet du theme Cinematique), avec un peu
-- d'air au-dessus et en dessous (Nearyn 08/12 ; avant : trait plein colle au titre et au texte).
DWE.TITLE_RULE_UP, DWE.TITLE_RULE_DOWN = 4, 5
-- Couleur du trait : celle du titre (le trait lui appartient) ; plus marque sur les parchemins,
-- ou le fondu le rendait presque invisible (Nearyn 08/12).
DWE.TITLE_RULE_ALPHA = { velin = 0.85, arcane = 0.8, sylvan = 0.8, parchment = 0.7, folio = 0.75 }
function DWE.PaintTitleRule(parts, content, divAnchor, cfg)
    local d = cfg.div
    local h = cfg.hdr or d
    local a0 = d[4] or 1
    local color = { h[1], h[2], h[3], a0 > 0 and (DWE.TITLE_RULE_ALPHA[parts.lastId] or a0) or 0 }
    local div = parts.div
    div:ClearAllPoints()
    div:SetHeight(1)
    div:SetPoint("LEFT", content, "LEFT", 0, 0)
    div:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    div:SetPoint("TOP", divAnchor, "BOTTOM", 0, -4 - DWE.TITLE_RULE_UP)
    -- (une image en degrade, teintee : un vrai fondu continu ; en morceaux, on voyait les
    -- marches, Nearyn 08/12)
    local r, g, b, a = color[1], color[2], color[3], color[4] or 1
    div:SetTexture(ADDON_PATH .. "TitleRule.png")
    div:SetTexCoord(0, 1, 0, 1)
    div:SetVertexColor(r, g, b, a)
    div:SetShown(a > 0)
    parts.ruleOn = a > 0
end
-- Ecart entre le titre et le texte du cadre : plus grand quand le trait est dessine.
function DWE.TitleGap()
    return 8 + ((DWE.titleRuleOn and not textBox.dweBook) and (DWE.TITLE_RULE_UP + DWE.TITLE_RULE_DOWN) or 0)
end
function PaintThemeParts(parts, content, divAnchor, id)
    parts.lastId, parts.lastDiv = id, divAnchor
    parts.ruleOn = nil
    for _, r in ipairs(parts.list) do r:Hide() end
    if parts.nine then parts.nine:Hide() end
    parts.border:SetAlpha(1)
    local cfg = THEME_STYLES[id]
    if not cfg then return nil end
    if cfg.none then return cfg end
    local op = DWE.ThemeOpacity(id)
    local bg, top, bot, div = parts.bg, parts.top, parts.bot, parts.div

    if cfg.bg then
        bg:ClearAllPoints()
        bg:SetPoint("TOPLEFT", content, "TOPLEFT", -11, 11)
        bg:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 11, -11)
        bg:SetColorTexture(cfg.bg[1], cfg.bg[2], cfg.bg[3], cfg.bg[4] * op)
        bg:SetTexCoord(0, 1, 0, 1)
        bg:SetVertexColor(1, 1, 1, 1)
        bg:Show()
        if cfg.rules then
            -- filets fins sur les bords haut et bas (bande de film) ; pales, ils s'effacent vers
            -- les deux bouts (deux moities en degrade, comme le filet du bandeau, Nearyn 06/12)
            -- (meme eclat que le filet du bandeau Cinematique, sans l'opacite du fond : il
            -- disparaissait presque sur le narrateur, Nearyn 06/12)
            -- (en morceaux d'opacite decroissante vers les bouts : le degrade de texture restait
            -- sans effet sur la fenetre du narrateur, trait plein, 06/12)
            local r, g, b, a = cfg.rules[1], cfg.rules[2], cfg.rules[3], DWE.CINE_SEP_ALPHA or 0.3
            local N = 16
            parts.seg = parts.seg or {}
            local okW, bw = pcall(bg.GetWidth, bg)
            bw = (okW and type(bw) == "number" and bw > 0) and bw or 400
            local sw = bw / N
            for k = 1, 2 * N do
                local t = parts.seg[k]
                if not t then
                    t = parts.owner:CreateTexture(nil, "BACKGROUND", nil, -5)
                    parts.seg[k] = t
                    parts.list[#parts.list + 1] = t
                end
                local i = (k - 1) % N
                local f = 1 - math.abs((i + 0.5) / N * 2 - 1) -- 0 aux bouts, 1 au milieu
                t:ClearAllPoints()
                t:SetSize(sw, 1)
                t:SetColorTexture(r, g, b, a * f)
                if k <= N then
                    t:SetPoint("BOTTOMLEFT", bg, "TOPLEFT", i * sw, -1)
                else
                    t:SetPoint("TOPLEFT", bg, "BOTTOMLEFT", i * sw, 1)
                end
                t:Show()
            end
        end
        if cfg.noBorder then return cfg end
        local border = parts.border
        border:ClearAllPoints()
        border:SetPoint("TOPLEFT", content, "TOPLEFT", -14, 14)
        border:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 14, -14)
        border:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
        border:SetBackdropBorderColor(unpack(cfg.border))
        border:Show()
        return cfg
    end
    -- GW2 UI installe : ses propres images de bulle (lecteur Spoken, cadres).
    if cfg.gw2native and DWE.GW2_ON then
        if not parts.gw2 then
            parts.gw2 = DWE.Gw2Decor(parts.border:GetParent(), "BACKGROUND", -6)
            for _, t in ipairs(parts.gw2.list) do parts.list[#parts.list + 1] = t end
        end
        local pl, pt, pr, pb = unpack(cfg.pad)
        DWE.Gw2Place(parts.gw2, content, -pl, -pt, -pr, -pb, true)
        DWE.Gw2Color(parts.gw2, 1, nil, op)
        return cfg
    end
    -- Bulle de discussion du jeu (theme Bulle d'Azeroth) : son cadre "ChatBubble" si le jeu l'a,
    -- sinon ses anciennes images de bulle.
    if cfg.chatbubble then
        local border = parts.border
        border:ClearAllPoints()
        border:SetPoint("TOPLEFT", content, "TOPLEFT", -14, 14)
        border:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 14, -14)
        border:SetAlpha(op)
        local nine = rawget(_G, "NineSliceUtil")
        local done = false
        if nine and nine.ApplyLayoutByName and not parts.legacyBubble then
            if not parts.nine then
                parts.nine = CreateFrame("Frame", nil, border)
                parts.nine:SetAllPoints(border)
            end
            done = pcall(nine.ApplyLayoutByName, parts.nine, "ChatBubble")
            parts.legacyBubble = not done or nil
        end
        if parts.nine then parts.nine:SetShown(done) end
        -- A la taille de la bulle de dialogue : le lecteur Spoken est dessine plus petit (son
        -- echelle), son contour serait sinon plus fin et ses coins moins arrondis.
        local k = 1
        local okB, bs = pcall(function() return (DWE.bubble or UIParent):GetEffectiveScale() end)
        local okO, os = pcall(border.GetEffectiveScale, border)
        if okB and okO and type(bs) == "number" and type(os) == "number" and os > 0 then k = bs / os end
        if done then
            border:SetBackdrop(nil)
            if parts.nine.SetScale then parts.nine:SetScale(k) end
            parts.nine:ClearAllPoints()
            parts.nine:SetAllPoints(border)
        else
            local e = 16 * k
            border:SetBackdrop({ bgFile = "Interface\\Tooltips\\ChatBubble-Background",
                edgeFile = "Interface\\Tooltips\\ChatBubble-Backdrop", tile = true, tileSize = e, edgeSize = e,
                insets = { left = 6 * k, right = 6 * k, top = 6 * k, bottom = 6 * k } })
        end
        border:Show()
        return cfg
    end

    local r, g, b, a = cfg.tint[1], cfg.tint[2], cfg.tint[3], cfg.tint[4] * op
    if cfg.slice then
        local sl = parts.slice
        local pl, pt, pr, pb = unpack(cfg.pad)
        -- Image de bulle : dessinee a la taille de la bulle de dialogue (meme epaisseur de contour,
        -- memes coins), meme si la fenetre qui la porte est plus petite (lecteur Spoken).
        local k = 1
        if cfg.matchBubble then
            if not parts.bholder then
                local owner = parts.border:GetParent()
                parts.bholder = CreateFrame("Frame", nil, owner)
                parts.bholder:SetAllPoints(owner)
                parts.bholder:SetFrameLevel(parts.border:GetFrameLevel())
                parts.bholder:EnableMouse(false)
                parts.bslice = parts.bholder:CreateTexture(nil, "BACKGROUND", nil, -6)
                parts.list[#parts.list + 1] = parts.bslice
            end
            parts.bholder:SetScale(1)
            local okB, bs = pcall(function() return (DWE.bubble or UIParent):GetEffectiveScale() end)
            local okO, os = pcall(parts.bholder.GetEffectiveScale, parts.bholder)
            if okB and okO and type(bs) == "number" and type(os) == "number" and os > 0 then k = bs / os end
            parts.bholder:SetScale(k)
            sl = parts.bslice
        end
        sl:ClearAllPoints()
        sl:SetPoint("TOPLEFT", content, "TOPLEFT", -pl / k, pt / k)
        sl:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", pr / k, -pb / k)
        sl:SetTexture(cfg.tex)
        sl:SetTexCoord(0, 1, 0, 1)
        if sl.SetTextureSliceMargins then
            pcall(sl.SetTextureSliceMargins, sl, unpack(cfg.slice))
            if sl.SetTextureSliceMode then pcall(sl.SetTextureSliceMode, sl, cfg.tile and 1 or 0) end
        end
        sl:SetVertexColor(r, g, b, a)
        sl:Show()
        -- Second calque (contour) teint a part : theme Personnalise.
        if cfg.edgeTex then
            parts.edges = parts.edges or {}
            local eg = parts.edges[sl]
            if not eg then
                eg = sl:GetParent():CreateTexture(nil, "BACKGROUND", nil, -5)
                parts.edges[sl] = eg
                parts.list[#parts.list + 1] = eg
            end
            eg:ClearAllPoints()
            eg:SetAllPoints(sl)
            eg:SetTexture(cfg.edgeTex)
            eg:SetTexCoord(0, 1, 0, 1)
            if eg.SetTextureSliceMargins then
                pcall(eg.SetTextureSliceMargins, eg, unpack(cfg.slice))
                if eg.SetTextureSliceMode then pcall(eg.SetTextureSliceMode, eg, 0) end
            end
            local e = cfg.edgeTint or { 1, 1, 1, 1 }
            eg:SetVertexColor(e[1], e[2], e[3], (e[4] or 1) * op)
            eg:Show()
        end
        if cfg.decor then
            local okW, cw = pcall(content.GetWidth, content)
            local okH, ch = pcall(content.GetHeight, content)
            cw = (okW and type(cw) == "number") and cw or 200
            ch = (okH and type(ch) == "number") and ch or 80
            local size = math.min(cw + pl + pr, ch + pt + pb) * cfg.decor.size
            local dc = parts.decor
            dc:ClearAllPoints()
            dc:SetPoint("CENTER", content, "CENTER", 0, 0)
            dc:SetSize(size, size)
            dc:SetTexture(cfg.decor.tex)
            dc:SetVertexColor(1, 1, 1, cfg.decor.alpha * op)
            dc:Show()
        end
        WatchSize(parts, content)
        if divAnchor then
            DWE.PaintTitleRule(parts, content, divAnchor, cfg)
        end
        return cfg
    end
    bg:ClearAllPoints()
    bg:SetTexture(cfg.tex)
    bg:SetVertexColor(r, g, b, a)
    if cfg.bands then
        local y0, y1, y2, y3 = unpack(cfg.bands)
        local x1, x2 = unpack(cfg.xcoord or { 0, 1 })
        local il, it, ir, ib = unpack(cfg.inset)
        bg:SetPoint("TOPLEFT", content, "TOPLEFT", -il, it)
        bg:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", ir, -ib)
        bg:SetTexCoord(x1, x2, y1, y2)
        top:ClearAllPoints()
        top:SetHeight(cfg.cap)
        top:SetPoint("BOTTOMLEFT", bg, "TOPLEFT", 0, 0)
        top:SetPoint("BOTTOMRIGHT", bg, "TOPRIGHT", 0, 0)
        top:SetTexture(cfg.tex)
        top:SetTexCoord(x1, x2, y0, y1)
        top:SetVertexColor(r, g, b, a)
        bot:ClearAllPoints()
        bot:SetHeight(cfg.cap)
        bot:SetPoint("TOPLEFT", bg, "BOTTOMLEFT", 0, 0)
        bot:SetPoint("TOPRIGHT", bg, "BOTTOMRIGHT", 0, 0)
        bot:SetTexture(cfg.tex)
        bot:SetTexCoord(x1, x2, y2, y3)
        bot:SetVertexColor(r, g, b, a)
        top:Show()
        bot:Show()
    else
        local cl, ct, cr, cb = unpack(cfg.clear)
        local mx, my = cfg.margin[1], cfg.margin[2]
        local okW, cw = pcall(content.GetWidth, content)
        local okH, ch = pcall(content.GetHeight, content)
        cw = (okW and type(cw) == "number") and cw or 300
        ch = (okH and type(ch) == "number") and ch or 100
        -- largeur totale W : W = cw + 2*mx + (cl+cr)*W ; idem en hauteur.
        local W = (cw + 2 * mx) / (1 - cl - cr)
        local H = (ch + 2 * my) / (1 - ct - cb)
        bg:SetPoint("TOPLEFT", content, "TOPLEFT", -(mx + cl * W), my + ct * H)
        bg:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", mx + cr * W, -(my + cb * H))
        bg:SetTexCoord(unpack(cfg.coord))
        WatchSize(parts, content)
    end
    bg:Show()

    if divAnchor then
        DWE.PaintTitleRule(parts, content, divAnchor, cfg)
    end
    return cfg
end

local textParts = CreateThemeParts(textBox)

local function ApplyBodyColor()
    if DWE.hasDialogueText then
        local cfg = THEME_STYLES[CurrentTheme()]
        textBody:SetTextColor(unpack(cfg and cfg.body or { 0.95, 0.92, 0.85 }))
    else
        textBody:SetTextColor(0.6, 0.6, 0.6)
    end
end

function DWE.IsCinema()
    return CurrentTheme() == "cinema"
end
function DWE.ThemeId() return CurrentTheme() end

-- Police a utiliser : celle du theme (Encre et or, Cinematique) tant que le joueur garde la
-- police par defaut ; sinon celle qu'il a choisie.
-- Police choisie par le joueur (autre que celle par defaut) : elle s'applique partout, bulles du
-- jeu comprises (avant, les bulles "jeu", PNJ et murmure gardaient la police de Blizzard).
function DWE.FontChosen()
    local u = DialogueWheelE_Font
    return u ~= nil and u ~= "friz" and not DWE.IS_CJK
end

function DWE.ThemeFontId()
    local u = DialogueWheelE_Font
    if u == nil or u == "friz" then
        local cfg = THEME_STYLES[CurrentTheme()]
        if cfg and cfg.font then return cfg.font end
    end
    return u or "friz"
end

-- Ecart entre le contenu et le coin visible du cadre d'un theme (la poignee de taille s'y pose).
-- gripIn : partie du bord qui reste presque transparente (halo flou), la poignee la saute.
-- Debord du dessin d'un theme autour de son cadre (gauche, haut, droite, bas).
function DWE.ThemeArtPad(cfg)
    if not cfg or cfg.none then return 0, 0, 0, 0 end
    if cfg.pad then return cfg.pad[1], cfg.pad[2], cfg.pad[3], cfg.pad[4] end
    if cfg.bg then return 14, 14, 14, 14 end
    if cfg.inset then return cfg.inset[1], (cfg.cap or 0) + cfg.inset[2], cfg.inset[3], (cfg.cap or 0) + cfg.inset[4] end
    if cfg.margin then return cfg.margin[1], cfg.margin[2], cfg.margin[1], cfg.margin[2] end
    return 0, 0, 0, 0
end
function DWE.ThemeGripPad(cfg)
    local pad = cfg and (cfg.pad or (cfg.bg and { 11, 11, 11, 11 }) or (cfg.inset and { 0, 0, cfg.inset[3], (cfg.cap or 0) }))
    if not pad then return 0, 0 end
    local gin = cfg.gripIn or 0
    return math.max(0, pad[3] - gin), math.max(0, pad[4] - gin)
end
function DWE.ApplyTextTheme()
    local cfg = PaintThemeParts(textParts, textBox, textHeader, CurrentTheme())
    DWE.titleRuleOn = textParts.ruleOn and true or nil
    if not textBox.dweBook then
        textBody:ClearAllPoints()
        textBody:SetPoint("TOPLEFT", textHeader, "BOTTOMLEFT", 0, -DWE.TitleGap())
        textBody:SetPoint("TOPRIGHT", textHeader, "BOTTOMRIGHT", 0, -DWE.TitleGap())
        textBox.dweGripX, textBox.dweGripY = DWE.ThemeGripPad(cfg)
        textBox.dweGripAnchor, textBox.dweNoGrip = nil, nil
        -- Tout le cadre dessine se prend a la souris, bords compris (avant : seule la zone du
        -- texte, le clic sur le bord passait au travers, Nearyn 08/12).
        if textBox.SetHitRectInsets then
            local l, t, r, b = DWE.ThemeArtPad(cfg)
            textBox:SetHitRectInsets(-l, -r, -t, -b)
        end
        if DWE.SetGripCorner then DWE.SetGripCorner(textBox, "BOTTOMRIGHT") end
    end
    local just = (cfg and cfg.center) and "CENTER" or "LEFT"
    textHeader:SetJustifyH(just)
    textBody:SetJustifyH(just)
    local shadow = cfg and cfg.shadow or 1
    textHeader:SetTextColor(unpack(cfg and cfg.hdr or { 1, 0.85, 0.15 }))
    textHeader:SetShadowColor(0, 0, 0, 1)
    textHeader:SetShadowOffset(shadow, -shadow)
    textBody:SetShadowOffset(shadow, -shadow)
    ApplyBodyColor()
end

--------------------------------------------------------------------------------
-- Polices
--------------------------------------------------------------------------------

-- cyr = la police contient l'alphabet cyrillique (client russe).
-- Les clients coreen et chinois gardent toujours la police du jeu.
local FONTS = {
    { id = "friz", name = "Friz Quadrata", path = STANDARD_TEXT_FONT, cyr = true, default = true },
    { id = "morpheus", name = "Morpheus", path = "Fonts\\MORPHEUS.TTF", cyrPath = "Fonts\\MORPHEUS_CYR.TTF" },
    { id = "skurri", name = "Skurri", path = "Fonts\\SKURRI.TTF", cyrPath = "Fonts\\SKURRI_CYR.TTF" },
    { id = "arial", name = "Arial Narrow", path = "Fonts\\ARIALN.TTF", cyr = true },
    { id = "crimson", name = "Crimson Pro", path = ADDON_PATH .. "Fonts\\CrimsonPro-Regular.ttf" },
    { id = "baskerville", name = "Libre Baskerville", path = ADDON_PATH .. "Fonts\\LibreBaskerville-Regular.ttf" },
    { id = "lora", name = "Lora", path = ADDON_PATH .. "Fonts\\Lora-Regular.ttf", cyr = true },
    { id = "youngserif", name = "Young Serif", path = ADDON_PATH .. "Fonts\\YoungSerif-Regular.ttf" },
    { id = "plexserif", name = "IBM Plex Serif", path = ADDON_PATH .. "Fonts\\IBMPlexSerif-Regular.ttf", cyr = true },
    { id = "handwriting", name = "Nothing You Could Do", path = ADDON_PATH .. "Fonts\\NothingYouCouldDo-Regular.ttf" },
}
DWE.FONTS = FONTS

-- Chemin utilisable pour cette police dans la langue du client.
local function FontPath(id)
    if DWE.IS_CJK then return STANDARD_TEXT_FONT end
    for _, f in ipairs(FONTS) do
        if f.id == id then
            if DWE.IS_CYRILLIC then
                if f.cyrPath then return f.cyrPath end
                if not f.cyr then return STANDARD_TEXT_FONT end
            end
            return f.path
        end
    end
    return STANDARD_TEXT_FONT
end
DWE.FontPath = FontPath

-- SetFont avec repli sur la police du jeu si le fichier est introuvable.
local function SafeSetFont(fs, path, size, flags)
    fs:SetFont(path, size, flags or "")
    if not fs:GetFont() then fs:SetFont(STANDARD_TEXT_FONT, size, flags or "") end
end
DWE.SafeSetFont = SafeSetFont

function DWE.ApplyFont()
    local path = FontPath(DWE.ThemeFontId())
    local sz = tonumber(DialogueWheelE_FontSize) or 13
    SafeSetFont(textHeader, path, sz + 3)
    SafeSetFont(textBody, path, sz)
    if DWE.QuestLineFonts then DWE.QuestLineFonts() end
    -- Police ou taille changee dialogue ouvert : bulle, cadre du texte et choix suivent tout de suite.
    if choiceBox:IsShown() then
        DWE.UpdateVisuals()
        DWE.UpdateTextPanelVisuals()
        -- La bulle prend sa police dans SetShown : sans cet appel, elle gardait l'ancienne police
        -- jusqu'au dialogue suivant (vu en jeu le 27/11).
        if DWE.bubble and DWE.bubble:IsShown() and DWE.Bubble and DWE.Bubble.SetShown then
            DWE.Bubble.SetShown(true)
        end
        if DWE.Bubble and DWE.Bubble.Refit then DWE.Bubble.Refit() end
    elseif textBox:IsShown() then
        DWE.UpdateTextPanelVisuals()
    end
    -- La fenetre de Spoken habillee par le theme prend aussi la police.
    if DWE.PaintSpokenMinimal then pcall(DWE.PaintSpokenMinimal) end
end

-- Les cadres ne sont plus zoomes : leur taille se regle avec les poignees, la police avec
-- l'option "Taille de police". (Les anciennes echelles sauvegardees sont ignorees.)
function DWE.ApplyScale()
    textBox:SetScale(1)
    choiceBox:SetScale(1)
    if DWE.bubble then DWE.bubble:SetScale(1) end
    if DWE.Repin then DWE.Repin() end
end

--------------------------------------------------------------------------------
-- Masquage de DialogueUI / Spoken / fenetres Blizzard pendant le popup
--------------------------------------------------------------------------------
-- Les fenetres ne sont jamais fermees : on les rend invisibles (alpha 0) et on les
-- rend visibles a nouveau quand le popup se ferme ou que l'on reclique sur "Dialogue".
--  * fenetres Blizzard (GossipFrame, QuestFrame, ItemTextFrame) : invisibles tant que la
--    roue est affichee ;
--  * fenetres DialogueUI / Spoken (noms commencant par "DUI" ou "Spoken") : invisibles tant
--    que la roue est affichee ET que le popup perso est actif.

local hookedFrames = {}
local fadeHold = false -- garde le masquage pendant l'animation de fermeture de Spoken

local function IsSafeFrame(frame)
    if type(frame) ~= "table" then return false end
    if frame.IsForbidden and frame:IsForbidden() then return false end
    return frame.SetAlpha ~= nil and frame.GetAlpha ~= nil
end

-- Faut-il masquer ? alwaysWithWheel = vrai pour les fenetres Blizzard.
-- Livre affiche par l'addon : le texte est montre sauf si le joueur passe a la vue "Spoken".
function DWE.BookByAddon()
    return DWE.bookMode and DWE.BookStyleNow() == "addon"
end
function DWE.TextWanted()
    if DWE.BookByAddon() then return not DWE.bookSpokenView end
    -- Theme DialogueUI : le texte du PNJ est sur le parchemin de DialogueUI.
    if DWE.ConvToDUI and DWE.ConvToDUI() then return false end
    return DialogueWheelE_ShowText == true
end

-- La petite fenetre de Spoken (la carte) n'est pas cachee par transparence : Spoken la cache
-- lui-meme (voir DWE.HookSpokenStyles, DialogCovers), boutons et portrait compris. Cachee par
-- transparence, elle laissait des boutons invisibles, son portrait et attrapait le curseur.
local function ShouldHide(alwaysWithWheel, frame)
    if DWE.spokenCoversOwn and frame ~= nil and frame == rawget(_G, "SpokenMinimalPlayerFrame") then return false end
    -- Sous-titres de Spoken poses dans le narrateur de Storytale : c'est le narrateur qui se montre
    -- ou se cache. Caches a part, ils restaient invisibles 0,6 s apres la fermeture d'une plaque
    -- (narrateur vide, Nearyn 09/12).
    if frame ~= nil and frame == rawget(_G, "SpokenTranscriptFrame") and DWE.Narrator and DWE.Narrator.captions
        and frame.GetParent and frame:GetParent() == DWE.Narrator.captions then return false end
    return DWE.ShouldHideCore(alwaysWithWheel, frame)
end
-- Spoken doit-il cacher sa petite fenetre ? (memes regles que les autres fenetres de Spoken)
function DWE.SpokenMinimalHidden()
    local f = rawget(_G, "SpokenMinimalPlayerFrame")
    return DWE.ShouldHideCore(false, f) and true or false
end
function DWE.ShouldHideCore(alwaysWithWheel, frame)
    -- Lecteur de Spoken qui n'aurait a montrer qu'une ligne a la demande : cache (un petit
    -- bouton de Storytale le remplace).
    if DWE.spokenHeldHide and frame and frame.GetName then
        local okN, name = pcall(frame.GetName, frame)
        if okN and type(name) == "string" and name:find("^Spoken.*Player") then return true end
    end
    if DWE.duiHoldUntil and frame and frame.GetName and GetTime and GetTime() < DWE.duiHoldUntil then
        local okN, name = pcall(frame.GetName, frame)
        if okN and type(name) == "string" and name:find("^DUI") then return true end
    end
    -- Maitre de vol en conversation, "Montrez-moi la carte" : la carte se montre aussitot, sans
    -- attendre la fin du fondu de la roue (elle arrivait ~2 s apres, Nearyn 17/12).
    if frame ~= nil and frame == rawget(_G, "TaxiFrame") and DWE.flightTalk and DWE.flightTalk.map then return false end
    if not (choiceBox:IsShown() or fadeHold) then return false end
    -- Un livre lu a voix haute sans son livre a l'ecran : le lecteur Spoken reste toujours visible.
    if not alwaysWithWheel and DWE.SpokenFocus and DWE.SpokenFocus.ForeignSpeaking
        and DWE.SpokenFocus.ForeignSpeaking() then
        local okN, name = pcall(frame and frame.GetName or function() end, frame)
        local isDUI = okN and type(name) == "string" and name:find("^DUI")
        if not isDUI then return false end
    end
    if alwaysWithWheel then return true end
    if DWE.BookByAddon() then
        -- Le livre de DialogueUI ne se montre jamais pendant un livre de l'addon.
        local ok, name = pcall(frame and frame.GetName or function() end, frame)
        if ok and type(name) == "string" and name:find("^DUI") then return true end
    end
    return DWE.TextWanted()
end

-- Une fenetre de DialogueUI cachee par transparence attrape encore la souris (son livre, au
-- premier plan, empechait de deplacer le notre) : on la rend traversable le temps qu'elle est
-- cachee, enfants compris.
function DWE.CutMouse(frame, cut)
    if (frame.dweMouseCut or false) == cut then return end
    frame.dweMouseCut = cut
    local function Walk(f)
        if (f.IsForbidden and f:IsForbidden()) or (f.IsProtected and f:IsProtected()) then return end
        if cut then
            if f.IsMouseEnabled and f:IsMouseEnabled() then f.dweMouseWas = true; f:EnableMouse(false) end
            if f.IsMouseWheelEnabled and f:IsMouseWheelEnabled() then f.dweWheelWas = true; f:EnableMouseWheel(false) end
        else
            if f.dweMouseWas then f.dweMouseWas = nil; f:EnableMouse(true) end
            if f.dweWheelWas then f.dweWheelWas = nil; f:EnableMouseWheel(true) end
        end
        if f.GetChildren then
            for _, c in ipairs({ f:GetChildren() }) do pcall(Walk, c) end
        end
    end
    pcall(Walk, frame)
end
function DWE.IsDUIFrame(frame)
    if frame.dweIsDUI == nil then
        local ok, name = pcall(frame.GetName, frame)
        frame.dweIsDUI = (ok and type(name) == "string" and name:find("^DUI")) and true or false
    end
    return frame.dweIsDUI
end
-- Fenetre de Spoken (ses lecteurs) : cachee par transparence, comme celles de DialogueUI.
function DWE.IsSpokenFrame(frame)
    if frame.dweIsSpoken == nil then
        local ok, name = pcall(frame.GetName, frame)
        frame.dweIsSpoken = (ok and type(name) == "string" and name:find("^Spoken")) and true or false
    end
    return frame.dweIsSpoken
end
-- Les portraits 3D (modeles) ne prennent pas la transparence de leur fenetre : un lecteur cache
-- laissait son portrait flotter a l'ecran. On les cache avec lui.
local MODEL_TYPES = { PlayerModel = true, Model = true, ModelScene = true, DressUpModel = true, CinematicModel = true }
function DWE.HideModels(frame, hidden)
    if (frame.dweModelsHidden or false) == hidden then return end
    frame.dweModelsHidden = hidden
    local function Walk(f, depth)
        if depth > 6 or (f.IsForbidden and f:IsForbidden()) then return end
        local okT, t = pcall(f.GetObjectType, f)
        if okT and MODEL_TYPES[t] then
            if hidden then
                f.dweModelAlpha = f.dweModelAlpha or f:GetAlpha()
                f:SetAlpha(0)
            elseif f.dweModelAlpha then
                f:SetAlpha(f.dweModelAlpha)
                f.dweModelAlpha = nil
            end
        end
        if f.GetChildren then
            for _, c in ipairs({ f:GetChildren() }) do pcall(Walk, c, depth + 1) end
        end
    end
    pcall(Walk, frame, 0)
end
-- Cachee : traversable par la souris (sinon des boutons invisibles attrapaient les clics et les
-- infobulles) et sans portrait flottant ; remontree : tout revient.
function DWE.HideExtras(frame, hidden)
    if DWE.IsDUIFrame(frame) then DWE.CutMouse(frame, hidden) return end
    -- Portrait 3D qu'un addon pose sur la fenetre de dialogue du jeu (GW2 UI) : il ne prend pas
    -- la transparence de la fenetre et restait a l'ecran au-dessus de la roue.
    if frame == rawget(_G, "GossipFrame") or frame == rawget(_G, "QuestFrame") then
        DWE.HideModels(frame, hidden)
        -- (le portrait de GW2 UI : la transparence ne suffit pas a un modele 3D, il est cache
        -- pour de bon, et recache si GW2 UI le remontre pendant la conversation)
        local gw = frame == rawget(_G, "GossipFrame") and rawget(_G, "GwGossipModelFrame")
        if type(gw) == "table" and gw.Hide then
            DWE.gwPortraitHidden = hidden or nil
            if not gw.dweHooked and gw.HookScript then
                gw.dweHooked = true
                gw:HookScript("OnShow", function(self) if DWE.gwPortraitHidden then self:Hide() end end)
            end
            if hidden then
                if gw:IsShown() then gw.dweWasShown = true; gw:Hide() end
            elseif gw.dweWasShown then
                gw.dweWasShown = nil
                gw:Show()
            end
        end
    end
    -- Fenetre de livre du jeu, invisible sous le livre de Storytale : les boutons que Spoken
    -- Readables y pose (Lire / Arreter, Compendium) restaient actifs, invisibles. La navigation
    -- manette du jeu (et la souris) s'y posait, et leur infobulle ("Stop reading this")
    -- apparaissait un instant a gauche de l'ecran. Ils sont caches tant que la fenetre l'est.
    if frame == rawget(_G, "ItemTextFrame") then
        DWE.itfCut = hidden or nil
        -- Spoken avec SetBookButtonsHidden (#1398) : il cache et rend ses boutons lui-meme.
        local sp = rawget(_G, "Spoken")
        if type(sp) == "table" and type(sp.SetBookButtonsHidden) == "function" then
            pcall(sp.SetBookButtonsHidden, sp, hidden and true or false)
            return
        end
        local sr = rawget(_G, "SpokenReadables")
        if type(sr) ~= "table" then return end
        for _, b in ipairs({ sr.playButton, sr.openButton }) do
            if type(b) == "table" and b.Hide then
                if not b.dweShowHooked and hooksecurefunc then
                    b.dweShowHooked = true
                    hooksecurefunc(b, "Show", function(self) if DWE.itfCut then self:Hide() end end)
                    if b.SetShown then
                        hooksecurefunc(b, "SetShown", function(self, on) if on and DWE.itfCut then self:Hide() end end)
                    end
                end
                if hidden then b:Hide() end
            end
        end
        -- Fenetre du jeu visible a nouveau : Spoken Readables remet ses boutons comme il faut.
        if not hidden and type(sr.RefreshPlayButton) == "function" then pcall(sr.RefreshPlayButton, sr) end
        return
    end
    if DWE.IsSpokenFrame(frame) then
        DWE.CutMouse(frame, hidden)
        DWE.HideModels(frame, hidden)
    end
end
local function ApplyAlpha(frame, alwaysWithWheel)
    if not IsSafeFrame(frame) then return end
    local a = ShouldHide(alwaysWithWheel, frame) and 0 or 1
    if frame:GetAlpha() ~= a then frame:SetAlpha(a) end
    DWE.HideExtras(frame, a == 0)
end
local function WatchFrame(frame, alwaysWithWheel)
    if not IsSafeFrame(frame) or hookedFrames[frame] then return end
    hookedFrames[frame] = true
    hooksecurefunc(frame, "SetAlpha", DWE.Prof("masquage DialogueUI/Spoken", function(s, a)
        if a > 0 and ShouldHide(alwaysWithWheel, s) then
            s:SetAlpha(0)
            DWE.HideExtras(s, true)
        elseif a > 0 and (s.dweMouseCut or s.dweModelsHidden or (DWE.itfCut and s == rawget(_G, "ItemTextFrame"))) then
            DWE.HideExtras(s, false)
        end
    end))
    if frame.HookScript then
        frame:HookScript("OnShow", function(s) ApplyAlpha(s, alwaysWithWheel) end)
    end
end

-- Echap pour une fenetre de l'addon, sans UISpecialFrames (le jeu lit cette liste dans du code
-- protege : nos noms y propageaient la "contamination" jusqu'a la navigation manette). Le cadre,
-- affiche, recoit les touches avant le jeu : il garde Echap, laisse passer tout le reste.
-- En combat, le jeu interdit de garder une touche : Echap passe aussi au jeu.
function DWE.EscapeKeys(fr, onEscape)
    if not (fr and fr.EnableKeyboard) then return end
    fr:EnableKeyboard(true)
    if fr.SetPropagateKeyboardInput then pcall(fr.SetPropagateKeyboardInput, fr, true) end
    fr:SetScript("OnKeyDown", function(self, key)
        local mine = key == "ESCAPE"
        if self.SetPropagateKeyboardInput and not InCombatLockdown() then
            pcall(self.SetPropagateKeyboardInput, self, not mine)
        end
        if mine then onEscape(self) end
    end)
end

-- Cache / remontre les lecteurs de Spoken (bascule "rien que des lignes a la demande").
function DWE.SetSpokenHeldHide(on)
    on = on and true or nil
    if DWE.spokenHeldHide == on then return end
    DWE.spokenHeldHide = on
    for _, n in ipairs({ "SpokenMinimalPlayerFrame", "SpokenDialogueUIPlayerFrame" }) do
        local fr = rawget(_G, n)
        if IsSafeFrame(fr) then
            WatchFrame(fr, false)
            ApplyAlpha(fr, false)
        end
    end
    if DWE.RefreshHiddenFrames then DWE.RefreshHiddenFrames() end
end

-- Surveille une fenetre : si son addon remet son alpha au-dessus de 0 alors qu'elle doit
-- etre cachee, on la recache aussitot.
-- (TaxiFrame : maitre de vol en conversation, la carte reste ouverte sous la roue)
local BLIZZ_FRAMES = { "GossipFrame", "QuestFrame", "ItemTextFrame", "GuildRegistrarFrame", "TaxiFrame" }
local addonFrames = {}
local scanned = {}

-- Cherche les fenetres nommees de DialogueUI et Spoken. Relance a chaque ouverture de la
-- roue car Spoken cree certaines fenetres plus tard (a la premiere replique).
-- Parcourir _G coute cher avec beaucoup d'addons : on ne lit que la premiere lettre (sans creer
-- de texte), et apres le premier passage on ne repasse qu'en differe, au plus toutes les 30 s.
local BYTE_D, BYTE_S = string.byte("D"), string.byte("S")
local lastScan

local function ScanNow()
    lastScan = GetTime and GetTime() or 0
    for k, v in next, _G do
        local b = type(k) == "string" and k:byte(1)
        if (b == BYTE_D or b == BYTE_S) and not scanned[k] and type(v) == "table" then
            local prefix = k:find("^DUI") or k:find("^Spoken")
            if prefix and k ~= "DUIQuestFrame" and IsSafeFrame(v) then
                scanned[k] = true
                addonFrames[#addonFrames + 1] = v
                WatchFrame(v, false)
            end
        end
    end
end

-- Fenetres creees apres le premier passage (DialogueUI et Spoken en creent en cours de jeu) :
-- surveillees des leur creation, sans reparcourir _G.
local function WatchNew(name)
    if not lastScan or type(name) ~= "string" or scanned[name] then return end
    if not (name:find("^DUI") or name:find("^Spoken")) or name == "DUIQuestFrame" then return end
    local v = rawget(_G, name)
    if IsSafeFrame(v) then
        scanned[name] = true
        addonFrames[#addonFrames + 1] = v
        WatchFrame(v, false)
        ApplyAlpha(v, false)
    end
end
if hooksecurefunc and CreateFrame then
    hooksecurefunc("CreateFrame", function(_, name, parent)
        if type(name) == "string" and name:find("$parent", 1, true) then
            local ok, pname = pcall(function() return parent and parent:GetName() end)
            if not (ok and type(pname) == "string") then return end
            name = name:gsub("%$parent", pname)
        end
        WatchNew(name)
    end)
end

local function ScanAddonFrames()
    if not lastScan then ScanNow() return end
    local now = GetTime and GetTime() or 0
    if now - lastScan < 30 or not (C_Timer and C_Timer.After) then return end
    lastScan = now
    C_Timer.After(1, function()
        ScanNow()
        for i = 1, #addonFrames do ApplyAlpha(addonFrames[i], false) end
    end)
end
DWE.ScanAddonFrames = ScanAddonFrames

-- GW2 UI : sa vue de quete plein ecran (« Immersive Questing ») s'ouvrait par-dessus Storytale.
-- Tant que la roue de Storytale est la, elle est refermee aussitot (sans son animation) ; le
-- reste de l'interface de GW2 UI n'est pas touche.
function DWE.HookGW2()
    local q = rawget(_G, "GwImmersiveQuestFrame")
    if type(q) ~= "table" or not q.HookScript then return end
    local function Close()
        if not (choiceBox:IsShown() and q:IsShown()) then return end
        local hideNow = q.HideNow or q.Hide
        pcall(hideNow, q)
    end
    if not q.dweHooked then
        q.dweHooked = true
        -- Sa vue s'ouvre parfois avant la roue (meme evenement) : elle restait visible une image
        -- (cadre noir). Transparente des l'ouverture ; a l'image suivante, fermee si la roue est
        -- la, sinon rendue visible (sans Storytale, la vue s'affiche avec une image de retard).
        q:HookScript("OnShow", function(self)
            if choiceBox:IsShown() then Close() return end
            self:SetAlpha(0)
            local function Later()
                Close()
                if self.fadingOut ~= true then self:SetAlpha(1) end
            end
            if C_Timer and C_Timer.After then C_Timer.After(0, Later) else Later() end
        end)
    end
    Close()
end

local function RefreshHiddenFrames()
    DWE.HookSpoken()
    if DWE.HookGW2 then pcall(DWE.HookGW2) end
    for _, name in ipairs(BLIZZ_FRAMES) do
        local frm = _G[name]
        if IsSafeFrame(frm) then
            WatchFrame(frm, true)
            ApplyAlpha(frm, true)
            -- La roue et la bulle sont maintenant sous les fenetres du jeu (couche "LOW") : les
            -- boutons de ces fenetres cachees (dialogue, quete) auraient attrape la souris par-dessus
            -- la roue. Elles deviennent traversables, enfants compris, tant que la roue est la.
            if DWE.CutMouse then pcall(DWE.CutMouse, frm, choiceBox:IsShown()) end
            frm:EnableMouse(not choiceBox:IsShown())
        end
    end
    for i = 1, #addonFrames do ApplyAlpha(addonFrames[i], false) end
    -- La carte de Spoken se cache elle-meme : on la previent quand la regle change.
    if DWE.spokenCoversOwn then
        local hide = DWE.SpokenMinimalHidden()
        if hide ~= DWE.spokenMiniHideWas then
            DWE.spokenMiniHideWas = hide
            local env = rawget(_G, "SpokenEnv")
            local mp = type(env) == "table" and rawget(env, "MinimalPlayer")
            if type(mp) == "table" and mp.frame and type(mp.Update) == "function" then pcall(mp.Update, mp) end
        end
    end
end
DWE.RefreshHiddenFrames = RefreshHiddenFrames

--------------------------------------------------------------------------------
-- Compatibilite Spoken (mode DialogueUI)
--------------------------------------------------------------------------------
-- Tout se passe en memoire : rien n'est ecrit dans les reglages sauvegardes de Spoken.
-- Fichiers de Spoken concernes : UI/DialogueUIPlayer.lua (le lecteur, "Skin"),
-- UI/DialogueUITransitions.lua (animations), UI/DialogueUITheme.lua (theme).

local function SpokenSkin()
    local env = rawget(_G, "SpokenEnv")
    local skin = type(env) == "table" and rawget(env, "DialogueUIPlayer")
    return type(skin) == "table" and skin or nil, env
end

-- Couleur du texte Spoken pour chaque theme de DWE : 2 = texte clair, 1 = texte fonce.
local SPOKEN_PALETTE_OF = {
    transparent = 2, dark = 2, parchment_dark = 2, dui_dark = 2, folio_dark = 2, bubble = 2, bubble_fantasy = 1,
    whisper = 2, emerald = 2, ruby = 2, sapphire = 2, amber = 2, gw2 = 2, glass = 2, halo = 2, inkgold = 2, cinema = 2,
    parchment = 1, dui_brown = 1, folio = 1, velin = 1, arcane = 1, sylvan = 1, starry = 2,
}

-- Ligne de livre (Spoken Readables) alors que les livres sont laisses a DialogueUI ou au jeu :
-- le lecteur Spoken garde son propre habillage (celui de DialogueUI), comme le livre.
local spokenSkinRef
-- La ligne que montre Spoken, quel que soit son style : sous-titres, petite fenetre ou lecteur
-- facon DialogueUI (celui-ci n'existe qu'avec DialogueUI installe).
local function SpokenCurClip()
    -- Style de narrateur "Storytale" : la ligne que Spoken nous a donnee a montrer.
    if DWE.narratorClip then return DWE.narratorClip end
    -- (API publique : la ligne qui parle ou en pause, celle que montrent les fenetres de Spoken)
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    if api and type(api.GetNowPlaying) == "function" then
        local ok, clip = pcall(api.GetNowPlaying, api)
        if ok and clip ~= nil then return clip end
    end
    local env = rawget(_G, "SpokenEnv")
    local addon = type(env) == "table" and rawget(env, "Addon")
    if type(addon) == "table" and type(addon.DisplayStyle) == "function" and addon.db then
        local ok, style = pcall(addon.DisplayStyle, addon)
        local owner = ok and ((style == "subtitle" and rawget(env, "Subtitle"))
            or (style == "minimal" and rawget(env, "MinimalPlayer"))) or nil
        if type(owner) == "table" then return owner.clip end
    end
    return spokenSkinRef and spokenSkinRef.clip
end
DWE.SpokenCurClip = SpokenCurClip
local function SpokenBookLeftAlone()
    -- Seul le livre DialogueUI garde l'habillage DialogueUI ; fenetre du jeu = theme Storytale.
    local style = (DWE.bookMode and DWE.BookStyleNow()) or DWE.lastBookStyle or DWE.BookStyleNow()
    if style ~= "dui" then return false end
    local duiBook = rawget(_G, "DUIBookFrame")
    if type(duiBook) == "table" and duiBook.IsShown and duiBook:IsShown() then return true end
    local clip = SpokenCurClip()
    local present = type(clip) == "table" and clip.present
    return type(present) == "table" and (present.material ~= nil or present.bullet == "book")
end

-- File de lecture : chaque ligne de livre garde l'habillage qu'elle avait, livre ouvert, pour
-- le retrouver quand on la relance plus tard (livre ferme).
function DWE.BookOpenNow()
    if DWE.bookMode then return true end
    for _, n in ipairs({ "DUIBookFrame", "ItemTextFrame" }) do
        local f = rawget(_G, n)
        if type(f) == "table" and f.IsShown and f:IsShown() then return true end
    end
    return false
end
-- Habillage retenu par livre (son titre) : les pages suivantes, mises en file plus tard, gardent
-- celui du livre (papier, plaque...) au lieu de prendre le theme du moment.
DWE.bookStamps = {}
-- Hommages a de vraies personnes disparues (tombes de Hautebrande) : pas de mot surligne,
-- un texte sobre.
DWE.MEMORIALS = { ["In Loving Memory"] = true, ["Decorated Headstone"] = true }
function DWE.IsMemorialClip(clip)
    local F = DWE.SpokenFocus
    local key = F and F.GroupKey and F.GroupKey(clip)
    return type(key) == "string" and DWE.MEMORIALS[key:match("^book:(.*)$") or ""] == true
end
-- Epitaphe centree : hommage, ou texte ouvert que le jeu centre (tombe ecrite en HTML) et que
-- Spoken est en train de lire.
function DWE.CenteredClip(clip)
    if DWE.IsMemorialClip(clip) then return true end
    if not DWE.bookCentered then return false end
    local F = DWE.SpokenFocus
    local key = F and F.GroupKey and F.GroupKey(clip)
    local t = ItemTextGetItem and ItemTextGetItem()
    return type(key) == "string" and type(t) == "string" and not (issecretvalue and issecretvalue(t)) and key == "book:" .. t
end
function DWE.MemorialOpen()
    local t = ItemTextGetItem and ItemTextGetItem()
    return type(t) == "string" and not (issecretvalue and issecretvalue(t)) and DWE.MEMORIALS[t] == true
end
function DWE.StampKey(clip)
    local F = DWE.SpokenFocus
    return F and F.GroupKey and F.GroupKey(clip) or nil
end
function DWE.SpokenStamp()
    local clip = SpokenCurClip()
    if type(clip) ~= "table" or DWE.BookOpenNow() then return nil end
    if not clip.dweStamp then
        local key = DWE.StampKey(clip)
        clip.dweStamp = key and DWE.bookStamps[key] or nil
    end
    return clip.dweStamp
end
-- Mot lu par Spoken sur une plaque de l'addon : couleur propre a la matiere (neutre, aucun camp).
-- (bronze : vert-de-gris plus vif, le vert sombre se voyait mal sur le texte brun, Nearyn 10/12)
DWE.PLATE_MARK = { Stone = "|cff7a5a1e", Marble = "|cff8c6a1a", Silver = "|cff6e5418", Bronze = "|cff005238", Dalaran = "|cffd9c2ff", Elven = "|cff2a3a5a" }
function DWE.SpokenPlateMat()
    local st = DWE.SpokenStamp()
    if st then return st.override and st.mat or nil end
    if DWE.BookByAddon() and DWE.BookLook() == "note" then return DWE.PlateMaterial() end
    return nil
end
-- Narration de zone (Spoken Places) : habillage choisi a part (theme, page, DialogueUI).
function DWE.SpokenPlaceSkin()
    local clip = SpokenCurClip()
    local f = DWE.SpokenFocus
    if type(clip) ~= "table" or not (f and f.SourceName) then return nil end
    if not f.SourceName(clip):lower():find("place") then return nil end
    local v = DialogueWheelE_PlaceSkin
    if v == "dui" and not DWE.DUI_ON then v = nil end
    -- Un theme choisi pour les narrations : "theme", et ce theme en second.
    if v and v ~= "paper" and v ~= "dui" then return "theme", v end
    return v or "theme"
end
-- La ligne que montre le lecteur Spoken est-elle un livre ? (sinon un PNJ, un lieu...)
function DWE.SpokenClipBook()
    local clip = SpokenCurClip()
    local p = type(clip) == "table" and clip.present
    return type(p) == "table" and (p.material ~= nil or p.bullet == "book") or false
end
-- Theme des conversations, meme pendant un livre (le livre impose le sien a l'ecran).
function DWE.SpokenConvTheme()
    local t = DialogueWheelE_Theme or "bubble"
    -- Theme DialogueUI : seule la roue est sans cadre ; le lecteur Spoken garde le parchemin.
    if t == "dui" then t = "dui_brown" end
    if (t == "dui_brown" or t == "dui_dark") and not DWE.DUI_ON then t = "bubble" end
    return t
end
-- Theme de base du lecteur Spoken. Theme DialogueUI : le parchemin (la roue seule est sans cadre).
-- Habillage choisi a part pour le lecteur Spoken (option), sinon nil : il suit le theme.
local function ValidTheme(id)
    if id == "dui" then return DWE.DUI_ON and "dui_brown" or nil end
    for _, t in ipairs(DWE.THEME_LIST or {}) do if t.id == id then return id end end
    return nil
end
function DWE.SpokenSkinPick()
    -- Narration de zone avec son propre theme (option), sinon celui des voix.
    local _, placeTheme = DWE.SpokenPlaceSkin()
    if placeTheme then
        local t = ValidTheme(placeTheme)
        if t then return t end
    end
    local pick = rawget(_G, "DialogueWheelE_SpokenSkin")
    if type(pick) ~= "string" then return nil end
    if pick == "dui" then return DWE.DUI_ON and "dui_brown" or nil end
    for _, t in ipairs(DWE.THEME_LIST or {}) do if t.id == pick then return pick end end
    return nil
end
function DWE.SpokenBaseTheme()
    local pick = DWE.SpokenSkinPick()
    if pick then return pick end
    if DWE.BookByAddon() then return DWE.SpokenConvTheme() end
    if DialogueWheelE_Theme == "dui" and not DWE.bookMode then return DWE.SpokenConvTheme() end
    return CurrentTheme()
end
function DWE.SpokenThemeOverride()
    local st = DWE.SpokenStamp()
    if st then return st.override end
    local place = DWE.SpokenPlaceSkin()
    if place == "dui" then return nil end
    if place == "paper" then return 1 end
    -- Livre affiche par l'addon : le petit lecteur Spoken prend le theme du livre quand il lit
    -- un livre ; une autre voix (un PNJ) garde le theme des conversations.
    local addonBook = DWE.BookByAddon()
    local bookClip = DWE.SpokenClipBook()
    local kind, val
    if bookClip then kind, val = DWE.SpokenReadablePick() end
    if addonBook and bookClip and kind ~= "theme" then return 1 end
    if DialogueWheelE_SpokenTheme ~= true then return nil end
    if not addonBook and SpokenBookLeftAlone() then return nil end
    -- Ecrit : page de livre ou matiere (texte fonce), ou le theme choisi.
    if bookClip then return kind == "theme" and (SPOKEN_PALETTE_OF[val] or 2) or 1 end
    return SPOKEN_PALETTE_OF[DWE.SpokenBaseTheme()] or 2
end

-- Pour la fenetre Spoken, les bulles empruntent le style d'un theme "bloc".
local SPOKEN_STYLE_ALIAS = { bubble = "spk_bubble", bubble_npc = "spk_bubble", bubble_fantasy = "spk_fantasy", whisper = "spk_whisper",
    emerald = "spk_emerald", ruby = "spk_ruby", sapphire = "spk_sapphire", amber = "spk_amber", gw2 = "spk_gw2",
    transparent = "spk_transparent", cinema = "spk_cinema" }
-- Style "plaque" de la matiere `mat` (petite taille : texture S, marges divisees par 2).
local function PlateStyle(mat)
    -- Disque rond : la petite fenetre (etiree en largeur) prend sa version rectangulaire, ou
    -- la plaque de pierre.
    if mat and DWE.PLATES[mat] and DWE.PLATES[mat].round and not DWE.PLATES[mat].mini then mat = "Stone" end
    local pl = mat and DWE.PLATES[mat]
    if not pl then return nil end
    local id = "plate_" .. mat
    if not THEME_STYLES[id] then
        local sl = pl.mini and pl.mini.slice or pl.slice
        local h = { math.floor(sl[1] / 2), math.floor(sl[2] / 2), math.floor(sl[3] / 2), math.floor(sl[4] / 2) }
        local ins = pl.mini and pl.mini.inner or pl.inner or sl
        local q = { math.floor(ins[1] / 2), math.floor(ins[2] / 2), math.floor(ins[3] / 2), math.floor(ins[4] / 2) }
        THEME_STYLES[id] = {
            tex = ADDON_PATH .. (pl.miniTex or (pl.tex .. "S")) .. ".png", slice = h,
            pad = { q[1] + 14, q[2] + 10, q[3] + 14, q[4] + 10 },
            tint = { 1, 1, 1, 1 }, div = pl.rule, hdr = pl.hdr, body = pl.body, shadow = 0, tile = pl.tile, mark = DWE.PLATE_MARK and DWE.PLATE_MARK[mat],
        }
    end
    return id
end
-- Le style du lecteur Spoken pour le theme `t` : son cadre, son habillage propre (bulles, sans
-- cadre...) ou sa bulle quand il s'affiche en bulle.
local function ThemeSpokenStyle(t)
    if SPOKEN_STYLE_ALIAS[t] then return SPOKEN_STYLE_ALIAS[t] end
    if t == "custom" and DWE.ThemeIsBubble and DWE.ThemeIsBubble("custom") then return "spk_custom" end
    -- Theme affiche en bulle (Voile d'ombre, Verre fume... sans "themes en cadre") : le lecteur
    -- prend la meme bulle, dans les couleurs du theme.
    local sk = DWE.ThemeIsBubble and DWE.ThemeIsBubble(t) and DWE.BUBBLE_SKINS and DWE.BUBBLE_SKINS[t]
    local base = THEME_STYLES[t]
    if sk and sk.art and base then
        local id = "spkb_" .. t
        if not THEME_STYLES[id] then
            THEME_STYLES[id] = {
                tex = ADDON_PATH .. "Bubble" .. sk.art .. ".png", slice = { 16, 16, 16, 16 }, pad = { 16, 14, 16, 14 },
                tint = { 1, 1, 1, 1 }, div = base.div, hdr = base.hdr, body = base.body, shadow = base.shadow,
                mark = base.mark, lightMark = base.lightMark, matchBubble = true,
            }
        end
        return id
    end
    return t
end
-- Habillage choisi pour un ecrit (option Livres ou Plaques) : "paper", "mat:Pierre..." ou un
-- theme. Renvoie le genre ("paper", "mat", "theme") et sa valeur, ou nil (reglage par defaut).
local function ReadablePick(v)
    if type(v) ~= "string" then return nil end
    if v == "paper" then return "paper" end
    local mat = v:match("^mat:(%a+)$")
    if mat then return DWE.PLATES[mat] and "mat" or nil, mat end
    if v == "dui" then return DWE.DUI_ON and "theme" or nil, "dui_brown" end
    for _, t in ipairs(DWE.THEME_LIST or {}) do if t.id == v then return "theme", v end end
    return nil
end
-- La ligne lue est-elle une plaque ? (et sa matiere : celle affichee, celle choisie pour toutes
-- les plaques, sinon la sienne)
local function PlateClip()
    if DWE.BookByAddon() and DWE.BookLook() == "note" then
        local m = DWE.PlateMaterial()
        if m then return true, m end
    end
    local clip = SpokenCurClip()
    local m = type(clip) == "table" and type(clip.present) == "table" and clip.present.material or nil
    if not (m and DWE.PLATES[m]) and type(clip) == "table" and DWE.TrollTablet then
        m = DWE.TrollTablet(clip.pageId) or m
    end
    if not (m and DWE.PLATES[m]) then return false end
    local pick = DialogueWheelE_PlateLook
    if pick and DWE.PLATES[pick] then m = pick end
    return true, m
end
-- Choix de l'option qui concerne la ligne lue (livre ou plaque).
function DWE.SpokenReadablePick()
    local isPlate = PlateClip()
    return ReadablePick(isPlate and DialogueWheelE_PlateSkin or DialogueWheelE_BookSkin)
end
local function SpokenStyle()
    local st = DWE.SpokenStamp()
    if st then return st.style end
    if DWE.SpokenPlaceSkin() == "paper" then return "bookpaper" end
    if DWE.SpokenClipBook() then
        local isPlate, mat = PlateClip()
        local kind, val = ReadablePick(isPlate and DialogueWheelE_PlateSkin or DialogueWheelE_BookSkin)
        if kind == "theme" then return ThemeSpokenStyle(val) end
        if kind == "mat" then return PlateStyle(val) or "bookpaper" end
        if kind == "paper" then return "bookpaper" end
        -- Par defaut : un livre sur la page de livre, une plaque dans sa matiere.
        return (isPlate and PlateStyle(mat)) or "bookpaper"
    end
    return ThemeSpokenStyle(DWE.SpokenBaseTheme())
end

DWE.SpokenStyleId = SpokenStyle
local function SpokenTextShadow()
    local cfg = THEME_STYLES[SpokenStyle()]
    return (not cfg) or cfg.shadow == 1
end

-- Les cadres SANS NOM que Spoken cree a la demande pendant ses animations : son ombre
-- (skin.shadow, le "cadre noir"), la page qui se range derriere (skin.card) et le compteur
-- (skin.ripple). Le scan par nom ne peut pas les trouver : on les attrape a leur creation.
local function GuardSpokenFrame(frm)
    if not IsSafeFrame(frm) or hookedFrames[frm] then return end
    hookedFrames[frm] = true
    hooksecurefunc(frm, "SetAlpha", function(s, a)
        if a > 0 and ShouldHide(false) then s:SetAlpha(0) end
    end)
    if ShouldHide(false) then frm:SetAlpha(0) end
end

-- Le fond du theme DWE sous le lecteur Spoken (option "Adapter la fenetre Spoken au theme").
local function PaintSpoken(skin)
    local frame, content, head = skin.frame, skin.content, skin.head
    if not (frame and content and head) then return end
    -- Ligne de livre, livre ouvert : on retient son habillage pour plus tard.
    local clip = skin.clip
    local present = type(clip) == "table" and clip.present
    if type(present) == "table" and (present.material ~= nil or present.bullet == "book")
        and not clip.dweStamp and DWE.BookOpenNow() then
        local override = DWE.SpokenThemeOverride()
        clip.dweStamp = {
            override = override, style = SpokenStyle(), left = SpokenBookLeftAlone(),
            plate = (DWE.RawPlate() or DWE.lastPlate) and true or nil,
            mat = DWE.BookByAddon() and DWE.PlateMaterial() or nil,
        }
        local key = DWE.StampKey(clip)
        if key then DWE.bookStamps[key] = clip.dweStamp end
    end
    local parts = skin.dweParts
    if not parts then
        parts = CreateThemeParts(frame, frame:GetFrameLevel())
        skin.dweParts = parts
    end
    local own = DWE.SpokenThemeOverride() ~= nil
    for _, t in ipairs(skin.parchments or {}) do t:SetShown(not own) end
    if head.socket then head.socket:SetShown(not own) end
    if head.divider then head.divider:SetShown(not own) end
    if own then
        PaintThemeParts(parts, content, head.anchor, SpokenStyle())
    else
        ClearThemeParts(parts)
    end
end

-- Lecteur miniature de Spoken a l'ecran (il lit autre chose que la conversation en cours).
-- (Le petit lecteur "minimal" ou le lecteur facon DialogueUI, selon le reglage de Spoken.)
function DWE.PlayerFrameShown(fr)
    if type(fr) ~= "table" or not fr.IsVisible or not fr:IsVisible() then return false end
    return (fr.GetEffectiveAlpha and fr:GetEffectiveAlpha() or fr:GetAlpha() or 1) > 0.05
end
-- Options d'affichage du lecteur de Spoken : Spoken:GetPlayerOptions (#1543) s'il existe, sinon
-- lues dans ses reglages (profil). nil si Spoken est absent.
DWE.SPOKEN_OPT_PROFILE = { scale = { "Frame", "FrameScale" }, hidePortrait = { "Frame", "HidePortrait" },
    lines = { "Transcript", "Lines" }, subtitleShadow = { "Transcript", "SubtitleShadow" } }
function DWE.SpokenPlayerOpt(name)
    local sp = rawget(_G, "Spoken")
    if type(sp) == "table" and type(sp.GetPlayerOptions) == "function" then
        local ok, o = pcall(sp.GetPlayerOptions, sp)
        if ok and type(o) == "table" then return o[name] end
    end
    local where = DWE.SPOKEN_OPT_PROFILE[name]
    local env = rawget(_G, "SpokenEnv")
    if not where or type(env) ~= "table" then return nil end
    local ok, v = pcall(function() return env.Addon:Profile(where[1])[where[2]] end)
    if not ok then return nil end
    if name == "lines" then return v == 1 and 1 or 2 end
    return v
end
-- Fenetres de Spoken a l'ecran : Spoken:GetPlayerWindows (#1569) s'il existe, sinon nil. Des places
-- { left, bottom, width, height } en unites de l'interface, ou nil pour une fenetre cachee.
function DWE.SpokenWindows()
    local sp = rawget(_G, "Spoken")
    if type(sp) ~= "table" or type(sp.GetPlayerWindows) ~= "function" then return nil end
    local ok, w = pcall(sp.GetPlayerWindows, sp)
    return ok and type(w) == "table" and w or nil
end
-- Fenetre de Spoken que Storytale rend transparente : elle a une place, mais on ne la voit pas.
function DWE.SpokenSeeThrough(name)
    local f = rawget(_G, name)
    return type(f) == "table" and f.IsVisible and f:IsVisible() and not DWE.PlayerFrameShown(f) or false
end
function DWE.SpokenWindowPlace()
    local w = DWE.SpokenWindows()
    if not (w and w.window) or DWE.SpokenSeeThrough("SpokenMinimalPlayerFrame") or DWE.SpokenSeeThrough("SpokenDialogueUIPlayerFrame") then return nil end
    return w.window
end
-- Style des sous-titres de Spoken, par son Transcript. (Le narrateur le donne avec ShowCaptions
-- quand Spoken l'accepte, #1569 ; ceci reste pour la petite fenetre habillee et les Spoken d'avant.)
function DWE.SpokenCaptionStyle(style)
    local env = rawget(_G, "SpokenEnv")
    local tr = type(env) == "table" and rawget(env, "Transcript")
    if type(tr) == "table" and type(tr.SetStyle) == "function" then return pcall(tr.SetStyle, tr, style) end
    return false
end
function DWE.SpokenPlayerShown()
    -- Narrateur "Storytale" de Spoken (RegisterNarrator) : Spoken n'affiche aucune de ses fenetres,
    -- c'est la notre qui montre la ligne. Les raccourcis manette du lecteur (Share) la suivent aussi
    -- (Nearyn 13/12 : ils ne marchaient plus depuis le passage a ce narrateur).
    local nar = DWE.Narrator and DWE.Narrator.frame
    if nar and DWE.PlayerFrameShown(nar) then return true end
    -- Spoken avec GetPlayerWindows (#1569) : ses fenetres a l'ecran, sans lire ses noms internes.
    local w = DWE.SpokenWindows()
    if w then
        if DWE.SpokenWindowPlace() or (w.subtitles and not DWE.SpokenSeeThrough("SpokenSubtitleFrame")) then return true end
        return DWE.PlayerFrameShown(type(spokenSkinRef) == "table" and spokenSkinRef.frame)
    end
    if DWE.PlayerFrameShown(rawget(_G, "SpokenMinimalPlayerFrame")) then return true end
    if DWE.PlayerFrameShown(rawget(_G, "SpokenDialogueUIPlayerFrame")) then return true end
    if DWE.PlayerFrameShown(rawget(_G, "SpokenSubtitleFrame")) then return true end
    return DWE.PlayerFrameShown(type(spokenSkinRef) == "table" and spokenSkinRef.frame)
end

-- Place par defaut des lecteurs de Spoken, tant que le joueur ne les a pas deplaces lui-meme
-- (Spoken retient alors leur place et on n'y touche plus). En unites de l'interface, donc en
-- part de la hauteur d'ecran : la meme place a toutes les resolutions et tous les formats.
--  * sans DialogueUI, lecteur miniature : centre, au-dessus des barres d'action de la manette
--    en mode manette, juste au-dessus de la barre principale au clavier ;
--  * avec DialogueUI, son lecteur : a droite, un peu sous le milieu (manette comme clavier).
DWE.SPOKEN_MINI_Y = { pad = 0.315, kbm = 0.091 } -- bas du lecteur
DWE.SPOKEN_DUI_POS = { right = 0.26, top = 0.427 }  -- bord droit et haut du lecteur
-- Spoken avec SetPlayerDefaultPlace (#1543) : la place par defaut lui est donnee, Spoken garde
-- celle du joueur en priorite. Une place n'est redonnee que si elle change (chaque appel replace
-- la fenetre). Les anciennes places ecrites par Storytale (dwe) sont oubliees une fois.
do
local placeSent = {}
local function SendPlace(sp, window, point, x, y)
    local key = point and string.format("%s %.1f %.1f", point, x, y) or "nil"
    if placeSent[window] == key then return end
    placeSent[window] = key
    pcall(sp.SetPlayerDefaultPlace, sp, window, point, x, y)
end
function DWE.SpokenPlacesByApi(env)
    local sp = rawget(_G, "Spoken")
    if type(sp) ~= "table" or type(sp.SetPlayerDefaultPlace) ~= "function" then return false end
    if not placeSent.migrated then
        placeSent.migrated = true
        local addon = type(env) == "table" and env.Addon
        local okL, layout = pcall(function() return addon:Layout() end)
        if okL and type(layout) == "table" and type(layout.DialogueUI) == "table" and layout.DialogueUI.dwe then
            layout.DialogueUI = nil
        end
    end
    local H, W = UIParent:GetHeight() or 768, UIParent:GetWidth() or 1366
    local fr = rawget(_G, "SpokenDialogueUIPlayerFrame")
    if type(fr) == "table" and fr.GetWidth then
        local k = fr.spokenBaseScale or 1
        SendPlace(sp, "dialogueui", "TOPLEFT", W - DWE.SPOKEN_DUI_POS.right * H - (fr:GetWidth() or 360) * k, DWE.SPOKEN_DUI_POS.top * H - H)
    end
    local mini = rawget(_G, "SpokenMinimalPlayerFrame")
    if DWE.Narrator and DWE.Narrator.registered then
        SendPlace(sp, "minimal", nil)
    elseif type(mini) == "table" and mini.GetWidth then
        local rel = (mini.GetEffectiveScale and UIParent.GetEffectiveScale and mini:GetEffectiveScale() / UIParent:GetEffectiveScale()) or 1
        if not rel or rel <= 0 then rel = 1 end
        if DWE.SpokenCardOn and DWE.SpokenCardOn() then
            -- Carte : Storytale change l'echelle de la fenetre apres Spoken ; elle est placee ici,
            -- a chaque fois, comme avant (Spoken garde sa place par defaut a lui).
            SendPlace(sp, "minimal", nil)
            local okP, placed = pcall(sp.IsPlayerPlaced, sp, "minimal")
            if not (okP and placed) and not (mini.IsDragging and mini:IsDragging()) then
                local left = (W - DWE.SPOKEN_DUI_POS.right * H) / rel - (mini:GetWidth() or DWE.SPOKEN_CARD.width) + 9
                local top = DWE.SPOKEN_DUI_POS.top * H / rel + 3
                local p, to, rp, ox, oy = mini:GetPoint(1)
                if not (p == "TOPLEFT" and to == UIParent and rp == "BOTTOMLEFT" and math.abs((ox or 0) - left) < 1 and math.abs((oy or 0) - top) < 1) then
                    mini:ClearAllPoints()
                    mini:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
                end
            end
        else
            local key = (DWE.PadInUse and DWE.PadInUse()) and "pad" or "kbm"
            SendPlace(sp, "minimal", "BOTTOM", 0, DWE.SPOKEN_MINI_Y[key] * H)
        end
    end
    return true
end
end
function DWE.SpokenPlayersPlace()
    local env = rawget(_G, "SpokenEnv")
    if DWE.SpokenPlacesByApi(env) then return end
    local addon = type(env) == "table" and env.Addon
    if type(addon) ~= "table" or type(addon.Layout) ~= "function" then return end
    local ok, layout = pcall(addon.Layout, addon)
    if not ok or type(layout) ~= "table" then return end
    local H, W = UIParent:GetHeight() or 768, UIParent:GetWidth() or 1366
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if loaded and loaded("DialogueUI") then
        local fr = rawget(_G, "SpokenDialogueUIPlayerFrame")
        local saved = layout.DialogueUI
        if type(fr) ~= "table" or not fr.GetWidth or (saved ~= nil and not (type(saved) == "table" and saved.dwe)) then return end
        local k = fr.spokenBaseScale or 1
        local width = fr:GetWidth() or 360
        local left = (W - DWE.SPOKEN_DUI_POS.right * H) / k - width
        local top = DWE.SPOKEN_DUI_POS.top * H / k
        if saved and math.abs(saved.left - left) < 1 and math.abs(saved.top - top) < 1 then return end
        -- Ecrit comme une place de Spoken : ses glissements de fenetre y vont d'eux-memes.
        layout.DialogueUI = { left = left, top = top, width = width, dwe = true }
        if not (fr.IsDragging and fr:IsDragging()) then pcall(addon.RestoreLayout, addon, "DialogueUI", fr) end
        return
    end
    local fr = rawget(_G, "SpokenMinimalPlayerFrame")
    if type(fr) ~= "table" or not fr.ClearAllPoints or (type(layout.Minimal) == "table" and layout.Minimal.left) then return end
    -- (petite fenetre rendue a Spoken : sa place aussi, voir PaintMinimal)
    if DWE.Narrator and DWE.Narrator.registered then return end
    if fr.IsDragging and fr:IsDragging() then return end
    local rel = (fr.GetEffectiveScale and UIParent.GetEffectiveScale and fr:GetEffectiveScale() / UIParent:GetEffectiveScale()) or 1
    if not rel or rel <= 0 then rel = 1 end
    -- Petite fenetre en carte (sans DialogueUI) : a la place du lecteur facon DialogueUI.
    if DWE.SpokenCardOn and DWE.SpokenCardOn() then
        -- (+9 / +3 : le cadre visible de la carte tombe sur celui du lecteur facon DialogueUI)
        local left = (W - DWE.SPOKEN_DUI_POS.right * H) / rel - (fr:GetWidth() or DWE.SPOKEN_CARD.width) + 9
        local top = DWE.SPOKEN_DUI_POS.top * H / rel + 3
        local p, to, rp, ox, oy = fr:GetPoint(1)
        if p == "TOPLEFT" and to == UIParent and rp == "BOTTOMLEFT" and math.abs((ox or 0) - left) < 1 and math.abs((oy or 0) - top) < 1 then return end
        fr:ClearAllPoints()
        fr:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        return
    end
    local key = (DWE.PadInUse and DWE.PadInUse()) and "pad" or "kbm"
    local y = DWE.SPOKEN_MINI_Y[key] * H / rel
    local p, to, rp, ox, oy = fr:GetPoint(1)
    if p == "BOTTOM" and to == UIParent and rp == "BOTTOM" and math.abs((ox or 0)) < 1 and math.abs((oy or 0) - y) < 1 then return end
    fr:ClearAllPoints()
    fr:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, y)
end

-- Manette : boutons du lecteur Spoken ("play" = arreter/relancer, "skip" = passer).
-- Rangee de Spoken (Spoken Readables) dans le livre de DialogueUI, quand elle est a l'ecran.
function DWE.DUIBookRow()
    local sr = rawget(_G, "SpokenReadables")
    local book = type(sr) == "table" and sr.DialogueUIBook
    local row = type(book) == "table" and book.row
    if type(row) ~= "table" or type(row.frame) ~= "table" or not row.frame:IsVisible() then return nil end
    return row, book
end
function DWE.SpokenPadPress(which)
    -- Livre de DialogueUI : ses propres boutons, comme a la souris (l'icone Lecture / Stop suit).
    local row = DWE.DUIBookRow()
    local b = row and row[which == "play" and "play" or "skip"]
    if type(b) == "table" and b.IsShown and b:IsShown() and (not b.IsEnabled or b:IsEnabled() ~= false) then
        local fn = b:GetScript("OnClick")
        if fn then return pcall(fn, b, "LeftButton") and true or false end
    end
    -- API publique de Spoken : pause / reprise, passer, ligne precedente.
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    if which == "prev" then
        if not (api and type(api.Previous) == "function") then return false end
        if type(api.CanPrevious) == "function" then
            local okC, can = pcall(api.CanPrevious, api)
            if okC and not can then return false end
        end
        return pcall(api.Previous, api) and true or false
    end
    if api and type(api.Skip) == "function" and type(api.Pause) == "function" and type(api.Resume) == "function" then
        if which == "skip" then return pcall(api.Skip, api) and true or false end
        local okP, paused = pcall(api.IsPaused, api)
        if okP and paused then return pcall(api.Resume, api) and true or false end
        local okN, now = pcall(api.GetNowPlaying, api)
        if okN and now ~= nil then return pcall(api.Pause, api) and true or false end
    end
    -- Sinon sa commande (celle de ses raccourcis clavier) : /spoken play, /spoken skip.
    local cmd = type(SlashCmdList) == "table" and SlashCmdList.SPOKEN
    if type(cmd) == "function" then
        return pcall(cmd, which) and true or false
    end
    local skin = spokenSkinRef
    local b = type(skin) == "table" and skin[which]
    if type(b) ~= "table" or not b.Click then return false end
    if b.IsVisible and not b:IsVisible() then return false end
    if b.IsEnabled and not b:IsEnabled() then return false end
    return pcall(b.Click, b) and true or false
end

-- Boutons de la manette dans les textes d'aide : {A}, {B}, {X}, {Y}, {LB}, {RB}, {LT}, {RT}, {SHARE},
-- {NEXT} / {PREV} (avance manuelle de la bulle). Le jeu donne l'icone du bouton pour la manette
-- branchee (formes PlayStation, lettres Xbox, generique) ; sans manette : "A/Croix".
DWE.PAD_TOKEN_KEYS = { A = "PAD1", B = "PAD2", X = "PAD3", Y = "PAD4", LB = "PADLSHOULDER",
    RB = "PADRSHOULDER", LT = "PADLTRIGGER", RT = "PADRTRIGGER", SHARE = "PADSOCIAL",
    UP = "PADDUP", DOWN = "PADDDOWN", LEFT = "PADDLEFT", RIGHT = "PADDRIGHT", RS = "PADRSTICK", LS = "PADLSTICK" }
-- Icone de la croix entiere, si le jeu en a une (sinon haut + bas).
DWE.PAD_DPAD_ATLASES = { "Gamepad_Gen_DPad_32", "Gamepad_Gen_Dpad_32", "Gamepad_Gen_DPad_64", "Gamepad_Shp_DPad_32",
    "Gamepad_Ltr_DPad_32", "Gamepad_Gen_DPadAll_32", "Gamepad_Gen_DPad_All_32" }
function DWE.PadDPadIcon()
    if not DWE.PadIcon("PADDUP") then return nil end
    local atlas = C_Texture and C_Texture.GetAtlasInfo
    local n = DWE.PAD_ICON_SIZE
    if atlas then
        for _, a in ipairs(DWE.PAD_DPAD_ATLASES) do
            if atlas(a) then return "|A:" .. a .. ":" .. n .. ":" .. n .. "|a" end
        end
    end
    return DWE.PadIcon("PADDUP") .. DWE.PadIcon("PADDDOWN")
end
do
local PAD_FALLBACK_ORDER = { "A", "B", "X", "Y", "LB", "RB", "LT", "RT" }
function DWE.PadLabelStyle()
    local gp = rawget(_G, "C_GamePad")
    if type(gp) ~= "table" or not gp.GetActiveDeviceID or not gp.GetDeviceMappedState then return nil end
    local ok, st = pcall(function() return gp.GetDeviceMappedState(gp.GetActiveDeviceID()) end)
    return ok and type(st) == "table" and st.labelStyle or nil
end
DWE.PAD_ICON_SIZE = 18
function DWE.PadIcon(key)
    if not key or not GetBindingText then return nil end
    local ok, t = pcall(GetBindingText, key, "KEY_ABBR_")
    if ok and type(t) == "string" and t:find("|A:", 1, true) then
        -- Le jeu les donne en 14 px : trop petites dans nos textes.
        local n = DWE.PAD_ICON_SIZE
        return (t:gsub(":%d+:%d+|a", ":" .. n .. ":" .. n .. "|a"))
    end
    return nil
end
local function PadFallback(token)
    if token == "SHARE" then return "Share" end
    if token == "RS" then return "RS / R3" end
    if token == "LS" then return "LS / L3" end
    local ps = DWE.L.PAD_PS_NAMES or ""
    -- (caracteres pleine chasse : remplaces avant de couper, ils font plusieurs octets)
    local line = (ps:match("\n(.*)$") or ""):gsub("：", ":"):gsub("，", ",")
    line = line:gsub("^[^:]*:%s*", "")
    local names = {}
    for n in line:gmatch("[^,]+") do names[#names + 1] = (n:gsub("^%s+", ""):gsub("%s+$", "")) end
    for i, t in ipairs(PAD_FALLBACK_ORDER) do
        if t == token then return names[i] and (t .. "/" .. names[i]) or t end
    end
    return token
end
local PAD_TOKEN_FOR_KEY = {}
for t, k in pairs(DWE.PAD_TOKEN_KEYS) do PAD_TOKEN_FOR_KEY[k] = t end
function DWE.PadKeyText(key)
    if not key or key == "NONE" then return DWE.L.PAD_NONE or "None" end
    local icon = DWE.PadIcon(key)
    if icon then
        if key == "PADSOCIAL" and DWE.PadLabelStyle() == "Letters" then
            -- Xbox One : pas de Share, c'est Vue (PADBACK) qui sert.
            local back = DWE.PadIcon("PADBACK")
            if back and back ~= icon then return icon .. "/" .. back end
        end
        return icon
    end
    return PadFallback(PAD_TOKEN_FOR_KEY[key] or key)
end
function DWE.PadButtonText(token)
    if token == "NEXT" or token == "PREV" then
        if not DWE.PadManualKeys then return DWE.PadKeyText("NONE") end
        local nx, pv = DWE.PadManualKeys()
        return DWE.PadKeyText((token == "NEXT" and nx or pv) or "NONE")
    end
    local key = DWE.PAD_TOKEN_KEYS[token]
    if not key then return nil end
    return DWE.PadKeyText(key)
end
function DWE.PadText(s)
    if type(s) ~= "string" then return s end
    if not DWE.PadIcon("PADDLEFT") then
        -- Sans icones : la croix en mots.
        s = s:gsub("{LEFT}{RIGHT}", DWE.L.PAD_DPAD_LR or "D-pad left/right"):gsub("{DPAD}", DWE.L.PAD_DPAD or "D-pad")
    end
    return (s:gsub("{(%u+)}", function(t)
        if t == "DPAD" then return DWE.PadDPadIcon() end
        return DWE.PadButtonText(t)
    end))
end
end
-- Textes a remettre a jour quand la manette change (icones) ou que les boutons changent.
DWE.padTexts = setmetatable({}, { __mode = "k" })
function DWE.PadTextSet(fs, template)
    if not fs or not fs.SetText then return end
    DWE.padTexts[fs] = template or ""
    fs:SetText(DWE.PadText(template or ""))
end
function DWE.PadTextRefresh()
    for fs, template in pairs(DWE.padTexts) do fs:SetText(DWE.PadText(template)) end
    for fs in pairs(DWE.padHintTexts) do fs:SetShown(DWE.PadHintsOn()) end
end
-- Aides des boutons de la manette (bulles d'aide, touches de la file, bas de la fenetre
-- d'options) : affichees par defaut, une case dans options > Manette les coupe.
function DWE.PadHintsOn() return DialogueWheelE_PadHints ~= false end
DWE.padHintTexts = setmetatable({}, { __mode = "k" })
function DWE.PadHintSet(fs, template)
    DWE.PadTextSet(fs, template)
    if fs then DWE.padHintTexts[fs] = true; fs:SetShown(DWE.PadHintsOn()) end
end
do
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED", "UPDATE_BINDINGS" }) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function() DWE.PadTextRefresh() end)
end

-- Tout arreter (X / Carre dans la file de lecture a la manette).
function DWE.SpokenStopAll()
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    if api and type(api.StopAll) == "function" then return pcall(api.StopAll, api) and true or false end
    local cmd = type(SlashCmdList) == "table" and SlashCmdList.SPOKEN
    if type(cmd) == "function" then return pcall(cmd, "stop") and true or false end
    return false
end

local spokenHooked = false
function DWE.HookSpoken()
    if spokenHooked then return end
    local skin, env = SpokenSkin()
    if not skin then return end
    spokenHooked = true
    spokenSkinRef = skin

    local function GuardAll(self)
        self = self or skin
        GuardSpokenFrame(self.shadow)
        GuardSpokenFrame(self.card)
        GuardSpokenFrame(self.ripple)
    end
    -- Le lecteur se cache quand une fenetre de DialogueUI le couvre. Le livre de DialogueUI reste
    -- ouvert (invisible) derriere un livre de Storytale : il ne couvre rien, le lecteur d'une autre
    -- voix (un PNJ, un autre livre) reste donc visible, comme en conversation.
    if type(skin.Covered) == "function" then
        local origCovered = skin.Covered
        skin.Covered = function(self, ...)
            if not origCovered(self, ...) then return false end
            if not DWE.BookByAddon() then return true end
            local book = rawget(_G, "DUIBookFrame")
            for _, dialog in ipairs(self.dialogs or {}) do
                if dialog ~= book and dialog:IsShown() and self.frame:GetParent() ~= dialog then return true end
            end
            return false
        end
    end
    -- Livre de Storytale referme : le livre de DialogueUI (invisible derriere) se ferme aussi, et
    -- Spoken ferait glisser son lecteur depuis sa page, avec le parchemin de DialogueUI. Ce
    -- parchemin n'a jamais ete a l'ecran : le lecteur se met directement a sa place.
    if type(skin.Settle) == "function" then
        local origSettle = skin.Settle
        skin.Settle = function(self, dialog, ...)
            local book = rawget(_G, "DUIBookFrame")
            local held = DWE.duiHoldUntil and GetTime and GetTime() < DWE.duiHoldUntil
            if dialog ~= nil and dialog == book and (DWE.BookByAddon() or held) then
                self.justClosed = nil
                if type(self.PlaceHome) == "function" then pcall(self.PlaceHome, self) end
                if type(self.Update) == "function" then return self:Update() end
                return
            end
            return origSettle(self, dialog, ...)
        end
    end
    if type(skin.ShadowUnder) == "function" then hooksecurefunc(skin, "ShadowUnder", GuardAll) end
    if type(skin.TuckFrames) == "function" then hooksecurefunc(skin, "TuckFrames", GuardAll) end
    GuardAll(skin)

    -- Couleurs du texte (claires / foncees) selon le theme de DWE.
    local theme = rawget(env, "DialogueUITheme")
    if type(theme) == "table" and type(theme.Colors) == "function" then
        local origColors, cache = theme.Colors, {}
        theme.Colors = function(self, palette, ...)
            local c = origColors(self, palette, ...)
            if type(c) ~= "table" then return c end
            local mat = DWE.SpokenPlateMat()
            local hex = mat and DWE.PLATE_MARK[mat]
            -- Lecteur habille par Storytale : les couleurs de son theme (titre, texte, mot lu).
            local id, cfg = nil, nil
            if DWE.SpokenOwnStyle then id, cfg = DWE.SpokenOwnStyle() end
            local memo = DWE.IsMemorialClip and DWE.IsMemorialClip(SpokenCurClip())
            if not hex and not id and not memo then return c end
            local k = tostring(palette) .. (mat or "") .. (id or "") .. (memo and "m" or "")
            if not cache[k] then
                local n = {}
                for a, b in pairs(c) do n[a] = b end
                if cfg and cfg.hdr and cfg.body then
                    n.title, n.paragraph = cfg.hdr, cfg.body
                    n.highlight = DWE.ThemeMark(cfg) or n.highlight
                end
                if hex then n.highlight = hex end
                -- Hommage a une personne disparue : le mot lu garde la couleur du texte.
                if memo then n.highlight = n.paragraph or n.highlight end
                cache[k] = n
            end
            return cache[k]
        end
    end
    if type(theme) == "table" and type(theme.ThemeID) == "function" then
        local origThemeID = theme.ThemeID
        theme.ThemeID = function(self, ...)
            return DWE.SpokenThemeOverride() or origThemeID(self, ...)
        end
    end
    -- Mise en page "PNJ" pour tout (livres compris), avec ombre du texte selon le theme.
    if type(skin.Look) == "function" then
        local origLook = skin.Look
        local copies = {}
        skin.Look = function(self, ...)
            local look = origLook(self, ...)
            local looks = skin.art and skin.art.LOOKS
            local quest = looks and looks.quest
            -- Livre de DialogueUI ouvert : le lecteur prend sa page (metal pour les plaques).
            local st = DWE.SpokenStamp()
            if st and look == quest and st.left and type(looks) == "table" then
                return (st.plate and looks.stone or looks.paper) or look
            end
            if not st and look == quest and SpokenBookLeftAlone() and type(looks) == "table" then
                return ((DWE.RawPlate() or DWE.lastPlate) and looks.stone or looks.paper) or look
            end
            if not DWE.SpokenThemeOverride() or type(quest) ~= "table" then return look end
            local shadow = SpokenTextShadow()
            if not copies[shadow] then
                local c = {}
                for k, v in pairs(quest) do c[k] = v end
                c.shadow = shadow or nil
                copies[shadow] = c
            end
            return copies[shadow]
        end
    end
    if type(skin.Layout) == "function" then hooksecurefunc(skin, "Layout", PaintSpoken) end
    -- Texte de Spoken parcouru a la molette : quand la souris quitte le texte, il reprend tout
    -- seul la ligne lue (Spoken attendait un clic pour ca).
    local tr = rawget(env, "Transcript")
    local function HookTranscript()
        local fr = type(tr) == "table" and tr.frame
        if type(fr) ~= "table" or fr.dweFollowHook or not fr.HookScript then return end
        fr.dweFollowHook = true
        fr:HookScript("OnLeave", function()
            local token = {}
            tr.dweLeaveToken = token
            C_Timer.After(1.5, function()
                if tr.dweLeaveToken ~= token or not tr.manualScroll then return end
                local okM, over = pcall(fr.IsMouseOver, fr)
                if okM and over then return end
                tr.manualScroll = false
                if type(tr.Update) == "function" then pcall(tr.Update, tr) end
            end)
        end)
        fr:HookScript("OnEnter", function() tr.dweLeaveToken = nil end)
    end
    if type(tr) == "table" then
        HookTranscript()
        if type(tr.Initialize) == "function" then hooksecurefunc(tr, "Initialize", HookTranscript) end
        -- Epitaphe (hommage) : lignes centrees dans la petite fenetre, comme sur la pierre.
        if type(tr.Place) == "function" and not tr.dweCenterHook then
            tr.dweCenterHook = true
            hooksecurefunc(tr, "Place", function(self)
                local center = DWE.CenteredClip(SpokenCurClip())
                for _, label in ipairs(self.labels or {}) do
                    if label.SetJustifyH then
                        local p = label:GetParent()
                        if center and p then label:SetPoint("RIGHT", p, "RIGHT", 0, 0) end
                        if center or label.dweCentered then label:SetJustifyH(center and "CENTER" or "LEFT") end
                        label.dweCentered = center or nil
                    end
                end
            end)
        end
    end
    -- Pendant ses fondus "en une seule image", Spoken fait ignorer l'alpha du cadre a ses
    -- morceaux : notre fond fait pareil pour s'effacer au meme rythme.
    local function SyncBuffered(self)
        local parts = self.dweParts
        if not parts then return end
        for _, r in ipairs(parts.list) do
            if r.SetIgnoreParentAlpha then r:SetIgnoreParentAlpha(self.buffered and true or false) end
        end
    end
    if type(skin.Buffer) == "function" then hooksecurefunc(skin, "Buffer", SyncBuffered) end
    if type(skin.Unbuffer) == "function" then hooksecurefunc(skin, "Unbuffer", SyncBuffered) end
end

-- Redessine le lecteur Spoken tout de suite apres un changement d'option.
function DWE.RefreshSpoken()
    local skin = SpokenSkin()
    if skin and skin.frame and type(skin.RefreshConfig) == "function" then
        pcall(skin.RefreshConfig, skin)
    end
    if DWE.SpokenStyleSync then pcall(DWE.SpokenStyleSync) end
    if DWE.PaintSpokenSubtitle then pcall(DWE.PaintSpokenSubtitle) end
    if DWE.PaintSpokenMinimal then DWE.PaintSpokenMinimal() end
end

-- Les autres styles de Spoken (sous-titres, petite fenetre) : ceux qu'il montre sans DialogueUI.
-- Avec l'option "Adapter la fenetre Spoken au theme", ils prennent le fond et les couleurs du
-- theme de Storytale ; sinon ils gardent leur look d'origine. Tout passe par des accroches
-- protegees : si Spoken change sa fenetre, elle garde simplement son propre look.
do
local SPOKEN_GOLD = "|cffffd100"     -- mot lu, sur fond sombre (celui de Spoken)
local SPOKEN_RED = "|cff9c1a1a"      -- mot lu, sur papier clair (celui de Spoken sur parchemin)

-- Style du theme a dessiner derriere un lecteur Spoken, ou nil (look d'origine de Spoken).
local function SpokenOwnStyle()
    if DWE.SpokenThemeOverride() == nil then return nil end
    local id = SpokenStyle()
    local cfg = THEME_STYLES[id]
    if not cfg or cfg.clear then return nil end -- themes DialogueUI : seulement sur son lecteur
    return id, cfg
end
DWE.SpokenOwnStyle = SpokenOwnStyle

-- Place prise par le dessin d'un theme autour du texte (gauche, haut, droite, bas).
local function ThemeReach(cfg)
    if cfg.bg then return 14, 14, 14, 14 end
    if cfg.slice then return unpack(cfg.pad) end
    if cfg.bands then
        local il, it, ir, ib = unpack(cfg.inset)
        return il, it + (cfg.cap or 0), ir, ib + (cfg.cap or 0)
    end
    return 14, 14, 14, 14
end

-- Couleur d'un texte de Spoken. L'opacite n'est jamais touchee : Spoken s'en sert pour ses
-- fondus (le "(Arrete)" qui prend la place du titre, par exemple) ; `dim` eclaircit ou fonce
-- la couleur vers le gris a la place.
local function Ink(fs, c, dim, shadow)
    if type(fs) ~= "table" or not fs.SetTextColor then return end
    local r, g, b = c[1], c[2], c[3]
    if dim and dim < 1 then
        r, g, b = r * dim + 0.5 * (1 - dim), g * dim + 0.5 * (1 - dim), b * dim + 0.5 * (1 - dim)
    end
    local a = 1
    if fs.GetTextColor then
        local ok, _, _, _, ca = pcall(fs.GetTextColor, fs)
        if ok and type(ca) == "number" then a = ca end
    end
    fs:SetTextColor(r, g, b, a)
    if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, shadow and 1 or 0) end
end

---------------------------------------------------------------- Sous-titres
local SUB_REACH, SUB_TOP, SUB_BOTTOM = 40, 12, 12 -- les marges des sous-titres de Spoken
local SUB_INK = { title = { 1, 0.82, 0 }, grey = { 0.62, 0.62, 0.62 }, words = { 1, 1, 1 } }
local subParts, subArea
local subPaint = { id = nil }

local function SubGreys(sub)
    return { sub.dot, sub.label, sub.pausedLabel, sub.heldDot, sub.held, sub.moreDot, sub.more }
end
-- Couleurs du texte : celles du theme, ou celles de Spoken.
local function InkSubtitle(sub, cfg)
    local shadow = (not cfg) or cfg.shadow == 1
    local hdr = cfg and cfg.hdr or SUB_INK.title
    local body = cfg and cfg.body or SUB_INK.words
    Ink(sub.title, hdr, 1, shadow)
    for _, fs in ipairs(SubGreys(sub)) do
        if cfg then Ink(fs, body, 0.7, shadow) else Ink(fs, SUB_INK.grey, 1, true) end
    end
    for _, line in ipairs(sub.lines or {}) do Ink(line, body, 1, shadow) end
end
-- Mot lu : rouge fonce sur un papier clair (l'or de Spoken s'y lit mal).
local function SubHighlight(line, text)
    if line.dweInking or type(text) ~= "string" then return end
    -- Hommage a une personne disparue : le texte reste uni.
    if text:find("|c", 1, true) and DWE.IsMemorialClip(SpokenCurClip()) then
        line.dweInking = true
        line:SetText((text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
        line.dweInking = nil
        return
    end
    local mark = subPaint.cfg and DWE.ThemeMark(subPaint.cfg)
    if not mark or mark == SPOKEN_GOLD or not text:find(SPOKEN_GOLD, 1, true) then return end
    line.dweInking = true
    line:SetText((text:gsub(SPOKEN_GOLD, mark)))
    line.dweInking = nil
end
local function HookSubLine(line)
    if type(line) ~= "table" or line.dweInkHook or not line.SetText then return end
    line.dweInkHook = true
    hooksecurefunc(line, "SetText", SubHighlight)
end

-- Boutons de Spoken sous le texte : descendus sous le bas du cadre du theme.
local function PlaceSubControls(sub, below)
    local c = sub.controls
    if type(c) ~= "table" or not c.ClearAllPoints then return end
    c:ClearAllPoints()
    c:SetPoint("TOP", sub.shadow, "BOTTOM", 0, -2 - (below or 0))
end

function DWE.PaintSpokenSubtitle()
    local env = rawget(_G, "SpokenEnv")
    local sub = type(env) == "table" and rawget(env, "Subtitle")
    local fr = type(sub) == "table" and sub.frame
    local anchor = type(sub) == "table" and sub.shadow
    if not (fr and anchor) then return end
    subParts = subParts or CreateThemeParts(fr, fr:GetFrameLevel())
    -- La zone du texte : le bandeau de Spoken depasse de SUB_REACH de chaque cote.
    if not subArea then
        subArea = CreateFrame("Frame", nil, fr)
        subArea:EnableMouse(false)
        subArea:SetPoint("TOPLEFT", anchor, "TOPLEFT", SUB_REACH, -SUB_TOP)
        subArea:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -SUB_REACH, SUB_BOTTOM)
    end
    local base = tonumber(DWE.SpokenPlayerOpt("subtitleShadow")) or 0.5
    local id, cfg = SpokenOwnStyle()
    -- Sous-titres rendus a Spoken (Nearyn 06/12), comme la petite fenetre : le look Storytale
    -- passe par le Cadre du theme. L'ancien habillage reste en secours si celui-ci manque.
    if DWE.Narrator and DWE.Narrator.registered then id = nil end
    -- Sans cadre : pas de fond ni de bandeau, le texte et son ombre (comme les conversations).
    if id then
        subPaint.id, subPaint.cfg = id, cfg
        PaintThemeParts(subParts, subArea, nil, id)
        anchor:SetAlpha(0)
        InkSubtitle(sub, cfg)
        subPaint.inked = true
        local _, _, _, pb = ThemeReach(cfg)
        PlaceSubControls(sub, math.max(0, pb - SUB_BOTTOM) + 2)
    else
        subPaint.id, subPaint.cfg = nil, nil
        ClearThemeParts(subParts)
        anchor:SetAlpha(base)
        -- Retour au look de Spoken (une seule fois : on ne touche plus a ses couleurs ensuite).
        if subPaint.inked then subPaint.inked = nil; InkSubtitle(sub, nil); PlaceSubControls(sub, 0) end
    end
end

---------------------------------------------------------------- Petite fenetre
local miniParts, miniArea, miniPainted
-- Petite fenetre de Spoken remise en page comme son lecteur facon DialogueUI (la "carte") :
-- meme taille, petit portrait en haut a gauche, nom en petit, titre dessous, boutons en haut a
-- droite, texte en dessous. Mesures de ce lecteur (Spoken, DialogueUIPlayer.lua) a la taille
-- par defaut de DialogueUI ; l'echelle 0.65 est la sienne.
local CARD = {
    scale = 0.65 / 0.7,   -- son echelle, rapportee a "Taille de la fenetre" de Spoken (0.7 par defaut)
    width = 580,          -- largeur de la fenetre (marges comprises)
    side = 26,            -- marge de cote
    inset = 18,           -- haut du contenu (marge de la petite fenetre)
    face = 58, faceX = 47, faceY = 35,   -- portrait : diametre et centre (depuis le haut-gauche du contenu)
    textX = 86, nameY = -1, titleY = -22,
    nameSize = 16, titleSize = 23, wordsSize = 19, wordsGap = 7,
    buttons = 1.5, buttonsY = -27, buttonsX = -1,
    wordsY = -88,         -- haut du texte (Spoken : -44)
    wordsPad = 37,        -- retrait du texte de chaque cote de la colonne
    below = 69,           -- le cadre descend d'autant sous la fenetre de Spoken (texte plus bas)
}
DWE.SPOKEN_CARD = CARD
local cardOn
-- `want` : police de Storytale (carte) ; sans elle, celle d'origine de Spoken revient.
local function CardFont(fs, size, want)
    if type(fs) ~= "table" or not fs.GetFont then return end
    local face, _, flags = fs:GetFont()
    if want and not fs.dweOrigFace then fs.dweOrigFace = face end
    if not want and fs.dweOrigFace then want, fs.dweOrigFace = fs.dweOrigFace, nil end
    face = want or face
    if face then SafeSetFont(fs, face, size, flags) end
end
local function CardScale(mp, env)
    local fs = tonumber(DWE.SpokenPlayerOpt("scale")) or 0.7
    if mp.frame.SetScale then mp.frame:SetScale(fs * (cardOn and CARD.scale or 1)) end
end
-- Texte et barre de progression : Spoken les replace a chaque mise en page, on repasse apres.
local function CardDock(mp, env)
    if not cardOn then return end
    local frame, content = mp.frame, mp.content
    local inner = math.max(1, (frame:GetWidth() or CARD.width) - 2 * CARD.side)
    local wl = CARD.wordsPad
    local ww = math.max(1, inner - 2 * wl)
    local tr = rawget(env, "Transcript")
    local okH, words = pcall(tr.HeightForClip, tr, mp.clip)
    words = (okH and tonumber(words)) or 0
    -- Spoken mesure a sa taille de texte ; la carte ecrit plus grand : la hauteur de ses lignes.
    if words > 0 then
        local lines = 2
        if DWE.SpokenPlayerOpt("lines") == 1 then lines = 1 end
        words = lines * (CARD.wordsSize + CARD.wordsGap) + 4
    end
    if type(tr) == "table" and type(tr.Dock) == "function" then
        pcall(tr.Dock, tr, frame, content, "TOPLEFT", wl, CARD.wordsY, ww, words)
    end
    local track = mp.progress and mp.progress.track
    if track and track.SetPoint then
        -- Spoken la pose sous le texte (a -44 - mots - 6) : decalee comme le texte.
        local barTop = 44 + words + 6
        track:ClearAllPoints()
        track:SetPoint("TOPLEFT", content, "TOPLEFT", wl, CARD.wordsY - (barTop - 44))
        track:SetWidth(ww)
    end
end
local function CardOn(mp, env, palette, shadow)
    local frame, content = mp.frame, mp.content
    local hidePortrait = false
    hidePortrait = DWE.SpokenPlayerOpt("hidePortrait") and true or false
    cardOn = true
    -- Largeur de la carte, tant que le joueur n'a pas elargi la fenetre lui-meme.
    local saved
    pcall(function() saved = env.Addon:Layout().Minimal end)
    if not (type(saved) == "table" and saved.width) and math.abs((frame:GetWidth() or 0) - CARD.width) > 0.5 then
        frame:SetWidth(CARD.width)
    end
    CardScale(mp, env)
    content:ClearAllPoints()
    content:SetPoint("TOPLEFT", frame, "TOPLEFT", CARD.side, -CARD.inset)
    content:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -CARD.side, -CARD.inset)
    local pt = mp.portrait
    if pt and pt.SetScale then
        local k = CARD.face / 90
        pt:SetScale(k)
        pt:ClearAllPoints()
        pt:SetPoint("CENTER", content, "TOPLEFT", CARD.faceX / k, -CARD.faceY / k)
        pt:SetShown(not hidePortrait)
    end
    local x = hidePortrait and 0 or CARD.textX
    local ctl = mp.controls
    if ctl and ctl.SetScale then
        ctl:SetScale(CARD.buttons)
        ctl:ClearAllPoints()
        ctl:SetPoint("RIGHT", content, "TOPRIGHT", CARD.buttonsX / CARD.buttons, CARD.buttonsY / CARD.buttons)
    end
    if mp.name and ctl then
        mp.name:ClearAllPoints()
        mp.name:SetPoint("TOPLEFT", content, "TOPLEFT", x, CARD.nameY)
        mp.name:SetPoint("RIGHT", ctl, "LEFT", -8, 0)
        if mp.name.SetHeight then mp.name:SetHeight(CARD.nameSize + 4) end
    end
    if mp.title and mp.title.ClearAllPoints and ctl then
        mp.title:ClearAllPoints()
        mp.title:SetPoint("TOPLEFT", content, "TOPLEFT", x, CARD.titleY)
        mp.title:SetPoint("RIGHT", ctl, "LEFT", -8, 0)
        if mp.title.SetHeight then mp.title:SetHeight(CARD.titleSize + 6) end
    end
    -- (police de Storytale, comme la bulle : avant, la carte gardait celle de Spoken)
    local face = FontPath(DWE.ThemeFontId())
    CardFont(mp.name, CARD.nameSize, face)
    CardFont(mp.title and mp.title.text, CARD.titleSize, face)
    local cfg = palette
    local ink = { title = cfg.hdr, name = cfg.body, words = cfg.body, highlight = DWE.ThemeMark(cfg) or SPOKEN_GOLD }
    if DWE.IsMemorialClip(mp.clip or SpokenCurClip()) then
        local b = cfg.body
        ink.highlight = string.format("|cff%02x%02x%02x", math.floor(b[1] * 255 + 0.5), math.floor(b[2] * 255 + 0.5), math.floor(b[3] * 255 + 0.5))
    end
    Ink(mp.name, ink.name, 0.8, shadow)
    Ink(mp.title and mp.title.text, ink.title, 1, shadow)
    for _, fs in ipairs({ mp.stopped, mp.count, mp.held }) do Ink(fs, ink.name, 0.7, shadow) end
    do
        local lines = 2
        if DWE.SpokenPlayerOpt("lines") == 1 then lines = 1 end
        DWE.SpokenCaptionStyle({ color = ink.words, shadow = shadow, highlight = ink.highlight, lines = lines, size = CARD.wordsSize, lineGap = CARD.wordsGap, font = face })
    end
    CardDock(mp, env)
end
-- Retour a la petite fenetre de Spoken telle qu'il la dessine.
local function CardOff(mp, env)
    if not cardOn then return end
    cardOn = nil
    local pt = mp.portrait
    if pt and pt.SetScale then
        pt:SetScale(1)
        pt:ClearAllPoints()
        pt:SetPoint("TOPLEFT", mp.frame, "TOPLEFT", 0, -4)
    end
    if mp.controls and mp.controls.SetScale then
        mp.controls:SetScale(1)
        mp.controls:ClearAllPoints()
        mp.controls:SetPoint("RIGHT", mp.content, "TOPRIGHT", 0, -20)
    end
    if mp.name and mp.name.SetHeight then mp.name:SetHeight(21) end
    if mp.title and mp.title.SetHeight then mp.title:SetHeight(19) end
    if mp.name and mp.controls then
        mp.name:ClearAllPoints()
        mp.name:SetPoint("TOPLEFT", mp.content, "TOPLEFT", 0, 0)
        mp.name:SetPoint("RIGHT", mp.controls, "LEFT", -8, 0)
    end
    if mp.title and mp.title.ClearAllPoints and mp.controls then
        mp.title:ClearAllPoints()
        mp.title:SetPoint("TOPLEFT", mp.content, "TOPLEFT", 0, -21)
        mp.title:SetPoint("RIGHT", mp.controls, "LEFT", -8, 0)
    end
    CardFont(mp.name, 16)
    CardFont(mp.title and mp.title.text, 12)
    CardScale(mp, env)
    local pf = rawget(env, "PlayerFrame")
    if type(mp.RefreshConfig) == "function" and pf then pcall(mp.RefreshConfig, mp, pf) end
end
function DWE.SpokenCardOn() return cardOn and true or false end

-- Le cadre du theme autour de la petite fenetre ; `mp.dweArtExtra` l'agrandit vers le haut
-- pour y loger l'illustration du lieu (une seule carte).
function DWE.MiniAreaAnchor(mp)
    if not miniArea then return end
    miniArea:ClearAllPoints()
    miniArea:SetPoint("TOPLEFT", mp.frame, "TOPLEFT", CARD.side, -CARD.inset + 4 + (mp.dweArtExtra or 0))
    miniArea:SetPoint("BOTTOMRIGHT", mp.frame, "BOTTOMRIGHT", -CARD.side, 14 - CARD.below)
end
local function PaintMinimal()
    local env = rawget(_G, "SpokenEnv")
    local mp = type(env) == "table" and rawget(env, "MinimalPlayer")
    local panel = type(mp) == "table" and mp.panel
    if not (panel and mp.paper and mp.frame) then return end
    miniParts = miniParts or CreateThemeParts(panel, panel:GetFrameLevel())
    miniArea = miniArea or CreateFrame("Frame", nil, panel)
    local id, cfg = SpokenOwnStyle()
    -- Habillage EllesmereUI choisi dans Spoken : on le laisse.
    if panel.spokenEllesmere == true then id = nil end
    -- La petite fenetre est rendue a Spoken des que notre style "Cadre du theme" existe chez lui :
    -- la seule fenetre de Spoken habillee par Storytale est alors celle de ce style (Nearyn 06/12).
    -- Ancien habillage garde : il reprend si un jour Spoken n'accepte plus notre style.
    if DWE.Narrator and DWE.Narrator.registered then id = nil end
    mp.dweThemeId = id
    if id then
        -- Le cadre du theme autour de la colonne de texte de la carte (comme sur le lecteur
        -- facon DialogueUI, ou il entoure son contenu).
        DWE.MiniAreaAnchor(mp)
        PaintThemeParts(miniParts, miniArea, nil, id)
        mp.paper:SetAlpha(0)
        if panel.SetBackdropBorderColor then panel:SetBackdropBorderColor(1, 1, 1, 0) end
        miniPainted = true
        CardOn(mp, env, cfg, cfg.shadow == 1)
        -- La poignee de taille de Spoken au coin visible de notre cadre (elle restait au coin de
        -- sa fenetre, a mi-hauteur du bord du theme ; Nearyn 06/12).
        if mp.resizer and mp.resizer.SetPoint then
            local gx, gy = DWE.ThemeGripPad(cfg)
            mp.resizer:ClearAllPoints()
            mp.resizer:SetPoint("BOTTOMRIGHT", miniArea, "BOTTOMRIGHT", gx - 4, -(gy - 4))
            mp.dweResizerMoved = true
        end
    elseif miniPainted then
        -- Retour au look de Spoken : il redessine lui-meme son papier, son cadre et ses couleurs.
        miniPainted = nil
        ClearThemeParts(miniParts)
        CardOff(mp, env)
        if mp.dweResizerMoved and mp.resizer then
            mp.resizer:ClearAllPoints()
            mp.resizer:SetPoint("BOTTOMRIGHT", mp.frame, "BOTTOMRIGHT", -5, 12) -- (place de Spoken)
            mp.dweResizerMoved = nil
        end
        mp.paper:SetAlpha(1)
        local bronze = rawget(env, "Actions") and env.Actions.Bronze and env.Actions.Bronze()
        if panel.SetBackdropBorderColor then
            if bronze then panel:SetBackdropBorderColor(bronze[1], bronze[2], bronze[3], 1)
            else panel:SetBackdropBorderColor(1, 1, 1, 1) end
        end
        if type(mp.Dress) == "function" then pcall(mp.Dress, mp) end
    end
end
local miniBusy
function DWE.PaintSpokenMinimal()
    if miniBusy then return end
    miniBusy = true
    pcall(PaintMinimal)
    miniBusy = nil
    if DWE.ZoneArtRefresh then DWE.ZoneArtRefresh() end
end

-- Illustration de lieu (Spoken Places la fournit avec sa narration) au-dessus de la petite
-- fenetre de Spoken, qui ne la montre pas (seul son lecteur facon DialogueUI le fait). Option,
-- active par defaut. Tout passe par ZoneArtOf : le jour ou Spoken offre une fonction officielle
-- pour l'image d'une ligne, seule celle-ci change. Si la petite fenetre montre un jour l'image
-- elle-meme, Storytale se retire.
local ZONE_ART_GAP, ZONE_ART_ALPHA = 4, 0.95
local function ZoneArtOf(clip)
    local pic = type(clip) == "table" and type(clip.present) == "table" and clip.present.picture
    if type(pic) ~= "table" or not pic.file then return nil end
    return pic
end
DWE.ZoneArtOf = ZoneArtOf
function DWE.ZoneArtWanted() return DialogueWheelE_ZoneArt ~= false end
-- Marge entre l'image et le cadre du theme qui l'entoure.
local ZONE_ART_PAD = 8
-- Part du bas de l'image qui s'efface dans le fond de la carte, vers le texte.
local ZONE_ART_FADE = 0.45
-- Bord de papier peint dans les images de Spoken (512 x 256) : environ 24 px en haut et en bas,
-- 20 px sur les cotes, en bords dechires irreguliers.
local ZONE_ART_CROP_U, ZONE_ART_CROP_V = 0.05, 0.12
-- Agrandit (ou rend) le cadre du theme de la petite fenetre, et le redessine.
local function SetArtExtra(mp, extra)
    if (mp.dweArtExtra or 0) == extra then return end
    mp.dweArtExtra = extra
    if miniPainted and miniArea and mp.dweThemeId then
        DWE.MiniAreaAnchor(mp)
        PaintThemeParts(miniParts, miniArea, nil, mp.dweThemeId)
    end
end
function DWE.SpokenZoneArt(mp)
    if type(mp) ~= "table" or not (mp.frame and mp.panel) then return end
    local holder = mp.dweZoneHolder
    local pic = DWE.ZoneArtWanted() and ZoneArtOf(mp.clip) or nil
    -- La petite fenetre de Spoken a sa propre image : on ne double pas.
    if mp.picture ~= nil and mp.picture ~= mp.dweZoneArt then pic = nil end
    if not pic then
        if holder then holder:Hide() end
        SetArtExtra(mp, 0)
        return
    end
    if not holder then
        holder = CreateFrame("Frame", nil, mp.frame)
        holder:SetFrameLevel(mp.frame:GetFrameLevel() + 1)
        holder:EnableMouse(false)
        mp.dweZoneHolder = holder
        holder.parts = CreateThemeParts(holder, holder:GetFrameLevel())
        -- L'image sur son propre calque, au-dessus du cadre du theme : le fond du cadre (souvent
        -- sombre et semi-opaque) passait par-dessus et l'assombrissait.
        local layer = CreateFrame("Frame", nil, holder)
        layer:SetAllPoints(holder)
        layer:SetFrameLevel(holder:GetFrameLevel() + 5)
        layer:EnableMouse(false)
        local art = layer:CreateTexture(nil, "ARTWORK")
        mp.dweZoneArt = art
        if layer.CreateMaskTexture and art.AddMaskTexture then
            art.mask = layer:CreateMaskTexture()
            art.mask:SetAllPoints(art)
            art:AddMaskTexture(art.mask)
            art.maskOn = true
        end
    end
    local art = mp.dweZoneArt
    local id = miniPainted and mp.dweThemeId or nil
    art:SetTexture(pic.file)
    art:SetAlpha(ZONE_ART_ALPHA)
    art:ClearAllPoints()
    holder:ClearAllPoints()
    ClearThemeParts(holder.parts)
    if id then
        -- Une seule carte : le cadre du theme de la fenetre s'agrandit vers le haut, l'image en
        -- occupe le haut et son bas s'efface dans le fond, vers le texte.
        local pad = ZONE_ART_PAD
        local w = math.max(1, (mp.frame:GetWidth() or 0) - 2 * CARD.side - 2 * pad)
        -- Les images de Spoken ont un bord de papier clair peint dedans. Dans la carte d'un theme,
        -- on le retire (le fond du theme fait office de papier) : la scene seule, a ses proportions.
        local cfgT = THEME_STYLES[id]
        local frameless = cfgT and cfgT.none
        local cu, cv = ZONE_ART_CROP_U, ZONE_ART_CROP_V
        -- Sans fond (Frameless), l'image garde son papier et ses bords dechires. Option : garder
        -- aussi le papier dans la carte des autres themes (effet livre de contes).
        local paper = DialogueWheelE_ZoneArtPaper == true
        if frameless or paper then cu, cv = 0, 0 end
        local h = math.floor(w * ((1 - 2 * cv) * 256) / ((1 - 2 * cu) * 512) + 0.5)
        local function V(f) return cv + (1 - 2 * cv) * f end
        SetArtExtra(mp, h + pad)
        holder:SetPoint("TOPLEFT", miniArea, "TOPLEFT", pad, -pad)
        holder:SetSize(w, h)
        -- Sans fond (Frameless) : rien pour accueillir le fondu. Bords dechires de Spoken sur
        -- les quatre cotes, l'image juste au-dessus du texte.
        if frameless then
            for _, t in ipairs(holder.strips or {}) do t:Hide() end
            if art.mask then
                if not art.maskOn and art.AddMaskTexture then art:AddMaskTexture(art.mask); art.maskOn = true end
                art.mask:SetTexture(pic.mask or [[Interface\Buttons\WHITE8X8]], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            end
            art:SetTexCoord(0, 1, 0, 1)
            art:SetAllPoints(holder)
            art:Show()
            holder:Show()
            return
        end
        -- Le bas s'efface en bandes d'opacite decroissante. Bandes de hauteur entiere, sans
        -- calage sur la grille de pixels : des bandes de 2 pixels a cheval sur deux pixels
        -- laissaient des trous (l'image paraissait translucide a partir du fondu).
        local band = 3
        local fadeH = math.floor(h * ZONE_ART_FADE / band + 0.5) * band
        local solid = h - fadeH
        local n = math.max(1, fadeH / band)
        -- Meme rendu pour le haut et les bandes : pas de masque sur l'image dans la carte.
        if art.mask and art.maskOn and art.RemoveMaskTexture then
            art:RemoveMaskTexture(art.mask); art.maskOn = false
        end
        local function NoSnap(t)
            if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
            if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
        end
        NoSnap(art)
        art:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
        art:SetSize(w, solid)
        art:SetTexCoord(cu, 1 - cu, V(0), V(solid / h))
        local strips = holder.strips or {}
        holder.strips = strips
        for i = 1, #strips do strips[i]:Hide() end
        for i = 1, n do
            local t = strips[i] or art:GetParent():CreateTexture(nil, "ARTWORK")
            strips[i] = t
            NoSnap(t)
            t:SetTexture(pic.file)
            local y0 = solid + band * (i - 1)
            t:SetTexCoord(cu, 1 - cu, V(y0 / h), V((y0 + band) / h))
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y0)
            t:SetSize(w, band)
            -- Opacite au milieu de la bande, de pleine (en haut) a nulle (en bas). Courbe en S :
            -- la baisse demarre a plat, sans bord visible au debut du fondu.
            local x = (i - 0.5) / n
            t:SetAlpha(ZONE_ART_ALPHA * (1 - x * x * (3 - 2 * x)))
            t:Show()
        end
    else
        -- Look de Spoken : l'image seule au-dessus de la fenetre, avec ses bords dechires.
        SetArtExtra(mp, 0)
        for _, t in ipairs(holder.strips or {}) do t:Hide() end
        if art.mask then
            if not art.maskOn and art.AddMaskTexture then art:AddMaskTexture(art.mask); art.maskOn = true end
            art.mask:SetTexture(pic.mask or [[Interface\Buttons\WHITE8X8]], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        end
        art:SetTexCoord(0, 1, 0, 1)
        local panel = mp.panel
        local w = math.max(1, (panel:GetWidth() or 0) - 16)
        local h = math.floor(w / 2 + 0.5)
        holder:SetSize(w, h)
        art:SetAllPoints(holder)
        local top, screen = mp.frame:GetTop(), UIParent and UIParent:GetTop()
        local scale = (mp.frame:GetEffectiveScale() or 1) / ((UIParent and UIParent:GetEffectiveScale()) or 1)
        if top and screen and (top + h + ZONE_ART_GAP) * scale > screen then
            holder:SetPoint("TOP", panel, "BOTTOM", 0, -ZONE_ART_GAP)
        else
            holder:SetPoint("BOTTOM", panel, "TOP", 0, ZONE_ART_GAP)
        end
    end
    art:Show()
    holder:Show()
end
local function ZoneArtRefresh()
    local env = rawget(_G, "SpokenEnv")
    local mp = type(env) == "table" and rawget(env, "MinimalPlayer")
    if type(mp) == "table" then pcall(DWE.SpokenZoneArt, mp) end
end
DWE.ZoneArtRefresh = ZoneArtRefresh

-- Accroches posees une fois, des que Spoken est la (ses fenetres sont creees plus tard, a la
-- premiere replique : on repasse a leur creation et a chaque mise en page).
local stylesHooked = {}
function DWE.HookSpokenStyles()
    local env = rawget(_G, "SpokenEnv")
    if type(env) ~= "table" then return end
    local sub = rawget(env, "Subtitle")
    if type(sub) == "table" and not stylesHooked.sub and type(sub.Layout) == "function" then
        stylesHooked.sub = true
        local function Paint() pcall(DWE.PaintSpokenSubtitle) end
        if type(sub.Build) == "function" then hooksecurefunc(sub, "Build", Paint) end
        hooksecurefunc(sub, "Layout", Paint)
        -- Spoken remet l'opacite de son bandeau a chaque mise a jour.
        if type(sub.Update) == "function" then
            hooksecurefunc(sub, "Update", function(self)
                if subPaint.id and type(self.shadow) == "table" then self.shadow:SetAlpha(0) end
            end)
        end
        if type(sub.Line) == "function" then
            hooksecurefunc(sub, "Line", function(self, index)
                local line = self.lines and self.lines[index]
                HookSubLine(line)
                local cfg = subPaint.cfg
                if cfg and line then Ink(line, cfg.body, 1, cfg.shadow == 1) end
            end)
        end
        for _, line in ipairs(sub.lines or {}) do HookSubLine(line) end
        Paint()
    end
    local mp = rawget(env, "MinimalPlayer")
    -- Epitaphe : le titre (In Loving Memory) centre aussi ; l'etiquette au-dessus ne bouge pas.
    if type(mp) == "table" and not stylesHooked.miniCenter and type(mp.Count) == "function" then
        stylesHooked.miniCenter = true
        hooksecurefunc(mp, "Count", function(self)
            local t = self.title and self.title.text
            if not (t and t.SetJustifyH) then return end
            local center = DWE.CenteredClip(self.clip)
            if center then
                t:SetJustifyH("CENTER")
                -- Meme axe que l'epitaphe (zone de texte de Spoken), pas celui de la ligne du titre.
                local tr = rawget(env, "Transcript")
                local fr = type(tr) == "table" and tr.frame
                local d = 0
                if fr and fr.GetCenter and self.title.GetCenter then
                    local a, b = fr:GetCenter(), self.title:GetCenter()
                    if a and b then d = a - b end
                end
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", self.title, "TOPLEFT", d, 0)
                t:SetPoint("BOTTOMRIGHT", self.title, "BOTTOMRIGHT", d, 0)
                self.dweCentered = true
            elseif self.dweCentered then
                self.dweCentered = nil
                t:SetJustifyH("LEFT")
                if self.tail and self.tail.Fit then pcall(self.tail.Fit, self.tail, t, self.title:GetWidth() or 0) end
            end
        end)
    end
    if type(mp) == "table" and not stylesHooked.mini and type(mp.Dress) == "function" then
        stylesHooked.mini = true
        -- Dress : Spoken y remet son papier et ses couleurs ; on repasse juste apres.
        hooksecurefunc(mp, "Dress", DWE.PaintSpokenMinimal)
        if type(mp.RefreshConfig) == "function" then hooksecurefunc(mp, "RefreshConfig", DWE.PaintSpokenMinimal) end
        if type(mp.Layout) == "function" then
            hooksecurefunc(mp, "Layout", function(self)
                -- Nouvelle ligne (un PNJ, puis un livre...) : son propre habillage.
                if self.clip ~= self.dwePaintedClip then
                    self.dwePaintedClip = self.clip
                    DWE.PaintSpokenMinimal()
                end
                if cardOn then pcall(CardDock, self, env) end
                pcall(DWE.SpokenZoneArt, self)
            end)
        end
        DWE.PaintSpokenMinimal()
    end
    -- Spoken cache sa petite fenetre tant qu'une fenetre de dialogue du jeu est ouverte. Storytale
    -- garde celle-ci ouverte (invisible) sous la roue : quand le joueur choisit le lecteur Spoken
    -- (bouton de bascule ou touche), la fenetre du jeu ne "couvre" plus rien.
    local actions = rawget(env, "Actions")
    if type(actions) == "table" and not stylesHooked.covers and type(actions.DialogCovers) == "function" then
        stylesHooked.covers = true
        local origCovers = actions.DialogCovers
        actions.DialogCovers = function(...)
            -- Storytale decide : cachee quand ses regles cachent les fenetres de Spoken (texte de
            -- Storytale a l'ecran, lignes a la demande...), visible sinon pendant une conversation.
            if DWE.choiceBox and DWE.choiceBox:IsShown() or DWE.spokenHeldHide then
                return DWE.SpokenMinimalHidden()
            end
            return origCovers(...)
        end
        DWE.spokenCoversOwn = true
        local f = rawget(_G, "SpokenMinimalPlayerFrame")
        if f and f.dweMouseCut ~= nil then DWE.HideExtras(f, false) end
    end
    -- Sans DialogueUI, Spoken montre ses sous-titres par defaut : la carte les remplace, tant
    -- que le joueur n'a pas choisi lui-meme un style dans Spoken (en memoire seulement, rien
    -- n'est ecrit dans ses reglages).
    local addon = rawget(env, "Addon")
    if type(addon) == "table" and not stylesHooked.style and type(addon.PlayerStyle) == "function" then
        stylesHooked.style = true
        local origStyle = addon.PlayerStyle
        addon.PlayerStyle = function(self, ...)
            local style = origStyle(self, ...)
            if style == "subtitle" and DWE.SpokenCardWanted() then return "minimal" end
            return style
        end
        if type(addon.SetPlayerStyle) == "function" then
            hooksecurefunc(addon, "SetPlayerStyle", function() DialogueWheelE_SpokenStyleChosen = true end)
        end
        DWE.SpokenStyleSync()
        -- Les reglages par defaut de Storytale sont poses juste apres (meme connexion) : on repasse.
        if C_Timer and C_Timer.After then C_Timer.After(1, DWE.SpokenStyleSync) end
    end
end
-- Spoken redessine ses fenetres quand le style montre change (carte <-> sous-titres) : sinon
-- la petite fenetre n'est jamais creee et rien ne s'affiche jusqu'au /reload suivant.
local lastCard
function DWE.SpokenStyleSync()
    local want = DWE.SpokenCardWanted() and true or false
    if want == lastCard then return end
    lastCard = want
    local env = rawget(_G, "SpokenEnv")
    local pf = type(env) == "table" and rawget(env, "PlayerFrame")
    if type(pf) == "table" and type(pf.RefreshConfig) == "function" then pcall(pf.RefreshConfig, pf) end
    local tr = type(env) == "table" and rawget(env, "Transcript")
    if type(tr) == "table" and type(tr.RefreshConfig) == "function" then pcall(tr.RefreshConfig, tr) end
end
function DWE.SpokenCardWanted()
    if DWE.DUI_ON or DialogueWheelE_SpokenStyleChosen == true then return false end
    return DialogueWheelE_SpokenTheme == true
end
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function() pcall(DWE.HookSpokenStyles) end)
end
end

--------------------------------------------------------------------------------
-- Popup de texte
--------------------------------------------------------------------------------

local function StringLength(s)
    if s == nil or (issecretvalue and issecretvalue(s)) then return 0 end
    return #s
end

local function IsBubbleTheme()
    return DWE.BubbleSkin() ~= nil
end
DWE.IsBubbleTheme = IsBubbleTheme

-- Theme Cinematique : deux bandes noires (haut et bas de l'ecran), sous toute l'interface.
-- Le texte se place en sous-titre, centre dans la bande du bas.
local cineBars = CreateFrame("Frame", nil, UIParent)
cineBars:SetAllPoints(UIParent)
cineBars:SetFrameStrata("BACKGROUND")
cineBars:EnableMouse(false)
cineBars:Hide()
do -- (bloc : ses variables ne comptent pas dans la limite du fichier)
local cineTop = cineBars:CreateTexture(nil, "BACKGROUND")
cineTop:SetColorTexture(0, 0, 0, 1)
cineTop:SetPoint("TOPLEFT")
cineTop:SetPoint("TOPRIGHT")
local cineBot = cineBars:CreateTexture(nil, "BACKGROUND")
cineBot:SetColorTexture(0, 0, 0, 1)
cineBot:SetPoint("BOTTOMLEFT")
cineBot:SetPoint("BOTTOMRIGHT")
cineBars.alpha = 0
-- Les bandes noires arretent la souris : l'interface effacee dessous (barres d'action, menu du
-- jeu) se cliquait a travers (sorts, objets, menus ; Nearyn 07/12). Au-dessus du jeu, sous nos
-- cadres (roue, replique, details en DIALOG et plus).
cineBars.blocks = {}
for i, tex in ipairs({ cineTop, cineBot }) do
    local b = CreateFrame("Frame", "DWE_CineBlock" .. i, cineBars)
    b:SetFrameStrata("HIGH")
    b:SetAllPoints(tex)
    b:EnableMouse(true)
    if b.EnableMouseWheel then b:EnableMouseWheel(true) end
    b:Hide()
    cineBars.blocks[i] = b
end

-- Pendant une cinematique, le reste de l'interface s'efface en fondu avec les bandes et revient
-- a la fin. On ne touche qu'a l'opacite (jamais Hide/Show), et rien n'est efface en combat.
-- Restent visibles : l'addon, DialogueUI/Spoken (deja geres), les infobulles et les fenetres
-- systeme (menu Echap, options, fenetres de confirmation).
local hiddenUI = {} -- cadre -> opacite d'origine
local protectedUI = {} -- cadres proteges parmi eux : rendus des l'entree en combat
local plateUI = {} -- plaques de nom parmi eux : le jeu remet leur opacite, reappliquee a chaque image
-- Noms caches en ce moment (option "Cacher l'interface" ou Cinematique, "Noms" non coche).
function DWE.NamesHidden()
    if not (DWE.cineBars and DWE.cineBars.want) then return false end
    local keep = (not DWE.camSetupActive) and DialogueWheelE_HideKeep or nil
    return not (type(keep) == "table" and keep.names)
end
local ignoredUI = {} -- cadres remis a suivre l'opacite de leur parent (a rendre a la fin)
local KEEP_UI = {
    GameTooltip = true, ItemRefTooltip = true, ShoppingTooltip1 = true, ShoppingTooltip2 = true,
    GameMenuFrame = true, SettingsPanel = true, InterfaceOptionsFrame = true, StaticPopup1 = true,
    StaticPopup2 = true, StaticPopup3 = true, StaticPopup4 = true,
    GossipFrame = true, QuestFrame = true, ItemTextFrame = true, GuildRegistrarFrame = true, -- deja geres par l'addon
}
local function KeepFrame(fr)
    if fr == choiceBox or fr == textBox or fr == DWE.bubble or fr == DWE.cineBars then return true end
    local ok, name = pcall(fr.GetName, fr)
    if not ok or type(name) ~= "string" then return false end
    if name:find("^DaylightUI") and DWE.DaylightFade() then return true end -- (son propre fondu : voir DaylightHush)
    return KEEP_UI[name] or name:find("^DialogueWheelE") or name:find("^Storytale") or name:find("^DWE") or name:find("^DUI")
        or name:find("^Spoken") or name:find("^StaticPopup")
end
-- DaylightUI anime lui-meme l'opacite de ses cadres (sa documentation demande de ne pas y
-- toucher) : effaces par nous, ils se battaient avec son fondu et restaient invisibles apres la
-- conversation (signale par un joueur le 30/11). On lui demande plutot de les endormir, avec son
-- propre mecanisme (celui des vols et du feu de camp), et on ne touche plus a ses cadres.
function DWE.DaylightFade()
    local d = rawget(_G, "DaylightUI")
    local f = type(d) == "table" and d.Fade
    if type(f) == "table" and type(f.Hush) == "function" and type(f.Unhush) == "function" then return f end
    return nil
end
-- Ses zones (cles "Module.zone") a endormir, sauf ce que le joueur garde.
function DWE.DaylightHushAreas()
    local keep = (not DWE.camSetupActive) and DialogueWheelE_HideKeep or nil
    if type(keep) ~= "table" or not next(keep) then return { "" } end
    local list = {}
    local function Add(...) for _, p in ipairs({ ... }) do list[#list + 1] = p end end
    if not keep.bars then Add("ActionBars") end
    if not keep.auras then Add("Buffs") end
    if not keep.chat then Add("Chat") end
    if not keep.units then Add("UnitFrames") end
    if not keep.tracker then Add("Quests") end
    if keep.minimap and not keep.tracker then
        Add("InfoPanel.tracker")
    elseif keep.tracker and not keep.minimap then
        Add("InfoPanel.panel", "InfoPanel.xp", "InfoPanel.data", "InfoPanel.databar", "InfoPanel.meter", "InfoPanel.threat")
    elseif not keep.minimap then
        Add("InfoPanel")
    end
    Add("QoL", "Nameplates")
    return list
end
local daylightHushed = false
function DWE.DaylightHush(on)
    local f = DWE.DaylightFade()
    if not f then return end
    on = on and true or false
    if not on and not daylightHushed then return end
    daylightHushed = on
    -- (Hush remplace la liste : rappele, il suit un changement de ce que le joueur garde)
    if on then pcall(f.Hush, "storytale", DWE.DaylightHushAreas())
    else pcall(f.Unhush, "storytale") end
end
-- "Cacher l'interface" : tout s'efface, sauf ce que le joueur choisit de garder (rien par defaut).
-- Noms des cadres du jeu et des addons d'interface les plus courants (ElvUI, GW2 UI, Bartender,
-- Dominos, Chattynator, Prat, SexyMap, Shadowed Unit Frames, Grid2, VuhDo, Cell...).
local KEEP_GROUPS = {
    { id = "chat", "^ChatFrame%d", "^GeneralDockManager", "^ChatFrameMenuButton", "^ChatFrameChannelButton",
        "^ChatFrameToggleVoice", "^QuickJoinToastButton", "^ChatAlertFrame", "^Chattynator", "^LeftChat", "^RightChat",
        "^ElvUI_Chat", "^Prat", "^GwChat", "^GW2_Chat", "^Glass" },
    { id = "minimap", "^MinimapCluster", "^Minimap", "^MMHolder", "^ElvUI_Minimap", "^SexyMap", "^GwMinimap", "^GW2_Minimap" },
    { id = "units", "^PlayerFrame", "^TargetFrame", "^FocusFrame", "^PetFrame", "^PartyFrame", "^PartyMemberFrame",
        "^CompactRaidFrame", "^CompactPartyFrame", "^ElvUF_", "^oUF", "^SUFUnit", "^SUFHeader", "^Gw.*Unit", "^GW2_.*Unit",
        "^Grid2", "^Vd%d", "^VuhDo", "^CellMain", "^CellParent", "^ZPerl" },
    { id = "bars", "^MainMenuBar", "^MainActionBar", "^MultiBar", "^StanceBar", "^PetActionBar", "^PossessActionBar",
        "^MicroMenu", "^MicroButtonAndBagsBar", "^BagsBar", "^StatusTrackingBarManager", "^Bartender4", "^BT4",
        "^ElvUI_Bar", "^ElvUI_StanceBar", "^ElvUI_MicroBar", "^Dominos", "^GwActionBar", "^GwMultiBar", "^GW2_.*Bar" },
    { id = "auras", "^BuffFrame", "^DebuffFrame", "^TemporaryEnchantFrame", "^ElvUIPlayerBuffs", "^ElvUIPlayerDebuffs",
        "^GwPlayerAuras", "^GW2_.*Aura" },
    { id = "names" }, -- noms des personnages au-dessus des tetes (reglages du jeu, voir HideNames)
    { id = "tracker", "^ObjectiveTracker", "^QuestWatchFrame", "^WatchFrame", "^KT_", "^!KalielsTracker", "^GwQuestTracker", "^GW2_.*Tracker" },
}
DWE.HIDEUI_KEEP_GROUPS = KEEP_GROUPS
-- /storytale perfui : temps passe a cacher l'interface, en millisecondes, par etape, et la pire
-- image pendant la mesure.
DWE.hidePerf = nil
function DWE.PerfNow() return DWE.hidePerf and debugprofilestop and debugprofilestop() or nil end
function DWE.PerfAdd(key, t0)
    local p = DWE.hidePerf
    if not (p and t0 and debugprofilestop) then return end
    local ms = debugprofilestop() - t0
    local e = p[key] or { n = 0, ms = 0, max = 0 }
    p[key] = e
    e.n, e.ms = e.n + 1, e.ms + ms
    if ms > e.max then e.max = ms end
end
function DWE.StartHidePerf()
    DWE.hidePerf = {}
    DWE.hidePerfWorst = 0
    local f = DWE.hidePerfFrame or CreateFrame("Frame")
    DWE.hidePerfFrame = f
    f:SetScript("OnUpdate", function(_, dt)
        if not DWE.hidePerf then f:SetScript("OnUpdate", nil) return end
        if dt > (DWE.hidePerfWorst or 0) then DWE.hidePerfWorst = dt end
    end)
end
function DWE.PerfReport()
    local p = DWE.hidePerf
    if not p then return end
    local P = function(t) print("|cffd4af37Storytale|r perfui " .. t) end
    local keys = {}
    for k, e in pairs(p) do if type(e) == "table" then keys[#keys + 1] = k end end
    table.sort(keys)
    if #keys == 0 then P(": rien mesure (parle a un PNJ avec Cacher l'interface)") end
    for _, k in ipairs(keys) do
        local e = p[k]
        P(string.format("%s : %d fois, %.1f ms en tout, %.1f ms max", k, e.n, e.ms, e.max))
    end
    if (DWE.hidePerfWorst or 0) > 0 then P(string.format("pire image : %.0f ms", DWE.hidePerfWorst * 1000)) end
    DWE.hidePerf = nil
end
local function KeptByPlayer(fr)
    local keep = (not DWE.camSetupActive) and DialogueWheelE_HideKeep or nil
    if type(keep) ~= "table" or not next(keep) then return false end
    local ok, name = pcall(fr.GetName, fr)
    if not ok or type(name) ~= "string" then return false end
    for _, g in ipairs(KEEP_GROUPS) do
        if keep[g.id] then
            for _, pat in ipairs(g) do if name:find(pat) then return true end end
        end
    end
    return false
end
-- Cadre qui en contient un a garder (ElvUIParent : toute l'interface d'ElvUI est dedans) : on
-- efface alors ses enfants un par un, sauf celui-la, au lieu du cadre entier.
local function HoldsKept(fr, depth)
    local okC, kids = pcall(function() return { fr:GetChildren() } end)
    if not okC then return false end
    for _, k in ipairs(kids) do
        if KeptByPlayer(k) or (depth > 1 and HoldsKept(k, depth - 1)) then return true end
    end
    return false
end
-- Un autre addon change l'opacite d'un cadre efface (Auto Hide UI, fondu d'un chat...) : c'est sa
-- nouvelle opacite qu'on rendra a la fin, et jamais celle d'avant (on ne remontre pas ce qu'il cache).
local fading = false
local hookedAlpha = {}
local function FadeOne(fr, a)
    fading = true
    pcall(fr.SetAlpha, fr, a)
    fading = false
end
local function WatchAlpha(fr)
    if hookedAlpha[fr] then return end
    hookedAlpha[fr] = true
    pcall(hooksecurefunc, fr, "SetAlpha", function(self, a)
        if fading or not hiddenUI[self] or type(a) ~= "number" then return end
        if issecretvalue and issecretvalue(a) then return end
        hiddenUI[self] = a
        FadeOne(self, a * (1 - (DWE.cineBars and DWE.cineBars.alpha or 0)))
    end)
end
-- Noms au-dessus des personnages (joueurs, PNJ, familiers...) : des reglages du jeu (CVars), pas
-- des cadres. Leurs valeurs sont gardees dans les sauvegardes pendant la conversation, pour etre
-- rendues meme apres un plantage ou une deconnexion (au chargement suivant).
local NAME_CVARS = { "UnitNameOwn", "UnitNameNPC", "UnitNamePlayerGuild", "UnitNamePlayerPVPTitle",
    "UnitNameFriendlyPlayerName", "UnitNameEnemyPlayerName", "UnitNameFriendlyPetName", "UnitNameEnemyPetName",
    "UnitNameFriendlyGuardianName", "UnitNameEnemyGuardianName", "UnitNameFriendlyTotemName", "UnitNameEnemyTotemName",
    "UnitNameGuildTitle", "UnitNameNonCombatCreatureName", "UnitNameFriendlySpecialNPCName", "UnitNameHostleNPC",
    "UnitNameInteractiveNPC" }
local function RestoreNames()
    local saved = DialogueWheelE_NameCVars
    if type(saved) ~= "table" then DialogueWheelE_NameCVars = nil return end
    for k, v in pairs(saved) do pcall(SetCVar, k, v) end
    DialogueWheelE_NameCVars = nil
end
DWE.RestoreNames = RestoreNames
local function HideNames(fromOption)
    if type(DialogueWheelE_NameCVars) == "table" then return end
    if not (GetCVar and SetCVar) or (InCombatLockdown and InCombatLockdown()) then return end
    -- ("Garder visible : noms" vaut pour "Cacher l'interface" ; l'option des noms, elle, les cache)
    if not fromOption and not DWE.camSetupActive and type(DialogueWheelE_HideKeep) == "table" and DialogueWheelE_HideKeep.names then return end
    local saved = {}
    for _, k in ipairs(NAME_CVARS) do
        local ok, v = pcall(GetCVar, k)
        if ok and v ~= nil and v ~= "0" then saved[k] = v end
    end
    DialogueWheelE_NameCVars = saved
    for k in pairs(saved) do pcall(SetCVar, k, "0") end
end
-- Ce qui est accroche a la mini-carte (boutons LibDBIcon, icones de Questie et des autres
-- addons) ne suivait pas son opacite : chaque enfant est efface lui-meme. Revu deux fois par
-- seconde : Questie en ajoute en continu.
function DWE.HideMinimapPins()
    if InCombatLockdown and InCombatLockdown() then return end
    local keep = (not DWE.camSetupActive) and DialogueWheelE_HideKeep or nil
    if type(keep) == "table" and keep.minimap then return end
    local mm = rawget(_G, "Minimap")
    if type(mm) ~= "table" or not mm.GetChildren then return end
    for _, k in ipairs({ mm:GetChildren() }) do
        pcall(function()
            if hiddenUI[k] or (k.IsForbidden and k:IsForbidden()) or not k:IsShown() then return end
            local a = k:GetAlpha()
            if type(a) == "number" and not (issecretvalue and issecretvalue(a)) and a > 0 then
                hiddenUI[k] = a
                if k.IsProtected and k:IsProtected() then protectedUI[k] = true end
                WatchAlpha(k)
                FadeOne(k, a * (1 - (DWE.cineBars and DWE.cineBars.alpha or 0)))
            end
        end)
    end
end
-- Une plaque de nom (hors d'UIParent), sauf celle du PNJ a qui l'on parle.
local function CollectPlate(plate)
    if (plate.IsForbidden and plate:IsForbidden()) or hiddenUI[plate] then return false end
    local token = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if token and UnitIsUnit and UnitIsUnit(token, "npc") then return false end
    local a = plate:GetAlpha()
    if type(a) == "number" and not (issecretvalue and issecretvalue(a)) and a > 0 then
        hiddenUI[plate] = a
        plateUI[plate] = true
        WatchAlpha(plate)
        return true
    end
    return false
end
DWE.CollectPlate = CollectPlate
local function CollectUI()
    if InCombatLockdown and InCombatLockdown() then return end
    local t0 = DWE.PerfNow()
    HideNames()
    DWE.PerfAdd("names", t0)
    t0 = DWE.PerfNow()
    if not UIParent.GetChildren then return end
    local list = { UIParent:GetChildren() }
    -- (chaque cadre dans un pcall : un cadre interdit aux addons ne doit rien casser)
    local function One(fr, depth)
        if fr.IsForbidden and fr:IsForbidden() then return end
        if KeepFrame(fr) or KeptByPlayer(fr) then return end
        if (depth or 0) < 2 and HoldsKept(fr, 2 - (depth or 0)) then
            for _, k in ipairs({ fr:GetChildren() }) do pcall(One, k, (depth or 0) + 1) end
            return
        end
        -- Fenetres qui ignorent l'opacite de leur parent (fenetres de chat de Chattynator) : elles
        -- la suivent de nouveau le temps de la conversation, pour s'effacer avec le reste.
        for _, k in ipairs({ fr:GetChildren() }) do
            pcall(function()
                if k:IsForbidden() or ignoredUI[k] or hiddenUI[k] or KeepFrame(k) or KeptByPlayer(k) then return end
                local ign = k:IsIgnoringParentAlpha()
                -- (valeur secrete du jeu : on n'y touche pas)
                if issecretvalue and issecretvalue(ign) then return end
                if ign == true then
                    if k:IsProtected() then
                        -- cadre protege (la carte de la mini-carte) : son opacite a lui, rendue
                        -- avant le combat (voir RestoreProtectedUI)
                        local a = k:GetAlpha()
                        if type(a) == "number" and a > 0 and k:IsShown() then
                            hiddenUI[k] = a
                            protectedUI[k] = true
                            WatchAlpha(k)
                        end
                    else
                        k:SetIgnoreParentAlpha(false)
                        ignoredUI[k] = true
                    end
                end
            end)
        end
        if fr:IsShown() and not hiddenUI[fr] then
            local a = fr:GetAlpha()
            if type(a) == "number" and not (issecretvalue and issecretvalue(a)) and a > 0 then
                hiddenUI[fr] = a
                WatchAlpha(fr)
            end
        end
    end
    for _, fr in ipairs(list) do pcall(One, fr, 0) end
    -- La carte de la mini-carte ne suit pas toujours l'opacite de son cadre (vu en jeu le 27/11 :
    -- cadre et fond effaces, carte et boutons encore la) : elle est effacee elle-meme.
    local mm = rawget(_G, "Minimap")
    if type(mm) == "table" and not hiddenUI[mm] then
        pcall(function()
            if (mm.IsForbidden and mm:IsForbidden()) or KeptByPlayer(mm) or not mm:IsShown() then return end
            local keep = (not DWE.camSetupActive) and DialogueWheelE_HideKeep or nil
            if type(keep) == "table" and keep.minimap then return end
            local a = mm:GetAlpha()
            if type(a) == "number" and not (issecretvalue and issecretvalue(a)) and a > 0 then
                hiddenUI[mm] = a
                if mm.IsProtected and mm:IsProtected() then protectedUI[mm] = true end
                WatchAlpha(mm)
            end
        end)
    end
    pcall(DWE.HideMinimapPins)
    DWE.PerfAdd("interface", t0)
    -- Plaques de nom (hors d'UIParent) et tout ce que d'autres addons y accrochent (icones de
    -- quetes de Questie...), sauf celle du PNJ a qui l'on parle (Storytale s'en sert deja) et sauf
    -- si le joueur garde les noms.
    local t1 = DWE.PerfNow()
    local keep = (not DWE.camSetupActive) and DialogueWheelE_HideKeep or nil
    if type(keep) == "table" and keep.names then return end
    local okP, plates = pcall(function() return C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() end)
    if okP and type(plates) == "table" then
        for _, plate in ipairs(plates) do pcall(CollectPlate, plate) end
    end
    DWE.PerfAdd("plates", t1)
end
DWE.CollectHiddenUI = CollectUI
local function FadeUI(f)
    for fr, a in pairs(hiddenUI) do FadeOne(fr, a * (1 - f)) end
end
local function RestoreProtectedUI()
    for fr in pairs(protectedUI) do
        local a = hiddenUI[fr]
        if a then FadeOne(fr, a) end
        hiddenUI[fr] = nil
    end
    wipe(protectedUI)
end
DWE.RestoreProtectedUI = RestoreProtectedUI
-- Une fois effaces, les cadres non proteges sont aussi caches pour de bon (Hide) : invisibles,
-- ils restaient sous la souris (bulle d'aide d'un bouton de la mini-carte) et la fleche du joueur
-- restait sur la mini-carte. On retient s'ils doivent revenir : un autre addon qui les cache ou
-- les montre entre-temps a le dernier mot (jamais de cadre remontre qu'il a cache).
local shownUI = {} -- cadre cache par nous -> doit-il revenir a la fin
local showing = false
local hookedShown = {}
local function WatchShown(fr)
    if hookedShown[fr] then return end
    hookedShown[fr] = true
    local function Their(self, show)
        if showing or shownUI[self] == nil then return end
        shownUI[self] = show and true or false
        if show and DWE.cineBars and DWE.cineBars.want and not (InCombatLockdown and InCombatLockdown()) then
            showing = true
            pcall(self.Hide, self)
            showing = false
        end
    end
    pcall(hooksecurefunc, fr, "Show", function(self) Their(self, true) end)
    pcall(hooksecurefunc, fr, "Hide", function(self) Their(self, false) end)
    pcall(hooksecurefunc, fr, "SetShown", function(self, v) Their(self, v) end)
end
local function HideFaded()
    if InCombatLockdown and InCombatLockdown() then return end
    for fr in pairs(hiddenUI) do
        if shownUI[fr] == nil and not protectedUI[fr] and not plateUI[fr] then
            pcall(function()
                if fr:IsForbidden() or fr:IsProtected() or not fr:IsShown() then return end
                WatchShown(fr)
                shownUI[fr] = true
                showing = true
                fr:Hide()
                showing = false
            end)
            showing = false
        end
    end
end
local function ShowBack()
    for fr, back in pairs(shownUI) do
        if back then
            showing = true
            pcall(fr.Show, fr)
            showing = false
        end
    end
    wipe(shownUI)
end
DWE.ShowBackUI = ShowBack
local function RestoreUI()
    if DWE.cineBars then DWE.cineBars.collectedAt = nil end
    ShowBack()
    -- (option des noms, conversation encore ouverte : ils restent caches jusqu'a la fin)
    if DialogueWheelE_HideNames == true and DWE.ConvOpenForNames() then DWE.convNames = true else RestoreNames() end
    wipe(protectedUI)
    wipe(plateUI)
    FadeUI(0)
    wipe(hiddenUI)
    -- (jamais de cadre protege ici : rendu meme en combat)
    for k in pairs(ignoredUI) do pcall(k.SetIgnoreParentAlpha, k, true) end
    wipe(ignoredUI)
end
DWE.HiddenUI = hiddenUI
-- Choix de ce qu'on garde change pendant une conversation : on rend tout et on recommence.
function DWE.RefreshHideUI()
    if not DWE.cineBars or not DWE.cineBars:IsShown() then return end
    RestoreUI()
    if DWE.cineBars.want then
        CollectUI()
        FadeUI(DWE.cineBars.alpha or 0)
        DWE.DaylightHush(true)
    end
end

cineBars:SetScript("OnUpdate", function(self, dt)
    for i, b in ipairs(self.blocks) do
        local tex = i == 1 and cineTop or cineBot
        -- (une fenetre ouverte, sac ou marchand, garde la souris : la roue passe alors sous elle)
        local on = (self.want and tex:IsShown() and not DWE.windowOpen) and true or false
        if b:IsShown() ~= on then b:SetShown(on) end
    end
    local target = self.want and 1 or 0
    -- Entree presque instantanee (~0,1 s) : l'interface ne deborde plus dans la conversation
    -- (Nearyn 07/12). Le retour de l'interface garde son fondu doux.
    local speed = (target > self.alpha) and 25 or 6
    local a = self.alpha + (target - self.alpha) * math.min(1, dt * speed)
    if math.abs(target - a) < 0.01 then a = target end
    self.alpha = a
    -- Bandes noires (et ce qui est pose dessus) : leur propre fondu, rapide dans les deux sens
    -- (~0,1 s) ; seule l'interface du jeu revient en fondu doux (Nearyn 07/12).
    local b = (self.barA or 0) + (target - (self.barA or 0)) * math.min(1, dt * 25)
    if math.abs(target - b) < 0.01 then b = target end
    self.barA = b
    self:SetAlpha(b)
    -- Pendant le fondu a chaque image ; ensuite dix fois par seconde (si un autre addon
    -- remontre un cadre ou change son opacite, comme le fondu d'un chat, il repart).
    self.tick = (self.tick or 0) + dt
    if a ~= self.lastA or self.tick > 0.1 then
        self.lastA, self.tick = a, 0
        FadeUI(a)
    end
    -- (plaques : a chaque image, le jeu leur rend leur opacite de lui-meme)
    for fr in pairs(plateUI) do
        local o = hiddenUI[fr]
        if o then
            local v = o * (1 - a)
            local okG, cur = pcall(fr.GetAlpha, fr)
            if okG and type(cur) == "number" and math.abs(cur - v) > 0.01 then FadeOne(fr, v) end
        end
    end
    self.pinTick = (self.pinTick or 0) + dt
    if self.want and self.pinTick > 0.5 then
        self.pinTick = 0
        pcall(DWE.HideMinimapPins)
    end
    -- Tout efface : cache pour de bon. Retour : remontre avant de reapparaitre en fondu.
    if self.want and a == 1 then
        local t0 = DWE.PerfNow()
        HideFaded()
        if next(hiddenUI) then DWE.PerfAdd("hide", t0) end
    elseif not self.want and next(shownUI) then ShowBack() end
    if a == 0 and not self.want then
        RestoreUI()
        self:Hide()
    end
end)
DWE.cineBars = cineBars

local function ScreenHeight()
    local ok, h = pcall(UIParent.GetHeight, UIParent)
    return (ok and type(h) == "number" and h > 0) and h or 768
end

function DWE.PlaceCinema(textH)
    DWE.cineTextH = textH
    local barH = math.max(ScreenHeight() * 0.12, textH + 36)
    cineTop:SetHeight(ScreenHeight() * 0.09)
    cineBot:SetHeight(barH)
    textBox:ClearAllPoints()
    textBox:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, math.floor((barH - textH) / 2))
    if DWE.CineLayout then pcall(DWE.CineLayout) end
end
-- Theme Cinematique : les choix dans le bandeau noir du bas, a droite de la replique, separes
-- par un filet dore ; 3 visibles, les autres a la molette (disposition validee par Nearyn, 02/12 ;
-- la roue n'est plus accrochee au PNJ, illisible sans fond, Tiradox 01/12).
-- Theme Cinematique, disposition en bandeau (choix et details dans la bande noire). Option
-- "Roue pres du PNJ (ancien style)" : la roue reste accrochee au PNJ, la replique seule dans la
-- bande, comme avant la 1.19.5 (Nearyn 06/12 : pour ceux qui preferaient l'ancien).
function DWE.CineBand()
    return DWE.IsCinema() and DialogueWheelE_CineClassic ~= true
end
function DWE.CineWheelOn()
    return DWE.CineBand() and not DWE.bookMode and textBox:IsShown() and choiceBox:IsShown() and true or false
end
DWE.CINE_GAP = 56
-- Filet entre la replique et les choix : tres pale, il s'efface vers les deux bouts (deux moities
-- en degrade, comme le trait de la recherche des vols ; Nearyn 06/12).
-- (deux filets : replique | choix, et details | replique ; cineBot est une texture, pas un cadre)
cineBars.seps = {}
for k = 1, 2 do
    local pair = { cineBars:CreateTexture(nil, "ARTWORK"), cineBars:CreateTexture(nil, "ARTWORK") }
    for _, t in ipairs(pair) do t:SetWidth(1); t:Hide() end
    cineBars.seps[k] = pair
end
function DWE.CineSepPaint(x, mid, h, k)
    local pair = cineBars.seps[k or 1]
    local c = (THEME_STYLES.cinema and THEME_STYLES.cinema.hdr) or { 0.85, 0.66, 0.32 }
    local a = DWE.CINE_SEP_ALPHA or 0.3
    local mk = rawget(_G, "CreateColor")
    -- (un pixel de large, pose sur un pixel entier : centre sur x, l'un tombait a cheval sur
    -- deux pixels et paraissait deux fois plus large que l'autre, Nearyn 06/12)
    local px = DWE.PixelSize(cineBars) or 1
    local xl = math.floor((x - px / 2) / px + 0.5) * px
    for i, t in ipairs(pair) do
        t:ClearAllPoints()
        t:SetHeight(math.max(1, h / 2))
        t:SetWidth(px)
        if i == 1 then t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", xl, mid) else t:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", xl, mid) end
        t:SetColorTexture(1, 1, 1, 1)
        -- (vertical : le premier coloris est en bas ; le haut du filet du dessus s'efface, le bas de celui du dessous aussi)
        local c0, c1 = c, c
        local okG = false
        if t.SetGradient and mk then
            okG = pcall(t.SetGradient, t, "VERTICAL", mk(c[1], c[2], c[3], i == 1 and a or 0), mk(c[1], c[2], c[3], i == 1 and 0 or a))
        end
        if not okG and t.SetGradientAlpha then
            okG = pcall(t.SetGradientAlpha, t, "VERTICAL", c[1], c[2], c[3], i == 1 and a or 0, c[1], c[2], c[3], i == 1 and 0 or a)
        end
        if not okG then t:SetColorTexture(c0[1], c0[2], c0[3], a * 0.6) end
        -- (pas tant que les choix attendent la fin de la replique : colonnes encore vides)
        t:SetShown(not choiceBox.dweSpeakHidden)
    end
end
function DWE.CineSepHide(k)
    for j, pair in ipairs(cineBars.seps) do
        if not k or k == j then pair[1]:Hide(); pair[2]:Hide() end
    end
end
-- Ecrans de quete (Accepter / Refuser, Continuer, Terminer) : boutons centres sous la replique ;
-- objectifs et recompenses caches, une fleche a droite de la replique les deroule au-dessus du
-- bandeau ; elle brille quand il faut choisir une recompense (disposition validee le 02/12).
-- Police de la replique sur les objectifs / recompenses en Cinematique ; la leur ailleurs.
function DWE.CinePreviewFont(on)
    local face = on and THEME_STYLES.cinema and THEME_STYLES.cinema.font
    local left
    for _, r in ipairs({ DWE.objLine, DWE.rewLine, DWE.reqHeader, DWE.chooseHeader }) do
        if r and r.SetFont and r.GetFont then
            if face then
                if not r.dweCineFont then
                    local _, size = r:GetFont()
                    SafeSetFont(r, FontPath(face), math.max(12, (size or 13) + 1))
                    r.dweCineFont = true
                    r.dweFontKey = nil
                end
            elseif r.dweCineFont then
                -- (en quittant Cinematique : la police et la taille choisies, pas la taille propre
                -- de la police du jeu ; la memoire de police est oubliee pour etre refaite, sinon
                -- les details de quete restaient trop gros, Nearyn 08/12)
                r:SetFontObject(questFontObj)
                r.dweCineFont = nil
                r.dweFontKey = nil
                left = true
            end
        end
    end
    if left and DWE.QuestLineFonts then DWE.QuestLineFonts() end
end
function DWE.CineQuestScreen()
    return DWE.wheelBottom ~= nil and DWE.wheelBottom ~= choiceBox
end
function DWE.CinePreviewShown(on)
    local a = on and 1 or 0
    for _, r in ipairs({ DWE.objLine, DWE.rewLine, DWE.reqHeader, DWE.chooseHeader, DWE.questHost, DWE.previewPanel }) do
        if r and r.SetAlpha then r:SetAlpha(a) end
    end
    for _, btn in ipairs(DWE.rewardButtonsList or {}) do
        btn:SetAlpha(a)
        if btn.EnableMouse then btn:EnableMouse(on and true or false) end
    end
end
-- Lien discret « Masquer » / « Details » (pas de fleche : Nearyn 06/12) : details de quete
-- affiches par defaut, le choix est retenu (DialogueWheelE_CineDetailsOff).
cineBars.rew = CreateFrame("Button", "DWE_CineRewards", UIParent)
cineBars.rew:SetSize(16, 16)
-- (au-dessus de la replique : sinon le clic allait a la replique et affichait le texte entier, 06/12)
cineBars.rew:SetFrameStrata("FULLSCREEN_DIALOG")
cineBars.rew:SetFrameLevel(50)
cineBars.rew:Hide()
-- (une petite icone "i" grisee, doree au survol ; les mots "Masquer / Details" faisaient
-- lourd, Nearyn 06/12)
cineBars.rew.label = cineBars.rew:CreateTexture(nil, "ARTWORK")
cineBars.rew.label:SetAllPoints()
cineBars.rew.label:SetTexture("Interface\\FriendsFrame\\InformationIcon")
cineBars.rew.label:SetDesaturated(true)
function DWE.CineLinkColor(hover)
    local st = THEME_STYLES.cinema or {}
    local c = hover and (st.hdr or { 0.85, 0.66, 0.32 }) or { 0.55, 0.52, 0.46 }
    cineBars.rew.label:SetVertexColor(c[1], c[2], c[3])
end
cineBars.rew:SetScript("OnShow", function() DWE.CineLinkColor(false) end)
cineBars.rew:SetScript("OnClick", function()
    DialogueWheelE_CineDetailsOff = (DialogueWheelE_CineDetailsOff ~= true) and true or nil
    pcall(DWE.CineLayout)
end)
cineBars.rew:SetScript("OnEnter", function(self)
    DWE.CineLinkColor(true)
    if GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(DialogueWheelE_CineDetailsOff == true and (L.CINE_DETAILS or "Details") or (L.CINE_HIDE or "Hide"), 1, 1, 1)
        GameTooltip:Show()
    end
end)
cineBars.rew:SetScript("OnLeave", function() DWE.CineLinkColor(false); if GameTooltip then GameTooltip:Hide() end end)
cineBars.rew:SetScript("OnUpdate", function(self, el)
    -- (detail masques et recompense a choisir : le mot pulse doucement)
    if not self.glowOn then return end
    self.t = (self.t or 0) + el
    self.label:SetAlpha(0.55 + 0.45 * math.sin(self.t * 4))
end)
function DWE.CineRewardsNeedPick()
    if DWE.lastQuestEvent ~= "QUEST_COMPLETE" then return false end
    local ok, n = pcall(GetNumQuestChoices)
    return ok and type(n) == "number" and n > 1
end
-- Colonne des details qui defile : on ne peut pas couper un texte en deux, alors chaque ligne
-- (objectifs, titres, objets) n'est montree que si elle tient entiere dans la fenetre ; une
-- barre fine a droite dit ou l'on est (Nearyn 06/12).
DWE.CINE_DET_CAP = 0.28 -- (part de la hauteur de l'ecran)
local detWheel = CreateFrame("Frame", "DWE_CineDetWheel", UIParent)
detWheel:Hide()
if detWheel.EnableMouseWheel then detWheel:EnableMouseWheel(true) end
detWheel:SetScript("OnMouseWheel", function(_, delta) DWE.CineDetScrollBy(-(delta or 0) * 28) end)
local detTrack = cineBars:CreateTexture(nil, "ARTWORK")
detTrack:SetWidth(2); detTrack:Hide()
local detThumb = cineBars:CreateTexture(nil, "OVERLAY")
detThumb:SetWidth(2); detThumb:Hide()
function DWE.CineDetScrollBy(d)
    local m = DWE.cineDetMax or 0
    if m <= 0 then return end
    DWE.cineDetScroll = math.max(0, math.min(m, (DWE.cineDetScroll or 0) + d))
    if DWE.CineLayout then pcall(DWE.CineLayout) end
end
local function DetItems()
    local list = { DWE.objLine, DWE.reqHeader, DWE.rewLine, DWE.chooseHeader }
    for _, b in ipairs(DWE.rewardButtonsList or {}) do list[#list + 1] = b end
    return list
end
local function SetItemVis(it, on)
    it:SetAlpha(on and 1 or 0)
    if it.dweIsRewardBtn ~= false and it.EnableMouse and it.IsObjectType and it:IsObjectType("Button") then
        it:EnableMouse(on)
    end
end
-- (restore : rendre les lignes coupees ; pas quand les details sont masques, elles le restent)
function DWE.CineDetClip(on, restore)
    local box = DWE.cineDetBox
    if not on or (DWE.cineDetMax or 0) <= 0 or not box then
        if DWE.cineDetClipped and (on or restore) then
            for _, it in ipairs(DetItems()) do if it then SetItemVis(it, true) end end
            DWE.cineDetClipped = nil
        end
        detWheel:Hide(); detTrack:Hide(); detThumb:Hide()
        if not on then DWE.cineDetScroll = 0 end
        return
    end
    DWE.cineDetClipped = true
    local view, scroll, m = DWE.cineDetView or 0, DWE.cineDetScroll or 0, DWE.cineDetMax
    -- (fenetre lue dans les coordonnees des lignes elles-memes : sans souci d'echelle)
    local okT, ot = pcall(DWE.objLine.GetTop, DWE.objLine)
    if okT and type(ot) == "number" then
        local winTop, winBot = ot - scroll, ot - scroll - view
        for _, it in ipairs(DetItems()) do
            if it and it:IsShown() then
                local okA, t = pcall(it.GetTop, it)
                local okB, b = pcall(it.GetBottom, it)
                local vis = not (okA and okB and type(t) == "number" and type(b) == "number")
                    or (t <= winTop + 2 and b >= winBot - 2)
                SetItemVis(it, vis)
            end
        end
    end
    detWheel:SetFrameStrata(choiceBox:GetFrameStrata())
    detWheel:SetFrameLevel(math.max(0, choiceBox:GetFrameLevel() - 1))
    detWheel:ClearAllPoints()
    detWheel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", box.x, box.top)
    detWheel:SetSize(math.max(1, box.w), math.max(1, view))
    detWheel:Show()
    local pal = DWE.WheelPalette()
    local c, n = pal.selected or { 1, 0.82, 0 }, pal.normal or { 1, 1, 1 }
    detTrack:SetColorTexture(n[1], n[2], n[3], 0.08)
    detThumb:SetColorTexture(c[1], c[2], c[3], 0.6)
    detTrack:ClearAllPoints()
    -- (miroir : l'icone est a droite des details, la barre passe a gauche)
    local tx = box.mirror and (box.x - 10) or (box.x + box.w + 8)
    detTrack:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", tx, box.top)
    detTrack:SetHeight(math.max(1, view))
    local th = math.max(16, view * view / (view + m))
    detThumb:ClearAllPoints()
    detThumb:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", tx, box.top - (view - th) * (scroll / m))
    detThumb:SetHeight(th)
    detTrack:Show(); detThumb:Show()
end
-- Manette : la recompense visee reste dans la fenetre.
function DWE.CineDetReveal(btn)
    if not (btn and (DWE.cineDetMax or 0) > 0 and DWE.CineWheelOn and DWE.CineWheelOn()) then return end
    local okO, ot = pcall(DWE.objLine.GetTop, DWE.objLine)
    local okT, t = pcall(btn.GetTop, btn)
    local okB, b = pcall(btn.GetBottom, btn)
    if not (okO and okT and okB and type(ot) == "number" and type(t) == "number" and type(b) == "number") then return end
    local relTop, relBot = ot - t, ot - b
    local scroll, view = DWE.cineDetScroll or 0, DWE.cineDetView or 0
    if relTop < scroll then DWE.CineDetScrollBy(relTop - scroll - 4)
    elseif relBot > scroll + view then DWE.CineDetScrollBy(relBot - scroll - view + 4) end
end
-- (poignees de la replique et des choix : aucune en Cinematique, la disposition est automatique)
function DWE.CineGrips()
    for _, f in ipairs({ textBox, choiceBox }) do
        local g = f.dweGrip
        if g then g:SetShown(not DWE.IsLocked() and not g.dweNoGrip and not DWE.GripCineOff(f)) end
    end
end
function DWE.CineLayout()
    local rew = cineBars.rew
    DWE.CineGrips()
    DWE.CinePreviewFont(DWE.IsCinema() and true or false)
    if not DWE.CineWheelOn() then
        DWE.CineDetClip(false, true)
        DWE.CineSepHide(); rew:Hide()
        if DWE.cinePreviewHidden then DWE.cinePreviewHidden = nil; DWE.CinePreviewShown(true) end
        return
    end
    local okW, uw = pcall(UIParent.GetWidth, UIParent)
    uw = (okW and type(uw) == "number") and uw or 1600
    local textH = DWE.cineTextH or textBox:GetHeight() or 60
    local tw = textBox:GetWidth() or 400
    local cw = choiceBox:GetWidth() or 300
    local ch = choiceBox:GetHeight() or 80
    -- Ecran de quete : details | replique | choix, separes par deux filets identiques (Nearyn
    -- 06/12). Details affiches par defaut ; un mot discret les masque / les rend.
    local quest = DWE.CineQuestScreen()
    local open = quest and DialogueWheelE_CineDetailsOff ~= true
    if quest then
        DWE.cinePreviewHidden = not open
        DWE.CinePreviewShown(open)

        rew.glowOn = (not open) and DWE.CineRewardsNeedPick()
        if not rew.glowOn then rew.label:SetAlpha(1) end
        rew:Show()
    else
        rew:Hide()
        if DWE.cinePreviewHidden then DWE.cinePreviewHidden = nil; DWE.CinePreviewShown(true) end
    end
    -- Hauteur des details : mesuree une fois affiches, d'ou un second passage une image apres.
    local dw, H = 0, 0
    if open and DWE.objLine then
        dw = DWE.AutoQuestWidth and DWE.AutoQuestWidth() or 320
        H = DWE.cineExtra or 160
        local okT, ot = pcall(DWE.objLine.GetTop, DWE.objLine)
        local okW2, wb = pcall(DWE.wheelBottom.GetBottom, DWE.wheelBottom)
        if okT and okW2 and type(ot) == "number" and type(wb) == "number" and ot - wb > 0 then H = ot - wb end
        if H ~= DWE.cineExtra then
            DWE.cineExtra = H
            if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(DWE.CineLayout) end) end
        end
    end
    -- Trop de details (beaucoup de recompenses) : hauteur bornee, la colonne defile (molette,
    -- et a la manette elle suit la recompense visee). Le bandeau ne grandit plus sans fin.
    local fullH = H
    if open then
        local capH = math.floor(ScreenHeight() * DWE.CINE_DET_CAP)
        if H > capH then H = capH end
    end
    DWE.cineDetMax = math.max(0, fullH - H)
    DWE.cineDetView = H
    DWE.cineDetScroll = math.max(0, math.min(DWE.cineDetMax, DWE.cineDetScroll or 0))
    local gap = DWE.CINE_GAP
    local linkW = (quest and not open) and (rew:GetWidth() + gap) or 0 -- (icone + son ecart)
    -- Ecran etroit (16:9) : si les trois colonnes ne tiennent pas, les details se resserrent,
    -- puis les ecarts ; la replique garde sa largeur.
    local margin = 40
    -- Details ouverts : l'icone se met en haut a gauche, dans la marge, sur la ligne du premier
    -- titre (Nearyn 06/12 ; en bas, elle faisait bizarre). Roue a gauche : details a droite,
    -- l'icone tient dans l'ecart avec la replique.
    local mirror = DWE.WheelMirrorNow and DWE.WheelMirrorNow()
    -- (roue a gauche : details a droite, l'icone en haut a droite de leur colonne, Nearyn 07/12)
    local iconPad = (dw > 0) and (rew:GetWidth() + 8) or 0
    local function Total() return iconPad + (dw > 0 and (dw + gap) or 0) + linkW + tw + gap + cw end
    if Total() > uw - margin and dw > 0 then dw = math.max(220, dw - (Total() - (uw - margin))) end
    if Total() > uw - margin then gap = math.max(24, gap - (Total() - (uw - margin)) / 2) end
    if dw > 0 then DWE.objLine:SetWidth(dw) end
    local barH = math.max(ScreenHeight() * 0.12, textH + 36, ch + 36, H + 36)
    cineBot:SetHeight(barH)
    local left = math.floor((uw - Total()) / 2)
    local mid = math.floor(barH / 2)
    -- Option "cote de la roue" : roue a gauche -> choix | replique | details (miroir, 06/12).
    local cols = {}
    if dw > 0 then cols[#cols + 1] = { kind = "details", w = dw }
    elseif linkW > 0 then cols[#cols + 1] = { kind = "link", w = rew:GetWidth() } end
    cols[#cols + 1] = { kind = "text", w = tw }
    cols[#cols + 1] = { kind = "choices", w = cw }
    if mirror then
        local r = {}
        for i = #cols, 1, -1 do r[#r + 1] = cols[i] end
        cols = r
    end
    local x = left + (mirror and 0 or iconPad)
    local seps = 0
    local linkSide
    DWE.CineSepHide(2)
    for i, c in ipairs(cols) do
        if c.kind == "details" then
            DWE.objLine:ClearAllPoints()
            DWE.objLine:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, mid + H / 2 + DWE.cineDetScroll)
            DWE.cineDetBox = { x = x, top = mid + H / 2, w = c.w, mirror = mirror }
            rew:ClearAllPoints()
            if mirror then rew:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x + c.w + 8, mid + H / 2 - 2)
            else rew:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x - 8, mid + H / 2 - 2) end
        elseif c.kind == "link" then
            -- (details caches : l'icone en haut, contre le texte, comme quand ils sont ouverts
            -- elle est en haut de leur colonne ; Nearyn 06/12. Posee apres le texte, plus bas.)
            linkSide = i == 1 and "left" or "right"
        elseif c.kind == "text" then
            textBox:ClearAllPoints()
            textBox:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x, mid)
        else
            choiceBox:ClearAllPoints()
            choiceBox:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x, mid)
        end
        x = x + c.w
        local nxt = cols[i + 1]
        if nxt then
            -- (filet entre deux colonnes, sauf a cote de la seule icone)
            if c.kind ~= "link" and nxt.kind ~= "link" then
                seps = seps + 1
                local hh = (c.kind == "details" or nxt.kind == "details") and math.max(textH, H) or math.max(textH, ch)
                DWE.CineSepPaint(x + gap / 2, mid, hh - 6, seps)
            end
            x = x + gap
        end
    end
    if linkSide then
        rew:ClearAllPoints()
        if linkSide == "left" then rew:SetPoint("TOPRIGHT", textBox, "TOPLEFT", -8, -2)
        else rew:SetPoint("TOPLEFT", textBox, "TOPRIGHT", 8, -2) end
    end
    DWE.CineDetClip(open and dw > 0, open)
end


-- Option "Cacher l'interface" : le meme fondu que le theme Cinematique (sans ses bandes noires),
-- avec n'importe quel theme, pendant une conversation ou un livre. Jamais en combat.
-- (reglage de la camera de conversation : tout s'efface aussi, comme en dialogue)
function DWE.HideUIOn() return DialogueWheelE_HideUI == true or DWE.camSetupActive == true end
function DWE.ConvTalking()
    return textBox:IsShown() or choiceBox:IsShown() or (DWE.bubble and DWE.bubble:IsShown() and not DWE.catSaying) or false
end
function DWE.ConvOpenForNames()
    return (textBox:IsShown() or choiceBox:IsShown() or (DWE.bubble and DWE.bubble:IsShown())) and true or false
end
function DWE.UpdateCinemaBars()
    local talking = textBox:IsShown() or choiceBox:IsShown() or (DWE.bubble and DWE.bubble:IsShown()) or DWE.camSetupActive == true
    if DWE.ConvCamUpdate then DWE.ConvCamUpdate(DWE.ConvTalking() and true or false) end
    local cinema = DWE.IsCinema() and textBox:IsShown()
    local hideUI = DWE.HideUIOn() and talking and not (InCombatLockdown and InCombatLockdown())
    local want = (cinema or hideUI) and true or false
    cineBars.want = want
    -- Option "Cacher les noms pendant les conversations" (Nearyn 07/12) : seule, le reste de
    -- l'interface reste visible ; noms rendus tels quels a la fin (et apres un plantage).
    if not (InCombatLockdown and InCombatLockdown()) then
        if talking and DialogueWheelE_HideNames == true then
            HideNames(true)
            DWE.convNames = true
        elseif DWE.convNames and not want then
            DWE.convNames = nil
            RestoreNames()
        end
    end
    -- Bandes noires : seulement avec le theme Cinematique (gardees pendant leur fondu de sortie).
    if want then
        cineTop:SetShown(cinema and true or false)
        cineBot:SetShown(cinema and true or false)
    end
    -- Le debut d'une conversation appelle ceci plusieurs fois d'affilee (texte, roue, bulle...) :
    -- l'interface n'est reparcourue qu'une fois par seconde (6 fois d'un coup faisait ramer).
    local now = GetTime and GetTime()
    if want and now and cineBars.collectedAt and now - cineBars.collectedAt < 1 then
        -- (les noms, eux, toujours : rendus en combat, ils sont recaches ensuite)
        if not (InCombatLockdown and InCombatLockdown()) then HideNames() end
    elseif want then
        local t0 = DWE.PerfNow()
        CollectUI()
        cineBars.collectedAt = now
        DWE.PerfAdd("total", t0)
    end
    DWE.DaylightHush(want)
    if want and not cineBars:IsShown() then
        cineTop:SetHeight(ScreenHeight() * 0.09)
        if (cineBot:GetHeight() or 0) <= 0 then cineBot:SetHeight(ScreenHeight() * 0.12) end
        cineBars.alpha, cineBars.barA = 0, 0
        cineBars:SetAlpha(0)
        cineBars:Show()
    end
end
textBox:HookScript("OnHide", function() DWE.UpdateCinemaBars() end)
choiceBox:HookScript("OnShow", function() DWE.UpdateCinemaBars() end)
choiceBox:HookScript("OnHide", function() if C_Timer then C_Timer.After(0, DWE.UpdateCinemaBars) else DWE.UpdateCinemaBars() end end)
do
    local combat = CreateFrame("Frame")
    combat:RegisterEvent("PLAYER_REGEN_DISABLED")
    combat:RegisterEvent("PLAYER_REGEN_ENABLED")
    combat:RegisterEvent("PLAYER_LOGIN")
    combat:RegisterEvent("PLAYER_LOGOUT")
    combat:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    combat:SetScript("OnEvent", function(_, event, unit)
        if event == "NAME_PLATE_UNIT_ADDED" then
            -- Plaque apparue pendant la conversation : effacee elle aussi. Seulement elle : au
            -- debut d'une conversation le jeu en ajoute des dizaines d'un coup (plaques amicales),
            -- et tout reparcourir pour chacune faisait ramer (vu a Hurlevent le 30/11).
            if cineBars.want and cineBars:IsShown() and not (InCombatLockdown and InCombatLockdown()) then
                local keep = (not DWE.camSetupActive) and DialogueWheelE_HideKeep or nil
                if type(keep) == "table" and keep.names then return end
                local t0 = DWE.PerfNow()
                local okP, plate = pcall(function() return C_NamePlate.GetNamePlateForUnit(unit) end)
                if okP and plate then
                    local okC, added = pcall(CollectPlate, plate)
                    if okC and added then FadeOne(plate, hiddenUI[plate] * (1 - (cineBars.alpha or 0))) end
                end
                DWE.PerfAdd("plate+", t0)
            end
        elseif event == "PLAYER_LOGIN" or event == "PLAYER_LOGOUT" then
            -- Noms caches lors d'un plantage ou d'une deconnexion en pleine conversation : rendus.
            pcall(RestoreNames)
        elseif event == "PLAYER_REGEN_DISABLED" then
            -- Entree en combat : l'interface revient tout de suite.
            if DWE.HideUIOn() and not DWE.IsCinema() then cineBars.want = false end
            -- (les noms reviennent tout de suite : on peut en avoir besoin pour se battre)
            if DWE.RestoreNames then pcall(DWE.RestoreNames) end
            pcall(RestoreProtectedUI)
            pcall(ShowBack)
        else
            DWE.UpdateCinemaBars()
        end
    end)
end
end

--------------------------------------------------------------------------------
-- Livres et lettres (option "Cet addon") : "Note" = le cadre du theme ; "Livre" = un livre
-- ouvert, le texte de la page reparti sur deux pages. Place a gauche de l'ecran, avec les
-- boutons (page precedente / suivante...) en ligne dessous, sans cadre.
--------------------------------------------------------------------------------
-- Livre peint (BookSpread.png : 1024x576 utiles dans une image 1024x1024), taille fixe.
-- Zone de texte : deux colonnes posees sur les pages de l'image.
local noteScroll -- zone defilante de la note (creee plus bas)
local BOOK_W, BOOK_H = 820, 461
local BOOK_COL, BOOK_GUTTER = 245, 88
local BOOK_LEFT, BOOK_TOP, BOOK_TEXT_H = 122, 72, 268
local bookL = textBox:CreateTexture(nil, "BACKGROUND", nil, -7)
bookL:SetTexture(ADDON_PATH .. "BookSpread.png")
bookL:SetTexCoord(0, 1, 0, 576 / 1024)
bookL:SetSize(BOOK_W, BOOK_H)
bookL:Hide()
DWE.bookSpreadTex = bookL
-- Reliure de la couleur du vrai livre du jeu : une image du livre par couleur, faite d'avance a
-- partir de BookSpread.png par un filtre de teinte (seuls les rouge-brun du cuir changent ; pages
-- et metal intacts). Brun ou modele inconnu : BookSpread.png tel quel.
DWE.BOOK_SPREADS = {
    [200901] = "BookSpread_Black.png", -- g_book01_black
    [200902] = "BookSpread_Blue.png",  -- g_book01_blue
    [200904] = "BookSpread_Green.png", -- g_book01_green
    [200905] = "BookSpread_Red.png",   -- g_book01_red
}
-- Modele du livre ouvert : celui choisi par la bibliotheque, sinon celui de l'objet du monde.
function DWE.OpenBookModel()
    local lb = DWE.libraryBook
    if lb then return lb.model end
    local Lib = DWE.Library
    if not (Lib and Lib.Get and Lib.OBJ_MODEL) then return nil end
    local title = ItemTextGetItem and ItemTextGetItem()
    if type(title) ~= "string" or title == "" then return nil end
    local e = Lib.Get(title, false) or Lib.Get(title, true)
    local obj = (e and e.o) or (Lib.TITLE_OBJ and Lib.TITLE_OBJ[title])
    return obj and Lib.OBJ_MODEL[obj] or nil
end
function DWE.RefreshBookLeather()
    if bookL:IsShown() then DWE.TintBookLeather(bookL, DWE.OpenBookModel()) end
end
function DWE.TintBookLeather(tex, model)
    if not tex then return end
    local f = (DialogueWheelE_BookColours ~= false and model and DWE.BOOK_SPREADS[model]) or "BookSpread.png"
    if tex.dweSpread ~= f then tex.dweSpread = f; tex:SetTexture(ADDON_PATH .. f) end
end
local bookR = { Hide = function() end, Show = function() end, ClearAllPoints = function() end, SetPoint = function() end }
local noteBg = textBox:CreateTexture(nil, "BACKGROUND", nil, -7)
noteBg:SetTexture(ADDON_PATH .. "BookPaper.png")
if noteBg.SetTextureSliceMargins then pcall(noteBg.SetTextureSliceMargins, noteBg, 90, 90, 90, 90) end
noteBg:Hide()

-- Tablettes trolles : les cotes de la frise (lignes 216 a 424 de la texture) se repetent tous les
-- 104 pixels (la bande 216-320 boucle sans raccord : ses dernieres lignes rejoignent la 216). Une tablette haute (beaucoup de texte) etirait ces glyphes ; on dessine donc le cadre
-- en morceaux, la bande des cotes repetee autant de fois qu'il faut au lieu d'etiree.
do
local REP = { a = 216, b = 320, c = 424, m = 124, tw = 1024, th = 640 }
local repPieces = {}
local function RepHide()
    for _, t in ipairs(repPieces) do t:Hide() end
    noteBg:SetAlpha(1)
end
hooksecurefunc(noteBg, "Hide", RepHide)
function DWE.NoteRepFrame(plate, W, H)
    if not (plate and plate.rep and W and H and W > 0 and H > 0) then RepHide(); return false end
    local s = W / REP.tw
    local per = (REP.b - REP.a) * s
    local avail = H - (REP.a + REP.th - REP.c) * s
    if avail < per * 0.5 then RepHide(); return false end
    local n = math.max(1, math.floor(avail / per + 0.5))
    local ph = avail / n
    local file = ADDON_PATH .. plate.tex .. ".png"
    local i = 0
    local function Piece(x, y, w, h, u0, u1, v0, v1, last)
        i = i + 1
        local t = repPieces[i]
        if not t then
            t = textBox:CreateTexture(nil, "BACKGROUND", nil, -7)
            if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
            repPieces[i] = t
        end
        t:SetTexture(file)
        t:SetTexCoord(u0 / REP.tw, u1 / REP.tw, v0 / REP.th, v1 / REP.th)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", noteBg, "TOPLEFT", x, -y)
        -- Un demi-point de recouvrement : pas de fil clair entre deux morceaux.
        t:SetSize(w, last and h or h + 0.5)
        t:Show()
    end
    local m, cw = REP.m, REP.m * s
    for _, col in ipairs({ { 0, 0, m }, { W - cw, REP.tw - m, REP.tw } }) do
        local x, u0, u1 = col[1], col[2], col[3]
        Piece(x, 0, cw, REP.a * s, u0, u1, 0, REP.a)
        -- (La derniere bande est la copie d'origine : elle rejoint le bas sans raccord.)
        for k = 0, n - 1 do
            local v0, v1 = REP.a, REP.b
            if k == n - 1 then v0, v1 = REP.b, REP.c end
            Piece(x, REP.a * s + k * ph, cw, ph, u0, u1, v0, v1)
        end
        Piece(x, REP.a * s + avail, cw, (REP.th - REP.c) * s, u0, u1, REP.c, REP.th, true)
    end
    local mw = W - 2 * cw
    -- Milieu : memes coupes que les cotes (bords du creux alignes), seul le fond s'etire.
    Piece(cw, 0, mw, REP.a * s, m, REP.tw - m, 0, REP.a)
    Piece(cw, REP.a * s, mw, avail, m, REP.tw - m, REP.a, REP.c)
    Piece(cw, REP.a * s + avail, mw, (REP.th - REP.c) * s, m, REP.tw - m, REP.c, REP.th, true)
    for k = i + 1, #repPieces do repPieces[k]:Hide() end
    noteBg:SetAlpha(0)
    return true, n
end
end
-- Petales de rose sur le rebord d'une tombe en hommage a une personne disparue.
DWE.memorialPetals = textBox:CreateTexture(nil, "ARTWORK", nil, 2)
DWE.memorialPetals:SetTexture(ADDON_PATH .. "MemorialPetals.png")
DWE.memorialPetals:Hide()
local noteRule = textBox:CreateTexture(nil, "ARTWORK")
noteRule:SetColorTexture(0.42, 0.26, 0.10, 0.55)
noteRule:Hide()
local notePage = textBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
notePage:SetTextColor(0.42, 0.26, 0.10)
notePage:SetShadowOffset(0, 0)
notePage:Hide()
-- Numero de page du livre ouvert, en bas de la page de droite (comme un vrai livre).
local bookPageNum = textBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
bookPageNum:SetTextColor(0.40, 0.22, 0.08)
bookPageNum:SetShadowOffset(0, 0)
bookPageNum:Hide()
function DWE.bookPageNumText() return bookPageNum:IsShown() and bookPageNum:GetText() or "" end
DWE.bookPageNum = bookPageNum
local textBody2 = textBox:CreateFontString(nil, "OVERLAY")
textBody2:SetFontObject(questFontObj)
textBody2:SetSpacing(5)
StyleText(textBody2, 0.17, 0.10, 0.04)
textBody2:Hide()
DWE.textBody2 = textBody2

-- Plaques (textes graves) : le jeu donne la matiere du texte. Pierre, marbre, bronze et argent
-- s'affichent sur une plaque de cette matiere, toujours en page seule.
DWE.PLATES = {
    Stone = { tex = "PlateStone", slice = { 59, 61, 61, 61 }, body = { 0.16, 0.16, 0.16 }, hdr = { 0.10, 0.10, 0.10 }, rule = { 0.20, 0.20, 0.20, 0.45 }, engrave = { 1, 1, 1, 0.55 } },
    Marble = { tex = "PlateMarble", slice = { 62, 66, 62, 67 }, body = { 0.22, 0.22, 0.25 }, hdr = { 0.14, 0.14, 0.17 }, rule = { 0.35, 0.35, 0.40, 0.45 }, engrave = { 1, 1, 1, 0.6 } },
    Bronze = { tex = "PlateBronze", slice = { 68, 68, 68, 66 }, body = { 0.20, 0.13, 0.03 }, hdr = { 0.14, 0.09, 0.02 }, rule = { 0.30, 0.20, 0.05, 0.45 }, engrave = { 1, 0.94, 0.75, 0.55 } },
    Silver = { tex = "PlateSilver", slice = { 48, 48, 48, 55 }, body = { 0.16, 0.17, 0.19 }, hdr = { 0.10, 0.11, 0.13 }, rule = { 0.25, 0.26, 0.30, 0.45 }, engrave = { 1, 1, 1, 0.6 } },
    -- Disque grave de Dalaran (plaques des statues des heros) : rond, il ne s'etire pas, il grandit.
    -- Ses glyphes bleus d'abord (nom en grand, inscription dessous) ; "Traduire" les allume en
    -- violet, la couleur du Kirin Tor, et ils deviennent le texte (comme la stele elfique, 01/12).
    -- (sans les runes du bas, le texte prend plus de place sur le disque, et plus gros)
    Dalaran = { tex = "PlateDalaranText", miniTex = "PlateDalaranS", runes = "PlateDalaranRunes", glow = "PlateDalaranRuneGlow", glowColor = { 0.74, 0.5, 1 }, sound = 254764, round = true, fontAdd = 7, textArea = { w = 0.6, h = 0.55 }, slice = { 0, 0, 0, 0 }, body = { 0.62, 0.71, 0.81 }, hdr = { 0.67, 0.76, 0.86 }, rule = { 0.02, 0.04, 0.09, 0.35 }, engrave = { 0.01, 0.02, 0.05, 0.9 }, engraveOffset = { -1, 1 },
        mini = { slice = { 124, 124, 124, 124 }, inner = { 136, 96, 136, 96 } } },
    -- Tablette elfique carree, un cercle grave au centre : le texte s'ecrit dans le cercle
    -- (cadre carre qui grandit avec le texte, comme le disque de Dalaran).
    -- `runes` : la meme stele avec ses runes, montree d'abord ("Traduire" passe au texte).
    Elven = { tex = "PlateElven", runes = "PlateElvenRunes", glow = "PlateElvenGlow", glowColor = { 0.43, 0.69, 1 }, sound = 254764, ringTitle = true, bare = "PlateElvenBare", center = "PlateElvenCenter", ringGlow = "PlateElvenRingGlow", ring = { cx = 0.515, cy = 0.51, a = 0.322, b = 0.279 }, noTitle = true, round = true, disc = { w = 0.36, h = 0.32, cx = 0.525, cy = 0.52 }, plainFont = true, fontAdd = 9, slice = { 0, 0, 0, 0 },
        body = { 0.13, 0.16, 0.21 }, hdr = { 0.08, 0.10, 0.15 }, rule = { 0.20, 0.24, 0.30, 0.45 }, engrave = { 1, 1, 1, 0.45 } },
    -- Steles trolles (pas une matiere du jeu : reconnues par les donnees de Spoken Readables).
    Troll = { tex = "PlateTroll", rep = true, slice = { 124, 124, 124, 124 }, inner = { 92, 96, 92, 96 }, body = { 0.20, 0.11, 0.03 }, hdr = { 0.13, 0.07, 0.02 }, rule = { 0.36, 0.20, 0.06, 0.45 }, engrave = { 1, 0.92, 0.72, 0.5 } },
    Tablet = { tex = "PlateTablet", rep = true, slice = { 124, 124, 124, 124 }, inner = { 92, 96, 92, 96 }, body = { 0.20, 0.11, 0.03 }, hdr = { 0.13, 0.07, 0.02 }, rule = { 0.36, 0.20, 0.06, 0.45 }, engrave = { 1, 0.92, 0.72, 0.5 } },
}
-- Texte d'une plaque mis en forme comme un monument : ses paragraphes, et la signature
-- ("- Thoras Trollbane, Lord of Stromgarde") a part, gravee seule en bas.
-- Le jeu (ou Spoken Readables) donne souvent le texte sans ses retours a la ligne : on reprend
-- alors la version de la base de Storytale, qui les a, quand c'est le meme texte.
function DWE.PlateKey(s)
    return (s:lower():gsub("[^%w]", ""))
end
DWE.PLATE_DASH = "[%-\226\128\147\226\128\148]"
-- Signature d'un texte d'un seul bloc : (texte, nom, suite) pour "... heroes. - Nom - Suite"
-- ou "... heroes. - Nom".
function DWE.PlateFlatSig(t)
    local DASH = DWE.PLATE_DASH
    local b, n, after = t:match("^(.-[%.!%?\"])%s+" .. DASH .. "+%s+([^%.!%?]-)%s+" .. DASH .. "+%s*([^%.!%?]*)$")
    if b and n ~= "" and #n <= 60 then return b, n, (after ~= "" and after or nil) end
    b, n = t:match("^(.-[%.!%?\"])%s+" .. DASH .. "+%s+([^%.!%?]+)$")
    if b and #n <= 80 then return b, (n:gsub("%s+$", "")), nil end
    return t, nil, nil
end
function DWE.PlateParagraphs(text)
    local DASH = DWE.PLATE_DASH
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) or text:find("\n") then return text end
    local Key = DWE.PlateKey
    local idx = DWE.plateParaIndex
    if not idx then
        idx = { whole = {}, body = {} }
        DWE.plateParaIndex = idx
        local R = rawget(_G, "StorytaleReadables")
        local pages = type(R) == "table" and R.pages
        if type(pages) == "table" then
            for _, t in pairs(pages) do
                if type(t) == "string" and #t < 4000 and t:find("\n") then
                    local k = Key(t)
                    if k ~= "" and not idx.whole[k] then idx.whole[k] = t end
                    -- (sans sa signature : le jeu ne signe pas toujours pareil que la base)
                    local body, last = t:match("^(.-)\n%s*\n%s*([^\n]+)%s*$")
                    if body and last:find("^" .. DASH) then
                        local kb = Key(body)
                        if kb ~= "" and not idx.body[kb] then idx.body[kb] = body end
                    end
                end
            end
        end
    end
    local found = idx.whole[Key(text)]
    if found then return found end
    -- Meme texte, autre signature : les paragraphes de la base, la signature du jeu.
    local b, name, after = DWE.PlateFlatSig(text)
    if name then
        local body = idx.body[Key(b)]
        if body then return body .. "\n\n- " .. name .. (after and ("\n" .. after) or "") end
    end
    return text
end
-- Separe le texte d'une plaque : (corps, signature ou nil). Le premier paragraphe est retire
-- s'il ne fait que repeter le titre (deja grave en haut). La signature : le dernier paragraphe
-- s'il commence par un tiret ("- Thoras Trollbane", "- Falstad Wildhammer -" puis son titre
-- sur la ligne suivante).
function DWE.PlateLongTitle(title, text)
    if type(title) ~= "string" or type(text) ~= "string" or title == "" then return nil end
    if issecretvalue and (issecretvalue(title) or issecretvalue(text)) then return nil end
    local first = text:gsub("\r", ""):gsub("^%s+", ""):match("^([^\n]+)\n%s*\n")
    first = first and first:gsub("%s+$", "")
    if not first or #first > 60 or first:find("[%.!%?]$") then return nil end
    local t = title:gsub("^%s+", ""):gsub("%s+$", "")
    if #first > #t and first:sub(1, #t):lower() == t:lower() and first:sub(#t + 1, #t + 1):find("%s") then return first end
    return nil
end
function DWE.PlateSplit(title, text)
    local DASH = DWE.PLATE_DASH
    local Key = DWE.PlateKey
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return text, nil end
    local t = DWE.PlateParagraphs(text):gsub("\r", ""):gsub("^%s+", ""):gsub("%s+$", "")
    -- (espace oublie apres un point dans le texte du jeu : "Stromgarde.Tactical")
    t = t:gsub("(%l%l)%.(%u%l)", "%1. %2")
    if type(title) == "string" and title ~= "" and not (issecretvalue and issecretvalue(title)) then
        local first, rest = t:match("^([^\n]+)\n%s*\n(.+)$")
        if first and Key(first) == Key(title) then
            t = rest
        elseif not t:find("\n") and #t > #title + 1 and t:sub(1, #title):lower() == title:lower() and t:sub(#title + 1, #title + 1):find("%s") then
            -- (texte d'un seul bloc qui commence par le titre)
            t = t:sub(#title + 1):gsub("^%s+", "")
        end
    end
    local function Name(s)
        local n = s and s:match("^" .. DASH .. "+%s*(.-)%s*" .. DASH .. "*$")
        if n and n ~= "" and #n <= 80 and not n:find("[%.!%?]%s") then return n end
    end
    -- Dernier paragraphe (ou derniere ligne) : 1 ou 2 lignes, la premiere avec un tiret.
    local body, para = t:match("^(.-)\n%s*\n([^\n]+\n?[^\n]*)$")
    if not body then body, para = t:match("^(.-)\n([^\n]+)$") end
    if para then
        local l1, l2 = para:match("^([^\n]+)\n?([^\n]*)$")
        local n = Name(l1)
        if n and body:find("%S") and (l2 == "" or (#l2 <= 60 and not l2:find("[%.!%?]%s"))) then
            -- "Antonidas - Archmage of Dalaran" : le nom, puis son titre sur la ligne suivante.
            local who, rank = n:match("^(.-)%s+" .. DASH .. "+%s+(.+)$")
            if who and l2 == "" then n, l2 = who, rank end
            return (body:gsub("%s+$", "")), "\226\128\148 " .. n .. (l2 ~= "" and ("\n" .. l2) or "")
        end
    end
    -- Texte d'un seul bloc : " ... heroes. - Thoras Trollbane, Lord of Stromgarde" a la fin.
    if not t:find("\n") then
        local b, n, after = DWE.PlateFlatSig(t)
        if n then return b, "\226\128\148 " .. n .. (after and ("\n" .. after) or "") end
    end
    return t, nil
end
-- Zones et donjons des tablettes trolles (Strangleronce, Zul'Farrak).
DWE.TROLL_ZONES, DWE.TROLL_DUNGEONS = { [1434] = true }, { [209] = true }
-- Carte de Strangleronce (1434) ou instance de Zul'Gurub (309, puis 859 depuis Cataclysm).
DWE.TROLL_INSTANCES = { [309] = true, [859] = true }
function DWE.InTrollLands()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if map and DWE.TROLL_ZONES[map] then return true end
    if GetInstanceInfo then
        local id = select(8, GetInstanceInfo())
        if id and DWE.TROLL_INSTANCES[id] then return true end
    end
    return false
end
-- La page `pageId` de Spoken Readables est-elle une tablette trolle ?
-- Supports d'un texte selon la carte ou on le lit : texte de Khadgar (livre 289 de Spoken),
-- stele ronde dans les montagnes d'Alterac (Dalaran), plaque de bronze a Hurlevent.
DWE.ROUND_PLAQUES = { [289] = { [1416] = "Dalaran", [1453] = "Bronze" } }
function DWE.TrollTablet(pageId)
    if not pageId then return false end
    local sr = rawget(_G, "SpokenReadables")
    local places = rawget(_G, "SpokenReadablesPlaces")
    if type(sr) ~= "table" or type(places) ~= "table" or type(places.books) ~= "table" or not sr.Data then return false end
    local ok, data = pcall(sr.Data, sr)
    local page = ok and type(data) == "table" and type(data.pages) == "table" and data.pages[pageId]
    local entry = type(page) == "table" and places.books[page.book]
    if type(entry) ~= "table" then return false end
    -- Plaque ou tombe que le jeu donne pour du parchemin : de la pierre gravee. Un meme texte
    -- peut exister sur deux supports : c'est l'endroit ou on le lit qui decide (le texte de
    -- Khadgar est une stele ronde a Dalaran, une plaque de bronze a Hurlevent).
    if entry.type == "plaque" then
        local where = DWE.ROUND_PLAQUES[page.book]
        local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        if where and map then
            if where[map] then return where[map], "plaque" end
        end
    end
    if entry.type == "plaque" or entry.type == "grave" then
        -- (une plaque d'une autre matiere, reconnue a son titre : Proudmoore en bronze)
        local t = DWE.OpenTitle and DWE.OpenTitle()
        local ov = t and DWE.STONE_TEXTS[(t:gsub("^%s+", ""):gsub("%s+$", ""))]
        if ov and ov ~= "Stone" and DWE.PLATES[ov] then return ov, entry.type end
        return "Stone", entry.type
    end
    if entry.type ~= "tablet" then return false, "book" end -- Spoken le connait : pas une tablette
    for _, z in ipairs(entry.zones or {}) do if DWE.TROLL_ZONES[z] then return "Troll" end end
    for _, d in ipairs(entry.dungeons or {}) do if DWE.TROLL_DUNGEONS[d] then return "Troll" end end
    return "Tablet" -- autre tablette (quetes de classe) : la stele sans gravures
end
-- Textes graves que le jeu donne pour du parchemin, reconnus a leur titre (toutes langues ; liste
-- faite a partir des objets "livres" de Wowhead) : tombes, monuments, plaques des heros de
-- Hurlevent, plaques du hall des Explorateurs, steles trolles. Ne joue que si le jeu ne donne
-- pas deja une vraie matiere. (Memes supports qu'avec Spoken Readables.)
DWE.STONE_TEXTS = {}
for plate, names in pairs({
    Stone = { "Archmage Khadgar of the Kirin Tor", "Erzmagier Khadgar von den Kirin Tor", "Archimago Khadgar del Kirin Tor", "Archimage Khadgar du Kirin Tor", "Arquimago Hadggar do Kirin Tor", "Верховный маг Кадгар из Кирин-Тора", "키린 토의 대마법사 카드가", "肯瑞托的大法师卡德加", "Danath Trollbane", "Danath Aterratrols", "Danath Matatroll", "Данат Троллебой", "다나스 트롤베인", "达纳斯·托尔贝恩", "General Turalyon", "Général Turalyon", "Генерал Туралион", "투랄리온 장군", "图拉扬将军", "Ranger Captain Alleria Windrunner", "Waldläufercaptain Alleria Windrunner", "Capitán guardabosques Alleria Brisaveloz", "Capitaine des forestiers Alleria Windrunner", "Capitão-patrulheira Alleria Correventos", "Капитан следопытов Аллерия Ветрокрылая", "순찰대장 알레리아 윈드러너", "游侠队长奥蕾莉亚·风行者", "Kurdran Wildhammer", "Kurdran Martillo Salvaje", "Kurdran Martelo Feroz", "Курдран Громовой Молот", "쿠르트란 와일드해머", "库德兰·蛮锤", "Archbishop Alonsus Faol", "Erzbischof Alonsus Faol", "Arzobispo Alonsus Faol", "Archevêque Alonsus Faol", "Arcebispo Alonso Faol", "Архиепископ Алонсий Фаол", "대주교 알론수스 파올", "大主教阿隆索斯·法奥", "King Llane I of the House of Wrynn", "König Llane I. aus dem Hause Wrynn", "El rey Llane I de la Casa de Wrynn", "Roi Llane Ier de la maison Wrynn", "Rei Llane I da Casa de Wrynn", "Король Ллейн I из рода Риннов", "린 가문의 국왕 레인 1세", "乌瑞恩家族的国王，莱尼一世", "Lady Mara Fordragon", "Fürstin Mara Fordragon", "Dame Mara Fordragon", "Леди Мара Фордрагон", "여군주 마라 포드래곤", "玛拉·弗塔根" , "Eliza's Tombstone", "Elizas Grabstein", "Lápida de Eliza", "Tombe d'Eliza", "Lápide de Elisa", "Надгробный камень Элизы", "엘리자의 묘비", "伊莉莎的墓碑", "Yuriv's Tombstone", "Yurivs Grabstein", "Lápida de Yuriv", "Tombe de Yuriv", "Lápide de Yuriv", "Надгробная плита Юрива", "유리브의 묘비", "尤瑞夫的墓碑", "Decorated Headstone", "Geschmückter Grabstein", "Lápida decorada", "Pierre tombale décorée", "Lápide Decorada", "Резное надгробие", "꽃이 놓여진 묘비", "华丽的墓碑", "In Loving Memory", "In liebendem Angedenken", "En amado recuerdo", "Souvenir affectueux", "In memorian", "С вечной любовью", "사랑하는 안소니 여기 잠들다", "爱情的回忆", "Here Lies King Terenas Menethil II", "Hier ruht König Terenas Menethil II.", "Aquí yace el rey Terenas Menethil II", "Ci-gît le roi Terenas Menethil II", "Aqui Jaz o Rei Terenas Menethil II", "Здесь покоится Теренас Менетил II", "국왕 테레나스 메네실 2세 여기 잠들다", "泰瑞纳斯·米奈希尔二世在此长眠", "Uther the Lightbringer", "Uther Lightbringer", "Uther el Iluminado", "Uther, le Porteur de Lumière", "Uther, o Arauto da Luz", "Утер Светоносный", "빛의 수호자 우서", "光明使者乌瑟尔", "Monument to Grom Hellscream", "Denkmal für Grom Hellscream", "Monumento a Grom Grito Infernal", "Monument à Grom Hellscream", "Monument de Grom Hurlenfer", "Monumento para Grom Grito Infernal", "Памятник Грому Адскому Крику", "그롬 헬스크림의 기념비", "格罗姆·地狱咆哮的纪念碑", "Rock of Durotan", "Fels von Durotan", "Roca de Durotan", "Rocher de Durotan", "Rocha de Durotan", "Обелиск Дуротана", "듀로탄 바위", "杜隆坦之石", "Carved Stone", "Verzierter Stein", "Piedra tallada", "Pierre sculptée", "Pedra Entalhada", "Резной камень", "조각된 돌", "Etched Carving", "Geätzte Schnitzerei", "Talla grabada", "Sculpture gravée", "Entalhe Cinzelado", "Резьба", "새겨진 조각품", "铭刻雕像", "Altar of Reverence", "Altar der Ehrerbietung", "Autel de révérence", "Altar da Reverência", "Алтарь почтения", "경배의 제단", "崇尊祭坛", "Altar of Thorns", "Altar der Dornen", "Altar de espinas", "Autel des épines", "Алтарь шипов", "가시의 제단", "荆棘祭坛", "Shrine of the Beast", "Schrein des Tieres", "Santuario de la bestia", "Sanctuaire de la Bête", "Altar da Fera", "Святилище зверя", "야수의 제단", "野兽神龛", "Shrine of the Moon", "Schrein des Mondes", "Santuario de la luna", "Sanctuaire de la Lune", "Святилище луны", "달의 제단", "月亮神龛", "Dark Keeper Nameplate", "Dunkelbewahrer-Namensschild", "Placa de Guarda oscuro", "Nom du Gardien noir", "Placa de Identificação do Guardião Sombrio", "Табличка с именем темного хранителя", "암흑의 문지기 명판", "黑暗守护者的标示牌", "Admiral Barean Westwind", "Almirante Barean Viento Oeste", "Amiral Barean Westwind", "Almirante Barean Zefirália", "Адмирал Бареан Вествинд", "제독 바렌 웨스트윈드", "海军上将巴利·韦斯温", "Arellas Fireleaf", "Arellas Hojafuego", "Arellas Firafolha", "Ареллас Огненный Лист", "아렐라스 파이어리프", "阿雷拉斯·火叶", "Dorgar Stoenbrow", "Dorgar Stonebrow", "Dorgar Petrocejas", "Dorgar Hefastão", "Доргар Камнелоб", "도르가르 스톤브로", "多加尔·石眉", "Fellari Swiftarrow", "Fellari Flechaveloz", "Fellari Velosseta", "Феллари Быстрая Стрела", "펠라리 스위프트애로우", "菲尔拉蕾·迅箭", "Ferren Marcus", "Fernando Marco", "Феррен Маркус", "페렌 마커스", "费伦·玛库斯", "Harthal Truesight", "Harthal Vistarreal", "Hereno Justo", "Хартал Проницательный", "하르탈 트루사이트", "Holia Sunshield", "Holia Escusol", "Holia Solbroquel", "Холия Солнечный Щит", "홀리아 선쉴드", "Invar One-Arm", "Invar Unibrazo", "Invar le Manchot", "Invar Sem-braço", "Инвар Однорукий", "외팔이 이바르", "Orman of Stromgarde", "Orman von Stromgarde", "Orman de Stromgarde", "Орман из Стромгарда", "스트롬가드의 오르만", "激流堡的奥玛尔", "Valea Twinblades", "Valea Filosgemelos", "Valea Bilâmina", "Валея Два Клинка", "발리아 트윈블레이즈", "Yana Bloodspear", "Yana Lanza de Sangre", "Yana Lanssang", "Яна Кровавое Копье", "야나 블러드스피어", "亚娜·血矛" },
    Tablet = { "Fossilized Egg", "Fossiles Ei", "Huevo fosilizado", "Oeuf fossilisé", "Ovo Fossilizado", "Окаменелое яйцо", "화석 알", "化石蛋", "Geru Strider", "Geruschreiter", "Zancudo Geru", "Trotteur Geru", "Pinote Geru", "Геру-Странник", "게루 타조", "格鲁陆行鸟", "Saurial Egg", "Saurier-Ei", "Huevo saurio", "Oeuf de saurien", "Ovo de Sáurio", "Яйцо завра", "사우리알의 알", "蜥蜴卵", "Pteradon Skeleton", "Pteradonskelett", "Esqueleto de pteradon", "Squelette de ptéradon", "Esqueleto de Pterodonte", "Скелет птерадона", "프테라돈 뼈", "翼手龙骨架", "Highborne Astrolabe", "Astrolabium der Hochgeborenen", "Astrolabio altonato", "Astrolabe des bien-nés", "Astrolábio do Altaneiro", "Астролябия высокорожденных", "귀족 아스트롤라베", "上层精灵星盘", "Horde Catapult", "Katapult der Horde", "Catapulta de la Horda", "Catapulte de la Horde", "Catapulta da Horda", "Катапульта Орды", "호드 투석기", "部落投石车", "Roc Talon", "Kralle eines Roc", "Garrapiedra", "Serre de Roc", "Garra de Pássaro-roca", "Коготь руха", "로크 갈퀴발톱", "大鹏爪", "Toothgnasher's Skeleton", "Knirschzahns Skelett", "Esqueleto de rechinador", "Squelette de Grincedents", "Esqueleto do Rangedente", "Скелет Щелкозуба", "이갈이산양의 골격", "The Skull of Tyrannistrasz", "Der Schädel des Tyrannistrasz", "El cráneo de Tyrannistrasz", "Le crâne de Tyrannistrasz", "O Crânio de Tyrannistrasz", "Череп Тираннистраса", "티란니스트라즈의 뼈", "塔兰尼斯塔兹的颅骨", "Uldaman Relics", "Uldamanrelikte", "Reliquias de Uldaman", "Reliques d'Uldaman", "Relíquias de Uldaman", "Ульдаманские святыни", "울다만 유적", "奥达曼遗物", "Uldaman Reliefs", "Bruchstücke aus Uldaman", "Relieves de Uldaman", "Relevés d'Uldaman", "Ульдаманские барельефы", "奥达曼浮雕" },
    -- Plaque de bronze des heros de Hurlevent (Proudmoore : la meme plaque que les autres, 01/12).
    Bronze = { "Grand Admiral Daelin Proudmoore", "Großadmiral Daelin Proudmoore", "Almirante general Daelin Valiente", "Grand-amiral Daelin Proudmoore", "Grão-almirante Daelin Proudmore", "Великий адмирал Даэлин Праудмур", "댈린 프라우드무어 제독", "海军上将戴林·普罗德摩尔" },
    -- Tablette elfique au cercle grave (sanctuaire de Mel'Thandris, Sombrivage).
    Elven = { "Ancient Inscription", "Uralte Inschrift", "Inscripción antigua", "Inscription ancienne", "Inscrição Ancestral", "Древняя надпись", "고대 비문", "古代碑铭" },
    Troll = { "Altar of Zanza", "Altar von Zanza", "Altar de Zanza", "Autel de Zanza", "Алтарь Занзы", "잔자의 제단", "赞扎祭坛", "The Twin Empires", "Die Zwillingsimperien", "Los Imperios Gemelos", "Les empires jumeaux", "Os Impérios Gêmeos", "Империи-близнецы", "쌍둥이 제국", "两个帝国", "Empires' Fall", "Der Falls des Imperiums", "La caída de los imperios", "La chute de l'empire", "A Queda do Império", "Падение Империи", "제국의 몰락", "帝国的陷落", "Wrath of Soulflayer", "Der Zorn des Seelenschinders", "La ira del Cazador de Almas", "La colère du fléau des âmes", "A Ira do Esfolador de Almas", "Гнев Свежевателя Душ", "영혼약탈자의 격노", "噬灵者的愤怒" },
}) do
    for _, n in ipairs(names) do DWE.STONE_TEXTS[n] = plate end
end
-- Le texte ouvert est-il une tablette trolle ? (sans Spoken : d'apres son titre)
-- Sans Spoken Readables, le texte de Khadgar se reconnait a son titre (toutes langues).
DWE.KHADGAR_NAMES = { "Khadgar", "Кадгар", "카드가", "卡德加" }
-- Appele des centaines de fois par seconde (masquage, style du livre) : Spoken refait a chaque
-- fois le calcul de la page affichee (texte normalise + somme de controle), tres long sur une
-- grande page (« Translated Tale of I'lalai » : le jeu ramait). Le resultat ne change qu'avec
-- le texte ouvert : on le garde pour un meme titre, une meme page et une meme carte.
DWE.trollCache = {}
function DWE.OpenTrollTablet()
    local title = ItemTextGetItem and ItemTextGetItem()
    local page = ItemTextGetPage and ItemTextGetPage()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local sec = rawget(_G, "issecretvalue")
    if type(title) == "string" and not (sec and (sec(title) or sec(page))) then
        local key = title .. "\0" .. tostring(page) .. "\0" .. tostring(map) .. "\0" .. tostring(DWE.textSerial)
        local c = DWE.trollCache
        if c.key == key then return c.plate, c.kind end
        local plate, kind = DWE.OpenTrollTabletRaw()
        c.key, c.plate, c.kind = key, plate, kind
        return plate, kind
    end
    return DWE.OpenTrollTabletRaw()
end
-- Texte ouvert change (nouveau livre, page suivante) : on recalcule.
function DWE.ForgetOpenText() DWE.textSerial = (DWE.textSerial or 0) + 1 end
function DWE.OpenTrollTabletRaw()
    local sr = rawget(_G, "SpokenReadables")
    if type(sr) == "table" and sr.PageOnScreen then
        local ok, id = pcall(sr.PageOnScreen, sr)
        if ok and id then
            local plate, kind = DWE.TrollTablet(id)
            if plate then return plate, kind end
            -- Spoken sait que c'est un vrai livre (le meme titre existe en livre et en tablette,
            -- ex. "Empires' Fall" dans une bibliotheque) : on ne devine pas d'apres le titre.
            if kind == "book" then return false end
        end
    end
    -- Storytale seul : d'apres le titre et l'endroit.
    local title = ItemTextGetItem and ItemTextGetItem()
    if type(title) ~= "string" or (issecretvalue and issecretvalue(title)) then return false end
    if title:find("Troll Legend", 1, true) then return "Troll" end
    for _, w in ipairs(DWE.KHADGAR_NAMES) do
        if title:find(w, 1, true) then
            local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
            local where = map and DWE.ROUND_PLAQUES[289][map]
            if where then return where, "plaque" end
            break
        end
    end
    local plate = DWE.STONE_TEXTS[(title:gsub("^%s+", ""):gsub("%s+$", ""))]
    -- Steles trolles : seulement la ou elles se trouvent (Strangleronce, Zul'Gurub) ; ailleurs
    -- le meme titre est un livre de bibliotheque.
    if plate == "Troll" and not DWE.InTrollLands() then plate = nil end
    if plate then return plate, (plate == "Stone" or plate == "Bronze") and "plaque" or nil end
    return false
end
function DWE.OpenTitle()
    if DWE.libraryBook then return DWE.libraryBook.title end
    local ok, t = pcall(ItemTextGetItem or function() end)
    if not ok or type(t) ~= "string" or (issecretvalue and issecretvalue(t)) then return nil end
    return t
end
function DWE.RawPlate()
    -- Ecrit relu depuis la bibliotheque : sa matiere gardee a la lecture (le jeu n'en dit rien).
    local lb = DWE.libraryBook
    if lb then
        -- (/storytale plate : aussi pour un ecrit relu depuis la bibliotheque ou le carnet)
        if DWE.testPlate and lb.material and DWE.PLATES[lb.material] then return DWE.testPlate end
        local m = lb.material
        local pick = DialogueWheelE_PlateLook
        if m and DWE.PLATES[m] and pick and DWE.PLATES[pick] then m = pick end
        return (m and DWE.PLATES[m]) and m or nil
    end
    if DWE.testPlate and (DWE.bookMode or (ItemTextGetMaterial and ItemTextGetMaterial())) then
        DWE.lastPlate = DWE.testPlate
        return DWE.testPlate
    end
    if not ItemTextGetMaterial then return nil end
    -- Le jeu ne donne la matiere que tant que son texte est ouvert : on la garde pour la suite
    -- du meme texte (le lecteur Spoken se redessine apres).
    local ok, m = pcall(ItemTextGetMaterial)
    -- Tablette trolle : le jeu la donne pour du parchemin (ou rien) ; on lui met sa stele.
    if ok and DWE.bookMode and not (type(m) == "string" and DWE.PLATES[m]) then
        m = DWE.OpenTrollTablet() or m
    end
    if ok and type(m) == "string" and m ~= "" then
        -- Matiere choisie dans les options pour toutes les plaques (sinon celle du jeu).
        local pick = DialogueWheelE_PlateLook
        if DWE.PLATES[m] and pick and DWE.PLATES[pick] then m = pick end
        DWE.lastPlate = DWE.PLATES[m] and m or nil
        DWE.lastPlateTitle = DWE.OpenTitle()
        return DWE.lastPlate
    end
    -- Seulement pour le meme texte : sinon, apres une stele, tous les livres suivants (dont le
    -- jeu ne donne pas la matiere) gardaient l'allure de la stele.
    if DWE.bookMode and DWE.lastPlate and DWE.lastPlateTitle == DWE.OpenTitle() then return DWE.lastPlate end
    return nil
end
-- Stele a runes ouverte : runes montrees (vrai) ou texte (apres "Traduire", ou lue par Spoken).
function DWE.PlateHasRunes()
    local m = DWE.PlateMaterial and DWE.PlateMaterial()
    return m and DWE.PLATES[m] and DWE.PLATES[m].runes ~= nil or false
end
function DWE.PlateRunesShown()
    if not DWE.PlateHasRunes() or DWE.plateTranslated then return false end
    local F = DWE.SpokenFocus
    if F and F.Available and F.Available() and not DWE.libraryBook then
        local t = DWE.OpenTitle and DWE.OpenTitle()
        local now = F.SpeakingBookTitle and F.SpeakingBookTitle()
        if t and now and DWE.BookKey(now) == DWE.BookKey(t) then return false end
        if t and F.BookQueued and F.BookQueued(DWE.BookKey(t)) then return false end
    end
    return true
end
function DWE.PlateMaterial()
    if not DWE.BookByAddon() then return nil end
    return DWE.RawPlate()
end
-- Qui affiche le texte en cours : "addon", "dui" ou "blizzard". Les plaques ont leur propre
-- reglage (DialogueUI seulement s'il est installe).
function DWE.BookStyleNow()
    if DWE.libraryBook then return "addon" end -- (la bibliotheque rouvre toujours dans Storytale)
    -- Steles que le jeu donne pour du parchemin (tablettes trolles, stele elfique, de Dalaran) :
    -- reconnues a leur titre des l'ouverture, avant que Storytale prenne le texte, pour suivre le
    -- reglage des plaques et pas celui des livres (01/12).
    -- (sans le cache : a l'ouverture, Spoken ne connait pas encore toujours la page affichee)
    local stele = false
    if not DWE.bookMode and ItemTextGetItem and DWE.OpenTrollTabletRaw then
        local okT, t = pcall(ItemTextGetItem) -- (aucun texte ouvert : rien a chercher)
        if okT and type(t) == "string" then stele = DWE.OpenTrollTabletRaw() end
    end
    if DWE.RawPlate() or stele then
        local ps = DialogueWheelE_PlateStyle or "addon"
        if ps == "dui" then
            local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
            if not (loaded and loaded("DialogueUI")) then ps = "addon" end
        end
        return ps
    end
    return DialogueWheelE_BookStyle or "addon"
end

-- "book" (livre ouvert), "note" (page seule) ou nil (pas un livre).
-- Automatique : plusieurs pages = livre, une seule = note.
function DWE.BookLook()
    if not DWE.BookByAddon() then return nil end
    if DWE.PlateMaterial() then return "note" end
    local pref = DialogueWheelE_BookLook or "auto"
    -- (1.5.5) "Cadre du theme" retire : le livre ouvert et la page seule l'ont remplace.
    if pref == "frame" then DialogueWheelE_BookLook, pref = nil, "auto" end
    if pref == "note" or pref == "book" then return pref end
    local bi = DWE.bookInfo
    if bi then DWE.bookLookHold = nil elseif DWE.bookLookHold then return DWE.bookLookHold end
    return (bi and ((bi.total or 1) > 1 or bi.hasNext)) and "book" or "note"
end

-- Coupe le texte en deux moities, a une fin de phrase ou un espace pres du milieu.
local function SplitHalf(s)
    if type(s) ~= "string" or (issecretvalue and issecretvalue(s)) or #s < 160 then return s, "" end
    local mid = math.floor(#s / 2)
    local cut = s:find("[%.!?]%s", mid)
    if not cut or cut > mid + #s * 0.2 then cut = s:find("%s", mid) end
    if not cut then return s, "" end
    return s:sub(1, cut):gsub("%s+$", ""), s:sub(cut + 1):gsub("^%s+", "")
end
DWE.SplitHalf = SplitHalf

local function BookPosition()
    if textBox.dweMoving then return end
    local p = DWE.BookPosGet()
    if type(p) == "table" and p.x then
        textBox:ClearAllPoints()
        textBox:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
        return
    end
    -- Par defaut : a droite de l'ecran, un peu au-dessus du milieu (proportionnel a la largeur
    -- de l'ecran ; reglage de reference fait sur un ecran large).
    local okW, uw = pcall(UIParent.GetWidth, UIParent)
    uw = (okW and type(uw) == "number") and uw or 1600
    textBox:ClearAllPoints()
    if DWE.RoundNow() and textBox.dweOuter and textBox.dwePadL then
        local okH, uh = pcall(UIParent.GetHeight, UIParent)
        uh = (okH and type(uh) == "number") and uh or 768
        local sc, d = DWE.NoteScale(), DWE.ROUND_DEFAULT
        local o = textBox.dweOuter
        local x = uw * d.cx / sc - (o / 2 - textBox.dwePadL)
        local y = uh * d.cy / sc + (o / 2 - textBox.dwePadT)
        textBox:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        return
    end
    if textBox.dweBook == "note" then
        -- Notes et plaques : la place choisie par l'auteur (a droite, un peu au-dessus du milieu).
        local ns = DWE.NoteScale()
        textBox:SetPoint("RIGHT", UIParent, "RIGHT", -417 / ns, 102 / ns)
        return
    end
    local sc = DWE.BookScaleWanted()
    -- Le lecteur Spoken d'une autre voix a l'ecran (a droite) : le livre se pousse a sa gauche
    -- pour ne pas le recouvrir.
    local gap = uw * 0.2
    local l = DWE.SpokenSideLeft()
    if l then
        local artRight = (BOOK_W - BOOK_LEFT - (textBox:GetWidth() or 380)) * sc -- le livre deborde a droite
        local want = uw - l + 24 + math.max(0, artRight)
        -- Seulement un lecteur sur la moitie droite, et sans pousser le livre hors de l'ecran.
        if l > uw * 0.5 and want > gap then gap = math.min(want, uw * 0.45) end
    end
    DWE.bookAvoided = l and true or false
    textBox:SetPoint("RIGHT", UIParent, "RIGHT", -gap / sc, 63 / sc)
end
DWE.BookPosition = BookPosition
-- Lecteur Spoken visible a cote d'un livre de l'addon (place par defaut seulement).
function DWE.SpokenSideFrame()
    for _, n in ipairs({ "SpokenDialogueUIPlayerFrame", "SpokenMinimalPlayerFrame" }) do
        local f = rawget(_G, n)
        if DWE.PlayerFrameShown and DWE.PlayerFrameShown(f) then return f end
    end
end
-- Bord gauche de ce lecteur, en unites de l'interface ; nil s'il n'est pas a l'ecran.
function DWE.SpokenSideLeft()
    if DWE.SpokenWindows() then
        local p = DWE.SpokenWindowPlace()
        return p and p.left
    end
    local fr = DWE.SpokenSideFrame()
    local l = fr and fr:GetLeft()
    return l and l * fr:GetEffectiveScale() / UIParent:GetEffectiveScale()
end
-- Appele regulierement (et par PLAYER_FRAMES_CHANGED de Spoken, #1569) : replace le livre quand
-- le lecteur apparait ou s'en va.
function DWE.BookAvoidSpoken()
    if not (DWE.bookMode and DWE.BookByAddon() and textBox:IsShown()) or textBox.dweBook == "note" then return end
    local bp = DWE.BookPosGet()
    if type(bp) == "table" and bp.x then return end
    local now = DWE.SpokenSideLeft() and true or false
    if now ~= (DWE.bookAvoided or false) then BookPosition() end
end

-- Echelle du livre ouvert (poignee du coin). Le coin haut-gauche reste en place.
-- Taille des notes et plaques (poignee), a part de celle des livres ouverts.
-- La stele ronde (Dalaran) a sa propre taille et sa propre place : son disque est plus grand
-- que les autres plaques, et il peut descendre bien plus bas.
-- Par defaut : la taille et la place choisies par l'auteur, en proportions de l'ecran (centre
-- du disque a 78 % de la largeur, 54 % de la hauteur), pour tomber au meme endroit partout.
DWE.ROUND_DEFAULT = { scale = 0.57, cx = 0.7818, cy = 0.5386 }
function DWE.RoundNow() return textBox.dweBook == "note" and textBox.dweRound and true or false end
-- Plus petite taille de la stele ronde : libre, au choix du joueur.
function DWE.RoundMinScale()
    return 0.2
end
function DWE.NoteScale()
    if DWE.RoundNow() then
        local r = tonumber(DialogueWheelE_RoundScale)
        r = (r and r <= 2) and r or DWE.ROUND_DEFAULT.scale
        return math.max(r, DWE.RoundMinScale())
    end
    local v = tonumber(DialogueWheelE_NoteScale)
    return (v and v >= 0.6 and v <= 2) and v or 0.77 -- taille par defaut : 77 %
end
function DWE.BookPosGet()
    if DWE.RoundNow() then
        local r = DialogueWheelE_RoundPos
        if type(r) == "table" and r.x then return r end
        return DWE.ROUND_DEFAULT.pos
    end
    return DialogueWheelE_BookPos
end
function DWE.BookPosSet(v)
    if DWE.RoundNow() then DialogueWheelE_RoundPos = v else DialogueWheelE_BookPos = v end
end
function DWE.BookScaleWanted()
    local v = tonumber(DialogueWheelE_BookScale)
    return (v and v >= 0.5 and v <= 2) and v or 0.75 -- taille par defaut : 75 %
end
-- keepCorner : seulement depuis la poignee (le coin haut-gauche reste sous la souris). Sinon
-- (ouverture, fermeture) on change juste l'echelle : BookPosition remet la position sauvee,
-- qui est dans l'echelle du livre.
-- Boutons sous et sur la stele ronde : jamais sous 80 %, pour rester lisibles quand on la
-- reduit beaucoup.
function DWE.BarScale(sc)
    return DWE.RoundNow() and math.max(sc, 0.8) or sc
end
function DWE.SetBookScale(sc, keepCorner)
    local cur = textBox:GetScale() or 1
    -- Le triangle de redimensionnement garde la meme taille a l'ecran, quelle que soit l'echelle.
    if textBox.dweGrip and sc > 0 then textBox.dweGrip:SetScale(1 / sc) end
    if DWE.bookBar then DWE.bookBar:SetScale(DWE.BarScale(sc)) end
    if DWE.ribbonBar then DWE.ribbonBar:SetScale(DWE.BarScale(sc) / sc) end
    if math.abs(cur - sc) < 0.001 then return end
    local okL, l = pcall(textBox.GetLeft, textBox)
    local okT, t = pcall(textBox.GetTop, textBox)
    textBox:SetScale(sc)
    if keepCorner and okL and okT and type(l) == "number" and type(t) == "number" and DWE.bookMode then
        local x, y = l * cur / sc, t * cur / sc
        -- Stele ronde : c'est le coin haut-gauche du disque qui reste en place (le coin oppose
        -- suit alors exactement la souris).
        if DWE.RoundNow() and textBox.dwePadL and textBox.dwePadT then
            x = (l - textBox.dwePadL) * cur / sc + textBox.dwePadL
            y = (t + textBox.dwePadT) * cur / sc - textBox.dwePadT
        end
        textBox:ClearAllPoints()
        textBox:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        DWE.BookPosSet({ point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = x, y = y })
    end
    -- La barre du bas suit le bas du disque (sans tout reconstruire pendant le glisser).
    local bb = DWE.bookBar
    if bb and DWE.RoundNow() and bb:IsShown() then
        bb:ClearAllPoints()
        bb:SetPoint("TOP", textBox, "BOTTOM", 0, -((textBox.dwePadB or 0) + 6) * sc / (bb:GetScale() or 1))
    end
end

-- Journal du livre (/storytale livrelog) : une ligne, avec d'ou vient l'appel.
function DWE.LookLog(what)
    DWE.lookLog = DWE.lookLog or {}
    if #DWE.lookLog >= 300 then return end
    DWE.lookLog[#DWE.lookLog + 1] = string.format("%.2f %s | echelle=%.2f | %s", GetTime and GetTime() or 0, what,
        textBox:GetScale() or 0, ((debugstack and debugstack(3, 4, 0) or ""):gsub("Interface[/\\]AddOns[/\\]", ""):gsub("\n", " < ")))
end
local function RestoreTextAnchors()
    if textBox.dweBook then DWE.LookLog("livre -> simple cadre (RestoreTextAnchors)") end
    textHeader:ClearAllPoints()
    textHeader:SetPoint("TOPLEFT", textBox, "TOPLEFT", 0, -2)
    textHeader:SetPoint("TOPRIGHT", textBox, "TOPRIGHT", 0, -2)
    textBody:ClearAllPoints()
    textBody:SetPoint("TOPLEFT", textHeader, "BOTTOMLEFT", 0, -DWE.TitleGap())
    textBody:SetPoint("TOPRIGHT", textHeader, "BOTTOMRIGHT", 0, -DWE.TitleGap())
    bookL:Hide()
    bookR:Hide()
    noteBg:Hide()
    DWE.memorialPetals:Hide()
    noteRule:Hide()
    notePage:Hide()
    bookPageNum:Hide()
    textBody2:Hide()
    textBox.dweBook = nil
    textBox.dweGripAnchor, textBox.dweNoGrip = nil, nil
    textBox.dweGripX, textBox.dweGripY = nil, nil
    DWE.SetBookScale(1)
    if noteScroll then noteScroll:Hide() end
    textBody:Show()
    if textBox.SetHitRectInsets then textBox:SetHitRectInsets(0, 0, 0, 0) end
    DWE.ApplyFont()
end

local NOTE_W, NOTE_PAD_X, NOTE_PAD_Y, NOTE_MAX_H = 440, 56, 52, 340
-- Zone qui defile pour le texte de la note (molette, ou la molette des choix pendant une note).
local NOTE = {}
DWE.NOTE = NOTE
noteScroll = CreateFrame("ScrollFrame", nil, textBox)
noteScroll:Hide()
NOTE.noteChild = CreateFrame("Frame", nil, noteScroll)
NOTE.noteChild:SetSize(NOTE_W, 10)
noteScroll:SetScrollChild(NOTE.noteChild)
NOTE.noteText = NOTE.noteChild:CreateFontString(nil, "OVERLAY")
NOTE.noteText:SetFontObject(questFontObj)
NOTE.noteText:SetSpacing(5)
NOTE.noteText:SetJustifyH("LEFT")
NOTE.noteText:SetPoint("TOPLEFT", NOTE.noteChild, "TOPLEFT", 0, 0)
NOTE.noteText:SetWidth(NOTE_W)
NOTE.noteText:SetTextColor(0.17, 0.10, 0.04)
NOTE.noteText:SetShadowOffset(0, 0)
-- Plaque ronde : reflet clair decale en haut a gauche, sous le texte (lettres taillees en biseau).
NOTE.noteHi = NOTE.noteChild:CreateFontString(nil, "ARTWORK")
NOTE.noteHi:SetFontObject(questFontObj)
NOTE.noteHi:SetSpacing(5)
NOTE.noteHi:SetPoint("TOPLEFT", NOTE.noteChild, "TOPLEFT", -1, 1)
NOTE.noteHi:SetShadowOffset(0, 0)
NOTE.noteHi:Hide()
-- Plaque : la signature gravee seule en bas, sous un petit losange (voir DWE.PlateSplit).
NOTE.noteSig = NOTE.noteChild:CreateFontString(nil, "OVERLAY")
NOTE.noteSig:SetFontObject(questFontObj)
NOTE.noteSig:SetJustifyH("CENTER")
NOTE.noteSig:Hide()
NOTE.noteOrn = NOTE.noteChild:CreateTexture(nil, "OVERLAY")
NOTE.noteOrn:SetTexture(ADDON_PATH .. "PlateOrnament.png")
NOTE.noteOrn:SetTexCoord(32 / 256, 224 / 256, 14 / 64, 50 / 64)
NOTE.noteOrn:Hide()
NOTE.noteThumb = noteScroll:CreateTexture(nil, "OVERLAY")
NOTE.noteThumb:SetColorTexture(0.42, 0.26, 0.10, 0.45)
NOTE.noteThumb:SetWidth(3)
NOTE.noteThumb:Hide()
DWE.noteText = NOTE.noteText

function NOTE.Range()
    local okC, ch = pcall(NOTE.noteChild.GetHeight, NOTE.noteChild)
    local okS, sh = pcall(noteScroll.GetHeight, noteScroll)
    if not (okC and okS and type(ch) == "number" and type(sh) == "number") then return 0, 0 end
    return math.max(0, ch - sh), sh
end
function NOTE.PlaceThumb()
    local range, view = NOTE.Range()
    if range <= 0 then NOTE.noteThumb:Hide() return end
    local h = math.max(20, view * view / (view + range))
    local y = (noteScroll:GetVerticalScroll() or 0) / range * (view - h)
    NOTE.noteThumb:ClearAllPoints()
    NOTE.noteThumb:SetPoint("TOPRIGHT", noteScroll, "TOPRIGHT", 14, -y)
    NOTE.noteThumb:SetHeight(h)
    NOTE.noteThumb:Show()
end
-- Fait defiler la note ; renvoie vrai si une note defilante est affichee.
function DWE.NoteScrollBy(delta)
    if not noteScroll:IsShown() then return false end
    local range = NOTE.Range()
    if range <= 0 then return true end
    local v = (noteScroll:GetVerticalScroll() or 0) - delta * 40
    noteScroll:SetVerticalScroll(math.max(0, math.min(range, v)))
    NOTE.PlaceThumb()
    NOTE.manual, NOTE.manualAt = true, GetTime() -- le joueur fait defiler : le suivi fait une pause
    return true
end
-- Une note qui defile pour de vrai est affichee (texte plus long que la place).
function DWE.NoteCanScroll()
    return noteScroll:IsVisible() and NOTE.Range() > 0
end
-- Defilement automatique (lecture par Spoken) : garde le mot lu a l'ecran. `upto` = le texte
-- de la note jusqu'au mot lu ; on mesure sa hauteur avec un texte cache de meme largeur.
NOTE.measure = NOTE.noteChild:CreateFontString(nil, "OVERLAY")
NOTE.measure:SetSpacing(5)
NOTE.measure:SetJustifyH("LEFT")
NOTE.measure:SetAlpha(0)
NOTE.measure:Hide()
function DWE.NoteFollow(upto)
    if not noteScroll:IsShown() or DialogueWheelE_BookAutoScroll == false then return end
    local range, view = NOTE.Range()
    if range <= 0 then return end
    local m, src = NOTE.measure, NOTE.noteText
    local font, size, flags = src:GetFont()
    if not font or not pcall(m.SetFont, m, font, size, flags or "") then return end
    m:SetWidth(src:GetWidth() or NOTE_W)
    m:SetText(upto)
    local okH, h = pcall(m.GetStringHeight, m)
    if not okH or type(h) ~= "number" then return end
    local cur = noteScroll:GetVerticalScroll() or 0
    -- Le joueur a fait defiler : pause de 5 s apres son dernier geste (il peut remonter relire
    -- un nom). Ensuite, on le laisse tant que le mot lu est visible ; quand la voix arrive en bas
    -- du cadre (ou n'est plus a l'ecran), le suivi reprend.
    if NOTE.manual then
        if GetTime() - (NOTE.manualAt or 0) < 5 then return end
        if h < cur or h > cur + view * 0.92 then NOTE.manual = nil else return end
    end
    -- Le mot lu reste dans le haut du cadre (environ au tiers), sans saut : on glisse vers lui.
    if h > cur + view * 0.15 and h < cur + view * 0.75 then return end
    local target = math.max(0, math.min(range, h - view * 0.35))
    local v = cur + (target - cur) * 0.25
    if math.abs(target - v) < 1 then v = target end
    noteScroll:SetVerticalScroll(v)
    NOTE.PlaceThumb()
end
function DWE.NoteFollowReset() NOTE.manual, NOTE.manualAt = nil, nil end
noteScroll:EnableMouseWheel(true)
noteScroll:SetScript("OnMouseWheel", function(_, delta) DWE.NoteScrollBy(delta) end)
-- Clic gauche maintenu et glisser : le texte suit la souris (comme les longues listes de choix).
noteScroll:EnableMouse(true)
noteScroll:SetScript("OnMouseDown", function(self, button)
    if button ~= "LeftButton" then return end
    -- Rien a faire defiler (stele ronde, note courte) : on deplace la fenetre, comme ailleurs.
    if DWE.RoundNow() or (NOTE.Range() or 0) <= 0 then
        self.moveWin = true
        DWE.DragStart("text")
        return
    end
    local _, y = GetCursorPosition()
    self.drag = { y = y / UIParent:GetEffectiveScale(), v = self:GetVerticalScroll() or 0 }
    NOTE.manual, NOTE.manualAt = true, GetTime()
    self:SetScript("OnUpdate", function(f)
        if not f.drag then return end
        local _, cy = GetCursorPosition()
        cy = cy / UIParent:GetEffectiveScale()
        local range = NOTE.Range()
        f:SetVerticalScroll(math.max(0, math.min(range, f.drag.v + (cy - f.drag.y))))
        NOTE.PlaceThumb()
    end)
end)
noteScroll:SetScript("OnMouseUp", function(self)
    if self.moveWin then self.moveWin = nil; DWE.DragStop("text") end
    self.drag = nil
    self:SetScript("OnUpdate", nil)
end)
noteScroll:SetScript("OnHide", function(self)
    self.drag = nil
    self:SetScript("OnUpdate", nil)
end)
-- Titre de page de livre : "Titre (2/4)" -> "Titre", "2 / 4" ; "Titre (2/?)" (le jeu ne dit
-- pas encore combien de pages il reste) -> "Titre", "2".
function DWE.SplitPageTitle(title)
    local plain, p, n = (title or ""):match("^(.-)%s*%((%d+)/([%d%?]+)%)$")
    if not plain then return nil, nil end
    return plain, n == "?" and p or (p .. " / " .. n)
end

local function MorpheusTitle()
    if DWE.IS_CJK then return end
    local hp = (DWE.IS_CYRILLIC and "Fonts\\MORPHEUS_CYR.TTF") or "Fonts\\MORPHEUS.TTF"
    SafeSetFont(textHeader, hp, (tonumber(DialogueWheelE_FontSize) or 13) + 9)
end

-- Note : une page de parchemin, titre centre, filet avec le numero de page, texte dessous.
local function LayoutNote()
    ClearThemeParts(textParts)
    bookL:Hide()
    textBody2:Hide()
    textBox.dweBook = "note"
    local early = DWE.PLATES[DWE.PlateMaterial() or ""]
    textBox.dweRound = early and early.round or nil
    DWE.SetBookScale(DWE.NoteScale())
    textBox:SetWidth(NOTE_W)
    MorpheusTitle()
    local plate = DWE.PLATES[DWE.PlateMaterial() or ""]
    -- Plaque : le symbole grave (bouton des reglages) occupe le haut, centre, au-dessus du titre,
    -- comme l'ornement d'un monument.
    local round = plate and plate.round
    -- Stele ronde reduite : le texte ne descend jamais sous une taille lisible a l'ecran (13).
    -- Toute la mise en page grossit avec lui, donc le disque garde sa forme ; en dessous, c'est
    -- le plus petit disque qui contient le texte lisible.
    local roundK = 1 -- (taille libre : la stele se reduit d'un bloc, texte compris)
    -- Stele tres reduite (texte sous 12 a l'ecran) : police d'interface nette au lieu de Skurri,
    -- texte un peu plus clair.
    local roundSmall = round and ((tonumber(DialogueWheelE_FontSize) or 13) + 9) * DWE.NoteScale() < 12
    -- (place du symbole grave qui ouvre le menu de lecture : seulement s'il est affiche, pas pour
    -- une plaque relue depuis le carnet, un hommage, ou sans Spoken)
    local focus = DWE.SpokenFocus
    local glyph = plate and not round and focus and focus.Available and focus.Available()
        and not DWE.libraryBook and not (DWE.MemorialOpen and DWE.MemorialOpen())
    local glyphSpace = glyph and 40 or 0
    textHeader:ClearAllPoints()
    textHeader:SetPoint("TOPLEFT", textBox, "TOPLEFT", 0, -2 - glyphSpace)
    textHeader:SetPoint("TOPRIGHT", textBox, "TOPRIGHT", 0, -2 - glyphSpace)
    textHeader:SetJustifyH("CENTER")
    local bodyC = plate and plate.body or { 0.17, 0.10, 0.04 }
    local hdrC = plate and plate.hdr or { 0.40, 0.16, 0.04 } -- meme rouge-brun que le titre du livre
    local ruleC = plate and plate.rule or { 0.42, 0.26, 0.10, 0.55 }
    textHeader:SetTextColor(hdrC[1], hdrC[2], hdrC[3])
    if roundSmall then
        NOTE.noteText:SetTextColor(math.min(1, bodyC[1] * 1.18), math.min(1, bodyC[2] * 1.18), math.min(1, bodyC[3] * 1.18))
    else
        NOTE.noteText:SetTextColor(bodyC[1], bodyC[2], bodyC[3])
    end
    -- Texte grave : un liseré clair en bas a droite des lettres sombres.
    if round and not DWE.IS_CJK then
        local hp = (DWE.IS_CYRILLIC and "Fonts\\MORPHEUS_CYR.TTF") or "Fonts\\MORPHEUS.TTF"
        SafeSetFont(textHeader, hp, math.floor(((tonumber(DialogueWheelE_FontSize) or 13) + 17) * roundK + 0.5))
    end
    local eg = plate and plate.engrave
    for _, fs in ipairs({ textHeader, NOTE.noteText }) do
        if eg then
            fs:SetShadowColor(eg[1], eg[2], eg[3], eg[4])
            -- Lettres claires (Dalaran) : l'ombre du creux tombe sur leur bord haut-gauche.
            local eo = plate.engraveOffset
            local px = (round and DWE.NoteScale() < 1) and (1 / DWE.NoteScale()) or 1
            fs:SetShadowOffset((eo and eo[1] or 1) * px, (eo and eo[2] or -1) * px)
        else
            fs:SetShadowColor(0, 0, 0, 1)
            fs:SetShadowOffset(0, 0)
        end
    end
    -- Trait sous le titre : le meme degrade que celui des themes (bouts fondus), dans la couleur
    -- du titre de la page ; un trait plein faisait regle posee sur le parchemin (Nearyn 10/12).
    do
        local hr, hg, hb = hdrC[1], hdrC[2], hdrC[3]
        noteRule:SetTexture(ADDON_PATH .. "TitleRule.png")
        noteRule:SetTexCoord(0, 1, 0, 1)
        noteRule:SetVertexColor(hr or ruleC[1], hg or ruleC[2], hb or ruleC[3], ruleC[4] or 1)
    end
    NOTE.noteThumb:SetColorTexture(ruleC[1], ruleC[2], ruleC[3], 0.5)
    -- Stele gravee de runes : ses runes d'abord, le texte apres "Traduire" (ou si Spoken la lit).
    local runesShown = DWE.PlateRunesShown and DWE.PlateRunesShown()
    -- Spoken lit la stele : ses runes s'allument et deviennent le texte d'elles-memes, une fois
    -- (sans Spoken, c'est le bouton "Traduire").
    if plate and not runesShown and not DWE.plateTranslated and not DWE.plateAuto
        and DWE.PlateHasRunes and DWE.PlateHasRunes() then
        DWE.plateAuto, DWE.plateTranslated = true, true
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if DWE.plateTranslated and DWE.RuneTranslateFX then DWE.RuneTranslateFX() end
            end)
        end
    end
    -- (stele elfique : son en-tete, "The Shrine of Mel'Thandris", grave sur l'anneau, a la place
    -- de ses runes ; la pierre est alors sans aucune rune)
    local ringTitle, ringRest
    if plate and plate.ringTitle and DWE.RingTitle and not (DWE.MemorialOpen and DWE.MemorialOpen()) then
        ringTitle, ringRest = DWE.RingTitle(DWE.bookRawBody)
    end
    local texName = (runesShown and plate.runes) or (ringTitle and plate.bare) or (plate and plate.tex) or "BookPaper"
    if noteBg.dweTex ~= texName then
        noteBg.dweTex = texName
        noteBg:SetTexture(ADDON_PATH .. texName .. ".png")
        if noteBg.SetTextureSliceMargins then
            local sl = plate and plate.slice or { 90, 90, 90, 90 }
            pcall(noteBg.SetTextureSliceMargins, noteBg, sl[1], sl[2], sl[3], sl[4])
            -- Frise gravee (stele trolle) : bords repetes, pas etires, pour garder les glyphes nets.
            if noteBg.SetTextureSliceMode then pcall(noteBg.SetTextureSliceMode, noteBg, (plate and plate.tile) and 1 or 0) end
        end
    end
    -- Marges autour du texte : celles de la page, ou le cadre de la plaque plus un peu d'air.
    local padL, padT, padR, padB = NOTE_PAD_X, NOTE_PAD_Y, NOTE_PAD_X, NOTE_PAD_Y
    if plate then
        -- Texture en haute definition : son cadre fait la moitie de sa decoupe a l'ecran.
        local sl = plate.inner or plate.slice
        padL, padT, padR, padB = sl[1] + 22, sl[2] + 18, sl[3] + 22, sl[4] + 18
    end
    textBox.dwePadB = padB
    local title = DWE.rawHeader or textHeader:GetText() or ""
    local plain, page = DWE.SplitPageTitle(title)
    if plain then textHeader:SetText(plain) end
    -- Stele sans titre grave (tablette elfique : son titre, generique, reste dans la bibliotheque) :
    -- le texte occupe tout le cercle.
    local noTitle = plate and plate.noTitle
    if noTitle then textHeader:SetText("") end
    -- (mesure au moment voulu : un titre long passe sur deux lignes une fois sa largeur fixee)
    local function HdrH() return noTitle and 0 or (TextHeight(textHeader, 22) + 24) end
    noteRule:ClearAllPoints()
    noteRule:SetHeight(1)
    noteRule:SetPoint("TOPLEFT", textHeader, "BOTTOMLEFT", 0, -10)
    noteRule:SetPoint("TOPRIGHT", textHeader, "BOTTOMRIGHT", 0, -10)
    -- Trait sous le titre : seulement sur le papier. Sur la pierre ou le metal grave (plaques,
    -- steles, tablettes), il faisait "imprime par-dessus".
    noteRule:SetShown(not plate)
    notePage:Hide()
    bookPageNum:Hide() -- (numero du livre ouvert : la note montre toutes les pages)
    -- Tout le texte dans une zone qui defile (pas de pages).
    textBody:Hide()
    -- Plaque/page reduite : la police grossit pour rester lisible (comme les livres).
    local font, size = textBody:GetFont()
    local nsc = DWE.NoteScale()
    local nbase = tonumber(DialogueWheelE_FontSize) or size or 13
    -- (Pas pour la stele ronde : elle se reduit d'un bloc, sinon le disque grandit autour d'un
    -- texte devenu enorme.)
    local nsz = (nsc < 0.98 and not round) and math.floor(nbase / (nsc ^ 0.9) + 0.5) or nbase
    -- Plaque ronde (Dalaran) : la police anguleuse du jeu (Skurri), proche des runes gravees.
    if round and not plate.plainFont and not DWE.IS_CJK then
        font, nsz = (DWE.IS_CYRILLIC and "Fonts\\SKURRI_CYR.TTF") or "Fonts\\SKURRI.TTF", math.floor((nsz + 9) * roundK + 0.5)
        if roundSmall then font = "Fonts\\FRIZQT__.TTF"; nsz = nsz - 3 end
    end
    -- (stele a grand cercle : texte plus gros, lisible sur la pierre)
    if plate and plate.fontAdd then nsz = nsz + plate.fontAdd end
    if font then pcall(NOTE.noteText.SetFont, NOTE.noteText, font, nsz, "") end
    local hFont, hSize = textHeader:GetFont()
    if nsc < 0.98 and hFont and hSize and not DWE.IS_CJK and not round then
        SafeSetFont(textHeader, hFont, math.floor(hSize / (nsc ^ 0.6) + 0.5))
    end
    local body = DWE.bookRawBody or ""
    if ringRest then body = ringRest end
    -- Plaque : paragraphes, et signature gravee a part sous un losange (pas pour un hommage).
    local sigText
    DWE.hdrInText = nil
    if plate and DWE.PlateSplit and not (DWE.MemorialOpen and DWE.MemorialOpen()) then
        -- (titre du jeu plus court que la ligne de titre du texte : "Archmage Khadgar", puis
        -- "Archmage Khadgar of the Kirin Tor" : celle du texte devient le titre, une seule fois)
        local long = not noTitle and DWE.PlateLongTitle(plain or title, body)
        if long then plain = long; textHeader:SetText(long) end
        -- (la ligne de titre du texte est montree en titre : Spoken la lit, elle se surligne la)
        local b0 = type(body) == "string" and body:gsub("\r", ""):gsub("^%s+", ""):match("^([^\n]+)\n%s*\n")
        DWE.hdrInText = not noTitle and b0 and DWE.PlateKey(b0) == DWE.PlateKey(plain or title) or nil
        body, sigText = DWE.PlateSplit(plain or title, body)
    end
    -- Texte centre par le jeu (epitaphe en HTML align="center"), ou plaque ronde : centre ici.
    -- (plaque signee : centree comme une epitaphe, aussi en jeu)
    NOTE.noteText:SetJustifyH((DWE.bookCentered or round or sigText) and "CENTER" or "LEFT")
    if NOTE.noteText.dweLast ~= body then
        NOTE.noteText.dweLast = body
        NOTE.noteText:SetText(body)
        noteScroll:SetVerticalScroll(0)
    end
    local sigFs, orn = NOTE.noteSig, NOTE.noteOrn
    if sigText then
        if font then pcall(sigFs.SetFont, sigFs, font, math.max(9, math.floor(nsz * 0.88 + 0.5)), "") end
        -- (un peu plus claire que le texte, comme une gravure moins profonde)
        local sc = {}
        for i = 1, 3 do sc[i] = bodyC[i] + (0.6 - bodyC[i]) * 0.25 end
        sigFs:SetTextColor(sc[1], sc[2], sc[3])
        orn:SetVertexColor(sc[1], sc[2], sc[3], 1)
        local okS, r, g, b, a = pcall(NOTE.noteText.GetShadowColor, NOTE.noteText)
        if okS and r then sigFs:SetShadowColor(r, g, b, a) end
        local okO, ox, oy = pcall(NOTE.noteText.GetShadowOffset, NOTE.noteText)
        if okO and ox then sigFs:SetShadowOffset(ox, oy) end
        sigFs:SetText(sigText)
        sigFs:Show()
        orn:Show()
    else
        sigFs:Hide()
        orn:Hide()
    end
    -- Place prise par le losange et la signature sous le texte.
    local ornW = nsz * 5.2
    local ornH = ornW * 36 / 192
    local gap1, gap2 = math.floor(nsz * 0.9 + 0.5), math.floor(nsz * 0.5 + 0.5)
    -- (+ une marge sous la signature : la zone du texte coupe ce qui depasse, et la hauteur du
    -- jeu ne compte pas tout le bas des lettres g, p, q, y ni l'ombre ; vu le 29/11, le « g » de
    -- « Ranger » rogne sur les quatre matieres)
    local sigPad = math.ceil(nsz * 0.4)
    local function SigHeight()
        if not sigText then return 0 end
        return gap1 + ornH + gap2 + TextHeight(sigFs, nsz) + sigPad
    end
    local hi = NOTE.noteHi
    if round and plate.bevel then
        local bv = plate.bevel
        if font then pcall(hi.SetFont, hi, font, nsz, "") end
        hi:SetJustifyH("CENTER")
        hi:SetTextColor(bv[1], bv[2], bv[3], bv[4])
        hi:SetText(body)
        hi:Show()
    else
        hi:Hide()
    end
    -- Disque : la largeur du texte est choisie pour que le bloc soit a peu pres carre (il tient
    -- dans le cercle) ; le disque grandit avec le texte.
    local noteW = NOTE_W
    if round then
        for w = math.floor(220 * roundK), math.floor(520 * roundK), math.floor(20 * roundK) do
            noteW = w
            NOTE.noteText:SetWidth(w)
            NOTE.noteHi:SetWidth(w)
            sigFs:SetWidth(w)
            textBox:SetWidth(w)
            local hh = HdrH() + TextHeight(NOTE.noteText, 20) + SigHeight()
            if hh <= w * 0.9 then break end
        end
    else
        if plate then
            -- Plaque : aussi large que sa plus longue ligne (ou son titre), pas plus ; un texte
            -- court ne flotte plus au milieu d'une grande plaque vide.
            local m = NOTE.measure
            local f1, s1, fl = NOTE.noteText:GetFont()
            if f1 then pcall(m.SetFont, m, f1, s1, fl or "") end
            local longest = 0
            for line in (body .. "\n"):gmatch("(.-)\n") do
                m:SetWidth(0)
                m:SetText(line)
                longest = math.max(longest, m:GetStringWidth() or 0)
            end
            m:SetText("")
            local hw = textHeader:GetStringWidth() or 0
            noteW = math.max(260, math.min(NOTE_W, math.ceil(math.max(longest, hw)) + 8))
            textBox:SetWidth(noteW)
        end
        NOTE.noteText:SetWidth(noteW)
        sigFs:SetWidth(noteW)
    end
    NOTE.noteChild:SetWidth(noteW)
    local th = TextHeight(NOTE.noteText, 20)
    if sigText then
        orn:SetSize(ornW, ornH)
        orn:ClearAllPoints()
        orn:SetPoint("TOP", NOTE.noteChild, "TOP", 0, -(th + gap1))
        sigFs:ClearAllPoints()
        sigFs:SetPoint("TOP", NOTE.noteChild, "TOP", 0, -(th + gap1 + ornH + gap2))
        th = th + SigHeight()
    end
    NOTE.noteChild:SetHeight(th)
    local view = round and th or math.min(th, NOTE_MAX_H)
    noteScroll:ClearAllPoints()
    if noTitle then
        noteScroll:SetPoint("TOPLEFT", textBox, "TOPLEFT", 0, -2)
    else
        noteScroll:SetPoint("TOPLEFT", noteRule, "BOTTOMLEFT", 0, -14)
    end
    noteScroll:SetSize(noteW, math.max(20, view))
    noteScroll:Show()
    NOTE.PlaceThumb()
    local h = HdrH() + view + glyphSpace
    -- (une plaque garde la hauteur de son texte ; la page de papier, une hauteur minimale)
    textBox:SetHeight(round and h or math.max(plate and 60 or 160, h))
    if round then
        -- Le symbole grave occupe le haut du disque (jusqu'a 28 %) : le texte commence juste
        -- dessous, et le disque grandit avec le texte.
        -- (Les runes gravees en bas, la "signature", commencent a 73 % : le texte s'arrete avant.)
        local dc = plate.disc
        -- (textArea : part du disque laissee au texte quand rien n'est grave dessous)
        local ta = plate.textArea
        local outer = dc and math.max(noteW / dc.w, h / dc.h) or math.max(noteW / (ta and ta.w or 0.52), h / (ta and ta.h or 0.42))
        local side = (outer - noteW) / 2
        -- (tablette elfique : le texte centre dans le cercle)
        local top = dc and (outer * dc.cy - h / 2) or outer * 0.295
        padL, padR, padT, padB = side, side, top, outer - h - top
        if dc and dc.cx then
            padL = outer * dc.cx - noteW / 2
            padR = outer - noteW - padL
        end
        textBox.dwePadB = padB
        textBox.dweOuter = outer -- taille du disque (poignee de redimensionnement)
        textBox.dwePadL, textBox.dwePadT = padL, padT
    end
    -- (runes montrees : le texte est la, mais invisible, pour garder la meme taille de stele)
    if not (DWE.runeFX and DWE.runeFX.active) then
        for _, fs in ipairs({ textHeader, NOTE.noteText, NOTE.noteHi, NOTE.noteSig, NOTE.noteOrn }) do fs:SetAlpha(runesShown and 0 or 1) end
        local fx = DWE.runeFX
        if fx and fx.kept then
            if runesShown or NOTE.noteText:GetText() ~= fx.kept.text or math.abs((NOTE.noteText:GetWidth() or 0) - (fx.kept.w or 0)) > 0.5 then
                fx.ClearKept()
            else
                NOTE.noteText:SetAlpha(0)
            end
        end
    end
    textBox.dweGripAnchor, textBox.dweGripX, textBox.dweGripY = noteBg, 0, 0
    textBox.dweNoGrip = nil
    noteBg:ClearAllPoints()
    noteBg:SetPoint("TOPLEFT", textBox, "TOPLEFT", -padL, padT)
    noteBg:SetPoint("BOTTOMRIGHT", textBox, "BOTTOMRIGHT", padR, -padB)
    noteBg:Show()
    if ringTitle and textBox.dweOuter and DWE.PlaceRingTitle then
        DWE.PlaceRingTitle(ringTitle, plate, textBox.dweOuter, padL, padT, runesShown)
    elseif DWE.HideRingTitle then
        DWE.HideRingTitle()
    end
    DWE.NoteRepFrame(plate, noteW + padL + padR, (textBox:GetHeight() or 160) + padT + padB)
    local pe = DWE.memorialPetals
    if DWE.MemorialOpen and DWE.MemorialOpen() then
        local w = ((textBox:GetWidth() or 300) + padL + padR) * 0.41
        pe:SetSize(w, w * 55 / 320)
        pe:ClearAllPoints()
        pe:SetPoint("BOTTOMRIGHT", noteBg, "BOTTOMRIGHT", -40 / 560 * w / 0.41, 6)
        pe:Show()
    else
        pe:Hide()
    end
    if textBox.SetHitRectInsets then textBox:SetHitRectInsets(-padL, -padR, -padT, -padB) end
    DWE.SetGripCorner(textBox, "BOTTOMRIGHT")
    BookPosition()
end

-- En-tete grave sur l'anneau d'une stele (une lettre par texte, posee le long de l'arc).
-- "The Shrine of Mel'Thandris \"May the light...\"" -> en-tete, reste (ou nil).
function DWE.RingTitle(text)
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end
    local t = text:gsub("^%s+", "")
    local head, rest = t:match('^([^"\n]-)%s*(".+)$')
    if not head then head, rest = t:match("^([^\n]+)\n%s*\n?(.+)$") end
    if head and #head >= 4 and #head <= 40 and rest and rest:find("%S") then return head, rest end
    return nil
end
-- Titre de l'anneau de la stele elfique dessine en image (lettres nettes une fois courbees ; le
-- jeu pixelise le texte tourne). Une case par lettre : { u0, v0, u1, v1 de l'atlas, x, y, w, h sur
-- la stele (fractions de la texture) }. Genere a part (police Quattrocento gras, licence OFL).
DWE.RING_TITLE_IMG = {
    Elven = { tex = "PlateElvenTitle", blue = "PlateElvenTitleBlue", text = "THE SHRINE OF MEL'THANDRIS", letters = {
        { 0.00000, 0.00000, 0.12500, 0.25000, 0.23258, 0.62938, 0.12500, 0.12500 },
        { 0.12500, 0.00000, 0.25000, 0.25000, 0.19855, 0.58736, 0.12500, 0.12500 },
        { 0.25000, 0.00000, 0.37500, 0.25000, 0.17374, 0.53989, 0.12500, 0.12500 },
        { 0.37500, 0.00000, 0.50000, 0.25000, 0.15596, 0.43022, 0.12500, 0.12500 },
        { 0.50000, 0.00000, 0.62500, 0.25000, 0.16475, 0.37777, 0.12500, 0.12500 },
        { 0.62500, 0.00000, 0.75000, 0.25000, 0.18566, 0.32538, 0.12500, 0.12500 },
        { 0.75000, 0.00000, 0.87500, 0.25000, 0.20895, 0.28892, 0.12500, 0.12500 },
        { 0.87500, 0.00000, 1.00000, 0.25000, 0.24035, 0.25401, 0.12500, 0.12500 },
        { 0.00000, 0.25000, 0.12500, 0.50000, 0.28291, 0.22084, 0.12500, 0.12500 },
        { 0.12500, 0.25000, 0.25000, 0.50000, 0.39167, 0.17746, 0.12500, 0.12500 },
        { 0.25000, 0.25000, 0.37500, 0.50000, 0.44233, 0.17169, 0.12500, 0.12500 },
        { 0.37500, 0.25000, 0.50000, 0.50000, 0.56348, 0.19084, 0.12500, 0.12500 },
        { 0.50000, 0.25000, 0.62500, 0.50000, 0.61694, 0.21638, 0.12500, 0.12500 },
        { 0.62500, 0.25000, 0.75000, 0.50000, 0.65411, 0.24288, 0.12500, 0.12500 },
        { 0.75000, 0.25000, 0.87500, 0.50000, 0.67846, 0.26580, 0.12500, 0.12500 },
        { 0.87500, 0.25000, 1.00000, 0.50000, 0.70107, 0.29299, 0.12500, 0.12500 },
        { 0.00000, 0.50000, 0.12500, 0.75000, 0.72835, 0.33961, 0.12500, 0.12500 },
        { 0.12500, 0.50000, 0.25000, 0.75000, 0.74629, 0.39448, 0.12500, 0.12500 },
        { 0.25000, 0.50000, 0.37500, 0.75000, 0.75141, 0.45213, 0.12500, 0.12500 },
        { 0.37500, 0.50000, 0.50000, 0.75000, 0.74280, 0.51122, 0.12500, 0.12500 },
        { 0.50000, 0.50000, 0.62500, 0.75000, 0.72258, 0.56325, 0.12500, 0.12500 },
        { 0.62500, 0.50000, 0.75000, 0.75000, 0.69975, 0.59981, 0.12500, 0.12500 },
        { 0.75000, 0.50000, 0.87500, 0.75000, 0.67382, 0.62999, 0.12500, 0.12500 }
    } },
}
DWE.ringFX = { letters = {}, count = 0 }
function DWE.HideRingTitle()
    local R = DWE.ringFX
    for _, L in ipairs(R.letters) do L.ink:Hide(); L.ink2:Hide(); L.blue:Hide(); L.lit:Hide() end
    for _, L in ipairs(R.imgLetters or {}) do L.ink:Hide(); L.blue:Hide() end
    R.count = 0
end
function DWE.PlaceRingTitle(title, plate, outer, padL, padT, hidden)
    local R = DWE.ringFX
    local g = plate.ring
    if not g then return end
    -- Titre en image quand il y en a un pour ce texte (sinon : lettres du jeu, tournees).
    local img
    for k, v in pairs(DWE.RING_TITLE_IMG) do
        if DWE.PLATES[k] == plate and v.text == ((string.utf8upper and string.utf8upper(title)) or title:upper()) then img = v end
    end
    if img then
        local W, H = noteBg:GetWidth() or outer, noteBg:GetHeight() or outer
        for _, L in ipairs(R.letters) do L.ink:Hide(); L.ink2:Hide(); L.blue:Hide(); L.lit:Hide() end
        R.imgLetters = R.imgLetters or {}
        for i, c in ipairs(img.letters) do
            local L = R.imgLetters[i]
            if not L then
                L = { ink = textBox:CreateTexture(nil, "OVERLAY", nil, 2), blue = textBox:CreateTexture(nil, "OVERLAY", nil, 3) }
                L.ink2, L.lit = L.ink, L.ink   -- (memes champs que les lettres en texte)
                R.imgLetters[i] = L
            end
            for _, t in ipairs({ L.ink, L.blue }) do
                t:SetTexture(ADDON_PATH .. (t == L.ink and img.tex or img.blue) .. ".png")
                t:SetTexCoord(c[1], c[3], c[2], c[4])
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", noteBg, "TOPLEFT", c[5] * W, -c[6] * H)
                t:SetSize(c[7] * W, c[8] * H)
            end
            if not (DWE.runeFX and DWE.runeFX.active) then
                L.ink:SetAlpha(hidden and 0 or 1)
                L.blue:SetAlpha(0)
            end
            L.ink:Show(); L.blue:Show()
        end
        for i = #img.letters + 1, #R.imgLetters do R.imgLetters[i].ink:Hide(); R.imgLetters[i].blue:Hide() end
        R.active = R.imgLetters
        R.count = #img.letters
        return
    end
    if R.imgLetters then for _, L in ipairs(R.imgLetters) do L.ink:Hide(); L.blue:Hide() end end
    R.active = R.letters
    for _, L in ipairs(R.letters) do L.ink2:SetAlpha(0); L.lit:SetAlpha(0) end
    -- (tout en capitales : la police gravee met les minuscules en petites capitales, ce qui
    -- donnait un "is" plus petit a la fin)
    title = (string.utf8upper and string.utf8upper(title)) or title:upper()
    local chars = {}
    for ch in title:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
    -- (police du texte de la stele, en capitales espacees : la police gravee des titres,
    -- tres ornee, devenait illisible une fois courbee, vu le 28/11)
    local font = (NOTE.noteText:GetFont()) or "Fonts\\FRIZQT__.TTF"
    local size = math.max(11, math.floor(outer * 0.066 + 0.5))
    local m = NOTE.measure
    pcall(m.SetFont, m, font, size, "")
    -- Centre de chaque lettre mesure sur le debut du titre (espaces et approches compris) : un
    -- espacement regulier, comme si le titre etait ecrit d'un trait puis courbe.
    local function W(t)
        m:SetWidth(0); m:SetText(t)
        local ok, w = pcall(m.GetUnboundedStringWidth or m.GetStringWidth, m)
        return ok and w or 0
    end
    -- Lettres espacees, comme gravees une a une (chacune mesuree seule, puis un ecart fixe).
    -- (lettres d'un mot proches, mots bien separes)
    local TRACK = size * 0.14
    local cw = {}
    for i, ch in ipairs(chars) do cw[i] = (ch == " ") and size * 0.85 or W(ch) end
    local function Lay(track)
        local c, x = {}, 0
        for i = 1, #chars do
            c[i] = x + cw[i] / 2
            x = x + cw[i] + (i < #chars and track or 0)
        end
        return c, x
    end
    local centers, total = Lay(TRACK)
    -- (pas plus de 200 degres de l'anneau : le titre reste en haut, lisible d'un coup d'oeil)
    local rMid = outer * (g.a + g.b) / 2
    local maxLen = rMid * math.rad(200)
    if total > maxLen then
        local k = maxLen / total
        size = math.max(8, math.floor(size * k + 0.5))
        pcall(m.SetFont, m, font, size, "")
        for i, ch in ipairs(chars) do cw[i] = (ch == " ") and size * 0.85 or W(ch) end
        TRACK = size * 0.14
        centers, total = Lay(TRACK)
    end
    m:SetText("")
    local a, b = outer * g.a, outer * g.b
    local cx, cy = -padL + outer * g.cx, padT - outer * g.cy
    -- La bande est une ellipse (la pierre est vue un peu ecrasee) : chaque lettre est placee a
    -- sa vraie distance le long de l'ellipse, depuis le haut, et tournee selon sa tangente.
    local STEP = 0.002
    local function Arc(t0, dist, dir)
        local t, d = t0, 0
        while d < dist and math.abs(t - t0) < math.pi do
            local t2 = t + dir * STEP
            d = d + math.sqrt((a * (math.cos(t2) - math.cos(t))) ^ 2 + (b * (math.sin(t2) - math.sin(t))) ^ 2)
            t = t2
        end
        return t
    end
    local hc = plate.hdr or { 0.1, 0.1, 0.1 }
    local blue = plate.glowColor or { 0.6, 0.8, 1 }
    for i, ch in ipairs(chars) do
        local L = R.letters[i]
        if not L then
            L = { ink = textBox:CreateFontString(nil, "OVERLAY", nil, 2), blue = textBox:CreateFontString(nil, "ARTWORK"),
                lit = textBox:CreateFontString(nil, "OVERLAY", nil, 1), ink2 = textBox:CreateFontString(nil, "OVERLAY", nil, 3) }
            R.letters[i] = L
        end
        local off = centers[i] - total / 2
        local th = Arc(math.pi / 2, math.abs(off), off >= 0 and -1 or 1)
        local x, y = cx + a * math.cos(th), cy + b * math.sin(th)
        -- (sens de lecture : de gauche a droite le long du haut de l'ellipse)
        local rot = math.atan2(-b * math.cos(th), a * math.sin(th))
        -- (encre posee deux fois : une lettre tournee sort plus fine et plus grise que le texte
        -- droit du centre ; deux couches lui rendent son noir plein)
        for _, f in ipairs({ L.ink, L.ink2, L.blue, L.lit }) do
            pcall(f.SetFont, f, font, size, "")
            f:SetText(ch)
            f:ClearAllPoints()
            f:SetPoint("CENTER", textBox, "TOPLEFT", math.floor(x + 0.5), math.floor(y + 0.5))
            if f.SetRotation then pcall(f.SetRotation, f, rot) end
            f:SetShadowOffset(0, 0)
            f:SetShadowColor(0, 0, 0, 0)
        end
        -- (exactement la gravure du texte du centre : sa couleur, son ombre, son decalage)
        local okS, sr, sg, sb, sa = pcall(NOTE.noteText.GetShadowColor, NOTE.noteText)
        local okO, ox, oy = pcall(NOTE.noteText.GetShadowOffset, NOTE.noteText)
        if okS and sr then L.ink:SetShadowColor(sr, sg, sb, sa) end
        if okO and ox then L.ink:SetShadowOffset(ox, oy) end
        L.litA = 0
        -- (meme encre que le texte du centre)
        local tr, tg, tb = NOTE.noteText:GetTextColor()
        if type(tr) == "number" then L.ink:SetTextColor(tr, tg, tb) else L.ink:SetTextColor(hc[1], hc[2], hc[3]) end
        L.ink2:SetTextColor(L.ink:GetTextColor())
        L.ink2:SetAlpha(0); L.lit:SetAlpha(0)
        L.blue:SetTextColor(blue[1], blue[2], blue[3])
        if not (DWE.runeFX and DWE.runeFX.active) then
            L.ink:SetAlpha(hidden and 0 or 1)
            L.ink2:SetAlpha(0)
            L.lit:SetAlpha(0)
            L.blue:SetAlpha(0)
        end
        L.ink:Show(); L.ink2:Show(); L.blue:Show(); L.lit:Show()
    end
    for i = #chars + 1, #R.letters do R.letters[i].ink:Hide(); R.letters[i].ink2:Hide(); R.letters[i].blue:Hide(); R.letters[i].lit:Hide() end
    R.count = #chars
end

-- "Traduire" sur une stele a runes : les runes s'illuminent (couleur de la stele) et s'effacent,
-- puis le texte s'ecrit petit a petit, d'abord lumineux, et refroidit dans sa couleur gravee
-- (environ 1,5 s, un son du jeu). Un clic termine tout de suite ; rien si l'animation des pages
-- est coupee dans les options.
DWE.runeFX = { RISE = 0.5, FADE = 0.45, HEAD = 0.95, WRITE = 1.0, SPAN = 1.6, COOLT = 1.1, SIG = 2.6, END = 3.95, SB = 2.0 }
-- Son de "Traduire" (choisi par Nearyn le 28/11 ; /storytale runesound pour en essayer d'autres).
DWE.RUNE_SOUND = 254764
do
    local fx = DWE.runeFX
    -- (stele en deux temps : sous les runes, la pierre avec seulement les runes du centre)
    fx.center = textBox:CreateTexture(nil, "BACKGROUND", nil, -6)
    fx.center:SetAllPoints(noteBg)
    fx.center:Hide()
    fx.runes = textBox:CreateTexture(nil, "BACKGROUND", nil, -5)
    fx.runes:SetAllPoints(noteBg)
    fx.runes:Hide()
    fx.tint = textBox:CreateTexture(nil, "BACKGROUND", nil, -4)
    fx.tint:SetAllPoints(noteBg)
    fx.tint:Hide()
    fx.shine = textBox:CreateTexture(nil, "BACKGROUND", nil, -3)
    fx.shine:SetAllPoints(noteBg)
    fx.shine:SetBlendMode("ADD")
    fx.shine:Hide()
    -- Ecriture comme dans les bulles de Storytale : chaque ligne est devoilee par un cadre qui
    -- s'elargit (bord adouci par quelques bandes de plus en plus transparentes), d'abord en bleu ;
    -- la meme ligne dans sa couleur gravee apparait ensuite par-dessus en fondu.
    fx.lines = {}
    fx.BANDS, fx.BAND_W = 5, 6
    fx.driver = CreateFrame("Frame", nil, textBox)
    fx.driver:Hide()
    local function Ease(x) x = math.max(0, math.min(1, x)) return x * x * (3 - 2 * x) end
    local function Len(t) return (strlenutf8 and strlenutf8(t)) or #t end
    local function NewFS(parent, layer)
        local f = parent:CreateFontString(nil, layer or "OVERLAY")
        f:SetFontObject(questFontObj)
        f:SetJustifyH("CENTER")
        f:SetWordWrap(false)
        return f
    end
    -- Une ligne : son cadre principal + ses bandes (copies bleues), et sa copie gravee.
    local function Line(i)
        local L = fx.lines[i]
        if L then return L end
        L = { clips = {} }
        for b = 0, fx.BANDS do
            local c = CreateFrame("Frame", nil, NOTE.noteChild)
            c:SetClipsChildren(true)
            c.fs = NewFS(c, "ARTWORK")
            c:Hide()
            L.clips[b] = c
        end
        L.ink = NewFS(NOTE.noteChild, "OVERLAY")
        L.ink:Hide()
        fx.lines[i] = L
        return L
    end
    local function HideLines()
        for _, L in ipairs(fx.lines) do
            for b = 0, fx.BANDS do L.clips[b]:Hide() end
            L.ink:Hide()
        end
    end
    -- Le texte coupe en lignes comme le jeu le fait (meme police, meme largeur).
    local function Wrap(body, width)
        local m = NOTE.measure
        local font, size, flags = NOTE.noteText:GetFont()
        if font then pcall(m.SetFont, m, font, size, flags or "") end
        local function W(t) m:SetWidth(0); m:SetText(t); local ok, w = pcall(m.GetStringWidth, m); return ok and w or 0 end
        local out = {}
        for para in (body .. "\n"):gmatch("(.-)\n") do
            local line = ""
            for word in para:gmatch("%S+") do
                local cand = line == "" and word or (line .. " " .. word)
                if line ~= "" and W(cand) > width - 1 then
                    out[#out + 1] = line
                    line = word
                else
                    line = cand
                end
            end
            out[#out + 1] = line
        end
        local lw = {}
        for i, l in ipairs(out) do lw[i] = W(l) end
        m:SetText("")
        return out, lw
    end
    local function Mix(a, b, k) return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k end
    -- Fin : les lignes ecrites RESTENT le texte affiche (le vrai texte, juste en dessous, reste
    -- invisible pour Spoken) : rien n'est remplace, rien ne bouge. Effacees des que la stele
    -- change (Original, autre texte, autre largeur, fermeture).
    function fx.ClearKept()
        if fx.kept then
            fx.kept = nil
            HideLines()
            NOTE.noteText:SetAlpha(1)
        end
    end
    function fx.Stop(keep)
        fx.driver:SetScript("OnUpdate", nil)
        fx.driver:Hide()
        fx.runes:Hide(); fx.tint:Hide(); fx.shine:Hide(); fx.center:Hide()
        local wasActive = fx.active
        -- (Spoken lit la stele : le vrai texte revient, pour qu'il y surligne les mots)
        if keep and wasActive and not DWE.plateAuto and (fx.nlines or 0) > 0 then
            for i = 1, fx.nlines do
                local L = fx.lines[i]
                for b = 0, fx.BANDS do L.clips[b]:Hide() end
                L.ink:SetAlpha(1); L.ink:Show()
            end
            fx.kept = { text = NOTE.noteText:GetText(), w = NOTE.noteText:GetWidth() }
        else
            fx.kept = nil
            HideLines()
        end
        if wasActive then
            fx.active = nil
            local R = DWE.ringFX
            local LS = R.active or R.letters
            for i = 1, R.count do local L = LS[i]; L.ink:SetAlpha(1); L.blue:SetAlpha(0) end
            if fx.hdrC then textHeader:SetTextColor(fx.hdrC[1], fx.hdrC[2], fx.hdrC[3]) end
            if fx.sigC then NOTE.noteSig:SetTextColor(fx.sigC[1], fx.sigC[2], fx.sigC[3]); NOTE.noteOrn:SetVertexColor(fx.sigC[1], fx.sigC[2], fx.sigC[3], 1) end
            for _, f in ipairs({ textHeader, NOTE.noteText, NOTE.noteHi, NOTE.noteSig, NOTE.noteOrn }) do f:SetAlpha(1) end
            if fx.kept then NOTE.noteText:SetAlpha(0) end
        end
    end
    function DWE.RuneTranslateFX()
        local m = DWE.PlateMaterial and DWE.PlateMaterial()
        local pl = m and DWE.PLATES[m]
        if not (pl and pl.runes and pl.glow) or DialogueWheelE_BookTurnFX == false then return end
        local c = pl.glowColor or { 0.6, 0.8, 1 }
        -- En deux temps si l'en-tete est grave sur l'anneau : d'abord les runes de l'anneau
        -- deviennent l'en-tete, puis celles du centre deviennent le texte.
        local R = DWE.ringFX
        fx.two = R.count > 0 and pl.center and pl.ringGlow and true or nil
        fx.T0 = fx.two and fx.SB or 0
        fx.glowTex, fx.ringTex = ADDON_PATH .. pl.glow .. ".png", pl.ringGlow and (ADDON_PATH .. pl.ringGlow .. ".png")
        fx.runes:SetTexture(ADDON_PATH .. pl.runes .. ".png")
        local first = fx.two and fx.ringTex or fx.glowTex
        fx.tint:SetTexture(first)
        fx.tint:SetVertexColor(c[1], c[2], c[3], 1)
        fx.shine:SetTexture(first)
        fx.shine:SetVertexColor(c[1], c[2], c[3], 1)
        fx.stage = 1
        if fx.two then
            fx.center:SetTexture(ADDON_PATH .. pl.center .. ".png")
            fx.center:SetAlpha(1); fx.center:Show()
            local LS = R.active or R.letters
            for i = 1, R.count do LS[i].ink:SetAlpha(0); LS[i].blue:SetAlpha(0) end
            fx.ringN = R.count
        end
        -- (couleurs d'arrivee : celles que la mise en page vient de donner)
        local function Col(f)
            local r, g, b = f:GetTextColor()
            return (type(r) == "number" and g and b) and { r, g, b } or nil
        end
        fx.hdrC = Col(textHeader)
        fx.sigC = NOTE.noteSig:IsShown() and Col(NOTE.noteSig) or nil
        local ink = pl.inkColor or c
        fx.t, fx.active, fx.color = 0, true, ink
        fx.runes:SetAlpha(1); fx.tint:SetAlpha(0); fx.shine:SetAlpha(0)
        fx.runes:Show(); fx.tint:Show(); fx.shine:Show()
        -- Lignes a ecrire, et ou commence chacune dans le temps (vitesse constante en pixels).
        fx.kept = nil
        HideLines()
        local body = NOTE.noteText:GetText() or ""
        local width = NOTE.noteText:GetWidth() or 300
        local font, size, flags = NOTE.noteText:GetFont()
        local lines, lw = Wrap(body, width)
        -- Le vrai texte prend les memes retours a la ligne que les lignes ecrites : quand il
        -- revient a la fin (Spoken lit), aucun mot ne change de ligne.
        if #lines > 0 and not body:find("|", 1, true) then NOTE.noteText:SetText(table.concat(lines, "\n")) end
        local m = NOTE.measure
        if font then pcall(m.SetFont, m, font, size, flags or "") end
        m:SetWidth(0); m:SetText("A"); local h1 = TextHeight(m, 14)
        m:SetText("A\nA"); local h2 = TextHeight(m, 30); m:SetText("")
        local lh = (h2 - h1 > 4) and (h2 - h1) or (h1 + 5)
        -- (pas des lignes mesure sur le vrai texte : les copies tombent pile sur ses lignes, rien
        -- ne bouge quand il les remplace a la fin)
        local nl = 0
        for _ in (body .. "\n"):gmatch("(.-)\n") do nl = nl + 1 end
        local realH = TextHeight(NOTE.noteText, 0)
        if #lines > 1 and realH > h1 then lh = (realH - h1) / (#lines - 1) end
        local total = 0
        for i = 1, #lines do total = total + lw[i] + 40 end
        fx.speed = math.max(1, total / fx.SPAN)
        fx.plan = {}
        local tc = { NOTE.noteText:GetTextColor() }
        local okS, sr, sg, sb, sa = pcall(NOTE.noteText.GetShadowColor, NOTE.noteText)
        local okO, ox, oy = pcall(NOTE.noteText.GetShadowOffset, NOTE.noteText)
        local start = 0
        for i, text in ipairs(lines) do
            local L = Line(i)
            local x0 = (width - lw[i]) / 2
            local y = -(i - 1) * lh
            for b = 0, fx.BANDS do
                local cl = L.clips[b]
                if font then pcall(cl.fs.SetFont, cl.fs, font, size, flags or "") end
                cl.fs:SetWidth(width + 40)
                cl.fs:SetText(text)
                cl.fs:SetTextColor(ink[1], ink[2], ink[3], 1)
                cl.fs:SetShadowOffset(0, 0)
                cl:SetHeight(lh + 4)
                cl:SetAlpha(b == 0 and 1 or (1 - b / (fx.BANDS + 1)))
            end
            if font then pcall(L.ink.SetFont, L.ink, font, size, flags or "") end
            L.ink:SetWidth(width + 40)
            L.ink:SetText(text)
            if tc[1] then L.ink:SetTextColor(tc[1], tc[2], tc[3]) end
            if okS and sr then L.ink:SetShadowColor(sr, sg, sb, sa) end
            if okO and ox then L.ink:SetShadowOffset(ox, oy) end
            L.ink:ClearAllPoints()
            L.ink:SetPoint("TOPLEFT", NOTE.noteChild, "TOPLEFT", -20, y)
            L.ink:SetAlpha(0)
            L.ink:Show()
            fx.plan[i] = { x0 = x0, y = y, w = lw[i], t0 = start / fx.speed, t1 = (start + lw[i]) / fx.speed }
            start = start + lw[i] + 40
        end
        fx.nlines = #lines
        NOTE.noteText:SetAlpha(0)
        for _, f in ipairs({ textHeader, NOTE.noteHi, NOTE.noteSig, NOTE.noteOrn }) do f:SetAlpha(0) end
        -- (son de la stele ; /storytale runesound en essaie un autre jusqu'au /reload)
        local snd = DWE.RUNE_SOUND or pl.sound
        if snd and PlaySound then pcall(PlaySound, snd) end
        fx.driver:Show()
        fx.driver:SetScript("OnUpdate", function(_, elapsed)
            fx.t = fx.t + (elapsed or 0)
            local t = fx.t
            if fx.two then
                -- 0. l'anneau : ses runes s'allument, s'effacent, l'en-tete s'ecrit lettre a lettre
                local ra = Ease(t / fx.RISE)
                local fa = Ease((t - fx.RISE) / fx.FADE)
                local R = DWE.ringFX
                local per = 0.9 / math.max(1, fx.ringN)
                for i = 1, fx.ringN do
                    local L = (R.active or R.letters)[i]
                    local ti = fx.RISE + fx.FADE * 0.7 + (i - 1) * per
                    local cool = Ease((t - ti - 0.25) / 0.6)
                    L.blue:SetAlpha(Ease((t - ti) / 0.15) * (1 - cool))
                    L.ink:SetAlpha(cool)

                end
                if t < fx.T0 then
                    local glow = ra * (1 - fa)
                    fx.tint:SetAlpha(0.9 * glow)
                    fx.shine:SetAlpha(0.55 * glow)
                    fx.runes:SetAlpha(1 - fa)
                elseif fx.stage == 1 then
                    -- (puis le centre : sa lueur, et ses runes qui laissent la pierre nue)
                    fx.stage = 2
                    fx.runes:SetAlpha(0)
                    fx.tint:SetTexture(fx.glowTex); fx.shine:SetTexture(fx.glowTex)
                end
                t = t - fx.T0
            end
            local over = fx.two and fx.center or fx.runes
            -- 1. les runes s'allument, puis s'effacent
            local rise = Ease(t / fx.RISE)
            local fade = Ease((t - fx.RISE) / fx.FADE)
            local glow = rise * (1 - fade)
            if t >= 0 then
                fx.tint:SetAlpha(0.9 * glow)
                fx.shine:SetAlpha(0.55 * glow)
                over:SetAlpha(1 - fade)
            end
            -- 2. le titre apparait, lumineux, puis prend sa couleur
            local h = Ease((t - fx.HEAD) / 0.35)
            textHeader:SetAlpha(h)
            if fx.hdrC then textHeader:SetTextColor(Mix(fx.color, fx.hdrC, Ease((t - fx.HEAD - 0.2) / 0.45))) end
            -- 3. le texte s'ecrit ligne apres ligne, en bleu, puis chaque ligne prend sa couleur
            -- gravee en fondu
            local tw = t - fx.WRITE
            for i = 1, fx.nlines or 0 do
                local P, L = fx.plan[i], fx.lines[i]
                local k = (tw - P.t0) / math.max(0.01, P.t1 - P.t0)
                local rev = math.max(0, math.min(1, k)) * (P.w + fx.BANDS * fx.BAND_W)
                for b = 0, fx.BANDS do
                    local cl = L.clips[b]
                    local wv = rev - b * fx.BAND_W
                    if tw > P.t0 and wv > 0 then
                        cl:ClearAllPoints()
                        cl:SetPoint("TOPLEFT", NOTE.noteChild, "TOPLEFT", P.x0, P.y + 2)
                        cl:SetWidth(wv)
                        cl.fs:ClearAllPoints()
                        cl.fs:SetPoint("TOPLEFT", cl, "TOPLEFT", -P.x0 - 20, -2)
                        cl:Show()
                    else
                        cl:Hide()
                    end
                end
                -- (la lueur de la ligne s'eteint doucement pendant que sa couleur gravee apparait :
                -- le bleu est au-dessus, il doit donc s'estomper lui-meme)
                local cool = Ease((tw - P.t1 - 0.15) / fx.COOLT)
                L.ink:SetAlpha(cool)
                for b = 0, fx.BANDS do
                    local base = (b == 0) and 1 or (1 - b / (fx.BANDS + 1))
                    L.clips[b]:SetAlpha(base * (1 - cool))
                end
            end
            NOTE.noteHi:SetAlpha(Ease((t - fx.WRITE - fx.SPAN - 0.15) / fx.COOLT))
            -- 4. la signature et son losange, en dernier
            local s = Ease((t - fx.SIG) / 0.3)
            NOTE.noteSig:SetAlpha(s)
            NOTE.noteOrn:SetAlpha(s)
            if fx.sigC then
                local r, g, b = Mix(fx.color, fx.sigC, Ease((t - fx.SIG - 0.1) / 0.3))
                NOTE.noteSig:SetTextColor(r, g, b)
                -- (sur une texture, l'alpha de SetVertexColor EST son alpha : 1 ici la montrait
                -- des le debut, par-dessus les runes)
                NOTE.noteOrn:SetVertexColor(r, g, b, s)
            end
            if t >= fx.END or not textBox:IsShown() then fx.Stop(textBox:IsShown()) end
        end)
    end
    textBox:HookScript("OnHide", function() fx.Stop(false) end)
    textBox:HookScript("OnMouseDown", function() if fx.active then fx.Stop(true) end end)
end

-- Sous-pages du livre. Decoupe `raw` en doubles pages (colonne gauche, colonne droite) qui
-- tiennent a la taille de police `fsz`. Garde la sous-page courante tant que la page ne change pas.
DWE.bookSub = { key = nil, spreads = {}, index = 1 }
function DWE.BookSubTokens(raw)
    local t = {}
    if DWE.IS_CJK then
        for ch in raw:gmatch("[%z\1-\127\194-\244][\128-\191]*") do t[#t + 1] = ch end
    else
        local pos = 1
        local lead = raw:match("^%s*")
        if lead ~= "" then pos = #lead + 1 end
        for w, sp in raw:gmatch("(%S+)(%s*)", pos) do t[#t + 1] = w .. sp end
    end
    return t
end
-- Combien de morceaux (a partir de `from`) tiennent dans `fs` sur `maxH` de haut.
function DWE.BookSubFit(fs, toks, from, maxH)
    local function H(n)
        fs:SetText((table.concat(toks, "", from, from + n - 1):gsub("%s+$", "")))
        return TextHeight(fs, 0)
    end
    local left = #toks - from + 1
    if left <= 0 then return 0 end
    local hAll = H(left)
    if hAll <= maxH then return left end
    -- Point de depart estime d'apres la hauteur du tout, puis on encadre par pas qui doublent :
    -- bien moins de mesures sur une tres longue page (chaque mesure remet tout le texte en page).
    local guess = math.max(1, math.min(left - 1, math.floor(left * maxH / math.max(hAll, 1))))
    local lo, hi
    if H(guess) <= maxH then
        lo, hi = guess, nil
        local step = math.max(1, math.floor(guess / 16))
        while not hi do
            local t = lo + step
            if t >= left then hi = left
            elseif H(t) <= maxH then lo, step = t, step * 2
            else hi = t end
        end
    else
        hi, lo = guess, nil
        local step = math.max(1, math.floor(guess / 16))
        while not lo do
            local t = hi - step
            if t <= 0 then lo = 0
            elseif H(t) <= maxH then lo = t
            else hi, step = t, step * 2 end
        end
    end
    while hi - lo > 1 do
        local mid = math.floor((lo + hi) / 2)
        if H(mid) <= maxH then lo = mid else hi = mid end
    end
    return math.max(1, lo)
end
function DWE.BookSubPaginate(raw, fsz, header)
    local st = DWE.bookSub
    -- Le numero de page est sous la page de droite : celle-ci garde sa place libre (hauteur
    -- mesuree du numero, elle suit la taille de police), pour qu'aucune ligne ne le chevauche.
    local oldNum = bookPageNum:GetText()
    bookPageNum:SetText("1 / 4  · a")
    local numH = math.floor(TextHeight(bookPageNum, 16) + 0.5)
    bookPageNum:SetText(oldNum or "")
    local key = raw .. "\0" .. fsz .. "\0" .. header .. "\0" .. tostring((textBody:GetFont())) .. "\0" .. tostring(BOOK_COL) .. "\0" .. numH
    if st.key == key then return st end
    local samePage = st.raw == raw
    st.key, st.raw = key, raw
    local perf = DWE.perf
    local t0 = perf and perf.on and debugprofilestop and debugprofilestop()
    -- Pages deja decoupees (aller-retour entre pages d'un long livre) : pas de nouveau calcul.
    st.cache = st.cache or {}
    local cached = st.cache[key]
    local maxH = BOOK_TEXT_H + 24
    local maxR = maxH - numH - 4
    if cached then
        st.spreads = cached
    else
    -- Tient en une double page : le partage habituel en deux moities.
    local l, r = SplitHalf(raw)
    textBody:SetText(l)
    textBody2:SetText(r)
    local hHead = TextHeight(textHeader, 20) + 10
    -- Coupe au milieu d'une phrase (page sans fin de phrase ou couper) : si toute la page tient
    -- dans la colonne de gauche, elle y reste en entier (la droite blanche, fin de chapitre).
    local midSentence = r ~= "" and not l:match("[%.!?;:][%s\"'\194\187\226\128\157%)]*$")
    if midSentence then
        textBody:SetText(raw)
        if hHead + TextHeight(textBody, 0) <= maxH then l, r = raw, "" end
        textBody:SetText(l)
        textBody2:SetText(r)
    end
    if hHead + TextHeight(textBody, 0) <= maxH and TextHeight(textBody2, 0) <= maxR then
        st.spreads = { { l, r } }
    else
        local toks = DWE.BookSubTokens(raw)
        -- Decoupe en doubles pages, chaque colonne remplie jusqu'a f de sa hauteur.
        local function Cut(f)
            local out = {}
            local i, guard = 1, 0
            while i <= #toks and guard < 60 do
                guard = guard + 1
                local first = #out == 0
                local nl = DWE.BookSubFit(textBody, toks, i, (maxH - (first and hHead or 0)) * f)
                local lt = table.concat(toks, "", i, i + nl - 1):gsub("%s+$", "")
                i = i + nl
                local nr = DWE.BookSubFit(textBody2, toks, i, maxR * f)
                local rt = nr > 0 and table.concat(toks, "", i, i + nr - 1):gsub("%s+$", "") or ""
                i = i + nr
                out[#out + 1] = { lt, rt }
            end
            return out
        end
        st.spreads = Cut(1)
        -- Plusieurs doubles pages : le texte y est reparti a parts egales (pas une derniere
        -- double page avec une ligne seule) ; meme nombre de doubles pages, colonnes moins pleines.
        local n = #st.spreads
        if n > 1 then
            local lo, hi, best = 0.3, 1, nil
            for _ = 1, 8 do
                local mid = (lo + hi) / 2
                local try = Cut(mid)
                if #try <= n then best, hi = try, mid else lo = mid end
            end
            if best then st.spreads = best end
        end
        if #st.spreads == 0 then st.spreads = { { l, r } } end
    end
    st.cacheN = (st.cacheN or 0) + 1
    if st.cacheN > 12 then st.cache, st.cacheN = {}, 1 end
    st.cache[key] = st.spreads
    end
    if t0 then
        local dt = debugprofilestop() - t0
        perf.t.bookPaginate = (perf.t.bookPaginate or 0) + dt
        perf.n.bookPaginate = (perf.n.bookPaginate or 0) + 1
        perf.mx = perf.mx or {}
        if dt > (perf.mx.bookPaginate or 0) then perf.mx.bookPaginate = dt end
    end
    if st.wantLast then
        st.index, st.wantLast = #st.spreads, nil
    elseif not samePage then
        st.index = 1
    end
    st.index = math.max(1, math.min(st.index, #st.spreads))
    -- Le nombre de sous-pages decide des boutons Precedente / Suivante.
    if st.lastN ~= #st.spreads then
        st.lastN = #st.spreads
        if DWE.OnBookSubChanged and C_Timer and C_Timer.After then C_Timer.After(0, DWE.OnBookSubChanged) end
    end
    return st
end
-- Bouton Suivante / Precedente : d'abord les sous-pages. Renvoie vrai si on a tourne.
function DWE.BookSubStep(dir)
    local st = DWE.bookSub
    if not (DWE.bookMode and textBox.dweBook == true) then return false end
    local n = #st.spreads
    local to = st.index + dir
    if to < 1 or to > n then return false end
    st.index = to
    DWE.UpdateTextPanelVisuals()
    return true
end
function DWE.BookSubCan(dir)
    local st = DWE.bookSub
    if not (DWE.bookMode and textBox.dweBook == true) then return false end
    local to = st.index + dir
    return to >= 1 and to <= #st.spreads
end
-- Page precedente du jeu : on arrive sur sa derniere sous-page.
function DWE.BookSubWantLast()
    DWE.bookSub.wantLast = true
end

-- Page tournee (livre ouvert) : le bruit de page du jeu et une page qui se replie vers la
-- reliure puis se deplie de l'autre cote (WoW ne courbe pas une page en 3D : on l'ecrase en
-- largeur, avec une ombre qui fonce en approchant de la reliure).
DWE.bookFlip = CreateFrame("Frame", nil, textBox)
DWE.bookFlip:SetAllPoints(textBox)
DWE.bookFlip:Hide()
do
    local F = DWE.bookFlip
    local S = BOOK_W / 1024 -- echelle de l'image du livre
    -- Papier des pages dans BookSpread.png (pixels) : gauche, droite, haut, bas.
    -- (le haut part au-dessus du papier : BookSheet.png ne garde que les pages, la feuille reprend
    -- ainsi la forme irreguliere de leur bord ; PAPER_TOP = le haut du papier plein, pour l'ombre)
    local LEFT_PAGE = { 120, 512, 28, 490 }
    local RIGHT_PAGE = { 516, 930, 28, 490 }
    local PAPER_TOP = 40
    local DUR = 0.36
    -- La feuille : un cadre qui coupe ce qui depasse, avec le papier de la page et une copie de
    -- son texte, places comme les vrais. En se soulevant, elle emporte l'ancien texte (qui
    -- s'efface quand elle se dresse) ; en se posant, elle reste vierge, et la page qu'elle couvre
    -- montre son nouveau texte une fois posee (comme le carnet d'estampages).
    local sheet = CreateFrame("Frame", nil, F)
    if sheet.SetClipsChildren then sheet:SetClipsChildren(true) end
    local tex = sheet:CreateTexture(nil, "BACKGROUND")
    tex:SetTexture(ADDON_PATH .. "BookSheet.png")
    local copies = {}
    for _, src in ipairs({ textHeader, textBody, textBody2, bookPageNum }) do
        copies[src] = sheet:CreateFontString(nil, "OVERLAY")
    end
    local shade = sheet:CreateTexture(nil, "ARTWORK")
    shade:SetAllPoints(sheet)
    shade:SetTexture(ADDON_PATH .. "BookSheet.png") -- (assombrit la feuille seule, pas le vide au-dessus)
    shade:SetVertexColor(0.12, 0.08, 0.04, 1)
    -- Ombre de la feuille soulevee sur la page en dessous.
    local shadow = F:CreateTexture(nil, "OVERLAY", nil, 5)
    shadow:SetTexture("Interface\\Buttons\\WHITE8X8")
    shadow:Hide()
    local function ShadowFade(rightSide, a)
        if shadow.SetGradient and CreateColor then
            local dark, clear = CreateColor(0, 0, 0, a), CreateColor(0, 0, 0, 0)
            if pcall(shadow.SetGradient, shadow, "HORIZONTAL", rightSide and dark or clear, rightSide and clear or dark) then return end
        end
        shadow:SetVertexColor(0, 0, 0, a * 0.5)
    end
    local function Copy(src, text)
        local c = copies[src]
        local font, size, flags = src:GetFont()
        if font then pcall(c.SetFont, c, font, size, flags or "") end
        local r, g, b = src:GetTextColor()
        c:SetTextColor(r or 0, g or 0, b or 0)
        local sr, sg, sb, sa = src:GetShadowColor()
        c:SetShadowColor(sr or 0, sg or 0, sb or 0, sa or 0)
        c:SetShadowOffset(src:GetShadowOffset())
        c:SetJustifyH(src:GetJustifyH() or "LEFT")
        c:SetJustifyV(src:GetJustifyV() or "TOP")
        if c.SetSpacing and src.GetSpacing then c:SetSpacing(src:GetSpacing() or 0) end
        c:ClearAllPoints()
        c:SetAllPoints(src)
        c:SetText(text or "")
        c:Show()
    end
    -- (la page decouverte par la feuille qui se souleve : vide le temps qu'elle passe)
    local hidden
    local function Reveal(a)
        for _, fs in ipairs(hidden or {}) do fs:SetAlpha(a) end
        if a >= 1 then hidden = nil end
    end
    F:SetScript("OnHide", function() Reveal(1); shadow:Hide() end)
    local function Page(p)
        return (p[2] - p[1]) * S, (p[4] - p[3]) * S
    end
    local spineX = 514 * S
    F:SetScript("OnUpdate", function(self, elapsed)
        self.t = (self.t or 0) + elapsed
        local k = math.min(1, self.t / DUR)
        local first = k < 0.5
        -- Avant : la page de droite se replie, puis se deplie a gauche. Arriere : l'inverse.
        local fromRight = (self.dir > 0) == first
        local pg = fromRight and RIGHT_PAGE or LEFT_PAGE
        local w, h = Page(pg)
        local f = first and (1 - k * 2) or ((k - 0.5) * 2)
        f = math.max(0.001, f)
        -- Un peu d'acceleration au debut, de freinage a la fin : plus naturel qu'un mouvement egal.
        f = first and (f * f) or (1 - (1 - f) * (1 - f))
        local top = -(LEFT_PAGE[3] * S)
        local phase = first and "lift" or "land"
        if self.phase ~= phase then
            self.phase = phase
            for _, c in pairs(copies) do c:Hide() end
            if first and self.old then
                -- (l'ancien texte de la page qui se souleve, sur la feuille)
                if fromRight then
                    Copy(textBody2, self.old.r)
                    if self.old.n and self.old.n ~= "" then Copy(bookPageNum, self.old.n) end
                else
                    Copy(textHeader, self.old.h); Copy(textBody, self.old.l)
                end
            end
            -- (le papier se comprime avec la feuille, bords brules compris, comme avant : on voit
            -- bien une feuille qui se leve ; son texte, lui, est coupe a sa largeur)
            tex:ClearAllPoints()
            tex:SetAllPoints(sheet)
            tex:SetTexCoord(pg[1] / 1024, pg[2] / 1024, pg[3] / 1024, pg[4] / 1024)
            shade:SetTexCoord(pg[1] / 1024, pg[2] / 1024, pg[3] / 1024, pg[4] / 1024)
        end
        sheet:ClearAllPoints()
        if fromRight then
            sheet:SetPoint("TOPLEFT", DWE.bookSpreadTex, "TOPLEFT", spineX, top)
        else
            sheet:SetPoint("TOPRIGHT", DWE.bookSpreadTex, "TOPLEFT", spineX, top)
        end
        sheet:SetSize(math.max(0.5, w * f), h)
        shade:SetAlpha(0.45 * (1 - f) + 0.06)
        -- (vu de biais, le texte de la feuille ne se lit plus : il s'efface quand elle se dresse)
        local ca = first and math.max(0, math.min(1, (f - 0.6) / 0.4)) or 0
        for _, c in pairs(copies) do c:SetAlpha(ca) end
        -- (la page decouverte apparait des que la feuille est passee de l'autre cote)
        if not first and hidden then Reveal(math.min(1, (k - 0.5) / 0.2)) end
        local lift = 1 - f
        local shW = math.min(w * (1 - f), (14 + 46 * lift) * S)
        shadow:ClearAllPoints()
        if shW > 1 and lift > 0.02 then
            local dy = (PAPER_TOP - pg[3]) * S
            if fromRight then
                shadow:SetPoint("TOPLEFT", sheet, "TOPRIGHT", 0, -dy)
            else
                shadow:SetPoint("TOPRIGHT", sheet, "TOPLEFT", 0, -dy)
            end
            ShadowFade(fromRight, 0.55 * lift)
            shadow:SetSize(shW, h - dy)
            shadow:Show()
        else
            shadow:Hide()
        end
        -- (la feuille posee : la page qu'elle recouvre montre enfin son nouveau texte)
        if k >= 1 then
            self:Hide()
            local hold = DWE.bookTurnHold
            DWE.bookTurnHold = nil
            if hold then
                for _, h in ipairs(hold) do
                    if DWE.SameInk(h.fs:GetText(), h.old) then h.fs:SetText(h.new) end
                end
            end
        end
    end)
    -- Meme texte aux couleurs pres : la surbrillance de Spoken colore les mots de la page que la
    -- feuille garde dessous ; la page doit quand meme prendre son nouveau texte quand la feuille se
    -- pose (sinon la page de gauche restait l'ancienne, surlignee : Nearyn 10/12, « The World
    -- Tree and the Emerald Dream »).
    function DWE.SameInk(a, b)
        if a == b then return true end
        if type(a) ~= "string" or type(b) ~= "string" then return false end
        local function Plain(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
        return Plain(a) == Plain(b)
    end
    DWE.BookFlipHide = function(dir)
        Reveal(1)
        -- (le numero de page est sur la page de droite : il part et revient avec elle)
        hidden = dir > 0 and { textBody2, bookPageNum } or { textHeader, textBody }
        Reveal(0)
        hidden = dir > 0 and { textBody2, bookPageNum } or { textHeader, textBody }
    end
    function DWE.BookTurnFX(dir)
        if DialogueWheelE_BookTurnFX == false then return end
        -- Realisme : la page que la feuille va recouvrir garde son ancien texte jusqu'a ce que la
        -- feuille s'y pose (en avant : la page de gauche ; en arriere : celle de droite). L'autre
        -- page, decouverte quand la feuille se souleve, montre tout de suite la suivante.
        do
            local last = DWE.bookShownLast
            local hold
            if last then
                local list = dir > 0 and { { textHeader, last.h }, { textBody, last.l } } or { { textBody2, last.r }, { bookPageNum, last.n } }
                hold = {}
                for _, it in ipairs(list) do
                    local fs, old = it[1], it[2]
                    local new = fs:GetText()
                    if old and new ~= old then
                        hold[#hold + 1] = { fs = fs, old = old, new = new }
                        fs:SetText(old)
                    end
                end
            end
            -- (une page encore retenue par une feuille precedente : on la libere d'abord)
            local prev = DWE.bookTurnHold
            if prev then for _, h in ipairs(prev) do if DWE.SameInk(h.fs:GetText(), h.old) then h.fs:SetText(h.new) end end end
            DWE.bookTurnHold = hold
            -- (jamais plus longtemps que la feuille : livre ferme en plein tour, etc.)
            DWE.bookTurnHoldUntil = (GetTime and GetTime() or 0) + DUR + 0.05
        end
        if PlaySound then
            local id = SOUNDKIT and (SOUNDKIT.IG_ABILITY_PAGE_TURN or SOUNDKIT.IG_SPELLBOOK_PAGE_TURN) or 836
            pcall(PlaySound, id)
        end
        if not DWE.bookSpreadTex then return end
        -- Le marque-page disparait pendant qu'on feuillette, et revient en fondu une fois les
        -- pages immobiles (un peu apres la derniere page tournee).
        local rib = DWE.ribbon
        if rib and rib.tex then
            rib.tex:SetAlpha(0)
            if rib.glow then rib.glow:SetAlpha(0) end
            -- (la lueur de la page marquee revient avec le ruban, au meme rythme, pas avant)
            rib.fadeK = 0
            local fade = DWE.ribbonFade or CreateFrame("Frame", nil, textBox)
            DWE.ribbonFade = fade
            fade.t = 0
            fade:SetScript("OnUpdate", function(self, elapsed)
                self.t = self.t + elapsed
                local a = (self.t - DUR - 0.35) / 0.35
                if a <= 0 then return end
                if a >= 1 then a = 1; self:SetScript("OnUpdate", nil) end
                rib.tex:SetAlpha(a)
                if rib.glow then rib.glow:SetAlpha((rib.glowTarget or 0) * a) end
                if a >= 1 then rib.fadeK = nil else rib.fadeK = a end
            end)
        end
        F.dir, F.t, F.phase = dir, 0, nil
        -- (ce que montrait chaque page avant le tour : la feuille qui se souleve l'emporte)
        local last = DWE.bookShownLast
        F.old = last and { h = last.h, l = last.l, r = last.r, n = last.n } or nil
        DWE.BookFlipHide(dir)
        -- Au-dessus du marque-page (+6) : la page qui tourne passe par-dessus le ruban, comme dans
        -- un vrai livre, au lieu que le ruban flotte devant elle.
        F:SetFrameLevel((textBox:GetFrameLevel() or 1) + 8)
        F:Show()
        -- (la feuille couvre la page qui se souleve des cette image, pas a la suivante)
        F:GetScript("OnUpdate")(F, 0)
    end
end

local function LayoutBook()
    ClearThemeParts(textParts)
    noteBg:Hide()
    DWE.memorialPetals:Hide()
    noteRule:Hide()
    notePage:Hide()
    textBox.dweBook = true
    DWE.SetBookScale(DWE.BookScaleWanted())
    textBox:SetWidth(2 * BOOK_COL + BOOK_GUTTER)
    -- "(1/8)" quitte le titre et va en bas de la page de droite.
    local title = DWE.rawHeader or textHeader:GetText() or ""
    local plain, page = DWE.SplitPageTitle(title)
    -- Le titre seulement sur la premiere page, comme un vrai livre (les suivantes gagnent la place
    -- de ses lignes) ; sur la 1re, toujours complet ici : une sous-page b, c... l'efface.
    local firstPage = (tonumber(page and page:match("^%s*(%d+)") or "1") or 1) <= 1
    textHeader:SetText(firstPage and (plain or title) or "")
    bookPageNum:SetText(page or "")
    if not DWE.IS_CJK then
        SafeSetFont(bookPageNum, (DWE.IS_CYRILLIC and "Fonts\\MORPHEUS_CYR.TTF") or "Fonts\\MORPHEUS.TTF", math.floor(((tonumber(DialogueWheelE_FontSize) or 13) + 1) / math.min(1, DWE.BookScaleWanted()) ^ 0.8 + 0.5))
    end
    bookPageNum:ClearAllPoints()
    bookPageNum:SetPoint("BOTTOM", textBox, "BOTTOMLEFT", BOOK_COL + BOOK_GUTTER + BOOK_COL / 2, -26)
    if page then bookPageNum:Show() else bookPageNum:Hide() end
    textHeader:ClearAllPoints()
    textHeader:SetPoint("TOPLEFT", textBox, "TOPLEFT", 0, -2)
    textHeader:SetWidth(BOOK_COL)
    textHeader:SetJustifyH("LEFT")
    textHeader:SetTextColor(0.40, 0.16, 0.04)
    textHeader:SetShadowColor(0, 0, 0, 1)
    textHeader:SetShadowOffset(0, 0)
    MorpheusTitle()
    textBody:ClearAllPoints()
    textBody:SetPoint("TOPLEFT", textHeader, "BOTTOMLEFT", 0, -10)
    textBody:SetWidth(BOOK_COL)
    textBody2:ClearAllPoints()
    textBody2:SetPoint("TOPLEFT", textBox, "TOPLEFT", BOOK_COL + BOOK_GUTTER, -2)
    textBody2:SetWidth(BOOK_COL)
    for _, fs in ipairs({ textBody, textBody2 }) do
        fs:SetJustifyH("LEFT")
        fs:SetTextColor(0.17, 0.10, 0.04)
        fs:SetShadowOffset(0, 0)
    end
    textBody2:Show()
    -- Police : celle du reglage ; livre reduit, elle grossit pour garder la meme taille a l'ecran.
    -- Si la page du jeu ne tient plus, elle s'etale sur plusieurs doubles pages (sous-pages).
    local font = textBody:GetFont()
    local sc = DWE.BookScaleWanted()
    local base = tonumber(DialogueWheelE_FontSize) or 13
    local fsz = sc < 0.98 and math.floor(base / (sc ^ 0.9) + 0.5) or base
    local hFont = textHeader:GetFont()
    if font then
        pcall(textBody.SetFont, textBody, font, fsz, "")
        pcall(textBody2.SetFont, textBody2, font, fsz, "")
    end
    -- Titre : grossit moins que le texte quand le livre rapetisse (gain de place), en restant
    -- nettement plus gros que lui.
    if hFont and not DWE.IS_CJK then SafeSetFont(textHeader, hFont, fsz + math.floor(9 * math.sqrt(math.min(1, sc)) + 0.5)) end
    local raw = DWE.bookRawBody or textBody:GetText() or ""
    local sub = DWE.BookSubPaginate(raw, fsz, firstPage and (plain or title) or "")
    local spread = sub.spreads[sub.index] or { "", "" }
    if sub.index > 1 then textHeader:SetText("") end
    textBody:SetText(spread[1])
    textBody2:SetText(spread[2])
    -- Numero : "1 / 8", et la sous-page en lettre ("1 / 8 · b") quand la page est decoupee.
    if #sub.spreads > 1 then
        local letter = string.char(96 + math.min(26, sub.index))
        bookPageNum:SetText((page and (page .. "  · ") or "") .. letter)
        bookPageNum:Show()
    end
    textBox:SetHeight(BOOK_TEXT_H)
    bookL:ClearAllPoints()
    bookL:SetPoint("TOPLEFT", textBox, "TOPLEFT", -BOOK_LEFT, BOOK_TOP)
    bookL:Show()
    DWE.TintBookLeather(bookL, DWE.OpenBookModel())
    -- Page tournee depuis le dernier affichage du meme livre : bruit + animation.
    do
        local pnum = tonumber(page and page:match("^(%d+)") or "1") or 1
        local order = pnum * 100 + (sub.index or 1)
        local id = (DWE.rawHeader or ""):gsub("%s*%(%d+/[%d%?]+%)$", "")
        if DWE.bookTurnLast and DWE.bookTurnLast.id == id and DWE.bookTurnLast.order ~= order then
            DWE.BookTurnFX(order > DWE.bookTurnLast.order and 1 or -1)
        end
        DWE.bookTurnLast = { id = id, order = order }
        -- (ce qui est maintenant ecrit sur chaque page : la prochaine feuille tournee le garde
        -- sous elle le temps de se poser)
        local held = DWE.bookTurnHold
        local function Now(fs) if held then for _, hh in ipairs(held) do if hh.fs == fs then return hh.new end end end return fs:GetText() end
        DWE.bookShownLast = { h = Now(textHeader), l = Now(textBody), r = Now(textBody2), n = Now(bookPageNum) }
        -- (le livre se redessine plusieurs fois pendant que la feuille tourne : la page qu'elle
        -- va recouvrir reprend chaque fois son ancien texte, jusqu'a ce que la feuille s'y pose)
        held = DWE.bookTurnHold
        if held and DWE.bookFlip and DWE.bookFlip:IsShown()
            and (GetTime and GetTime() or 0) < (DWE.bookTurnHoldUntil or 0) then
            for _, hh in ipairs(held) do
                if hh.fs:GetText() == hh.new then hh.fs:SetText(hh.old) end
            end
        end
    end
    if noteScroll then noteScroll:Hide() end
    textBody:Show()
    -- Poignee au coin bas-droit peint du livre : agrandit / reduit tout le livre.
    textBox.dweNoGrip = nil
    textBox.dweGripAnchor = bookL
    textBox.dweGripX, textBox.dweGripY = -22, -28
    DWE.SetGripCorner(textBox, "BOTTOMRIGHT")
    -- Tout le livre se saisit pour le deplacer, pas seulement le texte.
    if textBox.SetHitRectInsets then
        local below = BOOK_H - BOOK_TOP - BOOK_TEXT_H
        textBox:SetHitRectInsets(-BOOK_LEFT, -(BOOK_W - BOOK_LEFT - textBox:GetWidth()), -BOOK_TOP, -below)
    end
    BookPosition()
end

-- Boutons du livre, en ligne sous la page, sans cadre. La roue reste en place (clavier,
-- molette) mais invisible et sans clic.
local bookBar = CreateFrame("Frame", "DialogueWheelEBookBar", UIParent)
DWE.bookBar = bookBar
bookBar:SetFrameStrata("DIALOG")
bookBar:SetSize(10, 30)
bookBar:Hide()
bookBar.buttons = {}
-- Molette sur le livre, la note ou la barre de boutons : comme sur la roue (change de choix ;
-- dans une note, fait d'abord defiler le texte). La molette du jeu ne passe pas au-dessus
-- d'un cadre de l'interface, d'ou ce relais.
function DWE.BookWheel(_, delta)
    if not DWE.bookMode then return end
    if IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) then return end
    if not DWE.NoteScrollBy(delta) and DWE.WheelStep then DWE.WheelStep(delta > 0 and -1 or 1) end
end
bookBar:EnableMouseWheel(true)
bookBar:SetScript("OnMouseWheel", DWE.BookWheel)
textBox:EnableMouseWheel(true)
-- Molette sur le livre ouvert : tourne les pages (vers soi = page suivante), comme on feuillette.
-- Sur la barre de boutons, elle choisit toujours un bouton.
function DWE.BookWheelTurn(delta)
    local now = GetTime and GetTime() or 0
    if now - (DWE.bookWheelAt or 0) < 0.25 then return true end -- une page par cran, pas une rafale
    local want = delta < 0 and L.NEXT_PAGE or L.PREV_PAGE
    for _, opt in ipairs(DWE.currentOptions or {}) do
        if opt.rawLabel == want and opt.action and not opt.disabled then
            DWE.bookWheelAt = now
            opt.action()
            return true
        end
    end
    return true
end
textBox:SetScript("OnMouseWheel", function(self, delta)
    if DWE.bookMode and textBox.dweBook == true then
        if IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) then return end
        return DWE.BookWheelTurn(delta)
    end
    if DWE.bookMode then return DWE.BookWheel(self, delta) end
    if DWE.WheelStep and DialogueWheelE_WheelScroll ~= false then DWE.WheelStep(delta > 0 and -1 or 1) end
end)
DWE.bookBar = bookBar

hooksecurefunc(choiceBox, "SetAlpha", function(self, a)
    if self.dweFading then return end
    if self.dweSpeakHidden then self.dweWantA = a end
    if (self.dweBookHidden or self.dweSpeakHidden) and a > 0 then
        self.dweFading = true
        self:SetAlpha(0)
        self.dweFading = nil
    end
end)

-- Option "La roue attend la fin du texte" (decochee par defaut ; demande de Tiradox, 01/12) :
-- tant que le PNJ parle (texte de la bulle en cours ou parties a venir), la roue est cachee et
-- ne prend pas la souris ; elle revient en fondu a la fin. Un clic sur la bulle ou le raccourci
-- "Texte : suite" finit le texte et la fait venir aussitot. Les touches 1-9 marchent toujours.
do
    local MouseOff, MouseOn
    function MouseOff()
        choiceBox.dweSpeakMouse = choiceBox.dweSpeakMouse or {}
        local function off(fr)
            if fr.IsMouseEnabled and fr:IsMouseEnabled() then
                choiceBox.dweSpeakMouse[#choiceBox.dweSpeakMouse + 1] = fr
                fr:EnableMouse(false)
            end
            for _, c in ipairs({ fr:GetChildren() }) do off(c) end
        end
        off(choiceBox)
    end
    function MouseOn()
        for _, fr in ipairs(choiceBox.dweSpeakMouse or {}) do fr:EnableMouse(true) end
        choiceBox.dweSpeakMouse = nil
    end
    local fade
    local drv = CreateFrame("Frame")
    DWE.wheelWaitDriver = drv
    function DWE.WheelWaitWanted()
        if not (DialogueWheelE_WheelWait == true and choiceBox:IsShown() and not DWE.bookMode) then return false end
        -- (bulle, ou cadre de texte et sous-titres des themes sans bulle)
        if DWE.BubbleSpeaking and DWE.BubbleSpeaking() then return true end
        return textBox:IsShown() and DWE.PopupProgress and DWE.PopupProgress() ~= nil or false
    end
    local acc = 0
    -- Icone des details (Cinematique) : cachee avec les choix tant que le PNJ parle, revient avec
    -- eux (Nearyn 07/12).
    local function RewSync(k)
        local rw = DWE.cineBars and DWE.cineBars.rew
        if not rw then return end
        local a = choiceBox.dweSpeakHidden and 0 or (k or 1)
        if rw:GetAlpha() ~= a then rw:SetAlpha(a) end
        rw:EnableMouse(not choiceBox.dweSpeakHidden)
        -- (les filets de part et d'autre de la replique aussi : ils separent des colonnes encore
        -- vides, Nearyn 07/12)
        for _, pair in ipairs(DWE.cineBars.seps or {}) do
            -- (sans comparer a GetAlpha : sur ces filets en degrade il ne rend pas l'opacite posee,
            -- et les filets restaient visibles en jeu, Nearyn 07/12)
            for _, t in ipairs(pair) do
                t:SetAlpha(a)
                if choiceBox.dweSpeakHidden and t:IsShown() then t:Hide() end
            end
        end
        -- (choix revenus : la mise en page du bandeau remontre ses filets)
        local was = DWE.cineSepsWaiting
        DWE.cineSepsWaiting = choiceBox.dweSpeakHidden and true or nil
        if was and not DWE.cineSepsWaiting and DWE.CineLayout then pcall(DWE.CineLayout) end
    end
    DWE.CineRewSync = RewSync
    drv:SetScript("OnUpdate", function(_, el)
        RewSync(fade and math.min(1, (fade.t + el) / 0.3) or nil)
        if fade then
            fade.t = fade.t + el
            local k = math.min(1, fade.t / 0.3)
            choiceBox.dweFading = true
            choiceBox:SetAlpha(fade.a * k)
            choiceBox.dweFading = nil
            if k >= 1 then fade = nil end
        end
        acc = acc + el
        if acc < 0.05 then return end
        acc = 0
        local want = DWE.WheelWaitWanted()
        if want and not choiceBox.dweSpeakHidden then
            fade = nil
            choiceBox.dweWantA = choiceBox:GetAlpha()
            choiceBox.dweSpeakHidden = true
            choiceBox.dweFading = true
            choiceBox:SetAlpha(0)
            choiceBox.dweFading = nil
            MouseOff()
        elseif want then
            MouseOff() -- (une ligne de choix creee entre-temps)
        elseif choiceBox.dweSpeakHidden then
            choiceBox.dweSpeakHidden = nil
            MouseOn()
            local a = choiceBox.dweWantA or 1
            choiceBox.dweWantA = nil
            if choiceBox.dweBookHidden then return end
            if a > 0 and choiceBox:IsShown() then
                fade = { t = 0, a = a }
            else
                choiceBox:SetAlpha(a)
            end
        end
    end)
    choiceBox:HookScript("OnHide", function()
        if choiceBox.dweSpeakHidden then
            choiceBox.dweSpeakHidden = nil
            MouseOn()
            choiceBox:SetAlpha(choiceBox.dweWantA or 1)
            choiceBox.dweWantA = nil
        end
        fade = nil
    end)
end

local function SetWheelHidden(hide)
    if not hide and not choiceBox.dweBookHidden then return end
    choiceBox.dweBookHidden = hide or nil
    choiceBox:SetAlpha(hide and 0 or 1)
    -- Invisible ET sans souris : sinon la roue cachee intercepte les clics (boutons du livre,
    -- deplacement du livre) quand elle se trouve dessus. On remet ensuite exactement ce qui
    -- captait la souris. Refait a chaque mise a jour : une ligne de choix creee entre-temps
    -- (ex. bouton "Page precedente") capterait sinon la souris.
    if hide then
        choiceBox.dweMouseOff = choiceBox.dweMouseOff or {}
        local function off(fr)
            if fr.IsMouseEnabled and fr:IsMouseEnabled() then
                choiceBox.dweMouseOff[#choiceBox.dweMouseOff + 1] = fr
                fr:EnableMouse(false)
            end
            if fr.EnableMouseWheel then pcall(fr.EnableMouseWheel, fr, false) end
            for _, c in ipairs({ fr:GetChildren() }) do off(c) end
        end
        off(choiceBox)
    else
        for _, fr in ipairs(choiceBox.dweMouseOff or {}) do fr:EnableMouse(true) end
        choiceBox.dweMouseOff = nil
        if choiceBox.EnableMouseWheel then pcall(choiceBox.EnableMouseWheel, choiceBox, true) end
    end
end

local duiBookMuted
local function MuteDUIBook(mute)
    local fr = rawget(_G, "DUIBookFrame")
    if type(fr) ~= "table" or not fr.EnableMouse then return end
    if mute == (duiBookMuted == true) then return end
    duiBookMuted = mute or nil
    if mute then
        -- On retient ce qui captait la souris pour le rendre tel quel ensuite.
        fr.dweMuted = {}
        local function walk(f)
            if f.IsMouseEnabled and f:IsMouseEnabled() then
                fr.dweMuted[#fr.dweMuted + 1] = f
                pcall(f.EnableMouse, f, false)
            end
            for _, c in ipairs({ f:GetChildren() }) do walk(c) end
        end
        walk(fr)
    else
        for _, f in ipairs(fr.dweMuted or {}) do pcall(f.EnableMouse, f, true) end
        fr.dweMuted = nil
    end
    if fr.EnableKeyboard then pcall(fr.EnableKeyboard, fr, not mute) end
end

-- Marque-page en tissu, en haut a droite du livre ou de la note : il deroule au-dessus du livre
-- une rangee de reglages de lecture (voix, suivi de la voix, surbrillance, pages qui tournent),
-- chacun une icone et son nom, qui apparaissent l'un apres l'autre. Rien ne couvre le livre.
do
    local rib = CreateFrame("Button", nil, textBox)
    rib:SetSize(44, 70)
    rib:Hide()
    -- Halo dore au survol (fondu), pour montrer qu'on peut cliquer.
    rib.glow = rib:CreateTexture(nil, "BACKGROUND")
    rib.glow:SetTexture(ADDON_PATH .. "RibbonGlow.png")
    rib.glow:SetBlendMode("ADD")
    rib.glow:SetPoint("CENTER", rib, "CENTER", 0, 0)
    rib.glow:SetAlpha(0)
    rib.tex = rib:CreateTexture(nil, "ARTWORK")
    rib.tex:SetAllPoints()
    rib.tex:SetTexture(ADDON_PATH .. "Ribbon.png")
    DWE.ribbon = rib

    -- La rangee : sans fond, posee au-dessus du livre, comme la barre du bas.
    local bar = CreateFrame("Frame", nil, textBox)
    bar:SetSize(10, 28)
    bar:Hide()
    bar.items = {}
    DWE.ribbonBar = bar

    local function Items()
        local focus = DWE.SpokenFocus
        -- (ecrit relu depuis la bibliotheque : la voix ne le lit pas, pas de reglages de voix)
        -- (sauf livre que Spoken connait : il le lit, voir DWE.LibraryVoiceStart)
        local spoken = focus and focus.Available() and (not DWE.libraryBook or (DWE.LibrarySpokenId and DWE.LibrarySpokenId()))
        local muted = focus and focus.bookMuted
        local list = {}
        if spoken then
            list[#list + 1] = { label = L.MENU_VOICE, on = not muted,
                icon = muted and "Interface\\Common\\VoiceChat-Muted" or "Interface\\Common\\VoiceChat-Speaker",
                click = function()
                    focus.SetBookMuted(not focus.bookMuted)
                    -- (livre de la bibliotheque : rien n'attendait dans la file, la voix repart)
                    if not focus.bookMuted and DWE.LibraryVoiceStart then DWE.LibraryVoiceStart() end
                end }
            -- (Pas sur la stele ronde : tout son texte est affiche, il n'y a rien a faire defiler.)
            if not DWE.RoundNow() then
            list[#list + 1] = { label = L.AUTOSCROLL_START, on = DialogueWheelE_BookAutoScroll ~= false, off = muted,
                icon = "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up",
                click = function()
                    DialogueWheelE_BookAutoScroll = DialogueWheelE_BookAutoScroll == false
                    if DWE.NoteFollowReset then DWE.NoteFollowReset() end
                end }
            end
            if textBox.dweBook == true then
                list[#list + 1] = { label = L.MENU_VOICE_TURN, on = DialogueWheelE_BookVoiceTurn == true, off = muted,
                    icon = "Interface\\Icons\\INV_Misc_Book_07",
                    click = function() DialogueWheelE_BookVoiceTurn = (DialogueWheelE_BookVoiceTurn ~= true) or nil end }
            end
            list[#list + 1] = { label = L.MENU_STOP_CLOSE, on = DialogueWheelE_BookStopOnClose == true,
                icon = "Interface\\Icons\\Spell_Holy_Silence",
                click = function() DialogueWheelE_BookStopOnClose = (DialogueWheelE_BookStopOnClose ~= true) or nil end }
            list[#list + 1] = { label = L.HIGHLIGHT_BTN, on = DialogueWheelE_BookHighlight ~= false, off = muted, swatch = true,
                click = function()
                    DialogueWheelE_BookHighlight = DialogueWheelE_BookHighlight == false
                    if focus.RestoreHighlight then focus.RestoreHighlight() end
                end }
        end
        -- Marque-page : retient la page affichee ; le livre se rouvrira a cette page.
        local mark = textBox.dweBook == true and DWE.BookmarkInfo and { DWE.BookmarkInfo() }
        if mark and mark[1] then
            list[#list + 1] = { label = L.MENU_MARK or "Bookmark this page", on = mark[3] == mark[2],
                icon = "Interface\\Icons\\INV_Misc_Note_02",
                click = function() DWE.BookmarkToggle() end }
        end
        if textBox.dweBook == true then
            list[#list + 1] = { label = L.MENU_TURN_FX, on = DialogueWheelE_BookTurnFX ~= false,
                icon = "Interface\\Icons\\INV_Misc_Book_09",
                click = function() DialogueWheelE_BookTurnFX = DialogueWheelE_BookTurnFX == false end }
        end
        -- Bibliotheque : le livre se ferme et la bibliotheque s'ouvre (pratique a la manette).
        -- (pas pour un ecrit relu depuis la bibliotheque : le fermer y ramene deja)
        local lib = DWE.Library
        -- (toujours a la manette ; a la souris, tant que le joueur n'a pas ouvert la bibliotheque
        -- par son raccourci ou le clic droit sur le bouton de la mini-carte : il ne connait que ce
        -- chemin-ci. La premiere fois, l'entree brille doucement.)
        local pad = DWE.PadInUse and DWE.PadInUse()
        if lib and lib.Enabled and lib.Enabled() and not DWE.libraryBook and (pad or DialogueWheelE_LibraryKnown ~= true) then
            list[#list + 1] = { label = L.LIBRARY or "Library", on = true, action = true,
                isNew = not pad and DialogueWheelE_LibraryRibbonSeen ~= true,
                icon = "Interface\\Icons\\INV_Misc_Book_11",
                click = function()
                    if DWE.CloseAllDialogue then DWE.CloseAllDialogue() end
                    -- Sans attendre la confirmation du jeu (ITEM_TEXT_CLOSED, parfois absente ou
                    -- tardive) : le livre et ses boutons de manette s'en vont tout de suite, sinon
                    -- ils gardaient la manette et plus rien ne repondait (vu en jeu le 29/11).
                    if DWE.textBox and DWE.textBox:IsShown() and DWE.DisableKeys then pcall(DWE.DisableKeys) end
                    lib.Open()
                end }
        end
        return list
    end
    DWE.RibbonItems = Items

    local function Paint(b, item)
        local dim = (not item.on) or item.off
        if item.swatch then
            local c = (item.on and not item.off) and (DWE.HighlightRGB and DWE.HighlightRGB() or { 0.61, 0.1, 0.1 }) or { 0.4, 0.4, 0.4 }
            b.icon:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.icon:SetVertexColor(c[1], c[2], c[3])
            b.icon:SetSize(11, 11)
            b.frame:Show()
        else
            b.icon:SetTexture(item.icon)
            b.icon:SetVertexColor(1, 1, 1)
            b.icon:SetSize(16, 16)
            b.frame:Hide()
        end
        if b.icon.SetDesaturated then b.icon:SetDesaturated(dim and true or false) end
        b.text:SetText(item.label)
        -- Nouveaute (entree Bibliotheque a la souris, la premiere fois) : ses lettres respirent,
        -- du blanc casse habituel a l'or, doucement (voir plus bas, apres la couleur normale).
        local pulseNew = item.isNew and DialogueWheelE_LibraryRibbonSeen ~= true and not b.hover
        -- Choix a la manette : le reglage choisi s'allume, meme eteint (a la souris, un reglage
        -- eteint reste grise au survol, comme avant).
        if item.off then
            b.text:SetTextColor(b.padHover and 0.7 or 0.45, b.padHover and 0.7 or 0.45, b.padHover and 0.7 or 0.45)
        elseif b.padHover then
            b.text:SetTextColor(1, 0.85, 0.2)
        elseif item.on then
            b.text:SetTextColor(b.hover and 1 or 0.95, b.hover and 0.85 or 0.92, b.hover and 0.2 or 0.85)
        else
            b.text:SetTextColor(0.6, 0.58, 0.55)
        end
        -- Barre fine sous un reglage actif : on voit d'un coup d'oeil ce qui est allume.
        b.line:SetShown(item.on and not item.off and not item.action)
        -- (halo qui suit la forme des lettres, comme une ombre doree : des copies du mot, un peu
        -- decalees tout autour, tres transparentes ; il respire doucement)
        if pulseNew then
            if not b.halo then
                b.halo = {}
                for _, r in ipairs({ 1.2, 2.4, 3.6 }) do
                    for k = 0, 7 do
                        local fs = b:CreateFontString(nil, "BORDER")
                        local ang = k * math.pi / 4
                        fs.dx, fs.dy, fs.w = math.cos(ang) * r, math.sin(ang) * r, (r < 2 and 0.5) or (r < 3 and 0.28) or 0.14
                        b.halo[#b.halo + 1] = fs
                    end
                end
            end
            local font, size, flags = b.text:GetFont()
            for _, fs in ipairs(b.halo) do
                if font then pcall(fs.SetFont, fs, font, size, flags or "") end
                fs:SetText(item.label)
                fs:SetTextColor(0.88, 0.62, 0.2)
                fs:SetShadowOffset(0, 0)
                fs:ClearAllPoints()
                fs:SetPoint("LEFT", b.text, "LEFT", fs.dx, fs.dy)
                fs:Show()
            end
            b.newT = b.newT or 0
            b:SetScript("OnUpdate", function(self, el)
                if not (self.item and self.item.isNew) or DialogueWheelE_LibraryRibbonSeen == true or self.hover then
                    for _, fs in ipairs(self.halo or {}) do fs:Hide() end
                    self:SetScript("OnUpdate", nil) return
                end
                self.newT = (self.newT or 0) + el
                local k = 0.35 + 0.65 * (0.5 - 0.5 * math.cos(self.newT * 2 * math.pi / 1.8))
                for _, fs in ipairs(self.halo) do fs:SetAlpha(fs.w * 0.45 * k) end
            end)
        else
            for _, fs in ipairs(b.halo or {}) do fs:Hide() end
            b:SetScript("OnUpdate", nil)
        end
    end

    function DWE.RibbonBarRefresh()
        local list = Items()
        local x = 0
        for i, item in ipairs(list) do
            local b = bar.items[i]
            if not b then
                b = CreateFrame("Button", nil, bar)
                b:SetHeight(26)
                b.icon = b:CreateTexture(nil, "ARTWORK")
                b.icon:SetPoint("CENTER", b, "LEFT", 8, 0)
                b.frame = b:CreateTexture(nil, "BORDER")
                b.frame:SetColorTexture(0, 0, 0, 0.85)
                b.frame:SetPoint("TOPLEFT", b.icon, "TOPLEFT", -2, 2)
                b.frame:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 2, -2)
                b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
                b.text:SetPoint("LEFT", b, "LEFT", 22, 0)
                b.text:SetShadowColor(0, 0, 0, 1)
                b.text:SetShadowOffset(1, -1)
                b.line = b:CreateTexture(nil, "ARTWORK")
                b.line:SetColorTexture(0.85, 0.68, 0.30, 0.8)
                b.line:SetHeight(1)
                b.line:SetPoint("BOTTOMLEFT", b.text, "BOTTOMLEFT", 0, -3)
                b.line:SetPoint("BOTTOMRIGHT", b.text, "BOTTOMRIGHT", 0, -3)
                b:SetScript("OnEnter", function(self)
                    self.hover = true
                    -- (vue : la lueur de nouveaute s'eteint pour de bon)
                    if self.item and self.item.isNew then DialogueWheelE_LibraryRibbonSeen = true end
                    if self.item then Paint(self, self.item) end
                end)
                b:SetScript("OnLeave", function(self) self.hover = nil; if self.item then Paint(self, self.item) end end)
                b:SetScript("OnClick", function(self)
                    if self.item and not self.item.off then
                        self.item.click()
                        -- Entree qui ferme le livre (Bibliotheque) : surtout ne pas le redessiner,
                        -- il se rouvrait par-dessus et gardait la manette (vu en jeu le 29/11).
                        if self.item.action then return end
                        if DWE.RefreshBookOptions then DWE.RefreshBookOptions() end
                        DWE.RibbonBarRefresh()
                    end
                end)
                bar.items[i] = b
            end
            b.item = item
            Paint(b, item)
            local w = (MeasureWidth(b.text) or 90) + 26
            b:SetWidth(w)
            b.x = x
            b:ClearAllPoints()
            b:SetPoint("LEFT", bar, "LEFT", x, 0)
            b:Show()
            x = x + w + 24
        end
        for i = #list + 1, #bar.items do bar.items[i]:Hide() end
        bar.count = #list
        bar:SetWidth(math.max(10, x - 24))
        return #list
    end

    -- Deroulement : chaque reglage glisse un peu vers le bas en apparaissant, l'un apres l'autre.
    local STAGGER, FADE = 0.06, 0.18
    bar:SetScript("OnUpdate", function(self, elapsed)
        if self.idle then return end
        self.t = (self.t or 0) + elapsed * (self.closing and -1.6 or 1)
        local done = true
        for i = 1, self.count or 0 do
            local b = self.items[i]
            local k = math.max(0, math.min(1, (self.t - (i - 1) * STAGGER) / FADE))
            if self.closing then k = math.max(0, math.min(1, (self.t - (i - 1) * STAGGER * 0.4) / FADE)) end
            local e = 1 - (1 - k) * (1 - k)
            b:SetAlpha(e)
            b:ClearAllPoints()
            b:SetPoint("LEFT", self, "LEFT", b.x or 0, 8 * (1 - e))
            if (self.closing and k > 0) or (not self.closing and k < 1) then done = false end
        end
        if done then
            if self.closing then self:Hide() end
            self.closing, self.idle = nil, true -- fini : plus rien a calculer
        end
    end)
    local function Open()
        if DWE.RibbonBarRefresh() == 0 then return end
        bar:ClearAllPoints()
        if textBox.dweBook == true then
            bar:SetPoint("BOTTOM", bookL, "TOP", 0, -10)
        else
            bar:SetPoint("BOTTOM", noteBg, "TOP", 0, 4)
        end
        bar:SetFrameLevel((textBox:GetFrameLevel() or 1) + 6)
        bar.closing, bar.t, bar.idle = nil, 0, nil
        for i = 1, bar.count do bar.items[i]:SetAlpha(0) end
        bar:Show()
        rib.open = true
    end
    local function Close()
        bar.padIdx = nil
        for _, b in ipairs(bar.items) do b.padHover = nil end
        -- Menu ouvert a la manette puis referme (Y, choix d'une entree...) : le halo s'eteint.
        if rib.padGlow then
            rib.padGlow = nil
            if rib.SetGlow then rib.SetGlow(rib.marked and 0.35 or 0) end
        end
        if not bar:IsShown() then return end
        bar.closing, bar.idle = true, nil
        bar.t = math.max(bar.t or 0, FADE + (bar.count or 1) * STAGGER * 0.4)
        rib.open = nil
    end
    -- Livre ferme avec le ruban ouvert : il se replie tout de suite.
    rib:HookScript("OnHide", function()
        if rib.open or bar:IsShown() then
            Close()
            bar.closing = nil
            bar:Hide()
        end
    end)
    DWE.RibbonClose = Close

    -- Manette : Y ouvre le menu du ruban, la croix choisit un reglage (surligne comme au
    -- survol), A l'active, B ou Y referme le menu.
    local function PadPaint()
        for i = 1, bar.count or 0 do
            local b = bar.items[i]
            b.padHover = (i == bar.padIdx) or nil
            if b.item then Paint(b, b.item) end
        end
    end
    function DWE.RibbonPadOpen()
        -- Visible pour de vrai (livre ouvert) : un ruban reste "ouvert" quand on ferme le livre
        -- sans le replier, et la croix ne doit pas lui rester acquise dans les conversations.
        return rib.open and bar:IsVisible() and not bar.closing and (bar.count or 0) > 0 or false
    end
    function DWE.RibbonPadToggle()
        if not rib:IsShown() then return false end
        rib.pulse = nil
        DialogueWheelE_RibbonSeen = true
        -- A la manette, le halo reste allume tant que le menu est ouvert (comme le survol a la souris).
        if rib.open then
            bar.padIdx = nil
            PadPaint()
            Close()
        else
            Open()
            bar.padIdx = 1
            PadPaint()
            if rib.open and rib.SetGlow then rib.padGlow = true; rib.SetGlow(0.55) end
        end
        return true
    end
    function DWE.RibbonPadMove(d)
        local n = bar.count or 0
        if n == 0 then return end
        bar.padIdx = ((bar.padIdx or 1) - 1 + d) % n + 1
        PadPaint()
    end
    function DWE.RibbonPadClick()
        local b = bar.items[bar.padIdx or 1]
        local fn = b and b:IsShown() and b:GetScript("OnClick")
        if fn then fn(b) end
        PadPaint()
    end

    -- Glisser depuis le symbole / le ruban : la fenetre bouge (un clic ouvre toujours le menu).
    rib:RegisterForDrag("LeftButton")
    rib:SetScript("OnDragStart", function() rib.dragged = true; DWE.DragStart("text") end)
    rib:SetScript("OnDragStop", function() DWE.DragStop("text") end)
    rib:SetScript("OnClick", function()
        if rib.dragged then rib.dragged = nil; return end
        rib.pulse = nil
        DialogueWheelE_RibbonSeen = true
        if rib.open then Close() else Open() end
    end)
    -- Premiere fois qu'un livre s'ouvre : le halo "respire" quelques secondes, pour montrer que
    -- le marque-page est un bouton. Une seule fois (retenu pour le compte).
    local PULSE_TIME = 4
    local function Pulse()
        rib.pulse = 0
        DialogueWheelE_RibbonSeen = true
        rib:SetScript("OnUpdate", function(self, elapsed)
            if not self.pulse then self.glow:SetAlpha(0); self:SetScript("OnUpdate", nil) return end
            self.pulse = self.pulse + elapsed
            if self.pulse >= PULSE_TIME then
                self.pulse = nil
                self.glow:SetAlpha(0)
                self:SetScript("OnUpdate", nil)
                return
            end
            -- 3 battements doux, qui s'eteignent a la fin.
            local fadeOut = math.min(1, (PULSE_TIME - self.pulse) / 0.8)
            self.glow:SetAlpha((0.5 - 0.5 * math.cos(self.pulse * 2 * math.pi * 3 / PULSE_TIME)) * 0.7 * fadeOut)
        end)
    end
    local function Glow(target)
        rib.pulse = nil
        rib.glowTarget = target
        rib:SetScript("OnUpdate", function(self, elapsed)
            if self.fadeK then return end -- (ruban en train de revenir : sa lueur suit son fondu)
            local a = self.glow:GetAlpha() or 0
            local t = self.glowTarget or 0
            a = a + (t - a) * math.min(1, elapsed * 10)
            if math.abs(t - a) < 0.02 then a = t; self:SetScript("OnUpdate", nil) end
            self.glow:SetAlpha(a)
        end)
    end
    rib:SetScript("OnEnter", function(self)
        self.pulse = nil
        Glow(0.55)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.RIBBON_TIP, 1, 0.82, 0)
        GameTooltip:Show()
    end)
    rib:SetScript("OnLeave", function()
        Glow(rib.marked and 0.35 or 0)
        GameTooltip:Hide()
    end)

    rib.SetGlow = Glow
    -- Page marquee affichee : le ruban garde un leger halo (c'est lui, le marque-page).
    function DWE.UpdateRibbonMark()
        local mark = textBox.dweBook == true and DWE.BookmarkInfo and { DWE.BookmarkInfo() }
        local on = mark and mark[1] and mark[3] == mark[2] or false
        if on == (rib.marked or false) then return end
        rib.marked = on or nil
        if not rib.pulse and not (rib.IsMouseOver and rib:IsMouseOver()) then Glow(on and 0.35 or 0) end
    end

    -- Place : dans la reliure du livre ouvert, ou au coin de la note.
    function DWE.UpdateRibbon(active)
        local book = textBox.dweBook
        -- Note et plaque : leur menu n'a que les reglages de Spoken. Sans Spoken, pas de signature
        -- ni de gravure (rien a ouvrir). Le livre garde son ruban (marque-page, pages animees).
        local focus = DWE.SpokenFocus
        -- (ecrit relu depuis la bibliotheque ou le carnet : pas encore de voix, donc rien dans le
        -- menu d'une note ou d'une plaque, pas de glyphe)
        local useful = book == true or (focus and focus.Available and focus.Available()
            and (not DWE.libraryBook or (DWE.LibrarySpokenId and DWE.LibrarySpokenId())))
        -- Hommage a une personne disparue : ni gravure ni menu de lecture, la pierre seule.
        if not (active and useful and DWE.BookByAddon() and (book == true or book == "note"))
            or (DWE.MemorialOpen and DWE.MemorialOpen()) then
            rib.marked = nil
            rib.fadeK = nil
            rib.glow:SetAlpha(0)
            rib:Hide()
            bar:Hide()
            rib.open = nil
            return
        end
        rib:ClearAllPoints()
        if book == true then
            local S = BOOK_W / 1024
            -- Pres de la reliure, sur la page de droite (hors du texte). L'image est peinte pour ce
            -- coin precis du livre (lumiere de la page, ombre portee) : 55 x 96 pixels du livre.
            rib:SetSize(55 * S, 96 * S)
            rib:SetPoint("TOPLEFT", bookL, "TOPLEFT", 484.9 * S, -61.3 * S)
        else
            -- Note : un sceau de cire dans le coin du parchemin. Plaque : un symbole grave dans la
            -- matiere (creux sombre, aretes eclairees), qui s'illumine au survol.
            local plate = DWE.PlateMaterial and DWE.PlateMaterial()
            rib.tex:SetVertexColor(1, 1, 1)
            if rib.tex.SetDesaturated then rib.tex:SetDesaturated(false) end
            local roundPl = plate and DWE.PLATES[plate] and DWE.PLATES[plate].round and not DWE.PLATES[plate].disc
            if roundPl and textBox.dweOuter then
                -- Stele ronde : son propre symbole grave ouvre le menu ; il s'illumine au survol
                -- (lueur a sa forme), sans rien ajouter sur la pierre.
                local o = textBox.dweOuter
                rib.tex:SetTexture(ADDON_PATH .. "PlateDalaranGlow.png")
                rib.glow:SetTexture(ADDON_PATH .. "PlateDalaranGlow.png")
                rib.baseAlpha = 0
                rib:SetSize(o * 0.458, o * 0.224)
                rib.glow:SetSize(o * 0.458, o * 0.224)
                rib:SetPoint("CENTER", noteBg, "TOP", 0, -o * 0.2005)
            elseif plate then
                -- Triquetra (noeud a trois pointes) entrelacee avec un cercle.
                do
                    rib.tex:SetTexture(ADDON_PATH .. "EngraveKnot.png")
                    rib.glow:SetTexture(ADDON_PATH .. "EngraveKnotGlow.png")
                    rib:SetSize(40, 40)
                    if DWE.PLATES[plate] and DWE.PLATES[plate].disc and textBox.dweOuter then
                        -- (tablette elfique : dans la bande de pierre du haut, hors du cercle)
                        rib:SetPoint("CENTER", noteBg, "TOP", 0, -textBox.dweOuter * 0.05)
                    else
                        rib:SetPoint("CENTER", textBox, "TOP", 0, -12)
                    end
                    rib.baseAlpha = 0.8 -- gravure un peu plus discrete
                    rib.glow:SetSize(40, 40)
                end
            else
                -- Parchemin : la signature (illisible) du scribe ou de l'auteur, a l'encre, dans la
                -- marge en bas a droite. Une parmi 8, toujours la meme pour un meme texte.
                local title = (DWE.rawHeader or ""):gsub("%s*%(%d+/[%d%?]+%)$", "")
                local h = 0
                for i = 1, #title do h = (h * 31 + title:byte(i)) % 100003 end
                local n = h % 8 + 1
                rib.tex:SetTexture(ADDON_PATH .. "Signature" .. n .. ".png")
                rib.glow:SetTexture(ADDON_PATH .. "Signature" .. n .. "Glow.png")
                rib.baseAlpha = 1
                rib:SetSize(96, 48)
                rib:SetPoint("BOTTOMRIGHT", noteBg, "BOTTOMRIGHT", -20, 2)
                rib.glow:SetSize(96, 48)
            end
        end
        if book == true then
            rib.baseAlpha = 1
            rib.tex:SetTexture(ADDON_PATH .. "Ribbon.png")
            rib.tex:SetVertexColor(1, 1, 1)
            rib.glow:SetTexture(ADDON_PATH .. "RibbonGlow.png")
            local w, h = rib:GetSize()
            rib.glow:SetSize(w * 1.25 + 8, h * 1.125 + 8)
        end
        rib:SetFrameLevel((textBox:GetFrameLevel() or 1) + 6)
        rib:Show()
        if not (DWE.ribbonFade and DWE.ribbonFade:GetScript("OnUpdate")) then rib.tex:SetAlpha(rib.baseAlpha or 1) end
        -- Le symbole de la stele ronde a son propre "premiere fois" : un joueur qui connait deja
        -- le ruban des livres ne devinerait pas qu'il s'ouvre aussi.
        if DWE.RoundNow() then
            if not DialogueWheelE_RoundRibbonSeen and not rib.pulse then
                DialogueWheelE_RoundRibbonSeen = true
                if not (DWE.PadInUse and DWE.PadInUse()) then Pulse() end
            end
        elseif not DialogueWheelE_RibbonSeen and not rib.pulse then
            -- A la manette, l'astuce a l'ecran dit deja "Y : menu du ruban" : pas de battement.
            if DWE.PadInUse and DWE.PadInUse() then DialogueWheelE_RibbonSeen = true else Pulse() end
        end
        DWE.UpdateRibbonMark()
        if bar:IsShown() and not bar.closing then DWE.RibbonBarRefresh() end
    end
end

function DWE.UpdateBookBar()
    local active = DWE.bookMode and textBox:IsShown() and choiceBox:IsShown() and #DWE.currentOptions > 0
    MuteDUIBook(DWE.BookByAddon() and choiceBox:IsShown())
    DWE.UpdateRibbon(active)
    if not active then
        bookBar:Hide()
        SetWheelHidden(false)
        return
    end
    SetWheelHidden(true)
    bookBar:ClearAllPoints()
    local below = (textBox.dweBook == true and (BOOK_H - BOOK_TOP - BOOK_TEXT_H + 4))
        or (textBox.dweBook == "note" and ((textBox.dwePadB or NOTE_PAD_Y) + 6)) or 26
    -- (Decalage dans l'echelle de la barre, qui peut differer de celle du texte.)
    bookBar:SetPoint("TOP", textBox, "BOTTOM", 0, -below * (textBox:GetScale() or 1) / (bookBar:GetScale() or 1))
    local x = 0
    for i, opt in ipairs(DWE.currentOptions) do
        local b = bookBar.buttons[i]
        if not b then
            b = CreateFrame("Button", nil, bookBar)
            b:EnableMouseWheel(true)
            b:SetScript("OnMouseWheel", DWE.BookWheel)
            b:SetHeight(26)
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetSize(16, 16)
            b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
            b.text:SetShadowColor(0, 0, 0, 1)
            b.text:SetShadowOffset(1, -1)
            b:SetScript("OnEnter", function()
                local o = DWE.currentOptions[i]
                if o and not o.disabled and DWE.selectedIndex ~= i then
                    DWE.selectedIndex = i
                    DWE.UpdateVisuals()
                end
            end)
            b:SetScript("OnClick", function()
                local o = DWE.currentOptions[i]
                if o and not o.disabled and o.action then
                    DWE.selectedIndex = i
                    if DWE.LagMark then DWE.LagMark(o.rawLabel or o.label) end
                    o.action()
                end
            end)
            bookBar.buttons[i] = b
        end
        if opt.icon then DWE.SetOptionIcon(b.icon, opt) else b.icon:SetTexture(nil) end
        b.icon:SetShown(opt.icon ~= nil)
        -- Icone peinte (bouton "Surbrillance" : carre de la couleur des mots lus, cerne de noir).
        local ic = opt.iconColor
        b.icon:SetVertexColor(ic and ic[1] or 1, ic and ic[2] or 1, ic and ic[3] or 1)
        if ic and not b.iconBorder then
            b.iconBorder = b:CreateTexture(nil, "BORDER")
            b.iconBorder:SetColorTexture(0, 0, 0, 0.85)
            b.iconBorder:SetPoint("TOPLEFT", b.icon, "TOPLEFT", -2, 2)
            b.iconBorder:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 2, -2)
        end
        if b.iconBorder then b.iconBorder:SetShown(ic ~= nil) end
        b.icon:SetSize(ic and 12 or 16, ic and 12 or 16)
        b.text:SetText(DWE.ChoiceLabel(opt, i))
        local sel = i == DWE.selectedIndex
        if opt.disabled then
            b.text:SetTextColor(0.5, 0.5, 0.5)
        elseif sel then
            b.text:SetTextColor(opt.isGoodbye and 1 or 1, opt.isGoodbye and 0.35 or 0.85, opt.isGoodbye and 0.3 or 0.2)
        elseif opt.isGoodbye then
            b.text:SetTextColor(0.75, 0.75, 0.75)
        else
            b.text:SetTextColor(0.95, 0.92, 0.85)
        end
        local w = (MeasureWidth(b.text) or 90) + (opt.icon and 22 or 0) + 4
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("LEFT", bookBar, "LEFT", x, 0)
        b:Show()
        x = x + w + 28
    end
    for i = #DWE.currentOptions + 1, #bookBar.buttons do bookBar.buttons[i]:Hide() end
    bookBar:SetWidth(math.max(10, x - 28))
    bookBar:Show()
end
choiceBox:HookScript("OnHide", function() DWE.UpdateBookBar() end)

function DWE.UpdateTextPanelVisuals()
    local wanted = choiceBox:IsShown() and DWE.TextWanted()
    if DWE.Bubble then DWE.Bubble.SetShown(wanted and IsBubbleTheme()) end
    if wanted and IsBubbleTheme() then
        textBox:Hide()
    elseif wanted then
        local look = DWE.BookLook()
        -- Journal (/storytale livrelog) : un livre qui change d'aspect pendant qu'on le lit (livre,
        -- page seule, simple cadre) -> le livre « en double » vu une image en tournant les pages.
        if DWE.bookMode and look ~= DWE.lastLook then
            DWE.lookLog = DWE.lookLog or {}
            if #DWE.lookLog < 200 then
                local bi = DWE.bookInfo or {}
                local okP, plate = pcall(DWE.RawPlate)
                DWE.lookLog[#DWE.lookLog + 1] = string.format("%.2f %s -> %s | echelle=%.2f voulue=%.2f | style=%s plaque=%s page=%s/%s suite=%s | %s",
                    GetTime and GetTime() or 0, tostring(DWE.lastLook), tostring(look), textBox:GetScale() or 0, DWE.BookScaleWanted(), tostring(DWE.BookStyleNow()),
                    tostring(okP and plate), tostring(bi.page), tostring(bi.total), tostring(bi.hasNext),
                    (debugstack and debugstack(2, 3, 0) or ""):gsub("Interface[/\\]AddOns[/\\]", ""):gsub("\n", " < "))
            end
        end
        DWE.lastLook = look
        if look == "book" or look == "note" then
            if look == "book" then LayoutBook() else LayoutNote() end
            textBox:Show()
            DWE.UpdateCinemaBars()
            DWE.UpdateBookBar()
            RefreshHiddenFrames()
            return
        elseif textBox.dweBook then
            RestoreTextAnchors()
            DWE.ApplyTextTheme()
            textBody:SetText(DWE.bookRawBody or textBody:GetText())
        end
        local long = StringLength(textBody:GetText()) > 150
        -- Largeur max : choisie avec la poignee, sinon selon la longueur du texte. Le cadre se
        -- resserre sur un texte court (une ligne = un cadre etroit).
        local maxW = DWE.TextWGet() or (long and 430 or 380)
        local cine = DWE.IsCinema()
        if cine then
            local okW, uw = pcall(UIParent.GetWidth, UIParent)
            uw = (okW and type(uw) == "number") and uw or 1600
            -- Largeur choisie avec la poignee, sinon 60 % de l'ecran.
            -- (sa propre largeur : celle des autres themes ne la change pas, 01/12)
            maxW = DWE.TextWGet() or math.max(380, math.min(900, uw * 0.6))
        end
        textBox:SetWidth(maxW)
        textBox.dweW = maxW
        local hw = MeasureWidth(textHeader)
        local bw = MeasureWidth(textBody)
        if hw and bw then
            textBox:SetWidth(math.max(140, math.min(maxW, math.max(hw, bw) + 4)))
            -- (largeur choisie a la poignee : gardee telle quelle, au pixel pres, 01/12)
            if bw + 4 > maxW and not cine and not DWE.TextWGet() and DWE.FitWrapWidth then
                -- Texte sur plusieurs lignes : le cadre se resserre sur la plus longue ligne (sinon
                -- une marge vide a droite, texte decentre dans le cadre, 01/12). Mesure faite sur un
                -- texte cache (redimensionner le vrai texte plusieurs fois le coupait en jeu).
                local fw = DWE.FitWrapWidth(textBody, maxW, math.max(140, (hw or 0) + 4))
                if fw then textBox:SetWidth(fw) end
            end
        end
        if not cine and not (DialogueWheelE_TextPos and DialogueWheelE_TextPos.x) and not DWE.IsFollowingNPC()
            and not DWE.FramedFixed() then
            textBox:ClearAllPoints()
            textBox:SetPoint("TOPRIGHT", choiceBox, "TOPLEFT", long and -230 or -125, long and 125 or 110)
            DWE.SetGripCorner(textBox, "TOPRIGHT")
        end
        local h1 = TextHeight(textHeader, 18)
        local h2 = TextHeight(textBody, 20)
        -- La hauteur suit le texte, ou celle choisie a la poignee si elle est plus grande (le
        -- texte n'est jamais coupe ; Nearyn 08/12 : « je veux regler la hauteur »).
        textBox:SetHeight(h1 + h2 + 8 + DWE.TitleGap()) -- la hauteur suit toujours le texte
        if DWE.FramedFit then DWE.FramedFit() end
        if cine then DWE.PlaceCinema(h1 + h2 + 16) end
        if DWE.bookMode then BookPosition() end
        textBox:Show()
    else
        textBox:Hide()
    end
    DWE.UpdateCinemaBars()
    DWE.UpdateBookBar()
    RefreshHiddenFrames()
end

choiceBox:HookScript("OnShow", function()
    ScanAddonFrames()
    DWE.UpdateTextPanelVisuals()
    -- DialogueUI a pu montrer sa fenetre (livre, quete) juste avant la notre : rien ne l'a
    -- recachee depuis. On repasse sur toutes les fenetres, tout de suite puis un peu apres
    -- (le temps de son animation d'ouverture).
    RefreshHiddenFrames()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.3, RefreshHiddenFrames)
        C_Timer.After(0.8, RefreshHiddenFrames)
    end
end)

choiceBox:HookScript("OnHide", function()
    textBox:Hide()
    -- Laisse le temps a l'animation de fermeture de Spoken de se faire sans DialogueUI.
    if (DialogueWheelE_ShowText == true or DWE.BookByAddon()) and C_Timer and C_Timer.After then
        fadeHold = true
        C_Timer.After(0.6, function()
            fadeHold = false
            RefreshHiddenFrames()
        end)
    end
    RefreshHiddenFrames()
end)

function DWE.ToggleDialogueText()
    DialogueWheelE_ShowText = not (DialogueWheelE_ShowText == true)
    if DWE.OnToggleBookView then DWE.OnToggleBookView() end
    DWE.UpdateVisuals()
    if DWE.UpdateSpokenPlayers then DWE.UpdateSpokenPlayers() end
    if DWE.TextInRefresh then DWE.TextInRefresh() end
end
-- Spoken redessine ses lecteurs (apres une bascule bulle / lecteur, ils apparaissent ou partent).
function DWE.UpdateSpokenPlayers()
    local env = rawget(_G, "SpokenEnv")
    if type(env) ~= "table" then return end
    for _, name in ipairs({ "PlayerFrame", "MinimalPlayer", "DialogueUIPlayer", "Subtitle" }) do
        local w = rawget(env, name)
        if type(w) == "table" and type(w.Update) == "function" and (name ~= "MinimalPlayer" or w.frame) then
            pcall(w.Update, w)
        end
    end
end

local function Trim(s)
    if s == nil then return "" end
    if issecretvalue and issecretvalue(s) then return s end
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

function DWE.SetDialogueText(headerStr, bodyStr)
    local header, body = Trim(headerStr), Trim(bodyStr)
    local hasText = (issecretvalue and issecretvalue(body)) or body ~= ""
    DWE.hasDialogueText = hasText and true or false
    textHeader:SetText(header)
    DWE.rawHeader = header
    DWE.bookRawBody = DWE.hasDialogueText and body or L.NO_TEXT
    textBody:SetText(DWE.bookRawBody)
    if DWE.Bubble then
        DWE.Bubble.SetText(DWE.hasDialogueText and body or "")
        DWE.Bubble.PopupText(DWE.hasDialogueText and body or "")
        if DWE.BookLook() == "book" and DWE.Bubble.PopupInstant then DWE.Bubble.PopupInstant() end
    end
    DWE.ApplyTextTheme()
    DWE.UpdateTextPanelVisuals()
end

--------------------------------------------------------------------------------
-- Positions
--------------------------------------------------------------------------------

-- Place fixe propre a chaque theme en cadre (Nearyn 07/12 : une place commune alignait un theme
-- et decalait l'autre). Les autres cas (roue decrochee par l'option) gardent la place commune.
-- DialogueWheelE_ThemePos[theme] = { wheel = {...}, text = {...} }
function DWE.ThemePosSlotGet(create)
    if not (DWE.FramedTheme and DWE.FramedTheme()) then return nil end
    -- (une fois : les places essayees pendant la mise au point sont remplacees par les places
    -- par defaut, alignees au pixel, 08/12)
    if DialogueWheelE_ThemePosV ~= 2 then DialogueWheelE_ThemePos, DialogueWheelE_ThemePosV = nil, 2 end
    local th = DWE.ThemeId and DWE.ThemeId()
    if not th then return nil end
    if type(DialogueWheelE_ThemePos) ~= "table" then
        if not create then return nil end
        DialogueWheelE_ThemePos = {}
    end
    local t = DialogueWheelE_ThemePos[th]
    if type(t) ~= "table" and create then t = {}; DialogueWheelE_ThemePos[th] = t end
    return type(t) == "table" and t or nil
end
-- Themes en cadre (Nearyn 07/12) : le texte et la roue se placent chacun ou l'on veut, chaque
-- theme a ses places. Le texte est tenu par son coin bas gauche (il grandit vers le haut), la
-- roue par son coin haut gauche (elle grandit vers le bas) ; s'ils se touchent, la roue est
-- ecartee du texte (sans changer la place retenue). Places en unites de l'ecran (UIParent).
DWE.FRAMED_GAP = 8   -- ecart visible entre les deux cadres
DWE.FRAMED_ART = 14  -- le dessin du theme deborde de 14 autour de chaque cadre
do
local function UIK(f)
    local okA, a = pcall(f.GetEffectiveScale, f)
    local okB, b = pcall(UIParent.GetEffectiveScale, UIParent)
    a = (okA and type(a) == "number" and a > 0) and a or 1
    b = (okB and type(b) == "number" and b > 0) and b or 1
    return a / b
end
-- Coin d'un cadre en unites de l'ecran (nil s'il ne se mesure pas).
function DWE.FramedCorner(f, top)
    local okL, l = pcall(f.GetLeft, f)
    local okY, y = pcall(top and f.GetTop or f.GetBottom, f)
    if not (okL and okY and type(l) == "number" and type(y) == "number") then return nil end
    local k = UIK(f)
    return l * k, y * k
end
local function Size(f)
    local okW, w = pcall(f.GetWidth, f)
    local okH, h = pcall(f.GetHeight, f)
    local k = UIK(f)
    return ((okW and type(w) == "number") and w or 0) * k, ((okH and type(h) == "number") and h or 0) * k
end
local function Put(f, point, x, y)
    local k = UIK(f)
    f:ClearAllPoints()
    f:SetPoint(point, UIParent, "BOTTOMLEFT", x / k, y / k)
end
local function Screen()
    local okW, w = pcall(UIParent.GetWidth, UIParent)
    local okH, h = pcall(UIParent.GetHeight, UIParent)
    return (okW and type(w) == "number" and w > 0) and w or 1600, (okH and type(h) == "number" and h > 0) and h or 900
end
-- Ancienne place (avant ce rangement) : posee, puis le coin voulu mesure.
local function Convert(f, p, top)
    f:ClearAllPoints()
    f:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
    return DWE.FramedCorner(f, top)
end
-- Place du texte quand seule la roue suit le PNJ (option) : une seule place pour tous les themes
-- en cadre, a part des autres (elles ne bougent pas). Retenue en part de l'ecran (centre du
-- cadre en largeur, bas du cadre en hauteur) : la meme place dans toutes les resolutions.
-- Deux places (Nearyn 15/12) : roue sur le PNJ, et roue decrochee (PNJ hors de l'ecran) ; la
-- seconde, tant qu'elle n'a pas ete deplacee, est la place du theme (texte et roue).
-- DialogueWheelE_FollowTextPos = { fx, fy, lost = { fx, fy }, lostWheel = { fx, fy } }
DWE.FOLLOW_TEXT_DEFAULT = { fx = 0.5, fy = 0.14 }
local function Laid() return DWE.FramedLaid and DWE.FramedLaid() end
local function FollowSaved(key)
    local p = DialogueWheelE_FollowTextPos
    if type(p) ~= "table" then return nil end
    if key then p = p[key] end
    if type(p) ~= "table" or not tonumber(p.fx) or not tonumber(p.fy) then return nil end
    return p
end
local function FollowTextPlace()
    local w, h = Screen()
    local tw = Size(textBox)
    local p = FollowSaved(Laid() and "lost" or nil)
    if not p then
        if Laid() then return nil end -- (place du theme)
        p = DWE.FOLLOW_TEXT_DEFAULT
    end
    local x = p.fx * w - tw / 2
    local y = p.fy * h
    -- (toujours dans l'ecran, dessin du theme compris)
    local m = DWE.FRAMED_ART
    x = math.max(m, math.min(x, w - tw - m))
    y = math.max(m, math.min(y, h - 60))
    return x, y
end
function DWE.FollowTextSave()
    local x, y = DWE.FramedCorner(textBox, false)
    if not x then return end
    local w, h = Screen()
    local tw = Size(textBox)
    local p = type(DialogueWheelE_FollowTextPos) == "table" and DialogueWheelE_FollowTextPos or {}
    DialogueWheelE_FollowTextPos = p
    if Laid() then
        p.lost = { fx = (x + tw / 2) / w, fy = y / h }
    else
        p.fx, p.fy = (x + tw / 2) / w, y / h
    end
    Put(textBox, "BOTTOMLEFT", x, y)
end
-- Roue decrochee deplacee (option) : retenue a part, coin haut gauche en part de l'ecran.
function DWE.FollowWheelSave()
    local x, y = DWE.FramedCorner(choiceBox, true)
    if not x then return end
    local w, h = Screen()
    local p = type(DialogueWheelE_FollowTextPos) == "table" and DialogueWheelE_FollowTextPos or {}
    DialogueWheelE_FollowTextPos = p
    p.lostWheel = { fx = x / w, fy = y / h }
    Put(choiceBox, "TOPLEFT", x, y)
end
-- Coin bas gauche du texte.
local function TextPlace()
    if DWE.FramedWheelFollows and DWE.FramedWheelFollows() then
        local x, y = FollowTextPlace()
        if x then return x, y end
    end
    local slot = DWE.ThemePosSlotGet(false)
    local t = slot and slot.text
    if t and t.ui and t.x then return t.x, t.y end
    if t and t.x then
        local x, y = Convert(textBox, t, false)
        if x then return x, y end
    end
    local w, h = Screen()
    local th = DWE.ThemeId and DWE.ThemeId()
    local td = th and DWE.THEME_POS_DEFAULT[th]
    if td then return math.max(20, math.min(w / 2 + td.tx, w - 470)), h / 2 + td.ty end
    local d = DWE.FRAMED_DEFAULT
    return math.max(20, math.min(w / 2 + d.cx, w - 470)), h / 2 + d.cy
end
-- Coin haut gauche de la roue (par defaut : sous le texte, bords alignes).
local function WheelPlace(tx, ty)
    if DWE.FramedWheelFollows and DWE.FramedWheelFollows() and Laid() then
        local q = FollowSaved("lostWheel")
        if q then
            local w, h = Screen()
            return q.fx * w, q.fy * h
        end
    end
    local slot = DWE.ThemePosSlotGet(false)
    local p = slot and slot.wheel
    if p and p.ui and p.x then return p.x, p.y end
    if p and p.x then
        local x, y = Convert(choiceBox, p, true)
        if x then return x, y end
    end
    -- (place par defaut du theme : meme ecart au texte que dans la disposition de Nearyn)
    local th = DWE.ThemeId and DWE.ThemeId()
    local td = th and DWE.THEME_POS_DEFAULT[th]
    if td and not (slot and slot.text) then return tx - DWE.FramedIconX(), ty - (td.ty - td.wy) end
    return tx - DWE.FramedIconX(), ty - 2 * DWE.FRAMED_ART - DWE.FRAMED_GAP
end
-- Roue a sa place, puis ecartee du texte s'ils se touchent (dessin du theme compris).
function DWE.FramedFit()
    if not DWE.FramedFixed() or choiceBox.dweMoving or textBox.dweMoving then return end
    if DWE.IsFollowingNPC and DWE.IsFollowingNPC() then return end -- (roue accrochee au PNJ)
    local tx, ty = DWE.FramedCorner(textBox, false)
    if not tx then return end
    local wx, wy = WheelPlace(tx, ty)
    local tw, th = Size(textBox)
    local ww, wh = Size(choiceBox)
    local m = 2 * DWE.FRAMED_ART + DWE.FRAMED_GAP
    local apartX = wx >= tx + tw + m or wx + ww + m <= tx
    local apartY = wy <= ty - m or wy - wh >= ty + th + m
    if not (apartX or apartY) then
        -- (roue plutot en dessous du texte : poussee dessous ; sinon au-dessus)
        if wy - wh / 2 <= ty + th / 2 then wy = ty - m else wy = ty + th + m + wh end
    end
    Put(choiceBox, "TOPLEFT", wx, wy)
    DWE.SetGripCorner(choiceBox, "TOPLEFT")
end
-- Decale la place du texte (theme en cadre) et la retient.
function DWE.FramedMoveText(dx, dy)
    local x, y = DWE.FramedCorner(textBox, false)
    if not x then return end
    Put(textBox, "BOTTOMLEFT", x + dx, y + dy)
    DWE.FramedSave("text")
end
function DWE.FramedRestoreText()
    local x, y = TextPlace()
    Put(textBox, "BOTTOMLEFT", x, y)
    DWE.SetGripCorner(textBox, "BOTTOMRIGHT")
end
function DWE.FramedRestore()
    local x, y = TextPlace()
    Put(textBox, "BOTTOMLEFT", x, y)
    DWE.SetGripCorner(textBox, "BOTTOMRIGHT")
    local wx, wy = WheelPlace(x, y)
    Put(choiceBox, "TOPLEFT", wx, wy)
    DWE.FramedFit()
end
-- Texte pose sur la roue exactement comme dans la disposition fixe du theme (ecarts de Nearyn,
-- THEME_POS_DEFAULT) : bords alignes, meme ecart vertical. m = -1 : roue a gauche du PNJ, les
-- bords droits alignes (Nearyn 16/12 : "prends exemple sur les cadres normaux").
function DWE.FramedStackText(m, sc)
    sc = sc or 1
    local o = (DWE.NPCOffsetGet and DWE.NPCOffsetGet()) or {}
    local th = DWE.ThemeId and DWE.ThemeId()
    local td = th and DWE.THEME_POS_DEFAULT[th]
    local gapY = td and (td.ty - td.wy) or (2 * DWE.FRAMED_ART + DWE.FRAMED_GAP)
    local ix = td and (td.tx - td.wx) or DWE.FramedIconX()
    local dx
    if m == -1 then
        -- (largeur de la roue = texte + FRAMED_DETAILS_X : bord droit du texte en retrait d'autant)
        dx = -(DWE.FRAMED_DETAILS_X - ix) - (tonumber(o.fwX) or 0)
    else
        dx = ix + (tonumber(o.fwX) or 0)
    end
    textBox:ClearAllPoints()
    textBox:SetPoint(m == -1 and "BOTTOMRIGHT" or "BOTTOMLEFT", choiceBox, m == -1 and "TOPRIGHT" or "TOPLEFT",
        dx / sc, (gapY + (tonumber(o.fwY) or 0)) / sc)
    DWE.SetGripCorner(textBox, "BOTTOMRIGHT")
end
-- Largeur par defaut de la roue en theme en cadre (celle du cadre du texte), ou nil si le joueur
-- a regle la sienne ou si le texte n'est pas affiche.
function DWE.FramedSameWidth()
    if tonumber(DialogueWheelE_WheelWidth) or not (DWE.FramedFixed and DWE.FramedFixed()) then return nil end
    if (DWE.WheelPillStyle and DWE.WheelPillStyle()) or not textBox:IsShown() then return nil end
    local okT, tw = pcall(textBox.GetWidth, textBox)
    if not (okT and type(tw) == "number" and tw > 100) then return nil end
    return tw + DWE.FRAMED_DETAILS_X
end
if textBox.HookScript then
    textBox:HookScript("OnSizeChanged", function()
        local want = DWE.FramedSameWidth and DWE.FramedSameWidth()
        if not want or not choiceBox:IsShown() then return end
        local okC, cw = pcall(choiceBox.GetWidth, choiceBox)
        if okC and type(cw) == "number" and math.abs(want - cw) > 0.5 then
            choiceBox:SetWidth(want)
            if DWE.SizeQuestInfo then pcall(DWE.SizeQuestInfo) end
            if DWE.FramedFit then pcall(DWE.FramedFit) end
            if DWE.PaintWheelTheme then pcall(DWE.PaintWheelTheme) end
        end
    end)
end
function DWE.FramedFixed()
    return DWE.FramedTheme and DWE.FramedTheme() and not DWE.IsCinema() and not DWE.bookMode
end
-- Place retenue pour ce theme (texte : coin bas gauche ; roue : coin haut gauche).
function DWE.FramedSave(which)
    -- (seule la roue suit le PNJ : le texte a sa propre place, les places des themes ne changent pas)
    if DWE.FramedWheelFollows and DWE.FramedWheelFollows() then
        if which ~= "wheel" then DWE.FollowTextSave() elseif Laid() then DWE.FollowWheelSave() end
        DWE.FramedFit()
        return
    end
    local f = which == "wheel" and choiceBox or textBox
    local x, y = DWE.FramedCorner(f, which == "wheel")
    local slot = x and DWE.ThemePosSlotGet(true)
    if not slot then return end
    -- (l'autre cadre garde sa place telle qu'on la voit : retenue aussi, dans le nouveau rangement)
    local o = which == "wheel" and textBox or choiceBox
    -- (roue accrochee au PNJ : ni mesurable, ni a retenir comme place fixe)
    local pinned = which ~= "wheel" and DWE.IsFollowingNPC and DWE.IsFollowingNPC()
    local ox, oy
    if not pinned then ox, oy = DWE.FramedCorner(o, which ~= "wheel") end
    if which == "wheel" then
        slot.wheel = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = x, y = y, ui = true }
        if ox and not (slot.text and slot.text.ui) then slot.text = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = ox, y = oy, ui = true } end
        Put(choiceBox, "TOPLEFT", x, y)
    else
        slot.text = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = x, y = y, ui = true }
        if ox and not (slot.wheel and slot.wheel.ui) then slot.wheel = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = ox, y = oy, ui = true } end
        Put(textBox, "BOTTOMLEFT", x, y)
    end
    DWE.FramedFit()
end
end
function DWE.SavePosition()
    if DWE.FramedFixed() and not (DWE.IsFollowingNPC and DWE.IsFollowingNPC()) then DWE.FramedSave("wheel") return end
    local ok, point, rel, relPoint, x, y = pcall(choiceBox.GetPoint, choiceBox)
    -- (seulement une place par rapport a l'ecran : accrochee au PNJ, ce n'est pas une place fixe)
    if ok and point and (rel == nil or rel == UIParent) then
        local pos = { point = point, relPoint = relPoint, x = x, y = y }
        local slot = DWE.ThemePosSlotGet(true)
        if slot then slot.wheel = pos else DialogueWheelE_Pos = pos end
        DWE.SetGripCorner(choiceBox, point)
    end
end

function DWE.RestorePosition()
    if DWE.FramedFixed() then DWE.FramedRestore() return end
    choiceBox:ClearAllPoints()
    local p = DialogueWheelE_Pos
    if p and p.x then
        choiceBox:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
    else
        if DWE.WheelLeft() then
            choiceBox:SetPoint("TOPRIGHT", UIParent, "CENTER", -170, 80)
        else
            choiceBox:SetPoint("TOPLEFT", UIParent, "CENTER", 170, 80)
        end
    end
    DWE.SetGripCorner(choiceBox, p and p.x and p.point or (DWE.WheelLeft() and "TOPRIGHT" or "TOPLEFT"))
end

function DWE.SaveTextPosition()
    if DWE.FramedFixed() then DWE.FramedSave("text") return end
    local ok, point, rel, relPoint, x, y = pcall(textBox.GetPoint, textBox)
    if ok and point and (rel == nil or rel == UIParent) then
        DialogueWheelE_TextPos = { point = point, relPoint = relPoint, x = x, y = y }
        DWE.SetGripCorner(textBox, point)
    end
end
-- Place par defaut des themes en cadre : coin bas gauche du texte, ecart au centre de l'ecran.
-- (Nearyn, 07/12 : bord gauche des cadres a 1780 et bas du texte a 611 sur son ecran
-- 2867 x 1200, d'apres ses places a la main et ses captures.)
DWE.FRAMED_DEFAULT = { cx = 346.7, cy = 11 }
-- Places par defaut de chaque theme en cadre, d'apres la disposition de Nearyn (08/12), en ecart
-- au centre de l'ecran : texte (coin bas gauche) et roue (coin haut gauche), bords gauches
-- dessines alignes au pixel (roue = texte - 6 : son cadre commence 6 a droite de la roue).
DWE.THEME_POS_DEFAULT = {
    arcane = { tx = 345.0, ty = 89.3, wx = 339.0, wy = 34.2 },
    custom = { tx = 329.2, ty = 71.8, wx = 323.2, wy = 35.8 },
    dark = { tx = 326.7, ty = 51.8, wx = 320.7, wy = 16.7 },
    folio = { tx = 342.5, ty = 96.8, wx = 336.5, wy = 28.3 },
    folio_dark = { tx = 344.2, ty = 94.3, wx = 338.2, wy = 31.7 },
    glass = { tx = 344.2, ty = 61.0, wx = 338.2, wy = 25.8 },
    halo = { tx = 345.9, ty = 75.2, wx = 339.9, wy = 23.3 },
    inkgold = { tx = 345.0, ty = 32.7, wx = 339.0, wy = 11.7 },
    parchment = { tx = 346.7, ty = 95.2, wx = 340.7, wy = 39.2 },
    parchment_dark = { tx = 342.5, ty = 14.3, wx = 336.5, wy = -25.8 },
    starry = { tx = 344.2, ty = 116.0, wx = 338.2, wy = 60.8 },
    sylvan = { tx = 345.0, ty = 59.3, wx = 339.0, wy = 6.7 },
    velin = { tx = 341.7, ty = 110.2, wx = 335.7, wy = 54.2 },
}

-- Le cadre de texte (et la bulle, posee sur lui hors suivi du PNJ) doit toujours avoir une place.
-- Sans position enregistree, rendre la place fixe le laissait sans aucun point : la bulle n'avait
-- plus de position et disparaissait (vu a la manette, en prenant une quete).
function DWE.EnsureTextPlaced()
    if textBox:GetNumPoints() == 0 and DWE.FramedFixed() then DWE.FramedRestore() return end
    if textBox:GetNumPoints() == 0 then
        textBox:SetPoint("TOPRIGHT", choiceBox, "TOPLEFT", -125, 110)
        DWE.SetGripCorner(textBox, "TOPRIGHT")
    end
end
function DWE.RestoreTextPosition()
    if DWE.FramedFixed() then DWE.FramedRestore() return end
    local p = DialogueWheelE_TextPos
    if p and p.x and not DWE.IsCinema() then
        textBox:ClearAllPoints()
        textBox:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
        DWE.SetGripCorner(textBox, p.point)
    end
end

--------------------------------------------------------------------------------
-- Suivi du PNJ (option "Attacher au PNJ")
--------------------------------------------------------------------------------
-- La roue et le popup sont ACCROCHES a la plaque de nom du PNJ (le cadre que le jeu place
-- au-dessus de sa tete) : c'est le jeu qui les deplace avec elle. L'addon ne mesure jamais la
-- position de la plaque : WoW Forever l'interdit ("Can't measure restricted regions").
-- Si le jeu refuse aussi l'accrochage, le suivi se coupe pour la session, sans erreur.
-- Si les plaques des PNJ amicaux sont desactivees (CVar nameplateShowFriendlyNPCs), on les
-- active le temps de la conversation en les rendant invisibles, puis on remet le reglage.
-- Sans plaque trouvable (livre, objet, donjon ou les plaques sont protegees), la roue reste
-- a sa place fixe.

local follower = CreateFrame("Frame")
follower:Hide()
local follow = {}
function DWE.FollowActive() return follower:IsShown() end
-- (diagnostic : /storytale fenetres)
function DWE.FollowState()
    return string.format("plaque=%s decroche_gps=%s place_sans_pnj=%s cote=%s", tostring(follow.plate ~= nil),
        tostring(follow.gpsDetached == true), tostring(follow.lostLaid == true), tostring(DWE.wheelSideNow))
end
local savedPlateCVar     -- valeur du joueur a remettre, si on a active les plaques
local maskedFrames = {}  -- plaques rendues invisibles par l'addon
-- Ecarts par rapport au centre de la plaque du PNJ (unites d'UIParent). Le joueur les change
-- en deplacant la roue ou le texte au clic droit pendant le suivi (DialogueWheelE_NPCOffset).
-- Ecarts a une distance de camera de reference ; ils grandissent quand on zoome et
-- rapetissent quand on dezoome, comme le PNJ a l'ecran (voir ZoomFactor).
-- wheelY : milieu de la roue (au niveau du bras). v : version du format des ecarts.
-- Cote de la roue par rapport au PNJ (option) : droite par defaut.
function DWE.WheelLeft() return DialogueWheelE_WheelSide == "left" end
-- Cote ou la roue est vraiment affichee : le GPS peut la passer de l'autre cote du PNJ (bord de
-- l'ecran). Ses encoches, son ascenseur et ses details suivent ce cote, pas seulement l'option
-- (roue a gauche mais dessinee pour la droite, Nearyn 07/12).
function DWE.WheelMirrorNow()
    if DWE.wheelSideShown ~= nil then return DWE.wheelSideShown == -1 end
    return DWE.WheelLeft()
end
local NPC_OFFSET_DEFAULT = { wheelX = 130, wheelY = -150, textX = -45, textY = -70, bubbleX = 0, bubbleY = -5, v = 4,
    -- (theme en cadre qui suit le PNJ : texte accroche au-dessus de la roue, du meme cote ;
    -- fwX, fwY = son decalage par rapport a la roue, regle en le deplacant ; Nearyn 16/12)
    fwX = 0, fwY = 0 }
local function NPCOffset()
    local o = DialogueWheelE_NPCOffset
    if type(o) ~= "table" then return NPC_OFFSET_DEFAULT end
    if o.v ~= NPC_OFFSET_DEFAULT.v then wipe(o) end -- ecarts d'une ancienne version : on repart des defauts
    for k, v in pairs(NPC_OFFSET_DEFAULT) do
        if type(o[k]) ~= "number" then o[k] = v end
    end
    return o
end
DWE.NPCOffsetGet = function() return NPCOffset() end
local dragging -- deplacement en cours pendant le suivi : { which, cx, cy, ox, oy }
local followBroken = false -- le jeu a refuse l'accrochage : plus d'essai cette session
local APPEAR_DELAY = 0.3 -- attente max de la plaque avant d'afficher la roue a sa place fixe

-- Themes en cadre (bulles decochees, ni Sans cadre ni Cinematique) : leurs grands cadres
-- ecrasaient le PNJ. Ils sont decroches : roue et texte a leur place fixe, que le joueur deplace
-- au clic droit maintenu (Nearyn 07/12 ; place par defaut fournie par Nearyn).
function DWE.FramedTheme()
    if DWE.bookMode or (DWE.IsBubbleTheme and DWE.IsBubbleTheme()) then return false end
    local th = DWE.ThemeId and DWE.ThemeId()
    return th ~= nil and th ~= "transparent" and th ~= "cinema"
end
-- Option (joueur CurseForge, 15/12) : en theme en cadre, les choix (et les recompenses dessous)
-- peuvent suivre le PNJ comme avant la 1.19.7 ; le cadre du texte garde sa place fixe, que le
-- joueur met hors de portee de la roue (tout faire suivre : le grand cadre partait hors de l'ecran,
-- video de Nearyn 15/12). 16/12 : le texte suit aussi, de l'autre cote du PNJ, et le GPS compte
-- sa largeur pour decrocher les deux a temps. La roue est alors sans habillage : une roue accrochee ne peut pas etre
-- mesuree, rien ne l'ecarte du texte ; transparente, elle gene beaucoup moins si elle le croise.
function DWE.FramedWheelFollows()
    return DialogueWheelE_FramedFollow == true and DialogueWheelE_AttachNPC ~= false
        and DWE.FramedTheme() and not DWE.CineBand()
end
local function AttachEnabled()
    -- (theme Cinematique : les choix sont dans le bandeau, pas pres du PNJ)
    return DialogueWheelE_AttachNPC ~= false and not DWE.CineBand()
        and (not DWE.FramedTheme() or DialogueWheelE_FramedFollow == true)
end
DWE.AttachEnabled = AttachEnabled

local function Check(fn, ...)
    if not fn then return false end
    local ok, res = pcall(fn, ...)
    return ok and res == true
end

local function PlateToken(plate)
    return plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
end

local function UsablePlate(plate)
    return plate and not (plate.IsForbidden and plate:IsForbidden()) and plate:IsVisible()
end

local function GetPlates()
    return C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
end

-- PNJ de la conversation : son GUID est retenu, car a la manette le jeu peut retirer l'unite
-- "npc" a l'ouverture d'une quete alors que la conversation continue.
DWE.lastNPC = { guid = nil, t = 0 }
function DWE.RememberNPC()
    if not (UnitGUID and Check(UnitExists, "npc")) then return end
    local guid = DWE.NpcGUID()
    if guid then DWE.lastNPC.guid = guid DWE.lastNPC.t = GetTime and GetTime() or 0 end
end
function DWE.LastNPCGUID() return DWE.lastNPC.guid end

-- /storytale followlog : journal du suivi du PNJ dans le chat.
function DWE.FLog(msg)
    if not DWE.followLog then return end
    local t = GetTime and string.format("%.2f", GetTime() % 1000) or ""
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[ST suivi " .. t .. "]|r " .. tostring(msg))
end
do
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "GOSSIP_SHOW", "GOSSIP_CLOSED",
        "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED", "QUEST_GREETING", "CVAR_UPDATE",
        "PLAYER_TARGET_CHANGED", "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_FRIEND_CHANGED" }) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function(_, e, a, b)
        if not DWE.followLog then return end
        if e == "CVAR_UPDATE" then
            if tostring(a):lower():find("nameplate") then DWE.FLog("CVar " .. tostring(a) .. "=" .. tostring(b)) end
            return
        end
        local extra = ""
        if e:find("NAME_PLATE") then
            local ok, n = pcall(UnitName, a)
            local okN, isN = pcall(UnitIsUnit, a, "npc")
            extra = " " .. tostring(a) .. " " .. tostring(ok and n) .. (okN and isN and " (PNJ)" or "")
        end
        local function U(u)
            local okE, ex = pcall(UnitExists, u)
            local okI, isN = pcall(UnitIsUnit, u, "npc")
            local okP, pl = pcall(C_NamePlate.GetNamePlateForUnit, u)
            return tostring(okE and ex) .. (okI and isN and "(PNJ)" or "") .. (okP and pl and "+plaque" or "")
        end
        DWE.FLog(e .. extra .. " | npc=" .. tostring(UnitExists and UnitExists("npc"))
            .. " cible=" .. U("target") .. " vise=" .. U("softinteract") .. " allie=" .. U("softfriend"))
    end)
end

function DWE.PlateForUnit(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if ok and UsablePlate(plate) then return plate end
end

local function FindNPCPlate()
    if Check(UnitExists, "npc") then
        DWE.RememberNPC()
        for _, plate in ipairs(GetPlates()) do
            if UsablePlate(plate) and Check(UnitIsUnit, PlateToken(plate), "npc") then return plate end
        end
        -- A la manette, la plaque du PNJ peut etre celle de l'interaction (hors de la liste).
        local direct = DWE.PlateForUnit("npc")
        if direct then return direct end
    end
    -- Plaque d'interaction ou cible : meme PNJ que celui retenu ?
    local guid0 = DWE.lastNPC.guid
    if guid0 and UnitGUID then
        for _, u in ipairs({ "softinteract", "target" }) do
            local ok, g = pcall(UnitGUID, u)
            if ok and g == guid0 then
                local pl = DWE.PlateForUnit(u)
                if pl then return pl end
            end
        end
        local pl = DWE.PlateForUnit("softinteract")
        if pl then
            local ok, g = pcall(UnitGUID, PlateToken(pl))
            if ok and g == guid0 then return pl end
        end
    end
    if Check(UnitExists, "npc") then return nil end
    -- Plus d'unite "npc" : on retrouve le meme PNJ par son GUID (conversation recente seulement).
    local guid = DWE.lastNPC.guid
    if not (guid and UnitGUID) then return nil end
    if GetTime and GetTime() - DWE.lastNPC.t > 600 then return nil end
    for _, plate in ipairs(GetPlates()) do
        if UsablePlate(plate) then
            local ok, g = pcall(UnitGUID, PlateToken(plate))
            if ok and g == guid then return plate end
        end
    end
end

-- Plaques activees par l'addon : on cache celles des unites amicales (on ne garde que leur
-- position). Les plaques d'ennemis ne sont jamais touchees.
-- Nom seul : un PNJ (pas le PNJ de la conversation, pas un objet) pendant le reglage "plaques
-- proches" de la manette.
function DWE.NameOnlyWanted(token)
    if not (DWE.softSaved and DWE.softSaved.nameplateShowAll) or not token then return false end
    if not Check(UnitExists, token) or Check(UnitIsUnit, token, "npc") then return false end
    -- Le PNJ de la conversation (l'unite "npc" disparait un instant entre gossip et quete) : sa
    -- plaque reste cachee, la bulle est au-dessus de lui.
    local okG, g = pcall(UnitGUID, token)
    if okG and g and g == DWE.lastNPC.guid then return false end
    if Check(UnitIsPlayer, token) or Check(UnitCanAttack, "player", token) then return false end
    return true
end

-- Cache tout sauf le texte du nom ; retourne la liste des elements caches (pour les rendre).
function DWE.PlateNameOnly(uf)
    local name = uf.name or uf.Name
    if not (name and name.GetObjectType) then return nil end
    local parts, n = { desc = "" }, 0
    local function Hide(r)
        if r == name or not r or not r.GetAlpha or not r.SetAlpha then return end
        local okA, a = pcall(r.GetAlpha, r)
        if okA and a and a > 0 and pcall(r.SetAlpha, r, 0) then
            parts[#parts + 1] = { r, a }
            n = n + 1
        end
    end
    local okC, children = pcall(function() return { uf:GetChildren() } end)
    if okC then for _, c in ipairs(children) do
        -- Un enfant qui porte le nom n'est pas cache en entier : seulement ses autres elements.
        local okP, par = pcall(name.GetParent, name)
        if okP and par == c then
            local okR, regs = pcall(function() return { c:GetRegions() } end)
            if okR then for _, r in ipairs(regs) do Hide(r) end end
        else
            Hide(c)
        end
    end end
    local okR, regs = pcall(function() return { uf:GetRegions() } end)
    if okR then for _, r in ipairs(regs) do Hide(r) end end
    if uf:GetAlpha() ~= 1 then uf:SetAlpha(1) end
    parts.name, parts.uf = name, uf
    parts.desc = n .. " element(s) caches"
    return parts
end

-- Titre d'un PNJ ("<Innkeeper Assistant>") lu dans son infobulle (2e ligne, si ce n'est pas le niveau).
function DWE.NPCTitle(token)
    local tip = DWE.titleTip
    if not tip then
        local ok, t = pcall(CreateFrame, "GameTooltip", "DWE_TitleScanTip", nil, "GameTooltipTemplate")
        if not ok or not t then return nil end
        tip, DWE.titleTip = t, t
    end
    local line
    pcall(function()
        tip:SetOwner(WorldFrame, "ANCHOR_NONE")
        tip:SetUnit(token)
        local fs = _G["DWE_TitleScanTipTextLeft2"]
        line = fs and fs:GetText()
        tip:Hide()
    end)
    if type(line) ~= "string" or line == "" then return nil end
    local lvl = type(LEVEL) == "string" and LEVEL or "Level"
    if line:find(lvl, 1, true) or line:find("%d") then return nil end
    return line
end

-- Un texte pose sur une plaque touche-t-il notre texte, la roue, la bulle ou le narrateur ?
-- (comparaison en pixels d'ecran : la plaque n'a pas l'echelle de l'interface)
function DWE.ScreenRect(f)
    local okL, l, b, w, h = pcall(function() return f:GetLeft(), f:GetBottom(), f:GetWidth(), f:GetHeight() end)
    if not (okL and l and b and w and h) then return nil end
    local okS, sc = pcall(f.GetEffectiveScale, f)
    sc = (okS and type(sc) == "number" and sc > 0) and sc or 1
    return l * sc, b * sc, (l + w) * sc, (b + h) * sc
end
function DWE.OverOurUI(fs)
    local l1, b1, r1, t1 = DWE.ScreenRect(fs)
    if not l1 then return false end
    local narr = rawget(_G, "StorytaleNarratorFrame")
    for _, f in ipairs({ textBox, choiceBox, DWE.bubble, narr }) do
        local okV, vis = pcall(function() return f and f:IsVisible() and (f:GetEffectiveAlpha() or 0) > 0.05 end)
        if okV and vis then
            local l2, b2, r2, t2 = DWE.ScreenRect(f)
            if l2 and l1 < r2 and r1 > l2 and b1 < t2 and t1 > b2 then return true end
        end
    end
    return false
end

-- Revu 20 fois par seconde : le nom n'est redessine qu'a l'arrivee de sa plaque, avant que notre
-- texte n'apparaisse (il restait par-dessus, Nearyn 07/12).
do
    local drv, acc = CreateFrame("Frame"), 0
    drv:SetScript("OnUpdate", function(_, dt)
        acc = acc + dt
        if acc < 0.05 then return end
        acc = 0
        for _, fs in pairs(DWE.ownNames or {}) do
            local okS, shown = pcall(fs.IsShown, fs)
            if okS and shown then
                local want = (DWE.NamesHidden and DWE.NamesHidden()) and 0 or 1
                if want == 1 and DWE.OverOurUI(fs) then want = 0 end
                local okA, a = pcall(fs.GetAlpha, fs)
                if okA and a ~= want then pcall(fs.SetAlpha, fs, want) end
            end
        end
    end)
    DWE.nearNameDriver = drv
end

-- Taille du nom imitant le nom habituel des PNJ (reglable : /run DWE.NEAR_NAME_SIZE = 40).
DWE.NEAR_NAME_SIZE = 40
DWE.NEAR_NAME_Y = -26 -- decalage vertical (reglable : /run DWE.NEAR_NAME_Y = -20)
DWE.ownNames = setmetatable({}, { __mode = "k" })
-- Le nom habituel d'un PNJ grossit quand la camera s'approche, puis ne rapetisse plus au-dela
-- d'un certain recul. Mesure sur captures (Tannok, largeur du nom) : 560 px au zoom 1,9 ;
-- 261 px au zoom 6,4 ; ~200 px de loin (taille minimale, zoom 50 et zoom ~15). Notre texte : ~7,4 px par point.
-- Taille = 281 / (zoom + 1,6) (recale sur la capture au zoom 1,5), au moins 26,7 (de loin) ; NEAR_NAME_SIZE (40 = reference) l'ajuste.
function DWE.NearNameSize()
    local okZ, z = pcall(GetCameraZoom)
    z = (okZ and type(z) == "number") and z or 6
    -- (+15 % : PNJ voisin colle au joueur, cas le plus courant ; mesure sur captures proche et habituelle.)
    local size = math.max(281 / (z + 1.6) * 1.15, 26.7) * (DWE.NEAR_NAME_SIZE / 40)
    -- (camera tout pres : le nom devenait enorme, 01/12 ; plafonne a la taille d'un nom proche)
    local cap = 58 * (DWE.NEAR_NAME_SIZE / 40) -- (zoom 4 : au-dela, le nom du jeu ne grandit plus a ce point)
    if size < 12 then size = 12 elseif size > cap then size = cap end
    return size
end
-- Habille un texte a nous, pose sur le nom de la plaque (cache), comme le nom habituel du PNJ :
-- police du jeu, vert vif (jaune si neutre), ombre, titre en dessous, sans limite de largeur.
function DWE.PlateNameStyle(parts, token)
    local name = parts and parts.name
    if not name then return end
    local okN, nm = pcall(UnitName, token)
    if not (okN and type(nm) == "string" and nm ~= "") then return end
    if parts.titleFor ~= token then
        parts.titleFor, parts.title = token, DWE.NPCTitle(token)
    end
    local uf = parts.uf
    local fs = uf and DWE.ownNames[uf]
    if uf and not fs then
        local okC, f = pcall(uf.CreateFontString, uf, nil, "OVERLAY")
        if not okC or not f then return end
        fs, DWE.ownNames[uf] = f, f
    end
    if not fs then return end
    if not parts.nameHidden then
        local okA, a = pcall(name.GetAlpha, name)
        if pcall(name.SetAlpha, name, 0) then parts[#parts + 1] = { name, okA and a or 1 } end
        parts.nameHidden = true
    end
    -- Le jeu redessine parfois la plaque (fermeture de la quete...) et rend visibles son petit nom
    -- et sa barre : tout ce que nous avons cache le reste, a chaque image.
    for _, e in ipairs(parts) do
        local okA, a = pcall(e[1].GetAlpha, e[1])
        if okA and a and a > 0 then pcall(e[1].SetAlpha, e[1], 0) end
    end
    local font = "Fonts\\FRIZQT__.TTF"
    local size = DWE.NearNameSize()
    if not fs.dweInit or fs.dweY ~= DWE.NEAR_NAME_Y then
        fs.dweInit, fs.dweY, fs.dweSize = true, DWE.NEAR_NAME_Y, nil
        -- Les plaques non ciblees sont semi-transparentes : le nom habituel, lui, ne l'est pas.
        if fs.SetIgnoreParentAlpha then pcall(fs.SetIgnoreParentAlpha, fs, true) end
        -- Le nom habituel a des traits plus epais et presque pas d'ombre noire : une "ombre"
        -- verte decalee d'un pixel epaissit les traits comme lui (mesure sur captures).
        pcall(fs.SetShadowOffset, fs, 1, -1)
        pcall(fs.SetJustifyH, fs, "CENTER")
        pcall(fs.SetSpacing, fs, 0)
        pcall(fs.ClearAllPoints, fs)
        pcall(fs.SetPoint, fs, "BOTTOM", name, "BOTTOM", 0, DWE.NEAR_NAME_Y)
        -- Taille continue (sans paliers) si le jeu sait mettre un texte a l'echelle.
        fs.dweScaled = fs.SetTextScale and pcall(fs.SetFont, fs, font, 40, "") and pcall(fs.SetTextScale, fs, 1)
    end
    if fs.dweScaled then
        if not fs.dweSize or math.abs(fs.dweSize - size) > 0.05 then
            fs.dweSize = size
            pcall(fs.SetTextScale, fs, size / 40)
        end
    else
        local rs = math.floor(size + 0.5)
        if fs.dweSize ~= rs then fs.dweSize = rs pcall(fs.SetFont, fs, font, rs, "") end
    end
    local text = parts.title and (nm .. "\n<" .. parts.title .. ">") or nm
    if fs.dweText ~= text then fs.dweText = text pcall(fs.SetText, fs, text) end
    local r, g, b = 0, 1, 0 -- vert pur, comme le nom habituel (mesure : 0, 251, 0)
    local okR, react = pcall(UnitReaction, token, "player")
    if okR and react == 4 then r, g, b = 1, 1, 0 end
    pcall(fs.SetTextColor, fs, r, g, b, 1)
    pcall(fs.SetShadowColor, fs, r, g, b, 1)
    if not fs:IsShown() then fs:Show() end
    -- "Cacher l'interface" : notre nom (qui ignore la transparence de la plaque) s'efface aussi.
    local want = (DWE.NamesHidden and DWE.NamesHidden()) and 0 or 1
    -- (le nom d'un PNJ voisin passait par-dessus notre texte ou la roue : la plaque est dessinee
    -- au-dessus de l'interface. Il s'efface quand il les touche ; Nearyn 07/12)
    if want == 1 and DWE.OverOurUI and DWE.OverOurUI(fs) then want = 0 end
    if fs:GetAlpha() ~= want then pcall(fs.SetAlpha, fs, want) end
    -- Journal : de quoi caler la taille sur la distance de la camera (le nom habituel en depend).
    if DWE.followLog and parts.loggedFor ~= token then
        parts.loggedFor = token
        local okZ, z = pcall(GetCameraZoom)
        local function cv(k) local ok, v = pcall(GetCVar, k) return ok and tostring(v) or "?" end
        DWE.FLog(("nom maquille : %s | zoom camera=%s | taille=%s | echelle plaques min=%s max=%s dist=%s"):format(
            nm, tostring(okZ and z and string.format("%.2f", z)), string.format("%.1f", DWE.NearNameSize()),
            cv("nameplateMinScale"), cv("nameplateMaxScale"), cv("nameplateMinScaleDistance")))
    end
end

function DWE.PlateRestoreParts(uf, parts)
    if type(parts) ~= "table" then return end
    for _, e in ipairs(parts) do pcall(e[1].SetAlpha, e[1], e[2]) end
    local fs = DWE.ownNames[uf]
    if fs then fs:Hide() end
end

-- Plaques dessinees par un addon (DaylightUI, et d'autres) : leur cadre est un enfant de la
-- plaque, a cote du cadre du jeu (UnitFrame) qu'elles cachent elles-memes. Cacher le cadre du jeu
-- ne suffisait pas : le nom du PNJ restait sous la bulle (vu le 30/11). Ces cadres-la sont
-- effaces aussi, a chaque image (l'addon remet leur opacite), puis rendus a la fin.
DWE.maskedKids = DWE.maskedKids or {} -- cadre d'addon sur une plaque -> { plate, alpha d'origine }
function DWE.MaskPlateKids(plate, uf, hide)
    local okK, kids = pcall(function() return { plate:GetChildren() } end)
    if not okK then return end
    for _, k in ipairs(kids) do
        if k ~= uf and not (k.IsForbidden and k:IsForbidden()) then
            local info = DWE.maskedKids[k]
            if hide then
                if not info then
                    local a = k:GetAlpha()
                    if type(a) ~= "number" or (issecretvalue and issecretvalue(a)) then a = 1 end
                    info = { plate = plate, alpha = a }
                    DWE.maskedKids[k] = info
                end
                info.plate = plate
                if k:GetAlpha() ~= 0 then pcall(k.SetAlpha, k, 0) end
            elseif info then
                pcall(k.SetAlpha, k, info.alpha)
                DWE.maskedKids[k] = nil
            end
        end
    end
end
function DWE.UnmaskPlateKids(onlyGone)
    for k, info in pairs(DWE.maskedKids) do
        local okS, shown = pcall(function() return info.plate:IsShown() end)
        if not onlyGone or not (okS and shown) then
            pcall(k.SetAlpha, k, info.alpha)
            DWE.maskedKids[k] = nil
        end
    end
end
local function MaskFriendlyPlates()
    if not (savedPlateCVar or DWE.savedShowAll) then return end
    for _, plate in ipairs(GetPlates()) do
        local uf = plate.UnitFrame
        if uf and not (uf.IsForbidden and uf:IsForbidden()) then
            local tokenK = PlateToken(plate)
            local hideK
            if tokenK and DWE.plateSeen then
                local okG, g = pcall(UnitGUID, tokenK)
                local okS, seen = pcall(function() return okG and g and DWE.plateSeen[g] end)
                hideK = not (okS and seen)
            elseif tokenK then
                hideK = not Check(UnitCanAttack, "player", tokenK)
            end
            DWE.MaskPlateKids(plate, uf, hideK)
            local token = PlateToken(plate)
            -- Rien ne doit changer a l'ecran : les plaques que le joueur voyait avant la
            -- conversation restent visibles, celles apparues a cause de nos reglages sont cachees.
            local hide
            if token and DWE.plateSeen then
                local okG, g = pcall(UnitGUID, token)
                local okS, seen = pcall(function() return okG and g and DWE.plateSeen[g] end)
                hide = not (okS and seen)
            elseif token then
                hide = not Check(UnitCanAttack, "player", token)
            end
            -- Les cadres de plaques sont reutilises : on reevalue a chaque passage.
            local want = hide and DWE.NameOnlyWanted(token)
            if type(maskedFrames[uf]) == "table" and not want then
                DWE.PlateRestoreParts(uf, maskedFrames[uf])
                maskedFrames[uf] = hide and true or nil
                if hide then uf:SetAlpha(0) else uf:SetAlpha(1) end
            end
            if want and type(maskedFrames[uf]) ~= "table" then
                -- PNJ voisin qui recoit une plaque a cause du reglage "plaques proches" (manette) :
                -- le jeu cache alors son nom habituel ; on garde le nom de la plaque, le reste est cache.
                local parts = DWE.PlateNameOnly(uf)
                if parts then
                    maskedFrames[uf] = parts
                    if DWE.followLog then DWE.FLog("plaque reduite au nom : " .. tostring(select(2, pcall(UnitName, token))) .. " (" .. tostring(token) .. ") " .. tostring(parts.desc)) end
                end
            end
            if hide and type(maskedFrames[uf]) == "table" then
                DWE.PlateNameStyle(maskedFrames[uf], token) -- le jeu peut remettre son style : on le reapplique
            elseif hide then
                if uf:GetAlpha() ~= 0 then uf:SetAlpha(0) end
                if not maskedFrames[uf] and DWE.followLog then
                    local okN, n = pcall(UnitName, token)
                    DWE.FLog("plaque cachee : " .. tostring(okN and n) .. " (" .. tostring(token) .. ")")
                end
                maskedFrames[uf] = true
            elseif maskedFrames[uf] then
                DWE.PlateRestoreParts(uf, maskedFrames[uf])
                uf:SetAlpha(1)
                maskedFrames[uf] = nil
            end
        end
    end
end

local function UnmaskPlates(onlyGone)
    DWE.UnmaskPlateKids(onlyGone)
    for uf, parts in pairs(maskedFrames) do
        local gone = true
        if onlyGone then
            -- Plaque encore portee par une unite : le jeu va la retirer (reglages remis) ; la
            -- rendre visible maintenant la faisait apparaitre un instant a la fin de la conversation.
            -- Le jeu efface l'unite de la plaque un instant avant de la cacher : on attend qu'elle
            -- soit cachee, puis encore un peu (sinon son petit nom d'origine se voyait un instant).
            local plate = uf:GetParent()
            local okS, shown = pcall(function() return plate and plate:IsShown() end)
            gone = false
            if not (okS and shown) then
                local now = GetTime and GetTime() or 0
                DWE.goneAt = DWE.goneAt or setmetatable({}, { __mode = "k" })
                DWE.goneAt[uf] = DWE.goneAt[uf] or now
                gone = now - DWE.goneAt[uf] >= 0.15
            elseif DWE.goneAt then
                DWE.goneAt[uf] = nil
            end
        end
        if not gone and type(parts) == "table" and uf:GetAlpha() ~= 0 then
            -- Fin de conversation : le jeu remet ses reglages et redessine les plaques encore la
            -- (leur petit nom revenait un instant). La plaque entiere est cachee ; notre nom, qui
            -- ignore la transparence de la plaque, reste affiche jusqu'a ce qu'elle disparaisse.
            uf:SetAlpha(0)
        end
        if gone then
            DWE.PlateRestoreParts(uf, parts)
            uf:SetAlpha(1)
            maskedFrames[uf] = nil
            if DWE.goneAt then DWE.goneAt[uf] = nil end
        end
    end
end
-- Fin de conversation : chaque plaque cachee est rendue quand le jeu l'a retiree (au plus 1,5 s).
function DWE.UnmaskWhenGone(stillMasking)
    local t = 0
    local function Step()
        if stillMasking() then return end -- une conversation a repris : elle garde ses plaques
        t = t + 0.05
        UnmaskPlates(t < 1.5)
        if (next(maskedFrames) or next(DWE.maskedKids)) and t < 1.5 then C_Timer.After(0.05, Step) end
    end
    C_Timer.After(0.05, Step)
end

DWE.PLATE_INSETS = { "nameplateOtherTopInset", "nameplateOtherBottomInset", "nameplateLargeTopInset", "nameplateLargeBottomInset" }
local function SetFriendlyPlates(on)
    if not (GetCVar and SetCVar) or InCombatLockdown() then return end
    -- Aucun reglage des plaques n'est plus change en conversation : activer les plaques des PNJ
    -- amicaux changeait l'affichage des noms de TOUS les PNJ autour. Storytale n'utilise plus
    -- que la plaque que le jeu donne deja au PNJ a qui l'on parle.
    if on then
        local cur = GetCVar("nameplateShowFriendlyNPCs")
        if cur and cur ~= "1" then
            savedPlateCVar = cur
            SetCVar("nameplateShowFriendlyNPCs", "1")
        end
        -- "Toujours afficher les plaques" coupe : a la manette, la plaque du PNJ n'existait que
        -- comme cible d'interaction et le jeu la retirait a l'ouverture d'une quete.
        -- (Comme en 1.7.0 : seulement les plaques des PNJ amicaux. "Toujours afficher les
        -- plaques" faisait apparaitre celles de tous les PNJ autour.)
        -- Plaques retenues au bord de l'ecran : un PNJ au-dessus de l'ecran (camera vers le sol) ou
        -- en dessous garde sa plaque collee au bord, et la bulle et la roue la suivaient la-haut
        -- (video de Nearyn 17/12). Pendant la conversation, une plaque hors de l'ecran disparait :
        -- Storytale passe alors a la disposition sans PNJ. Valeurs du joueur rendues a la fin.
        for _, k in ipairs(DWE.PLATE_INSETS) do
            local okC, cur = pcall(GetCVar, k)
            if okC and cur and tonumber(cur) ~= -1 then
                DWE.softSaved = DWE.softSaved or {}
                if DWE.softSaved[k] == nil then DWE.softSaved[k] = cur end
                pcall(SetCVar, k, "-1")
            end
        end
        -- Garde la valeur du joueur meme apres un /reload ou une deconnexion en pleine conversation.
        if savedPlateCVar or DWE.savedShowAll or DWE.softSaved then
            DialogueWheelE_PlateRestore = { friendly = savedPlateCVar, all = DWE.savedShowAll, alpha = DWE.plateAlphaSaved, soft = DWE.softSaved }
        end
    elseif savedPlateCVar or DWE.savedShowAll or DWE.softSaved then
        -- Avant de rendre ses reglages au jeu : les plaques reduites au nom sont cachees en entier
        -- (le jeu les redessine aussitot et leur petit nom revenait un instant). Notre nom, qui
        -- ignore la transparence de la plaque, reste jusqu'a ce que le jeu la retire.
        -- Notre nom est cache aussi : la plaque rapetisse en disparaissant et il rapetissait avec.
        for uf, parts in pairs(maskedFrames) do
            if type(parts) == "table" then
                pcall(uf.SetAlpha, uf, 0)
                local fs = DWE.ownNames[uf]
                if fs then fs:Hide() end
            end
        end
        if DWE.softSaved then
            for k, v in pairs(DWE.softSaved) do pcall(SetCVar, k, v) end
            DWE.softSaved = nil
        end
        if DWE.savedShowAll then
            SetCVar("nameplateShowAll", DWE.savedShowAll)
            DWE.savedShowAll = nil
        end
        -- Opacite rendue un instant apres, une fois les plaques retirees.
        local alpha = DWE.plateAlphaSaved
        DWE.plateAlphaSaved = nil
        if alpha then
            DWE.plateAlphaPending = alpha
            local function Back()
                if DWE.plateAlphaPending ~= alpha then return end -- reprise par une conversation
                DWE.plateAlphaPending = nil
                for k, v in pairs(alpha) do pcall(SetCVar, k, v) end
            end
            if C_Timer and C_Timer.After then C_Timer.After(0.2, Back) else Back() end
        end
        -- D'abord retirer les plaques, ensuite seulement leur rendre leur opacite (sinon elles
        -- reapparaissent une image avant de disparaitre).
        if savedPlateCVar then SetCVar("nameplateShowFriendlyNPCs", savedPlateCVar) end
        savedPlateCVar = nil
        DialogueWheelE_PlateRestore = nil
        if C_Timer and C_Timer.After then
            DWE.UnmaskWhenGone(function() return savedPlateCVar or DWE.savedShowAll end)
        else
            UnmaskPlates()
        end
    end
end

-- Appele a la sortie de combat si le reglage n'a pas pu etre remis pendant le combat.
-- Au chargement : reglages des plaques laisses changes par une session coupee en conversation.
function DWE.RestoreLeftoverPlates()
    local r = DialogueWheelE_PlateRestore
    if type(r) ~= "table" or not SetCVar or (InCombatLockdown and InCombatLockdown()) then return end
    if r.friendly then pcall(SetCVar, "nameplateShowFriendlyNPCs", r.friendly) end
    if r.all then pcall(SetCVar, "nameplateShowAll", r.all) end
    if type(r.alpha) == "table" then for k, v in pairs(r.alpha) do pcall(SetCVar, k, v) end end
    if type(r.soft) == "table" then for k, v in pairs(r.soft) do pcall(SetCVar, k, v) end end
    DialogueWheelE_PlateRestore = nil
end

function DWE.RestoreNameplateCVar()
    if not choiceBox:IsShown() then SetFriendlyPlates(false) end
end

function DWE.IsFollowingNPC()
    return follow.plate ~= nil
end

local function Reveal()
    if follow.revealed then return end
    -- Laisse passer quelques images apres l'ouverture : les polices sont pretes, la roue est
    -- remise en page (largeurs, barre de defilement) avant d'apparaitre, sans sursaut visible.
    if (follow.wait or 0) < 0.05 then return end
    follow.revealed = true
    if DWE.choiceBox:IsShown() then DWE.UpdateVisuals() end
    choiceBox:SetAlpha(1)
    textBox:SetAlpha(1)
    if DWE.bubble then DWE.bubble:SetAlpha(1) end
end

-- Donjons et raids : le jeu interdit aux addons les plaques des PNJ amicaux (depuis la 7.2, Classic
-- et Forever compris) ; on ne peut pas suivre leur tete. Plutot qu'une bulle dont la pointe montre
-- le vide, une mise en page voulue : bulle sans pointe centree, roue juste en dessous.
-- (DWE.instanceLayout = false pour revenir a la place fixe habituelle)
function DWE.InInstanceLayout()
    if DWE.instanceLayout == false or not IsInInstance then return false end
    local ok, inside = pcall(IsInInstance)
    return ok and inside and true or false
end
-- Meme disposition que PNJ hors champ (bulle centree sur les choix, au-dessus des barres), avec
-- ses propres ecarts deplacables : DialogueWheelE_InstOff (01/12, demande de Nearyn).
function DWE.RelayLost()
    if follow.lostLaid and not follow.plate then DWE.LostLayout(follow.layInst) end
end
function DWE.InstanceLayout() return DWE.LostLayout(true) end
-- PNJ sorti du champ en pleine conversation : on ne peut pas savoir de quel cote il est (le jeu
-- ne laisse pas lire la place de sa plaque, 01/12). Disposition neutre et rangee : bulle et choix
-- sans pointes, centres, juste au-dessus des barres d'action (demande de Nearyn, 01/12).
function DWE.BarsTop()
    local top = 0
    for _, n in ipairs({ "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "StanceBar", "PetActionBar",
        "MainMenuBarArtFrame", "OverrideActionBar", "PossessBar", "MainActionBar" }) do
        local f = rawget(_G, n)
        if f and f.IsVisible and f:IsVisible() then
            local okT, t = pcall(f.GetTop, f)
            local okS, s1 = pcall(f.GetEffectiveScale, f)
            if okT and type(t) == "number" then
                t = t * ((okS and type(s1) == "number" and s1) or 1) / (UIParent:GetEffectiveScale() or 1)
                if t > top and t < (UIParent:GetHeight() or 768) * 0.5 then top = t end
            end
        end
    end
    return top
end
function DWE.SetWheelNoTail(on)
    on = on and true or nil
    if DWE.wheelNoTail == on then return end
    DWE.wheelNoTail = on
    if DWE.UpdateVisuals then pcall(DWE.UpdateVisuals) end
end
-- (deplacable fenetres debloquees : ecarts gardes dans DialogueWheelE_LostOff = { wx, wy, bx, by } ;
-- sans reglage du joueur, la place choisie par Nearyn, fournie avec l'addon). La bulle est toujours
-- centree sur les choix (leur largeur change d'un dialogue a l'autre) : seul son ecart vertical
-- "by" lui est propre ; la deplacer de cote deplace l'ensemble.
-- La bulle suit la roue (ecarts de la bulle comptes depuis la roue, v=2). Ecarts propres a chaque
-- groupe de themes (DWE.ThemeGroup), les bulles a part (demande de Nearyn, 01/12).
-- Places fournies avec l'addon : celles de Nearyn (01/12). Bulles : LOST/INST ; themes en cadre,
-- Sans cadre et Cinematique : par groupe (les memes en donjon et PNJ hors champ).
DWE.LOST_OFF_DEFAULT = { wx = -98, wy = -45, by = -11 }
DWE.INST_OFF_DEFAULT = { wx = -12, wy = -33, by = -10 }
DWE.THEME_OFF_DEFAULT = setmetatable({
    cinema = { wx = -6, wy = -34, by = 0 },
    transparent = { wx = -15, wy = -49, by = -12 },
    flat = { wx = -8, wy = -45, by = 6 },
    glass = { wx = -8, wy = -45, by = 5 },
    halo = { wx = -2, wy = -75, by = -19 },
    inkgold = { wx = -7, wy = -59, by = -7 },
    illum = { wx = -18, wy = -45, by = 18 },
    folio = { wx = -16, wy = -59, by = 15 },
    parchment = { wx = -3, wy = -55, by = 13 },
    parchment_dark = { wx = -11, wy = -54, by = 12 },
    frame = { wx = 1, wy = -48, by = 3 },
    dui = { wx = -16, wy = -59, by = 15 }, -- (pas regle : comme Folio, parchemin de meme forme)
}, { __index = function() return DWE.INST_OFF_DEFAULT end })
-- Largeur du texte fournie avec l'addon, par groupe de themes en cadre (celle de Nearyn, 01/12).
DWE.TEXTW_DEFAULT = { flat = 408, halo = 390, illum = 401, parchment_dark = 342, folio = 389, glass = 398,
    parchment = 505, transparent = 551, inkgold = 438, dui = 389 }
-- Groupe de themes qui partagent une place (et, en cadre, une largeur de texte) ; nil = les bulles.
function DWE.ThemeGroup()
    local th = DWE.ThemeId and DWE.ThemeId()
    if th == "cinema" or th == "transparent" then return th end
    if DWE.IsBubbleTheme and DWE.IsBubbleTheme() then return nil end
    -- En cadre, ne partagent une place (et une largeur) que les themes au cadre de meme forme
    -- (demande de Nearyn, 01/12) ; les autres, chacun la sienne.
    return DWE.FRAME_GROUP[th] or th or "frame"
end
DWE.FRAME_GROUP = {
    velin = "illum", arcane = "illum", sylvan = "illum", starry = "illum", -- cadre peint, memes marges
    folio = "folio", folio_dark = "folio",                               -- meme feuillet, version nuit
    dui_brown = "dui", dui_dark = "dui",                                 -- parchemins de DialogueUI
    dark = "flat", custom = "flat",                                      -- fond uni avec bordure
}
-- Largeur du texte choisie avec la poignee : une par groupe de themes en cadre (01/12).
function DWE.TextWGet()
    if type(DialogueWheelE_TextWs) ~= "table" then
        DialogueWheelE_TextWs = {}
        -- (ancienne largeur commune a tous les themes : gardee pour tous, sauf reglage du groupe)
        if tonumber(DialogueWheelE_TextW) then DialogueWheelE_TextWs.all = tonumber(DialogueWheelE_TextW) end
        if tonumber(DialogueWheelE_CineTextW) then DialogueWheelE_TextWs.cinema = tonumber(DialogueWheelE_CineTextW) end
        DialogueWheelE_TextW, DialogueWheelE_CineTextW = nil, nil
    end
    local g = DWE.ThemeGroup() or "frame"
    local v = tonumber(DialogueWheelE_TextWs[g]) or tonumber(DialogueWheelE_TextWs.all) or DWE.TEXTW_DEFAULT[g]
    -- (cadres : jamais plus large que le maximum, meme une largeur deja enregistree, 08/12)
    if v and g ~= "cinema" and DWE.FRAME_MAX_W then v = math.min(v, DWE.FRAME_MAX_W) end
    return v
end
function DWE.TextWSet(w)
    DWE.TextWGet()
    DialogueWheelE_TextWs[DWE.ThemeGroup() or "frame"] = w
end
-- (choisi au debut de la conversation et garde jusqu'a la fin : deplacer la roue a la souris
-- pendant une conversation a la manette range bien la place "manette")
-- Mode manette du jeu active : ses barres remplacent celles de Blizzard (Nearyn 06/12), donc la
-- place manette, des le debut de la conversation.
function DWE.LostPadMode()
    return (DWE.GamePadOn and DWE.GamePadOn()) and true or false
end

-- Hauteur de depart a la manette (fraction de l'ecran, depuis le bas) : au-dessus de ses barres.
-- Place par defaut a la manette : celle reglee par Nearyn le 06/12 (centree au-dessus de ses
-- barres manette, ecran de 768 de haut : bas de la roue a 0,0974 de la hauteur, ecarts ci-dessous).
-- 17/12 : le bloc passait sur les barres manette (Nearyn) : bas de la roue au-dessus d'elles.
DWE.PAD_LOST_BASE = 0.30
DWE.PAD_LOST_BASE_V3 = 0.0974 -- (hauteur de depart jusqu'au 17/12 : places deja reglees, converties)
DWE.PAD_LOST_OLD_BASE = 0.6 -- (premiere version du 06/12 : places deja reglees, converties)
DWE.LOST_OFF_PAD_DEFAULT = { wx = -13, wy = 0, by = -13 }
-- (themes en cadre a la manette : leurs ecarts du clavier, remontes comme la bulle de Nearyn)
function DWE.LostPadDefault(tdef)
    local t = {}
    for k, v in pairs(tdef) do t[k] = v end
    t.wy = (tonumber(t.wy) or 0) - (tonumber(DWE.LOST_OFF_DEFAULT.wy) or 0) + DWE.LOST_OFF_PAD_DEFAULT.wy
    return t
end
function DWE.LostOffTable(inst, create)
    local function Copy(src) local t = {} for k, v in pairs(src) do t[k] = v end return t end
    local name = inst and "DialogueWheelE_InstOff" or "DialogueWheelE_LostOff"
    -- A la manette, une place a part (ses barres d'action sont au milieu de l'ecran, Nearyn 06/12) :
    -- deplacee par le joueur, elle ne change pas celle du clavier / souris, et inversement.
    if DWE.LostPadMode() then name = name .. "Pad" end
    local pad = DWE.LostPadMode()
    local def = pad and DWE.LOST_OFF_PAD_DEFAULT or (inst and DWE.INST_OFF_DEFAULT or DWE.LOST_OFF_DEFAULT)
    local root = _G[name]
    if type(root) ~= "table" then
        root = nil
        if create then root = Copy(def); root.v = pad and 4 or 2; _G[name] = root end
    end
    if root and pad and root.v == 2 then
        -- (place manette reglee sur l'ancienne hauteur de depart : meme endroit a l'ecran)
        local h = (UIParent.GetHeight and UIParent:GetHeight()) or 768
        if type(h) ~= "number" or h <= 0 then h = 768 end
        local shift = h * (DWE.PAD_LOST_OLD_BASE - DWE.PAD_LOST_BASE)
        root.wy = (tonumber(root.wy) or 0) + shift
        for _, sub in pairs(root) do
            if type(sub) == "table" then sub.wy = (tonumber(sub.wy) or 0) + shift end
        end
        root.v = 3
    end
    if root and pad and root.v == 3 then
        -- (place manette reglee sur la hauteur de depart d'avant le 17/12 : meme endroit a l'ecran)
        local h = (UIParent.GetHeight and UIParent:GetHeight()) or 768
        if type(h) ~= "number" or h <= 0 then h = 768 end
        local shift = h * (DWE.PAD_LOST_BASE_V3 - DWE.PAD_LOST_BASE)
        root.wy = (tonumber(root.wy) or 0) + shift
        for _, sub in pairs(root) do
            if type(sub) == "table" then sub.wy = (tonumber(sub.wy) or 0) + shift end
        end
        root.v = 4
    end
    if root and not root.v then
        -- ancien format : la hauteur de la bulle ne suivait pas la roue
        root.by = (tonumber(root.by) or 0) - (tonumber(root.wy) or 0)
        root.bx, root.v = nil, 2
    end
    local th = DWE.ThemeGroup()
    local tdef = th and DWE.THEME_OFF_DEFAULT[th]
    if tdef and pad then tdef = DWE.LostPadDefault(tdef) end
    if tdef then
        if root and type(root[th]) == "table" then return root[th] end
        if root and create then root[th] = Copy(tdef) return root[th] end
        return tdef
    end
    return root or def
end
function DWE.LostLayout(inst)
    local h = (UIParent.GetHeight and UIParent:GetHeight()) or 768
    if type(h) ~= "number" or h <= 0 then h = 768 end
    follow.layInst = inst and true or nil
    local off = DWE.LostOffTable(inst)
    local wx, wy, bx, by = tonumber(off.wx) or 0, tonumber(off.wy) or 0, tonumber(off.bx) or 0, tonumber(off.by) or 0
    follow.instLaid = true
    follow.lostLaid = true
    if DWE.wheelSideShown ~= nil then DWE.wheelSideShown = nil; if DWE.UpdateVisuals then pcall(DWE.UpdateVisuals) end end
    if DWE.Bubble and DWE.Bubble.SetNoTail then DWE.Bubble.SetNoTail(true) end
    DWE.SetWheelNoTail(true)
    local base = math.max(DWE.BarsTop(), h * 0.12) + 24
    -- (a la manette : la hauteur de depart est une part de l'ecran, ses barres ne se mesurent pas)
    if DWE.LostPadMode() then base = h * DWE.PAD_LOST_BASE end
    choiceBox:ClearAllPoints()
    choiceBox:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, base)
    DWE.SetGripCorner(choiceBox, "BOTTOM")
    -- Tout ce qui est affiche de la roue (choix, objectifs, recompenses : certains debordent du
    -- cadre) : on mesure l'ensemble, puis on le centre et on le pose juste au-dessus des barres.
    local us = UIParent:GetEffectiveScale() or 1
    local L, R, B, T
    local function Add(r)
        if not (r and r.IsVisible and r:IsVisible()) then return end
        local okL, l, b, w, hh = pcall(r.GetRect, r)
        if not (okL and type(l) == "number" and type(w) == "number" and w > 0) then return end
        local k = (r.GetEffectiveScale and r:GetEffectiveScale() or us) / us
        l, b, w, hh = l * k, b * k, w * k, hh * k
        L, R = math.min(L or l, l), math.max(R or l + w, l + w)
        B, T = math.min(B or b, b), math.max(T or b + hh, b + hh)
    end
    local function Walk(f, d)
        Add(f)
        for _, r in ipairs({ f:GetRegions() }) do Add(r) end
        if d < 3 then for _, c in ipairs({ f:GetChildren() }) do Walk(c, d + 1) end end
    end
    pcall(Walk, choiceBox, 0)
    local wh, cx0 = 120, wx
    if L then
        local w = UIParent:GetWidth() or 1024
        choiceBox:ClearAllPoints()
        local dx = w / 2 - (L + R) / 2
        local dy = base - B
        choiceBox:SetPoint("BOTTOM", UIParent, "BOTTOM", dx + wx, base + dy + wy)
        wh = T - B
        cx0 = (L + R) / 2 + dx + wx - w / 2
    end
    bx = cx0
    local y = base + wh + 16 - h / 2 + wy + by
    if DWE.FramedWheelFollows() then
        -- (theme en cadre : texte pose sur la roue comme dans sa disposition fixe)
        DWE.FramedStackText(1, 1)
        DWE.UpdateTextPanelVisuals()
        return
    end
    textBox:ClearAllPoints()
    textBox:SetPoint("BOTTOM", UIParent, "CENTER", bx, y)
    DWE.SetGripCorner(textBox, "BOTTOM")
    if DWE.Bubble and DWE.Bubble.PinScreen then DWE.Bubble.PinScreen(bx, y) end
    DWE.UpdateTextPanelVisuals()
end
local function RestoreFixed()
    if DWE.Bubble and DWE.Bubble.SetNoTail then DWE.Bubble.SetNoTail(false) end
    DWE.SetWheelNoTail(false)
    if DWE.Bubble then DWE.Bubble.Pin(nil) end
    choiceBox:ClearAllPoints()
    DWE.RestorePosition()
    textBox:ClearAllPoints()
    DWE.RestoreTextPosition()
    DWE.EnsureTextPlaced()
    DWE.UpdateTextPanelVisuals()
end

-- Zoom de la camera : la plaque est a une hauteur fixe au-dessus du PNJ dans le monde, donc
-- a l'ecran tous les ecarts (plaque -> bras, plaque -> tete) varient comme 1 / distance.
local ZOOM_REF, ZOOM_PAD = 9, 2.5 -- distance de reference ; ecart camera-joueur-PNJ ajoute au zoom
local function ZoomFactor()
    if not GetCameraZoom then return 1 end
    local ok, z = pcall(GetCameraZoom)
    if not ok or type(z) ~= "number" then return 1 end
    local raw = math.max(0.45, math.min(2.4, ZOOM_REF / (z + ZOOM_PAD)))
    -- Lisse : le zoom de la camera arrive par a-coups ; sans lissage la roue tressaute.
    local now = GetTime and GetTime() or 0
    local zs = follow.zs
    if not zs or math.abs(raw - zs.v) > 0.8 then
        follow.zs = { v = raw, t = now }
        return raw
    end
    local dt = now - zs.t
    if dt > 0 then
        zs.v = zs.v + (raw - zs.v) * (1 - math.exp(-dt / 0.15))
        zs.t = now
        if math.abs(raw - zs.v) < 0.002 then zs.v = raw end
    end
    return zs.v
end

-- Taille du PNJ : son modele est charge dans une scene invisible pour lire sa hauteur
-- (boite englobante). Un PNJ petit (gobelin, gnome) rapproche la roue et le texte et les
-- rend plus petits ; un grand les eloigne. Si le jeu ne le permet pas : taille normale.
-- Hauteur de reference (boite du modele d'un humain, garde de Hurlevent ~5,5 dans les unites
-- de la scene de modele ; mesure faite en jeu).
local REF_HEIGHT = 5.5
-- Tailles fournies avec l'addon (mesurees dans la partie de Nearyn) : modele -> hauteur, et PNJ
-- -> { m = modele, h = hauteur } pour ceux dont le jeu donne mal le modele. Avec elles, la bulle
-- est a sa place des la premiere image, sans attendre que le jeu ait charge le PNJ.
DWE.MODEL_HEIGHTS = DWE.MODEL_HEIGHTS or {
    [119369] = 4.031,
    [119376] = 4.284,
    [123961] = 9.735,
    [878772] = 4.145,
    [900914] = 4.258,
    [917116] = 6.916,
    [921844] = 10.034,
    [949470] = 5.485,
    [959310] = 5.756,
    [968705] = 5.500,
    [974343] = 10.289,
    [986648] = 7.108,
    [997378] = 4.975,
    [1000764] = 5.030,
    [1011653] = 5.550,
    [1018060] = 6.273,
    [1022938] = 7.779,
}
DWE.NPC_SEEN = DWE.NPC_SEEN or {
    npc10118 = { m = 921844, h = 10.034 },
    npc10176 = { m = 917116, h = 6.916 },
    npc10666 = { m = 123961, h = 9.735 },
    npc15076 = { m = 1022938, h = 7.779 },
    npc15102 = { m = 921844, h = 10.034 },
    npc15105 = { m = 917116, h = 6.916 },
    npc1652 = { m = 959310, h = 5.756 },
    npc1744 = { m = 959310, h = 5.756 },
    npc1745 = { m = 959310, h = 5.756 },
    npc1746 = { m = 959310, h = 5.756 },
    npc2131 = { m = 959310, h = 5.756 },
    npc214954 = { m = 119376, h = 4.284 },
    npc227853 = { m = 119369, h = 4.031 },
    npc246152 = { m = 997378, h = 4.975 },
    npc2486 = { m = 119376, h = 4.284 },
    npc2490 = { m = 119376, h = 4.284 },
    npc2494 = { m = 1011653, h = 5.550 },
    npc251001 = { m = 959310, h = 5.756 },
    npc267007 = { m = 1011653, h = 5.550 },
    npc267321 = { m = 968705, h = 5.500 },
    npc267330 = { m = 986648, h = 7.108 },
    npc267331 = { m = 986648, h = 7.108 },
    npc272101 = { m = 997378, h = 4.975 },
    npc272526 = { m = 119376, h = 4.284 },
    npc2859 = { m = 878772, h = 4.145 },
    npc2980 = { m = 968705, h = 5.500 },
    npc2981 = { m = 968705, h = 5.500 },
    npc3143 = { m = 917116, h = 6.916 },
    npc3154 = { m = 1018060, h = 6.273 },
    npc3157 = { m = 949470, h = 5.485 },
    npc3523 = { m = 959310, h = 5.756 },
    npc3549 = { m = 997378, h = 4.975 },
    npc3666 = { m = 900914, h = 4.258 },
    npc3707 = { m = 1022938, h = 7.779 },
    npc3838 = { m = 974343, h = 10.289 },
    npc3841 = { m = 921844, h = 10.034 },
    npc4262 = { m = 921844, h = 10.034 },
    npc4551 = { m = 959310, h = 5.756 },
    npc4556 = { m = 959310, h = 5.756 },
    npc4773 = { m = 997378, h = 4.975 },
    npc4984 = { m = 974343, h = 10.289 },
    npc5624 = { m = 123961, h = 9.735 },
    npc5688 = { m = 997378, h = 4.975 },
    npc5725 = { m = 959310, h = 5.756 },
    npc5759 = { m = 997378, h = 4.975 },
    npc5884 = { m = 1018060, h = 6.273 },
    npc6741 = { m = 959310, h = 5.756 },
    npc68 = { m = 1000764, h = 5.030 },
    npc8997 = { m = 974343, h = 10.289 },
}
local SMALL_HEIGHT, SMALL_FACTOR = 4.3, 0.55
local sizer = {}

local function BoxHeight(actor)
    for _, fn in ipairs({ "GetMaxBoundingBox", "GetActiveBoundingBox" }) do
        if actor[fn] then
            local ok, a, b, c, d, e, f = pcall(actor[fn], actor)
            if ok then
                if type(a) == "number" and type(f) == "number" then return f - c end
                if type(a) == "table" and type(b) == "table" and a.z and b.z then return b.z - a.z end
            end
        end
    end
end

-- Modele et taille de chaque PNJ deja mesure (le temps de la session) : en lui reparlant, son
-- reglage s'applique des la premiere image, sans recharger son modele dans la scene invisible
-- (jusqu'a 2 s pour certains : la bulle sautait de place, vu le 01/12).
sizer.seen = {}
local function StartMeasure()
    sizer.height, sizer.wait, sizer.model = nil, 0, nil
    local nk = DWE.NpcKey and DWE.NpcKey()
    local saved = nk and ((type(DialogueWheelE_NPCSeen) == "table" and DialogueWheelE_NPCSeen[nk]) or DWE.NPC_SEEN[nk])
    if nk and not sizer.seen[nk] and type(saved) == "table" and tonumber(saved.h) then
        sizer.seen[nk] = { model = tonumber(saved.m), height = tonumber(saved.h) }
    end
    local seen = nk and sizer.seen[nk]
    if seen then
        -- (deja mesure : modele et taille tout de suite, rien a recharger)
        sizer.model, sizer.height = seen.model, seen.height
        return
    end
    if sizer.broken then return end
    if not sizer.actor then
        local ok, scene = pcall(CreateFrame, "ModelScene", nil, UIParent)
        if not ok or type(scene) ~= "table" or not scene.CreateActor then sizer.broken = true return end
        scene:SetSize(64, 64)
        scene:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", 200, -200) -- hors de l'ecran
        local okA, actor = pcall(scene.CreateActor, scene)
        if not okA or type(actor) ~= "table" or not actor.SetModelByUnit then sizer.broken = true return end
        sizer.scene, sizer.actor = scene, actor
    end
    sizer.scene:Show()
    if not pcall(sizer.actor.SetModelByUnit, sizer.actor, "npc") then sizer.broken = true end
end

-- Appele a chaque image pendant le suivi : lit la hauteur des que le modele est charge.
function sizer.Remember()
    local nk = DWE.NpcKey and DWE.NpcKey()
    if nk then
        sizer.seen[nk] = { model = sizer.model, height = sizer.height }
        -- (garde d'une session a l'autre : en lui reparlant apres un /reload, tout est en place
        -- des la premiere image)
        if sizer.height then
            if type(DialogueWheelE_NPCSeen) ~= "table" then DialogueWheelE_NPCSeen = {} end
            DialogueWheelE_NPCSeen[nk] = { m = sizer.model, h = math.floor(sizer.height * 1000 + 0.5) / 1000 }
        end
    end
    -- (taille vraiment mesuree : gardee pour toujours, par modele)
    if sizer.model and sizer.height and sizer.measured then
        if type(DialogueWheelE_ModelHeights) ~= "table" then DialogueWheelE_ModelHeights = {} end
        DialogueWheelE_ModelHeights[sizer.model] = math.floor(sizer.height * 1000 + 0.5) / 1000
    end
end
function sizer.ReadModel()
    local okM, fid = pcall(function() return sizer.actor:GetModelFileID() end)
    if okM and type(fid) == "number" and not (issecretvalue and issecretvalue(fid)) and fid > 0 then
        return fid
    end
end
local function PollMeasure(elapsed)
    if sizer.height or sizer.broken or not sizer.actor then return end
    sizer.wait = (sizer.wait or 0) + elapsed
    -- Modele deja mesure un jour (sauvegarde) : son fichier se lit souvent bien avant sa boite ;
    -- sa taille est connue, tout est en place des maintenant.
    local fid0 = sizer.ReadModel()
    local known = fid0 and ((type(DialogueWheelE_ModelHeights) == "table" and tonumber(DialogueWheelE_ModelHeights[fid0]))
        or tonumber(DWE.MODEL_HEIGHTS[fid0]))
    if known then
        sizer.model, sizer.height = fid0, known
        sizer.Remember()
        if sizer.scene then sizer.scene:Hide() end
        return true
    end
    local h = BoxHeight(sizer.actor)
    if h and h > 0.2 and h < 60 then
        sizer.height = h
        -- Fichier du modele (race et sexe, ou creature) : decalage de bulle propre a ce modele.
        sizer.model = sizer.ReadModel() or sizer.model
        sizer.measured = true
        sizer.Remember()
        sizer.measured = nil
        if sizer.scene then sizer.scene:Hide() end
        return true
    end
    if sizer.wait > 2 then -- modele jamais lu : taille normale
        sizer.height = REF_HEIGHT
        -- (son fichier se lit parfois sans sa boite : on le garde pour les reglages par modele)
        sizer.model = sizer.ReadModel() or sizer.model
        sizer.measured = true -- (taille normale retenue aussi : la prochaine fois, tout de suite)
        sizer.Remember()
        sizer.measured = nil
        if sizer.scene then sizer.scene:Hide() end
        return true -- (reglages du modele connus : on replace)
    end
end

-- Facteur de taille du PNJ (1 = humain).
local function SizeFactor()
    local h = sizer.height
    if not h then return 1 end
    -- Mesures en jeu : humain ~5,5, nain ~4,1, gnome ~4,3. La boite du modele ne suit pas
    -- la vraie taille sous l'humain (gnome et nain mesurent presque pareil) : tout ce qui
    -- mesure 4,3 ou moins est traite comme "petit", entre les deux on interpole.
    if h >= REF_HEIGHT then return math.min(1.6, h / REF_HEIGHT) end
    if h <= SMALL_HEIGHT then return SMALL_FACTOR end
    return SMALL_FACTOR + (1 - SMALL_FACTOR) * (h - SMALL_HEIGHT) / (REF_HEIGHT - SMALL_HEIGHT)
end
DWE.NPCSizeFactor = SizeFactor
function DWE.NPCHeight() return sizer.height end
function DWE.NPCMeasured() return sizer.height ~= nil or sizer.broken == true or not sizer.actor end
-- Cle des reglages par modele : le fichier du modele ; a defaut (modele illisible, ex. Chef
-- Hawkwind le 01/12, dont le reglage partait dans celui de TOUS les PNJ) le PNJ lui-meme.
function DWE.NpcKey()
    local g = DWE.NpcGUID and DWE.NpcGUID()
    local id = g and g:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    return id and ("npc" .. id) or nil
end
function DWE.NPCModel()
    return sizer.model or DWE.NpcKey()
end
-- Reglage a lire ou a modifier dans `store` : celui de ce PNJ s'il en a un (fait quand son modele
-- n'etait pas lu), sinon celui de son modele. Avant, un reglage fait sans le modele allait sous le
-- PNJ, puis on le cherchait sous le modele une fois lu : la bulle "revenait a gauche" (01/12).
-- (shipped : reglages fournis avec l'addon ; un PNJ regle pour lui seul y passe aussi)
function DWE.ModelKeyFor(store, shipped)
    local nk = DWE.NpcKey()
    if nk and type(store) == "table" and type(store[nk]) == "table" then return nk end
    if nk and type(shipped) == "table" and type(shipped[nk]) == "table" then return nk end
    return sizer.model or nk
end
function DWE.FollowZoom() return follow.zoomF end
function DWE.FollowPlate() return follow.plate end
function DWE.ModelBubblePoints(model)
    local own = type(DialogueWheelE_ModelOffset) == "table" and DialogueWheelE_ModelOffset[model or DWE.ModelKeyFor(DialogueWheelE_ModelOffset)]
    return type(own) == "table" and type(own.pts) == "table" and own.pts or nil
end

-- Decalage de la bulle propre a un modele : le point au-dessus du PNJ (celui du "?" de quete du
-- jeu) n'est pas toujours au-dessus de sa tete (ex. elfe de sang masculin, 30/11). Corrige une
-- fois au clic droit, vaut pour tous les PNJ de ce modele. En unites d'ecran (avant zoom et
-- taille), jamais en miroir : c'est un ecart du modele, pas un choix de cote.
-- DWE.MODEL_BUBBLE : valeurs fournies avec l'addon (fichier du modele -> { x, y }).
-- POSITIONS PAR DEFAUT de Nearyn, chaque race et sexe (Alliance et Horde), a plusieurs zooms, mises
-- a jour plusieurs fois (fusion : tools/merge_calibrations.lua). "Reinitialiser" y revient.
DWE.MODEL_BUBBLE = DWE.MODEL_BUBBLE or {
    npc246152 = { pts = { { z = 0.45, x = -2.0, y = -24.8 }, { z = 1.06, x = 2.6, y = -70.9 }, { z = 2.40, x = -4.3, y = -66.5 } } },
    npc5725 = { pts = { { z = 0.45, x = -1.8, y = -14.7 }, { z = 1.31, x = 1.1, y = -56.9 }, { z = 2.40, x = 0.1, y = -46.0 } } },
    [119369] = { pts = { { z = 0.45, x = 0.8, y = 0.4 }, { z = 0.70, x = 4.3, y = -49.4 }, { z = 1.01, x = 5.0, y = -59.7 }, { z = 2.40, x = 3.8, y = -73.1 } } },
    [119376] = { pts = { { z = 0.45, x = -0.6, y = -14.4 }, { z = 0.58, x = 1.2, y = -75.1 }, { z = 1.31, x = -0.3, y = -79.3 }, { z = 2.40, x = -2.5, y = -129.2 } } },
    [123961] = { pts = { { z = 0.45, x = 2.8, y = -19.3 }, { z = 0.75, x = 3.6, y = -66.9 }, { z = 1.01, x = 0.7, y = -61.7 }, { z = 2.40, x = -1.8, y = -31.8 } } },
    [878772] = { pts = { { z = 0.45, x = 0.6, y = 12.7 }, { z = 0.77, x = 3.7, y = -26.0 }, { z = 2.40, x = -11.2, y = -43.3 } } },
    [900914] = { pts = { { z = 0.45, x = -0.7, y = -24.9 }, { z = 1.38, x = -2.5, y = -80.8 }, { z = 1.64, x = 2.8, y = -100.6 }, { z = 1.84, x = 0.3, y = -145.8 }, { z = 2.40, x = -2.7, y = -144.3 } } },
    [917116] = { pts = { { z = 0.45, x = -1.3, y = -9.5 }, { z = 0.81, x = -3.1, y = -30.8 }, { z = 2.40, x = -1.9, y = -27.3 } } },
    [921844] = { pts = { { z = 0.45, x = 1.4, y = -3.5 }, { z = 0.65, x = 2.5, y = -31.5 }, { z = 0.92, x = 2.2, y = -30.2 }, { z = 1.33, x = 1.9, y = -30.7 }, { z = 2.40, x = 2.4, y = -32.7 } } },
    [940356] = { pts = { { z = 0.45, x = 1.1, y = -24.1 }, { z = 0.76, x = 2.4, y = -117.8 }, { z = 0.99, x = -2.1, y = -134.4 }, { z = 1.31, x = -1.6, y = -119.4 }, { z = 2.40, x = -3.3, y = -187.2 } } },
    [949470] = { pts = { { z = 0.45, x = -0.8, y = -1.4 }, { z = 0.88, x = 1.9, y = -17.6 }, { z = 2.40, x = -1.2, y = -17.3 } } },
    [950080] = { pts = { { z = 0.45, x = -1.0, y = -3.9 }, { z = 1.20, x = 4.7, y = -68.2 }, { z = 2.40, x = 7.0, y = -105.4 } } },
    [959310] = { pts = { { z = 0.45, x = -7.0, y = -15.4 }, { z = 1.01, x = -19.7, y = -51.7 }, { z = 1.80, x = -14.0, y = -38.4 }, { z = 2.40, x = -17.2, y = -62.9 } } },
    [968705] = { pts = { { z = 0.45, x = -3.6, y = -13.9 }, { z = 0.96, x = -3.1, y = -51.9 }, { z = 2.40, x = -3.2, y = -34.1 } } },
    [974343] = { pts = { { z = 0.45, x = 0.1, y = -3.0 }, { z = 0.86, x = -1.0, y = -26.0 }, { z = 1.15, x = -1.6, y = -27.3 }, { z = 1.81, x = -0.1, y = -22.5 }, { z = 2.40, x = -1.1, y = -22.7 } } },
    [986648] = { pts = { { z = 0.45, x = -0.3, y = -5.6 }, { z = 0.79, x = -3.9, y = -33.8 }, { z = 1.38, x = -1.2, y = -29.2 }, { z = 2.40, x = -0.3, y = -31.4 } } },
    [997378] = { pts = { { z = 0.45, x = -3.9, y = 25.4 }, { z = 0.78, x = -4.2, y = -17.5 }, { z = 1.12, x = -7.9, y = -25.3 }, { z = 1.79, x = -5.4, y = -25.6 }, { z = 2.40, x = -2.6, y = -29.7 } } },
    [1000764] = { pts = { { z = 0.45, x = 0.0, y = 20.2 }, { z = 0.84, x = -0.1, y = -2.1 }, { z = 2.40, x = -0.4, y = -13.1 } } },
    [1011653] = { pts = { { z = 0.45, x = 0.3, y = 2.7 }, { z = 0.64, x = -0.5, y = -16.7 }, { z = 1.32, x = -0.2, y = -17.4 }, { z = 1.88, x = 0.1, y = -15.8 }, { z = 2.40, x = 3.0, y = -18.8 } } },
    [1018060] = { pts = { { z = 0.45, x = -3.4, y = -6.1 }, { z = 0.73, x = -9.0, y = -26.9 }, { z = 1.72, x = -8.0, y = -28.1 }, { z = 2.40, x = -9.7, y = -32.0 } } },
    [1022938] = { pts = { { z = 0.45, x = 2.0, y = -26.3 }, { z = 0.62, x = 2.2, y = -42.1 }, { z = 0.88, x = 2.2, y = -47.9 }, { z = 2.40, x = 3.7, y = -48.1 } } },
    [1100087] = { pts = { { z = 0.45, x = -5.3, y = 12.8 }, { z = 0.92, x = -8.4, y = -0.4 }, { z = 2.40, x = -8.8, y = -9.1 } } },
    [1100258] = { pts = { { z = 0.45, x = 0.0, y = 10.4 }, { z = 0.84, x = 0.9, y = -1.6 }, { z = 2.40, x = -0.3, y = -4.6 } } },
    [7478487] = { pts = { { z = 0.45, x = -3.9, y = 18.8 }, { z = 0.86, x = -8.1, y = -4.9 }, { z = 1.54, x = -8.5, y = -6.7 }, { z = 2.40, x = -7.4, y = -5.5 } } },
    [7478494] = { pts = { { z = 0.45, x = -0.4, y = 11.9 }, { z = 0.62, x = -1.3, y = 2.2 }, { z = 0.91, x = -0.9, y = -5.3 }, { z = 1.64, x = -1.9, y = -6.2 }, { z = 2.00, x = -0.9, y = -5.2 } } },
}
-- Regle a plusieurs zooms : e.pts = { { z = facteur de zoom, x, y }, ... } ; entre deux reglages,
-- on glisse de l'un a l'autre (le point du jeu et la tete ne sont pas a la meme profondeur : un
-- seul ecart ne va pas a tous les zooms, 30/11). Sinon { x, y } pour tous les zooms.
DWE.ZOOM_SAME = 0.15 -- ecart de zoom en dessous duquel un reglage remplace le precedent
DWE.ZOOM_PTS_MAX = 5
function DWE.ModelEntry(model)
    local own = type(DialogueWheelE_ModelOffset) == "table" and DialogueWheelE_ModelOffset[model]
    local e = (type(own) == "table" and own) or DWE.MODEL_BUBBLE[model]
    return type(e) == "table" and e or nil
end
function DWE.ModelBubbleOffset(model, z)
    model = model or DWE.ModelKeyFor(DialogueWheelE_ModelOffset, DWE.MODEL_BUBBLE)
    if not model then return 0, 0 end
    return DWE.EntryOffset(DWE.ModelEntry(model), z)
end
-- Ecart d'un reglage { x, y } ou { pts } au zoom z (voir plus haut).
function DWE.EntryOffset(e, z)
    if type(e) ~= "table" then return 0, 0 end
    local pts = type(e.pts) == "table" and e.pts or nil
    if not pts or #pts == 0 then return tonumber(e.x) or 0, tonumber(e.y) or 0 end
    z = z or follow.zoomF or 1
    local lo, hi
    for _, p in ipairs(pts) do
        if p.z <= z and (not lo or p.z > lo.z) then lo = p end
        if p.z >= z and (not hi or p.z < hi.z) then hi = p end
    end
    lo, hi = lo or hi, hi or lo
    if lo == hi or hi.z == lo.z then return lo.x, lo.y end
    local t = (z - lo.z) / (hi.z - lo.z)
    return lo.x + (hi.x - lo.x) * t, lo.y + (hi.y - lo.y) * t
end
-- Hauteur de la roue propre a un modele : la "taille" lue sur certains modeles est gonflee (elfe
-- de sang, Skyborne : 9,8 pour une taille d'humain) et la roue descendait aux genoux (30/11).
-- Hauteur et eloignement (x : vers l'exterieur, cote choisi dans les options, jamais en miroir).
DWE.MODEL_WHEEL = DWE.MODEL_WHEEL or {
    npc246152 = { pts = { { z = 0.45, x = -23.5, y = -24.4 }, { z = 1.06, x = 3.0, y = -36.0 }, { z = 2.40, x = -31.7, y = -29.0 } } },
    npc5725 = { pts = { { z = 0.49, x = 2.4, y = -261.0 }, { z = 0.78, x = -21.2, y = -148.3 }, { z = 1.38, x = -28.8, y = -70.2 }, { z = 2.40, x = -41.7, y = 7.4 } } },
    [119369] = { pts = { { z = 0.45, x = 6.3, y = -197.6 }, { z = 0.60, x = 5.4, y = -108.1 }, { z = 1.01, x = -28.3, y = -39.9 }, { z = 2.40, x = -36.0, y = -75.8 } } },
    [119376] = { pts = { { z = 0.45, x = 31.1, y = -120.5 }, { z = 0.65, x = 7.9, y = -138.6 }, { z = 1.20, x = -16.8, y = -68.5 }, { z = 2.40, x = -25.9, y = -115.5 } } },
    [123961] = { pts = { { z = 0.45, x = 133.6, y = -247.8 }, { z = 0.81, x = 253.0, y = -145.1 }, { z = 1.06, x = 228.5, y = -123.6 }, { z = 2.40, x = 203.9, y = -26.8 } } },
    [878772] = { pts = { { z = 0.45, x = 180.7, y = -232.0 }, { z = 0.65, x = 164.7, y = -169.7 }, { z = 0.83, x = 124.5, y = -105.0 }, { z = 1.52, x = 85.2, y = -139.1 }, { z = 2.40, x = 65.9, y = -68.8 } } },
    [900914] = { pts = { { z = 0.70, x = 70.0, y = -276.6 }, { z = 1.06, x = 45.4, y = -198.2 }, { z = 1.30, x = 2.9, y = -104.0 }, { z = 1.64, x = 13.3, y = -152.9 }, { z = 2.40, x = 29.8, y = -228.8 } } },
    [917116] = { pts = { { z = 0.45, x = 15.5, y = 4.5 }, { z = 0.72, x = 16.6, y = 42.0 }, { z = 1.06, x = 5.5, y = 55.7 }, { z = 1.38, x = -7.4, y = 65.3 }, { z = 2.40, x = -14.8, y = 74.4 } } },
    [921844] = { pts = { { z = 0.48, x = 37.3, y = -14.9 }, { z = 1.06, x = 18.9, y = 8.6 }, { z = 1.38, x = 2.1, y = 24.4 }, { z = 2.00, x = -20.3, y = 46.5 }, { z = 2.40, x = -7.6, y = 40.0 } } },
    [940356] = { pts = { { z = 0.70, x = 45.8, y = -270.1 }, { z = 2.40, x = 39.9, y = -324.2 } } },
    [949470] = { pts = { { z = 0.46, x = -26.8, y = 104.9 }, { z = 0.86, x = -52.3, y = 54.7 } } },
    [950080] = { pts = { { z = 0.46, x = 54.4, y = -349.6 }, { z = 0.84, x = 35.5, y = -234.7 }, { z = 1.20, x = 17.7, y = -139.0 }, { z = 2.00, x = -9.1, y = -122.5 }, { z = 2.40, x = 22.8, y = -164.9 } } },
    [959310] = { pts = { { z = 0.45, x = -24.8, y = -285.0 }, { z = 0.69, x = -38.3, y = -153.1 }, { z = 1.00, x = -45.2, y = -72.5 }, { z = 1.79, x = -56.7, y = 9.3 }, { z = 2.40, x = -53.6, y = -17.8 } } },
    [968705] = { pts = { { z = 0.51, x = 81.5, y = -50.3 }, { z = 0.85, x = 39.9, y = -40.8 }, { z = 1.07, x = 45.0, y = -37.8 }, { z = 2.40, x = 28.3, y = 14.2 } } },
    [974343] = { pts = { { z = 0.71, x = 3.0, y = 23.2 } } },
    [986648] = { pts = { { z = 0.52, x = -8.6, y = -21.4 }, { z = 0.58, x = -6.7, y = -16.3 }, { z = 0.95, x = -25.5, y = 28.7 }, { z = 1.38, x = -42.8, y = 48.0 }, { z = 2.40, x = -50.6, y = 57.8 } } },
    [997378] = { pts = { { z = 0.45, x = -11.2, y = -106.8 }, { z = 0.75, x = -24.7, y = -64.6 }, { z = 1.06, x = -41.8, y = -80.4 }, { z = 1.79, x = -54.5, y = 35.4 }, { z = 2.40, x = -56.0, y = -19.4 } } },
    [1000764] = { pts = { { z = 1.38, x = -10.2, y = -68.0 } } }, -- (garde de Stormwind, repris de Nearyn le 02/12)
    [1011653] = { pts = { { z = 0.45, x = 77.2, y = -56.6 }, { z = 0.76, x = 34.8, y = -5.2 } } },
    [1018060] = { pts = { { z = 0.45, x = -56.2, y = 23.1 }, { z = 0.63, x = -50.9, y = 34.5 }, { z = 0.80, x = -62.2, y = 43.7 }, { z = 1.72, x = -71.1, y = 54.7 }, { z = 2.40, x = -67.0, y = 34.7 } } },
    [1022938] = { pts = { { z = 0.45, x = 2.4, y = 30.3 }, { z = 0.88, x = -13.0, y = 53.7 }, { z = 2.40, x = -15.9, y = 47.6 } } },
    [1100087] = { pts = { { z = 1.02, x = 0.0, y = 80.2 }, { z = 1.38, x = -9.5, y = 83.2 }, { z = 2.32, x = -30.5, y = 100.5 } } },
    [1100258] = { pts = { { z = 0.45, x = -45.4, y = 71.3 }, { z = 0.66, x = -46.8, y = 87.8 }, { z = 0.92, x = -54.1, y = 92.8 }, { z = 1.56, x = -62.7, y = 100.5 }, { z = 2.40, x = -57.2, y = 96.9 } } },
    [7478487] = { pts = { { z = 0.45, x = -34.5, y = 102.7 }, { z = 0.95, x = -56.5, y = 87.1 }, { z = 1.20, x = -64.5, y = 97.0 } } },
    [7478494] = { pts = { { z = 0.60, x = -31.7, y = 50.6 }, { z = 0.83, x = -31.7, y = 49.7 }, { z = 1.30, x = -66.2, y = 73.2 }, { z = 2.40, x = -64.4, y = 76.0 } } },
}
function DWE.ModelWheel(model, z)
    model = model or DWE.ModelKeyFor(DialogueWheelE_ModelWheel, DWE.MODEL_WHEEL)
    if not model then return 0, 0 end
    local own = type(DialogueWheelE_ModelWheel) == "table" and DialogueWheelE_ModelWheel[model]
    local e = (type(own) == "table" and own) or DWE.MODEL_WHEEL[model]
    return DWE.EntryOffset(e, z)
end
function DWE.ModelWheelY(model, z)
    local _, y = DWE.ModelWheel(model, z)
    return y
end
function DWE.SetZoomPoint(store, model, z, x, y)
    local e = store[model]
    if type(e) ~= "table" or type(e.pts) ~= "table" then
        e = { pts = {} }
        store[model] = e
    end
    local near, nd
    for _, p in ipairs(e.pts) do
        local d = math.abs(p.z - z)
        if not nd or d < nd then near, nd = p, d end
    end
    if near and (nd < DWE.ZOOM_SAME or #e.pts >= DWE.ZOOM_PTS_MAX) then
        near.z, near.x, near.y = z, x, y
    else
        e.pts[#e.pts + 1] = { z = z, x = x, y = y }
    end
end
-- Enregistre le reglage de la bulle pour ce modele, au zoom z.
function DWE.SetModelBubbleOffset(model, z, x, y)
    if type(DialogueWheelE_ModelOffset) ~= "table" then DialogueWheelE_ModelOffset = {} end
    DWE.SetZoomPoint(DialogueWheelE_ModelOffset, model, z, x, y)
end
function DWE.SetModelWheel(model, z, x, y)
    if type(DialogueWheelE_ModelWheel) ~= "table" then DialogueWheelE_ModelWheel = {} end
    DWE.SetZoomPoint(DialogueWheelE_ModelWheel, model, z, x, y)
end
function DWE.SetModelWheelY(model, z, y) DWE.SetModelWheel(model, z, 0, y) end

-- Echelle de l'interface pour ce PNJ : plus petite pour un petit PNJ.
local function UIScaleFor(sf)
    -- Jamais plus petit que la normale : sur un nain ou un gnome le texte devenait illisible.
    -- (La position, elle, suit toujours la taille du PNJ.)
    return math.max(1, math.min(1.1, 0.55 + 0.45 * sf))
end

local function SetFrameScales(sc)
    for _, fr in ipairs({ choiceBox, textBox, DWE.bubble }) do
        if fr and fr:GetScale() ~= sc then fr:SetScale(sc) end
    end
end

-- Hauteur de la liste et bulle affichee : ce dont depend la place de la roue sous la bulle.
function DWE.WheelAnchorKey()
    local okH, h = pcall(choiceBox.GetHeight, choiceBox)
    h = (okH and type(h) == "number") and math.floor(h + 0.5) or 0
    return h, (DWE.bubble and DWE.bubble:IsShown()) and true or false
end

-- Les ecarts sont en unites d'UIParent : multiplies par le facteur de zoom et de taille du
-- PNJ, divises par l'echelle de chaque cadre.
-- Camera de conversation : ecarts de la roue, du texte et de la bulle propres a ce mode, ajoutes a
-- la place habituelle (en unites d'ecran, la roue vers l'exterieur comme son cote). Reglables au
-- clic droit pendant que la camera est en place, sans toucher au reste (demande de Nearyn, 01/12).
-- (fournis avec l'addon : la roue de Nearyn, 02/12)
DWE.CAM_OFF_DEFAULT = { wx = 55, wy = -108, tx = 0, ty = 0, bx = 0, by = 0 }
function DWE.CamOffTable(create)
    if type(DialogueWheelE_CamOff) ~= "table" then
        if not create then return DWE.CAM_OFF_DEFAULT end
        DialogueWheelE_CamOff = {}
    end
    local t = DialogueWheelE_CamOff
    for _, k in ipairs({ "wx", "wy", "tx", "ty", "bx", "by" }) do
        if type(t[k]) ~= "number" then t[k] = DWE.CAM_OFF_DEFAULT[k] end
    end
    return t
end
function DWE.CamOffOn() return (DWE.CamConvActive and DWE.CamConvActive()) and true or false end
-- Point du PNJ a l'ecran d'apres le "GPS 3D" (06/12, idee de Nearyn) : la roue, le texte et la
-- bulle s'y accrochent au lieu de la plaque. Le jeu ne les mesure pas ni ne les retient dans
-- l'ecran quand elles suivent une plaque ; accrochees a ce point (un cadre a nous), elles restent
-- dans l'ecran (SetClampedToScreen), quoi qu'il arrive.
DWE.gpsSpotOn = false -- (06/12 : le GPS se trompe d un metre de pres, la roue ne suivait plus le PNJ)
DWE.BODY_PLATE_M = 3.7 -- (hauteur de la plaque au-dessus des pieds d'un humain, metres du jeu)
DWE.npcSpot = CreateFrame("Frame", "DWE_NpcSpot", UIParent)
DWE.npcSpot:SetSize(1, 1)
function DWE.PlaceNpcSpot(nx, sf)
    local spot = DWE.npcSpot
    if not (nx and UIParent) then return end
    local half, hh = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    -- Point equivalent a la plaque : au-dessus de la tete, selon la taille du modele (race). Les
    -- ecarts de la roue (bras) et de la bulle (tete) restent ceux regles sur la plaque.
    -- (calage 06/12 sur Renato, humain : 2,4 m mettait la bulle sur sa poitrine)
    local okY, gy = pcall(DWE.NPCScreenY or function() return nil end, (DWE.BODY_PLATE_M or 3.7) * (sf or 1))
    gy = okY and type(gy) == "number" and gy or follow.spotY or 0.3
    gy = math.max(-1.2, math.min(1.2, gy))
    follow.spotY = gy
    spot:ClearAllPoints()
    spot:SetPoint("CENTER", UIParent, "CENTER", nx * half, gy * hh)
    follow.spotOn = true
end
-- Remontee de la roue a la manette, plafonnee par la bulle : wyc = milieu de la roue sans la
-- remontee (ecart vertical depuis la plaque, unites d'ecran). Rend la remontee permise.
function DWE.PadLiftCap(lift, wyc, o, k, kx, wheelX, closeDrop, ws, bs, co)
    if not (DWE.bubble and DWE.bubble:IsShown()) then return lift end
    local okH, wh = pcall(choiceBox.GetHeight, choiceBox)
    wh = (okH and type(wh) == "number") and wh * ws or 0
    local bw = 0
    if DWE.BubbleMaxWidth then
        local okW, w = pcall(DWE.BubbleMaxWidth)
        if okW and type(w) == "number" then bw = w end
    end
    local mx, my = 0, 0
    if DWE.ModelBubbleOffset then
        local okM, a, b = pcall(DWE.ModelBubbleOffset)
        if okM then mx, my = tonumber(a) or 0, tonumber(b) or 0 end
    end
    -- Cote : la roue part du bras vers l'exterieur ; la bulle, centree sur la tete, deborde de
    -- la moitie de sa largeur. Pas de chevauchement possible : remontee libre.
    local bubbleSide = math.abs(o.bubbleX + mx) * k + bw * bs / 2
    if bubbleSide <= wheelX * kx - 4 then return lift end
    local bubbleBottom = (o.bubbleY + my) * k - closeDrop + (co and co.by or 0) + (DWE.bubbleTipDY or 0) * bs
    local room = bubbleBottom - 10 - (wyc + wh / 2)
    return math.max(0, math.min(lift, room))
end
-- Fin de la disposition sans PNJ (ou du cadre sans plaque) : seulement quand on se raccroche
-- vraiment au PNJ. Avant, elle etait defaite a chaque appel puis refaite aussitot quand le GPS
-- gardait le bloc centre (dix fois par seconde au clic droit) : la bulle et la roue changeaient
-- de taille et d'echelle et se chevauchaient (videos de Nearyn 17/12).
function DWE.LeaveLostLayout()
    if follow.framedLaid then
        follow.framedLaid = nil
        DWE.SetWheelNoTail(false)
    end
    if follow.instLaid then
        follow.instLaid, follow.lostLaid = nil, nil
        if DWE.Bubble and DWE.Bubble.SetNoTail then DWE.Bubble.SetNoTail(false) end
        DWE.SetWheelNoTail(false)
    end
end
local function AnchorTo(plate)
    local o = NPCOffset()
    local sf = SizeFactor()
    local f = ZoomFactor()
    follow.zoomF, follow.sizeF = f, sf
    follow.camOn = DWE.CamOffOn()
    local co = follow.camOn and DWE.CamOffTable() or nil
    local k = f * sf
    -- Bulle un tout petit peu plus bas que la plaque (ecart fixe a l'ecran, pas multiplie par
    -- le zoom : camera proche, elle ne descend pas sur le visage), et un peu plus en dezoomant,
    -- ou la plaque flotte plus haut au-dessus de la tete.
    local closeDrop = 6 + 25 * math.max(0, 1 - f)
    -- (echelle du suivi appliquee seulement en se raccrochant : bloc centre, elle reste normale)
    local usc = UIScaleFor(sf)
    if not follow.gpsDetached then SetFrameScales(usc) end
    local ws, ts, bs = usc, usc, usc

    -- Milieu de la roue au niveau du bras ; avec la bulle, la roue reste sous la bulle si elles
    -- se touchent sur le cote (la bulle grandit vers le haut, son bas ne bouge pas).
    local mwx, mwy = DWE.ModelWheel()
    local wheelX = o.wheelX + mwx
    local wy = (o.wheelY + mwy) * k
    -- Manette : en dezoomant, la roue descend avec le PNJ et finissait sur les barres d'action
    -- de la manette (Nearyn 06/12). On reduit cette descente : la roue seule remonte d'autant
    -- plus que la camera recule (rien de pres), apres son calage sous la bulle (qui annulait la
    -- remontee) ; la bulle garde sa place. /run DWE.PAD_ZOOM_LIFT = 350 pour regler.
    local padLift = (f < 1 and DWE.GamePadOn and DWE.GamePadOn()) and (DWE.PAD_ZOOM_LIFT or 350) * (1 - f) or 0
    -- Ce qui a servi a placer la roue : si la liste change de hauteur (nouvelle page de dialogue
    -- du meme PNJ) ou si la bulle apparait ou disparait, le suivi replace la roue (voir plus bas).
    follow.wheelH, follow.bubbleOn = DWE.WheelAnchorKey()
    if DWE.bubble and DWE.bubble:IsShown() and DWE.BubbleMaxWidth then
        local bubbleRight = o.bubbleX * k + DWE.BubbleMaxWidth() * bs / 2
        if bubbleRight > wheelX * k - 4 then
            local okH, wh = pcall(choiceBox.GetHeight, choiceBox)
            wh = (okH and type(wh) == "number") and wh * ws or 0
            wy = math.min(wy, o.bubbleY * k - closeDrop - 10 - wh / 2)
        end
    elseif not (DWE.bookMode) then
        -- Sans bulle (Cinematique, Sans cadre, themes en cadre) : la roue a la meme hauteur que si
        -- la bulle etait la, comme avec Whisper ; sinon elle restait plus haute (Nearyn 07/12,
        -- option A : les reglages de hauteur, nains compris, ont ete faits avec la bulle).
        local okH, wh = pcall(choiceBox.GetHeight, choiceBox)
        wh = (okH and type(wh) == "number") and wh * ws or 0
        wy = math.min(wy, o.bubbleY * k - closeDrop - 10 - wh / 2)
    end
    -- Roue a gauche : tout est en miroir (roue a gauche, texte a droite du PNJ).
    local m = DWE.WheelLeft() and -1 or 1
    -- La roue et la bulle ne doivent JAMAIS sortir de l'ecran (Nearyn, 05/12). Accrochees a la
    -- plaque du PNJ, le jeu interdit de les mesurer et ne les retient pas dans l'ecran. "GPS 3D"
    -- (voir DWE.NPCScreenX) : on estime la place du PNJ a l'ecran. La roue passe de l'autre cote
    -- si c'est assez ; si rien ne tient avec une marge pour l'erreur d'estimation, ou si la place
    -- du PNJ est inconnue (camera tournee a la souris, PNJ absent des donnees), la roue et la bulle
    -- quittent le PNJ pour leur place sans PNJ (au-dessus des barres, mesuree, donc dans l'ecran).
    -- Elles le rejoignent des que tout tient de nouveau.
    local detach = false
    do
        -- (camera de conversation : elle cadre elle-meme le PNJ, au centre)
        local okX, nx, psrc, perr = false, nil, nil, nil
        local why
        -- (17/12 : le GPS dit aussi si le PNJ est hors de l'ecran quand la roue a un cote fixe ;
        -- avant, il ne tournait qu'avec "cote automatique", et chez Nearyn (roue a droite) la bulle
        -- flottait avec sa pointe des que le PNJ passait derriere la camera)
        if DWE.gpsOn and not follow.camOn then
            okX, nx, why, psrc, perr = pcall(DWE.NPCScreenX or function() return nil end)
        end
        DWE.gpsX = okX and nx or nil
        if DWE.gpsOn and not follow.camOn and UIParent then
            -- (camera tournee au clic gauche : on ne sait pas ou elle regarde ; centrer cachait un
            -- PNJ bien visible pour toute la conversation, video de Nearyn 17/12 08:32 : la roue
            -- reste accrochee, regle du 05/12)
            if not DWE.gpsX and okX and why ~= nil and not (DWE.CamUnsure and DWE.CamUnsure())
                and (why == "PNJ derriere la camera" or why == "PNJ sur la camera"
                or why == "direction de la camera inconnue") then
                -- Le PNJ peut etre hors de l'ecran et Storytale ne peut pas savoir ou (derriere la
                -- camera, camera tournee au clic gauche sans recalage...) : le jeu donne quand meme
                -- sa plaque, parfois a une place fausse, et la bulle y flottait avec sa pointe.
                -- Decision de Nearyn (17/12) : jamais de bulle flottante ; la disposition centree
                -- de tous les themes, sans pointe, jusqu'a ce que le PNJ soit revu a l'ecran.
                -- (Avant, 05/12 : camera tournee au clic gauche, la roue restait accrochee.)
                detach = true
            elseif not DWE.gpsX then
                -- Place du PNJ inconnue (PNJ propre a Forever, absent des donnees et pas encore
                -- releve) : la roue reste accrochee, comme pour la camera incertaine. Elle se
                -- decrochait chez tous ces PNJ, pourtant bien visibles (Nearyn 07/12).
                if follow.flipped then m = -m end
            else
                local half = UIParent:GetWidth() / 2
                local kx0 = f * math.min(0.7, sf)
                local reach = (wheelX * kx0 + (co and co.wx or 0)) + (DWE.wheelBoxW or 300) * ws
                local npc = DWE.gpsX * half
                -- (place du PNJ seulement relevee : marge plus large)
                local err = (((psrc == "releve") and DWE.GPS_MARGIN_RELEVE or DWE.GPS_MARGIN) + (tonumber(perr) or 0)) * half + (follow.flipped and 30 or 0)
                follow.gpsErr = err
                local hb = 0
                if DWE.bubble and DWE.bubble:IsShown() and DWE.BubbleMaxWidth then
                    local okW, bw = pcall(DWE.BubbleMaxWidth)
                    if okW and type(bw) == "number" then hb = bw * bs / 2 end
                end
                -- La bulle se decale vers l'interieur (plus bas) : il lui faut seulement tenir en largeur.
                -- (theme en cadre qui suit le PNJ : le texte, de l'autre cote, doit tenir aussi)
                -- (theme en cadre qui suit le PNJ : le texte, au-dessus de la roue, doit tenir aussi)
                local far = reach
                if DWE.FramedWheelFollows() then
                    local okT, tw = pcall(textBox.GetWidth, textBox)
                    tw = (okT and type(tw) == "number") and tw or 450
                    far = math.max(reach, wheelX * kx0 + (o.fwX or 0) + tw * (textBox:GetScale() or 1))
                end
                local function Fits(side)
                    local lo, hi = npc, npc + side * far
                    if lo > hi then lo, hi = hi, lo end
                    return lo >= -half + 8 + err and hi <= half - 8 - err
                end
                if not DWE.GpsActive() then
                    -- Cote de la roue fixe (gauche ou droite) : jamais de l'autre cote, et seul un PNJ
                    -- sorti de l'ecran met la disposition centree. (17/12 : centrer quand le bloc ne
                    -- "tenait" pas centrait presque toujours, meme PNJ en face ; retire, Nearyn 18/12.)
                    follow.flipped = nil
                    detach = math.abs(DWE.gpsX) > (DWE.GPS_OFF_X or 1.05)
                else
                    if Fits(m) then follow.flipped = nil
                    elseif Fits(-m) then m = -m; follow.flipped = true
                    else detach = true end
                    if hb * 2 > 2 * half - 16 then detach = true end
                end
                -- Retour a l'ecran : on raccroche seulement si le PNJ y reste un instant (sinon,
                -- au bord, la bulle sautait entre le PNJ et la place sans PNJ).
                if follow.gpsDetached and not detach then
                    local now = GetTime and GetTime() or 0
                    follow.backSince = follow.backSince or now
                    if now - follow.backSince < (DWE.GPS_BACK_DELAY or 0.4) then detach = true end
                else
                    follow.backSince = nil
                end
            end
        else
            follow.flipped = nil
        end
    end
    if DWE.followLog then
        -- (journal : decision du GPS, seulement quand elle change)
        local cs = DWE.CamYaw and select(2, DWE.CamYaw())
        local line = string.format("gps x=%s cam=%s%s -> %s", DWE.gpsX and string.format("%.2f", DWE.gpsX) or "?",
            tostring(cs), (DWE.CamUnsure and DWE.CamUnsure()) and " (incertaine)" or "", detach and "centre" or "accroche")
        if line ~= follow.gpsLogged then follow.gpsLogged = line; DWE.FLog(line) end
    end
    if detach then
        follow.gpsDetached = true
        -- (comme une plaque perdue, Unpin : echelle normale, disposition sans PNJ)
        SetFrameScales(1)
        if DWE.FramedWheelFollows() then
            if not follow.framedLaid and DWE.FramedNoPlate then DWE.FramedNoPlate() end
        elseif not follow.lostLaid then pcall(DWE.LostLayout) end
        return
    end
    DWE.LeaveLostLayout()
    SetFrameScales(usc)
    follow.gpsDetached = nil
    DWE.wheelSideNow = m
    -- (cote change : la roue est redessinee en miroir tout de suite)
    if DWE.wheelSideShown ~= m then
        DWE.wheelSideShown = m
        if DWE.UpdateVisuals then pcall(DWE.UpdateVisuals) end
    end
    if DWE.GpsActive() and DWE.gpsSpotOn and not follow.camOn then
        if DWE.gpsX then DWE.PlaceNpcSpot(DWE.gpsX, sf) end
        -- (camera tournee au clic gauche, place inconnue : le point reste ou il etait)
        if follow.spotOn then plate = DWE.npcSpot end
    end
    choiceBox:ClearAllPoints()
    -- Ecart sur le cote : un grand PNJ (elfe, tauren) n'eloigne plus la roue, seule la hauteur suit.
    -- (Plafond proche de celui du nain : plus la roue est loin du PNJ, plus elle semble flotter
    -- quand on tourne autour ou qu'on s'approche, car le zoom suit la camera, pas la distance.)
    local kx = f * math.min(0.7, sf)
    local cwx, cwy = co and co.wx or 0, co and co.wy or 0
    -- Remontee manette plafonnee : le haut de la roue reste sous le bas de la bulle quand elles
    -- se touchent sur le cote. Elle passait dans la bulle camera reculee, et tremblait contre elle
    -- en bougeant la camera (Nearyn 13/12, a la manette).
    if padLift > 0 then padLift = DWE.PadLiftCap(padLift, wy + cwy, o, k, kx, wheelX, closeDrop, ws, bs, co) end
    choiceBox:SetPoint(m == 1 and "LEFT" or "RIGHT", plate, "CENTER", m * (wheelX * kx + cwx) / ws, (wy + cwy + padLift) / ws)
    DWE.SnapToPixels(choiceBox)
    if DWE.FramedWheelFollows() then
        -- Theme en cadre qui suit le PNJ (Nearyn 16/12) : le texte accroche au-dessus de la roue,
        -- du meme cote du PNJ. Un seul bloc : il ne passe jamais sur la roue, et le GPS ci-dessus
        -- decroche le tout s'il ne tient pas dans la largeur de l'ecran. (Texte de l'autre cote,
        -- ou a hauteur fixe : il ecrasait le personnage ou sortait de l'ecran, abandonne.)
        -- (meme largeur, memes ecarts que la disposition fixe du theme)
        DWE.FramedStackText(m == -1 and -1 or 1, 1)
        DWE.SnapToPixels(textBox)
    elseif not DWE.IsCinema() then
        local tp = m == 1 and "BOTTOMRIGHT" or "BOTTOMLEFT"
        textBox:ClearAllPoints()
        textBox:SetPoint(tp, plate, "CENTER", m * (o.textX * k + (co and co.tx or 0)) / ts,
            (o.textY * k - closeDrop + (co and co.ty or 0)) / ts)
        DWE.SetGripCorner(textBox, tp)
    end
    DWE.SetGripCorner(choiceBox, m == 1 and "TOPLEFT" or "TOPRIGHT")
    if DWE.Bubble then
        local mx, my = DWE.ModelBubbleOffset()
        -- Bulle pres du bord de l'ecran ("GPS 3D", comme la roue) : decalee vers l'interieur juste
        -- assez pour rester entiere (le jeu ne la retient pas dans l'ecran quand elle suit le PNJ).
        local shift = 0
        if DWE.gpsX and UIParent and DWE.BubbleMaxWidth then
            local okW, bw = pcall(DWE.BubbleMaxWidth)
            if okW and type(bw) == "number" then
                local half = UIParent:GetWidth() / 2
                local cx = DWE.gpsX * half + (m * o.bubbleX + mx) * k + (co and co.bx or 0)
                local hb = bw * bs / 2
                local mg = 8 + (follow.gpsErr or (DWE.GPS_MARGIN or 0) * half)
                if cx + hb > half - mg then shift = (half - mg) - (cx + hb)
                elseif cx - hb < -half + mg then shift = (-half + mg) - (cx - hb) end
            end
        end
        DWE.bubbleGpsShift = shift
        DWE.Bubble.Pin(plate, ((m * o.bubbleX + mx) * k + (co and co.bx or 0) + shift) / bs,
            ((o.bubbleY + my) * k - closeDrop + (co and co.by or 0)) / bs)
    end
end

-- Theme en cadre dont la roue suit le PNJ : sans plaque, roue et texte a leur place de theme en
-- cadre (pas la disposition sans PNJ des bulles), une seule fois ; la roue repart sur le PNJ des
-- que sa plaque revient.
function DWE.FramedLaid() return follow.framedLaid == true end
function DWE.FramedNoPlate()
    -- PNJ hors de l'ecran : la disposition de tous les themes (roue centree au-dessus des barres,
    -- texte dessus), fixe jusqu'au retour du PNJ (Nearyn 16/12).
    follow.framedLaid = true
    if follow.plate then
        follow.plate = nil
        SetFrameScales(1)
        if DWE.FLog then DWE.FLog("decroche (theme en cadre)") end
    end
    if not follow.lostLaid then
        if DWE.InInstanceLayout() then pcall(DWE.InstanceLayout) else pcall(DWE.LostLayout) end
    end
end

local function Unpin()
    if not follow.plate then return end
    if DWE.FLog then DWE.FLog("decroche (plaque perdue, place fixe)") end
    follow.plate = nil
    SetFrameScales(1)
    if DWE.InInstanceLayout() then pcall(DWE.InstanceLayout) else pcall(DWE.LostLayout) end
end

-- A la manette, a la fermeture du gossip, le jeu enleve la cible ; la plaque du PNJ n'existait
-- que parce qu'il etait la cible, et le jeu la retire 0,3 s plus tard (deja le cas en 1.7.0).
-- Seul "toujours afficher les plaques" la garde. On l'active a ce moment-la seulement, avec une
-- distance d'affichage tres courte (seuls le PNJ et ceux colles a lui sont concernes), puis tout
-- est remis a la fin de la conversation. A la souris la cible reste : rien n'est change.
DWE.NEAR_PLATES = "5"
function DWE.KeepNPCPlate()
    if not (follow.plate and GetCVar and SetCVar) or (InCombatLockdown and InCombatLockdown()) then return end
    -- Cible gardee (souris) : rien a faire. L'unite "npc" n'existe plus a cet instant (fermeture
    -- du gossip) : on compare la cible au PNJ retenu, par son identifiant.
    if Check(UnitIsUnit, "target", "npc") then return end
    local okT, tg = pcall(UnitGUID, "target")
    if okT and tg and tg == DWE.lastNPC.guid then return end
    DWE.ShowNearPlates("cible enlevee par le jeu")
end
-- Plaques proches affichees le temps de la conversation (toujours afficher + distance courte),
-- reglages du joueur rendus a la fin. Aussi a l'ouverture quand le jeu n'a donne aucune plaque :
-- touche d'interaction sans cible, la plaque d'interaction disparait a l'ouverture (The Den, 01/12).
function DWE.ShowNearPlates(why)
    if not (GetCVar and SetCVar) or (InCombatLockdown and InCombatLockdown()) then return end
    if DWE.softSaved and DWE.softSaved.nameplateShowAll then return end
    local okA, all = pcall(GetCVar, "nameplateShowAll")
    local okD, dist = pcall(GetCVar, "nameplateMaxDistance")
    if not (okA and all) or all == "1" then
        DWE.FLog("plaques toujours affichees deja actives (" .. tostring(all) .. ")")
        return
    end
    DWE.softSaved = DWE.softSaved or {}
    if okD and dist then
        DWE.softSaved.nameplateMaxDistance = dist
        pcall(SetCVar, "nameplateMaxDistance", DWE.NEAR_PLATES)
    end
    DWE.softSaved.nameplateShowAll = all
    pcall(SetCVar, "nameplateShowAll", "1")
    DialogueWheelE_PlateRestore = DialogueWheelE_PlateRestore or {}
    DialogueWheelE_PlateRestore.soft = DWE.softSaved
    local _, nowA = pcall(GetCVar, "nameplateShowAll")
    local _, nowD = pcall(GetCVar, "nameplateMaxDistance")
    DWE.FLog(tostring(why) .. " : plaques proches gardees (toujours=" .. tostring(all) .. "->" .. tostring(nowA)
        .. ", distance=" .. tostring(dist) .. "->" .. tostring(nowD) .. ")")
end

follower:SetScript("OnEvent", function(_, event, unit)
    -- Fin du gossip, mais aussi fin de la liste de quetes (QUEST_GREETING -> QUEST_DETAIL) ou
    -- cible enlevee par le jeu (manette) : la plaque du PNJ allait disparaitre pareil.
    if event == "GOSSIP_CLOSED" or event == "QUEST_FINISHED" or event == "PLAYER_TARGET_CHANGED" then
        pcall(DWE.KeepNPCPlate)
    end
    pcall(MaskFriendlyPlates)
end)


local function CursorUI()
    local x, y = GetCursorPosition()
    local ui = UIParent:GetEffectiveScale()
    return x / ui, y / ui
end

-- Clic droit maintenu sur la roue ou le texte. Pendant le suivi : on change l'ecart par
-- rapport au PNJ (d'apres le deplacement de la souris, sans rien mesurer) et ils restent
-- accroches. Sinon : deplacement classique de la position fixe.
-- Un clic qui termine un deplacement ne doit pas choisir une option ni avancer la bulle.
function DWE.JustDragged()
    return DWE.dragActive or (GetTime and DWE.dragEndT and GetTime() - DWE.dragEndT < 0.25) or false
end

function DWE.DragStart(which)
    if DWE.MoveBlocked() then return end
    DWE.dragActive = true
    -- (suivi arrete, place fixe : un reste de la conversation precedente ne doit pas envoyer le
    -- deplacement vers le suivi, qui ne tourne plus ; la roue restait coincee, Nearyn 07/12)
    local live = follower:IsShown()
    -- Theme en cadre dont seule la roue suit le PNJ : le texte a sa place fixe, deplacee comme
    -- telle (il ne bougeait pas : le deplacement reglait l'ecart au PNJ d'une bulle, Nearyn 15/12).
    if which == "text" and DWE.FramedWheelFollows and DWE.FramedWheelFollows() then
        if follow.plate or follow.lostLaid then
            -- (accroche : on regle son ecart au PNJ, a lui seul ; la roue ne bouge pas)
            local o = NPCOffset()
            local cx, cy = CursorUI()
            dragging = { which = which, ft = true, cx = cx, cy = cy, ox = o.fwX, oy = o.fwY }
            return
        end
    end
    -- Disposition sans PNJ a l'ecran : on deplace la roue ou la bulle de cette disposition.
    if live and not follow.plate and follow.lostLaid and not DWE.bookMode then
        local off = DWE.LostOffTable(follow.layInst, true)
        local cx, cy = CursorUI()
        local w = which == "wheel"
        dragging = { which = which, lost = true, cx = cx, cy = cy,
            ox = tonumber(off.wx) or 0, oy = tonumber(off[w and "wy" or "by"]) or 0 }
        return
    end
    if live and follow.plate and not (DWE.bookMode and which == "text") and DWE.CamOffOn() then
        -- Camera de conversation : son propre ecart, rien d'autre ne bouge.
        local co = DWE.CamOffTable(true)
        local cx, cy = CursorUI()
        local p = which == "wheel" and "w" or which == "text" and "t" or "b"
        dragging = { which = which, cam = p, cx = cx, cy = cy, ox = co[p .. "x"], oy = co[p .. "y"] }
        return
    end
    if live and follow.plate and not (DWE.bookMode and which == "text") then
        local o = NPCOffset()
        local cx, cy = CursorUI()
        dragging = { which = which, cx = cx, cy = cy, ox = o[which .. "X"], oy = o[which .. "Y"] }
        local key
        if which == "wheel" then key = DWE.ModelKeyFor(DialogueWheelE_ModelWheel, DWE.MODEL_WHEEL)
        else key = DWE.ModelKeyFor(DialogueWheelE_ModelOffset, DWE.MODEL_BUBBLE) end
        -- Maj enfoncee : pour CE PNJ seulement (monte, assis, agrandi...), pas tout son modele.
        -- (il part du reglage de son modele, puis le garde pour lui)
        if IsShiftKeyDown and IsShiftKeyDown() and DWE.NpcKey() then
            local store = which == "wheel" and "DialogueWheelE_ModelWheel" or "DialogueWheelE_ModelOffset"
            local nk = DWE.NpcKey()
            if type(_G[store]) ~= "table" then _G[store] = {} end
            if type(_G[store][nk]) ~= "table" then
                local x, y
                if which == "wheel" then x, y = DWE.ModelWheel(nil, follow.zoomF or 1)
                else x, y = DWE.ModelBubbleOffset(nil, follow.zoomF or 1) end
                _G[store][nk] = { pts = { { z = follow.zoomF or 1, x = x, y = y } } }
            end
            key = nk
        end
        if which == "wheel" and key then
            -- la roue se regle pour ce modele (et ce zoom), pas pour tous
            dragging.model, dragging.z = key, follow.zoomF or 1
            dragging.mx, dragging.my = DWE.ModelWheel(key, dragging.z)
        end
        if which == "bubble" and key then
            -- la bulle se regle pour ce modele de PNJ (race et sexe), pas pour tous, et pour ce zoom
            dragging.model, dragging.z = key, follow.zoomF or 1
            dragging.ox, dragging.oy = DWE.ModelBubbleOffset(key, dragging.z)
        end
        return
    end
    local frame = (which == "wheel") and choiceBox or textBox
    -- Position fixe : deplacee par nous, d'apres la souris (le jeu peut retirer a la roue le
    -- droit d'etre deplacee apres l'avoir vue accrochee a une plaque : IsMovable() = false,
    -- StartMoving ne faisait plus rien, vu le 01/12).
    local okP, point, rel, relPoint, x, y = pcall(frame.GetPoint, frame, 1)
    if not DWE.bookMode and okP and point and rel ~= nil and rel ~= UIParent then
        -- (accroche a un autre cadre, ex. le texte a cote de la roue : remis par rapport a l'ecran)
        local okL, l = pcall(frame.GetLeft, frame)
        local okB, b = pcall(frame.GetBottom, frame)
        if okL and okB and type(l) == "number" and type(b) == "number" then
            frame:ClearAllPoints()
            frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
            okP, point, rel, relPoint, x, y = true, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b
        end
    end
    if not DWE.bookMode and okP and point and (rel == nil or rel == UIParent) and type(x) == "number" then
        local cx, cy = CursorUI()
        DWE.fixedDrag = { frame = frame, point = point, relPoint = relPoint or point, x = x, y = y, cx = cx, cy = cy,
            k = (frame.GetScale and frame:GetScale() or 1) }
        frame.dweMoving = true
        DWE.fixedDragDriver:Show()
        return
    end
    pcall(frame.SetMovable, frame, true)
    frame.dweMoving = pcall(frame.StartMoving, frame)
end
-- Deplacement a la souris d'une position fixe (voir DragStart).
DWE.fixedDragDriver = CreateFrame("Frame")
DWE.fixedDragDriver:Hide()
DWE.fixedDragDriver:SetScript("OnUpdate", function(self)
    local d = DWE.fixedDrag
    if not d then self:Hide() return end
    local cx, cy = CursorUI()
    local k = (d.k and d.k > 0) and d.k or 1
    d.frame:ClearAllPoints()
    d.frame:SetPoint(d.point, UIParent, d.relPoint, d.x + (cx - d.cx) / k, d.y + (cy - d.cy) / k)
end)

function DWE.DragStop(which)
    DWE.dragActive = nil
    DWE.dragEndT = GetTime and GetTime() or 0
    if dragging and dragging.which == which then
        dragging = nil
        return
    end
    local frame = (which == "wheel") and choiceBox or textBox
    if not frame.dweMoving then return end
    frame.dweMoving = nil
    if DWE.fixedDrag and DWE.fixedDrag.frame == frame then
        DWE.fixedDrag = nil
        DWE.fixedDragDriver:Hide()
    else
        pcall(frame.StopMovingOrSizing, frame)
    end
    if frame == textBox and DWE.bookMode then
        -- Livre : sa propre position, separee de celle du texte des PNJ.
        local ok, point, _, relPoint, x, y = pcall(textBox.GetPoint, textBox)
        if ok and point then DWE.BookPosSet({ point = point, relPoint = relPoint, x = x, y = y }) end
    elseif frame == textBox then DWE.SaveTextPosition() else DWE.SavePosition() end
end

local function UpdateDrag()
    if dragging and dragging.lost then
        local cx, cy = CursorUI()
        local off = DWE.LostOffTable(follow.layInst)
        local w = dragging.which == "wheel"
        off[w and "wx" or "bx"] = math.floor(dragging.ox + cx - dragging.cx + 0.5)
        if not w then off.wx, off.bx = off.bx, nil end
        off[w and "wy" or "by"] = math.floor(dragging.oy + cy - dragging.cy + 0.5)
        pcall(DWE.LostLayout, follow.layInst)
        return
    end
    if not (dragging and follow.plate) then dragging = nil return end
    if dragging.cam then
        local cx, cy = CursorUI()
        local co = DWE.CamOffTable(true)
        -- (la roue et le texte vont vers l'exterieur, comme leur cote : en miroir roue a gauche)
        local mm = (dragging.cam ~= "b" and DWE.WheelLeft()) and -1 or 1
        co[dragging.cam .. "x"] = math.floor(dragging.ox + mm * (cx - dragging.cx) + 0.5)
        co[dragging.cam .. "y"] = math.floor(dragging.oy + (cy - dragging.cy) + 0.5)
        pcall(AnchorTo, follow.plate)
        return
    end
    local cx, cy = CursorUI()
    if type(DialogueWheelE_NPCOffset) ~= "table" then DialogueWheelE_NPCOffset = {} end
    local o = DialogueWheelE_NPCOffset
    NPCOffset()
    local k = (follow.zoomF or 1) * (follow.sizeF or 1)
    local m = (DWE.WheelLeft() and -1 or 1) * (follow.flipped and -1 or 1)
    -- La roue garde un ecart lateral plafonne (voir AnchorTo) : meme facteur ici.
    local kx = dragging.which == "wheel" and (follow.zoomF or 1) * math.min(0.7, follow.sizeF or 1) or k
    if dragging.ft then
        -- (texte au-dessus de la roue : son decalage par rapport a elle)
        o.fwX = (tonumber(dragging.ox) or 0) + m * (cx - dragging.cx)
        o.fwY = (tonumber(dragging.oy) or 0) + (cy - dragging.cy)
        if follow.plate then pcall(AnchorTo, follow.plate) else pcall(DWE.FramedStackText, 1, 1) end
        return
    end
    if dragging.model and dragging.which == "bubble" then
        DWE.SetModelBubbleOffset(dragging.model, dragging.z,
            dragging.ox + (cx - dragging.cx) / k, dragging.oy + (cy - dragging.cy) / k)
        pcall(AnchorTo, follow.plate)
        return
    end
    if dragging.which == "wheel" and dragging.model then
        -- (tout pour ce modele : eloignement et hauteur)
        DWE.SetModelWheel(dragging.model, dragging.z,
            dragging.mx + m * (cx - dragging.cx) / kx, dragging.my + (cy - dragging.cy) / k)
    else
        o[dragging.which .. "X"] = dragging.ox + m * (cx - dragging.cx) / kx
        o[dragging.which .. "Y"] = dragging.oy + (cy - dragging.cy) / k
    end
    pcall(AnchorTo, follow.plate)
end

-- Re-accroche apres un changement de taille (les ecarts dependent de l'echelle).
function DWE.Repin()
    if follow.plate then pcall(AnchorTo, follow.plate) end
end

-- Bouton des options : remet les ecarts et les tailles par defaut.
-- Places reglees a la main qui ont une valeur fournie avec l'addon (bulle et roue de chaque
-- modele de PNJ, dispositions sans PNJ) : "Reinitialiser" revient a ces valeurs (Nearyn 16/12).
-- Elles sont d'abord mises de cote (le 01/12 ce bouton avait efface des heures de calibrage) :
-- /storytale restorepos les remet.
DWE.RESET_KEEP = { "ModelOffset", "ModelWheel", "LostOff", "InstOff", "LostOffPad", "InstOffPad", "CamOff" }
function DWE.ResetCalibrations()
    local saved, any = { t = time and time() or 0 }, false
    for _, k in ipairs(DWE.RESET_KEEP) do
        local v = _G["DialogueWheelE_" .. k]
        if type(v) == "table" and next(v) ~= nil then saved[k] = v; any = true end
        _G["DialogueWheelE_" .. k] = nil
    end
    -- (une remise a zero sur rien ne remplace pas la sauvegarde precedente)
    if any then DialogueWheelE_CalibBackup = saved end
end
function DWE.RestoreCalibrations()
    local b = DialogueWheelE_CalibBackup
    if type(b) ~= "table" then return false end
    for _, k in ipairs(DWE.RESET_KEEP) do
        if type(b[k]) == "table" then _G["DialogueWheelE_" .. k] = b[k] end
    end
    if DWE.Repin then pcall(DWE.Repin) end
    return true
end
function DWE.ResetNPCOffset()
    DialogueWheelE_NPCOffset = nil
    DWE.ResetCalibrations()
    DialogueWheelE_BookPos = nil
    DialogueWheelE_DUIPos = nil
    DialogueWheelE_ThemePos = nil
    DialogueWheelE_FollowTextPos = nil
    if DWE.DUIToLeft then DWE.DUIToLeft() end
    DialogueWheelE_BookScale, DialogueWheelE_NoteScale = nil, nil
    DialogueWheelE_RoundScale, DialogueWheelE_RoundPos = nil, nil
    DialogueWheelE_QuestWidth = nil
    DialogueWheelE_TextW, DialogueWheelE_TextH, DialogueWheelE_CineTextW = nil, nil, nil
    DialogueWheelE_TextWs = {}
    DialogueWheelE_WheelWidth, DialogueWheelE_BubbleWidth, DialogueWheelE_WheelH = nil, nil, nil
    DWE.ApplyScale()
    if choiceBox:IsShown() then DWE.UpdateVisuals() end
    if DWE.Bubble then DWE.Bubble.Refit() end
    if DWE.ResetSpokenPlace then DWE.ResetSpokenPlace() end
end
-- Le lecteur Spoken (carte, lecteur facon DialogueUI) retourne a la place par defaut de
-- Storytale : on oublie la place que Spoken a retenue apres un deplacement.
function DWE.ResetSpokenPlace()
    local env = rawget(_G, "SpokenEnv")
    local addon = type(env) == "table" and rawget(env, "Addon")
    if type(addon) ~= "table" or type(addon.Layout) ~= "function" then return end
    local ok, layout = pcall(addon.Layout, addon)
    if not ok or type(layout) ~= "table" then return end
    layout.Minimal, layout.DialogueUI = nil, nil
    if DWE.SpokenPlayersPlace then pcall(DWE.SpokenPlayersPlace) end
end

--------------------------------------------------------------------------------
-- Poignees de redimensionnement et verrouillage
--------------------------------------------------------------------------------
-- La poignee est toujours dans le coin bas-droit. Clic gauche maintenu et glisser : vers la
-- droite = plus large, vers le bas = plus haut. Rien n'est mesure (compatible avec
-- l'accrochage au PNJ) : seul le deplacement de la souris compte, ajoute a la taille connue.

function DWE.IsLocked()
    return DialogueWheelE_Locked == true
end
-- BlizzMove avec son option "Exiger une touche" (requireMoveModifier) : ses fenetres ne se
-- deplacent qu'en tenant Maj. Celles de Storytale font pareil, le meme geste partout (demande de
-- Meta1337, 17/12). Sans BlizzMove ou sans cette option : rien ne change.
function DWE.BlizzMoveShift()
    local db = rawget(_G, "BlizzMoveDB")
    if not (rawget(_G, "BlizzMove") and type(db) == "table" and db.requireMoveModifier) then return false end
    return not (IsShiftKeyDown and IsShiftKeyDown())
end
-- Deplacement refuse : verrouille, ou Maj attendue (BlizzMove).
function DWE.MoveBlocked()
    return DWE.IsLocked() or DWE.BlizzMoveShift()
end

local grips = {}

-- Place la poignee. `anchorPoint` : point d'accroche du cadre. Accroche par le milieu (bulle
-- au-dessus de la tete), le cadre grandit des deux cotes : la souris compte double.
function DWE.SetGripCorner(frame, anchorPoint)
    local g = frame.dweGrip
    if not g then return end
    -- (sans point : celui d'avant, la poignee est seulement reposee sur son coin)
    if anchorPoint then frame.dweGripPoint = anchorPoint else anchorPoint = frame.dweGripPoint end
    g.both = (anchorPoint == "TOP" or anchorPoint == "BOTTOM" or anchorPoint == "CENTER")
    g:ClearAllPoints()
    -- Coin visible : celui du dessin s'il depasse du cadre (marges du theme, page de la note).
    local ox, oy = frame.dweGripX or 8, frame.dweGripY or 8
    -- Cadre qui s'etend vers la gauche (apercu de quete, roue a gauche) : poignee en miroir.
    g.mirror = frame.dweGripLeft and true or nil
    local l, rgt = g.mirror and 1 or 0, g.mirror and 0 or 1
    for _, t in ipairs({ g:GetNormalTexture(), g:GetHighlightTexture(), g:GetPushedTexture() }) do
        if t then t:SetTexCoord(l, rgt, 0, 1) end
    end
    if g.mirror then
        g:SetPoint("BOTTOMLEFT", frame.dweGripAnchor or frame, "BOTTOMLEFT", -(ox - 6), -(oy - 6))
    else
        g:SetPoint("BOTTOMRIGHT", frame.dweGripAnchor or frame, "BOTTOMRIGHT", ox - 6, -(oy - 6))
    end
    g.dweNoGrip = frame.dweNoGrip
    -- (une poignee nait visible : creee apres le verrouillage, carnet ou bibliotheque ouverts
    -- plus tard, elle restait affichee alors que les fenetres sont verrouillees)
    g:SetShown(not frame.dweNoGrip and not DWE.IsLocked() and not DWE.GripCineOff(frame))
end

-- (Cinematique : pas de poignee, la disposition du bandeau est automatique ; le triangle
-- chevauchait la replique et les choix, Nearyn 06/12)
-- (ancien style : la roue garde sa poignee, seule la replique du bandeau n'en a pas)
function DWE.GripCineOff(frame)
    if frame == textBox then return DWE.IsCinema() end
    if frame == choiceBox then return DWE.CineBand() end
    return DWE.IsCinema()
end
function DWE.ApplyLock()
    for _, g in ipairs(grips) do g:SetShown(not DWE.IsLocked() and not g.dweNoGrip and not DWE.GripCineOff(g:GetParent())) end
end

-- Poignee invisible ; visible seulement quand la souris est sur son cadre (ou sur la poignee).
local function GripAlpha(g)
    if g.hover or g.resize then return 1 end
    local f = g:GetParent()
    -- Toujours un peu visible (sinon on ne sait pas qu'on peut redimensionner), plus au survol.
    return (f and f.dweHover) and 1 or 0.55
end
local function RefreshGrip(frame)
    local g = frame and frame.dweGrip
    if g then
        g:SetAlpha(GripAlpha(g))
        -- Survol de la fenetre : triangle bleu brillant, bien visible.
        local hot = g.hover or g.resize or (frame.dweHover and true)
        local t = g:GetNormalTexture()
        if t then
            if hot then t:SetVertexColor(0.35, 0.8, 1) else t:SetVertexColor(1, 1, 1) end
            t:SetBlendMode(hot and "ADD" or "BLEND")
        end
    end
end
-- A appeler sur OnEnter / OnLeave du cadre et de ses lignes (passer d'un cadre a une de ses
-- lignes declenche OnLeave puis OnEnter : la mise a jour est donc legerement differee).
function DWE.SetFrameHover(frame, on)
    frame.dweHover = on and true or nil
    if on or not (C_Timer and C_Timer.After) then RefreshGrip(frame) return end
    C_Timer.After(0.05, function() RefreshGrip(frame) end)
end

local function ResizeStep(grip)
    local r = grip.resize
    if not r then return end
    local x, y = CursorUI()
    local dx, dy = x - r.x, y - r.y
    if grip.mirror then dx = -dx end -- poignee a gauche : tirer vers la gauche elargit
    r.spec.set(r.w + (grip.both and 2 or 1) * dx, r.h - dy)
end

-- spec = { get = function() return largeur, hauteur end, set = function(l, h) end }
function DWE.MakeResizeGrip(frame, spec)
    local g = CreateFrame("Button", nil, frame)
    frame.dweGrip = g
    grips[#grips + 1] = g
    g.dweIsGrip = true
    g:SetSize(20, 20)
    g:SetFrameLevel(frame:GetFrameLevel() + 20)
    g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    g:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    g:SetAlpha(0.55)
    -- Survol suivi par OnEnter/OnLeave : IsMouseOver est interdit quand le cadre est
    -- accroche a une plaque de nom.
    g:SetScript("OnEnter", function(self) self.hover = true; self:SetAlpha(1) end)
    g:SetScript("OnLeave", function(self)
        self.hover = false
        self:SetAlpha(GripAlpha(self))
    end)
    if frame.HookScript then
        frame:HookScript("OnEnter", function() DWE.SetFrameHover(frame, true) end)
        frame:HookScript("OnLeave", function() DWE.SetFrameHover(frame, false) end)
    end
    g:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or DWE.IsLocked() then return end
        local x, y = CursorUI()
        local w, h = spec.get()
        self.resize = { spec = spec, x = x, y = y, w = w or 0, h = h or 0 }
        self:SetScript("OnUpdate", ResizeStep)
    end)
    g:SetScript("OnMouseUp", function(self)
        if self.resize and spec.done then pcall(spec.done) end
        self.resize = nil
        self:SetScript("OnUpdate", nil)
        self:SetAlpha(GripAlpha(self))
    end)
    DWE.SetGripCorner(frame, "TOPLEFT")
    return g
end

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
DWE.FRAME_MAX_W = 720 -- largeur max des cadres a la poignee

-- Roue : largeur libre (la hauteur suit le nombre de choix).
DWE.MakeResizeGrip(choiceBox, {
    get = function()
        local ok, w = pcall(choiceBox.GetWidth, choiceBox)
        return (ok and type(w) == "number" and w > 0) and w or DWE.WheelWidth(), DWE.WheelFrameH and DWE.WheelFrameH() or 0
    end,
    set = function(w, h)
        DialogueWheelE_WheelWidth = math.floor(Clamp(w, 160, DWE.FRAME_MAX_W))
        DialogueWheelE_WheelH = nil
        DWE.UpdateVisuals()
    end,
})
-- Popup : largeur max (ou le texte passe a la ligne) ; la hauteur suit toujours le texte.
DWE.MakeResizeGrip(textBox, {
    get = function()
        if textBox.dweBook == true then return BOOK_W * DWE.BookScaleWanted(), 0 end
        if textBox.dweBook == "note" then
            -- Stele ronde : la poignee suit le disque entier, pas la largeur du texte.
            if DWE.RoundNow() and textBox.dweOuter then return textBox.dweOuter * DWE.NoteScale(), 0 end
            return NOTE_W * DWE.NoteScale(), 0
        end
        local okH, th = pcall(textBox.GetHeight, textBox)
        return textBox.dweW or 380, (okH and type(th) == "number") and th or 0
    end,
    done = function()
        if textBox.dweBook == true or textBox.dweBook == "note" then
            DWE.bookRelayoutT = nil; DWE.UpdateTextPanelVisuals()
        end
    end,
    set = function(w, h)
        if textBox.dweBook == "note" then
            local sc = DWE.RoundNow() and Clamp(w / (textBox.dweOuter or NOTE_W), DWE.RoundMinScale(), 2) or Clamp(w / NOTE_W, 0.6, 2)
            sc = math.floor(sc * 100 + 0.5) / 100
            if DWE.RoundNow() then DialogueWheelE_RoundScale = sc else DialogueWheelE_NoteScale = sc end
            DWE.SetBookScale(sc, true)
            DWE.SetGripCorner(textBox, "BOTTOMRIGHT")
            -- Stele ronde : pendant le glisser, seulement l'echelle (d'un bloc, sans clignoter) ;
            -- le texte est remis en page au lacher.
            if DWE.RoundNow() then return end
            local now = GetTime and GetTime() or 0
            if not DWE.bookRelayoutT or now - DWE.bookRelayoutT > 0.1 then
                DWE.bookRelayoutT = now
                DWE.UpdateTextPanelVisuals()
            end
            return
        end
        if textBox.dweBook == true then
            DialogueWheelE_BookScale = math.floor(Clamp(w / BOOK_W, 0.5, 2) * 100 + 0.5) / 100
            DWE.SetBookScale(DialogueWheelE_BookScale, true)
            DWE.SetGripCorner(textBox, "BOTTOMRIGHT")
            -- Texte remis en page pendant le glisser (au plus 10 fois par seconde), puis au lacher.
            local now = GetTime and GetTime() or 0
            if not DWE.bookRelayoutT or now - DWE.bookRelayoutT > 0.1 then
                DWE.bookRelayoutT = now
                DWE.UpdateTextPanelVisuals()
            end
            return
        end
        -- (largeur bornee : au-dela, les cadres s'etiraient sans fin, Nearyn 08/12)
        DWE.TextWSet(math.floor(Clamp(w, 160, DWE.FRAME_MAX_W)))
        DialogueWheelE_TextH = nil
        DWE.UpdateTextPanelVisuals()
    end,
})

-- Les plaques ne sont relues que quelques fois par seconde (pas a chaque image : parcourir
-- toutes les plaques en ville a chaque image fait ramer). Une fois accrochee, la roue suit
-- la plaque d'elle-meme ; une nouvelle plaque est masquee par l'evenement NAME_PLATE_UNIT_ADDED.
local SCAN_FAST, SCAN_SLOW = 0.03, 0.15

follower:SetScript("OnUpdate", DWE.Prof("suivi du PNJ", function(_, elapsed)
    local measured = PollMeasure(elapsed)
    if dragging then
        UpdateDrag()
    elseif follow.plate and (measured or math.abs(ZoomFactor() - (follow.zoomF or 1)) > 0.003
        or DWE.CamOffOn() ~= (follow.camOn or false)) then
        pcall(AnchorTo, follow.plate) -- zoom en cours ou taille du PNJ connue : on suit
    elseif follow.plate then
        -- Meme PNJ, page de dialogue suivante : la liste n'a plus la meme hauteur (ex. garde de
        -- Hurlevent, 12 choix puis "Au revoir" seul), ou la bulle vient d'apparaitre ou de
        -- disparaitre. La roue se replace selon la liste actuelle, pas celle du debut.
        local h, b = DWE.WheelAnchorKey()
        if h ~= follow.wheelH or b ~= follow.bubbleOn then pcall(AnchorTo, follow.plate)
        elseif DWE.gpsOn and not follow.camOn and DWE.NPCScreenX then
            -- "GPS 3D" : la roue suit la plaque d'elle-meme, mais le cote de la roue et le decalage
            -- de la bulle ne se recalculent qu'en la replacant. Dix fois par seconde, si le PNJ a
            -- bouge a l'ecran (camera tournee, joueur deplace), on la replace.
            -- (le point du PNJ suit a chaque image ; le cote de la roue, dix fois par seconde)
            if follow.spotOn and DWE.gpsSpotOn then
                local okS, sx = pcall(DWE.NPCScreenX)
                if okS and sx then DWE.PlaceNpcSpot(sx, follow.sizeF) end
            end
            follow.gpsT = (follow.gpsT or 0) + elapsed
            if follow.gpsT >= 0.1 then
                follow.gpsT = 0
                local okX, nx = pcall(DWE.NPCScreenX)
                nx = okX and nx or nil
                local was = DWE.gpsX
                -- (decroche en attendant que le PNJ reste a l'ecran : on revoit chaque fois)
                if (nx == nil) ~= (was == nil) or (nx and was and math.abs(nx - was) > 0.03)
                    or (follow.gpsDetached and follow.backSince) then
                    pcall(AnchorTo, follow.plate)
                end
            end
        end
    end
    -- Bloc centre par le GPS (PNJ derriere la camera) alors que le jeu garde sa plaque : la
    -- disposition sans PNJ est remesuree comme sans plaque (plus bas) ; sinon la bulle grandissait
    -- en s'ecrivant et chevauchait la roue (clic droit, video de Nearyn 17/12 10:30).
    if follow.plate and follow.gpsDetached and follow.lostLaid and not dragging and not DWE.dragActive then
        local now = GetTime and GetTime() or 0
        if now - (follow.lostT or 0) > 0.25 then
            follow.lostT = now
            pcall(DWE.LostLayout, follow.layInst)
        end
    end
    -- Le jeu remet l'opacite de certaines plaques apres leur apparition : on les recache a
    -- chaque image (sinon elles se voyaient une demi-seconde a l'entree en conversation).
    pcall(MaskFriendlyPlates)
    follow.wait = (follow.wait or 0) + elapsed
    if follow.plate and not follow.revealed then Reveal() end
    follow.scan = (follow.scan or 0) + elapsed
    if follow.scan < ((follow.plate or follow.revealed) and SCAN_SLOW or SCAN_FAST) then return end
    follow.scan = 0
    pcall(MaskFriendlyPlates)
    if followBroken then Reveal() return end

    local okFind, plate = pcall(FindNPCPlate)
    plate = okFind and plate or nil
    if plate then
        -- On attend un instant la taille du PNJ pour ne pas changer d'echelle sous les yeux.
        if not sizer.height and not sizer.broken and follow.wait < APPEAR_DELAY then return end
        if follow.plate ~= plate then
            local okA, errA = pcall(AnchorTo, plate)
            if okA then
                follow.plate = plate
                follow.kept = nil
                DWE.FLog("accroche a " .. tostring(PlateToken(plate)))
            else
                -- Refuse par le jeu : place fixe pour cette conversation (on reessaie a la
                -- suivante ; avant, le suivi restait coupe jusqu'au /reload).
                DWE.followError = tostring(errA)
                followBroken = true
                follow.plate = nil
                RestoreFixed()
            end
        end
        Reveal()
    else
        local framedF = DWE.FramedWheelFollows()
        if framedF then DWE.FramedNoPlate() else Unpin() end -- plaque perdue (PNJ hors champ...) : retour a la place fixe
        -- Disposition sans PNJ deja posee : remesuree souvent (recompenses qui s'ajoutent, nouvelle
        -- page) ; la liste grandit vers le haut, jamais sur les barres d'action (01/12).
        if follow.lostLaid and not DWE.dragActive then
            local now = GetTime and GetTime() or 0
            if now - (follow.lostT or 0) > 0.25 then
                follow.lostT = now
                pcall(DWE.LostLayout, follow.layInst)
            end
        end
        if DWE.InInstanceLayout() then
            -- (pas d'attente : dans un donjon la plaque ne viendra pas)
            if not follow.instLaid then pcall(DWE.InstanceLayout) end
            Reveal()
        elseif not follow.nearAsked and follow.wait > 0.12 and not Check(UnitIsUnit, "target", "npc") then
            -- (seulement sans cible : au clic droit la plaque arrive d'elle-meme, et afficher les
            -- plaques proches montrait en grand le nom des joueurs et PNJ voisins, 01/12)
            -- Aucune plaque (touche d'interaction, pas de cible) : on affiche les plaques proches,
            -- celle du PNJ arrive a l'image suivante ; delai d'attente compte a partir de la.
            follow.nearAsked = true
            follow.wait = 0
            pcall(DWE.ShowNearPlates, "aucune plaque a l'ouverture")
        elseif follow.wait > APPEAR_DELAY then
            -- Hors donjon, mais le jeu n'a pas donne de plaque pour ce PNJ (garde de Fossoyeuse,
            -- 01/12) : pas de pointe vers le vide (elle montrait le joueur), la mise en page sans
            -- pointe ; si la plaque arrive ensuite, la bulle s'y accroche.
            if not follow.instLaid then
                if DWE.FLog then DWE.FLog("pas de plaque pour ce PNJ : bulle sans pointe") end
                pcall(DWE.LostLayout)
            end
            Reveal()
        end
    end
end))

local function StartFollow()
    do
        local okZ, z = pcall(GetCameraZoom)
        DWE.FLog("debut suivi (deja lance=" .. tostring(follower:IsShown()) .. ") | zoom camera="
            .. tostring(okZ and z and string.format("%.2f", z)))
    end
    if not follower:IsShown() then followBroken = false end
    -- Un livre ne suit personne : sinon il s'accrochait au dernier PNJ a qui on avait parle
    -- (bougeait avec la camera, ne se laissait plus deplacer).
    if DWE.bookMode then
        if follower:IsShown() and DWE.StopFollow then DWE.StopFollow() end
        return
    end
    if not AttachEnabled() then
        -- Roue et bulle decrochees (position fixe) : pas de pointes, elles ne montrent personne.
        if DWE.Bubble and DWE.Bubble.SetNoTail then DWE.Bubble.SetNoTail(true) end
        DWE.SetWheelNoTail(true)
        -- Theme en cadre : la place de ce theme (chacun la sienne, Nearyn 07/12).
        if DWE.FramedTheme() then
            pcall(DWE.RestorePosition)
            pcall(DWE.RestoreTextPosition)
            pcall(DWE.EnsureTextPlaced)
        end
        -- Theme Cinematique (choix dans le bandeau) : pas de suivi, mais la plaque du PNJ est
        -- quand meme activee et masquee, comme sous la bulle : un PNJ qui a une plaque n'a plus
        -- son nom au-dessus de la tete (le nom de la cible restait affiche en Cinematique).
        if DWE.CineBand and DWE.CineBand() and not DWE.cinePlates then
            DWE.cinePlates = true
            DWE.plateSeen = nil
            if UnitGUID then
                DWE.plateSeen = {}
                for _, plate in ipairs(GetPlates()) do
                    local uf = plate.UnitFrame
                    if UsablePlate(plate) and uf and (uf:GetAlpha() or 0) > 0 then
                        local okG, g = pcall(UnitGUID, PlateToken(plate))
                        if okG and g then pcall(function() DWE.plateSeen[g] = true end) end
                    end
                end
            end
            follower:RegisterEvent("NAME_PLATE_UNIT_ADDED")
            pcall(follower.RegisterEvent, follower, "GOSSIP_CLOSED")
            pcall(follower.RegisterEvent, follower, "QUEST_FINISHED")
            pcall(follower.RegisterEvent, follower, "PLAYER_TARGET_CHANGED")
            SetFriendlyPlates(true)
            pcall(MaskFriendlyPlates)
        end
        return
    end
    if DWE.cinePlates then DWE.StopCinePlates() end
    if followBroken or follower:IsShown() then return end
    follow = {}
    -- Pointes rendues a la roue ET a la bulle : la disposition "PNJ perdu" de la conversation
    -- precedente les avait retirees, et "follow = {}" efface le drapeau qui devait les rendre
    -- (bulle restee sans pointe au hasard, vu le 07/12).
    if DWE.wheelNoTail then DWE.SetWheelNoTail(false) end
    if DWE.bubbleNoTail and DWE.Bubble and DWE.Bubble.SetNoTail then DWE.Bubble.SetNoTail(false) end
    -- Invisible le temps que la plaque apparaisse (1 ou 2 images), pour ne pas sauter.
    choiceBox:SetAlpha(0)
    textBox:SetAlpha(0)
    if DWE.bubble then DWE.bubble:SetAlpha(0) end
    -- Une plaque creee se cache aussitot (avant d'etre dessinee), pas a l'image suivante.
    -- Plaques deja visibles pour le joueur (avant que l'on change ses reglages).
    DWE.plateSeen = nil
    if UnitGUID then
        DWE.plateSeen = {}
        for _, plate in ipairs(GetPlates()) do
            local uf = plate.UnitFrame
            if UsablePlate(plate) and uf and (uf:GetAlpha() or 0) > 0 then
                local okG, g = pcall(UnitGUID, PlateToken(plate))
                if okG and g then pcall(function() DWE.plateSeen[g] = true end) end
            end
        end
        if DWE.followLog then
            local names = {}
            for _, plate in ipairs(GetPlates()) do
                local okN, n = pcall(UnitName, PlateToken(plate) or "")
                local uf = plate.UnitFrame
                names[#names + 1] = tostring(okN and n) .. "(" .. (UsablePlate(plate) and "ok" or "non")
                    .. " a=" .. tostring(uf and uf:GetAlpha()) .. ")"
            end
            DWE.FLog("plaques vues avant : " .. (#names > 0 and table.concat(names, ", ") or "aucune"))
        end
    end
    follower:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    pcall(follower.RegisterEvent, follower, "NAME_PLATE_UNIT_REMOVED")
    pcall(follower.RegisterEvent, follower, "GOSSIP_CLOSED")
    pcall(follower.RegisterEvent, follower, "QUEST_FINISHED")
    pcall(follower.RegisterEvent, follower, "PLAYER_TARGET_CHANGED")
    pcall(StartMeasure)
    SetFriendlyPlates(true)
    pcall(MaskFriendlyPlates)
    follower:Show()
end

-- Fin des plaques du theme Cinematique (voir StartFollow) : reglages rendus au jeu.
function DWE.StopCinePlates()
    if not DWE.cinePlates then return end
    DWE.cinePlates = nil
    if follower:IsShown() then return end -- (le suivi s'en sert : il les rendra lui-meme)
    follower:UnregisterEvent("NAME_PLATE_UNIT_ADDED")
    pcall(follower.UnregisterEvent, follower, "GOSSIP_CLOSED")
    pcall(follower.UnregisterEvent, follower, "QUEST_FINISHED")
    pcall(follower.UnregisterEvent, follower, "PLAYER_TARGET_CHANGED")
    if savedPlateCVar or DWE.savedShowAll or DWE.softSaved then SetFriendlyPlates(false) else UnmaskPlates() end
end

local function StopFollow()
    DWE.wheelSideShown = nil -- (place fixe : le cote de l'option)
    if not follower:IsShown() then
        if DWE.cinePlates then DWE.StopCinePlates() end
        return
    end
    DWE.FLog("fin suivi")
    follower:Hide()
    dragging = nil
    local wasPinned = follow.plate ~= nil or follow.instLaid
    follow = {}
    choiceBox:SetAlpha(1)
    textBox:SetAlpha(1)
    if DWE.bubble then DWE.bubble:SetAlpha(1) end
    SetFrameScales(1)
    if sizer.scene then sizer.scene:Hide() end
    if wasPinned then RestoreFixed() end -- avant de retirer les plaques
    follower:UnregisterEvent("NAME_PLATE_UNIT_ADDED")
    pcall(follower.UnregisterEvent, follower, "NAME_PLATE_UNIT_REMOVED")
    pcall(follower.UnregisterEvent, follower, "GOSSIP_CLOSED")
    pcall(follower.UnregisterEvent, follower, "QUEST_FINISHED")
    pcall(follower.UnregisterEvent, follower, "PLAYER_TARGET_CHANGED")
    if savedPlateCVar or DWE.savedShowAll or DWE.softSaved then SetFriendlyPlates(false) else UnmaskPlates() end
end
DWE.StopFollow = StopFollow

choiceBox:HookScript("OnShow", StartFollow)
-- Fermeture : on attend un instant, car le jeu enchaine souvent deux ecrans (gossip puis
-- quete). Arreter puis relancer retirait les plaques et la roue se decrochait.
-- Fermeture : on attend un instant avant d'arreter le suivi. Le jeu enchaine souvent deux ecrans
-- (gossip puis quete) : arreter puis relancer coupait et remettait les plaques amicales, et le jeu
-- retirait la plaque du PNJ 0,3 s plus tard (roue decrochee, a la manette).
choiceBox:HookScript("OnHide", function()
    if not (C_Timer and C_Timer.After) then StopFollow() return end
    C_Timer.After(0.3, function()
        if not choiceBox:IsShown() then StopFollow() end
    end)
end)

-- Filet : a chaque ecran de conversation, si la roue est la mais que le suivi ne tourne pas
-- (ecran enchaine sans OnShow), on le relance. On retient aussi le PNJ tant qu'il existe.
do
    local watch = CreateFrame("Frame")
    for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
        pcall(watch.RegisterEvent, watch, e)
    end
    local function Ensure()
        if choiceBox:IsShown() and not follower:IsShown() and AttachEnabled() then
            DWE.followRestarts = (DWE.followRestarts or 0) + 1
            StartFollow()
        end
    end
    DWE.EnsureFollow = Ensure
    watch:SetScript("OnEvent", function()
        pcall(DWE.RememberNPC)
        if C_Timer and C_Timer.After then C_Timer.After(0, Ensure) C_Timer.After(0.3, Ensure) else Ensure() end
    end)
end
function DWE.FollowerRunning() return follower:IsShown() end

--------------------------------------------------------------------------------
-- Roue de choix
--------------------------------------------------------------------------------

function DWE.CloseAllDialogue()
    if DWE.libraryBook and DWE.CloseLibraryBook then DWE.CloseLibraryBook() return end
    if C_GossipInfo and C_GossipInfo.CloseGossip then
        C_GossipInfo.CloseGossip()
    elseif CloseGossip then
        CloseGossip()
    end
    if CloseQuest then CloseQuest() end
    if CloseItemText then CloseItemText() end
    DWE.CloseRegistrar()
    -- (maitre de vol en conversation : « Au revoir » ferme aussi la carte de vol, cachee)
    if DWE.FlightTalkOn and DWE.FlightTalkOn() and CloseTaxiMap then pcall(CloseTaxiMap) end
end

-- La fenetre d'achat de la charte part avec le maitre de guilde (on s'eloigne, Au revoir).
function DWE.CloseRegistrarAsk()
    local f = DWE.askFrame
    if f and f.dweRegistrar then
        f.dweRegistrar = nil
        if f:IsShown() then f.Done(false) end
    end
end
-- Ferme vraiment le maitre de guilde : sa fenetre du jeu (cachee sous la roue) restait ouverte
-- et reapparaissait des que la roue se fermait (vu en jeu le 29/11).
function DWE.CloseRegistrar()
    DWE.CloseRegistrarAsk()
    local fr = rawget(_G, "GuildRegistrarFrame")
    if fr and fr.IsShown and fr:IsShown() and not (InCombatLockdown and InCombatLockdown()) then
        if HideUIPanel then pcall(HideUIPanel, fr) else pcall(fr.Hide, fr) end
        if fr:IsShown() then pcall(fr.Hide, fr) end
    end
    if ClosePetitionRegistrar then pcall(ClosePetitionRegistrar) end
    local pim, reg = rawget(_G, "C_PlayerInteractionManager"), Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Registrar
    if pim and pim.ClearInteraction and reg then pcall(pim.ClearInteraction, reg) end
end

-- Maitre de guilde : acheter une charte (nom de la guilde et prix dans une petite fenetre de
-- Storytale) ou rendre la charte signee. Libelles et textes : ceux du jeu, dans sa langue.
function DWE.BuildRegistrarOptions(AddOption)
    local icon = "Interface\\GossipFrame\\GossipGossipIcon"
    AddOption({ icon = icon, rawLabel = rawget(_G, "GUILD_CHARTER_PURCHASE") or "Purchase a Guild Charter", action = function()
        local cost = GetGuildCharterCost and GetGuildCharterCost() or 0
        -- (or, argent et cuivre avec leurs icones : 1000 = 10 pieces d'argent, pas 1000 cuivre)
        local parts = {}
        for _, c in ipairs({ { 10000, "Gold" }, { 100, "Silver" }, { 1, "Copper" } }) do
            local n = math.floor(cost / c[1])
            if c[1] < 10000 then n = n % 100 end -- (x % math.huge donne "nan" en jeu)
            if n > 0 then parts[#parts + 1] = n .. "|TInterface\\MoneyFrame\\UI-" .. c[2] .. "Icon:0:0:2:0|t" end
        end
        local price = #parts > 0 and table.concat(parts, " ") or ("0|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t")
        local text = (rawget(_G, "GUILD_REGISTRAR_PURCHASE_TEXT") or "") .. "\n\n" .. (rawget(_G, "COSTS_LABEL") or "Cost:") .. " " .. price
        DWE.Ask({ text = text, edit = true, maxLetters = 24, yes = rawget(_G, "PURCHASE") or "Purchase", no = CANCEL or "Cancel",
            onAccept = function(name)
                name = type(name) == "string" and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
                if name == "" or not BuyGuildCharter then return end
                BuyGuildCharter(name)
                DWE.CloseRegistrar()
            end }).dweRegistrar = true
    end })
    AddOption({ icon = icon, rawLabel = rawget(_G, "GUILD_CHARTER_REGISTER") or "Register a Guild Charter", action = function()
        if TurnInGuildCharter then TurnInGuildCharter() end
    end })
end

function DWE.StepSelection(delta)
    local total = #DWE.currentOptions
    if total == 0 then return end
    local idx = DWE.selectedIndex
    for _ = 1, total do
        idx = idx + delta
        if idx < 1 then idx = total end
        if idx > total then idx = 1 end
        local opt = DWE.currentOptions[idx]
        if opt and not opt.disabled then
            DWE.selectedIndex = idx
            DWE.UpdateVisuals()
            return
        end
    end
end

-- Molette avec "elan" : des crans rapides et rapproches (molette libre, geste vif) font
-- avancer de plus en plus loin, jusqu'au bout de la liste. Pas de retour au debut pendant
-- un elan : on s'arrete au premier / dernier choix.
DWE.wheelMo = { t = 0, dir = 0, streak = 0 }
function DWE.WheelStep(delta)
    local total = #DWE.currentOptions
    if total == 0 then return end
    local now = GetTime and GetTime() or 0
    local gap = now - DWE.wheelMo.t
    if delta == DWE.wheelMo.dir and gap < 0.09 then
        DWE.wheelMo.streak = DWE.wheelMo.streak + 1
    else
        DWE.wheelMo.streak = 0
    end
    DWE.wheelMo.t, DWE.wheelMo.dir = now, delta
    -- La roue glisse sous la souris immobile : le choix survole ne doit pas voler la selection.
    local cx, cy = GetCursorPosition()
    DWE.wheelCursor = { cx, cy }
    -- Au bout de la liste, on ne repart a l'autre bout qu'avec un cran voulu : un premier cran
    -- "bute", et seul un nouveau cran, apres une petite pause (et avant 2 s), fait le tour.
    local atEnd = true
    for i = DWE.selectedIndex + delta, (delta > 0) and total or 1, delta do
        local opt = DWE.currentOptions[i]
        if opt and not opt.disabled then atEnd = false break end
    end
    if atEnd then
        local b = DWE.wheelMo.bump
        if b and b.dir == delta and gap > 0.3 and now - b.t < 2 and DWE.wheelMo.streak == 0 then
            DWE.wheelMo.bump = nil
            return DWE.StepSelection(delta)
        end
        if not (b and b.dir == delta and now - b.t < 2) then DWE.wheelMo.bump = { dir = delta, t = now } end
        return
    end
    DWE.wheelMo.bump = nil
    if DWE.wheelMo.streak == 0 then return DWE.StepSelection(delta) end
    local steps = (DWE.wheelMo.streak >= 8) and total or math.min(4, 1 + math.floor(DWE.wheelMo.streak / 2))
    local idx, last = DWE.selectedIndex, DWE.selectedIndex
    for _ = 1, steps do
        idx = idx + delta
        if idx < 1 or idx > total then break end
        local opt = DWE.currentOptions[idx]
        if opt and not opt.disabled then last = idx end
    end
    if last ~= DWE.selectedIndex then
        DWE.selectedIndex = last
        DWE.UpdateVisuals()
    end
end
-- Vrai si la souris n'a pas bouge depuis le dernier cran de molette.
function DWE.CursorStill()
    local w = DWE.wheelCursor
    if not w then return false end
    local cx, cy = GetCursorPosition()
    if math.abs(cx - w[1]) < 2 and math.abs(cy - w[2]) < 2 then return true end
    DWE.wheelCursor = nil
    return false
end

local optionRows = {}
DWE.optionRows = optionRows -- (diagnostic /storytale pixels)

-- Marges du texte d'un choix : normales, ou a l'interieur d'une bulle de choix.
local ROW_PAD = { left = 2, iconLeft = 24, top = 3, right = 2, iconTop = 4 }
local PILL_PAD = { left = 16, iconLeft = 38, top = 10, right = 16, iconTop = 11 }

local function MeasureTextWidth(fs)
    local fn = fs.GetUnboundedStringWidth or fs.GetStringWidth
    local ok, w = pcall(fn, fs)
    return (ok and type(w) == "number") and w or nil
end

-- Fonds des choix "bulle" : tous de la meme largeur, sobres ; le choix surligne a un
-- contour dore lumineux (dans l'esprit d'Immersion).
local PILL_TEX = {
    game = { normal = "PillDark", selected = "PillDarkSel" },
    fantasy = { normal = "PillFantasy", selected = "PillFantasySel" },
    whisper = { normal = "PillWhisper", selected = "PillWhisperSel" },
}
for _, sk in pairs(BUBBLE_SKINS) do
    if sk.art then PILL_TEX[sk.pill] = { normal = "Pill" .. sk.art, selected = "Pill" .. sk.art .. "Sel" } end
end
for id, c in pairs(DWE.WHISPER_COLORS) do
    PILL_TEX[id] = { normal = "Pill" .. c.art, selected = "Pill" .. c.art .. "Sel" }
end
-- Personnalise : remplissage teinte + contour teinte (calque au-dessus).
PILL_TEX.custom = { normal = "PillCustomFill", selected = "PillCustomFill", edge = "PillCustomEdge", edgeSel = "PillCustomSelEdge" }

-- Habille un cadre en bulle. L'encoche fait partie de l'image de la bulle (meme contour,
-- raccord arrondi) ; l'image deborde du cadre a gauche (et en bas pour l'encoche du bas).
--  * tail = nil : choix de la roue (ce que dit le personnage) : encoche en bas a gauche,
--    tournee vers le personnage du joueur ;
--  * tail = nombre : apercu de quete (ce que donne le PNJ) : encoche a gauche, vers le PNJ ;
--  * tail = false : pas d'encoche.
local TAIL_W, TAIL_H = 12, 9
local PILL_SHAPES = {
    none = { suffix = "", slice = { 12, 12, 12, 12 }, left = 0, bottom = 0 },
    down = { suffix = "TailDown", slice = { 26, 14, 14, 23 }, left = TAIL_W, bottom = TAIL_H },
    left = { suffix = "Tail", slice = { 26, 34, 14, 14 }, left = TAIL_W, bottom = 0 },
}
local function SkinPill(frame, style, selected, tail)
    if not frame.dweTex then
        frame.dweTex = frame:CreateTexture(nil, "BACKGROUND")
    end
    local shapeId = (tail == false and "none") or (tail and "left") or "down"
    local shape = PILL_SHAPES[shapeId]
    -- Roue a gauche du PNJ : encoches tournees vers la droite (images en miroir, suffixe R).
    local mirror = shapeId ~= "none" and DWE.WheelMirrorNow()
    local tex = PILL_TEX[style]
    local suffix = shape.suffix .. (mirror and "R" or "")
    local function Place(t, name)
        if t.dweTexPath ~= name then
            t.dweTexPath = name
            t:SetTexture(ADDON_PATH .. name .. ".png")
            if t.SetTextureSliceMargins then
                local sl = shape.slice
                if mirror then
                    pcall(t.SetTextureSliceMargins, t, sl[3], sl[2], sl[1], sl[4])
                else
                    pcall(t.SetTextureSliceMargins, t, unpack(sl))
                end
                if t.SetTextureSliceMode then pcall(t.SetTextureSliceMode, t, 0) end
            end
        end
        local shapeKey = shapeId .. (mirror and "R" or "")
        if t.dweShape ~= shapeKey then
            t.dweShape = shapeKey
            t:ClearAllPoints()
            if mirror then
                t:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
                t:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", shape.left, -shape.bottom)
            else
                t:SetPoint("TOPLEFT", frame, "TOPLEFT", -shape.left, 0)
                t:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, -shape.bottom)
            end
        end
        -- Opacite du fond (option) : la bulle du choix, pas son texte.
        t:SetAlpha(tonumber(DialogueWheelE_Opacity) or 1)
        t:Show()
    end
    -- GW2 UI installe : chaque choix dans une vraie bulle de GW2 UI (sans encoche, comme elles).
    if DWE.Gw2Native(style) then
        frame.dweTex:Hide()
        if frame.dweEdge then frame.dweEdge:Hide() end
        if not frame.dweGw2 then frame.dweGw2 = DWE.Gw2Decor(frame, "BACKGROUND", -6) end
        DWE.Gw2Place(frame.dweGw2, frame, 0, 0, 0, 0, true)
        -- Surligne : bords dores (GW2 UI teinte ses bords), fond a pleine lumiere.
        DWE.Gw2Color(frame.dweGw2, selected and 1 or 0.78, selected and { 1, 0.82, 0.42 } or nil,
            tonumber(DialogueWheelE_Opacity) or 1)
        frame.dweTexPath, frame.dweShape = nil, nil
        return
    end
    if frame.dweGw2 then DWE.Gw2Hide(frame.dweGw2) end
    local t = frame.dweTex
    Place(t, tex[selected and "selected" or "normal"] .. suffix)
    frame.dweTexPath, frame.dweShape = t.dweTexPath, t.dweShape
    -- (Dans le jeu, l'alpha de la couleur de sommet EST l'alpha de la texture : l'opacite
    -- choisie doit donc y etre, sinon SetVertexColor l'efface.)
    local op = tonumber(DialogueWheelE_Opacity) or 1
    if tex.edge then
        -- Personnalise : fond et contour dans les couleurs choisies.
        if not frame.dweEdge then frame.dweEdge = frame:CreateTexture(nil, "BORDER") end
        local bg = DWE.CustomColor("bg")
        local ec = DWE.CustomColor(selected and "sel" or "border")
        t:SetVertexColor(bg[1], bg[2], bg[3], DWE.CUSTOM_FILL_ALPHA * op)
        Place(frame.dweEdge, (selected and tex.edgeSel or tex.edge) .. suffix)
        frame.dweEdge:SetVertexColor(ec[1], ec[2], ec[3], op)
    else
        t:SetVertexColor(1, 1, 1, op)
        if frame.dweEdge then frame.dweEdge:Hide() end
    end
end

-- Police des choix et de l'apercu : celle des options avec la bulle fantasy, celle du jeu
-- sinon (comme avant).
local function ApplyWheelFont(fs, defaultObject, size, forceSize)
    local key = "default"
    -- Police choisie dans les options : sur la roue aussi, dans tous les themes (Nearyn 07/12 :
    -- Sans cadre, Cinematique et les themes en cadre gardaient la police du jeu ou Baskerville).
    if DWE.FontChosen and DWE.FontChosen() then
        local path = FontPath(DWE.ThemeFontId())
        key = "chosen" .. path .. size
        if fs.dweFontKey == key then return end
        SafeSetFont(fs, path, size)
        fs.dweFontKey = key
        return
    end
    -- Cinematique : la police de la replique (Baskerville), pour les choix et les details.
    local cine = DWE.IsCinema and DWE.IsCinema() and THEME_STYLES.cinema and THEME_STYLES.cinema.font
    if cine then
        key = "cine" .. size
        if fs.dweFontKey == key then return end
        SafeSetFont(fs, FontPath(cine), size)
        fs.dweFontKey = key
        return
    end
    local sk = DWE.WheelPillStyle() and DWE.BubbleSkin()
    if sk and (sk.optFont or DWE.FontChosen()) then
        key = FontPath(DWE.ThemeFontId()) .. size
    elseif forceSize then
        key = "obj" .. size
    end
    if fs.dweFontKey == key then return end
    if key == "default" then
        -- (une police posee avec SetFont reste prioritaire sur SetFontObject : la police du jeu
        -- est reposee explicitement, sinon la police choisie restait sur la roue apres « Default
        -- all », Nearyn 08/12)
        do
            fs:SetFontObject(defaultObject)
            -- (a la taille voulue, comme les autres polices : la taille propre de la police du
            -- jeu grossissait les details de quete apres un changement de theme, Nearyn 08/12)
            local ok, path, sz, flags = pcall(function() return defaultObject:GetFont() end)
            if ok and path and sz then SafeSetFont(fs, path, size or sz, flags) end
        end
    elseif sk and (sk.optFont or DWE.FontChosen()) then
        SafeSetFont(fs, FontPath(DWE.ThemeFontId()), size)
    else
        local path, _, flags = defaultObject:GetFont()
        SafeSetFont(fs, path or STANDARD_TEXT_FONT, size, flags)
    end
    fs.dweFontKey = key
end
-- Taille des choix de la roue (option) ; sans reglage, la police du jeu comme avant.
function DWE.ChoiceSize() return tonumber(DialogueWheelE_ChoiceSize) or 15 end
function DWE.ChoiceFont(fs)
    local cs = tonumber(DialogueWheelE_ChoiceSize)
    ApplyWheelFont(fs, GameFontNormalLarge, cs or 15, cs ~= nil)
end
DWE.ApplyWheelFont = ApplyWheelFont
DWE.SkinPill = SkinPill

local AUTO_WHEEL_MIN, AUTO_WHEEL_MAX = 200, 360
DWE.WHEEL_SLACK = 80 -- marge max a droite du plus long choix quand on agrandit la roue

-- Largeur de la roue : celle choisie a la poignee, sinon calculee sur les choix affiches.
function DWE.WheelWidth()
    local v = tonumber(DialogueWheelE_WheelWidth)
    if v and DWE.FRAME_MAX_W then v = math.min(v, DWE.FRAME_MAX_W) end
    return v or DWE.autoWheelWidth or AUTO_WHEEL_MAX
end

-- Icone d'une option : planche (atlas) ou decoupe recopiees de la fenetre du jeu, sinon fichier.
function DWE.SetOptionIcon(t, opt)
    if opt.iconAtlas and t.SetAtlas and pcall(t.SetAtlas, t, opt.iconAtlas) then return end
    t:SetTexture(opt.icon)
    local c = opt.iconCoords
    if c then t:SetTexCoord(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8])
    else t:SetTexCoord(0, 1, 0, 1) end
end

-- Libelle d'un choix, precede de son numero quand les touches 1 a 9 le choisissent (comme
-- DialogueUI) ; pas de numero a la manette ni dans un livre.
-- Le numero prend la couleur du texte du choix, adoucie (melee a un gris moyen) : en retrait,
-- mais accorde a chaque theme ; gris neutre si la couleur n'est pas encore connue (mesures).
-- Numero d'un choix : son rang dans la liste (1 a 9, comme DialogueUI), ou, avec l'option
-- « numeroter les choix a l'ecran », son rang parmi les choix visibles (les longues listes,
-- comme celle des gardes, ont alors un numero pour chaque choix montre).
function DWE.ChoiceNumber(i)
    if not i or DialogueWheelE_NumberKeys == false or DWE.bookMode then return nil end
    if DWE.PadInUse and DWE.PadInUse() then return nil end
    local n = i
    if DialogueWheelE_NumberVisible ~= false then n = i - (DWE.wheelFirst or 1) + 1 end
    if n >= 1 and n <= 9 then return n end
end
function DWE.NumberIntensity()
    local v = tonumber(DialogueWheelE_NumberIntensity)
    if not v and DialogueWheelE_NumberBright == true then v = 100 end -- (ancienne case)
    return math.max(20, math.min(100, v or 60))
end
function DWE.ChoiceForNumber(n)
    if DialogueWheelE_NumberVisible ~= false then return (DWE.wheelFirst or 1) + n - 1 end
    return n
end

-- Libelle pour MESURER la largeur de la roue : avec les numeros actifs, chaque choix compte
-- la place d'un numero, qu'il en ait un a l'instant ou non. Sinon, quand les numeros suivent le
-- defilement, la roue changeait de largeur a chaque cran (video du 26/11).
function DWE.ChoiceMeasureLabel(opt)
    local label = opt.rawLabel or opt.label or ""
    if DWE.ChoiceNumber(1) or (DialogueWheelE_NumberVisible ~= false and DWE.ChoiceNumber(DWE.wheelFirst or 1)) then
        return "9. " .. label
    end
    return label
end

function DWE.ChoiceLabel(opt, i, color)
    local label = opt.rawLabel or opt.label or ""
    i = DWE.ChoiceNumber(i)
    if i then
        local hex = "8c8c8c"
        if type(color) == "table" and color[1] then
            -- Intensite des numeros (curseur, 20 a 100 %) : 100 % = la couleur du texte telle
            -- quelle ; moins = melee a un gris moyen, plus discrete (60 % par defaut).
            local k = DWE.NumberIntensity() / 100
            local function c(v) return math.floor(math.max(0, math.min(1, (v or 0.5) * k + 0.5 * (1 - k))) * 255 + 0.5) end
            hex = string.format("%02x%02x%02x", c(color[1]), c(color[2]), c(color[3]))
        end
        return "|cff" .. hex .. i .. ".|r " .. label
    end
    return label
end

local function PaintRow(row, opt, selected, pillWidth, index)
    local pill = DWE.WheelPillStyle()
    -- Marges en pixels entiers de l'ecran : la roue suit le PNJ a une position qui n'est pas un
    -- pixel entier, et le jeu arrondit chaque piece (texte, icone, fond) pour elle-meme ; avec des
    -- marges fractionnaires, l'icone et le cadre glissaient d'un pixel par rapport au texte quand on
    -- zoomait (vu en video le 26/11 : les choix "tremblaient").
    local P = function(v) return DWE.PixelRound(row, v) end
    local src = pill and PILL_PAD or ROW_PAD
    local shift = pill and (DWE.pillShift or 0) or 0
    local pad = { left = P(src.left + shift), iconLeft = P(src.iconLeft + shift), top = P(src.top), right = P(src.right), iconTop = P(src.iconTop) }
    row.dwePad = pad
    if opt.icon then
        DWE.SetOptionIcon(row.icon, opt)
        local ic = opt.iconColor
        row.icon:SetVertexColor(ic and ic[1] or 1, ic and ic[2] or 1, ic and ic[3] or 1)
        row.icon:ClearAllPoints()
        local isz = P(16)
        row.icon:SetSize(isz, isz)
        -- Icone centree sur la premiere ligne (taille reelle de la police : avec une grande police,
        -- comme celle du theme cinematique, une marge fixe la laissait trop basse, 06/12) ; l'icone
        -- Goodbye a son dessin bas dans sa texture : remontee de 2 px.
        local okF, _, fsz = pcall(row.text.GetFont, row.text)
        local lineH = (okF and tonumber(fsz)) or 14
        -- (Cinematique : Goodbye est notre dessin centre, pas de correction ; et 1 px plus haut
        -- que le milieu de la ligne pour toutes : le "?" restait un peu bas, Nearyn 06/12)
        local up = (opt.isGoodbye and not DWE.IsCinema()) and P(2 * isz / 16) or 0
        local iTop = pill and pad.iconTop or P(pad.top + (lineH - isz) / 2 - 1)
        row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", pad.left, -(iTop - up))
        row.icon:Show()
        row.text:SetPoint("TOPLEFT", row, "TOPLEFT", pad.iconLeft, -pad.top)
    else
        row.icon:Hide()
        row.text:SetPoint("TOPLEFT", row, "TOPLEFT", pad.left, -pad.top)
    end
    row.text:SetPoint("TOPRIGHT", row, "TOPRIGHT", -pad.right, -pad.top)
    row.text:SetText(DWE.ChoiceLabel(opt, index))

    -- Bulle du choix : ajustee a son texte, pleine pour le choix surligne.
    if pill then
        if not row.pill then
            row.pill = CreateFrame("Frame", nil, row, "BackdropTemplate")
            row.pill:SetFrameLevel(math.max(0, row:GetFrameLevel() - 1))
            row.pill:EnableMouse(false)
        end
        -- (sans encoche quand le PNJ n'est pas a l'ecran ; "x and false or nil" donnait toujours nil)
        local tailArg = nil
        if DWE.wheelNoTail then tailArg = false end
        SkinPill(row.pill, pill, selected, tailArg)
        row.pill:ClearAllPoints()
        row.pill:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.pill:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
        row.pill:SetWidth(P(pillWidth or (DWE.WheelWidth() - 8)))
        row.pill:Show()
        -- Le texte s'arrete au bord de la bulle (largeur connue tout de suite, mesure juste).
        row.text:SetPoint("TOPRIGHT", row.pill, "TOPRIGHT", -pad.right, -pad.top)
    elseif row.pill then
        row.pill:Hide()
    end

    local pal = DWE.WheelPalette()
    local dimToggle = opt.isDialogueToggle and DialogueWheelE_ShowText ~= true
    local color
    if opt.disabled then
        color = pal.disabled
        row.icon:SetDesaturated(true)
    elseif selected then
        color = opt.isGoodbye and pal.goodbyeSel or pal.selected
        row.icon:SetDesaturated(false)
    else
        if opt.isGoodbye then
            color = pal.goodbye
        elseif dimToggle then
            color = pal.dim
        else
            color = pal.normal
        end
        row.icon:SetDesaturated(dimToggle)
    end
    -- Cinematique : icones jaunes de quete au dore du theme, Au revoir en cuivre (gris, bleus :
    -- inchanges, ils disent l'etat de la quete ; Nearyn 06/12). Gris d'abord, puis teinte.
    if pal.iconGold and opt.icon and not opt.disabled then
        local ic = type(opt.icon) == "string" and opt.icon or ""
        local tint
        if opt.isGoodbye then tint = pal.iconGoodbye
        elseif (ic:find("AvailableQuestIcon$") or ic:find("ActiveQuestIcon$")) and not ic:find("Daily") then tint = pal.iconGold end
        if tint and opt.isGoodbye then
            -- (le rouge passe en gris tres sombre une fois desature : cuivre trop sombre, 06/12 ;
            -- notre propre dessin blanc, teinte en cuivre)
            row.icon:SetTexture("Interface\\AddOns\\Storytale\\GoodbyeIcon")
            row.icon:SetTexCoord(0, 1, 0, 1)
            row.icon:SetDesaturated(false)
            row.icon:SetVertexColor(tint[1], tint[2], tint[3])
        elseif tint then
            row.icon:SetDesaturated(true)
            row.icon:SetVertexColor(tint[1], tint[2], tint[3])
        end
    end
    row.text:SetTextColor(color[1], color[2], color[3])
    -- (numero du choix : maintenant que la couleur du texte est connue)
    row.text:SetText(DWE.ChoiceLabel(opt, index, color))
    row.text:SetShadowOffset(pal.shadow, -pal.shadow)
    DWE.ChoiceFont(row.text)
end

-- Choix visibles a la fois (les autres a la molette) : 7, ou 3 dans le bandeau du theme
-- Cinematique (disposition validee par Nearyn le 02/12).
DWE.CINE_MAX_VISIBLE = 3
local function MaxVis() return DWE.CineWheelOn and DWE.CineWheelOn() and DWE.CINE_MAX_VISIBLE or 7 end
local function ScrollArrow(up)
    local t = choiceBox:CreateTexture(nil, "OVERLAY")
    t:SetSize(16, 16)
    t:SetTexture(up and "Interface\\Buttons\\Arrow-Up-Up" or "Interface\\Buttons\\Arrow-Down-Up")
    t:SetPoint(up and "TOP" or "BOTTOM", choiceBox, up and "TOP" or "BOTTOM", 0, up and 2 or 4)
    t:SetAlpha(0.85)
    t:Hide()
    return t
end
local scrollUp, scrollDown = ScrollArrow(true), ScrollArrow(false)

-- Liste defilante : les choix sont dans un cadre qui coupe ce qui depasse, et la position de
-- defilement (en pixels) glisse en douceur vers sa cible au lieu d'avancer par crans.
local LIST_PAD = 16 -- place a gauche pour les encoches des bulles
local listClip = CreateFrame("Frame", nil, choiceBox)
DWE.listClip = listClip
pcall(listClip.SetClipsChildren, listClip, true)
local scroll = { px = 0, target = 0, max = 0, view = 0, tops = {}, heights = {}, active = false }

-- Barre arrondie : deux demi-disques et un rectangle, colores ensemble (meme API que SetColorTexture).
function DWE.RoundBar(owner, layer, w)
    w = w or 6
    local top = owner:CreateTexture(nil, layer)
    top:SetTexture(ADDON_PATH .. "ScrollCap.png"); top:SetTexCoord(0, 1, 0, 0.5)
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(w / 2)
    local bot = owner:CreateTexture(nil, layer)
    bot:SetTexture(ADDON_PATH .. "ScrollCap.png"); bot:SetTexCoord(0, 1, 0.5, 1)
    bot:SetPoint("BOTTOMLEFT"); bot:SetPoint("BOTTOMRIGHT"); bot:SetHeight(w / 2)
    local mid = owner:CreateTexture(nil, layer)
    mid:SetTexture(ADDON_PATH .. "ScrollCap.png"); mid:SetTexCoord(0.25, 0.75, 0.45, 0.55)
    mid:SetPoint("TOPLEFT", top, "BOTTOMLEFT"); mid:SetPoint("BOTTOMRIGHT", bot, "TOPRIGHT")
    return { parts = { top, mid, bot }, SetColorTexture = function(self, r, g, b, a)
        for _, t in ipairs(self.parts) do t:SetVertexColor(r, g, b); t:SetAlpha(a or 1) end
    end }
end

-- Barre de defilement : un simple indicateur, fin et discret, a l'ecart des choix. Elle
-- s'affirme au survol, pendant un glisser ou un defilement.
DWE.SCROLL_BAR = { w = 3, edge = 4, gap = 18, out = 8, len = 0.5 }
local scrollTrack = CreateFrame("Frame", nil, choiceBox)
scrollTrack:SetWidth(DWE.SCROLL_BAR.w)
scrollTrack:SetPoint("TOPRIGHT", choiceBox, "TOPRIGHT", -3, -20)
scrollTrack:SetPoint("BOTTOMRIGHT", choiceBox, "BOTTOMRIGHT", -3, 20)
scrollTrack.bg = DWE.RoundBar(scrollTrack, "BACKGROUND", DWE.SCROLL_BAR.w)
scrollTrack.bg:SetColorTexture(1, 1, 1, 0.10)
scrollTrack:Hide()

local scrollThumb = CreateFrame("Button", nil, scrollTrack)
scrollThumb:SetWidth(DWE.SCROLL_BAR.w)
scrollThumb.tex = DWE.RoundBar(scrollThumb, "ARTWORK", DWE.SCROLL_BAR.w)
scrollThumb.tex:SetColorTexture(1, 0.82, 0.3, 0.75)
scrollThumb:SetHitRectInsets(-8, -8, -4, -4) -- fine a l'oeil, facile a attraper
scrollThumb:RegisterForClicks("LeftButtonUp")

local function TrackSizes()
    local okH, h = pcall(scrollTrack.GetHeight, scrollTrack)
    h = (okH and type(h) == "number" and h > 0) and h or 100
    -- Curseur court : un repere, pas une barre (la moitie de sa taille proportionnelle).
    local th = math.max(14, h * scroll.view / math.max(scroll.view, scroll.view + scroll.max) * DWE.SCROLL_BAR.len)
    return h, th
end

local function PositionRows()
    for i, row in ipairs(optionRows) do
        local top, h = scroll.tops[i], scroll.heights[i]
        if top and DWE.currentOptions[i] then
            local y = DWE.PixelRound(listClip, -(top - scroll.px))
            row:ClearAllPoints()
            -- Roue a gauche du PNJ : encoches a droite et barre de defilement a gauche (miroir).
            local barGap = scroll.active and DWE.SCROLL_BAR.gap or 4
            if DWE.WheelMirrorNow() then
                row:SetPoint("TOPLEFT", listClip, "TOPLEFT", barGap, y)
                row:SetPoint("TOPRIGHT", listClip, "TOPRIGHT", -(LIST_PAD + 4), y)
            else
                row:SetPoint("TOPLEFT", listClip, "TOPLEFT", LIST_PAD + 4, y)
                row:SetPoint("TOPRIGHT", listClip, "TOPRIGHT", -barGap, y)
            end
            row:SetShown(not scroll.active or (-y + h > 0.5 and -y < scroll.view - 0.5))
        else
            row:Hide()
        end
    end
    scrollUp:SetShown(scroll.active and scroll.px > 0.5)
    scrollDown:SetShown(scroll.active and scroll.px < scroll.max - 0.5)
    if not scroll.active then scrollTrack:Hide() return end
    scrollTrack:Show()
    -- Barre de defilement dans la couleur de surbrillance du choix (cuivre sur parchemin, or sinon).
    local pal = DWE.WheelPalette()
    local c, n = pal.selected, pal.normal
    local skin = DWE.BubbleSkin()
    local busy = scrollThumb.dragY or scrollThumb.dweHover or (DWE.scrollAnim and DWE.scrollAnim:IsShown()) or DWE.listDragging
    local k = busy and 1 or 0.6
    DWE.scrollBusy = busy and true or false
    if skin and skin.palette and skin.palette.ink then
        -- Bulles claires (Bulle enluminee...) : cuivre de la surbrillance.
        local ink = skin.palette.selected
        c = ink
        scrollThumb.tex:SetColorTexture(ink[1], ink[2], ink[3], 0.75 * k)
        scrollTrack.bg:SetColorTexture(ink[1], ink[2], ink[3], 0.07)
    elseif not DWE.WheelThemeId() then
        -- Pas de bloc de theme (Bulle d'Azeroth...) : barre claire tres translucide, discrete.
        scrollThumb.tex:SetColorTexture(0.85, 0.82, 0.75, 0.5 * k)
        scrollTrack.bg:SetColorTexture(1, 1, 1, 0.04)
    else
        scrollThumb.tex:SetColorTexture(c[1], c[2], c[3], 0.8 * k)
        scrollTrack.bg:SetColorTexture(n[1], n[2], n[3], pal.shadow == 0 and 0.10 or 0.06)
    end
    for _, arrow in ipairs({ scrollUp, scrollDown }) do
        arrow:SetDesaturated(true)
        arrow:SetVertexColor(math.min(1, c[1] * 1.25), math.min(1, c[2] * 1.25), math.min(1, c[3] * 1.25))
    end
    local h, th = TrackSizes()
    scrollThumb:SetHeight(th)
    scrollThumb:ClearAllPoints()
    scrollThumb:SetPoint("TOP", scrollTrack, "TOP", 0, -(h - th) * (scroll.max > 0 and scroll.px / scroll.max or 0))
end

-- Glissade douce vers la cible.
DWE.scrollAnim = CreateFrame("Frame")
local scrollAnim = DWE.scrollAnim
scrollAnim:Hide()
scrollAnim:SetScript("OnUpdate", function(self, dt)
    local d = scroll.target - scroll.px
    if math.abs(d) < 0.5 then
        scroll.px = scroll.target
        self:Hide()
    else
        scroll.px = scroll.px + d * math.min(1, dt * 14)
    end
    PositionRows()
end)
local function AnimateScroll()
    if math.abs(scroll.target - scroll.px) < 0.5 then
        scroll.px = scroll.target
        PositionRows()
    else
        scroll.anim = true
        scrollAnim:Show()
    end
end
-- Fin immediate de la glissade (tests, fermeture).
function DWE.SettleScroll()
    scroll.px = scroll.target
    scrollAnim:Hide()
    PositionRows()
end

-- Premier choix "pose" le plus proche d'une position en pixels.
local function NearestFirst(px)
    local total = #DWE.currentOptions
    local best, bestD = 1, math.huge
    for i = 1, math.max(1, total - MaxVis() + 1) do
        local d = math.abs((scroll.tops[i] or 0) - (scroll.tops[1] or 0) - px)
        if d < bestD then best, bestD = i, d end
    end
    return best
end

-- Defile de `delta` choix (fleches, molette sur la barre...) : la cible change, la liste glisse.
local function ScrollBy(delta)
    local total = #DWE.currentOptions
    if total <= MaxVis() then return end
    local first = math.max(1, math.min((DWE.wheelFirst or 1) + delta, total - MaxVis() + 1))
    DWE.wheelFirst = first
    -- la selection reste dans la partie visible
    if DWE.selectedIndex < first then DWE.selectedIndex = first end
    if DWE.selectedIndex > first + MaxVis() - 1 then DWE.selectedIndex = first + MaxVis() - 1 end
    DWE.UpdateVisuals()
end
DWE.ScrollWheelBy = ScrollBy

for _, info in ipairs({ { scrollUp, -1 }, { scrollDown, 1 } }) do
    local tex, delta = info[1], info[2]
    local b = CreateFrame("Button", nil, choiceBox)
    b:SetAllPoints(tex)
    b:SetHitRectInsets(-10, -10, -4, -4)
    b:SetScript("OnClick", function() ScrollBy(delta) end)
    tex.button = b
    hooksecurefunc(tex, "SetShown", function(_, shown) b:SetShown(shown) end)
    b:Hide()
end

local function CursorY()
    local _, cy = GetCursorPosition()
    return cy / (UIParent:GetEffectiveScale() or 1)
end

-- Glisser (barre ou liste) : la liste suit la souris au pixel pres, puis se cale en douceur
-- sur le choix le plus proche au relachement.
local function EndPixelDrag()
    local first = NearestFirst(scroll.px)
    ScrollBy(first - (DWE.wheelFirst or 1))
    AnimateScroll()
end

scrollThumb:SetScript("OnMouseDown", function(self, button)
    if button ~= "LeftButton" then return end
    self.dragY, self.dragPx = CursorY(), scroll.px
    scrollAnim:Hide()
end)
scrollThumb:SetScript("OnMouseUp", function(self)
    if self.dragY then self.dragY = nil EndPixelDrag() end
    PositionRows()
end)
scrollThumb:SetScript("OnEnter", function(self) self.dweHover = true PositionRows() end)
scrollThumb:SetScript("OnLeave", function(self) self.dweHover = nil PositionRows() end)
scrollThumb:SetScript("OnUpdate", function(self)
    if not self.dragY or not scroll.active then return end
    local h, th = TrackSizes()
    local ratio = scroll.max / math.max(1, h - th)
    scroll.px = math.max(0, math.min(scroll.max, self.dragPx + (self.dragY - CursorY()) * ratio))
    scroll.target = scroll.px
    PositionRows()
end)

-- Glisser la liste des choix : vers le haut = voir les choix du dessous (comme sur un ecran
-- tactile). Au-dela de quelques pixels, le relachement ne compte pas comme un clic.
local listDriver = CreateFrame("Frame")
listDriver:Hide()
function DWE.StartListDrag()
    listDriver.startY, listDriver.startPx = CursorY(), scroll.px
    listDriver.fling, listDriver.hist = nil, {}
    DWE.listDragging = true
    scrollAnim:Hide()
    listDriver:Show()
end
function DWE.StopListDrag()
    if not DWE.listDragging then return end
    DWE.listDragging = nil
    if not DWE.listDragMoved then listDriver:Hide() return end
    -- Lancer : la vitesse des derniers instants continue de faire glisser la liste, en freinant.
    local h, now = listDriver.hist or {}, GetTime and GetTime() or 0
    local v = 0
    for i = #h, 1, -1 do
        if now - h[i][1] > 0.1 then
            local dt = now - h[i][1]
            if dt > 0 then v = (scroll.px - h[i][2]) / dt end
            break
        end
    end
    if math.abs(v) > 250 and scroll.active then
        listDriver.fling = math.max(-4000, math.min(4000, v))
    else
        listDriver:Hide()
        EndPixelDrag()
    end
end
listDriver:SetScript("OnUpdate", function(self, elapsed)
    if self.fling then
        scroll.px = scroll.px + self.fling * elapsed
        self.fling = self.fling * math.exp(-elapsed * 4)
        local hitEnd = scroll.px <= 0 or scroll.px >= scroll.max
        scroll.px = math.max(0, math.min(scroll.max, scroll.px))
        scroll.target = scroll.px
        PositionRows()
        if hitEnd or math.abs(self.fling) < 80 then
            self.fling = nil
            self:Hide()
            EndPixelDrag()
        end
        return
    end
    if not IsMouseButtonDown or not IsMouseButtonDown("LeftButton") then DWE.StopListDrag() return end
    local dy = CursorY() - self.startY
    if math.abs(dy) > 4 then DWE.listDragMoved = true end
    if not DWE.listDragMoved or not scroll.active then return end
    -- Un peu plus rapide que la souris : la liste parait plus legere.
    scroll.px = math.max(0, math.min(scroll.max, self.startPx + dy * 1.3))
    scroll.target = scroll.px
    local h = self.hist
    h[#h + 1] = { GetTime and GetTime() or 0, scroll.px }
    if #h > 12 then table.remove(h, 1) end
    PositionRows()
end)

function DWE.UpdateVisuals()
    DWE.UpdateVisualsInner()
    if DWE.CineLayout then pcall(DWE.CineLayout) end
    if DWE.UpdateBookBar then DWE.UpdateBookBar() end
end

function DWE.UpdateVisualsInner()
    local total = #DWE.currentOptions
    if total == 0 then
        choiceBox:Hide()
        textBox:Hide()
        return
    end
    if DWE.selectedIndex < 1 then DWE.selectedIndex = total end
    if DWE.selectedIndex > total then DWE.selectedIndex = 1 end

    -- Largeur automatique (pas de largeur choisie a la poignee) : juste ce qu'il faut pour le
    -- plus long choix, avec une marge ; pleine largeur si l'apercu de quete s'affiche dessous.
    -- (La largeur utile est aussi mesuree quand le joueur a choisi une largeur : elle limite
    -- l'agrandissement, pour ne pas creer de grands vides a droite du texte.)
    DWE.wheelNeed = nil
    do
        local auto = AUTO_WHEEL_MAX
        if not DWE.wheelWantsPreview then
            local pad = DWE.WheelPillStyle() and PILL_PAD or ROW_PAD
            local need = 0
            for i, opt in ipairs(DWE.currentOptions) do
                local row = optionRows[i]
                if row then
                    DWE.ChoiceFont(row.text)
                    row.text:SetText(DWE.ChoiceMeasureLabel(opt))
                    local tw = MeasureTextWidth(row.text)
                    if not tw then need = nil break end
                    need = math.max(need, (opt.icon and pad.iconLeft or pad.left) + tw + pad.right + 24)
                end
            end
            auto = need and math.max(AUTO_WHEEL_MIN, math.min(AUTO_WHEEL_MAX, math.ceil(need))) or AUTO_WHEEL_MAX
            DWE.wheelNeed = need and math.ceil(need) or nil
        end
        -- Theme Cinematique : la largeur ne bouge plus pendant qu'on fait defiler les choix (les
        -- numeros n'etant que sur les choix visibles, elle variait de quelques pixels et tout le
        -- bandeau se recadrait, Nearyn 06/12) : la plus grande vue pour cette conversation.
        if DWE.CineBand() then
            if DWE.cineOpts ~= DWE.currentOptions then DWE.cineOpts, DWE.cineAuto = DWE.currentOptions, nil end
            auto = math.max(auto, DWE.cineAuto or 0)
            DWE.cineAuto = auto
        end
        if not tonumber(DialogueWheelE_WheelWidth) then DWE.autoWheelWidth = auto end
    end

    -- Choix "bulle" : tous de la largeur du plus long (limitee a la largeur de la roue).
    local pillWidth
    if DWE.WheelPillStyle() then
        local full = DWE.WheelWidth() - 8
        pillWidth = 0
        for i, opt in ipairs(DWE.currentOptions) do
            local row = optionRows[i]
            if row then
                DWE.ChoiceFont(row.text)
                row.text:SetText(DWE.ChoiceMeasureLabel(opt))
                local tw = MeasureTextWidth(row.text)
                if not tw then pillWidth = full break end
                pillWidth = math.max(pillWidth, (opt.icon and PILL_PAD.iconLeft or PILL_PAD.left) + tw + PILL_PAD.right + 4)
            end
        end
        local need = pillWidth
        pillWidth = math.min(full, math.max(120, pillWidth))
        -- Bulle plus large que son texte (largeur minimale) : le texte est decale pour etre au
        -- milieu (vu en jeu le 27/11 : "1. Goodbye" colle a gauche d'une bulle trop large). Les
        -- choix restent alignes entre eux : le meme decalage pour tous. La marge de mesure (+4)
        -- est partagee entre les deux cotes.
        DWE.pillShift = (not tonumber(DialogueWheelE_WheelWidth)) and math.floor(math.max(0, pillWidth - need) / 2 + 2) or 2
        -- Largeur choisie avec la poignee : les bulles la prennent (sinon elles suivent le texte).
        -- ... sans depasser le texte le plus long de plus de DWE.WHEEL_SLACK.
        if tonumber(DialogueWheelE_WheelWidth) then
            pillWidth = math.max(120, math.min(full, pillWidth + DWE.WHEEL_SLACK))
        end
    end

    -- Beaucoup de choix (ex. garde de Hurlevent) : on n'en montre que MaxVis() ; la fenetre
    -- suit la selection et la liste y glisse en douceur.
    local first = 1
    if total > MaxVis() then
        first = math.max(1, math.min(DWE.wheelFirst or 1, total - MaxVis() + 1))
        if DWE.selectedIndex < first then first = DWE.selectedIndex end
        if DWE.selectedIndex > first + MaxVis() - 1 then first = DWE.selectedIndex - MaxVis() + 1 end
    end
    DWE.wheelFirst = first

    -- Largeur du cadre fixee AVANT de mesurer les choix : sinon un choix est mesure avec la
    -- largeur de la conversation precedente (texte coupe sur deux lignes ou bulle trop haute).
    -- En bulles, le cadre s'arrete au bord des bulles (la poignee est donc a leur coin).
    local boxW = DWE.WheelWidth()
    if not pillWidth and DWE.wheelNeed and tonumber(DialogueWheelE_WheelWidth) then
        boxW = math.min(boxW, math.max(AUTO_WHEEL_MIN, DWE.wheelNeed + DWE.WHEEL_SLACK))
    end
    -- (theme en cadre, largeur de roue jamais reglee : par defaut, le cadre de la roue a la
    -- largeur de celui du texte, symetrique ; la poignee de la roue reste libre, 08/12)
    if not pillWidth and DWE.FramedSameWidth() then boxW = DWE.FramedSameWidth() end
    choiceBox:SetWidth(pillWidth and (pillWidth + 8) or boxW)
    DWE.wheelBoxW = pillWidth and (pillWidth + 8) or boxW
    DWE.SizeQuestInfo()

    local pill = DWE.WheelPillStyle()
    local gap = DWE.PixelRound(choiceBox, pill and 6 or 5)
    local tops, heights = {}, {}
    local yy = 0
    for i, opt in ipairs(DWE.currentOptions) do
        local row = DWE.GetRow(i)
        PaintRow(row, opt, i == DWE.selectedIndex, pillWidth, i)
        local h = pill and math.max(36, TextHeight(row.text, 16) + 20) or math.max(24, TextHeight(row.text, 16) + 6)
        -- Hauteur et ecart en pixels entiers : un point vaut rarement un pixel tout rond (ex. 1,005),
        -- les choix etaient espaces de 42 ou 43 pixels selon leur place, et les bords d'un choix
        -- recouvraient plus ou moins le filet du precedent (il scintillait, toujours aux memes places).
        h = DWE.PixelRound(choiceBox, h)
        row:SetHeight(h)
        -- Bulle : texte au milieu de la hauteur (la marge du haut seule le placait un peu trop
        -- haut), l'icone au milieu de la premiere ligne.
        if pill and row.dwePad then
            local pd = row.dwePad
            local th = TextHeight(row.text, 16)
            local top = DWE.PixelRound(choiceBox, math.max(4, (h - th) / 2))
            local okF, _, size = pcall(row.text.GetFont, row.text)
            local lineH = (okF and tonumber(size)) or 14
            row.text:ClearAllPoints()
            row.text:SetPoint("TOPLEFT", row, "TOPLEFT", opt.icon and pd.iconLeft or pd.left, -top)
            row.text:SetPoint("TOPRIGHT", row.pill or row, "TOPRIGHT", -pd.right, -top)
            if opt.icon then
                row.icon:ClearAllPoints()
                local up = opt.isGoodbye and DWE.PixelRound(choiceBox, 2 * row.icon:GetHeight() / 16) or 0
                row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", pd.left, -(DWE.PixelRound(choiceBox, top + (lineH - row.icon:GetHeight()) / 2) - up))
            end
        end
        tops[i], heights[i] = yy, h
        yy = yy + h + gap
    end
    for i = total + 1, #optionRows do optionRows[i]:Hide() end
    scroll.tops, scroll.heights = tops, heights
    scroll.active = total > MaxVis()

    local topPad, bottomPad = 4, 4
    local view
    if scroll.active then
        topPad, bottomPad = 18, 16
        view = tops[MaxVis() + 1] - gap
        scroll.max = (tops[total] + heights[total]) - view
        scroll.target = math.min(scroll.max, tops[first])
        -- Lignes de hauteurs differentes (choix sur deux lignes) : le choix surligne reste
        -- entierement visible, et la derniere fenetre montre bien le bas de la liste.
        local sel = DWE.selectedIndex
        if tops[sel] and heights[sel] then
            scroll.target = math.max(scroll.target, math.min(scroll.max, tops[sel] + heights[sel] - view))
        end
        if first >= total - MaxVis() + 1 then scroll.target = scroll.max end
    else
        view = yy - gap
        scroll.max, scroll.target = 0, 0
    end
    scroll.view = view
    if DWE.scrollSnap or not scroll.active then
        DWE.scrollSnap = nil
        scroll.px = scroll.target
    end

    local mirrored = DWE.WheelMirrorNow()
    listClip:ClearAllPoints()
    topPad = DWE.PixelRound(choiceBox, topPad) -- (choix sur des pixels entiers, voir SnapToPixels)
    listClip:SetPoint("TOPLEFT", choiceBox, "TOPLEFT", mirrored and 0 or -LIST_PAD, -topPad)
    listClip:SetPoint("TOPRIGHT", choiceBox, "TOPRIGHT", mirrored and LIST_PAD or 0, -topPad)
    listClip:SetHeight(view + (scroll.active and gap - 1 or 12))
    -- Rail de defilement cale exactement sur la zone visible des choix (ne depasse pas).
    scrollTrack:ClearAllPoints()
    -- Choix en bulles : la barre se tient a l'exterieur, a l'ecart des bulles (leur image
    -- deborde de la ligne). Dans un cadre de theme, elle reste dedans, contre le bord.
    local out = DWE.WheelPillStyle() and DWE.SCROLL_BAR.out or nil
    if mirrored then
        if out then scrollTrack:SetPoint("TOPRIGHT", choiceBox, "TOPLEFT", -out, -topPad - 3)
        else scrollTrack:SetPoint("TOPLEFT", choiceBox, "TOPLEFT", DWE.SCROLL_BAR.edge, -topPad - 3) end
    else
        if out then scrollTrack:SetPoint("TOPLEFT", choiceBox, "TOPRIGHT", out, -topPad - 3)
        else scrollTrack:SetPoint("TOPRIGHT", choiceBox, "TOPRIGHT", -DWE.SCROLL_BAR.edge, -topPad - 3) end
    end
    -- Rail sur toute la hauteur des choix : le curseur va d'un bout a l'autre de la liste.
    scrollTrack:SetHeight(math.max(10, view - 6))
    choiceBox:SetHeight(topPad + view + bottomPad)
    if DWE.FramedFit then DWE.FramedFit() end
    if not DWE.listDragging then AnimateScroll() end
    choiceBox:Show()
    DWE.UpdateTextPanelVisuals()
end

function DWE.GetRow(i)
    if optionRows[i] then return optionRows[i] end
    local row = CreateFrame("Button", nil, listClip)
    row:SetHeight(24)
    row:RegisterForClicks("LeftButtonUp")
    row:RegisterForDrag("LeftButton", "RightButton")

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    row.text:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -3)
    StyleText(row.text, 0.95, 0.92, 0.85)

    -- Glisser la liste elle-meme (clic gauche maintenu) fait defiler, comme la barre.
    row:HookScript("OnMouseDown", function(_, button)
        DWE.listDragMoved = nil
        if button == "LeftButton" and #DWE.currentOptions > MaxVis() then
            DWE.StartListDrag()
        end
    end)
    row:HookScript("OnMouseUp", function() DWE.StopListDrag() end)

    row:HookScript("OnLeave", function() DWE.SetFrameHover(choiceBox, false) end)
    row:SetScript("OnEnter", function()
        DWE.SetFrameHover(choiceBox, true)
        if DWE.listDragging or DWE.CursorStill() then return end
        local opt = DWE.currentOptions[i]
        if opt and not opt.disabled and DWE.selectedIndex ~= i then
            DWE.selectedIndex = i
            DWE.UpdateVisuals()
        end
    end)
    row:SetScript("OnClick", function()
        if DWE.listDragMoved then DWE.listDragMoved = nil return end -- c'etait un glisser
        if DWE.JustDragged() then return end -- on vient de deplacer la roue
        local opt = DWE.currentOptions[i]
        if opt and not opt.disabled and opt.action then
            DWE.selectedIndex = i
            if DWE.LagMark then DWE.LagMark(opt.rawLabel or opt.label) end
            opt.action()
        end
    end)
    row:SetScript("OnDragStart", function()
        -- Clic gauche : fait defiler une longue liste ; sinon (comme le clic droit) deplace la roue.
        if DWE.listDragging then return end
        DWE.DragStart("wheel")
    end)
    row:SetScript("OnDragStop", function() DWE.DragStop("wheel") end)
    optionRows[i] = row
    return row
end

--------------------------------------------------------------------------------
-- Boutons de recompense / objets
--------------------------------------------------------------------------------

local rewardButtons = {}
DWE.rewardButtonsList = rewardButtons

function DWE.HideRewardButtons()
    DWE.hoveredRewardBtn = nil
    reqHeader:Hide()
    chooseHeader:Hide()
    for _, b in ipairs(rewardButtons) do b:Hide() end
end

local ShowRewardTooltipUnsafe

-- Protege : la roue peut etre accrochee a une plaque de nom, ou le jeu limite les mesures.
-- tip : la fiche a remplir (GameTooltip par defaut ; la manette a la sienne).
-- offscreen : fiche remplie hors de l'ecran, sans l'accrocher au bouton (lecture seule). La roue
-- peut suivre une plaque de nom : tout ce qui s'y accroche ne peut plus etre mesure, et la
-- comparaison du jeu (qui mesure sa fiche) echouait.
function DWE.ShowRewardTooltip(btn, tip, offscreen)
    if btn then pcall(ShowRewardTooltipUnsafe, btn, tip or GameTooltip, offscreen) end
end

function ShowRewardTooltipUnsafe(btn, tip, offscreen)
    if offscreen then
        tip:SetOwner(UIParent, "ANCHOR_NONE")
        tip:ClearAllPoints()
        tip:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", 200, -200)
    else
        -- Fiche posee pres du curseur, du cote ou il y a la place, et gardee dans l'ecran : accrochee
        -- au bouton (qui suit la plaque du PNJ), le jeu ne pouvait pas la mesurer et elle sortait
        -- de l'ecran quand le PNJ etait pres du bord (Meta1337, 01/12).
        local okC, cx, cy = pcall(GetCursorPosition)
        local sc = UIParent:GetEffectiveScale() or 1
        local w, h = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
        if okC and cx and cy and sc > 0 and w > 0 then
            cx, cy = cx / sc, cy / sc
            tip:SetOwner(UIParent, "ANCHOR_NONE")
            tip:ClearAllPoints()
            local right, up = cx < w / 2, cy < h / 2
            local pt = (up and "BOTTOM" or "TOP") .. (right and "LEFT" or "RIGHT")
            tip:SetPoint(pt, UIParent, "BOTTOMLEFT", cx + (right and 24 or -24), cy + (up and 8 or -8))
            if tip.SetClampedToScreen then pcall(tip.SetClampedToScreen, tip, true) end
        else
            tip:SetOwner(btn, "ANCHOR_RIGHT")
        end
    end
    if btn.isDarkmoonTicket then
        if tip.SetCurrencyByID then
            tip:SetCurrencyByID(515)
        else
            tip:SetHyperlink("currency:515")
        end
    elseif btn.itemType and btn.itemIndex then
        tip:SetQuestItem(btn.itemType, btn.itemIndex)
    elseif btn.itemLink then
        tip:SetHyperlink(btn.itemLink)
    end
    if btn.dweBestSell and tip.AddLine then
        tip:AddLine(" ")
        tip:AddLine(DWE.L.SELL_COIN_TIP or "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t Sells for the most at a vendor (not necessarily the best item for you).", 1, 0.82, 0, true)
    end
    tip:Show()
end

local function IsModified(kind)
    return IsModifiedClick and IsModifiedClick(kind)
end

function DWE.GetRewardButton(i)
    if rewardButtons[i] then return rewardButtons[i] end
    local btn = CreateFrame("Button", nil, choiceBox)
    btn:SetHeight(24)
    btn:RegisterForClicks("LeftButtonUp")

    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetSize(22, 22)
    btn.icon:SetPoint("LEFT", btn, "LEFT", 0, 0)
    btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    btn.count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    btn.count:SetPoint("BOTTOMRIGHT", btn.icon, "BOTTOMRIGHT", -1, 1)
    btn.count:SetJustifyH("RIGHT")

    btn.text = btn:CreateFontString(nil, "OVERLAY")
    btn.text:SetFontObject(questFontObj)
    btn.text:SetPoint("LEFT", btn.icon, "RIGHT", 7, 0)
    btn.text:SetPoint("RIGHT", btn, "RIGHT", -2, 0)
    StyleText(btn.text, 1, 1, 1)

    btn.highlight = btn:CreateTexture(nil, "HIGHLIGHT")
    btn.highlight:SetAllPoints(btn)
    btn.highlight:SetColorTexture(1, 1, 1, 0.12)

    btn.selectedBorder = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    btn.selectedBorder:SetPoint("TOPLEFT", btn, "TOPLEFT", -3, 3)
    btn.selectedBorder:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 3, -3)
    btn.selectedBorder:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
    btn.selectedBorder:SetBackdropBorderColor(1, 0.85, 0.1, 1)
    btn.selectedBorder:Hide()

    btn:SetScript("OnEnter", function(self)
        DWE.hoveredRewardBtn = self
        DWE.ShowRewardTooltip(self)
    end)
    btn:SetScript("OnLeave", function(self)
        if DWE.hoveredRewardBtn == self then DWE.hoveredRewardBtn = nil end
        GameTooltip:Hide()
    end)
    btn:SetScript("OnClick", function(self, button)
        local dressUp, chatLink = IsModified("DRESSUP"), IsModified("CHATLINK")
        if self.canChoose and not dressUp and not chatLink then
            DWE.selectedRewardIndex = self.itemIndex
            if DWE.OnRewardSelected then DWE.OnRewardSelected() end
            return
        end
        if not self.itemLink then return end
        if dressUp then
            if DressUpItemLink then DressUpItemLink(self.itemLink) end
        elseif chatLink then
            if ChatEdit_InsertLink then ChatEdit_InsertLink(self.itemLink) end
        elseif SetItemRef then
            -- Comme un lien du chat : la partie "item:..." seule. Recliquer referme la fiche
            -- (avec le lien complet, le jeu la reecrivait au lieu de la fermer).
            local ref = self.itemLink:match("|H(item:[^|]+)|h") or self.itemLink
            local tip = rawget(_G, "ItemRefTooltip")
            if tip and tip:IsShown() and tip.dweRef == ref then
                tip:Hide()
                return
            end
            SetItemRef(ref, self.itemLink, button)
            if tip then
                tip.dweRef = ref
                if not tip.dweRefHook then
                    tip.dweRefHook = true
                    tip:HookScript("OnHide", function(t) t.dweRef = nil end)
                    -- Un autre lien ouvert dans la meme fiche (chat) : ce n'est plus le notre.
                    hooksecurefunc(tip, "SetHyperlink", function(t, l) if l ~= t.dweRef then t.dweRef = nil end end)
                end
            end
        end
    end)

    rewardButtons[i] = btn
    return btn
end

function DWE.RefreshRewardSelection()
    for _, b in ipairs(rewardButtons) do
        b.selectedBorder:SetShown(b:IsShown() and b.canChoose and b.itemIndex == DWE.selectedRewardIndex)
    end
end

--------------------------------------------------------------------------------
-- Theme derriere la roue (option "Appliquer le theme a la roue")
--------------------------------------------------------------------------------
-- Le fond couvre la roue et l'apercu de quete en dessous : de son haut jusqu'au dernier
-- element affiche (DWE.wheelBottom, fixe par l'apercu).

local wheelArea = CreateFrame("Frame", nil, choiceBox)
wheelArea:EnableMouse(false)
local wheelParts = CreateThemeParts(choiceBox, choiceBox:GetFrameLevel())

-- Avec les bulles de choix : l'apercu de quete est dans sa propre bulle.
DWE.questHost = CreateFrame("Frame", nil, choiceBox)
DWE.questHost:SetFrameLevel(choiceBox:GetFrameLevel())
DWE.questHost:Hide()
DWE.MakeResizeGrip(DWE.questHost, {
    get = function() return objLine:GetWidth() or DWE.QUEST_MIN_W, 0 end,
    set = function(w)
        if DialogueWheelE_QuestAuto ~= false then return end
        DialogueWheelE_QuestWidth = math.floor(math.max(220, math.min(700, w)))
        DWE.SizeQuestInfo()
    end,
    done = function() DWE.UpdateVisuals() end,
})
-- Le cadre de la poignee ne doit pas capter la souris (infobulles des objets, choix de recompense).
if DWE.questHost.EnableMouse then DWE.questHost:EnableMouse(false) end
if DWE.questHost.SetMouseMotionEnabled then DWE.questHost:SetMouseMotionEnabled(false) end
if DWE.questHost.SetMouseClickEnabled then DWE.questHost:SetMouseClickEnabled(false) end
local previewPanel = CreateFrame("Frame", nil, choiceBox, "BackdropTemplate")
DWE.previewPanel = previewPanel
previewPanel:SetFrameLevel(choiceBox:GetFrameLevel())
previewPanel:EnableMouse(false)
previewPanel:Hide()

-- Police des lignes de quete sous la roue (objectifs, objets, recompenses). Aussi quand la
-- police change (avant : seulement au changement de theme, Nearyn 07/12).
function DWE.QuestLineFonts()
    local size = tonumber(DialogueWheelE_FontSize) or 13
    for _, fs in ipairs({ objLine, reqHeader, rewLine, chooseHeader }) do ApplyWheelFont(fs, questFontObj, size) end
    for _, b in ipairs(rewardButtons) do ApplyWheelFont(b.text, questFontObj, size) end
end
-- Hauteur du cadre dessine de la roue (pour la poignee).
function DWE.WheelFrameH()
    local okT, t = pcall(wheelArea.GetTop, wheelArea)
    local okB, b = pcall(wheelArea.GetBottom, wheelArea)
    if okT and okB and type(t) == "number" and type(b) == "number" then return t - b end
    return 0
end
function DWE.PaintWheelTheme()
    local bottom = DWE.wheelBottom or choiceBox
    -- Apercu de quete plus large que la roue : le cadre englobe sa largeur.
    local quest = bottom ~= choiceBox
    local left = DWE.WheelMirrorNow and DWE.WheelMirrorNow()
    -- Apercu plus etroit que la roue (centre dessous) : le cadre suit la roue.
    local wide = quest and (objLine:GetWidth() or 0) > (choiceBox:GetWidth() or 0)
    wheelArea:ClearAllPoints()
    wheelArea:SetPoint("TOP", choiceBox, "TOP", 0, 0)
    local framed = DWE.FramedFixed and DWE.FramedFixed() and not DWE.WheelPillStyle()
    if framed then
        -- Theme en cadre : le cadre va du debut du contenu de la roue (bord fixe) a son bord
        -- droit ; largeur, hauteur et place sont celles que le joueur choisit (Nearyn 08/12 :
        -- « n'enleve jamais le choix a un joueur »).
        wheelArea:SetPoint("LEFT", choiceBox, "LEFT", DWE.FramedIconX(), 0)
        wheelArea:SetPoint("RIGHT", choiceBox, "RIGHT", 0, 0)
    elseif wide and left then
        wheelArea:SetPoint("LEFT", objLine, "LEFT", -6, 0)
    else
        wheelArea:SetPoint("LEFT", choiceBox, "LEFT", 0, 0)
    end
    if framed then
    elseif wide and not left then
        wheelArea:SetPoint("RIGHT", objLine, "RIGHT", 4, 0)
    else
        wheelArea:SetPoint("RIGHT", choiceBox, "RIGHT", 0, 0)
    end
    wheelArea:SetPoint("BOTTOM", bottom, "BOTTOM", 0, quest and -4 or 0)
    -- Hauteur choisie a la poignee (theme en cadre) : le cadre descend jusque-la s'il est plus
    -- haut que son contenu.
    if false and framed and tonumber(DialogueWheelE_WheelH) then
        local okT, ct = pcall(choiceBox.GetTop, choiceBox)
        local okB, wb = pcall(wheelArea.GetBottom, wheelArea)
        if okT and okB and type(ct) == "number" and type(wb) == "number" and ct - wb < DialogueWheelE_WheelH then
            wheelArea:SetPoint("BOTTOM", choiceBox, "TOP", 0, -DialogueWheelE_WheelH)
        end
    end
    local id = DWE.WheelShadeId() or DWE.WheelThemeId()
    local wcfg
    if id then
        wcfg = PaintThemeParts(wheelParts, wheelArea, nil, id)
    else
        ClearThemeParts(wheelParts)
    end
    -- Poignee de taille : au coin du cadre dessine (choix et apercu compris), pas au coin de la
    -- zone des choix, qui tombait au milieu du bord droit (01/12).
    choiceBox.dweGripAnchor = wheelArea
    -- Tout le cadre dessine de la roue se prend a la souris, details de quete et bords compris :
    -- avant, seule la zone des choix, et un clic maintenu sur les details ou le bord passait au
    -- travers (le cadre ne bougeait pas, Nearyn 08/12). Les boutons des recompenses restent
    -- au-dessus (bulle d'aide, choix).
    if choiceBox.SetHitRectInsets then
        local l, t, r, b = 0, 0, 0, 0
        if wcfg and DWE.FramedFixed and DWE.FramedFixed() then
            l, t, r, b = DWE.ThemeArtPad(wcfg)
            local okA, al = pcall(wheelArea.GetLeft, wheelArea)
            local okR, ar = pcall(wheelArea.GetRight, wheelArea)
            local okB, ab = pcall(wheelArea.GetBottom, wheelArea)
            local okL, bl = pcall(choiceBox.GetLeft, choiceBox)
            local okRR, br = pcall(choiceBox.GetRight, choiceBox)
            local okBB, bb = pcall(choiceBox.GetBottom, choiceBox)
            if okA and okL and type(al) == "number" and type(bl) == "number" then l = l - (al - bl) end
            if okR and okRR and type(ar) == "number" and type(br) == "number" then r = r + (ar - br) end
            if okB and okBB and type(ab) == "number" and type(bb) == "number" then b = b + (bb - ab) end
        end
        choiceBox:SetHitRectInsets(-l, -r, -t, -b)
    end
    if wcfg then choiceBox.dweGripX, choiceBox.dweGripY = DWE.ThemeGripPad(wcfg)
    else choiceBox.dweGripX, choiceBox.dweGripY = nil, nil end
    DWE.SetGripCorner(choiceBox)
    local pill = DWE.WheelPillStyle()
    -- Zone de l'apercu de quete (porte sa propre poignee de largeur).
    local qh = DWE.questHost
    if quest then
        qh:ClearAllPoints()
        qh:SetPoint("TOP", choiceBox, "BOTTOM", 0, -6)
        qh:SetPoint("LEFT", objLine, "LEFT", -14, 0)
        qh:SetPoint("RIGHT", objLine, "RIGHT", 12, 0)
        qh:SetPoint("BOTTOM", bottom, "BOTTOM", 0, -14)
        qh:Show()
        qh.dweGripLeft = left or nil
        DWE.SetGripCorner(qh, "TOPLEFT")
    else
        qh:Hide()
    end
    if pill and bottom ~= choiceBox then
        SkinPill(previewPanel, pill, false, false) -- cadre d'apercu : pas d'encoche de dialogue
        -- Plus sombre et plus discret que les choix : on voit que ce n'est pas un bouton. Sur
        -- un fond clair (encre foncee), a peine : sinon le parchemin vire au gris et l'encre ne
        -- se lit plus.
        if previewPanel.dweTex then
            local k = pill == "custom" and DWE.CustomColor("bg") or { 1, 1, 1 }
            local sk = DWE.BubbleSkin and DWE.BubbleSkin()
            local f = (sk and sk.palette and sk.palette.ink) and 0.88 or 0.62
            DWE.previewShade = f
            previewPanel.dweTex:SetVertexColor(f * k[1], f * k[2], f * k[3])
            previewPanel.dweTex:SetAlpha(0.85 * (tonumber(DialogueWheelE_Opacity) or 1))
        end
        previewPanel:ClearAllPoints()
        previewPanel:SetPoint("TOP", choiceBox, "BOTTOM", 0, -6)
        previewPanel:SetPoint("LEFT", objLine, "LEFT", -14, 0)
        previewPanel:SetPoint("RIGHT", objLine, "RIGHT", 12, 0)
        previewPanel:SetPoint("BOTTOM", bottom, "BOTTOM", 0, -14)
        previewPanel:Show()
    else
        previewPanel:Hide()
    end
    DWE.QuestLineFonts()
    local sh = DWE.WheelPalette().shadow
    for _, fs in ipairs({ objLine, reqHeader, rewLine, chooseHeader }) do fs:SetShadowOffset(sh, -sh) end
    for _, b in ipairs(rewardButtons) do b.text:SetShadowOffset(sh, -sh) end
    if DWE.PaintSharer then DWE.PaintSharer() end
end

--------------------------------------------------------------------------------
-- Quete partagee par un joueur : portrait, nom (couleur de classe) et phrase, au-dessus
-- de la roue. Suit le theme de la roue comme le reste.
--------------------------------------------------------------------------------

local sharer = CreateFrame("Frame", "DialogueWheelESharerFrame", choiceBox, "BackdropTemplate")
sharer:Hide()
sharer:EnableMouse(false)
sharer:SetHeight(50)

local sharerPortrait = sharer:CreateTexture(nil, "ARTWORK")
sharerPortrait:SetSize(34, 34)
sharerPortrait:SetPoint("LEFT", sharer, "LEFT", 12, 0)
pcall(sharerPortrait.SetMask, sharerPortrait, "Interface\\CharacterFrame\\TempPortraitAlphaMask")

-- Icone de secours (classe ou point d'interrogation) : texture sans masque, car le jeu
-- refuse de recadrer (SetTexCoord) une texture masquee.
local sharerIcon = sharer:CreateTexture(nil, "ARTWORK")
sharerIcon:SetSize(34, 34)
sharerIcon:SetPoint("CENTER", sharerPortrait, "CENTER", 0, 0)
sharerIcon:Hide()

local sharerRing = sharer:CreateTexture(nil, "OVERLAY")
sharerRing:SetSize(42, 42)
sharerRing:SetPoint("CENTER", sharerPortrait, "CENTER", 0, 0)
sharerRing:SetTexture(ADDON_PATH .. "PortraitRing.png")

local sharerName = sharer:CreateFontString(nil, "OVERLAY")
sharerName:SetFontObject(GameFontNormal)
sharerName:SetPoint("BOTTOMLEFT", sharerPortrait, "RIGHT", 10, 1)
sharerName:SetJustifyH("LEFT")

local sharerLine = sharer:CreateFontString(nil, "OVERLAY")
sharerLine:SetFontObject(GameFontHighlightSmall)
sharerLine:SetPoint("TOPLEFT", sharerPortrait, "RIGHT", 10, -2)
sharerLine:SetJustifyH("LEFT")

local SHARER_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local sharerInfo
local function ClassRGB(class)
    local c
    if class and C_ClassColor and C_ClassColor.GetClassColor then
        local ok, res = pcall(C_ClassColor.GetClassColor, class)
        if ok then c = res end
    end
    c = c or (class and type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[class])
    if c and c.r then return c.r, c.g, c.b end
    return 1, 0.82, 0
end

function DWE.PaintSharer()
    if not sharerInfo then sharer:Hide() return end
    local pill = DWE.WheelPillStyle()
    local light = DWE.WheelPalette().ink == true
    if pill then
        if sharer.SetBackdrop then sharer:SetBackdrop(nil) end
        SkinPill(sharer, pill, false, false) -- annonce du jeu : pas d'encoche
    else
        if sharer.dweTex then sharer.dweTex:Hide() end
        if sharer.dweEdge then sharer.dweEdge:Hide() end
        if sharer.SetBackdrop then
            sharer:SetBackdrop(SHARER_BACKDROP)
            if light then
                sharer:SetBackdropColor(0.93, 0.85, 0.68, 0.96)
                sharer:SetBackdropBorderColor(0.45, 0.30, 0.15, 1)
            else
                sharer:SetBackdropColor(0, 0, 0, 0.8)
                sharer:SetBackdropBorderColor(0.8, 0.65, 0.3, 1)
            end
        end
    end

    local size = tonumber(DialogueWheelE_FontSize) or 13
    ApplyWheelFont(sharerName, GameFontNormal, size + 1)
    ApplyWheelFont(sharerLine, GameFontHighlightSmall, math.max(9, size - 2))
    local r, g, b = ClassRGB(sharerInfo.class)
    if light then r, g, b = r * 0.55, g * 0.55, b * 0.55 end -- lisible sur fond clair
    sharerName:SetTextColor(r, g, b)
    if light then sharerLine:SetTextColor(0.16, 0.09, 0.03) else sharerLine:SetTextColor(0.9, 0.9, 0.9) end
    local sh = light and 0 or 1
    sharerName:SetShadowOffset(sh, -sh)
    sharerLine:SetShadowOffset(sh, -sh)

    sharerName:SetText(sharerInfo.name)
    sharerLine:SetText(L.SHARED_QUEST)
    local w = math.max(MeasureWidth(sharerName), MeasureWidth(sharerLine))
    sharer:SetWidth(math.max(160, 12 + 34 + 10 + w + 16))
    sharer:ClearAllPoints()
    sharer:SetPoint("BOTTOMLEFT", choiceBox, "TOPLEFT", pill and -8 or 0, pill and 10 or 6)
    sharer:Show()
end

-- info = { unit = jeton d'unite ou nil, name = "...", class = "PALADIN" } ; nil = cacher.
function DWE.SetQuestSharer(info)
    sharerInfo = info
    if not info then sharer:Hide() return end
    local shown = false
    if info.unit and SetPortraitTexture then
        shown = pcall(SetPortraitTexture, sharerPortrait, info.unit)
    end
    sharerPortrait:SetShown(shown)
    sharerIcon:SetShown(not shown)
    if not shown then
        local coords = info.class and type(CLASS_ICON_TCOORDS) == "table" and CLASS_ICON_TCOORDS[info.class]
        if coords then
            sharerIcon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            sharerIcon:SetTexCoord(unpack(coords))
        else
            sharerIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            sharerIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
    end
    DWE.PaintSharer()
end

choiceBox:HookScript("OnHide", function() DWE.SetQuestSharer(nil) end)

-- Apres un changement de theme, d'opacite ou de l'option : popup, Spoken et roue.
-- (theme change en pleine conversation : accroche ou decroche tout de suite)
function DWE.SyncAttach()
    if not (DWE.choiceBox and DWE.choiceBox:IsShown()) then return end
    -- (theme en cadre choisi en pleine conversation : sa propre place tout de suite)
    if not AttachEnabled() and not (DWE.FollowerRunning and DWE.FollowerRunning()) and DWE.FramedTheme() then
        pcall(DWE.RestorePosition)
        if DWE.RestoreTextPosition then pcall(DWE.RestoreTextPosition) end
    end
    if AttachEnabled() then
        if DWE.EnsureFollow then pcall(DWE.EnsureFollow) end
    elseif DWE.FollowerRunning and DWE.FollowerRunning() and DWE.StopFollow then
        pcall(DWE.StopFollow)
        if DWE.RestorePosition then pcall(DWE.RestorePosition) end
    end
end
function DWE.OnThemeChanged()
    if DWE.SyncAttach then pcall(DWE.SyncAttach) end
    if DWE.CineGrips then pcall(DWE.CineGrips) end
    if DWE.ApplyDUIConv then DWE.ApplyDUIConv() end
    DWE.ApplyTextTheme()
    DWE.ApplyFont()
    DWE.RefreshSpoken()
    if choiceBox:IsShown() then
        -- Bulle ou cadre du texte du PNJ : change aussi, dialogue ouvert (theme essaye en direct).
        -- La bulle est redessinee de zero, sans garder de morceaux de l'ancien theme.
        if DWE.Bubble and DWE.Bubble.Restyle then
            DWE.Bubble.Restyle()
            DWE.Bubble.SetShown(false)
        end
        DWE.UpdateVisuals()
        -- disposition sans PNJ : ses ecarts dependent du theme (Cinematique, Sans cadre)
        if DWE.RelayLost then pcall(DWE.RelayLost) end
        DWE.UpdateTextPanelVisuals()
        if DWE.Bubble and DWE.Bubble.Refit then DWE.Bubble.Refit() end
        -- (theme Cinematique choisi ou quitte : bandes noires et interface tout de suite)
        if DWE.UpdateCinemaBars then DWE.UpdateCinemaBars() end
        if DWE.RefreshPreview then DWE.RefreshPreview() else DWE.PaintWheelTheme() end
        -- Une police utilisee pour la premiere fois n'est chargee par le jeu qu'apres coup : le
        -- texte de la bulle gardait parfois l'ancienne police ou l'ancienne mise en page (vu en
        -- jeu le 27/11, theme change dialogue ouvert). On redessine encore un peu plus tard.
        if C_Timer and C_Timer.After then
            DWE.themeSerial = (DWE.themeSerial or 0) + 1
            local serial = DWE.themeSerial
            local function Again()
                if serial ~= DWE.themeSerial or not choiceBox:IsShown() then return end
                DWE.ApplyFont()
                if DWE.bubble and DWE.bubble:IsShown() and DWE.Bubble and DWE.Bubble.Restyle then
                    DWE.Bubble.Restyle()
                    DWE.Bubble.SetShown(true)
                end
                if DWE.Bubble and DWE.Bubble.Refit then DWE.Bubble.Refit() end
            end
            C_Timer.After(0.05, Again)
            C_Timer.After(0.3, Again)
        end
    else
        DWE.PaintWheelTheme()
    end
end

--------------------------------------------------------------------------------
-- Panneau d'options (Echap > Options > AddOns > DialogueWheelE)
--------------------------------------------------------------------------------

local CHECK_TEMPLATE = "InterfaceOptionsCheckButtonTemplate"
local SLIDER_TEMPLATE = "OptionsSliderTemplate"

local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true }

local function KeyLabel(key)
    return (key and key ~= "") and key or L.KEY_NONE
end
DWE.KeyLabel = KeyLabel

-- Themes proposes dans les options, par famille, avec leur vignette (Thumbs\*.png).
local THEME_LIST = {
    { id = "bubble", key = "THEME_BUBBLE", thumb = "Bubble" },
    { id = "bubble_npc", key = "THEME_BUBBLE_NPC", thumb = "BubbleNPC" },
    { id = "bubble_fantasy", key = "THEME_BUBBLE_FANTASY", thumb = "BubbleFantasy" },
    { id = "whisper", key = "THEME_WHISPER", thumb = "Whisper" },
    { id = "emerald", key = "THEME_EMERALD", thumb = "Emerald" },
    { id = "ruby", key = "THEME_RUBY", thumb = "Ruby" },
    { id = "sapphire", key = "THEME_SAPPHIRE", thumb = "Sapphire" },
    { id = "amber", key = "THEME_AMBER", thumb = "Amber" },
    { id = "transparent", key = "THEME_TRANS", thumb = "Transparent" },
    { id = "dark", key = "THEME_DARK", thumb = "Dark" },
    { id = "glass", key = "THEME_GLASS", thumb = "Glass" },
    { id = "halo", key = "THEME_HALO", thumb = "Halo" },
    { id = "inkgold", key = "THEME_INK", thumb = "Ink" },
    { id = "cinema", key = "THEME_CINEMA", thumb = "Cinema" },
    { id = "velin", key = "THEME_VELIN", thumb = "Velin" },
    { id = "arcane", key = "THEME_ARCANE", thumb = "Arcane" },
    { id = "sylvan", key = "THEME_SYLVAN", thumb = "Sylvan" },
    { id = "starry", key = "THEME_STARRY", thumb = "Starry" },
    { id = "parchment", key = "THEME_PARCH", thumb = "Parchment" },
    { id = "parchment_dark", key = "THEME_PARCH_DARK", thumb = "ParchmentDark" },
    { id = "folio", key = "THEME_FOLIO", thumb = "Folio" },
    { id = "folio_dark", key = "THEME_FOLIO_DARK", thumb = "FolioDark" },
    { id = "custom", key = "THEME_CUSTOM", thumb = "Custom" },
}
-- Themes DialogueUI : seulement avec DialogueUI installe (images lues dans son dossier).
-- GW2 UI : son theme seulement s'il est charge (un profil qui l'a deja garde son theme).
if DWE.GW2_ON then DWE.AddGw2Theme(THEME_LIST) end
if DWE.DUI_ON then
    -- La vraie interface de DialogueUI (brun ou sombre selon ses propres options).
    THEME_LIST[#THEME_LIST + 1] = { id = "dui", key = "THEME_DUI", thumbTex = DWE.DUI_ART .. "Theme_Brown\\Parchment.png", thumbCoord = { 0.22, 0.78, 0.14, 0.34 } }
end
DWE.THEME_LIST = THEME_LIST

-- Options remises a zero : toutes les variables sauvegardees sauf la liste des livres/PNJ
-- deja entendus avec Spoken (ce n'est pas un reglage).
-- (Liste en une chaine : un gros tableau ecrit d'un coup depasse la pile du chunk en Lua 5.1.)
DWE.OPTION_VARS = {}
for k in ("Pos TextPos Theme Font FontSize Opacity ShowText UseBlizzKey InteractKey ToggleKey WheelScroll SpokenTheme AttachNPC NPCOffset WheelWidth TextW TextH BubbleWidth Locked WheelTheme EscClose BookStyle ThemeFrames BookLook BookPos BookScale NoteScale QuestWidth QuestAuto PlaceSkin SpokenButton SpokenSkin SpokenStyleChosen BookSkin PlateSkin ChoiceSize WheelSide PlateStyle PlateLook ReadMarks BookTipCursor BookAutoScroll BookHighlight BookTurnFX BookVoiceTurn BookStopOnClose BookVoiceOff SpokenSmart BubbleHighlight BubbleMode CustomColors HideUI HideKeep LibraryAll LibraryUnlock LibraryStyle LibraryBg LibraryOff ZoneArt ZoneArtPaper MinimapHide DefaultsV RoundScale RoundPos NumberKeys NumberVisible NumberBright NumberIntensity BubbleProgress WheelWait ConvCam FlightOff SellCoin FramedFollow WheelShade HideNames ThemePos WheelH BookColours LibraryKnown LibraryRibbonSeen"):gmatch("%S+") do DWE.OPTION_VARS[#DWE.OPTION_VARS + 1] = k end
function DWE.ResetAllOptions()
    for _, k in ipairs(DWE.OPTION_VARS) do _G["DialogueWheelE_" .. k] = nil end
    -- Voix des livres coupee : le reglage est remis, et aussi son etat en cours (sinon le livre
    -- suivant s'ouvrait encore muet, et seulement celui d'apres parlait ; vu le 28/11).
    local sf = DWE.SpokenFocus
    if sf and sf.bookMuted then
        if DWE.bookMode and sf.SetBookMuted then pcall(sf.SetBookMuted, false) else sf.bookMuted = nil end
    end
    if DWE.ResetSpokenPlace then pcall(DWE.ResetSpokenPlace) end
    -- (tout par defaut : les places et tailles aussi, comme "Reinitialiser position et taille")
    if DWE.ResetNPCOffset then pcall(DWE.ResetNPCOffset) end
    DWE.SettingsChanged()
end
-- Fenetre de confirmation de Storytale (a la place de StaticPopup) : une StaticPopup ouverte par
-- un addon est enregistree dans la navigation manette du jeu au nom de l'addon ; a "Oui", la
-- manette du jeu etait bloquee ("Interface action failed", ex. "Default all"). Celle-ci n'est pas
-- connue du jeu : souris, Entree / Echap, et manette (A valider, B annuler, croix gauche/droite).
-- opts = { text, arg, yes, no, edit (texte de depart ou true), maxLetters, onAccept(text) }
function DWE.Ask(opts)
    local f = DWE.askFrame
    if not f then
        f = CreateFrame("Frame", "StorytaleAskFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        DWE.askFrame = f
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:SetSize(360, 120)
        f:SetPoint("TOP", UIParent, "TOP", 0, -160)
        f:EnableMouse(true)
        if f.SetBackdrop then
            f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
                insets = { left = 11, right = 12, top = 12, bottom = 11 } })
        end
        f.text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        f.text:SetPoint("TOP", 0, -22)
        f.text:SetWidth(320)
        f.edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        f.edit:SetSize(240, 22)
        f.edit:SetAutoFocus(false)
        f.edit:SetPoint("TOP", f.text, "BOTTOM", 0, -10)
        f.yes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.no = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.yes:SetSize(120, 22); f.no:SetSize(120, 22)
        f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 16)
        f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 16)
        local function Done(ok)
            local cb, txt = f.onAccept, f.edit:IsShown() and f.edit:GetText() or nil
            f.onAccept, f.onKey = nil, nil
            f:Hide()
            if ok and cb then cb(txt) end
        end
        f.Done = Done
        f.yes:SetScript("OnClick", function() Done(true) end)
        f.no:SetScript("OnClick", function() Done(false) end)
        f.edit:SetScript("OnEnterPressed", function() Done(true) end)
        f.edit:SetScript("OnEscapePressed", function() Done(false) end)
        local function Pick(i)
            f.sel = i
            -- (bouton choisi en surbrillance seulement a la manette : a la souris, "Oui" restait
            -- allume en permanence, vu en jeu le 29/11)
            local pad = DWE.GamePadOn and DWE.GamePadOn()
            if f.yes.UnlockHighlight and not pad then f.yes:UnlockHighlight(); f.no:UnlockHighlight() end
            if f.yes.LockHighlight and pad then
                if i == 1 then f.yes:LockHighlight(); f.no:UnlockHighlight() else f.no:LockHighlight(); f.yes:UnlockHighlight() end
            end
        end
        f.Pick = Pick
        f:EnableKeyboard(true)
        f:SetScript("OnKeyDown", function(self, key)
            -- Choix d'une touche : la prochaine touche pressee (avec Maj/Ctrl/Alt) ; Echap = aucune.
            if f.onKey then
                if self.SetPropagateKeyboardInput and not InCombatLockdown() then pcall(self.SetPropagateKeyboardInput, self, false) end
                if MODIFIER_KEYS[key] then return end
                local cb = f.onKey
                f.onKey = nil
                f:Hide()
                if key == "ESCAPE" then
                    cb("")
                else
                    cb((IsShiftKeyDown() and "SHIFT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsAltKeyDown() and "ALT-" or "") .. key)
                end
                return
            end
            local mine = key == "ESCAPE" or key == "ENTER"
            if self.SetPropagateKeyboardInput and not InCombatLockdown() then pcall(self.SetPropagateKeyboardInput, self, not mine) end
            if key == "ESCAPE" then Done(false) elseif key == "ENTER" then Done(f.sel ~= 2) end
        end)
        if f.EnableGamePadButton then
            pcall(f.EnableGamePadButton, f, true)
            if f.SetPropagateGamePadInput then pcall(f.SetPropagateGamePadInput, f, false) end
            f:SetScript("OnGamePadButtonDown", function(_, b)
                -- Cette fenetre prend le bouton (il ne va plus aux liaisons de la fenetre d'options) :
                -- elle le traite toujours elle-meme. Avant, fenetre d'options ouverte, elle le
                -- laissait a ces liaisons qui ne le recevaient jamais : "Oui" impossible (28/11).
                local now = GetTime and GetTime() or nil
                if now and f.padAt == now then return end -- (meme appui deja traite)
                f.padAt = now
                if b == "PAD1" then Done(f.sel ~= 2)
                elseif b == "PAD2" then Done(false)
                elseif b == "PADDLEFT" then Pick(1)
                elseif b == "PADDRIGHT" then Pick(2) end
            end)
        end
        f:Hide()
    end
    f.dweRegistrar = nil
    local text = opts.text or ""
    if opts.arg ~= nil then text = text:format(opts.arg) end
    f.text:SetText(text)
    f.yes:SetText(opts.yes or YES or "Yes")
    f.no:SetText(opts.no or NO or "No")
    f.onAccept = opts.onAccept
    f.onKey = opts.onKey
    -- Choix d'une touche : seulement "Annuler" (la manette ne choisit pas de touche clavier).
    f.yes:SetShown(not opts.onKey)
    f.no:ClearAllPoints()
    if opts.onKey then f.no:SetPoint("BOTTOM", f, "BOTTOM", 0, 16) else f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 16) end
    local th = f.text:GetStringHeight() or 14
    if opts.edit then
        f.edit:Show()
        f.edit:SetMaxLetters(opts.maxLetters or 32)
        f.edit:SetText(type(opts.edit) == "string" and opts.edit or "")
        f.edit:HighlightText()
        f:SetHeight(100 + th + 32)
    else
        f.edit:Hide()
        f:SetHeight(100 + th)
    end
    f.Pick(opts.onKey and 2 or 1)
    f:Show()
    f:Raise()
    if opts.edit then f.edit:SetFocus() end
    return f
end

-- Choisir une touche : fenetre "Appuyez sur une touche" ; set(k) recoit la touche ("" = aucune).
function DWE.AskKey(label, current, set)
    local L = DWE.L
    DWE.Ask({ text = (label or "") .. " " .. KeyLabel(current) .. "\n\n" .. (L.KEY_PRESS or ""), no = CANCEL or "Cancel",
        onKey = function(k)
            set(k)
            if DWE.RefreshBindings then DWE.RefreshBindings() end
        end })
end

-- Profils : confirmation (changer, supprimer) ou nom a saisir (nouveau, copie).
function DWE.AskProfile(kind, name)
    local L = DWE.L
    local function Do()
        if kind == "switch" then return DWE.ProfileSwitch(name)
        elseif kind == "copyfrom" then return DWE.ProfileCopyFrom(name)
        elseif kind == "delete" then
            local ok = DWE.ProfileDelete(name)
            if DWE.RefreshProfilesUI then DWE.RefreshProfilesUI() end
            return ok
        end
    end
    if kind == "switch" then return Do() end -- (tout de suite : rien n'est perdu, on peut revenir)
    local confirm = kind == "delete" or kind == "copyfrom"
    if confirm then
        DWE.Ask({ text = (kind == "copyfrom" and L.PROFILE_COPY_CONFIRM) or L.PROFILE_DEL_CONFIRM,
            arg = DWE.ProfileLabel(name), onAccept = function() Do() end })
        return
    end
    local copy = kind == "copy"
    DWE.Ask({ text = copy and L.PROFILE_NAME_COPY or L.PROFILE_NAME_NEW, edit = true, maxLetters = 32,
        yes = ACCEPT or OKAY or "OK", no = CANCEL or "Cancel",
        onAccept = function(text)
            if not DWE.ProfileCreate(text, copy) and UIErrorsFrame and UIErrorsFrame.AddMessage then
                UIErrorsFrame:AddMessage(ERR_NAME_INVALID or "Invalid name", 1, 0.2, 0.2)
            end
        end })
end

-- Valeurs par defaut donnees une fois a l'installation (voir PLAYER_LOGIN) : une page remise
-- a zero les reprend (sans elles, la valeur "vide" n'est pas celle d'une installation).
DWE.INSTALL_DEFAULTS = { WheelTheme = true, FontSize = 14, BookTipCursor = true }
function DWE.ResetPage(vars, noApply)
    for _, k in ipairs(vars or {}) do
        local d = DWE.INSTALL_DEFAULTS[k]
        _G["DialogueWheelE_" .. k] = d
    end
    if not noApply then DWE.SettingsChanged() end
end
-- Tous les reglages viennent de changer (profil, remise a zero) : on applique tout de suite.
-- Chaque case et curseur des options relit sa valeur et rejoue son effet s'il a change ; puis
-- tout ce qui depend des reglages est redessine. Pas de rechargement de l'interface.
function DWE.SettingsChanged()
    if DWE.ApplyInstallDefaults then pcall(DWE.ApplyInstallDefaults) end
    for _, f in ipairs(DWE.optionRefreshers or {}) do pcall(f) end
    -- (couleurs Personnalise d'abord : sinon le theme etait repeint avec celles du profil precedent)
    for _, name in ipairs({ "CustomRefresh", "OnThemeChanged", "ApplyFont", "ApplyBubbleOpacity", "RefreshBindings", "ApplyLock",
        "RestorePosition", "RestoreTextPosition", "Repin", "RefreshSpoken", "ZoneArtRefresh", "MinimapButtonRefresh",
        "RefreshBookLookOptions", "RefreshPlateLookOptions", "TextInRefresh", "RefreshOptionsExtra",
        "RefreshProfilesUI", "NativeRefresh", "ConvCamFocusSync" }) do
        local f = DWE[name]
        if type(f) == "function" then pcall(f) end
    end
    if DialogueWheelE_AttachNPC == false and DWE.StopFollow then pcall(DWE.StopFollow) end
    if DWE.choiceBox and DWE.choiceBox:IsShown() and DWE.UpdateVisuals then pcall(DWE.UpdateVisuals) end
    if DWE.UpdateTextPanelVisuals then pcall(DWE.UpdateTextPanelVisuals) end
end
function DWE.AskResetPage(name, vars)
    DWE.Ask({ text = DWE.L.PAGE_RESET_CONFIRM, arg = name, onAccept = function() DWE.ResetPage(vars) end })
end
function DWE.AskResetAll()
    DWE.Ask({ text = DWE.L.RESET_ALL_CONFIRM,
        arg = DWE.ProfileLabel and DWE.ProfileLabel(DWE.profile or "Default") or "",
        onAccept = function() DWE.ResetAllOptions() end })
end

-- Manette, droite / gauche dans les options : la navigation du jeu prend le plus proche dans un
-- large cone, et descendait souvent sur la ligne du dessous au lieu d'aller a l'option voisine.
-- On lui indique, pour chaque reglage, son voisin sur la meme ligne (ou rien : on reste).
-- (Valeurs que le jeu autorise aux addons hors combat.)
function DWE.OptionsPadRows()
    local set = rawget(_G, "SmartNavigation_AddJumpNavigationOverride")
    local dirs = rawget(_G, "SMART_NAV_INPUT_DIRECTION")
    local scroll = rawget(_G, "DialogueWheelEOptionsScroll")
    local child = scroll and scroll.GetScrollChild and scroll:GetScrollChild()
    -- Categories : la page affichee.
    local page
    for _, pg in ipairs(DWE.optionPages or {}) do
        if pg.panel ~= DWE.optionsPanel and pg.panel:IsVisible() then page = pg; child = pg.child; scroll = pg.scroll end
    end
    if not (set and dirs and dirs.LEFT and dirs.RIGHT and dirs.UP and dirs.DOWN and child) or InCombatLockdown() then return end
    -- Manette : un ordre de lecture fixe, ligne par ligne (la navigation du jeu, laissee seule,
    -- sautait d'une option a l'autre sans ordre sur cette page). Droite / gauche : l'option voisine
    -- de la meme ligne ; bas / haut : l'option la plus proche sur la ligne suivante / precedente.
    local items = {}
    local function Walk(fr)
        for _, c in ipairs({ fr:GetChildren() }) do
            local ok, kind = pcall(c.GetObjectType, c)
            if ok and (kind == "Button" or kind == "CheckButton" or kind == "EditBox") then
                local okE, en = pcall(function() return not c.IsEnabled or c:IsEnabled() ~= false end)
                if c:IsVisible() and okE and en then
                    local x, y = c:GetCenter()
                    if x and y then items[#items + 1] = { f = c, x = x, y = y } end
                end
            elseif ok and c:IsVisible() then
                Walk(c)
            end
        end
    end
    Walk(child)
    table.sort(items, function(u, v) if math.abs(u.y - v.y) > 8 then return u.y > v.y end return u.x < v.x end)
    local rows = {}
    for _, it in ipairs(items) do
        local row = rows[#rows]
        if not row or math.abs(row.y - it.y) > 8 then
            row = { y = it.y }
            rows[#rows + 1] = row
        end
        row[#row + 1] = it
        it.row = #rows
    end
    local function Nearest(row, x)
        local best
        for _, o in ipairs(row or {}) do
            if not best or math.abs(o.x - x) < math.abs(best.x - x) then best = o end
        end
        return best and best.f
    end
    for _, row in ipairs(rows) do
        for i, it in ipairs(row) do
            pcall(set, it.f, dirs.RIGHT, row[i + 1] and row[i + 1].f or true)
            pcall(set, it.f, dirs.LEFT, row[i - 1] and row[i - 1].f or nil)
            -- (Premiere et derniere ligne : on reste sur la page ; sinon la navigation du jeu
            -- partait sur la minicarte ou d'autres boutons a l'ecran.)
            pcall(set, it.f, dirs.DOWN, Nearest(rows[it.row + 1], it.x) or true)
            pcall(set, it.f, dirs.UP, Nearest(rows[it.row - 1], it.x) or true)
            -- L'option choisie a la manette reste dans la vue (la page defile jusqu'a elle).
            if not it.f.dweScrollHook and scroll and scroll.GetTop then
                it.f.dweScrollHook = true
                local sc, f = scroll, it.f
                f:HookScript("OnEnter", function()
                    local top, bottom, sTop, sBottom = f:GetTop(), f:GetBottom(), sc:GetTop(), sc:GetBottom()
                    if not (top and bottom and sTop and sBottom) then return end
                    local cur, range = sc:GetVerticalScroll() or 0, sc:GetVerticalScrollRange() or 0
                    if top > sTop - 4 then
                        sc:SetVerticalScroll(math.max(0, cur - (top - sTop) - 12))
                    elseif bottom < sBottom + 4 then
                        sc:SetVerticalScroll(math.min(range, cur + (sBottom - bottom) + 12))
                    end
                end)
            end
        end
    end
end

function DWE.InitOptionsPanel()
    if DWE.optionsPanel then return end
    local panel = CreateFrame("Frame", "DialogueWheelEOptionsPanel")
    panel.name = "Storytale"
    DWE.optionsPanel = panel
    -- Bouton vers la fenetre d'options de Storytale (faite pour la manette).

    -- Tout le contenu defile (le panneau est plus haut que la fenetre des options).
    local scroll = CreateFrame("ScrollFrame", "DialogueWheelEOptionsScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -34) -- au-dessus : la recherche, toujours visible
    scroll:SetPoint("BOTTOMRIGHT", -28, 4)
    local p = CreateFrame("Frame", nil, scroll)
    p:SetSize(600, 1100)
    scroll:SetScrollChild(p)

    -- Categories (comme Spoken) : la page principale, puis une sous-page par groupe de reglages.
    -- Les reglages gardent leurs positions d'origine : chaque sous-page decale son contenu pour
    -- que sa section commence en haut. `p` (ou tout se construit) passe d'une page a l'autre.
    local pages = { { panel = panel, scroll = scroll, child = p, top = 0 } }
    DWE.optionPages = pages
    local function NewPage(name, sectionY)
        local last = pages[#pages]
        last.child:SetHeight((last.top or 0) - sectionY + 20)
        local sub = CreateFrame("Frame")
        sub.name, sub.parent = name, panel.name
        sub:Hide()
        local sc = CreateFrame("ScrollFrame", nil, sub, "UIPanelScrollFrameTemplate")
        sc:SetPoint("TOPLEFT", 0, -34)
        sc:SetPoint("BOTTOMRIGHT", -28, 4)
        local child = CreateFrame("Frame", nil, sc)
        child:SetSize(600, 400)
        sc:SetScrollChild(child)
        local content = CreateFrame("Frame", nil, child)
        content:SetSize(600, 10)
        content:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -12 - sectionY)
        pages[#pages + 1] = { panel = sub, scroll = sc, child = child, content = content, top = sectionY - 12 }
        p = content
        return sub
    end

    local function AddText(txt, x, y, font)
        local fs = p:CreateFontString(nil, "ARTWORK", font)
        fs:SetPoint("TOPLEFT", x, y)
        fs:SetText(txt)
        return fs
    end
    -- Titre de section avec un filet dore.
    local function AddSection(txt, y)
        AddText(txt, 16, y, "GameFontNormalLarge")
        local line = p:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(0.8, 0.65, 0.3, 0.45)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", 16, y - 22)
        line:SetPoint("TOPRIGHT", p, "TOPRIGHT", -16, y - 22)
    end

    -- Precisions des options (infobulle au survol) : texte court a l'ecran, details ici.
    local TIP_OF = {}
    for _, k in ipairs({ "LOCK", "READ_MARKS", "BOOK_TIP_CURSOR", "BOOK_AUTOSCROLL", "QUEST_AUTO_W",
        "THEME_BUBBLES", "SPOKEN_BUTTON", "ZONE_ART", "BUBBLE_HIGHLIGHT", "BUBBLE_MODE_TYPE", "BUBBLE_MODE_PAGE", "BUBBLE_MODE_MANUAL", "LIB_UNLOCK" }) do
        if L[k] and L[k .. "_TIP"] then TIP_OF[L[k]] = L[k .. "_TIP"] end
    end
    -- Chaque reglage sait relire sa valeur (profil change, page remise a zero) : il se remet a
    -- jour et, s'il a change, rejoue son clic pour appliquer l'effet, comme si le joueur l'avait fait.
    local refreshers = {}
    DWE.optionRefreshers = refreshers
    local function AddCheck(label, x, y, checked, onClick)
        local cb = CreateFrame("CheckButton", nil, p, CHECK_TEMPLATE)
        cb:SetPoint("TOPLEFT", x, y)
        cb.Text:SetText(label)
        local get = type(checked) == "function" and checked or nil
        cb:SetChecked((get and get() or (not get and checked)) and true or false)
        cb:SetScript("OnClick", onClick)
        if get then
            refreshers[#refreshers + 1] = function()
                local want = get() and true or false
                if (cb:GetChecked() and true or false) ~= want then
                    cb:SetChecked(want)
                    local fn = cb:GetScript("OnClick")
                    if fn then pcall(fn, cb) end
                end
            end
        end
        local tip = TIP_OF[label]
        if tip then
            cb.tooltipText = tip
            cb:HookScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(label, 1, 0.82, 0)
                GameTooltip:AddLine(tip, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            cb:HookScript("OnLeave", function() GameTooltip:Hide() end)
        end
        return cb
    end

    -- Groupe de cases a cocher exclusives (une seule cochee), en colonnes.
    local function AddGroup(items, x, startY, step, current, onPick, perColumn, colWidth)
        local list = {}
        local get = type(current) == "function" and current or nil
        if get then current = get() end
        if get then
            refreshers[#refreshers + 1] = function()
                local want = get()
                local changed = false
                for i, info in ipairs(items) do
                    local on = info.id == want
                    if list[i] and (list[i]:GetChecked() and true or false) ~= on then
                        list[i]:SetChecked(on)
                        changed = true
                    end
                end
                if changed then pcall(onPick, want) end
            end
        end
        for i, info in ipairs(items) do
            local col = perColumn and math.floor((i - 1) / perColumn) or 0
            local rowI = perColumn and ((i - 1) % perColumn) or (i - 1)
            local cb = AddCheck(info.label, x + col * (colWidth or 0), startY - rowI * step, current == info.id, function(self)
                for _, o in ipairs(list) do o:SetChecked(o == self) end
                onPick(info.id)
            end)
            if info.font then
                local _, size = cb.Text:GetFont()
                SafeSetFont(cb.Text, info.font, (size or 12) + 1)
            end
            list[i] = cb
        end
        return list
    end

    local function AddSlider(name, label, x, y, minV, maxV, step, curV, fmt, onSlide)
        local get = type(curV) == "function" and curV or nil
        if get then curV = get() end
        local sl = CreateFrame("Slider", name, p, SLIDER_TEMPLATE)
        if get then
            refreshers[#refreshers + 1] = function()
                local want = get()
                if want and math.abs((sl:GetValue() or 0) - want) > 1e-6 then sl:SetValue(want) end
            end
        end
        sl:SetPoint("TOPLEFT", x, y)
        sl:SetWidth(220)
        sl:SetMinMaxValues(minV, maxV)
        sl:SetValueStep(step)
        sl:SetObeyStepOnDrag(true)
        sl:SetValue(curV)
        _G[name .. "Low"]:SetText(string.format(fmt, minV))
        _G[name .. "High"]:SetText(string.format(fmt, maxV))
        _G[name .. "Text"]:SetText(label .. " : " .. string.format(fmt, curV))
        sl:SetScript("OnValueChanged", function(_, val)
            val = math.floor(val / step + 0.5) * step
            _G[name .. "Text"]:SetText(label .. " : " .. string.format(fmt, val))
            onSlide(val)
        end)
        -- Boutons - et + de part et d'autre : la navigation manette du jeu ne s'arrete que sur
        -- des boutons (pas sur un curseur) ; a la souris, ils reglent aussi pas a pas.
        for _, d in ipairs({ -1, 1 }) do
            local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
            b:SetSize(20, 18)
            b:SetText(d < 0 and "-" or "+")
            if d < 0 then b:SetPoint("RIGHT", sl, "LEFT", -4, 0) else b:SetPoint("LEFT", sl, "RIGHT", 4, 0) end
            b:SetScript("OnClick", function()
                local v = math.max(minV, math.min(maxV, (sl:GetValue() or curV) + d * step))
                sl:SetValue(v)
            end)
            sl[d < 0 and "dweMinus" or "dwePlus"] = b
        end
        return sl
    end

    AddText("Storytale", 16, -12, "GameFontNormalHuge")

    ---------------------------------------------------------------- Theme
    local y = -52
    AddSection(L.SEC_THEME, y)
    AddText(L.THEME_HINT, 16, y - 30, "GameFontDisableSmall")
    local TILE_W, TILE_H, COLS = 132, 66, 4
    local tiles = {}
    local function RefreshTiles()
        local cur = DialogueWheelE_Theme or "bubble"
        for _, t in ipairs(tiles) do
            local bubbleThumb = DWE.ThemeIsBubble(t.id) and (BUBBLE_SKINS[t.id].art or BUBBLE_SKINS[t.id].custom)
            if t.thumbTex then
                t.img:SetTexture(t.thumbTex)
                t.img:SetTexCoord(unpack(t.thumbCoord))
            else
                t.img:SetTexture(ADDON_PATH .. "Thumbs\\" .. t.thumb .. (bubbleThumb and "Bubble" or "") .. ".png")
            end
            if t.id == cur then
                t:SetBackdropBorderColor(1, 0.82, 0.25, 1)
                t.label:SetTextColor(1, 0.82, 0.25)
            else
                t:SetBackdropBorderColor(0.35, 0.35, 0.38, 0.9)
                t.label:SetTextColor(0.9, 0.9, 0.9)
            end
        end
    end
    local gridTop = y - 52
    for i, info in ipairs(THEME_LIST) do
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        local t = CreateFrame("Button", nil, p, "BackdropTemplate")
        t.id = info.id
        t:SetSize(TILE_W + 6, TILE_H + 6)
        t:SetPoint("TOPLEFT", 16 + col * (TILE_W + 16), gridTop - row * (TILE_H + 32))
        t:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 })
        local img = t:CreateTexture(nil, "ARTWORK")
        t.img, t.thumb, t.thumbTex, t.thumbCoord = img, info.thumb, info.thumbTex, info.thumbCoord
        img:SetPoint("TOPLEFT", 3, -3)
        img:SetPoint("BOTTOMRIGHT", -3, 3)
        if info.thumbTex then
            img:SetTexture(info.thumbTex)
            img:SetTexCoord(unpack(info.thumbCoord))
        else
            img:SetTexture(ADDON_PATH .. "Thumbs\\" .. info.thumb .. ".png")
        end
        local hl = t:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(img)
        hl:SetColorTexture(1, 1, 1, 0.12)
        t.label = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t.label:SetPoint("TOP", t, "BOTTOM", 0, -3)
        t.label:SetWidth(TILE_W + 10)
        t.label:SetText(L[info.key])
        t:SetScript("OnClick", function()
            DialogueWheelE_Theme = info.id
            RefreshTiles()
            DWE.OnThemeChanged()
            if DWE.CatReactTheme then DWE.CatReactTheme() end
        end)
        tiles[i] = t
    end
    RefreshTiles()
    y = gridTop - math.ceil(#THEME_LIST / COLS) * (TILE_H + 32) - 6
    -- Cochee (par defaut) : themes en bulle. Decochee : themes en cadre.
    -- Bulle d'Azeroth, Bulle enluminee et Murmure restent toujours en bulle.
    DWE.framesCheck = AddCheck(L.THEME_BUBBLES, 16, y, function() return DialogueWheelE_ThemeFrames ~= true end, function(self)
        DialogueWheelE_ThemeFrames = not self:GetChecked()
        RefreshTiles()
        DWE.OnThemeChanged()
    end)
    y = y - 30
    AddCheck(L.WHEEL_THEME, 16, y, function() return DialogueWheelE_WheelTheme == true end, function(self)
        DialogueWheelE_WheelTheme = self:GetChecked() and true or false
        DWE.OnThemeChanged()
    end)
    AddCheck(L.CINE_CLASSIC or "Cinematic: wheel next to the NPC (old style)", 290, y, function() return DialogueWheelE_CineClassic == true end, function(self)
        DialogueWheelE_CineClassic = self:GetChecked() and true or false
        DWE.cineAuto = nil
        -- (decochee : la roue quitte le PNJ et revient dans le bandeau tout de suite ; cochee :
        -- elle s'accroche au PNJ, comme l'option "Accrocher au PNJ")
        if DWE.CineBand() then
            if DWE.StopFollow then pcall(DWE.StopFollow) end
        elseif DWE.EnsureFollow and DialogueWheelE_AttachNPC ~= false then
            pcall(DWE.EnsureFollow)
        end
        DWE.OnThemeChanged()
        if choiceBox:IsShown() and DWE.UpdateVisuals then pcall(DWE.UpdateVisuals) end
    end)
    -- (« Cacher l'interface » et le bouton de la mini-carte : section Interface, en bas)
    AddSlider("DWESliderOpacity", L.OPACITY_LBL, 22, y - 50, 0.2, 1, 0.05, function() return tonumber(DialogueWheelE_Opacity) or 1 end, "%.2f", function(v)
        DialogueWheelE_Opacity = v
        DWE.OnThemeChanged()
        if DWE.ApplyBubbleOpacity then DWE.ApplyBubbleOpacity() end
        if choiceBox:IsShown() and DWE.UpdateVisuals then DWE.UpdateVisuals() end
    end)
    local opacityRefresher = refreshers[#refreshers]
    -- Themes papier : le curseur peut ne pas les toucher (encre foncee sur fond clair).
    AddCheck(L.PAPER_OPAQUE or "Paper stays opaque", 290, y - 44, function() return DialogueWheelE_PaperOpaque == true end, function(self)
        DialogueWheelE_PaperOpaque = self:GetChecked() and true or false
        DWE.OnThemeChanged()
        if DWE.ApplyBubbleOpacity then DWE.ApplyBubbleOpacity() end
        if choiceBox:IsShown() and DWE.UpdateVisuals then DWE.UpdateVisuals() end
    end)
    -- Fond sombre derriere les choix quand la roue n'a pas de fond (theme pas applique a la roue,
    -- Transparent, Cinematique a l'ancienne) : demande de Tiradox (CurseForge), 07/12.
    AddCheck(L.WHEEL_SHADE or "Dark background behind the wheel", 290, y - 72, function() return DialogueWheelE_WheelShade == true end, function(self)
        DialogueWheelE_WheelShade = self:GetChecked() and true or nil
        DWE.OnThemeChanged()
        if choiceBox:IsShown() and DWE.UpdateVisuals then DWE.UpdateVisuals() end
    end)
    -- Reglages repris par un theme Personnalise enregistre : leurs controles se remettent a jour.
    DWE.presetRefreshers = { opacityRefresher }

    -- Couleurs du theme Personnalise : 4 pastilles (palette de couleurs du jeu) et un bouton
    -- pour partir des couleurs du theme affiche. Choisir une couleur passe au theme Personnalise.
    y = y - 106
    do
        AddText(L.CUSTOM_COLORS, 16, y, "GameFontHighlightSmall")
        local swatches = {}
        -- Couleur affichee par une pastille ("Mot lu" sans reglage : la couleur automatique).
        local function SwatchColor(key)
            if key ~= "word" then return DWE.CustomColor(key) end
            local c = DWE.CustomWordColor()
            if c then return c end
            local tx = DWE.CustomColor("text")
            if tx[1] * 0.6 + tx[2] * 0.4 > 0.5 then return { 1, 0.82, 0 } end
            return { 0.61, 0.10, 0.10 }
        end
        local function Repaint()
            for _, sw in ipairs(swatches) do
                local c = SwatchColor(sw.key)
                sw.fill:SetColorTexture(c[1], c[2], c[3], 1)
            end
        end
        DWE.CustomOptionsRepaint = Repaint
        local function UseCustom()
            DWE.CustomRefresh()
            if DialogueWheelE_Theme ~= "custom" then DialogueWheelE_Theme = "custom" end
            RefreshTiles()
            DWE.OnThemeChanged()
            if choiceBox:IsShown() and DWE.UpdateVisuals then DWE.UpdateVisuals() end
            -- (le chat qui parle montre les nouvelles couleurs en direct)
            if DWE.BubbleCatRestyle then DWE.BubbleCatRestyle() end
            Repaint()
        end
        local function SetColor(key, r, g, b)
            if type(DialogueWheelE_CustomColors) ~= "table" then DialogueWheelE_CustomColors = {} end
            DialogueWheelE_CustomColors[key] = { r, g, b }
            UseCustom()
        end
        local function Pick(key)
            local c = SwatchColor(key)
            local cp = ColorPickerFrame
            if not cp then return end
            local function Now()
                local r, g, b = cp:GetColorRGB()
                SetColor(key, r, g, b)
            end
            local function Undo() SetColor(key, c[1], c[2], c[3]) end
            if cp.SetupColorPickerAndShow then
                cp:SetupColorPickerAndShow({ r = c[1], g = c[2], b = c[3], hasOpacity = false,
                    swatchFunc = Now, cancelFunc = Undo })
            else
                cp.hasOpacity = false
                cp.func, cp.cancelFunc = Now, Undo
                cp.previousValues = { r = c[1], g = c[2], b = c[3] }
                cp:SetColorRGB(c[1], c[2], c[3])
                cp:Hide(); cp:Show()
            end
            -- (au-dessus de la fenetre d'options, qui est en plein ecran : sinon il s'ouvrait
            -- derriere elle ; son niveau d'origine est remis a sa fermeture)
            if not cp.dweStrata then
                cp.dweStrata = cp:GetFrameStrata()
                cp:HookScript("OnHide", function(self)
                    if self.dweRaised then self.dweRaised = nil; self:SetFrameStrata(self.dweStrata or "DIALOG") end
                    if DWE.catHold and DWE.BubbleCatHold then DWE.BubbleCatHold(false) end
                end)
            end
            cp.dweRaised = true
            cp:SetFrameStrata("TOOLTIP")
            cp:Raise()
            -- (le chat commente la premiere fois, et garde sa bulle tant que le selecteur est ouvert)
            if DWE.CatReactCustom then DWE.CatReactCustom() end
            if DWE.BubbleCatHold then DWE.BubbleCatHold(true) end
        end
        local KEYS = { { "bg", L.CUSTOM_BG }, { "border", L.CUSTOM_BORDER }, { "text", L.CUSTOM_TEXT }, { "sel", L.CUSTOM_SEL } }
        -- Couleur du mot lu par la voix : seulement si Spoken est la (5 pastilles plus serrees).
        local withWord = DWE.SpokenFocus and DWE.SpokenFocus.Available and DWE.SpokenFocus.Available()
        if withWord then KEYS[5] = { "word", L.CUSTOM_WORD } end
        local STEP = withWord and 120 or 140
        for i, k in ipairs(KEYS) do
            local b = CreateFrame("Button", nil, p, "BackdropTemplate")
            b.key = k[1]
            b:SetSize(22, 22)
            b:SetPoint("TOPLEFT", 16 + (i - 1) * STEP, y - 20)
            b:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 })
            b:SetBackdropBorderColor(0.8, 0.8, 0.8, 1)
            b.fill = b:CreateTexture(nil, "ARTWORK")
            b.fill:SetPoint("TOPLEFT", 3, -3)
            b.fill:SetPoint("BOTTOMRIGHT", -3, 3)
            -- Survol : le contour s'eclaire (pas de voile blanc sur la couleur, qui la fausserait).
            b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(1, 0.82, 0, 1) end)
            b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.8, 0.8, 0.8, 1) end)
            local lbl = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lbl:SetPoint("LEFT", b, "RIGHT", 6, 0)
            lbl:SetText(k[2])
            if k[1] == "word" then
                -- Clic droit : couleur automatique. Infobulle : a quoi sert cette couleur.
                b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                b:SetScript("OnClick", function(_, button)
                    if button == "RightButton" then
                        if type(DialogueWheelE_CustomColors) == "table" then DialogueWheelE_CustomColors.word = nil end
                        UseCustom()
                    else
                        Pick("word")
                    end
                end)
                b:HookScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(L.CUSTOM_WORD, 1, 0.82, 0)
                    GameTooltip:AddLine(L.CUSTOM_WORD_TIP, 1, 1, 1, true)
                    GameTooltip:Show()
                end)
                b:HookScript("OnLeave", function() GameTooltip:Hide() end)
            else
                b:SetScript("OnClick", function() Pick(k[1]) end)
            end
            swatches[i] = b
        end
        local from = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
        from:SetPoint("TOPLEFT", 16, y - 50)
        from:SetText(L.CUSTOM_FROM_THEME)
        -- Largeur selon le texte (langues longues), plafonnee : au-dela, police plus petite.
        do
            local fs = from:GetFontString()
            local w = fs and fs:GetStringWidth() or 220
            if w > 260 and fs then fs:SetFontObject("GameFontNormalSmall"); w = fs:GetStringWidth() end
            from:SetSize(math.min(280, math.max(200, w + 24)), 22)
        end
        from:SetScript("OnClick", function()
            local cur = DialogueWheelE_Theme or "bubble"
            if cur ~= "custom" then DWE.CustomFromTheme(cur) end
            UseCustom()
        end)

        -- Themes enregistres : "Enregistrer" (demande un nom) et une petite liste deroulante.
        local list
        local function Popup(_, text, accept, edit)
            DWE.Ask({ text = text, edit = edit or nil, maxLetters = edit and 40 or nil,
                yes = ACCEPT or OKAY or "OK", no = CANCEL or "Cancel",
                onAccept = function(t) accept(t) end })
        end
        local save = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
        save:SetSize(100, 22)
        save:SetPoint("LEFT", from, "RIGHT", 10, 0)
        save:SetText(L.PRESET_SAVE)
        save:SetScript("OnClick", function()
            Popup("STORYTALE_PRESET_SAVE", L.PRESET_NAME, function(name)
                if DWE.CustomPresetSave(name) and list and list:IsShown() then list.Fill() end
            end, L.THEME_CUSTOM .. " " .. (#DWE.CustomPresets() + 1))
        end)
        local open = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
        open:SetSize(150, 22)
        open:SetPoint("LEFT", save, "RIGHT", 8, 0)
        open:SetText(L.PRESET_LIST .. "  v")
        list = CreateFrame("Frame", nil, open, "BackdropTemplate")
        list:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -2)
        list:SetWidth(240)
        list:SetFrameStrata("DIALOG")
        list:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        list:SetBackdropColor(0.05, 0.05, 0.06, 0.95)
        list:EnableMouse(true)
        list:Hide()
        list.rows = {}
        list.empty = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        list.empty:SetPoint("TOPLEFT", 10, -10)
        list.empty:SetText(L.PRESET_EMPTY)
        local ROW = 22
        function list.Fill()
            local presets = DWE.CustomPresets()
            for _, r in ipairs(list.rows) do r:Hide() end
            for i, pr in ipairs(presets) do
                local r = list.rows[i]
                if not r then
                    r = CreateFrame("Button", nil, list)
                    r:SetHeight(ROW)
                    r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * ROW)
                    r:SetPoint("RIGHT", list, "RIGHT", -6, 0)
                    local hl = r:CreateTexture(nil, "HIGHLIGHT")
                    hl:SetAllPoints()
                    hl:SetColorTexture(1, 1, 1, 0.12)
                    r.dots = {}
                    for d = 1, 4 do
                        local t = r:CreateTexture(nil, "ARTWORK")
                        t:SetSize(10, 10)
                        t:SetPoint("LEFT", 4 + (d - 1) * 12, 0)
                        r.dots[d] = t
                    end
                    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    r.text:SetPoint("LEFT", 56, 0)
                    r.text:SetPoint("RIGHT", -24, 0)
                    r.text:SetJustifyH("LEFT")
                    r.del = CreateFrame("Button", nil, r, "UIPanelCloseButton")
                    r.del:SetSize(20, 20)
                    r.del:SetPoint("RIGHT", 2, 0)
                    r.del:SetScript("OnEnter", function(self)
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        GameTooltip:SetText(L.PRESET_DELETE)
                        GameTooltip:Show()
                    end)
                    r.del:SetScript("OnLeave", function() GameTooltip:Hide() end)
                    list.rows[i] = r
                end
                for d, k in ipairs({ "bg", "border", "text", "sel" }) do
                    local c = type(pr[k]) == "table" and pr[k] or DWE.CUSTOM_DEFAULT[k]
                    r.dots[d]:SetColorTexture(c[1] or 1, c[2] or 1, c[3] or 1, 1)
                end
                r.text:SetText(pr.name)
                r:SetScript("OnClick", function()
                    if DWE.CustomPresetApply(i) then
                        UseCustom()
                        if DWE.CatReactPreset then DWE.CatReactPreset(pr.name) end
                    end
                    list:Hide()
                end)
                r.del:SetScript("OnClick", function()
                    Popup("STORYTALE_PRESET_DELETE", L.PRESET_DELETE_ASK:format((pr.name:gsub("%%", "%%%%"))), function()
                        DWE.CustomPresetDelete(i)
                        if list:IsShown() then list.Fill() end
                    end)
                end)
                r:Show()
            end
            list.empty:SetShown(#presets == 0)
            list:SetHeight(math.max(1, #presets) * ROW + 12)
        end
        open:SetScript("OnClick", function()
            if list:IsShown() then list:Hide() else list.Fill(); list:Show() end
        end)
        p:HookScript("OnHide", function() list:Hide() end)
        Repaint()
    end

    ---------------------------------------------------------------- Texte
    y = y - 80
    AddSection(L.SEC_TEXT, y)
    AddText(L.FONT_FAMILY, 16, y - 32, "GameFontHighlightSmall")
    local fontItems = {}
    for i, f in ipairs(FONTS) do
        local label = f.default and (f.name .. " (" .. L.FONT_DEFAULT .. ")") or f.name
        fontItems[i] = { id = f.id, label = label, font = FontPath(f.id) }
    end
    if DWE.IS_CJK then
        AddText(L.FONT_LOCKED, 16, y - 52, "GameFontDisableSmall")
        y = y - 80
    else
        AddGroup(fontItems, 16, y - 48, 26, function() return DialogueWheelE_Font or "friz" end, function(id)
            DialogueWheelE_Font = id
            DWE.ApplyFont()
            if DWE.BubbleCatRestyle then DWE.BubbleCatRestyle() end
        end, 5, 284)
        table.insert(DWE.presetRefreshers, refreshers[#refreshers])
        y = y - 48 - 5 * 26
    end
    AddSlider("DWESliderFont", L.FONT_SIZE, 22, y - 22, 10, 22, 1, function() return tonumber(DialogueWheelE_FontSize) or 14 end, "%d pt", function(v)
        DialogueWheelE_FontSize = v
        DWE.ApplyFont()
        if DWE.BubbleCatRestyle then DWE.BubbleCatRestyle() end
    end)
    table.insert(DWE.presetRefreshers, refreshers[#refreshers])
    AddSlider("DWESliderChoice", L.CHOICE_SIZE, 306, y - 22, 10, 24, 1, function() return DWE.ChoiceSize() end, "%d pt", function(v)
        DialogueWheelE_ChoiceSize = v
        if DWE.choiceBox:IsShown() then DWE.UpdateVisuals() end
    end)
    table.insert(DWE.presetRefreshers, refreshers[#refreshers])
    -- Affichage du texte : ecriture progressive (par defaut), tout d'un coup (chaque partie entiere ;
    -- dans les bulles, quand une voix lit, le mot lu en couleur) ou avance manuelle (comme un livre).
    AddText(L.BUBBLE_MODE, 16, y - 80, "GameFontHighlightSmall")
    AddGroup({
        { id = "type", label = L.BUBBLE_MODE_TYPE },
        { id = "page", label = L.BUBBLE_MODE_PAGE },
        { id = "manual", label = L.BUBBLE_MODE_MANUAL },
    }, 300, y - 76, 26, function()
        local m = DialogueWheelE_BubbleMode
        return (m == "page" or m == "manual") and m or "type"
    end, function(id)
        DialogueWheelE_BubbleMode = (id == "page" or id == "manual") and id or nil
        if DWE.Bubble and DWE.Bubble.RefreshHighlight then DWE.Bubble.RefreshHighlight() end
    end, 2, 190) -- (deux par colonne : "Ecriture progressive" est long, la fenetre fait 600)
    -- Points de progression au-dessus de la bulle (decoches par defaut).
    AddCheck(L.BUBBLE_PROGRESS or "Show the text's progress", 16, y - 104, function() return DialogueWheelE_BubbleProgress == true end, function(self)
        DialogueWheelE_BubbleProgress = self:GetChecked() and true or nil
    end)
    -- La roue attend la fin du texte (decochee par defaut).
    AddCheck(L.WHEEL_WAIT or "Choices appear once the NPC has finished", 16, y - 130, function() return DialogueWheelE_WheelWait == true end, function(self)
        DialogueWheelE_WheelWait = self:GetChecked() and true or nil
    end)
    -- Avance manuelle avec la voix (repliques en phrases) : revenir a une page la fait relire
    -- (cochee par defaut, comme les livres ; decochee, la voix continue ou elle en est).
    AddCheck(L.MANUAL_REREAD or "Manual advance: the voice rereads a page you go back to", 16, y - 156,
        function() return DialogueWheelE_ManualReread ~= false end, function(self)
        DialogueWheelE_ManualReread = (not self:GetChecked()) and false or nil
    end)

    ---------------------------------------------------------------- Interface
    y = y - 196
    AddSection(L.SEC_UI or "Interface", y)
    AddCheck(L.HIDE_UI, 16, y - 32, function() return DialogueWheelE_HideUI == true end, function(self)
        DialogueWheelE_HideUI = self:GetChecked() and true or false
        -- (en direct pendant une conversation : l'interface s'efface ou revient tout de suite)
        DWE.UpdateCinemaBars()
        if DWE.RefreshHideKeepBoxes then DWE.RefreshHideKeepBoxes() end
    end)
    -- Noms au-dessus des personnages caches pendant les conversations, meme sans "Cacher
    -- l'interface" (decochee par defaut ; Nearyn 07/12).
    local namesBox = AddCheck(L.HIDE_NAMES or "Hide names during conversations", 16, y - 58, function() return DialogueWheelE_HideNames == true end, function(self)
        DialogueWheelE_HideNames = self:GetChecked() and true or nil
        DWE.UpdateCinemaBars()
    end)
    -- Ce que le joueur garde visible (rien de coche par defaut : tout s'efface).
    AddText(L.HIDE_KEEP or "Keep visible:", 330, y - 36, "GameFontHighlightSmall")
    local keepBoxes = {}
    for i, g in ipairs(DWE.HIDEUI_KEEP_GROUPS) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        keepBoxes[i] = AddCheck(L["HIDE_KEEP_" .. g.id:upper()] or g.id, 330 + col * 135, y - 50 - row * 26, function()
            return type(DialogueWheelE_HideKeep) == "table" and DialogueWheelE_HideKeep[g.id] == true
        end, function(self)
            if type(DialogueWheelE_HideKeep) ~= "table" then DialogueWheelE_HideKeep = {} end
            DialogueWheelE_HideKeep[g.id] = self:GetChecked() and true or nil
            if not next(DialogueWheelE_HideKeep) then DialogueWheelE_HideKeep = nil end
            DWE.RefreshHideUI()
        end)
    end
    function DWE.RefreshHideKeepBoxes()
        local on = DialogueWheelE_HideUI == true
        -- ("Cacher l'interface" cochee cache deja les noms : la case des noms est grisee)
        if namesBox then
            if on then namesBox:Disable() else namesBox:Enable() end
            if namesBox.Text then namesBox.Text:SetTextColor(on and 0.5 or 1, on and 0.5 or 1, on and 0.5 or 1) end
        end
        for _, cb in ipairs(keepBoxes) do
            if on then cb:Enable() else cb:Disable() end
            if cb.Text then cb.Text:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5) end
        end
    end
    DWE.RefreshHideKeepBoxes()
    -- Camera de conversation (decochee par defaut) : cochee sans vue enregistree, le reglage
    -- s'ouvre ; le bouton le rouvre pour changer la vue.
    AddCheck(L.CONV_CAM or "Conversation camera", 16, y - 160, function() return DialogueWheelE_ConvCam == true end, function(self)
        local on = self:GetChecked() and true or nil
        if on == (DialogueWheelE_ConvCam == true or nil) then return end
        DialogueWheelE_ConvCam = on
        -- (pas encore de vue : celle fournie avec l'addon ; le bouton la change)
        if on and DWE.CamApplyDefault then DWE.CamApplyDefault()
        elseif not on and DWE.ConvCamRestore then DWE.ConvCamRestore() end
    end)
    local camBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    camBtn:SetPoint("TOPLEFT", 40, y - 190)
    camBtn:SetSize(220, 24)
    camBtn:SetText(L.CONV_CAM_SET or "Set the conversation view")
    camBtn:SetScript("OnClick", function() if DWE.CamSetupStart then DWE.CamSetupStart() end end)
    -- Vues du joueur : un clic passe a la suivante (elle sert tout de suite en conversation) ;
    -- "Supprimer" enleve celle affichee (pas la vue Storytale), apres confirmation.
    local viewBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    viewBtn:SetPoint("LEFT", camBtn, "RIGHT", 8, 0)
    viewBtn:SetSize(190, 24)
    local delBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    delBtn:SetPoint("LEFT", viewBtn, "RIGHT", 6, 0)
    delBtn:SetSize(90, 24)
    delBtn:SetText(L.CAM_VIEW_DEL or "Delete")
    local function ViewRefresh()
        if not DWE.CamViewLabel then return end
        if DWE.CamViewMigrate then pcall(DWE.CamViewMigrate) end
        viewBtn:SetText(string.format(L.CAM_VIEW_BTN or "View: %s", DWE.CamViewLabel(DialogueWheelE_CamViewActive)))
        if DWE.CamViewData(DialogueWheelE_CamViewActive) then delBtn:Enable() else delBtn:Disable() end
    end
    viewBtn:SetScript("OnClick", function()
        local names, cur = DWE.CamViewNames(), DialogueWheelE_CamViewActive
        local nextOne = names[1]
        for i, n in ipairs(names) do if n == cur then nextOne = names[i % #names + 1] end end
        DWE.CamViewUse(nextOne or nil)
        ViewRefresh()
    end)
    delBtn:SetScript("OnClick", function()
        local n = DialogueWheelE_CamViewActive
        if not n then return end
        DWE.Ask({ text = L.CAM_VIEW_DEL_CONFIRM or "Delete the camera view \"%s\"?", arg = DWE.CamViewLabel(n),
            onAccept = function() DWE.CamViewDelete(n); ViewRefresh() end })
    end)
    viewBtn:SetScript("OnShow", ViewRefresh)
    refreshers[#refreshers + 1] = ViewRefresh
    ViewRefresh()
    -- Bouton de la mini-carte (ouvre ces options).
    AddCheck(L.MINIMAP_BTN, 16, y - 86, function() return DialogueWheelE_MinimapHide ~= true end, function(self)
        DialogueWheelE_MinimapHide = (not self:GetChecked()) and true or nil
        if DWE.MinimapButtonRefresh then DWE.MinimapButtonRefresh() end
    end)

    ---------------------------------------------------------------- Livres et lettres
    y = y - 235
    NewPage(L.SEC_BOOKS, y)
    AddSection(L.SEC_BOOKS, y)
    -- Livres et lettres : qui les affiche, puis leur style (seulement pour Storytale).
    AddText(L.BOOKS_HDR, 16, y - 32, "GameFontNormal")
    AddText(L.BOOK_STYLE, 16, y - 54, "GameFontHighlightSmall")
    local function Tip(cb, text)
        if not (cb and text) then return end
        cb:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(text, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local bookStyleBoxes = AddGroup({
        { id = "addon", label = L.BOOK_ADDON },
        { id = "dui", label = L.BOOK_DUI },
        { id = "blizzard", label = L.BOOK_BLIZZ },
    }, 16, y - 70, 26, function() return DialogueWheelE_BookStyle or "addon" end, function(id)
        DialogueWheelE_BookStyle = id
        if DWE.RefreshBookLookOptions then DWE.RefreshBookLookOptions() end
    end, 1, 160)
    Tip(bookStyleBoxes[1], L.BOOK_ADDON_TIP)
    -- DialogueUI : seulement si l'addon DialogueUI est actif.
    local duiOn = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("DialogueUI")
    local function GreyDUI(boxes)
        if not duiOn and boxes[2] then
            boxes[2]:Disable()
            if boxes[2].Text then boxes[2].Text:SetTextColor(0.5, 0.5, 0.5) end
        end
    end
    GreyDUI(bookStyleBoxes)
    local bookLookLabel = AddText(L.BOOK_LOOK, 16, y - 102, "GameFontHighlightSmall")
    local bookLookBoxes = AddGroup({
        { id = "auto", label = L.BOOK_LOOK_AUTO },
        { id = "note", label = L.BOOK_LOOK_NOTE },
        { id = "book", label = L.BOOK_LOOK_BOOK },
    }, 16, y - 118, 26, function() return (DialogueWheelE_BookLook ~= "frame" and DialogueWheelE_BookLook) or "auto" end, function(id)
        DialogueWheelE_BookLook = id
        if DWE.bookMode and textBox:IsShown() then DWE.UpdateTextPanelVisuals() end
    end, 1, 150)
    -- Le style ne concerne que les livres affiches par Storytale : grise sinon.
    function DWE.RefreshBookLookOptions()
        local on = (DialogueWheelE_BookStyle or "addon") == "addon"
        local c = on and 1 or 0.5
        for _, cb in ipairs(bookLookBoxes) do
            if on then cb:Enable() else cb:Disable() end
            if cb.Text then cb.Text:SetTextColor(c, c, c) end
        end
        if bookLookLabel and bookLookLabel.SetTextColor then bookLookLabel:SetTextColor(c, c, c) end
    end
    DWE.RefreshBookLookOptions()
    -- Plaques gravees : leur propre reglage.
    AddText(L.PLATE_STYLE, 16, y - 156, "GameFontNormal")
    AddText(L.BOOK_STYLE, 16, y - 178, "GameFontHighlightSmall")
    local plateBoxes = AddGroup({
        { id = "addon", label = L.PLATE_ADDON },
        { id = "dui", label = L.BOOK_DUI },
        { id = "blizzard", label = L.BOOK_BLIZZ },
    }, 16, y - 194, 26, function() return DialogueWheelE_PlateStyle or "addon" end, function(id)
        DialogueWheelE_PlateStyle = (id ~= "addon") and id or nil
        if DWE.RefreshPlateLookOptions then DWE.RefreshPlateLookOptions() end
    end, 1, 160)
    Tip(plateBoxes[1], L.PLATE_ADDON_TIP)
    GreyDUI(plateBoxes)
    local plateLookLabel = AddText(L.PLATE_LOOK, 16, y - 226, "GameFontHighlightSmall")
    local plateLookBoxes = AddGroup({
        { id = "auto", label = L.BOOK_LOOK_AUTO },
        { id = "Stone", label = L.PLATE_STONE },
        { id = "Marble", label = L.PLATE_MARBLE },
        { id = "Bronze", label = L.PLATE_BRONZE },
        { id = "Silver", label = L.PLATE_SILVER },
    }, 16, y - 242, 26, function() return DialogueWheelE_PlateLook or "auto" end, function(id)
        DialogueWheelE_PlateLook = (id ~= "auto") and id or nil
        if DWE.bookMode and textBox:IsShown() then DWE.UpdateTextPanelVisuals() end
    end, 1, 110)
    Tip(plateLookBoxes[1], L.PLATE_AUTO_TIP)
    -- La matiere ne concerne que les plaques affichees par Storytale : grise sinon.
    function DWE.RefreshPlateLookOptions()
        local on = (DialogueWheelE_PlateStyle or "addon") == "addon"
        local c = on and 1 or 0.5
        for _, cb in ipairs(plateLookBoxes) do
            if on then cb:Enable() else cb:Disable() end
            if cb.Text then cb.Text:SetTextColor(c, c, c) end
        end
        if plateLookLabel and plateLookLabel.SetTextColor then plateLookLabel:SetTextColor(c, c, c) end
    end
    DWE.RefreshPlateLookOptions()
    AddCheck(L.READ_MARKS, 16, y - 272, function() return DialogueWheelE_ReadMarks ~= false end, function(self)
        if self:GetChecked() then DialogueWheelE_ReadMarks = nil else DialogueWheelE_ReadMarks = false end
    end)
    AddCheck(L.BOOK_TIP_CURSOR, 16, y - 298, function() return DialogueWheelE_BookTipCursor == true end, function(self)
        DialogueWheelE_BookTipCursor = self:GetChecked() and true or false
    end)
    local autoCheck = AddCheck(L.BOOK_AUTOSCROLL, 16, y - 324, function() return DialogueWheelE_BookAutoScroll ~= false end, function(self)
        DialogueWheelE_BookAutoScroll = self:GetChecked() and true or false
    end)
    local turnCheck = AddCheck(L.BOOK_TURN_FX, 16, y - 350, function() return DialogueWheelE_BookTurnFX ~= false end, function(self)
        DialogueWheelE_BookTurnFX = self:GetChecked() and true or false
    end)
    -- Page tournee a la main dans un livre lu par Spoken : la voix reprend a cette page.
    local voiceTurnCheck = AddCheck(L.BOOK_VOICE_TURN, 16, y - 376, function() return DialogueWheelE_BookVoiceTurn == true end, function(self)
        DialogueWheelE_BookVoiceTurn = self:GetChecked() and true or nil
    end)
    -- Livre ferme : Spoken arrete de le lire (decoche par defaut : la lecture continue).
    local stopCloseCheck = AddCheck(L.BOOK_STOP_CLOSE, 16, y - 402, function() return DialogueWheelE_BookStopOnClose == true end, function(self)
        DialogueWheelE_BookStopOnClose = self:GetChecked() and true or nil
    end)
    -- Reliure de la couleur du vrai livre du jeu (cochee par defaut) ; decochee : toujours le livre brun.
    AddCheck(L.BOOK_COLOURS or "Coloured books", 16, y - 428, function() return DialogueWheelE_BookColours ~= false end, function(self)
        DialogueWheelE_BookColours = self:GetChecked() and true or false
        if DWE.RefreshBookLeather then DWE.RefreshBookLeather() end
        if DWE.Library and DWE.Library.RefreshReader then pcall(DWE.Library.RefreshReader) end
    end)
    -- Suivre la voix et l'animation des pages : seulement quand Storytale affiche les livres ou
    -- les plaques (grisees si les deux sont laisses a Blizzard ou a DialogueUI) ; les options de
    -- la voix, en plus, seulement avec Spoken.
    local function RefreshBookExtras()
        local mine = (DialogueWheelE_BookStyle or "addon") == "addon" or (DialogueWheelE_PlateStyle or "addon") == "addon"
        local spoken = DWE.SpokenFocus and DWE.SpokenFocus.Available() and true or false
        for _, e in ipairs({ { autoCheck, true }, { turnCheck, false }, { voiceTurnCheck, true }, { stopCloseCheck, true } }) do
            local cb, needsVoice = e[1], e[2]
            local on = mine and (spoken or not needsVoice)
            local c = on and 1 or 0.5
            if cb then
                if on then cb:Enable() else cb:Disable() end
                local t = cb.Text or cb.text
                if t and t.SetTextColor then t:SetTextColor(c, c, c) end
            end
        end
    end
    do
        local ob, op = DWE.RefreshBookLookOptions, DWE.RefreshPlateLookOptions
        DWE.RefreshBookLookOptions = function(...) ob(...); RefreshBookExtras() end
        DWE.RefreshPlateLookOptions = function(...) op(...); RefreshBookExtras() end
    end
    RefreshBookExtras()

    -- Bibliotheque : l'ouvrir, la partager entre personnages, montrer tous les livres.
    local libBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    libBtn:SetSize(210, 22)
    libBtn:SetPoint("TOPLEFT", 16, y - 458)
    libBtn:SetText(L.LIB_OPEN or "Open the library")
    libBtn:SetScript("OnClick", function() if DWE.Library then DWE.Library.Open() end end)
    local sharedCheck = AddCheck(L.LIB_SHARED or "Library shared by all my characters", 16, y - 486, function() return DialogueWheelE_LibraryAll == true end, function(self)
        DialogueWheelE_LibraryAll = self:GetChecked() and true or nil
        if DWE.Library then DWE.Library.Refresh() end
    end)
    local simpleCheck = AddCheck(L.LIB_SIMPLE or "Simple library (shelves only)", 300, y - 486, function() return DialogueWheelE_LibraryStyle == "simple" end, function(self)
        DialogueWheelE_LibraryStyle = self:GetChecked() and "simple" or nil
        if DWE.Library then DWE.Library.Refresh() end
    end)
    local unlockCheck = AddCheck(L.LIB_UNLOCK or "Show every book", 16, y - 512, function() return DialogueWheelE_LibraryUnlock == true end, function(self)
        DialogueWheelE_LibraryUnlock = self:GetChecked() and true or nil
        if DWE.Library then DWE.Library.Refresh() end
    end)
    -- Fond de la piece : de plein a rien du tout (0 : ni fond ni bordure, les meubles seuls).
    local bgSlider = AddSlider("DWESliderLibBg", L.LIB_BG or "Library background", 22, y - 558, 0, 1, 0.05,
        function() return tonumber(DialogueWheelE_LibraryBg) or 0 end, "%.2f", function(v)
        DialogueWheelE_LibraryBg = (v > 0) and v or nil
        if DWE.Library and DWE.Library.ApplyBg then DWE.Library.ApplyBg() end
    end)
    -- Bibliotheque activee (par defaut) ; decochee, plus rien ne l'ouvre, et ses reglages sont
    -- grises.
    local hasSpoken = DWE.Library and DWE.Library.SpokenData() and true or false
    local function Grey(w, on)
        if not w then return end
        if on then w:Enable() else w:Disable() end
        local t = w.Text or w.text or (w.GetName and w:GetName() and _G[w:GetName() .. "Text"])
        if type(t) == "table" and t.SetTextColor then
            if on then t:SetTextColor(1, 0.82, 0) else t:SetTextColor(0.5, 0.5, 0.5) end
        end
    end
    local function LibOptionsShown()
        local on = DialogueWheelE_LibraryOff ~= true
        Grey(libBtn, on)
        Grey(sharedCheck, on)
        Grey(simpleCheck, on)
        Grey(unlockCheck, on and hasSpoken)
        if bgSlider then
            Grey(bgSlider, on)
            local txt = _G["DWESliderLibBgText"]
            if txt and txt.SetTextColor then if on then txt:SetTextColor(1, 1, 1) else txt:SetTextColor(0.5, 0.5, 0.5) end end
            for _, b in ipairs({ bgSlider.dweMinus, bgSlider.dwePlus }) do if b then if on then b:Enable() else b:Disable() end end end
        end
    end
    AddCheck(L.LIB_ENABLE or "Enable the library", 300, y - 458, function() return DialogueWheelE_LibraryOff ~= true end, function(self)
        DialogueWheelE_LibraryOff = (not self:GetChecked()) and true or nil
        LibOptionsShown()
        if DialogueWheelE_LibraryOff and DWE.Library and DWE.Library.frame then DWE.Library.frame:Hide() end
    end)
    LibOptionsShown()
    refreshers[#refreshers + 1] = LibOptionsShown

    ---------------------------------------------------------------- Placement
    y = y - 606
    NewPage(L.SEC_PLACE, y)
    AddSection(L.SEC_PLACE, y)
    local framedCb
    AddCheck(L.ATTACH_NPC, 16, y - 32, function() return DialogueWheelE_AttachNPC ~= false end, function(self)
        DialogueWheelE_AttachNPC = self:GetChecked() and true or false
        if not DialogueWheelE_AttachNPC then DWE.StopFollow() end
        -- (pointes : seulement quand elles suivent le PNJ)
        if DWE.Bubble and DWE.Bubble.SetNoTail then DWE.Bubble.SetNoTail(not DialogueWheelE_AttachNPC) end
        DWE.SetWheelNoTail(not DialogueWheelE_AttachNPC)
        -- Recochee pendant une conversation : la roue s'accroche tout de suite, sans /reload.
        if DialogueWheelE_AttachNPC and DWE.EnsureFollow then pcall(DWE.EnsureFollow) end
        if DWE.framedCbState then DWE.framedCbState() end
    end)
    -- (sous-option : les themes en cadre aussi ; grisee quand rien ne suit le PNJ)
    framedCb = AddCheck(L.FRAMED_FOLLOW or "Frames stick to the NPC", 40, y - 56, function() return DialogueWheelE_FramedFollow == true end, function(self)
        DialogueWheelE_FramedFollow = self:GetChecked() and true or nil
        if DWE.SyncAttach then pcall(DWE.SyncAttach) end
        if DWE.OnThemeChanged then pcall(DWE.OnThemeChanged) end
    end)
    DWE.framedCbState = function()
        if not framedCb then return end
        local on = DialogueWheelE_AttachNPC ~= false
        if on then framedCb:Enable() else framedCb:Disable() end
        local txt = framedCb.Text or framedCb.text
        if txt and txt.SetTextColor then if on then txt:SetTextColor(1, 0.82, 0) else txt:SetTextColor(0.5, 0.5, 0.5) end end
    end
    DWE.framedCbState()
    refreshers[#refreshers + 1] = DWE.framedCbState
    AddText(L.ATTACH_TIP, 42, y - 82, "GameFontDisableSmall")
    AddCheck(L.LOCK, 16, y - 100, function() return DWE.IsLocked() end, function(self)
        DialogueWheelE_Locked = self:GetChecked() and true or false
        DWE.ApplyLock()
    end)
    local resetBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    resetBtn:SetPoint("TOPLEFT", 300, y - 34)
    resetBtn:SetSize(240, 24)
    resetBtn:SetText(L.NPC_RESET)
    resetBtn:SetScript("OnClick", function() DWE.ResetNPCOffset() end)
    AddText(L.WHEEL_SIDE, 300, y - 72, "GameFontHighlightSmall")
    AddGroup({
        { id = "right", label = L.SIDE_RIGHT },
        { id = "left", label = L.SIDE_LEFT },
        { id = "auto", label = L.SIDE_AUTO or "Automatic" },
    }, 300, y - 88, 26, function() return (DialogueWheelE_WheelSide == "left" or DialogueWheelE_WheelSide == "auto") and DialogueWheelE_WheelSide or "right" end, function(id)
        DialogueWheelE_WheelSide = (id == "left" or id == "auto") and id or nil
        follow.flipped, DWE.wheelSideShown = nil, nil
        if DWE.CamWheelSideChanged then pcall(DWE.CamWheelSideChanged) end
        if not DialogueWheelE_Pos then DWE.RestorePosition() end
        if choiceBox:IsShown() then DWE.UpdateVisuals() end
        DWE.Repin()
    end, 1, 120)
    AddCheck(L.QUEST_AUTO_W, 16, y - 128, function() return DialogueWheelE_QuestAuto ~= false end, function(self)
        -- ("(not x) and false or nil" donnait toujours nil : la case ne se decochait jamais.)
        if self:GetChecked() then DialogueWheelE_QuestAuto = nil else DialogueWheelE_QuestAuto = false end
        -- Decochee : on part de la largeur automatique actuelle.
        if DialogueWheelE_QuestAuto == false and not tonumber(DialogueWheelE_QuestWidth) then
            DialogueWheelE_QuestWidth = DWE.AutoQuestWidth()
        end
        if choiceBox:IsShown() then DWE.UpdateVisuals() end
    end)
    AddCheck(L.SELL_COIN or "Coin on the reward worth the most at a vendor", 16, y - 156, function() return DialogueWheelE_SellCoin ~= false end, function(self)
        DialogueWheelE_SellCoin = (not self:GetChecked()) and false or nil
        if choiceBox:IsShown() then DWE.UpdateVisuals() end
    end)

    ---------------------------------------------------------------- Commandes
    y = y - 202
    local keysPage = NewPage(L.CAT_KEYS, y)
    AddSection(L.SEC_KEYS, y)
    local keysY = y - 32
    local useBlizzCb = AddCheck(L.KEY_USE_BLIZZ, 16, keysY, function() return DialogueWheelE_UseBlizzKey ~= false end, nil)
    local interactBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    interactBtn:SetPoint("TOPLEFT", 20, keysY - 30)
    interactBtn:SetSize(240, 24)
    AddCheck(L.ESC_CLOSE, 300, keysY, function() return DialogueWheelE_EscClose ~= false end, function(self)
        DialogueWheelE_EscClose = self:GetChecked() and true or false
    end)
    AddCheck(L.WHEEL_SCROLL, 300, keysY - 28, function() return DialogueWheelE_WheelScroll ~= false end, function(self)
        DialogueWheelE_WheelScroll = self:GetChecked() and true or false
        DWE.RefreshBindings()
    end)
    -- Maitre de vol en conversation (par defaut) : bulle + roue des regions et destinations.
    AddCheck(L.FLIGHT_TALK_OPT or "Flight master in conversation", 16, keysY - 70, function() return DialogueWheelE_FlightTalkOff ~= true end, function(self)
        DialogueWheelE_FlightTalkOff = (not self:GetChecked()) and true or nil
    end)
    -- Maitre de vol : numeros sur la carte, liste a cote et recherche (decoche par defaut, 1.20.3).
    AddCheck(L.FLIGHT_KEYS or "Flight master: numbers, list and search", 16, keysY - 98, function() return DialogueWheelE_FlightListOn == true and DialogueWheelE_FlightOff ~= true end, function(self)
        DialogueWheelE_FlightListOn = self:GetChecked() and true or nil
        DialogueWheelE_FlightOff = nil
    end)
    -- (duree du vol dans la liste : masquable, plus immersif sans ; 14/12)
    AddCheck(L.FLIGHT_TIME_SHOW or "Show flight times", 36, keysY - 126, function() return DialogueWheelE_FlightTimeHidden ~= true end, function(self)
        DialogueWheelE_FlightTimeHidden = (not self:GetChecked()) and true or nil
        if DWE.FlightListRefresh then pcall(DWE.FlightListRefresh) end
    end)
    -- Touches 1 a 9 : choisir directement un choix de la roue (comme DialogueUI).
    local numVisCheck
    AddCheck(L.NUMBER_KEYS or "Keys 1-9 pick a choice", 300, keysY - 56, function() return DialogueWheelE_NumberKeys ~= false end, function(self)
        -- (« (not x) and false or nil » donnait toujours nil : la case ne se decochait jamais)
        if self:GetChecked() then DialogueWheelE_NumberKeys = nil else DialogueWheelE_NumberKeys = false end
        DWE.RefreshBindings()
        for _, cb in ipairs({ numVisCheck, DWE.numBrightCheck }) do
            if cb then if self:GetChecked() then cb:Enable() else cb:Disable() end end
        end
        if choiceBox:IsShown() then DWE.UpdateVisuals() end
    end)
    -- Sous-option : numeroter les choix a l'ecran plutot que la liste entiere (cochee par defaut).
    numVisCheck = AddCheck(L.NUMBER_VISIBLE or "Number the choices on screen", 320, keysY - 82, function() return DialogueWheelE_NumberVisible ~= false end, function(self)
        -- (activee par defaut : ne change que les listes de plus de 7 choix)
        if self:GetChecked() then DialogueWheelE_NumberVisible = nil else DialogueWheelE_NumberVisible = false end
        if choiceBox:IsShown() then DWE.UpdateVisuals() end
    end)
    -- Intensite des numeros : plus sombres ou plus clairs, au gout (et a la vue) de chacun.
    local numBrightCheck = AddSlider("DWESliderNumbers", L.NUMBER_INTENSITY or "Number intensity", 330, keysY - 122, 20, 100, 5, function() return DWE.NumberIntensity() end, "%d %%", function(v)
        DialogueWheelE_NumberIntensity = v
        DialogueWheelE_NumberBright = nil
        if choiceBox:IsShown() then DWE.UpdateVisuals() end
    end)
    DWE.numBrightCheck = numBrightCheck
    if DialogueWheelE_NumberKeys == false then
        if numVisCheck then numVisCheck:Disable() end
        if numBrightCheck then numBrightCheck:Disable() end
    end
    -- (qui cherche une touche regarde ici : la touche Bulle / Spoken est dans la page Spoken)
    if L.KEY_SPOKEN_HINT then
        local hint = AddText(L.KEY_SPOKEN_HINT, 300, keysY - 168, "GameFontDisableSmall")
        if hint and hint.SetWidth then hint:SetWidth(300); hint:SetJustifyH("LEFT") end
    end

    ---------------------------------------------------------------- Manette
    y = keysY - 214
    AddSection(L.SEC_PAD, y)
    local keepCheck
    local function KeepGrey()
        if not keepCheck then return end
        local on = DWE.PadHintsOn()
        if keepCheck.Enable then if on then keepCheck:Enable() else keepCheck:Disable() end end
        keepCheck:SetAlpha(on and 1 or 0.5)
    end
    AddCheck(L.PAD_HINTS or "Show the button hints", 300, y - 32, function() return DWE.PadHintsOn() end, function(self)
        DialogueWheelE_PadHints = self:GetChecked() and true or false
        DWE.PadTextRefresh()
        if not DialogueWheelE_PadHints and DWE.padTip then DWE.padTip:Hide() end
        if DWE.SpokenQueueUI and DWE.SpokenQueueUI.Refresh then DWE.SpokenQueueUI.Refresh() end
        KeepGrey()
    end)
    -- Aides toujours affichees (le temps de s'habituer) : decoche par defaut.
    keepCheck = AddCheck(L.PAD_HINTS_KEEP or "Keep the hints on screen", 300, y - 58, function() return DialogueWheelE_PadHintsKeep == true end, function(self)
        DialogueWheelE_PadHintsKeep = self:GetChecked() and true or false
        if not DialogueWheelE_PadHintsKeep and DWE.padTip and DWE.padTip.keep then DWE.padTip:Hide() end
        if DWE.PadTipCheck then DWE.PadTipCheck() end
    end)
    KeepGrey()
    AddCheck(L.PAD_USE, 16, y - 32, function() return DialogueWheelE_GamePad ~= false end, function(self)
        DialogueWheelE_GamePad = self:GetChecked() and true or false
        DWE.RefreshBindings()
    end)
    -- Lignes d'aide empilees (icones des boutons de la manette branchee), un petit blanc entre
    -- chaque paragraphe.
    -- Chaque bloc s'accroche sous le precedent : la hauteur suit le texte (icones, retours a la
    -- ligne), quelle que soit la langue. "cursor" n'est qu'une estimation pour la page.
    local cursor, prev, prevX = 88, nil, 0
    local function Help(key)
        local fs = AddText("", 20, y - cursor, "GameFontHighlightSmall")
        fs:SetWidth(560)
        fs:SetJustifyH("LEFT")
        DWE.PadTextSet(fs, L[key] or "")
        if prev then
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 20 - prevX, -10)
        end
        prev, prevX = fs, 20
        cursor = cursor + math.max(18, math.ceil(fs:GetStringHeight() or 18)) + 10
        return fs
    end
    for _, key in ipairs({ "PAD_HELP1", "PAD_HELP2", "PAD_HELP4", "PAD_HELP3", "PAD_HELP5" }) do Help(key) end
    -- Avance manuelle : bouton "suite" (RB par defaut) et "precedent" (LB par defaut).
    local PAD_NAMES = {}
    for _, id in ipairs(DWE.PAD_MANUAL_CHOICES) do PAD_NAMES[id] = DWE.PadKeyText(id) end
    local function PadRow(label, rowY, get, set)
        local lbl = AddText(label, 20, y - rowY, "GameFontNormalSmall")
        if prev then
            lbl:ClearAllPoints()
            lbl:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 20 - prevX, -12)
        end
        local items = {}
        for i, id in ipairs(DWE.PAD_MANUAL_CHOICES) do items[i] = { id = id, label = PAD_NAMES[id] } end
        local list = AddGroup(items, 16, y - rowY - 18, 0, get, set, 1, 80)
        for i, cb in ipairs(list or {}) do
            cb:ClearAllPoints()
            cb:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", -4 + (i - 1) * 80, -4)
        end
        if list and list[1] then prev, prevX = list[1], 16 else prev, prevX = lbl, 20 end
    end
    PadRow(L.PAD_MANUAL_NEXT or "Manual advance, next part:", cursor + 2, function()
        local nx = DWE.PadManualKeys()
        return nx or "NONE"
    end, function(id) DialogueWheelE_PadNext = id; DWE.PadTextRefresh() end)
    PadRow(L.PAD_MANUAL_PREV or "Manual advance, previous part:", cursor + 52, function()
        local _, pv = DWE.PadManualKeys()
        return pv or "NONE"
    end, function(id) DialogueWheelE_PadPrev = id; DWE.PadTextRefresh() end)
    cursor = cursor + 104
    -- Bibliotheque et Share.
    Help("PAD_HELP6")
    Help("PAD_HELP7")

    ---------------------------------------------------------------- Spoken
    y = y - math.max(420, cursor + 60)
    NewPage(L.SEC_SPOKEN, y)
    AddSection(L.SEC_SPOKEN, y)
    local spokenOn = DWE.SpokenFocus and DWE.SpokenFocus.Available()
    local function Grey(w, on)
        if not w then return end
        if w.Enable then if on then w:Enable() else w:Disable() end end
        if w.SetAlpha then w:SetAlpha(on and 1 or 0.5) end
    end
    if not spokenOn then AddText(L.SPOKEN_NEEDED, 200, y - 4, "GameFontDisableSmall") end
    local spokenThemeCheck = AddCheck(L.SPOKEN_THEME, 16, y - 32, function() return DialogueWheelE_SpokenTheme == true end, function(self)
        DialogueWheelE_SpokenTheme = self:GetChecked() and true or false
        if DWE.spokenSkinShow then DWE.spokenSkinShow() end
        DWE.RefreshSpoken()
    end)
    -- Habillage : une ligne pour les voix (PNJ, livres), une pour les narrations de zone. Chacune :
    -- une case pour suivre (le theme actuel / les voix), sinon les fleches choisissent.
    local skinRows = {}
    local function SkinRow(rowY, label, followLabel, get, set, choices)
        local lbl = AddText(label, 36, rowY - 4, "GameFontHighlightSmall")
        -- (Pas de relecture automatique ici : row.Show la remet a jour sans toucher au reglage.)
        local follow = AddCheck(followLabel, 240, rowY, get() == nil, nil)
        local prev = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
        prev:SetSize(26, 22)
        prev:SetPoint("TOPLEFT", p, "TOPLEFT", 400, rowY + 2)
        prev:SetText("<")
        local nxt = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
        nxt:SetSize(26, 22)
        nxt:SetPoint("LEFT", prev, "RIGHT", 140, 0)
        nxt:SetText(">")
        local value = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        value:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        value:SetPoint("RIGHT", nxt, "LEFT", -4, 0)
        value:SetJustifyH("CENTER")
        local function Index(list, id)
            for i, c in ipairs(list) do if c.id == id then return i end end
            return 1
        end
        local row = {}
        function row.Show(fallback)
            local list = choices()
            local pick = get()
            local dressed = spokenOn and DialogueWheelE_SpokenTheme == true
            local on = dressed and pick ~= nil
            value:SetText(list[Index(list, pick or fallback())].label)
            value:SetAlpha(on and 1 or 0.5)
            Grey(prev, on); Grey(nxt, on)
            follow:SetChecked(pick == nil)
            Grey(follow, dressed)
            if lbl.SetAlpha then lbl:SetAlpha(dressed and 1 or 0.5) end
        end
        local function Step(d)
            if get() == nil then return end
            local list = choices()
            set(list[(Index(list, get()) - 1 + d) % #list + 1].id)
            if DWE.spokenSkinShow then DWE.spokenSkinShow() end
            DWE.RefreshSpoken()
        end
        prev:SetScript("OnClick", function() Step(-1) end)
        nxt:SetScript("OnClick", function() Step(1) end)
        row.follow, row.Step = follow, Step
        skinRows[#skinRows + 1] = row
        return row
    end
    local function ThemeChoices(extra)
        local list = {}
        for _, e in ipairs(extra or {}) do list[#list + 1] = e end
        for _, t in ipairs(THEME_LIST) do list[#list + 1] = { id = t.id, label = L[t.key] or t.id } end
        return list
    end
    local voiceRow = SkinRow(y - 58, L.SKIN_ROW_VOICE, L.SPOKEN_SKIN_FOLLOW,
        function() return DialogueWheelE_SpokenSkin end,
        function(v) DialogueWheelE_SpokenSkin = v end,
        function() return ThemeChoices() end)
    local function PlaceExtra()
        local extra = { { id = "paper", label = L.SKIN_PAPER or L.PLACE_PAPER } }
        if DWE.DUI_ON then extra[2] = { id = "dui", label = L.BOOK_DUI } end
        return ThemeChoices(extra)
    end
    local paperChoice = { id = "paper", label = L.SKIN_PAPER or L.PLACE_PAPER }
    local matChoices = {
        { id = "mat:Stone", label = L.PLATE_STONE }, { id = "mat:Marble", label = L.PLATE_MARBLE },
        { id = "mat:Bronze", label = L.PLATE_BRONZE }, { id = "mat:Silver", label = L.PLATE_SILVER },
    }
    local function With(first, rest)
        local list = { first }
        for _, e in ipairs(rest) do list[#list + 1] = e end
        return list
    end
    local bookRow = SkinRow(y - 84, L.SKIN_ROW_BOOK, L.SKIN_PAPER or L.PLACE_PAPER,
        function() return DialogueWheelE_BookSkin end,
        function(v) DialogueWheelE_BookSkin = v end,
        function() return ThemeChoices(With(paperChoice, matChoices)) end)
    local plateRow = SkinRow(y - 110, L.SKIN_ROW_PLATE, L.PLATE_FOLLOW,
        function() return DialogueWheelE_PlateSkin end,
        function(v) DialogueWheelE_PlateSkin = v end,
        function()
            local list = {}
            for _, e in ipairs(matChoices) do list[#list + 1] = e end
            list[#list + 1] = paperChoice
            return ThemeChoices(list)
        end)
    local function PlateDefault()
        local m = DialogueWheelE_PlateLook
        return "mat:" .. ((m and DWE.PLATES[m]) and m or "Stone")
    end
    local placeRow = SkinRow(y - 136, L.SKIN_ROW_PLACE, L.PLACE_FOLLOW,
        function()
            local v = DialogueWheelE_PlaceSkin
            if v == "dui" and not DWE.DUI_ON then return nil end
            return v
        end,
        function(v) DialogueWheelE_PlaceSkin = v end,
        PlaceExtra)
    local function VoiceTheme() return DialogueWheelE_SpokenSkin or CurrentTheme() end
    function DWE.spokenSkinShow()
        voiceRow.Show(function() return CurrentTheme() end)
        bookRow.Show(function() return "paper" end)
        plateRow.Show(PlateDefault)
        placeRow.Show(VoiceTheme)
    end
    plateRow.follow:SetScript("OnClick", function(self)
        DialogueWheelE_PlateSkin = (not self:GetChecked()) and PlateDefault() or nil
        DWE.spokenSkinShow(); DWE.RefreshSpoken()
    end)
    bookRow.follow:SetScript("OnClick", function(self)
        DialogueWheelE_BookSkin = (not self:GetChecked()) and "paper" or nil
        DWE.spokenSkinShow(); DWE.RefreshSpoken()
    end)
    voiceRow.follow:SetScript("OnClick", function(self)
        DialogueWheelE_SpokenSkin = (not self:GetChecked()) and CurrentTheme() or nil
        DWE.spokenSkinShow(); DWE.RefreshSpoken()
    end)
    placeRow.follow:SetScript("OnClick", function(self)
        DialogueWheelE_PlaceSkin = (not self:GetChecked()) and VoiceTheme() or nil
        DWE.spokenSkinShow(); DWE.RefreshSpoken()
    end)
    DWE.spokenSkinStep = voiceRow.Step
    DWE.spokenSkinShow()

    local toggleLbl, toggleBtn
    -- Bouton de bascule bulle / lecteur de Spoken, dans le coin de la roue.
    local spokenCheck = AddCheck(L.SPOKEN_BUTTON, 16, y - 170, function() return DialogueWheelE_SpokenButton == true end, function(self)
        DialogueWheelE_SpokenButton = self:GetChecked() and true or false
        DWE.RefreshBindings()
    end)
    -- Ou s'affiche la replique du PNJ : le texte de Storytale (bulle ou cadre) ou le lecteur Spoken.
    -- Meme reglage que le bouton de la roue et la touche, choisi ici sans avoir a l'afficher.
    local textInLbl = AddText(L.TEXT_IN, 36, y - 202, "GameFontHighlightSmall")
    local textInBoxes = AddGroup({
        { id = "storytale", label = L.TEXT_IN_STORYTALE },
        { id = "spoken", label = L.TEXT_IN_SPOKEN },
    }, 300, y - 198, 26, function() return DialogueWheelE_ShowText == true and "storytale" or "spoken" end, function(id)
        local want = id == "storytale"
        if (DialogueWheelE_ShowText == true) ~= want then DWE.ToggleDialogueText() end
    end, 1, 160)
    function DWE.TextInRefresh()
        local st = DialogueWheelE_ShowText == true
        textInBoxes[1]:SetChecked(st)
        textInBoxes[2]:SetChecked(not st)
    end
    for _, cb in ipairs(textInBoxes) do Grey(cb, spokenOn) end
    if textInLbl.SetAlpha then textInLbl:SetAlpha(spokenOn and 1 or 0.5) end
    toggleLbl = AddText(L.KEY_TOGGLE, 20, y - 230, "GameFontHighlightSmall")
    toggleBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    toggleBtn:SetPoint("TOPLEFT", toggleLbl, "BOTTOMLEFT", 0, -4)
    toggleBtn:SetSize(240, 24)
    -- File de lecture intelligente (decochee : Spoken gere seul sa file, sans nos regles).
    local smartCheck = AddCheck(L.SPOKEN_SMART, 16, y - 292, function() return DialogueWheelE_SpokenSmart ~= false end, function(self)
        DialogueWheelE_SpokenSmart = self:GetChecked() and true or false
    end)
    smartCheck.tooltipText = L.SPOKEN_SMART_TIP
    smartCheck:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.SPOKEN_SMART, 1, 0.82, 0)
        GameTooltip:AddLine(L.SPOKEN_SMART_TIP, 1, 1, 1, true)
        -- (L'infobulle cache l'astuce ecrite dessous : on la redit ici.)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.SPOKEN_SMART_HINT, 0.6, 0.8, 1, true)
        GameTooltip:Show()
    end)
    smartCheck:HookScript("OnLeave", function() GameTooltip:Hide() end)
    Grey(smartCheck, spokenOn)
    -- Astuce : Spoken coupe la replique a la fermeture tant que son reglage est coche.
    local smartTip = AddText(L.SPOKEN_SMART_HINT, 42, y - 316, "GameFontDisableSmall")
    if smartTip.SetWidth then smartTip:SetWidth(520); smartTip:SetJustifyH("LEFT") end
    -- Mot lu surligne dans la bulle (decoche par defaut ; il faut aussi "Highlight Words" dans Spoken).
    Grey(AddCheck(L.BUBBLE_HIGHLIGHT, 16, y - 348, function() return DialogueWheelE_BubbleHighlight == true end, function(self)
        DialogueWheelE_BubbleHighlight = self:GetChecked() and true or nil
        if DWE.Bubble and DWE.Bubble.RefreshHighlight then DWE.Bubble.RefreshHighlight() end
    end), spokenOn)
    -- (« La voix suit mes pages » et « Arreter la voix en fermant un livre » : page des livres)
    -- Illustration du lieu au-dessus de la petite fenetre de Spoken (narrations de Spoken Places).
    Grey(AddCheck(L.ZONE_ART, 16, y - 378, function() return DialogueWheelE_ZoneArt ~= false end, function(self)
        DialogueWheelE_ZoneArt = self:GetChecked() and true or false
        if DWE.ZoneArtRefresh then DWE.ZoneArtRefresh() end
    end), spokenOn)
    -- Bord de papier peint dans l'illustration (decoche : la scene seule, dans le fond du theme).
    Grey(AddCheck(L.ZONE_ART_PAPER, 36, y - 404, function() return DialogueWheelE_ZoneArtPaper == true end, function(self)
        DialogueWheelE_ZoneArtPaper = self:GetChecked() and true or nil
        if DWE.ZoneArtRefresh then DWE.ZoneArtRefresh() end
    end), spokenOn)
    Grey(spokenThemeCheck, spokenOn)
    Grey(spokenCheck, spokenOn)
    Grey(toggleBtn, spokenOn)
    if toggleLbl.SetAlpha then toggleLbl:SetAlpha(spokenOn and 1 or 0.5) end

    local function RefreshKeyButtons()
        local useBlizz = DialogueWheelE_UseBlizzKey ~= false
        useBlizzCb:SetChecked(useBlizz)
        if useBlizz then
            interactBtn:SetText(KeyLabel(DWE.GetEffectiveInteractKey()) .. L.KEY_BLIZZ_TAG)
            interactBtn:Disable()
        else
            interactBtn:SetText(L.KEY_CUSTOM .. " " .. KeyLabel(DialogueWheelE_InteractKey))
            interactBtn:Enable()
        end
        toggleBtn:SetText(KeyLabel(DialogueWheelE_ToggleKey))
    end

    useBlizzCb:SetScript("OnClick", function(self)
        DialogueWheelE_UseBlizzKey = self:GetChecked() and true or false
        RefreshKeyButtons()
        DWE.RefreshBindings()
    end)

    -- Capture de touche : la prochaine touche pressee (avec Maj/Ctrl/Alt) ; Echap = aucune.
    local function CaptureKey(btn, onKey)
        btn:SetText(L.KEY_PRESS)
        btn:EnableKeyboard(true)
        btn:SetScript("OnKeyDown", function(self, key)
            if MODIFIER_KEYS[key] then return end
            if key == "ESCAPE" then
                onKey("")
            else
                local mod = (IsShiftKeyDown() and "SHIFT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsAltKeyDown() and "ALT-" or "")
                onKey(mod .. key)
            end
            self:EnableKeyboard(false)
            self:SetScript("OnKeyDown", nil)
            RefreshKeyButtons()
            DWE.RefreshBindings()
        end)
    end
    interactBtn:SetScript("OnClick", function(self)
        CaptureKey(self, function(k) DialogueWheelE_InteractKey = k end)
    end)
    toggleBtn:SetScript("OnClick", function(self)
        CaptureKey(self, function(k) DialogueWheelE_ToggleKey = k end)
    end)
    -- HookScript et non SetScript : a la manette, le jeu affiche cette page depuis sa navigation
    -- protegee ; un script pose par SetScript la contaminait (journal taint.log du 25/11 :
    -- Storytale_Core.lua OnShow -> RefreshKeyButtons), puis le jeu bloquait les actions de la
    -- manette (SetPreferredGamepadInteractTarget, sorts, cible) jusqu'au /reload.
    panel:HookScript("OnShow", function()
        RefreshKeyButtons()
        RefreshTiles()
    end)
    RefreshKeyButtons()

    ---------------------------------------------------------------- Profils
    -- Une ligne par action, avec une liste deroulante du jeu (souris et manette). Changer de
    -- profil, copier ou supprimer demande confirmation ; le profil des nouveaux personnages
    -- change tout de suite.
    local py = y - 512
    local profilesPage = NewPage(L.SEC_PROFILES, py)
    AddSection(L.SEC_PROFILES, py)
    local rows = {}
    -- Liste a nous (pas les menus deroulants du jeu : ils derangeaient la navigation manette du
    -- jeu, "action bloquee"). Un bouton montre le choix ; un clic ouvre juste dessous une liste
    -- de boutons, a la souris comme a la manette.
    local openList
    local function CloseList()
        if openList then openList:Hide(); openList = nil end
    end
    local function PRow(label, rowY, list, current, apply)
        AddText(label, 36, rowY - 4, "GameFontNormal")
        local dd = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
        dd:SetSize(240, 24)
        dd:SetPoint("TOPLEFT", p, "TOPLEFT", 300, rowY + 2)
        local arrow = dd:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        arrow:SetPoint("RIGHT", -8, 0)
        arrow:SetText("v")
        local box = CreateFrame("Frame", nil, p, "BackdropTemplate")
        box:SetFrameStrata("DIALOG")
        box:SetPoint("TOPLEFT", dd, "BOTTOMLEFT", 0, -2)
        box:SetWidth(240)
        if box.SetBackdrop then
            box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
                insets = { left = 3, right = 3, top = 3, bottom = 3 } })
            box:SetBackdropColor(0.05, 0.05, 0.07, 0.96)
            box:SetBackdropBorderColor(0.8, 0.65, 0.3, 1)
        end
        box:Hide()
        box.items = {}
        local r = { dd = dd, list = list, current = current, box = box }
        local function Fill()
            local l = list()
            local cur = current and current()
            for i, n in ipairs(l) do
                local it = box.items[i]
                if not it then
                    it = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
                    it:SetSize(228, 22)
                    it:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -6 - (i - 1) * 24)
                    box.items[i] = it
                end
                it:SetText((n == cur and "> " or "") .. DWE.ProfileLabel(n))
                it:SetScript("OnClick", function() CloseList(); apply(n) end)
                it:Show()
            end
            for i = #l + 1, #box.items do box.items[i]:Hide() end
            box:SetHeight(12 + #l * 24)
        end
        dd:SetScript("OnClick", function()
            if box:IsShown() then CloseList() return end
            CloseList()
            if #list() == 0 then return end
            Fill()
            box:Show()
            openList = box
            -- (La navigation manette du jeu relit la page quand un cadre y est cree.)
            local nudge = CreateFrame("Frame", nil, box)
            nudge:Hide()
        end)
        rows[#rows + 1] = r
        return r
    end
    profilesPage:HookScript("OnHide", CloseList)
    local function Others(withDefault)
        local l = {}
        for _, n in ipairs(DWE.ProfileList()) do
            if n ~= DWE.profile and (withDefault or n ~= "Default") then l[#l + 1] = n end
        end
        return l
    end
    PRow(L.PROFILE_CUR, py - 36, function() return DWE.ProfileList() end,
        function() return DWE.profile end, function(n) DWE.AskProfile("switch", n) end)
    PRow(L.PROFILE_COPY_FROM, py - 68, function() return Others(true) end,
        nil, function(n) DWE.AskProfile("copyfrom", n) end)
    PRow(L.PROFILE_DEL_ROW, py - 100, function() return Others(false) end,
        nil, function(n) DWE.AskProfile("delete", n) end)
    local newBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    newBtn:SetSize(200, 24)
    newBtn:SetPoint("TOPLEFT", p, "TOPLEFT", 36, py - 130)
    newBtn:SetText(L.PROFILE_NEW_BTN)
    newBtn:SetScript("OnClick", function() DWE.AskProfile("new") end)
    local resetBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    resetBtn:SetSize(200, 24)
    resetBtn:SetPoint("LEFT", newBtn, "RIGHT", 12, 0)
    resetBtn:SetText(L.RESET_ALL)
    resetBtn:SetScript("OnClick", function() DWE.AskResetAll() end)
    PRow(L.PROFILE_FOR_NEW, py - 164, function() return DWE.ProfileList() end,
        function() return DWE.ProfileNewCharName() end, function(n)
            DWE.ProfileSetForNew(n)
            if DWE.RefreshProfilesUI then DWE.RefreshProfilesUI() end
        end)
    local function RefreshProfiles()
        if not DWE.ProfileList then return end
        for _, r in ipairs(rows) do
            local cur = r.current and r.current()
            r.dd:SetText(cur and DWE.ProfileLabel(cur) or "")
            r.dd:SetEnabled(#r.list() > 0)
        end
    end
    DWE.RefreshProfilesUI = RefreshProfiles
    do
        local hint = AddText(L.PROFILE_HINT, 36, py - 200, "GameFontDisableSmall")
        if hint and hint.SetWidth then hint:SetWidth(560); hint:SetJustifyH("LEFT") end
    end
    profilesPage:HookScript("OnShow", function() RefreshProfiles() end)
    RefreshProfiles()
    pages[#pages].child:SetHeight((py - 12) - (py - 210) + 30)
    keysPage:HookScript("OnShow", function() RefreshKeyButtons() end)
    -- Ce que les reglages ne relisent pas d'eux-memes : vignettes de themes, touches, habillages.
    function DWE.RefreshOptionsExtra()
        pcall(RefreshTiles)
        pcall(RefreshKeyButtons)
        if DWE.spokenSkinShow then pcall(DWE.spokenSkinShow) end
    end

    ---------------------------------------------------------------- Recherche
    -- Une barre en haut du panneau (hors du defilement) : chaque frappe amene la vue sur la
    -- premiere option dont le nom (ou l'aide) contient le texte, et l'eclaire un instant.
    -- Entree passe a la suivante. Majuscules et accents ne comptent pas.
    local counts, boxes = {}, {}
    local function MakeSearch(host, gname)
        local okT, search = pcall(CreateFrame, "EditBox", gname, host, "SearchBoxTemplate")
        if not okT or not search then search = CreateFrame("EditBox", gname, host, "InputBoxTemplate") end
        search:SetSize(260, 20)
        search:SetPoint("TOPRIGHT", host, "TOPRIGHT", -170, -8)
        search:SetAutoFocus(false)
        if type(search.Instructions) == "table" then
            search.Instructions:SetText(L.OPT_SEARCH)
        else -- sans le modele de recherche du jeu : un texte d'invite a nous
            local hint = search:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
            hint:SetPoint("LEFT", 6, 0)
            hint:SetText(L.OPT_SEARCH)
            local function Hint(self) hint:SetShown(self:GetText() == "" and not self:HasFocus()) end
            search:HookScript("OnEditFocusGained", function() hint:Hide() end)
            search:HookScript("OnEditFocusLost", Hint)
            search:HookScript("OnTextChanged", Hint)
        end
        local c = host:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        c:SetPoint("RIGHT", search, "LEFT", -10, 0)
        counts[#counts + 1] = c
        boxes[#boxes + 1] = search
        return search
    end
    for k, pg in ipairs(pages) do pg.search = MakeSearch(pg.panel, k == 1 and "DialogueWheelEOptionsSearch" or nil) end
    -- "Par defaut" en haut de chaque page : remet les reglages de cette page seulement.
    local PAGE_VARS = {
        { "Theme", "Font", "FontSize", "Opacity", "ThemeFrames", "WheelTheme", "WheelShade", "HideUI", "HideNames", "HideKeep", "ChoiceSize", "MinimapHide", "BubbleMode", "BubbleProgress", "WheelWait", "ConvCam" }, -- (la vue enregistree reste : voir "Vue par defaut" dans le reglage) -- (position du bouton gardee : "MinimapAngle" n'est jamais remis par defaut)
        { "BookStyle", "BookLook", "PlateStyle", "PlateLook", "ReadMarks", "BookTipCursor", "BookAutoScroll", "BookTurnFX",
            "BookVoiceTurn", "BookStopOnClose", "BookColours", "BookPos", "BookScale", "NoteScale", "RoundScale", "RoundPos",
            "LibraryAll", "LibraryUnlock", "LibraryStyle", "LibraryBg", "LibraryOff" },
        { "AttachNPC", "Locked", "WheelSide", "FramedFollow", "QuestAuto", "QuestWidth", "SellCoin", "NPCOffset", "Pos", "TextPos", "WheelWidth", "TextW", "TextH", "BubbleWidth" },
        { "UseBlizzKey", "InteractKey", "ToggleKey", "EscClose", "WheelScroll", "NumberKeys", "NumberVisible", "NumberBright", "NumberIntensity", "GamePad", "PadTips", "PadFreeLook", "FlightOff", "FlightSort" },
        { "SpokenTheme", "SpokenSkin", "BookSkin", "PlateSkin", "PlaceSkin", "SpokenButton", "ShowText", "SpokenSmart", "BubbleHighlight",
            "ZoneArt", "ZoneArtPaper" },
    }
    for k, pg in ipairs(pages) do
        if PAGE_VARS[k] then
            pg.vars = PAGE_VARS[k]
            local b = CreateFrame("Button", nil, pg.panel, "UIPanelButtonTemplate")
            b:SetSize(130, 22)
            b:SetPoint("TOPRIGHT", pg.panel, "TOPRIGHT", -24, -7)
            b:SetText(L.DEFAULTS_BTN)
            b:SetScript("OnClick", function() DWE.AskResetPage(pg.panel.name ~= "Storytale" and pg.panel.name or L.SEC_THEME, pg.vars) end)
            pg.defaults = b
            if k == 1 then
                -- Page principale : tout remettre d'un coup (le profil en cours, toutes les pages).
                local all = CreateFrame("Button", nil, pg.panel, "UIPanelButtonTemplate")
                all:SetSize(130, 22)
                all:SetPoint("RIGHT", b, "LEFT", -6, 0)
                all:SetText(L.DEFAULTS_ALL_BTN)
                all:SetScript("OnClick", function() DWE.AskResetAll() end)
                pg.defaultsAll = all
                if pg.search then
                    pg.search:ClearAllPoints()
                    pg.search:SetPoint("TOPRIGHT", pg.panel, "TOPRIGHT", -306, -8)
                end
            end
        end
    end
    -- Texte du compteur, sur toutes les pages.
    local count = { SetText = function(_, t) for _, c in ipairs(counts) do c:SetText(t) end end }
    local glow, glowPage
    local fader = CreateFrame("Frame", "DialogueWheelEOptionsSearchGlow", panel)
    fader:Hide()
    fader:SetScript("OnUpdate", function(self, el)
        self.t = (self.t or 0) + el
        if self.t > 2 then if glow then glow:Hide() end; self:Hide()
        elseif self.t > 1.2 and glow then glow:SetAlpha((2 - self.t) / 0.8) end
    end)
    local function GlowOn(pg)
        if glow and glowPage ~= pg then glow:Hide() end
        pg.glow = pg.glow or pg.child:CreateTexture(nil, "BACKGROUND")
        pg.glow:SetColorTexture(1, 0.82, 0, 0.22)
        glow, glowPage = pg.glow, pg
        return glow
    end
    local FOLD = { ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["á"] = "a", ["é"] = "e", ["è"] = "e", ["ê"] = "e",
        ["ë"] = "e", ["î"] = "i", ["ï"] = "i", ["í"] = "i", ["ô"] = "o", ["ö"] = "o", ["ó"] = "o", ["ù"] = "u",
        ["û"] = "u", ["ü"] = "u", ["ú"] = "u", ["ç"] = "c", ["ñ"] = "n", ["ß"] = "ss",
        ["À"] = "a", ["Â"] = "a", ["Ä"] = "a", ["Á"] = "a", ["É"] = "e", ["È"] = "e", ["Ê"] = "e",
        ["Ë"] = "e", ["Î"] = "i", ["Ï"] = "i", ["Í"] = "i", ["Ô"] = "o", ["Ö"] = "o", ["Ó"] = "o",
        ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u", ["Ú"] = "u", ["Ç"] = "c", ["Ñ"] = "n" }
    local function Fold(t)
        t = tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
        t = t:gsub("\195[\128-\191]", function(c) return FOLD[c] or c end)
        return t
    end
    -- Tout ce qui porte un nom dans le panneau : textes, cases, boutons, curseurs, et l'aide des cases.
    local function Entries()
        local list = {}
        local function Add(fs, extra)
            if not (fs and fs.GetText) then return end
            local txt = fs:GetText()
            if (type(txt) == "string" and txt ~= "") or extra then
                list[#list + 1] = { fs = fs, text = Fold((txt or "") .. " " .. (extra or "")) }
            end
        end
        local function Walk(f)
            for _, r in ipairs({ f:GetRegions() }) do
                if r.GetObjectType and r:GetObjectType() == "FontString" then Add(r, f.tooltipText) end
            end
            for _, c in ipairs({ f:GetChildren() }) do Walk(c) end
        end
        for k, pg in ipairs(pages) do
            local from = #list
            Walk(pg.child)
            for n = from + 1, #list do list[n].page, list[n].pageN = pg, k end
        end
        return list
    end
    local found, at = {}, 0
    local Place
    local function Show(i)
        local e = found[i]
        if not e then return end
        count:SetText(i .. " / " .. #found)
        -- Option d'une autre categorie : on ouvre sa page, puis on y va (une fois affichee).
        local pg = e.page or pages[1]
        -- On ecrivait dans la barre de recherche : en changeant de page, elle se cachait avec sa
        -- page et perdait la saisie ; les touches suivantes allaient au jeu (fenetres ouvertes...).
        -- La barre de la nouvelle page (meme texte) reprend la saisie, curseur a la fin (Nearyn 15/12).
        local typing = false
        for _, b in ipairs(boxes) do if b.HasFocus and b:HasFocus() then typing = true end end
        local function Refocus()
            local sb = pg.search
            if not (typing and sb and sb.SetFocus and sb:IsVisible()) then return end
            if sb.HasFocus and sb:HasFocus() then return end
            pcall(sb.SetFocus, sb)
            if sb.SetCursorPosition then pcall(sb.SetCursorPosition, sb, #(sb:GetText() or "")) end
        end
        -- Fenetre d'options de Storytale : on passe a l'onglet de la page.
        local win = DWE.Native and DWE.Native.window
        if not pg.panel:IsVisible() and win and win:IsShown() and win.ShowPage then
            for k, page in ipairs(pages) do if page == pg then win.ShowPage(k) end end
            Refocus()
            if C_Timer and C_Timer.After then
                C_Timer.After(0.05, function() Refocus(); Place(e) end)
                return
            end
        elseif not pg.panel:IsVisible() and pg.cat and Settings and Settings.OpenToCategory then
            local id = pg.cat.GetID and pg.cat:GetID() or pg.cat.ID
            pcall(Settings.OpenToCategory, id)
            Refocus()
            if C_Timer and C_Timer.After then
                C_Timer.After(0.05, function() Refocus(); Place(e) end)
                return
            end
        end
        Place(e)
    end
    Place = function(e)
        local pg = e.page or pages[1]
        local p, scroll = pg.child, pg.scroll
        local glow = GlowOn(pg)
        local top, pTop = e.fs:GetTop(), p:GetTop()
        if top and pTop then
            local range = scroll:GetVerticalScrollRange() or 0
            local want = math.max(0, math.min(range, pTop - top - 60))
            scroll:SetVerticalScroll(want)
            -- Ajustee a l'option trouvee : sa case ou son bouton compris, jusqu'au bout de son texte.
            glow:ClearAllPoints()
            local owner = e.fs:GetParent()
            local isBox = owner and owner.GetObjectType and owner ~= p and owner ~= pg.content
                and (owner:GetObjectType() == "CheckButton" or owner:GetObjectType() == "Button")
            local pLeft = p:GetLeft() or 0
            local left = (isBox and owner:GetLeft()) or e.fs:GetLeft() or (pLeft + 8)
            local right = (e.fs:GetLeft() or left) + math.min(e.fs:GetStringWidth() or 0, e.fs:GetWidth() or 9999)
            if isBox and owner:GetRight() then right = math.max(right, owner:GetRight()) end
            glow:SetPoint("TOPLEFT", p, "TOPLEFT", left - pLeft - 6, top - pTop + 6)
            glow:SetWidth(math.max(20, right - left + 12))
            glow:SetHeight((e.fs:GetHeight() or 14) + 12)
            glow:SetAlpha(1); glow:Show()
            fader.t = 0; fader:Show()
        end
    end
    function DWE.OptionsSearch(text, nextOne)
        local q = Fold(text):gsub("^%s+", ""):gsub("%s+$", "")
        if q == "" then
            found, at = {}, 0
            count:SetText("")
            if glow then glow:Hide() end
            return 0
        end
        if not nextOne then
            found, at = {}, 0
            for _, e in ipairs(Entries()) do
                if e.text:find(q, 1, true) then found[#found + 1] = e end
            end
            -- De haut en bas, dans l'ordre du panneau.
            table.sort(found, function(a, b)
                if a.pageN ~= b.pageN then return (a.pageN or 0) < (b.pageN or 0) end
                return (a.fs:GetTop() or 0) > (b.fs:GetTop() or 0)
            end)
        end
        if #found == 0 then
            count:SetText(L.OPT_SEARCH_NONE)
            if glow then glow:Hide() end
            return 0
        end
        at = (nextOne and at or 0) % #found + 1
        Show(at)
        return #found, at
    end
    for _, search in ipairs(boxes) do
        search:HookScript("OnTextChanged", function(self, user)
            if not user then return end
            -- Meme recherche dans la barre de chaque page.
            for _, o in ipairs(boxes) do if o ~= self then o:SetText(self:GetText()) end end
            DWE.OptionsSearch(self:GetText())
        end)
        search:SetScript("OnEnterPressed", function(self) DWE.OptionsSearch(self:GetText(), true) end)
        search:SetScript("OnEscapePressed", function(self)
            for _, o in ipairs(boxes) do o:SetText("") end
            self:ClearFocus(); DWE.OptionsSearch("")
        end)
    end

    -- Manette : la navigation du jeu ne relit le contenu d'une fenetre que quand un cadre y est
    -- cree. Notre page est construite une fois pour toutes, avant d'etre posee dans les options :
    -- a chaque affichage, un petit cadre vide y est cree pour qu'elle trouve nos reglages.
    local function Nudge(self)
        if not (C_Timer and C_Timer.After) then return end
        -- (Plusieurs fois : la page n'est pas toujours deja en place a la premiere.)
        for _, t in ipairs({ 0, 0.2, 0.6 }) do
            C_Timer.After(t, function()
                if self:IsVisible() then
                    local nudge = CreateFrame("Frame", nil, self)
                    nudge:Hide()
                    DWE.OptionsPadRows()
                end
            end)
        end
    end
    -- Page qui tient entiere dans la fenetre : pas de barre de defilement, et jamais decalee
    -- (sinon la molette ou la manette la faisaient sortir de la vue, page vide).
    -- Hauteur reelle d'une page : du haut de sa zone au bas de son dernier element affiche
    -- (et pas l'ecart prevu jusqu'a la section suivante).
    local function ContentHeight(pg)
        local top = pg.child:GetTop()
        if not top then return nil end
        local low
        local function Scan(fr)
            for _, r in ipairs({ fr:GetRegions() }) do
                local ok, vis = pcall(r.IsShown, r)
                local b = ok and vis and r:GetBottom()
                if b and (not low or b < low) then low = b end
            end
            for _, c in ipairs({ fr:GetChildren() }) do
                local ok, vis = pcall(c.IsShown, c)
                local b = ok and vis and c:GetBottom()
                if b and (not low or b < low) then low = b end
            end
        end
        Scan(pg.content or pg.child)
        if not low then return nil end
        return math.ceil(top - low + 16)
    end
    local function FitScroll(pg)
        local sc = pg.scroll
        if pg.content then
            local okM, h = pcall(ContentHeight, pg)
            if okM and h and h > 20 then pg.child:SetHeight(h) end
        end
        -- (le jeu recalcule la plage : le curseur de la barre arrive tout en bas a la derniere
        -- option, au lieu de s'arreter en chemin)
        if sc.UpdateScrollChildRect then pcall(sc.UpdateScrollChildRect, sc) end
        do
            local okC2, ch = pcall(pg.child.GetHeight, pg.child)
            local okV2, vh = pcall(sc.GetHeight, sc)
            local bar2 = sc.ScrollBar or (sc.GetName and sc:GetName() and _G[sc:GetName() .. "ScrollBar"])
            if okC2 and okV2 and ch and vh and type(bar2) == "table" and bar2.SetMinMaxValues then
                pcall(bar2.SetMinMaxValues, bar2, 0, math.max(0, ch - vh))
            end
        end
        local okH, viewH = pcall(sc.GetHeight, sc)
        local okC, childH = pcall(pg.child.GetHeight, pg.child)
        if not (okH and okC and viewH and childH) then return end
        local fits = childH <= viewH + 1
        local bar = sc.ScrollBar or (sc.GetName and sc:GetName() and _G[sc:GetName() .. "ScrollBar"])
        if type(bar) == "table" and bar.SetShown then bar:SetShown(not fits) end
        if fits then
            sc:SetVerticalScroll(0)
            sc:EnableMouseWheel(false)
        else
            sc:EnableMouseWheel(true)
        end
    end
    DWE.FitOptionPage = function(pg)
        FitScroll(pg)
        if C_Timer and C_Timer.After then C_Timer.After(0, function() FitScroll(pg) end) end
    end
    for _, pg in ipairs(pages) do
        pg.panel:HookScript("OnShow", Nudge)
        pg.panel:HookScript("OnShow", function()
            FitScroll(pg)
            if C_Timer and C_Timer.After then C_Timer.After(0, function() FitScroll(pg) end) end
        end)
        pg.scroll:HookScript("OnVerticalScroll", function(self)
            local okC, childH = pcall(pg.child.GetHeight, pg.child)
            local okH, viewH = pcall(self.GetHeight, self)
            -- (jamais au-dela du bas du contenu, meme si le jeu compte une plage plus grande)
            if okC and okH and childH and viewH then
                local maxV = math.max(0, childH - viewH)
                if (self:GetVerticalScroll() or 0) > maxV + 0.5 then self:SetVerticalScroll(maxV) end
                local bar3 = self.ScrollBar or (self.GetName and self:GetName() and _G[self:GetName() .. "ScrollBar"])
                if type(bar3) == "table" and bar3.SetMinMaxValues and bar3.GetMinMaxValues then
                    local _, mx = bar3:GetMinMaxValues()
                    if mx and math.abs(mx - maxV) > 0.5 then pcall(bar3.SetMinMaxValues, bar3, 0, maxV) end
                end
            end
        end)
    end

    -- Options dans leur propre fenetre (Options_Native.lua) : le menu du jeu n'a plus qu'une page
    -- qui l'ouvre (pas de doublon, et plus aucun reglage de Storytale dans le panneau du jeu, dont
    -- la manette se bloquait).
    -- Page faite de lignes du jeu (comme celles de Spoken) : son bouton se choisit a la manette,
    -- ce qu'une page dessinee par l'addon ne permet pas. Aucun reglage dedans : juste le bouton.
    local makeBtn = rawget(_G, "CreateSettingsButtonInitializer")
    local makeHdr = rawget(_G, "CreateSettingsListSectionHeaderInitializer")
    if DWE.NATIVE_OPTIONS and Settings and Settings.RegisterVerticalLayoutCategory and makeBtn then
        local cat, layout = Settings.RegisterVerticalLayoutCategory("Storytale")
        if makeHdr then pcall(function() layout:AddInitializer(makeHdr(L.OPT_LAUNCH_TEXT or "")) end) end
        pcall(function()
            layout:AddInitializer(makeBtn(L.OPT_WINDOW_OPEN or "Storytale", L.OPT_WINDOW_OPEN or "Storytale",
                function() if DWE.OpenOptionsWindow then DWE.OpenOptionsWindow() end end, L.OPT_LAUNCH_HOW, true))
        end)
        Settings.RegisterAddOnCategory(cat)
        DWE.optionsCategory = cat
    elseif Settings and Settings.RegisterCanvasLayoutCategory then
        local cat = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(cat)
        DWE.optionsCategory = cat
        pages[1].cat = cat
        if Settings.RegisterCanvasLayoutSubcategory then
            for k = 2, #pages do
                local okS, sub = pcall(Settings.RegisterCanvasLayoutSubcategory, cat, pages[k].panel, pages[k].panel.name)
                if okS then pages[k].cat = sub end
            end
        end
        -- Pages en lignes natives (refonte page par page, voir Options_Native.lua).
        -- (Cachees dans les versions publiees tant que la refonte n'est pas finie.)
        -- Sous-pages toujours depliees dans la liste du jeu : a la manette, le petit "+" a cote du
        -- nom est difficile (voire impossible) a atteindre.
        if type(cat.SetExpanded) == "function" then pcall(cat.SetExpanded, cat, true) else cat.expanded = true end
    end
end

-- Scripts qui tournent en continu : surveilles (voir DWE.Guard).
-- (Pas de variable ici : le fichier est deja a la limite de 200 variables locales.)
DWE.GuardScripts(cineBars, "cine")
DWE.GuardScripts(follower, "follow")
DWE.GuardScripts(scrollAnim, "scroll")
DWE.GuardScripts(scrollThumb, "thumb")
DWE.GuardScripts(listDriver, "list")
DWE.GuardScripts(DWE.bookFlip, "flip")
DWE.GuardScripts(DWE.ribbonBar, "ribbon")

DWE.GPS_MARGIN_RELEVE = 0.3 -- (PNJ dont la place n'est que relevee, sans visee precise)
DWE.GPS_PLACE_ERR = 2 -- (metres : erreur possible sur la place du PNJ, voir DWE.NPCScreenX)
DWE.GPS_MARGIN = 0.15 -- erreur possible de l'estimation (fraction de la demi-largeur de l'ecran)
-- GPS 3D seulement avec le cote "Automatique" : la roue et la bulle changent alors de cote ou
-- quittent le PNJ pour rester a l'ecran. A droite ou a gauche, elles restent ou on les a mises
-- (Nearyn 07/12 : elles partaient dans tous les sens).
function DWE.GpsActive() return DWE.gpsOn and DialogueWheelE_WheelSide == "auto" end
DWE.gpsOn = true -- GPS 3D (05/12 : direction de la camera reconstituee, voir HeightCam.lua)
-- Couche d'affichage de la roue, de la bulle et du texte. En conversation, elles passent SOUS
-- les fenetres du jeu et des addons (fiche du personnage, sacs, cabine d'essayage...) :
-- couche "LOW", comme un element du monde (demande de Nearyn, 05/12, apres la cabine d'essayage
-- de Meta1337 et un sac d'addon recouverts par la roue). En lecture d'un livre, elles restent
-- devant (couche "DIALOG"), comme avant.
-- Mais toujours sous la couche "LOW", la roue passait aussi sous les barres d'action (vu par Nearyn
-- le 05/12, camera proche). Donc : devant (couche "DIALOG") comme avant, et sous les fenetres
-- seulement quand une fenetre est ouverte (fiche du personnage, sac, cabine...).
DWE.CONV_STRATA, DWE.UNDER_STRATA, DWE.BOOK_STRATA = "DIALOG", "LOW", "DIALOG"
-- Fenetre ouverte = enfant de UIParent affiche, visible, qui prend la souris, d'une couche de
-- fenetre (MEDIUM a FULLSCREEN_DIALOG), et qui est un panneau du jeu, une fenetre "toplevel" ou
-- deplacable. Les fenetres cachees par Storytale et les elements du HUD connus sont exclus.
local WINDOW_STRATA = { MEDIUM = true, HIGH = true, DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true }
local NOT_WINDOWS = { "^ChatFrame", "^GeneralDockManager", "^PlayerFrame$", "^TargetFrame", "^PartyMemberFrame",
    "^FocusFrame", "^PetFrame", "^Minimap", "^MainMenuBar", "^MultiBar", "^Buff", "^TemporaryEnchant",
    "^GossipFrame$", "^QuestFrame$", "^ItemTextFrame$", "^GuildRegistrarFrame$", "^DWE", "^DialogueWheelE",
    "^Storytale", "^TomTom", "^GameTooltip", "^ItemRefTooltip", "^WorldMapFrame$",
    -- (Blessings Upon You : un cadre d'aide du HUD, pas une fenetre ; compte comme fenetre, il
    -- faisait passer la roue et la bulle sous le portrait du joueur cible, 06/12)
    "^BlessingsUponYou" }
function DWE.OpenWindows()
    local out = {}
    if not (UIParent and UIParent.GetChildren) then return out end
    local mine = { [DWE.choiceBox or 0] = true, [DWE.textBox or 0] = true, [DWE.bubble or 0] = true,
        [DWE.padCatcher or 0] = true }
    local panels = rawget(_G, "UIPanelWindows")
    local sec = rawget(_G, "issecretvalue")
    for _, f in ipairs({ UIParent:GetChildren() }) do
        local ok, isWin, name = pcall(function()
            if mine[f] or (f.IsForbidden and f:IsForbidden()) or not f:IsVisible() then return false end
            local n = f:GetName()
            if sec and sec(n) then n = nil end
            if n then for _, pat in ipairs(NOT_WINDOWS) do if n:find(pat) then return false end end end
            if not WINDOW_STRATA[f:GetFrameStrata()] then return false end
            local a = f:GetEffectiveAlpha()
            if (sec and sec(a)) or (a or 1) < 0.1 then return false end
            local panel = n and type(panels) == "table" and panels[n] ~= nil
            -- Fenetre qui ne prend pas la souris elle-meme mais par ses elements (fiche du
            -- personnage de Forever : CharacterFrame souris=false, son modele oui ; vu le 06/12).
            if not panel and not f:IsMouseEnabled() then
                local any = false
                for _, c in ipairs({ f:GetChildren() }) do
                    if c:IsVisible() and c:IsMouseEnabled() then any = true break end
                end
                if not any then return false end
            end
            if not (panel or f:IsToplevel() or f:IsMovable()) then return false end
            -- Petits blocs du HUD deplacables (ex. les coordonnees de TomTom, vues le 05/12) : une
            -- fenetre fait au moins 150 x 100.
            if not panel then
                local w, h = f:GetWidth(), f:GetHeight()
                if (sec and (sec(w) or sec(h))) or (w or 0) < 150 or (h or 0) < 100 then return false end
            end
            return true, n
        end)
        if ok and isWin then out[#out + 1] = name or tostring(f) end
    end
    return out
end
function DWE.ConvStrata()
    if DWE.bookMode then return DWE.BOOK_STRATA end
    return DWE.windowOpen and DWE.UNDER_STRATA or DWE.CONV_STRATA
end
-- Verification quatre fois par seconde, seulement pendant une conversation.
do
    local w = CreateFrame("Frame")
    w:SetScript("OnUpdate", function(self, el)
        self.t = (self.t or 0) + el
        if self.t < 0.25 then return end
        self.t = 0
        local busy = (DWE.choiceBox and DWE.choiceBox:IsShown()) or (DWE.bubble and DWE.bubble:IsShown())
        local open = busy and not DWE.bookMode and #DWE.OpenWindows() > 0 or false
        if open ~= (DWE.windowOpen or false) then
            DWE.windowOpen = open
            if DWE.ApplyConvStrata then DWE.ApplyConvStrata() end
        end
    end)
end
function DWE.ApplyConvStrata()
    local st = DWE.ConvStrata()
    for _, f in ipairs({ DWE.choiceBox, DWE.textBox, DWE.spokenToggleBtn }) do
        if f and f.SetFrameStrata and f:GetFrameStrata() ~= st then f:SetFrameStrata(st) end
    end
    local b = DWE.bubble
    if b and not DWE.catSaying and b:GetFrameStrata() ~= st then b:SetFrameStrata(st) end
end
-- (05/12) Garder la roue a l'ecran en mesurant sa place est impossible quand elle suit le PNJ :
-- accrochee a sa plaque, le jeu refuse de la mesurer ("Can't measure restricted regions"), et
-- son maintien a l'ecran ne s'applique pas. Contournement : la roue a une place fixe (option
-- "La roue et la bulle suivent le PNJ" decochee).
