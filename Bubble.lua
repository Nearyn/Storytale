-- Storytale - Bubble.lua
-- Themes "Bulle de dialogue" et "Bulle fantasy" : au lieu du popup, une bulle au-dessus de la
-- tete du PNJ. Le texte apparait lettre apres lettre, en fondu (comme le texte des quetes du
-- jeu). Un texte long est decoupe en morceaux affiches l'un apres l'autre.
-- Si Spoken lit ce texte a voix haute, l'ecriture suit la voix (meme rythme).
-- Clic gauche : finir le morceau / passer au suivant. Clic droit maintenu : deplacer.
-- Poignee du coin : changer la largeur.

local ADDON_PATH = "Interface\\AddOns\\Storytale\\"
local DEFAULT_WIDTH = 300      -- largeur max par defaut
local SEGMENT_MAX = 150        -- longueur max d'un morceau (en octets)
local TYPE_SPEED = 20          -- vitesse d'ecriture sans voix, en lettres par seconde
-- Sans voix reconnue (meme avec Spoken installe) : meme vitesse que sans Spoken.
local SPOKEN_PACE = TYPE_SPEED
DWE.fadeWiggle = false -- (essai du 25/11, inutile depuis l'ecriture sans le fondu du jeu)
local FADE_LETTERS = 10        -- nombre de lettres en cours d'apparition (fondu)

-- Lettres 1..n nettes, les FADE_LETTERS suivantes en fondu.
local function GradientAt(fs, n, fade)
    fs:SetAlphaGradient(n, fade or FADE_LETTERS)
    -- /storytale fluide : journal detaille de chaque changement d'affichage (/storytale fluide voir)
    local tr = DWE.fluidTrace
    if tr and DWE.fluidLog and fs == DWE.bubbleTextFS and (n ~= tr.n or fade ~= tr.f) and #tr < 3000 then
        tr.n, tr.f = n, fade
        local st, g = DWE.bubbleState, DWE.bubbleState and DWE.bubbleState.genDbg
        tr[#tr + 1] = string.format("%.2f n=%d fondu=%s ecrit=%.1f voix=%.1f motsuivant=%.2f attente=%s",
            (GetTime and GetTime() or 0) - (tr.t0 or 0), n, tostring(fade), g and g.pos or -1, g and g.target or -1,
            g and g.next or -1, tostring(st and st.genWaitAt))
    end
end
local READ_PER_CHAR, READ_MIN, READ_MAX = 0.05, 2, 8 -- temps de lecture apres ecriture

-- Reglages propres a chaque style de bulle.
local STYLES = {
    game = { pad = 14, color = { 1, 1, 1 }, shadow = false },
    -- Bulle d'Azeroth facon PNJ : le texte jaune pale des PNJ qui parlent (ChatTypeInfo.MONSTER_SAY).
    game_npc = { pad = 14, color = { 1, 1, 0.624 }, shadow = false },
    -- (image 128 : ouverte sous la pointe comme les autres, ouverture a sa mesure ; avant, le filet
    -- dore et le contour traversaient le haut de la pointe, 01/12)
    fantasy = { pad = 20, color = { 0.18, 0.10, 0.04 }, shadow = false, art = "BubbleFantasy", slice = 24, split = true,
        size = 128, soft = { mouth = 8, top = 8, row = 0 } },
    whisper = { pad = 14, color = { 1, 0.66, 1 }, shadow = false, art = "BubbleWhisper", slice = 16, split = true },
}
-- Bulles 64x64 dont la pointe (32x32) a ses bords a partir de la 10e ligne : le bas de la bulle
-- est ouvert a l'endroit de la pointe pour que ses bords prolongent le contour (voir SplitArt).
-- Voile d'ombre (Halo) : bulle au bas fondu et pointe pleine des sa premiere ligne ; ouverte
-- jusqu'en bas, avec le fond plein du milieu, la pointe posee juste dessous (avant : pointe
-- posee sur le fondu, une bande plus foncee a la jonction, 01/12).
local SPLIT_SOFT = {}
local SPLIT = { Arcane = true, Folio = true, FolioDark = true, Glass = true, Ink = true, ParchDark = true, Parch = true, Starry = true,
    Sylvan = true, Veil = true, Velin = true, Whisper = true }
-- Les autres themes en bulle : leur image Bubble<art>.png et la couleur de texte du theme.
for id, sk in pairs(DWE.BUBBLE_SKINS) do
    if sk.art then
        local cfg = DWE.THEME_STYLES[id]
        STYLES[id] = { pad = 14, color = cfg and cfg.body or { 1, 1, 1 }, shadow = cfg and cfg.shadow == 1,
            art = "Bubble" .. sk.art, slice = 16, optFont = true, split = SPLIT[sk.art], soft = SPLIT_SOFT[sk.art] }
    end
end
-- Personnalise : bulle blanche en deux calques (remplissage, contour) teintes aux couleurs choisies.
STYLES.custom = { pad = 14, color = { 1, 1, 1 }, shadow = true, art = "BubbleCustomFill", slice = 16, optFont = true, custom = true, split = true }
-- Murmure en d'autres couleurs.
for id, c in pairs(DWE.WHISPER_COLORS or {}) do
    STYLES[id] = { pad = 14, color = c.text, shadow = false, art = "Bubble" .. c.art, slice = 16, split = true }
end

local textBox = DWE.textBox

local bubble = CreateFrame("Frame", "DialogueWheelEBubble", UIParent, "BackdropTemplate")
bubble:SetFrameStrata(DWE.ConvStrata and DWE.ConvStrata() or "DIALOG")
bubble:SetClampedToScreen(true)
bubble:EnableMouse(true)
bubble:RegisterForDrag("LeftButton", "RightButton")
bubble:SetSize(120, 40)
bubble:Hide()
-- Bulle cachee tant que la premiere lettre n'est pas ecrite (attente de la voix) : une bulle
-- vide qui se remplit ensuite, c'est moche. L'opacite voulue par le reste de l'addon est gardee.
do
    local rawSetAlpha = bubble.SetAlpha
    bubble.dweWant = 1
    -- dweHush : 0 a 1, la bulle s'efface pendant qu'une bulle du jeu parle (voir HushFor)
    function bubble:SetAlpha(a)
        self.dweWant = a
        rawSetAlpha(self, self.dweWaitHide and 0 or a * (self.dweHush or 1))
    end
    function bubble:DWEWaitHide(on)
        on = on and true or false
        if self.dweWaitHide == on then return end
        self.dweWaitHide = on
        rawSetAlpha(self, on and 0 or (self.dweWant or 1) * (self.dweHush or 1))
    end
    function bubble:DWEHush(v)
        self.dweHush = v
        rawSetAlpha(self, self.dweWaitHide and 0 or (self.dweWant or 1) * v)
    end
end
DWE.bubble = bubble
-- Le gestionnaire de fenetres du jeu (manette) range parfois la bulle parmi ses fenetres et la
-- cache quand la fenetre de quete s'ouvre : on la remet aussitot si la conversation continue.
do
    local reg = rawget(_G, "EventRegistry")
    if type(reg) == "table" and reg.RegisterCallback then
        local owner = {}
        pcall(reg.RegisterCallback, reg, "UIParentPanelManager.ForcePanelHide", function(_, frame)
            local mine = frame == bubble or frame == DWE.textBox or frame == DWE.choiceBox
            if not mine then return end
            if DWE.bubbleLog then print("|cff33ff99Storytale|r rangee par le jeu, remise : " .. tostring(frame.GetName and frame:GetName())) end
            local function Back()
                if DWE.choiceBox and DWE.choiceBox:IsShown() and DWE.UpdateTextPanelVisuals then DWE.UpdateTextPanelVisuals() end
            end
            if C_Timer and C_Timer.After then C_Timer.After(0, Back) else Back() end
        end, owner)
    end
end
-- Filet de securite : la bulle cachee par quelqu'un d'autre que Storytale (gestionnaire de
-- fenetres du jeu, autre addon) pendant une conversation revient a l'image suivante.
bubble:HookScript("OnHide", function()
    if bubble.dweOff then return end
    local function Back()
        if not bubble.dweOff and DWE.choiceBox and DWE.choiceBox:IsShown() and not bubble:IsShown() then
            bubble:Show()
            if DWE.bubbleLog then print("|cff33ff99Storytale|r bulle remise") end
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, Back) end
end)
-- Diagnostic (/storytale bubblelog) : qui cache la bulle, et quand.
do
    local function Where()
        local st = debugstack and debugstack(3, 4, 0) or ""
        st = st:gsub("Interface/AddOns/", ""):gsub("\n", " | ")
        return st:sub(1, 300)
    end
    bubble:HookScript("OnHide", function()
        if DWE.bubbleLog then print("|cff33ff99Storytale|r bulle cachee : " .. Where()) end
    end)
    -- Etat de la bulle un instant apres chaque affichage : visible ? transparente ? ou ?
    function DWE.BubbleState(tag)
        local function n(v) return type(v) == "number" and string.format("%.2f", v) or tostring(v) end
        local okA, ea = pcall(bubble.GetEffectiveAlpha, bubble)
        -- (Accrochee a une plaque de nom, la bulle ne peut pas etre mesuree : on ne le fait pas.)
        local x, y
        if not bubble.pinned then
            local okC, cx, cy = pcall(bubble.GetCenter, bubble)
            if okC then x, y = cx, cy end
        else
            x, y = "plaque", "PNJ"
        end
        local par = bubble:GetParent()
        print(("|cff33ff99Storytale|r etat (%s) : montree=%s visible=%s alpha=%s effective=%s pos=%s,%s parent=%s(%s) roue=%s accrochee=%s off=%s"):format(
            tostring(tag), tostring(bubble:IsShown()), tostring(bubble:IsVisible()), n(bubble:GetAlpha()), n(okA and ea),
            n(x), n(y), tostring(par and par.GetName and par:GetName()), tostring(par and par.IsVisible and par:IsVisible()),
            tostring(DWE.choiceBox and DWE.choiceBox:IsVisible()), tostring(bubble.pinned), tostring(bubble.dweOff)))
    end
    bubble:HookScript("OnShow", function()
        if DWE.bubbleLog and C_Timer and C_Timer.After then
            C_Timer.After(0.5, function() DWE.BubbleState("0,5 s") end)
            C_Timer.After(1.5, function() DWE.BubbleState("1,5 s") end)
        end
    end)
    hooksecurefunc(bubble, "SetAlpha", function(_, a)
        if DWE.bubbleLog and a == 0 then print("|cff33ff99Storytale|r bulle transparente : " .. Where()) end
    end)
end

-- Le texte et la pointe sont sur un cadre au-dessus du decor de la bulle.
local holder = CreateFrame("Frame", nil, bubble)
holder:SetAllPoints(bubble)
holder:SetFrameLevel(bubble:GetFrameLevel() + 5)

--------------------------------------------------------------------------------
-- Style "jeu" : l'apparence des bulles des joueurs
--------------------------------------------------------------------------------
-- 1. le decoupage "ChatBubble" du jeu (le meme que les bulles des joueurs) s'il existe ;
-- 2. sinon les anciennes textures de bulle du jeu ;
-- 3. sinon une bulle sombre a bordure claire dans le meme esprit.

local tail = holder:CreateTexture(nil, "ARTWORK")
tail:SetPoint("TOP", bubble, "BOTTOM", 0, 3)

local LEGACY_BACKDROP = {
    bgFile = "Interface\\Tooltips\\ChatBubble-Background",
    edgeFile = "Interface\\Tooltips\\ChatBubble-Backdrop",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 6, right = 6, top = 6, bottom = 6 },
}
local FALLBACK_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local gameArt -- "nineslice", "legacy" ou "fallback"

local function AtlasExists(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function DetectGameArt()
    if NineSliceUtil and NineSliceUtil.ApplyLayoutByName and NineSliceLayouts and NineSliceLayouts.ChatBubble then
        local art = CreateFrame("Frame", nil, bubble)
        art:SetAllPoints(bubble)
        art:SetFrameLevel(bubble:GetFrameLevel())
        NineSliceUtil.ApplyLayoutByName(art, "ChatBubble")
        bubble.art = art
        return "nineslice"
    end
    local probe = bubble:CreateTexture()
    local ok = probe:SetTexture("Interface\\Tooltips\\ChatBubble-Background") ~= false
        and probe:SetTexture("Interface\\Tooltips\\ChatBubble-Backdrop") ~= false
    probe:Hide()
    return ok and "legacy" or "fallback"
end

local okDetect, found = pcall(DetectGameArt)
gameArt = okDetect and found or "fallback"

-- Bulle d'Azeroth : comme sur les bulles du jeu, le trait clair du bord s'arrete aux bords de la
-- pointe. Mesures sur captures (01/12) : pointe centree ; son haut visible et le trait entre 3,3
-- et 4,1 au-dessus du bas de la bulle (la pointe posee a 6 : son image a du vide en haut) ;
-- entre ses bords clairs, son haut fait 0,28 x 2 de sa largeur. Le bord du bas est coupe la ; au-
-- dessus du trait, l'ouverture reprend le bord lui-meme a sa place exacte (meme teinte et meme
-- transparence ; un cache de couleur ressortait plus fonce, opacite basse).
local gameMouth, GameMouth
local LINE_TOP = 1.9 -- (haut du trait : 6 - 1,9 = 4,1)
function GameMouth(on)
    local art = bubble.art
    local e = art and art.BottomEdge
    if not (e and art.BottomLeftCorner and art.BottomRightCorner and e.GetTexCoord) then return end
    if not gameMouth then
        local function Clone()
            local t = art:CreateTexture(nil, (e:GetDrawLayer()))
            local atlas = e.GetAtlas and e:GetAtlas()
            if atlas and atlas ~= "" then t:SetAtlas(atlas) else t:SetTexture(e:GetTexture()) end
            return t
        end
        gameMouth = { right = Clone(), fill = Clone(), tc = { e:GetTexCoord() } }
    end
    local g = gameMouth
    e:ClearAllPoints()
    e:SetPoint("BOTTOMLEFT", art.BottomLeftCorner, "BOTTOMRIGHT")
    local eh = art.BottomLeftCorner:GetHeight() or 0
    local lt = (DWE.gameTailY or 6) - LINE_TOP
    if not on or eh <= lt or lt <= 0 then
        e:SetPoint("TOPRIGHT", art.BottomRightCorner, "TOPLEFT")
        g.right:Hide(); g.fill:Hide()
        return
    end
    local half = math.max(3, (tail:GetWidth() or 20) * 0.28)
    local x = DWE.gameTailX or 0
    e:SetPoint("TOPRIGHT", art, "BOTTOM", x - half, eh)
    local tc = g.tc
    g.right:SetTexCoord(unpack(tc))
    g.right:ClearAllPoints()
    g.right:SetPoint("BOTTOMLEFT", art, "BOTTOM", x + half, 0)
    g.right:SetPoint("TOPRIGHT", art.BottomRightCorner, "TOPLEFT")
    g.right:Show()
    -- (de lt jusqu'en haut du bord : la meme partie de l'image que le bord a cette hauteur)
    local k = 1 - lt / eh
    local function L(a, b) return a + (b - a) * k end
    g.fill:SetTexCoord(tc[1], tc[2], L(tc[1], tc[3]), L(tc[2], tc[4]), tc[5], tc[6], L(tc[5], tc[7]), L(tc[6], tc[8]))
    g.fill:ClearAllPoints()
    g.fill:SetPoint("BOTTOMLEFT", art, "BOTTOM", x - half, lt)
    g.fill:SetPoint("TOPRIGHT", art, "BOTTOM", x + half, eh)
    g.fill:Show()
end
local function ShowGameStyle()
    if gameArt == "nineslice" then
        bubble:SetBackdrop(nil)
        bubble.art:Show()
        if AtlasExists("ChatBubble-Tail") then
            tail:SetAtlas("ChatBubble-Tail", true)
            -- Pointe du jeu : sa place et sa taille reglables (/storytale pointe), pour qu'elle
            -- prolonge le contour comme sur les bulles du jeu.
            -- (a sa taille d'origine dans le jeu ; /storytale pointe peut l'agrandir)
            local sc = DWE.gameTailScale or 1.3
            if sc ~= 1 then
                local w, h = tail:GetSize()
                tail:SetSize((w or 16) * sc, (h or 16) * sc)
            end
            tail:ClearAllPoints()
            tail:SetPoint("TOP", bubble, "BOTTOM", DWE.gameTailX or 0, DWE.gameTailY or 6)
            tail:Show()
            pcall(GameMouth, DWE.bubbleNoTail ~= true)
        else
            tail:Hide()
        end
    elseif gameArt == "legacy" then
        bubble:SetBackdrop(LEGACY_BACKDROP)
        if tail:SetTexture("Interface\\Tooltips\\ChatBubble-Tail") ~= false then
            tail:SetSize(16, 16)
            tail:Show()
        else
            tail:Hide()
        end
    else
        bubble:SetBackdrop(FALLBACK_BACKDROP)
        bubble:SetBackdropColor(0.04, 0.04, 0.05, 0.8)
        bubble:SetBackdropBorderColor(0.85, 0.85, 0.85, 0.95)
        tail:SetColorTexture(0.04, 0.04, 0.05, 0.8)
        if tail.SetRotation then tail:SetRotation(math.rad(45)) end
        tail:SetSize(12, 12)
        tail:Show()
    end
end

--------------------------------------------------------------------------------
-- Style "fantasy" : parchemin a bordure encree et filet dore (textures de l'addon)
--------------------------------------------------------------------------------

local fantasy = bubble:CreateTexture(nil, "BACKGROUND")
fantasy:SetAllPoints(bubble)
fantasy:SetTexture(ADDON_PATH .. "BubbleFantasy.png")
-- Decoupage en 9 : les coins arrondis gardent leur forme quelle que soit la taille.
if fantasy.SetTextureSliceMargins then
    fantasy:SetTextureSliceMargins(24, 24, 24, 24)
    if fantasy.SetTextureSliceMode then fantasy:SetTextureSliceMode(0) end
end
fantasy:Hide()

local fantasyTail = holder:CreateTexture(nil, "ARTWORK")
fantasyTail:SetTexture(ADDON_PATH .. "BubbleFantasyTail.png")
fantasyTail:SetSize(32, 32)
fantasyTail:SetPoint("TOP", bubble, "BOTTOM", 0, 8)
fantasyTail:Hide()

-- Contours du theme Personnalise (au-dessus du remplissage de la bulle et de la pointe).
local customEdge = bubble:CreateTexture(nil, "BORDER")
customEdge:SetAllPoints(bubble)
customEdge:SetTexture(ADDON_PATH .. "BubbleCustomEdge.png")
if customEdge.SetTextureSliceMargins then
    customEdge:SetTextureSliceMargins(16, 16, 16, 16)
    if customEdge.SetTextureSliceMode then customEdge:SetTextureSliceMode(0) end
end
customEdge:Hide()
local customTailEdge = holder:CreateTexture(nil, "OVERLAY")
customTailEdge:SetTexture(ADDON_PATH .. "BubbleCustomEdgeTail.png")
customTailEdge:SetSize(32, 32)
customTailEdge:SetPoint("TOP", bubble, "BOTTOM", 0, 8)
customTailEdge:Hide()

-- Bulle "ouverte" : la meme image decoupee a la main en 9 morceaux, mais le bord du bas est
-- coupe en deux autour de la pointe. A la place du contour, un morceau du fond de la bulle
-- (meme couleur, meme transparence) ; les deux bords de la pointe ferment l'ouverture.
local MOUTH = 6           -- demi-largeur de l'ouverture (bords de la pointe aux colonnes 10 et 22)
local TAIL_ROW = 9        -- premiere ligne de la pointe gardee (debut de ses bords)
local TAIL_TOP = 3        -- cette ligne se pose sur le contour (lignes 1 et 2 depuis le bas)
local split = {}
-- Theme Personnalise : son contour, decoupe pareil (au-dessus du fond), ouvert sous la pointe.
local splitEdge = {}
for _, k in ipairs({ "tl", "t", "tr", "l", "c", "r", "bl", "bL", "m", "bR", "br" }) do
    split[k] = bubble:CreateTexture(nil, "BACKGROUND")
    split[k]:Hide()
    splitEdge[k] = bubble:CreateTexture(nil, "BORDER")
    splitEdge[k]:Hide()
end
local function SplitArt(st, set, art)
    local N = st.size or 64
    local S, u = st.slice, st.slice / N
    local MOUTH = st.soft and st.soft.mouth or MOUTH
    local TAIL_TOP = st.soft and st.soft.top or TAIL_TOP
    local v = 1 - TAIL_TOP / N
    set = set or split
    for _, t in pairs(set) do t:SetTexture(ADDON_PATH .. (art or st.art) .. ".png"); t:ClearAllPoints() end
    local p = set
    p.tl:SetSize(S, S); p.tl:SetPoint("TOPLEFT", bubble, "TOPLEFT"); p.tl:SetTexCoord(0, u, 0, u)
    p.tr:SetSize(S, S); p.tr:SetPoint("TOPRIGHT", bubble, "TOPRIGHT"); p.tr:SetTexCoord(1 - u, 1, 0, u)
    p.bl:SetSize(S, S); p.bl:SetPoint("BOTTOMLEFT", bubble, "BOTTOMLEFT"); p.bl:SetTexCoord(0, u, 1 - u, 1)
    p.br:SetSize(S, S); p.br:SetPoint("BOTTOMRIGHT", bubble, "BOTTOMRIGHT"); p.br:SetTexCoord(1 - u, 1, 1 - u, 1)
    p.t:SetPoint("TOPLEFT", p.tl, "TOPRIGHT"); p.t:SetPoint("BOTTOMRIGHT", p.tr, "BOTTOMLEFT")
    p.t:SetTexCoord(u, 1 - u, 0, u)
    p.l:SetPoint("TOPLEFT", p.tl, "BOTTOMLEFT"); p.l:SetPoint("BOTTOMRIGHT", p.bl, "TOPRIGHT")
    p.l:SetTexCoord(0, u, u, 1 - u)
    p.r:SetPoint("TOPLEFT", p.tr, "BOTTOMLEFT"); p.r:SetPoint("BOTTOMRIGHT", p.br, "TOPRIGHT")
    p.r:SetTexCoord(1 - u, 1, u, 1 - u)
    p.c:SetPoint("TOPLEFT", p.tl, "BOTTOMRIGHT"); p.c:SetPoint("BOTTOMRIGHT", p.br, "TOPLEFT")
    p.c:SetTexCoord(u, 1 - u, u, 1 - u)
    p.bL:SetPoint("TOPLEFT", p.bl, "TOPRIGHT"); p.bL:SetPoint("BOTTOMRIGHT", bubble, "BOTTOM", -MOUTH, 0)
    p.bL:SetTexCoord(u, 1 - u, 1 - u, 1)
    p.bR:SetPoint("TOPRIGHT", p.br, "TOPLEFT"); p.bR:SetPoint("BOTTOMLEFT", bubble, "BOTTOM", MOUTH, 0)
    p.bR:SetTexCoord(u, 1 - u, 1 - u, 1)
    -- ouverture : le bas de la bulle sans son contour (lignes au-dessus de celui-ci)
    p.m:SetPoint("BOTTOMLEFT", bubble, "BOTTOM", -MOUTH, TAIL_TOP)
    p.m:SetPoint("TOPRIGHT", bubble, "BOTTOM", MOUTH, S)
    -- (seulement le milieu de l'image, a sa taille : etire sur 12 pixels, tout le bas d'un
    -- parchemin faisait une bande plus claire au-dessus de la pointe)
    local mw = MOUTH / N
    if st.soft and st.soft.flat then
        -- (bas fondu : le fond plein du milieu de l'image, jusqu'en bas)
        p.m:SetTexCoord(0.5 - mw, 0.5 + mw, 0.5 - u / 2, 0.5)
    else
        p.m:SetTexCoord(0.5 - mw, 0.5 + mw, 1 - u, v)
    end
    for _, t in pairs(set) do t:Show() end
    if set == splitEdge then p.m:Hide() end -- (pas de contour dans l'ouverture)
end
local gw2Decor, gw2Name -- bulle de GW2 UI (theme GW2 UI, GW2 UI installe), voir ShowGw2
local function HideSplit()
    for _, t in pairs(split) do t:Hide() end
    for _, t in pairs(splitEdge) do t:Hide() end
end

local styleName -- style actuellement affiche
-- Texte centre dans la bulle : la bulle de GW2 UI (theme GW2 UI, GW2 UI installe), comme les siennes.
function DWE.BubbleCentered()
    return DWE.Gw2Native and DWE.Gw2Native(styleName) or false
end

local text = holder:CreateFontString(nil, "OVERLAY")
DWE.bubbleTextFS = text
text:SetFontObject(ChatBubbleFont or GameFontHighlight)
text:SetJustifyH("LEFT")
text:SetJustifyV("TOP")
if text.SetWordWrap then text:SetWordWrap(true) end
-- Copie du texte, pour changer le mot surligne sans eclair : le jeu n'applique le fondu qu'a
-- l'image qui suit un nouveau texte (le texte entier se voyait une image). La copie recoit le
-- nouveau texte une image a l'avance, cachee, puis prend la place du texte le temps qu'il se mette a jour.
local ghost = holder:CreateFontString(nil, "OVERLAY")
ghost:SetFontObject(ChatBubbleFont or GameFontHighlight)
ghost:Hide()
-- 2e copie, pour le 1er mot avant la voix : les lettres entieres sur l'une, la lettre en fondu
-- seule sur l'autre (le fondu du jeu, lui, degrade une lettre de gauche a droite, ce qui la
-- deformait : Nearyn 09/12 22h40, « le t change de forme »).
local ghost2 = holder:CreateFontString(nil, "OVERLAY")
ghost2:SetFontObject(ChatBubbleFont or GameFontHighlight)
ghost2:Hide()
local function SyncCopy(g)
    pcall(function() g:SetFontObject(text:GetFontObject() or ChatBubbleFont or GameFontHighlight) end)
    pcall(function()
        local f, size, flags = text:GetFont()
        if f and size then g:SetFont(f, size, flags or "") end
    end)
    pcall(function() g:SetTextColor(text:GetTextColor()) end)
    pcall(function() g:SetShadowOffset(text:GetShadowOffset()) end)
    pcall(function() g:SetShadowColor(text:GetShadowColor()) end)
    pcall(function() g:SetJustifyH("LEFT") end)
    pcall(function() g:SetJustifyV(text:GetJustifyV()) end)
    pcall(function() if g.SetWordWrap then g:SetWordWrap(false) end end)
end
local function SyncGhost()
    -- Chaque reglage a part : un seul qui echoue ne doit pas laisser la copie invisible.
    pcall(function() ghost:SetFontObject(text:GetFontObject() or ChatBubbleFont or GameFontHighlight) end)
    pcall(function()
        local f, size, flags = text:GetFont()
        if f and size then ghost:SetFont(f, size, flags or "") end
    end)
    pcall(function() ghost:SetTextColor(text:GetTextColor()) end)
    pcall(function() ghost:SetShadowOffset(text:GetShadowOffset()) end)
    pcall(function() ghost:SetShadowColor(text:GetShadowColor()) end)
    pcall(function() ghost:SetJustifyH(text:GetJustifyH()) end)
    pcall(function() ghost:SetJustifyV(text:GetJustifyV()) end)
    pcall(function() if ghost.SetWordWrap then ghost:SetWordWrap(true) end end)
    pcall(function() ghost:SetWidth(text:GetWidth()) end)
    pcall(function()
        ghost:ClearAllPoints()
        ghost:SetPoint("TOPLEFT", text, "TOPLEFT", 0, 0)
    end)
end

local function Pad()
    return STYLES[styleName or "game"].pad
end

-- "Tout d'un coup" : tout le texte dans une seule bulle ; plus haut que PAGE_LINES lignes, il
-- defile dedans (molette sur la bulle, L1 / R1 a la manette), et suit la voix tant que le
-- joueur n'a pas fait defiler lui-meme. Le texte est dans un cadre qui le coupe au bord.
local PAGE_LINES = 8
local scroll = { off = 0, target = 0, max = 0, full = 0, user = false }
DWE.bubbleScroll = scroll
local clip = CreateFrame("Frame", nil, holder)
if clip.SetClipsChildren then clip:SetClipsChildren(true) end
clip:SetFrameLevel(holder:GetFrameLevel())
clip:SetAllPoints(bubble)
text:SetParent(clip)
ghost:SetParent(clip)
ghost2:SetParent(clip)
-- Barre de defilement discrete, a droite dans la bulle : un rail a peine visible et un curseur
-- qui montre en direct ou l'on en est dans le texte (couleur du texte de la bulle, 28/11).
local track = holder:CreateTexture(nil, "OVERLAY")
track:SetColorTexture(1, 1, 1, 1)
track:SetWidth(1.5)
track:Hide()
local thumb = holder:CreateTexture(nil, "OVERLAY")
thumb:SetColorTexture(1, 1, 1, 1)
thumb:SetWidth(1.5)
thumb:Hide()
local function ScrollBar()
    if scroll.max <= 0 then track:Hide(); thumb:Hide() return end
    local pad = Pad()
    -- (de la premiere a la derniere ligne visible du texte : arrivee en bout de texte, le curseur
    -- touche le bout du rail ; un rail plus court donnait une impression de texte bloque, 28/11)
    local inset = pad
    local h = (bubble:GetHeight() or 0) - 2 * inset
    if h <= 10 then track:Hide(); thumb:Hide() return end
    local r, g, b = text:GetTextColor()
    r, g, b = r or 1, g or 1, b or 1
    track:SetVertexColor(r, g, b, 0.10)
    thumb:SetVertexColor(r, g, b, 0.45)
    track:ClearAllPoints()
    track:SetPoint("TOPRIGHT", bubble, "TOPRIGHT", -math.max(3, pad * 0.4), -inset)
    track:SetHeight(h)
    local full = math.max(1, scroll.full or 1)
    local th = math.max(8, h * (full - scroll.max) / full)
    local y = (h - th) * (scroll.off / scroll.max)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOP", track, "TOP", 0, -y)
    thumb:SetHeight(th)
    track:Show(); thumb:Show()
end
local function ScrollMode()
    return DialogueWheelE_BubbleMode == "page"
end
local function ApplyScroll()
    local pad = Pad()
    scroll.off = math.max(0, math.min(scroll.max, scroll.off or 0))
    scroll.target = math.max(0, math.min(scroll.max, scroll.target or 0))
    clip:ClearAllPoints()
    -- (au bord du texte : sans marge, le bas de la ligne du dessus se voyait en haut)
    clip:SetPoint("TOPLEFT", bubble, "TOPLEFT", 0, -pad)
    clip:SetPoint("BOTTOMRIGHT", bubble, "BOTTOMRIGHT", 0, pad - 2)
    text:ClearAllPoints()
    text:SetPoint("TOPLEFT", bubble, "TOPLEFT", pad, -pad + scroll.off)
    ScrollBar()
    if bubble.EnableMouseWheel then bubble:EnableMouseWheel(scroll.max > 0) end
end
DWE.BubbleApplyScroll = ApplyScroll
-- Hauteur maximale d'une bulle "Tout d'un coup" (nil dans les autres modes).
local function ScrollCap(fontSize)
    if not ScrollMode() then return nil end
    local lh = (DWE.BubbleLineHeight and DWE.BubbleLineHeight()) or (fontSize or 14) * 1.22
    return PAGE_LINES * lh
end
-- Fait defiler le texte : dir > 0 vers le bas. false s'il n'y a rien a faire defiler de ce cote.
-- Hauteur d'une ligne de la bulle (celle de la mise en page si connue).
local function LineH()
    if scroll.lh and scroll.lh > 0 then return scroll.lh end
    local okF, _, size = pcall(text.GetFont, text)
    return (okF and type(size) == "number" and size or 14) * 1.22
end
-- Calee sur une ligne entiere (aucune ligne coupee en haut de la bulle, vu le 28/11).
local function Snap(v)
    local lh = LineH()
    -- (le bas du texte n'est pas toujours a une ligne entiere : pres du bout, on va au bout)
    if v >= scroll.max - lh * 0.5 then return scroll.max end
    v = math.floor(v / lh + 0.5) * lh
    return math.max(0, math.min(scroll.max, v))
end
-- Defilement en douceur (comme la roue) : chaque appui deplace la cible de deux lignes, le
-- texte glisse jusqu'a elle (vu le 28/11 : trois lignes d'un coup, c'etait trop brusque).
function DWE.BubbleScroll(dir)
    if scroll.max <= 0 then return false end
    local before = scroll.target
    scroll.target = Snap(scroll.target + dir * LineH() * 2)
    scroll.user = true
    ApplyScroll()
    return scroll.target ~= before
end
DWE.BubbleScrollSnap = Snap
DWE.bubbleClip = clip
clip:SetScript("OnUpdate", function(_, elapsed)
    -- L1 / R1 maintenus (manette) : le texte continue de defiler tant qu'on tient le bouton.
    local pm = DWE.padManual
    if pm and not pm.cancel and scroll.max > 0 then
        pm.heldT = (pm.heldT or 0) + elapsed
        if pm.heldT > 0.3 then
            pm.held = true -- (le relachement ne refait pas un pas de plus)
            scroll.target = math.max(0, math.min(scroll.max, scroll.target + pm.dir * LineH() * 7 * elapsed))
            scroll.user = true
            scroll.wasHeld = true
        end
    end
    -- Bouton lache apres un defilement continu : on finit sur une ligne entiere.
    if scroll.wasHeld and not (pm and pm.held) then
        scroll.wasHeld = nil
        scroll.target = Snap(scroll.target)
    end
    local d = (scroll.target or 0) - (scroll.off or 0)
    if math.abs(d) < 0.5 then
        if d ~= 0 then scroll.off = scroll.target; ApplyScroll() end
        return
    end
    scroll.off = scroll.off + d * math.min(1, elapsed * 12)
    ApplyScroll()
end)

-- Opacite du fond (option "Opacite du fond") : le fond et la pointe de la bulle, jamais le texte.
function DWE.ApplyBubbleOpacity()
    local op = tonumber(DialogueWheelE_Opacity) or 1
    for _, t in ipairs({ fantasy, fantasyTail, tail, customEdge, customTailEdge }) do t:SetAlpha(op) end
    -- Personnalise : alpha porte par les couleurs (fond 0.86 x opacite).
    for _, t in pairs(split) do t:SetAlpha(op) end
    if styleName == "custom" and DWE.Bubble and DWE.Bubble.RefreshCustom then DWE.Bubble.RefreshCustom() end
    if bubble.art then bubble.art:SetAlpha(op) end
    if gw2Decor and gw2Name:IsShown() then DWE.Gw2Color(gw2Decor, 1, nil, op) end
    if bubble.GetBackdrop and bubble:GetBackdrop() then
        if gameArt == "fallback" then
            bubble:SetBackdropColor(0.04, 0.04, 0.05, 0.8 * op)
            bubble:SetBackdropBorderColor(0.85, 0.85, 0.85, 0.95 * op)
        else
            bubble:SetBackdropColor(1, 1, 1, op)
            bubble:SetBackdropBorderColor(1, 1, 1, op)
        end
    end
end

-- Theme GW2 UI avec GW2 UI installe : la vraie bulle de GW2 UI (ses images, sans pointe, le
-- nom du PNJ au-dessus, a gauche), a la place de l'image de Storytale.
local function Gw2NpcName()
    for _, u in ipairs({ "npc", "questnpc" }) do
        local ok, n = pcall(UnitName, u)
        if ok and type(n) == "string" and n ~= "" then return n end
    end
    return ""
end
-- Nom a la taille de celui des bulles de GW2 UI : elles sont dans le monde (WorldFrame, taille 10),
-- pas dans l'interface ; avec l'echelle d'interface reduite (GW2 UI "Pixel Perfection"), le meme
-- 10 etait bien plus petit dans notre bulle.
local function Gw2NameSize()
    local size = 10
    local okW, ws = pcall(function() return WorldFrame:GetEffectiveScale() end)
    local okB, bs = pcall(bubble.GetEffectiveScale, bubble)
    if okW and okB and type(ws) == "number" and type(bs) == "number" and bs > 0 then size = 10 * ws / bs end
    if size < 6 then size = 6 elseif size > 40 then size = 40 end
    pcall(gw2Name.SetFont, gw2Name, UNIT_NAME_FONT or STANDARD_TEXT_FONT, size, "OUTLINE")
end
function DWE.BubbleGw2Name()
    if gw2Name and gw2Name:IsShown() then Gw2NameSize(); gw2Name:SetText(Gw2NpcName()) end
end
do
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function() DWE.BubbleGw2Name() end)
end
local function ShowGw2(on)
    if on then
        if not gw2Decor then
            gw2Decor = DWE.Gw2Decor(bubble, "BACKGROUND", -7)
            gw2Name = bubble:CreateFontString(nil, "OVERLAY")
            pcall(gw2Name.SetFont, gw2Name, UNIT_NAME_FONT or STANDARD_TEXT_FONT, 10, "OUTLINE")
            gw2Name:SetTextColor(1, 1, 1, 1)
            gw2Name:SetJustifyH("LEFT")
            gw2Name:SetPoint("BOTTOMLEFT", gw2Decor.bg, "TOPLEFT", 0, 0)
        end
        -- Fond a 8 points autour du texte (a l'echelle de GW2 UI), comme ses bulles.
        local pad, m = STYLES.gw2 and STYLES.gw2.pad or 14, 8 * DWE.Gw2Scale(bubble)
        DWE.Gw2Place(gw2Decor, bubble, pad - m, pad - m, pad - m, pad - m)
        DWE.Gw2Color(gw2Decor, 1, nil, tonumber(DialogueWheelE_Opacity) or 1)
        gw2Name:Show()
        Gw2NameSize()
        gw2Name:SetText(Gw2NpcName())
    elseif gw2Decor then
        DWE.Gw2Hide(gw2Decor)
        gw2Name:Hide()
    end
end

local styleNoTail = false -- bulle sans pointe (donjons : pas de PNJ a montrer, voir InstanceLayout)
local function ApplyStyle(name)
    local noTail = DWE.bubbleNoTail == true
    if styleName == name and styleNoTail == noTail then return end
    styleName = name
    styleNoTail = noTail
    DWE.bubbleTipDX, DWE.bubbleTipDY = 0, 0
    local st = STYLES[name]
    local native = DWE.Gw2Native and DWE.Gw2Native(name)
    ShowGw2(native)
    pcall(GameMouth, false)
    if native then
        bubble:SetBackdrop(nil)
        if bubble.art then bubble.art:Hide() end
        tail:Hide()
        HideSplit()
        fantasy:Hide()
        fantasyTail:Hide()
    elseif st.art then
        -- bulle dessinee par l'addon (texture decoupee en 9 + pointe)
        bubble:SetBackdrop(nil)
        if bubble.art then bubble.art:Hide() end
        tail:Hide()
        fantasy:SetTexture(ADDON_PATH .. st.art .. ".png")
        if fantasy.SetTextureSliceMargins then
            fantasy:SetTextureSliceMargins(st.slice, st.slice, st.slice, st.slice)
        end
        fantasyTail:SetTexture(ADDON_PATH .. st.art .. "Tail.png")
        -- La pointe dessinee penche : son bout est a 3-4 pixels a gauche du milieu de l'image
        -- (colonne 12,5 sur 32 ; 11,5 pour la bulle d'Azeroth). La bulle se decale d'autant vers
        -- la droite pour que le bout tombe sur le PNJ (vu en jeu le 27/11 : pointe a gauche).
        DWE.bubbleTipDX = (st.art == "BubbleFantasy") and 4 or 3
        -- (bulle enluminee : pointe plus longue, son bout entrait dans la tete en dezoom, 01/12)
        DWE.bubbleTipDY = (st.art == "BubbleFantasy") and 8 or 0
        fantasyTail:ClearAllPoints()
        if st.split and not noTail then
            -- pointe sans ses premieres lignes (fond deja donne par l'ouverture), posee sur le contour
            local row, top = st.soft and st.soft.row or TAIL_ROW, st.soft and st.soft.top or TAIL_TOP
            fantasyTail:SetTexCoord(0, 1, row / 32, 1)
            fantasyTail:SetSize(32, 32 - row)
            fantasyTail:SetPoint("TOP", bubble, "BOTTOM", 0, top)
            fantasy:Hide()
            SplitArt(st)
        else
            fantasyTail:SetTexCoord(0, 1, 0, 1)
            fantasyTail:SetSize(32, 32)
            fantasyTail:SetPoint("TOP", bubble, "BOTTOM", 0, 8)
            HideSplit()
            fantasy:Show()
        end
        fantasyTail:SetShown(not noTail)
    else
        HideSplit()
        fantasy:Hide()
        fantasyTail:Hide()
        ShowGameStyle()
        -- Pointe du jeu : un crochet dont le bout part a droite, 8 pixels d'ecran plus loin que
        -- la pointe des bulles dessinees (mesure le 01/12 sur un garde du Kirin Tor, 4 themes,
        -- rien d'autre ne bougeant). La bulle se decale d'autant a gauche.
        DWE.bubbleTipDX = -4
        if noTail then tail:Hide(); pcall(GameMouth, false) end
    end
    if st.custom and noTail then
        -- (sans pointe : le contour entier, ferme)
        for _, t in pairs(splitEdge) do t:Hide() end
        customTailEdge:Hide()
        customEdge:Show()
    elseif st.custom then
        -- Ouverte comme les autres bulles : contour decoupe autour de la pointe, pointe posee
        -- dessus (avant : contour entier sous une pointe plus etroite, encoche ouverte).
        SplitArt(st, splitEdge, "BubbleCustomEdge")
        customEdge:Hide()
        customTailEdge:SetTexCoord(0, 1, TAIL_ROW / 32, 1)
        customTailEdge:SetSize(32, 32 - TAIL_ROW)
        customTailEdge:ClearAllPoints()
        customTailEdge:SetPoint("TOP", bubble, "BOTTOM", 0, TAIL_TOP)
        customTailEdge:Show()
    else
        customEdge:Hide(); customTailEdge:Hide()
        -- (contour decoupe du theme Personnalise : sinon il restait par-dessus le theme suivant)
        for _, t in pairs(splitEdge) do t:Hide() end
        local op = tonumber(DialogueWheelE_Opacity) or 1
        fantasy:SetVertexColor(1, 1, 1, op); fantasyTail:SetVertexColor(1, 1, 1, op)
        for _, t in pairs(split) do t:SetVertexColor(1, 1, 1, 1) end
    end
    if DWE.Bubble and DWE.Bubble.RefreshCustom then DWE.Bubble.RefreshCustom() end
    if DWE.ApplyBubbleOpacity then DWE.ApplyBubbleOpacity() end
    ApplyScroll()
    local tc = st.custom and DWE.CustomColor("text") or st.color
    text:SetTextColor(tc[1], tc[2], tc[3])
    text:SetShadowOffset(st.shadow and 1 or 0, st.shadow and -1 or 0)
    bubble.fontKey = nil -- police a reappliquer
    -- (lignes deja ecrites et bord adouci : copies du texte, a remettre a sa nouvelle couleur)
    if DWE.BubbleRecolor then DWE.BubbleRecolor() end
end
-- Theme change pendant qu'une bulle est accrochee a un PNJ : sa pointe n'est pas au meme endroit
-- d'un theme a l'autre, la bulle se recale tout de suite (sans attendre un zoom, vu le 01/12).
do
    local Apply = ApplyStyle
    ApplyStyle = function(name)
        local before, beforeY = DWE.bubbleTipDX, DWE.bubbleTipDY
        Apply(name)
        local p = bubble.dwePin
        if p and bubble.pinned and (DWE.bubbleTipDX ~= before or DWE.bubbleTipDY ~= beforeY) then
            bubble:ClearAllPoints()
            bubble:SetPoint("BOTTOM", p[1], "CENTER", p[2] + (DWE.bubbleTipDX or 0), p[3] + (DWE.bubbleTipDY or 0))
        end
    end
end

local function Measure(fn, default)
    if not fn then return default end
    local ok, v = pcall(fn, text)
    return (ok and type(v) == "number") and v or default
end

local function MaxWidth()
    if DWE.catSaying then return 250 end -- (bulle du chat des options, a sa taille)
    return tonumber(DialogueWheelE_BubbleWidth) or DEFAULT_WIDTH
end
DWE.BubbleMaxWidth = MaxWidth

-- Ajuste la bulle au texte `s` (le morceau complet, pour que la bulle ne change pas de taille
-- pendant que le PNJ ecrit), puis affiche `shown`.
local fitSerial = 0
local function FitTo(s, shown)
    fitSerial = fitSerial + 1
    local mySerial = fitSerial
    local pad = Pad()
    local maxInner = MaxWidth() - 2 * pad
    text:SetWidth(maxInner)
    text:SetText(s)
    -- Hauteur mesuree a la largeur max (le nombre de lignes ne change pas en resserrant).
    local h = Measure(text.GetStringHeight, 14)
    local unbounded = Measure(text.GetUnboundedStringWidth or text.GetStringWidth, maxInner)
    -- Le jeu renvoie parfois la hauteur d'une seule ligne avant d'avoir coupe le texte : on
    -- estime aussi le nombre de lignes d'apres la longueur du texte et on garde le plus grand.
    local okF, _, fontSize = pcall(text.GetFont, text)
    fontSize = (okF and type(fontSize) == "number" and fontSize > 0) and fontSize or 14
    local lines = math.max(1, math.ceil(unbounded * 1.08 / maxInner))
    h = math.max(h, lines * fontSize * 1.22)
    -- +4 : une largeur pile au pixel peut faire passer le dernier mot a la ligne.
    local w = math.max(24, math.min(maxInner, math.ceil(unbounded) + 4))
    text:SetWidth(w)
    -- Nombre de lignes exact, d'apres nos propres retours a la ligne (les memes que l'ecriture) :
    -- l'estimation pouvait compter une ligne de trop, et la bulle, trop haute une image, se
    -- resserrait aussitot (« comme si on etirait la fenetre », video du 25/11).
    if DWE.BubbleWrapped and type(s) == "string" and not (issecretvalue and issecretvalue(s)) then
        local okW, wrapped = pcall(DWE.BubbleWrapped, s)
        local lh = DWE.BubbleLineHeight and DWE.BubbleLineHeight()
        if okW and type(wrapped) == "string" and lh and lh > 0 then
            local _, breaks = wrapped:gsub("\n", "")
            h = (breaks + 1) * lh
            scroll.lh = lh
        end
    end
    local cap = ScrollCap(fontSize)
    scroll.full, scroll.max = h, 0
    if cap and h > cap + 2 then scroll.max, h = h - cap, cap end
    bubble:SetSize(w + 2 * pad, h + 2 * pad + 2)
    text:SetText(shown or s)
    ApplyScroll()
    -- Le jeu peut ne finir la mise en page qu'a l'image suivante : on revérifie la hauteur.
    if C_Timer and C_Timer.After then
        -- On remesure le morceau complet (pas le texte deja ecrit) : la bulle grandit s'il
        -- manque une ligne, et rapetisse si l'estimation en avait prevu une de trop (vide en bas).
        local function Recheck()
            if mySerial ~= fitSerial then return end -- autre morceau depuis
            local cur = text:GetText()
            text:SetText(s)
            local ok, real = pcall(text.GetStringHeight, text)
            text:SetText(cur)
            if ok and type(real) == "number" and real >= fontSize * 0.8 and math.abs(real - (scroll.full or h)) > 3 then
                local cap2 = ScrollCap(fontSize)
                scroll.full, scroll.max = real, 0
                if cap2 and real > cap2 + 2 then scroll.max, real = real - cap2, cap2 end
                h = real
                bubble:SetHeight(real + 2 * pad + 2)
                ApplyScroll()
            end
        end
        C_Timer.After(0, Recheck)
        C_Timer.After(0.15, Recheck)
    end
end

--------------------------------------------------------------------------------
-- Decoupage et ecriture progressive
--------------------------------------------------------------------------------

local function IsSecret(v)
    return issecretvalue and issecretvalue(v)
end

local function Trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Chinois et japonais : pas d'espaces entre les mots, on peut couper entre deux caracteres
-- (vu en chinois le 29/11 : toute la replique restait sur une ligne et sortait de la bulle).
-- Le coreen a des espaces : il garde la coupure entre les mots.
local function CJKCode(ch)
    local b1, b2, b3 = ch:byte(1, 3)
    if not b3 or b1 < 0xE2 or b1 > 0xEF then return nil end
    local c = (b1 - 0xE0) * 4096 + (b2 - 0x80) * 64 + (b3 - 0x80)
    if (c >= 0x2E80 and c <= 0x9FFF) or (c >= 0xF900 and c <= 0xFAFF) or (c >= 0xFF00 and c <= 0xFFEF) then return c end
end
-- Ponctuation qui ne commence pas une ligne (collee au caractere d'avant) ou qui ne la finit
-- pas (collee au caractere d'apres).
local CJK_CLOSE = {}
for _, ch in ipairs({ "\227\128\129", "\227\128\130", "\239\188\140", "\239\188\142", "\239\188\129", "\239\188\159",
    "\239\188\154", "\239\188\155", "\239\188\137", "\227\128\141", "\227\128\143", "\226\128\157", "\226\128\153",
    "\226\128\166", "\227\128\137", "\227\128\139", "\227\128\145", "\227\131\188", "\227\128\156" }) do CJK_CLOSE[ch] = true end
local CJK_OPEN = {}
for _, ch in ipairs({ "\239\188\136", "\227\128\140", "\227\128\142", "\226\128\156", "\226\128\152", "\227\128\136",
    "\227\128\138", "\227\128\144" }) do CJK_OPEN[ch] = true end
-- Un mot sans espace coupe en morceaux insecables : chaque caractere chinois ou japonais est un
-- morceau (avec sa ponctuation), le reste (latin, chiffres) reste groupe. Sans chinois : le mot entier.
local function CJKPieces(word)
    if not word:find("[\226-\239]") then return { word } end
    local pieces, cur, curCJK, glue = {}, "", false, false
    for ch in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        local cjk = CJKCode(ch) ~= nil
        local joinPrev = cur ~= "" and (glue or CJK_CLOSE[ch] or (not cjk and not curCJK))
        if cur == "" or joinPrev then
            cur = cur .. ch
        else
            pieces[#pieces + 1] = cur
            cur = ch
        end
        if not CJK_CLOSE[ch] then curCJK = cjk end
        glue = CJK_OPEN[ch] or false
    end
    if cur ~= "" then pieces[#pieces + 1] = cur end
    return pieces
end
DWE.CJKPieces = CJKPieces

-- Coupe en phrases regroupees jusqu'a SEGMENT_MAX ; une phrase trop longue est coupee entre
-- deux mots.
local function Split(s)
    s = s:gsub("\r", ""):gsub("%s*\n+%s*", " "):gsub("%s+", " ")
    local segs, cur = {}, ""
    local function push()
        local t = Trim((cur:gsub("\1", "")))
        if t ~= "" then segs[#segs + 1] = t end
        cur = ""
    end
    -- (fins de phrase chinoises « 。！？ » : un repere invisible ajoute pour les reconnaitre,
    -- retiree ensuite ; sans elles, un long texte chinois etait une seule enorme page)
    local cjkEnd = s:find("\227\128\130") or s:find("\239\188\129") or s:find("\239\188\159")
    if cjkEnd then
        s = s:gsub("(\227\128\130)", "%1\1"):gsub("(\239\188[\129\159])", "%1\1")
    end
    local function addWord(word)
        if #word > SEGMENT_MAX then
            -- (mot sans espace trop long : chinois ou japonais, coupe entre deux caracteres)
            for _, piece in ipairs(CJKPieces(word)) do
                if #cur > 0 and #cur + #piece > SEGMENT_MAX then push() end
                cur = cur .. piece
            end
            return
        end
        if #cur > 0 and #cur + #word > SEGMENT_MAX then push() end
        cur = cur .. word
    end
    for sentence in s:gmatch("[^%.!%?\1]+[%.!%?\1]*%s*") do
        if #cur > 0 and #cur + #sentence > SEGMENT_MAX then push() end
        if #sentence > SEGMENT_MAX then
            for word in sentence:gmatch("[^%s\1]+[%s\1]*") do addWord(word) end
        else
            cur = cur .. sentence
        end
    end
    push()
    return segs
end

-- Nombre de lettres (UTF-8 : un caractere accentue ou asiatique compte pour une lettre).
local function Utf8Len(s)
    return select(2, s:gsub("[^\128-\191]", ""))
end

-- Les `n` premieres lettres de `s` (secours si le jeu n'a pas de fondu de texte).
local function Utf8Prefix(s, n)
    if n <= 0 then return "" end
    local count, i = 0, 1
    while i <= #s do
        local b = s:byte(i)
        if b < 0x80 or b >= 0xC0 then
            count = count + 1
            if count > n then return s:sub(1, i - 1) end
        end
        i = i + 1
    end
    return s
end

local state = { segs = {}, lens = {}, index = 0, phase = "idle", t = 0, raw = nil }
local hasGradient = text.SetAlphaGradient ~= nil

-- Affiche les `state.typed` premieres lettres du morceau. Avec le fondu du jeu, le texte entier
-- est deja en place (il ne saute pas d'une ligne a l'autre en cours d'ecriture).
-- Fondu de la bulle qui suit la voix : il ne deborde pas au-dela de la prochaine pause de la
-- voix (virgule, point, fin de page). Sinon, pendant la pause, le debut du mot suivant restait
-- visible a moitie et semblait fige. Il raccourcit en douceur a l'approche de la pause.
-- (l'ouverture du bord en fin de 1er mot reduit la longueur ; elle ne doit jamais passer
-- au-dela d'une ponctuation ou l'on attend la voix : sinon « w » de « we're » se montrait
-- pendant la pause apres « now, », puis disparaissait, Nearyn 10/12 « rubberbanding »)
local FadeLenBase
-- Au sortir d'une ponctuation (fondu reduit a 1 lettre pendant la pause), le fondu ne
-- reprend pas sa longueur d'un coup : sinon plusieurs lettres apparaissaient ensemble
-- (« , the » d'un bloc, Nearyn 10/12). Il raccourcit tout de suite, s'allonge en EDGE_RAMP s.
local function FadeCap(base)
    local now = GetTime and GetTime() or 0
    local dt = math.max(0, math.min(0.1, now - (state.fadeT or now)))
    state.fadeT = now
    local cap = state.fadeCap
    if not cap or base <= cap then cap = base
    else cap = math.min(base, cap + dt * FADE_LETTERS / (DWE.EDGE_RAMP or 0.35)) end
    state.fadeCap = cap
    return cap
end
local function FadeLen(n)
    local base = FadeLenBase(n)
    local k = DWE.EdgeK and DWE.EdgeK(state) or 1
    local capped = FadeCap(base)
    if capped < base then k = math.min(k, capped / FADE_LETTERS) end
    if k < 1 then
        local L = math.max(1, math.floor(FADE_LETTERS * k + 0.5))
        -- (la lettre suivante est une espace : elle seule en fondu ne montre rien, l'ecriture
        -- semblait s'arreter apres « Welcome », puis « to » arrivait d'un coup, Nearyn 10/12)
        local seg = state.segs and state.segs[state.index or 1]
        if type(seg) == "string" then
            local nxt = Utf8Prefix(seg, n + L):sub(#Utf8Prefix(seg, n + L - 1) + 1)
            if nxt:find("^%s") then L = L + 1 end
        end
        return math.max(1, math.min(base, L))
    end
    return base
end
function FadeLenBase(n)
    local stops = state.voiced and ((state.generated and state.genStops) or (state.wmap and state.wmap.stops))
    if not stops then return FADE_LETTERS end
    local at = n
    for k = 1, (state.index or 1) - 1 do at = at + (state.lens[k] or 0) end
    -- Arret a une ponctuation (on attend la voix) : aucune lettre du mot suivant en fondu (on
    -- voyait « on » de « one » pendant l'attente : la bulle semblait bloquee sur ce mot).
    -- On alterne 1 et 2 a chaque image : la lettre d'apres est l'espace qui suit la ponctuation
    -- (rien ne se voit), mais le fondu change sans cesse. Essai : apres une longue attente au
    -- meme fondu, le jeu ne redessinait plus tout de suite a la reprise (« on » fige 0,45 s).
    if state.genWaitAt and math.abs(state.genWaitAt - at) < 1 then
        if DWE.fadeWiggle then
            state.wiggle = not state.wiggle
            return state.wiggle and 2 or 1
        end
        return 1
    end
    for _, c in ipairs(stops) do
        if c >= at then
            -- pile sur la ponctuation (attente de la voix) : meme essai qu'au-dessus
            if c - at < 1 and DWE.fadeWiggle then
                state.wiggle = not state.wiggle
                return state.wiggle and 2 or 1
            end
            return math.max(1, math.min(FADE_LETTERS, c - at))
        end
    end
    return FADE_LETTERS
end

-- Mot lu surligne (option de Storytale, decochee par defaut, et "Highlight Words" de Spoken) :
-- le mot que la bulle ecrit au rythme de la voix prend la couleur de Spoken (or sur fond
-- sombre, rouge fonce sur fond clair).
local HL_ON_DARK, HL_ON_LIGHT = "|cffffd100", "|cff9c1a1a"
-- Code couleur du mot lu : celle choisie pour le theme Personnalise (pastille "Mot lu"), sinon
-- or sur texte clair (fond sombre), rouge fonce sur texte sombre (fond clair).
local function WordColor()
    local okC, r, g = pcall(text.GetTextColor, text)
    if not okC then r, g = 1, 1 end
    local light = (r or 1) * 0.6 + (g or 1) * 0.4 > 0.5
    if styleName == "custom" and DWE.CustomWordColor then
        local c = DWE.CustomWordColor()
        if c then return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
    end
    return light and HL_ON_DARK or HL_ON_LIGHT
end
-- API publique de Spoken (docs/spoken/API.md de Spoken) : un contrat que rusty garde stable.
-- Les acces internes (SpokenEnv, champs prives des repliques) ne servent plus qu'en secours,
-- pour un Spoken plus ancien que cette API.
local function SpokenAPI()
    local api = rawget(_G, "Spoken")
    if type(api) ~= "table" or type(api.IsCompatible) ~= "function" then return nil end
    local ok, yes = pcall(api.IsCompatible, api, 1)
    return ok and yes and api or nil
end
DWE.SpokenAPI = SpokenAPI
-- Sous-titre de la replique qui parle (ou en pause), seulement si c'est bien `clip` quand il est donne.
local function SpokenCaption(clip)
    local api = SpokenAPI()
    if not (api and type(api.GetCaption) == "function") then return nil end
    local ok, cap = pcall(api.GetCaption, api)
    if not ok or type(cap) ~= "table" or type(cap.words) ~= "table" then return nil end
    if clip ~= nil and not rawequal(cap.clip, clip) then return nil end
    return cap
end
DWE.SpokenCaption = SpokenCaption
-- Debut du son de `clip` (secondes, horloge GetTime), nil si inconnu : d'apres la part du son
-- deja jouee (API publique), sinon d'apres le champ interne spokenAt (fin prevue du son).
local function ClipStart(clip, length)
    length = tonumber(length) or (type(clip) == "table" and tonumber(clip.length))
    if not (length and length > 0) then return nil end
    local cap = SpokenCaption(clip)
    if cap then
        local p = tonumber(cap.progress)
        if p then return GetTime() - p * length end
    end
    local at = type(clip) == "table" and tonumber(clip.spokenAt)
    return at and (at - length) or nil
end
DWE.SpokenClipStart = ClipStart
local function SpokenHighlightWords()
    local api = SpokenAPI()
    if api and type(api.GetCaptionOptions) == "function" then
        local ok, hl = pcall(api.GetCaptionOptions, api)
        if ok then return hl == true end
    end
    local env = rawget(_G, "SpokenEnv")
    local addon = type(env) == "table" and rawget(env, "Addon")
    if type(addon) ~= "table" then return false end
    local ok, on = pcall(function()
        local t = addon.db.profile.Transcript
        return t.Enabled ~= false and t.HighlightWord == true
    end)
    return ok and on == true
end
local function HighlightOn()
    return DialogueWheelE_BubbleHighlight == true and SpokenHighlightWords()
end
DWE.BubbleHighlightOn = HighlightOn

-- Le mot a surligner dans le morceau affiche : celui que la bulle est en train d'ecrire (nil si
-- rien a surligner). Rend son debut et sa longueur en lettres dans le morceau.
local function HighlightWord(n)
    if not (state.voiced and not state.manual and state.phase == "typing" and not state.dots) then return nil end
    if n <= 0 or not state.words or not HighlightOn() then return nil end
    local segStart = 0
    for k = 1, (state.index or 1) - 1 do segStart = segStart + (state.lens[k] or 0) end
    -- Le mot qui est en train d'apparaitre (vers le milieu du fondu), pas le dernier mot fini :
    -- la couleur suit les lettres qui naissent, sans "doublon" entre le mot colore et le fondu.
    local ahead = math.max(1, math.floor(FadeLen(n) * 0.4))
    local pos, found = segStart + math.min(n + ahead, state.lens[state.index or 1] or n), nil
    for _, w in ipairs(state.words) do
        if w.start >= pos then break end
        if w.start >= segStart then found = w end
    end
    if not found then return nil end
    return found.start - segStart, found.len
end

-- Texte du morceau avec le mot lu en couleur (ou sans couleur), et sa cle (nil : sans couleur).
local function HighlightText(seg, n)
    local at, len = HighlightWord(n)
    -- Texte avec ses propres codes (lien, couleur) : on n'y touche pas.
    if not at or seg:find("|", 1, true) then return seg, nil end
    local a = #Utf8Prefix(seg, at)
    local b = #Utf8Prefix(seg, at + len)
    return seg:sub(1, a) .. WordColor() .. seg:sub(a + 1, b) .. "|r" .. seg:sub(b + 1),
        state.index .. ":" .. at
end

-- Changement du mot surligne sans jamais montrer le texte sans son fondu, ni une bulle vide :
-- 0) la copie (quasi invisible) recoit le nouveau texte ; 1) la copie se montre par-dessus le
-- texte (le jeu peut ne la dessiner qu'une image plus tard) ; 2) le texte recoit le nouveau
-- texte, cache derriere la copie ; 3) le texte revient, la copie disparait.
-- Rend vrai si l'image est prise.
local function HighlightStep(seg, n)
    if state.hlStage and state.hlT ~= state.t then
        state.hlT = state.t
        local fade = FadeLen(n)
        if state.hlStage == 1 then
            GradientAt(ghost, n, fade)
            ghost:SetAlpha(1)
            GradientAt(text, n, fade)
            state.hlStage = 2
        elseif state.hlStage == 2 then
            GradientAt(ghost, n, fade)
            text:SetText(state.hlNext)
            GradientAt(text, n, fade)
            -- Copie bien dessinee : le texte se cache derriere elle le temps de se mettre a jour.
            local okW, gw = pcall(ghost.GetStringWidth, ghost)
            if okW and (gw or 0) > 0 then text:SetAlpha(0) end
            state.hlStage = 3
        else
            GradientAt(text, n, fade)
            text:SetAlpha(1)
            ghost:Hide()
            state.hlStage = nil
        end
        state.shownN = n
        return true
    elseif state.hlStage then
        -- Deja traite a cette image : on garde juste les fondus a jour.
        local fade = FadeLen(n)
        if ghost:IsShown() then GradientAt(ghost, n, fade) end
        GradientAt(text, n, fade)
        state.shownN = n
        return true
    end
    if n <= 0 or state.fresh then return false end
    local want, key = HighlightText(seg, n)
    if key == state.hlKey then return false end
    state.hlKey, state.hlNext, state.hlStage, state.hlT = key, want, 1, state.t
    SyncGhost()
    ghost:SetText(want)
    GradientAt(ghost, n, FadeLen(n))
    -- Presque invisible (pas 0) : le jeu prepare ainsi son dessin pour l'image suivante.
    ghost:SetAlpha(0.01)
    ghost:Show()
    return false
end

local function HighlightReset()
    state.hlKey, state.hlStage, state.hlNext, state.pgKey = nil, nil, nil, nil
    ghost:Hide()
end

-- Affichage "page entiere" (option DialogueWheelE_BubbleMode = "page") : chaque page s'affiche
-- d'un coup, des son ouverture (meme avant que la voix parte, meme sans voix). Le rythme ne change
-- pas : l'ecriture continue, invisible, et la page suivante vient au meme moment qu'en ecriture
-- progressive (avec la voix ; sans voix, temps d'ecriture puis temps de lecture). Quand une voix
-- lit, le mot qu'elle dit passe en couleur (or sur fond sombre, rouge fonce sur fond clair, ou la
-- couleur "Mot lu" du theme Personnalise), comme le narrateur de Spoken : le mot suit la position
-- de la bulle, qui suit la voix (vraies durees de Spoken, durees generees ou estimation). Couleur
-- seulement avec la case "Surligner le mot lu" de Storytale et "Highlight Words" dans Spoken
-- (sans elles : la page entiere, sans couleur). (Avant : ecriture progressive tant que la
-- voix n'etait pas partie, puis page entiere d'un coup : le passage se voyait.)
-- Mode "avance manuelle" (DialogueWheelE_BubbleMode = "manual", demande de joueur) : comme un
-- livre, chaque partie s'affiche entiere sans aucune trace de la voix (ni ecriture, ni mot colore)
-- et reste jusqu'a ce que le joueur la tourne (clic gauche ou "Texte : suite") ou revienne en
-- arriere (clic droit ou "Texte : precedent").
-- La voix de Spoken lit toute la replique : le jeu ne sait pas reprendre un son au milieu.
local function ManualMode()
    return DialogueWheelE_BubbleMode == "manual"
end
DWE.BubbleManualMode = ManualMode
local function PageMode()
    -- (avance manuelle avec la voix gardee : la page s'ecrit lettre par lettre, pas d'un coup)
    local manualPage = ManualMode() and not (DWE.ManualVoiceTyping and DWE.ManualVoiceTyping())
        and not (DWE.ManualWaitVoice and DWE.ManualWaitVoice())
    return (DialogueWheelE_BubbleMode == "page" or manualPage) and not state.dots and state.phase == "typing"
end
DWE.BubblePageMode = PageMode

-- Le mot que dit la voix dans la page affichee (debut et longueur en lettres dans la page).
local function PageWord(n)
    if not state.words then return nil end
    local segStart = 0
    for k = 1, (state.index or 1) - 1 do segStart = segStart + (state.lens[k] or 0) end
    local segEnd = segStart + (state.lens[state.index or 1] or 0)
    local pos, found = segStart + math.max(0, n), nil
    for _, w in ipairs(state.words) do
        if w.start >= segEnd then break end
        if w.start >= segStart then
            if found and w.start > pos then break end
            found = w
        end
    end
    if not found then return nil end
    return found.start - segStart, found.len
end

local function PageReveal(seg, n)
    -- Texte long qui defile : il suit la voix (la ligne lue reste a l'ecran), tant que le joueur
    -- n'a pas fait defiler lui-meme.
    if scroll.max > 0 and not scroll.user and state.voiced and (state.total or 0) > 0 then
        local want = (n or 0) / state.total * (scroll.full or 0) - (scroll.full - scroll.max) * 0.4
        want = math.max(0, math.min(scroll.max, want))
        want = DWE.BubbleScrollSnap and DWE.BubbleScrollSnap(want) or want
        if math.abs(want - scroll.target) > 1 then
            scroll.target = want
            DWE.BubbleApplyScroll()
        end
    end
    -- Passage a « page entiere » pendant l'ecriture : les lignes de l'ecriture progressive
    -- restaient figees par-dessus le texte un moment ; on les retire tout de suite.
    if state.customShown == "soft" and DWE.BubbleHideBufs then DWE.BubbleHideBufs() end
    if DWE.BubbleHideTails then DWE.BubbleHideTails() end
    local want, key = seg, "plain"
    local at, len
    if state.voiced and not state.manual and not ManualMode() then at, len = PageWord(n) end
    if at and not seg:find("|", 1, true) and HighlightOn() then
        local a, b = #Utf8Prefix(seg, at), #Utf8Prefix(seg, at + len)
        want = seg:sub(1, a) .. WordColor() .. seg:sub(a + 1, b) .. "|r" .. seg:sub(b + 1)
        key = state.index .. ":" .. at
    end
    if key ~= state.pgKey then
        -- (Tout le texte est visible : le changer d'un coup ne montre rien de plus.)
        state.hlKey, state.hlStage, state.hlNext = nil, nil, nil
        ghost:Hide()
        state.pgKey = key
        text:SetText(want)
    end
    state.fresh = nil
    text:SetAlpha(1)
    bubble:DWEWaitHide(false)
    if hasGradient then text:SetAlphaGradient((state.lens[state.index] or Utf8Len(seg)) + FADE_LETTERS + 1, 1) end
    state.shownN = n
end

-- Ecriture SANS le fondu du jeu (SetAlphaGradient). Avec lui, apres une pause de la voix, le jeu
-- ne redessinait plus le texte pendant ~0,45 s (« on » fige puis « one may » d'un coup ; le
-- journal montrait pourtant les lettres avancer). Prouve en jeu le 25/11 (/storytale sansfondu).
-- Ici : le texte deja ecrit est pose tel quel, avec les retours a la ligne calcules d'avance
-- (sinon un mot en cours sautait a la ligne suivante en grandissant), et la lettre qui arrive
-- apparait en fondu grace a deux petites lettres a part, placees au bout du texte.
DWE.noGradient = true
local measure = holder:CreateFontString(nil, "OVERLAY")
measure:Hide()
if measure.SetWordWrap then measure:SetWordWrap(false) end
local tails = {}
for i = 1, FADE_LETTERS do
    local t = holder:CreateFontString(nil, "OVERLAY")
    t:SetJustifyH("LEFT")
    t:SetJustifyV("TOP")
    if t.SetWordWrap then t:SetWordWrap(false) end
    t:Hide()
    tails[i] = t
end
function DWE.BubbleHideTails() for _, t in ipairs(tails) do t:Hide() end end
local function CopyLook(fs)
    pcall(function()
        local f, size, flags = text:GetFont()
        if f and size then fs:SetFont(f, size, flags or "") end
    end)
    pcall(function() fs:SetTextColor(text:GetTextColor()) end)
    pcall(function() fs:SetShadowOffset(text:GetShadowOffset()) end)
    pcall(function() fs:SetShadowColor(text:GetShadowColor()) end)
end
local function Width(s)
    measure:SetText(s ~= "" and s or " ")
    local ok, w = pcall(measure.GetUnboundedStringWidth or measure.GetStringWidth, measure)
    if s == "" then return 0 end
    return (ok and type(w) == "number") and w or 0
end
local function LineHeight()
    measure:SetText("Ag")
    local ok1, h1 = pcall(measure.GetStringHeight, measure)
    measure:SetText("Ag\nAg")
    local ok2, h2 = pcall(measure.GetStringHeight, measure)
    h1, h2 = ok1 and h1 or 14, ok2 and h2 or 30
    local lh = h2 - h1
    return (lh and lh > 4) and lh or h1
end
-- Le texte avec ses retours a la ligne (une espace remplacee par "\n" : meme longueur, les
-- positions des lettres ne bougent pas). Garde tant que texte, largeur et police ne changent pas.
local function Wrapped(seg)
    local okW, width = pcall(text.GetWidth, text)
    width = (okW and type(width) == "number" and width > 0) and width or 300
    local okF, face, size = pcall(text.GetFont, text)
    local key = seg .. "\0" .. math.floor(width) .. "\0" .. tostring(okF and face) .. tostring(okF and size)
    if state.wrapKey == key then return state.wrapText end
    CopyLook(measure)
    local out, line, pos, eats = {}, "", 1, {}
    for at, word, after in seg:gmatch("()(%S+)()") do
        local gap = seg:sub(pos, at - 1)
        for pi, piece in ipairs(CJKPieces(word)) do
            local sep = pi == 1 and gap or ""
            local cand = line == "" and piece or (line .. sep .. piece)
            -- (petite marge : la bulle est taillee a la largeur du texte + 4 ; sans elle, « paladin. »
            -- passait seul a la ligne chez Nara alors que le jeu le gardait sur la meme ligne)
            if line ~= "" and Width(cand) > width + 3 then
                if sep ~= "" then
                    -- retour a la ligne a la place de la premiere espace (meme longueur)
                    out[#out + 1] = "\n" .. sep:sub(2)
                    eats[#eats + 1] = true
                else
                    -- entre deux caracteres chinois : retour a la ligne ajoute (rien n'est remplace)
                    out[#out + 1] = "\n"
                    eats[#eats + 1] = false
                end
                line = piece
            else
                out[#out + 1] = sep
                line = cand
            end
            out[#out + 1] = piece
        end
        pos = after
    end
    out[#out + 1] = seg:sub(pos)
    state.wrapKey, state.wrapText, state.lineH = key, table.concat(out), LineHeight()
    state.wrapEats = eats
    for _, t in ipairs(tails) do CopyLook(t) end
    return state.wrapText
end
DWE.BubbleWrapped = Wrapped
DWE.BubbleLineHeight = LineHeight
local function HideTails()
    for _, t in ipairs(tails) do t:Hide() end
    state.tailKey = nil
end
DWE.BubbleHideTails = HideTails
-- Lettres qui arrivent : le meme fondu que celui du jeu (les FADE_LETTERS lettres suivantes, de
-- plus en plus transparentes), refait avec des lettres a part. Il glisse en continu avec la part
-- de lettre deja ecrite : pas de saut d'une lettre a l'autre. Positions calculees une fois par
-- lettre ecrite (mesure du texte de la ligne), transparences a chaque image.
local function PlaceTails(shown, n, frac, fade)
    if state.tailKey ~= shown .. "\0" .. fade then
        state.tailKey = shown .. "\0" .. fade
        local w = state.wrapText or ""
        local rest = w:sub(#shown + 1)
        local lineStart = shown:match(".*\n()") or 1
        local line = shown:sub(lineStart)
        local _, lines = shown:gsub("\n", "")
        local lh = state.lineH or 14
        local k, i = 0, 1
        state.tailPos = {}
        while k < fade and i <= #rest do
            local ch = rest:match("^[%z\1-\127\194-\244][\128-\191]*", i)
            if not ch or ch == "" then break end
            i = i + #ch
            k = k + 1
            if ch == "\n" then
                lines, line = lines + 1, ""
            else
                local t = tails[k]
                if t and not ch:find("^%s") then
                    t:ClearAllPoints()
                    t:SetPoint("TOPLEFT", text, "TOPLEFT", Width(line), -lines * lh)
                    t:SetText(ch)
                    state.tailPos[k] = true
                end
                line = line .. ch
            end
        end
        for j = 1, #tails do if not state.tailPos[j] then tails[j]:Hide() end end
    end
    for k, on in pairs(state.tailPos or {}) do
        local t = tails[k]
        local a = 1 - (k - frac) / math.max(1, fade)
        if on and a > 0.01 then
            t:SetAlpha(math.min(1, a))
            t:Show()
        else
            t:Hide()
        end
    end
end
-- Ecriture fluide SANS aucun fondu du jeu (25/11) : le fondu de Blizzard avance lettre par lettre
-- (a-coups) et se figeait apres les pauses. Ici, chaque ligne est un texte du jeu ordinaire,
-- affiche tel quel (meme police, meme rendu : le meme visuel) ; la ligne en cours est
-- devoilee au pixel pres par une fenetre qui s'elargit en continu, et son bord est adouci par
-- quelques bandes de plus en plus transparentes (des copies exactes de la ligne, decoupees) :
-- le meme fondu que celui du jeu, mais qui glisse au lieu de sauter de lettre en lettre.
local SOFT_BANDS, SOFT_WIDTH = 6, 26 -- bandes du bord adouci, largeur totale (pixels)
local SOFT_MAXBANDS = 40 -- une par lettre en fondu (deux lignes), plus la partie nette
local soft = { lines = {}, bands = {} }
DWE.bubbleSoft = soft
local function SoftLine(i)
    local fs = soft.lines[i]
    if not fs then
        fs = holder:CreateFontString(nil, "OVERLAY")
        fs:SetJustifyH("LEFT")
        fs:SetJustifyV("TOP")
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        soft.lines[i] = fs
    end
    return fs
end
local function SoftClip(i)
    local c = soft.bands[i]
    if not c then
        local f = CreateFrame("Frame", nil, holder)
        if f.SetClipsChildren then f:SetClipsChildren(true) end
        f:SetFrameLevel(holder:GetFrameLevel() + 1)
        local fs = f:CreateFontString(nil, "OVERLAY")
        fs:SetJustifyH("LEFT")
        fs:SetJustifyV("TOP")
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        c = { f = f, fs = fs }
        soft.bands[i] = c
    end
    return c
end
local function HideSoft()
    for _, fs in pairs(soft.lines) do fs:Hide() end
    for _, c in pairs(soft.bands) do c.f:Hide() end
    soft.key, soft.cur = nil, nil
    if state.customShown == "soft" then state.customShown = nil end
    text:Show()
end
-- (tests) lignes dessinees a part encore affichees
function DWE.BubbleExtraLinesShown()
    local n = 0
    for _, t in ipairs(tails) do if t:IsShown() then n = n + 1 end end
    for _, fs in pairs(soft.lines) do if fs:IsShown() then n = n + 1 end end
    return n
end
local HideBufs = HideSoft -- (ancien nom, encore appele ailleurs)
DWE.BubbleHideBufs = HideSoft
-- Lignes du texte et largeur de chaque debut de ligne (mesurees une fois par texte).
local function SoftSetup(seg)
    local w = Wrapped(seg)
    local key = tostring(state.wrapKey) .. (DWE.BubbleCentered() and "|c" or "")
    if soft.key == key then return end
    soft.key = key
    soft.rows = {}
    local lh = state.lineH or 14
    local i, start = 0, 1
    for line in (w .. "\n"):gmatch("([^\n]*)\n") do
        i = i + 1
        local fs = SoftLine(i)
        CopyLook(fs)
        fs:SetText(line)
        fs:Hide()
        local k = 0
        for _ in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do k = k + 1 end
        -- (+1 : l'espace remplacee par le retour a la ligne ; rien entre deux caracteres chinois)
        local eat = not (state.wrapEats and state.wrapEats[i] == false)
        soft.rows[i] = { text = line, start = start, chars = k, y = -(i - 1) * lh, eat = eat }
        start = start + k + (eat and 1 or 0)
    end
    for j = i + 1, #soft.lines do soft.lines[j]:Hide() end
    -- largeurs cumulees (prefixes exacts)
    local widest = 0
    for _, r in ipairs(soft.rows) do
        r.cum = { [0] = 0 }
        local acc, k = "", 0
        for ch in r.text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            k = k + 1
            acc = acc .. ch
            r.cum[k] = Width(acc)
        end
        widest = math.max(widest, r.cum[k] or 0)
    end
    -- Texte centre (bulle de GW2 UI) : chaque ligne decalee de la moitie de la place qui lui reste.
    local centered = DWE.BubbleCentered()
    local okW, tw = pcall(text.GetWidth, text)
    local full = (okW and type(tw) == "number" and tw > widest) and tw or widest
    for i, r in ipairs(soft.rows) do
        r.x = centered and math.floor((full - (r.cum[r.chars] or 0)) / 2 + 0.5) or 0
        local fs = soft.lines[i]
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", text, "TOPLEFT", r.x, r.y)
    end
    for b = 1, SOFT_MAXBANDS do CopyLook(SoftClip(b).fs) end
    soft.sp = math.max(0, Width("a a") - Width("aa")) -- largeur d'un espace
end
-- pos : lettre en cours (avec sa part deja ecrite), dans le texte avec retours a la ligne ;
-- limit : derniere lettre que le bord adouci peut toucher (pause a une ponctuation).
-- Ligne avec le mot lu en couleur (codes de couleur : la largeur des lettres ne change pas).
local function SoftColored(row, hlAt, hlLen)
    if not hlAt or row.text:find("|", 1, true) then return row.text end
    local rel = hlAt - (row.start - 1)
    if rel < 0 or rel >= row.chars then return row.text end
    local a = #Utf8Prefix(row.text, rel)
    local b = #Utf8Prefix(row.text, math.min(row.chars, rel + hlLen))
    return row.text:sub(1, a) .. WordColor() .. row.text:sub(a + 1, b) .. "|r" .. row.text:sub(b + 1)
end
local function SoftShow(pos, limit, hlAt, hlLen)
    local row, ri
    for i, r in ipairs(soft.rows) do
        -- (ligne suivante des que sa 1re lettre commence, comme le cadre : avant, la fin de ligne
        -- gardait la main le temps d'une lettre de plus et tout se figeait)
        if pos < r.start + r.chars + (r.eat and 1 or 0) - 1 or i == #soft.rows then row, ri = r, i break end
    end
    if not row then return end
    for i, r in ipairs(soft.rows) do
        local fs = soft.lines[i]
        if i < ri then
            if fs:GetText() ~= r.text then fs:SetText(r.text) end
            fs:SetAlpha(1)
            fs:Show()
        else fs:Hide() end
    end
    local shownText = SoftColored(row, hlAt, hlLen)
    local col = math.max(0, math.min(row.chars, pos - row.start + 1))
    local c0 = math.floor(col)
    local x = row.cum[c0] + (col - c0) * ((row.cum[math.min(row.chars, c0 + 1)] or row.cum[c0]) - row.cum[c0])
    -- Espace avale en fin de ligne : le bord continue d'avancer a travers lui. Avant, x restait
    -- bloque en fin de ligne le temps de cet espace : les dernieres lettres et le debut de la
    -- ligne suivante se figeaient ~0,1 s puis sautaient (« in | book », « he|re », toutes les
    -- fins de ligne ; reproduit hors du jeu par le balayage de fluidite des tests).
    if row.eat and soft.sp then
        x = x + math.max(0, math.min(1, pos - row.start + 1 - row.chars)) * soft.sp
    end
    -- (limite fractionnaire : le bord adouci, quand il est raccourci pres d'une ponctuation,
    -- avance au pixel avec l'ecriture au lieu de sauter d'une lettre entiere a la fois ; on
    -- voyait « League », « might » avancer par crans, Nearyn 10/12)
    local lc = math.max(0, math.min(row.chars, (limit or math.huge) - row.start + 1))
    local l0 = math.floor(lc)
    local xmax = (row.cum[l0] or x) + (lc - l0) * ((row.cum[math.min(row.chars, l0 + 1)] or row.cum[l0] or x) - (row.cum[l0] or x))
    local lh = state.lineH or 14
    -- Bord adouci LETTRE PAR LETTRE : chaque lettre a sa propre transparence, toute la lettre
    -- a la fois (avant, des bandes de pixels coupaient les lettres : le « b » de « nab » en
    -- cours se lisait « l » un instant, Nearyn 10/12). Meme profil qu'avant (SOFT_WIDTH pixels
    -- apres la position), et la limite (ponctuation) estompe la lettre au lieu de la couper.
    local used = 0
    local function Band(r, x0, x1, a, t)
        if x1 - x0 < 0.5 or a <= 0.02 then return end
        used = used + 1
        local c = SoftClip(used)
        c.f:ClearAllPoints()
        c.f:SetPoint("TOPLEFT", text, "TOPLEFT", x0 + (r.x or 0), r.y + 2)
        c.f:SetSize(x1 - x0, lh + 4)
        c.fs:ClearAllPoints()
        c.fs:SetPoint("TOPLEFT", text, "TOPLEFT", r.x or 0, r.y)
        if c.fs:GetText() ~= t then c.fs:SetText(t) end
        c.f:SetAlpha(math.min(1, a))
        c.f:Show()
        c.fs:Show()
    end
    local function Letters(r, t, off, lim)
        -- off : position du bord (x) dans les coordonnees de cette ligne ; lim : limite en pixels
        local solidEnd = 0
        for j = 1, r.chars do
            local l0, l1 = r.cum[j - 1] or 0, r.cum[j] or 0
            local a = 1 - ((l0 + l1) / 2 - off) / SOFT_WIDTH
            if a >= 0.999 and l1 <= lim then solidEnd = l1
            else
                if a <= 0.02 or l0 >= lim then break end
                local w = math.max(0.5, l1 - l0)
                a = math.min(1, a) * math.max(0, math.min(1, (lim - l0) / w))
                Band(r, l0, l1, a, t)
            end
        end
        return solidEnd
    end
    local solid = Letters(row, shownText, x, math.max(x, xmax))
    if solid > 0 then
        used = used + 1
        local c = SoftClip(used)
        c.f:ClearAllPoints()
        c.f:SetPoint("TOPLEFT", text, "TOPLEFT", (row.x or 0), row.y + 2)
        c.f:SetSize(solid, lh + 4)
        c.fs:ClearAllPoints()
        c.fs:SetPoint("TOPLEFT", text, "TOPLEFT", row.x or 0, row.y)
        if c.fs:GetText() ~= shownText then c.fs:SetText(shownText) end
        c.f:SetAlpha(1)
        c.f:Show()
        c.fs:Show()
    end
    -- Fin de ligne : le bord continue au debut de la ligne suivante.
    local nxt = soft.rows[ri + 1]
    local rowW = row.cum[row.chars] or 0
    if nxt and limit then
        local lc2 = math.max(0, math.min(nxt.chars, limit - nxt.start + 1))
        local m0 = math.floor(lc2)
        local xmax2 = (nxt.cum[m0] or 0) + (lc2 - m0) * ((nxt.cum[math.min(nxt.chars, m0 + 1)] or nxt.cum[m0] or 0) - (nxt.cum[m0] or 0))
        local off2 = x - rowW - (row.eat and soft.sp or 0)
        if xmax2 > 0.5 then Letters(nxt, SoftColored(nxt, hlAt, hlLen), off2, xmax2) end
    end
    for i, c in pairs(soft.bands) do if i > used then c.f:Hide() end end
    soft.cur = { ri = ri, n = row.start - 1 + c0 }
end
-- Ce qui se lit dans la bulle (lettres nettes) : tests, journal.
function DWE.BubbleVisibleText()
    if state.customShown ~= "soft" or not soft.cur or not soft.rows then return nil, false end
    local parts = {}
    for i = 1, soft.cur.ri - 1 do parts[#parts + 1] = soft.rows[i].text end
    local r = soft.rows[soft.cur.ri]
    if not r then return table.concat(parts, "\n"), true end
    local cur = ""
    local k = 0
    for ch in r.text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if k >= soft.cur.n - (r.start - 1) then break end
        cur = cur .. ch
        k = k + 1
    end
    parts[#parts + 1] = cur
    return table.concat(parts, "\n"), true
end
local function CustomReveal(seg, n)
    SoftSetup(seg)
    if state.customShown ~= "soft" then
        state.customShown = "soft"
        text:Hide()
    end
    -- (position affichee avec sa fraction, passages a la ligne compris : sinon la lettre
    -- en cours restait bloquee entre deux crans pendant la compensation)
    local typed = math.max(n, math.min(n + 1, state.shownPos or state.typed or n))
    local fade = hasGradient and FadeLen(n) or 0
    -- Mot lu surligne (option) : en couleur dans la ligne, toujours au meme rendu.
    local hlAt, hlLen
    if HighlightOn() then hlAt, hlLen = HighlightWord(n) end
    SoftShow(typed, typed + fade, hlAt, hlLen)
end
-- Fin de la page : toutes les lignes nettes (memes textes que pendant l'ecriture : rien ne bouge).
local function SoftFinish(seg)
    if state.customShown ~= "soft" then return false end
    SoftSetup(seg)
    for i in ipairs(soft.rows) do soft.lines[i]:SetAlpha(1) soft.lines[i]:Show() end
    for _, c in pairs(soft.bands) do c.f:Hide() end
    soft.cur = { ri = #soft.rows + 1, n = 0 }
    return true
end

-- Fin du 1er mot : le bord adouci (lettres suivantes en fondu) s'ouvre en EDGE_RAMP s au lieu
-- d'un coup ; sinon « ome » de « Welcome » (ou le mot suivant) apparaissait d'un bloc en fondu
-- au moment ou le dessin lettre par lettre s'arretait (Nearyn 10/12).
DWE.EDGE_RAMP = 0.35
function DWE.EdgeK(st)
    if not st.firstLen then return 1 end
    if not st.edgeAt then return 0 end
    return math.max(0, math.min(1, ((st.age or 0) - st.edgeAt) / DWE.EDGE_RAMP))
end
local bubWraps
local function Reveal()
    local seg = state.segs[state.index] or ""
    local n = math.floor(state.typed or 0)
    state.shownPos = nil
    -- (passages a la ligne sans arret, voir DWE.SkipWraps ; coupures mesurees comme le jeu)
    if hasGradient and state.phase == "typing" and not state.dots and not PageMode() and DWE.NewSoftWriter then
        bubWraps = bubWraps or DWE.NewSoftWriter(text, bubble)
        local okW, wr = pcall(bubWraps.Wraps, seg)
        if okW then
            -- (durees generees : leur calage, deja valide, garde les espaces ; Theridran)
            local gaps = state.generated and DWE.WrapGaps(wr) or DWE.TextGaps(seg, wr)
            state.shownPos = DWE.SkipGaps(state.typed or 0, gaps, state.lens and state.lens[state.index])
            n = math.floor(state.shownPos)
        end
    end
    -- 1re lettre en train de se dessiner (voir StartSegment) : elle seule, sur la copie du texte,
    -- de plus en plus nette. Le fondu du jeu avance par lettres entieres : une lettre qui se
    -- dessine passe par l'opacite. Le texte, deja pret derriere (fondu a 1 lettre), prend le
    -- relais sans rien changer a l'image quand la lettre est entiere.
    local drawing = state.startFade and (state.typed or 0) < (state.firstLen or state.firstW or 1) and state.phase == "typing"
        and (state.index or 1) == 1 and not PageMode()
    if drawing and hasGradient then
        -- 1er mot : vrai texte cache ; ghost2 = les lettres deja entieres (opaques), ghost = la
        -- lettre en cours SEULE, avec sa transparence. Deux essais rejetes (Nearyn 09/12) :
        -- lettre posee a la largeur des lettres d'avant (« se recale » : l'espacement entre deux
        -- lettres n'y etait pas) ; mot entier sous les lettres entieres (leurs bords redessines
        -- deux fois, « scintillement »). Position = celle de la lettre dans le mot jusqu'a elle :
        -- largeur de ce mot moins celle de la lettre seule (espacement compris).
        local typed = state.typed or 0
        local whole = math.floor(typed)
        if state.drawText ~= whole then
            SyncCopy(ghost2); SyncCopy(ghost)
            local done = Utf8Prefix(seg, whole)
            local upto = Utf8Prefix(seg, whole + 1)
            local letter = string.sub(upto, #done + 1)
            ghost:SetText(upto)
            local wUpto = ghost:GetStringWidth() or 0
            ghost:SetText(letter)
            local x = math.max(0, wUpto - (ghost:GetStringWidth() or 0))
            ghost:SetAlphaGradient(100000, 1)
            ghost:ClearAllPoints()
            ghost:SetPoint("TOPLEFT", text, "TOPLEFT", x, 0)
            if whole > 0 then
                ghost2:SetText(done)
                ghost2:SetAlphaGradient(100000, 1)
                ghost2:ClearAllPoints()
                ghost2:SetPoint("TOPLEFT", text, "TOPLEFT", 0, 0)
                ghost2:SetAlpha(1)
                ghost2:Show()
            else
                ghost2:Hide()
            end
            state.drawText = whole
        end
        -- (vrai texte invisible mais tenu a jour : mesure de fluidite, passage sans saut ensuite)
        GradientAt(text, math.max(1, whole), FadeLen(math.max(1, whole)))
        text:SetAlpha(0)
        ghost:SetAlpha(math.max(0.01, typed - whole))
        ghost:Show()
        bubble:DWEWaitHide(state.fresh and true or false)
        state.shownN = nil
        return
    end
    if state.drawText then
        state.drawText, state.startFade = nil, nil
        state.edgeAt = state.age or 0
        ghost:Hide(); ghost2:Hide()
        SyncGhost()
        text:SetAlpha(1)
        state.shownN = nil
    end
    if PageMode() then PageReveal(seg, n) return end
    if state.pgKey then
        -- On quitte la page entiere (option changee) : texte sans couleur, l'ecriture reprend.
        HighlightReset()
        text:SetText(seg)
        state.shownN = nil
    end
    if DWE.noGradient and state.phase == "typing" and not state.dots and n > 0 and not state.fresh then
        state.shownN = n
        text:SetAlpha(1)
        bubble:DWEWaitHide(false)
        HideTails()
        CustomReveal(seg, n)
        return
    end
    HideTails()
    if state.customShown == "soft" then HideSoft() end
    if state.customShown then
        -- retour au chemin du fondu du jeu (surlignage, points de suspension...) : texte entier
        state.customShown, state.shownN = nil, nil
        text:SetText(seg)
    end
    if hasGradient and state.phase == "typing" and not state.dots and HighlightStep(seg, n) then return end

    if n == state.shownN then
        -- Le jeu peut effacer le fondu quand la bulle devient visible : le texte entier se
        -- voyait jusqu'a la lettre suivante. On le remet a chaque image (sans toucher au texte).
        -- (/storytale fondu : essai sans ce rappel a chaque image, pour comparer)
        if hasGradient and not state.dots and state.phase == "typing" and n > 0 and not DWE.noFadeRepeat and not DWE.noGradient then GradientAt(text, n, FadeLen(n)) end
        return
    end
    state.shownN = n
    -- Rien d'ecrit encore (on attend la voix) : texte cache. Un fondu qui commence a 0 lettre
    -- montrait tout le texte d'un coup pendant l'attente, avant qu'il ne s'ecrive.
    -- Juste apres un nouveau texte, le fondu du jeu n'est applique qu'a l'image suivante : le
    -- texte entier se voyait une fraction de seconde. On attend cette image, cache.
    local show = n > 0 and not state.fresh
    text:SetAlpha(show and 1 or 0)
    bubble:DWEWaitHide(not show and (state.index or 1) <= 1)
    -- Image cachee du debut de page : le mot lu prend deja sa couleur (sinon il apparaissait en
    -- blanc puis passait en couleur une image plus tard).
    if state.fresh and hasGradient and state.phase == "typing" and not state.dots and n > 0 and HighlightOn() then
        local want, key = HighlightText(state.segs[state.index] or "", n)
        if key then text:SetText(want) state.hlKey = key end
    end
    if state.dots then
        -- Points de suspension : un point net apres l'autre (pas de fondu), place gardee.
        -- La bulle est taillee pour "..." : texte cale a gauche, les points s'ajoutent un a un.
        if hasGradient then text:SetAlphaGradient(100, 1) end
        text:SetText(Utf8Prefix(seg, n))
    elseif hasGradient and not DWE.noGradient then
        GradientAt(text, n, FadeLen(n))
    else
        -- (aussi /storytale sansfondu : essai sans le fondu du jeu, lettres posees une a une)
        if hasGradient then text:SetAlphaGradient(100000, 1) end
        text:SetText(Utf8Prefix(seg, n))
    end
end

local function StartSegment(i)
    local seg = state.segs[i]
    -- Premiere lettre tout de suite, a chaque page : la page apparait avec son texte apres une
    -- seule image cachee (le jeu n'applique le fondu d'un nouveau texte qu'a l'image suivante).
    -- (Les pages suivantes partaient de 0 lettre : bulle vide 3 ou 4 images, mesure en video.)
    state.index, state.phase, state.typed, state.shownN, state.customShown = i, "typing", 1, nil, nil
    -- Debut de replique avec Spoken (machine a ecrire) : la 1re lettre se dessine en fondu pendant
    -- que Spoken lance sa voix (~0,5 s sur une page de quete, ou il attend que la page soit sure),
    -- au lieu d'ecrire des lettres avant elle (Nearyn 09/12 : rien de lisible avant la voix, ni
    -- bulle cachee, ni bulle vide).
    state.startFade, state.holdFirst = nil, nil
    if state.drawText then state.drawText = nil ghost:Hide() ghost2:Hide() end
    if i == 1 and not state.dots and not state.manual and not ManualMode() and not PageMode()
        and type(rawget(_G, "Spoken")) == "table" then
        state.typed, state.startFade, state.preVoice, state.holdFirst, state.vAt = 0, true, true, true, nil
        -- (lettres du 1er mot, au plus FIRST_WORD_MAX : elles se dessinent une a une, en fondu,
        -- pendant toute l'attente de la voix)
        local word = (state.segs[i] or ""):match("^%s*([^%s%p]+)") or ""
        state.firstW = math.max(1, math.min(DWE.FIRST_WORD_MAX or 4, Utf8Len(word)))
        state.firstLen = math.max(1, Utf8Len(word))
    end
    HideTails()
    HideSoft()
    HighlightReset() -- FitTo remet le texte sans couleur
    -- (Ecriture de Storytale : ses lignes s'affichent des la premiere image, pas besoin
    -- d'attendre ; sans ca, la bulle restait vide une image entre deux pages.)
    state.fresh = not (DWE.noGradient and i > 1) or nil
    FitTo(seg, seg)
    Reveal()
end

local function FinishTyping()
    local seg = state.segs[state.index] or ""
    local len = state.lens[state.index] or Utf8Len(seg)
    state.phase, state.readT = "reading", 0
    state.duration = math.max(READ_MIN, math.min(READ_MAX, len * READ_PER_CHAR))
    state.typed = len
    HighlightReset() -- page finie : plus de mot surligne
    text:SetAlpha(1)
    bubble:DWEWaitHide(false)
    HideTails()
    if DWE.noGradient and SoftFinish(seg) then return end
    HideSoft()
    state.customShown = nil
    text:SetText((DWE.noGradient and state.wrapText and state.wrapKey and state.wrapKey:sub(1, #seg) == seg) and state.wrapText or seg)
    if hasGradient then text:SetAlphaGradient(len + FADE_LETTERS + 1, 1) end
end

-- Avance manuelle : la partie s'affiche comme en "Tout d'un coup" (texte entier mis en page par
-- le jeu). FinishTyping passait par les lignes de l'ecriture progressive, coupees pour une autre
-- largeur : en jeu, le texte de la 2e partie depassait du bas de la bulle (vu le 27/11).
function DWE.BubbleManualShow()
    -- (voix gardee : la page n'est plus dessinee en "page entiere" ; on la finit comme la machine
    -- a ecrire, sinon elle restait figee sur ses premieres lettres)
    if DWE.ManualVoiceTyping and DWE.ManualVoiceTyping() then
        FinishTyping()
        return
    end
    Reveal()
    state.phase, state.readT = "reading", 0
    state.typed = state.lens[state.index] or Utf8Len(state.segs[state.index] or "")
end

local function Advance()
    -- (avance manuelle avec la voix gardee : la page suivante suit encore la voix)
    if not (ManualMode() and DWE.ManualVoiceTyping and DWE.ManualVoiceTyping()) then
        state.manual = true -- le joueur prend la main : on ne suit plus la voix
    end
    state.paused = nil
    if state.phase == "typing" and ManualMode() and not state.dots then
        DWE.BubbleManualShow()
    elseif state.phase == "typing" then
        FinishTyping()
    elseif state.phase == "reading" and state.index < #state.segs then
        StartSegment(state.index + 1)
    end
end

--------------------------------------------------------------------------------
-- Synchronisation avec la voix de Spoken
--------------------------------------------------------------------------------
-- Spoken indique la replique en cours (Spoken:GetNowPlaying) : son texte, sa duree et son
-- heure de fin. Si c'est le texte de la bulle, la part de texte ecrite suit la part de la
-- voix deja prononcee. Spoken n'a pas de vraie pause ("Stop" coupe, "Rejouer" recommence) :
-- pendant un arret, l'ecriture attend ; a la reprise, elle reprend quand la voix la rattrape.

local function SpokenInstalled()
    return type(rawget(_G, "Spoken")) == "table"
end

local function Normalize(s)
    s = s:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return (s:gsub("[%s%p%c]", ""))
end

local function SameText(st, clipText)
    if type(clipText) ~= "string" or IsSecret(clipText) or not st.norm or st.norm == "" then return false end
    local theirs = Normalize(clipText)
    local n = math.min(24, #st.norm, #theirs)
    if n < 6 then return false end
    return theirs:find(st.norm:sub(1, n), 1, true) ~= nil or st.norm:find(theirs:sub(1, n), 1, true) ~= nil
end

-- Part prononcee (0 a 1) de la replique Spoken qui correspond a la bulle ; "hold" si Spoken
-- est a l'arret ; nil si Spoken ne lit pas ce texte.
-- Position des mots dans le texte affiche, en lettres depuis le debut (pour retrouver le mot
-- que lit la voix).
-- Pauses de la voix apres un point, une virgule ou un retour a la ligne (en lettres), comme les
-- sous-titres de Spoken : la bulle marque un temps au meme endroit que la voix au lieu de
-- prendre de l'avance a chaque phrase.
-- Valeurs ajustees (24/11) sur ~20 000 repliques de Spoken (quetes Alliance, Horde, partagees
-- et dialogues) dont on connait les vrais temps des mots. Ecart moyen bulle/voix, sur des
-- repliques mises de cote : ~0,5 s avant, ~0,33 s apres (dialogues : 0,38 -> 0,28 s).
DWE.SYNC_STOP, DWE.SYNC_COMMA, DWE.SYNC_LINE, DWE.SYNC_PARA, DWE.SYNC_PAGE = 5, 7, 10, 9, 6
DWE.SYNC_DASH = 6
-- Temps fixe en plus de chaque mot (en lettres) : un mot court prend proportionnellement plus
-- de temps a dire qu'un long.
DWE.SYNC_WORD = 1
-- En plus, quand un nouveau paragraphe ouvre une nouvelle page.
DWE.SYNC_PARA_PAGE = 0
-- Douceur des arrets et reprises aux pauses (secondes).
DWE.SYNC_EASE = 0.1
-- En plus, a la deuxieme page tournee, puis a chacune des suivantes (inutile d'apres les mesures).
DWE.SYNC_PAGE_LATER, DWE.SYNC_PAGE_NEXT = 0, 0
local SYNC_MARK = { ["."] = "stop", ["!"] = "stop", ["?"] = "stop", ["\226\128\166"] = "stop",
    ["\227\128\130"] = "stop", ["\239\188\129"] = "stop", ["\239\188\159"] = "stop",
    [","] = "comma", [";"] = "comma", [":"] = "comma", ["\239\188\140"] = "comma",
    ["\227\128\129"] = "comma", ["\239\188\155"] = "comma", ["\239\188\154"] = "comma",
    ["-"] = "dash", ["\226\128\148"] = "dash", ["\226\128\147"] = "dash" }
local SYNC_CLOSE = { ['"'] = true, ["'"] = true, [")"] = true, ["]"] = true, ["\194\187"] = true,
    ["\226\128\157"] = true, ["\226\128\153"] = true, ["\227\128\141"] = true,
    ["\227\128\143"] = true, ["\239\188\137"] = true }
local function PauseAfter(word, newline)
    local chars = {}
    for ch in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
    local i = #chars
    while i > 1 and SYNC_CLOSE[chars[i]] do i = i - 1 end
    local mark = SYNC_MARK[chars[i] or ""]
    if mark == "stop" or newline then return DWE.SYNC_STOP end
    if mark == "comma" then return DWE.SYNC_COMMA end
    if mark == "dash" and i > 1 then return DWE.SYNC_DASH end
    return 0
end

local function BuildWords(pieces)
    local words, offset = {}, 0
    for pi, piece in ipairs(pieces) do
        for at, word, after in piece:gmatch("()(%S+)()") do
            local newline = piece:match("^%s*", after):find("\n") ~= nil
            words[#words + 1] = { start = offset + Utf8Len(piece:sub(1, at - 1)), len = Utf8Len(word),
                pause = PauseAfter(word, newline) }
        end
        -- Fin d'une page de la bulle : la page suivante efface le texte que la voix finit
        -- peut-etre de lire. On garde une marge avant de tourner la page.
        if words[#words] and pi < #pieces then
            local w = words[#words]
            -- Des la deuxieme page tournee, la voix prend un peu plus son temps : un peu plus
            -- d'attente a chacune (meme regle pour tout texte, quelle que soit sa longueur).
            w.pause = math.max(w.pause or 0, DWE.SYNC_STOP) + DWE.SYNC_PAGE
                + (pi >= 3 and DWE.SYNC_PAGE_NEXT or pi == 2 and DWE.SYNC_PAGE_LATER or 0)
            w.pageEnd = true
        end
        offset = offset + Utf8Len(piece)
    end
    return words, offset
end

-- Les sauts de ligne sont retires du texte de la bulle, mais la voix y marque un vrai temps
-- (surtout entre deux paragraphes) : on les reprend dans le texte d'origine, mot pour mot.
local function AddLineBreaks(words, raw)
    if type(raw) ~= "string" then return end
    raw = raw:gsub("\r", "")
    local count = 0
    for _ in raw:gmatch("%S+") do count = count + 1 end
    if count ~= #words then return end -- texte different : on ne devine pas
    local i = 0
    for after in raw:gmatch("%S+()") do
        i = i + 1
        local w = words[i]
        if not w then return end
        local gap = raw:match("^%s*", after)
        local _, n = gap:gsub("\n", "")
        -- Nouveau paragraphe sur une nouvelle page : la voix y marque son plus long temps.
        if n >= 2 and w.pageEnd then w.pause = (w.pause or 0) + DWE.SYNC_PARA_PAGE
        elseif n >= 2 then w.pause = math.max(w.pause or 0, DWE.SYNC_PARA)
        elseif n == 1 then w.pause = math.max(w.pause or 0, DWE.SYNC_LINE) end
    end
end

-- Avant que la voix soit entendue : on ecrit a vitesse reguliere, un peu plus lente qu'une voix,
-- et on ne ralentit qu'a l'approche de PRE_VOICE_MAX lettres (voix tres en retard).
-- (Nearyn 09/12 : 17 lettres/s jusqu'a 12, on lisait un mot avant que le PNJ parle ; puis un
-- ralentissement des la 1re lettre, le 1er mot se trainait puis repartait : saccade. La voix
-- part d'habitude apres ~0,5 s, soit ~5 lettres a cette vitesse, sans ralentir.)
-- (Nearyn 09/12 matin : la voix de Spoken part toujours ~0,5 s apres la bulle ; a 9 lettres/s des
-- le debut, « The M » et son fondu se lisaient avant la voix. L'ecriture part maintenant tout
-- doucement et accelere (PRE_VOICE_ACCEL lettres/s par seconde, jusqu'a PRE_VOICE_SPEED) : vers
-- 0,5 s, a peine « Th », puis elle prend le rythme de la voix sans a-coup.)
DWE.PRE_VOICE_SPEED, DWE.PRE_VOICE_MAX, DWE.PRE_VOICE_ACCEL = 9, 10, 8 -- (8 : 1re lettre nette vers 0,5 s)
-- (Nearyn 09/12 : video image par image, le texte repartait ~0,25 s avant la voix entendue.
-- 1er essai : bulle arretee sur le « T » jusqu'a la voix -> « ca accroche » (rejete). Maintenant
-- elle ne s'arrete jamais : le « T » fini, les lettres suivantes continuent d'apparaitre en fondu,
-- lentement (PRE_VOICE_AFTER lettres/s), jusqu'a la voix entendue ; au-dela de DWE.VOICE_WAIT s
-- sans voix, elle reprend sa vitesse.)
-- (20h, 3e video : « T » entier des 0,35 s apres la bulle, et en passant au vrai texte, la queue
-- du fondu montrait deja « he » : « The » lisible 0,25 s avant la voix (entendue ~0,7 s apres la
-- bulle, mesure stable sur 5 essais). Le « T » apparait maintenant a vitesse reguliere jusqu'a
-- FIRST_LETTER_TIME s, pour finir quand la voix arrive.)
-- (20h15 : « trop abrupt, tu cales toute l'attente sur le T » -> l'attente est repartie sur tout
-- le 1er mot (au plus FIRST_WORD_MAX lettres) : ses lettres se dessinent une a une, en fondu,
-- a pas regulier, et le mot est entier quand la voix arrive.)
-- (20h20, video : « The » entier 0,5 s apres l'apparition de la bulle, voix de Mae 0,78 s apres ;
-- la bulle s'affiche 0,15 a 0,3 s apres le debut de la replique et la voix arrive 0,66 a 0,78 s
-- apres elle -> le mot finit a 1 s ; si la voix arrive avant, c'est elle qui mene.)
-- (21h45 : un horaire fixe ne peut pas marcher, la voix ne part pas au meme moment selon les PNJ
-- (pages de quete : Spoken attend 0,4 s ; dialogues : plus tot). Le mot se cale donc sur la voix
-- elle-meme : avant que Spoken lance le son, seule la 1re lettre apparait (FIRST_WAIT_*) ; des
-- qu'il le lance, on sait quand elle sera entendue (WORD_DELAY) et quand le 1er mot finit (duree
-- des mots de Spoken) : le reste du mot se dessine pour finir a ce moment-la (DWE.FirstWordStep).)
-- (22h10, video : la 1re lettre seule, presque entiere, restait 0,4 s sans bouger (« ca coince
-- sur T ») ; le gain de temps est maintenant reparti sur toutes les lettres du mot. Mesure : son
-- lance vers 0,55 s, mot fini ~0,45 s plus tard -> ~1 s pour un mot dit au bon moment.)
DWE.FIRST_WORD_MAX, DWE.FIRST_WAIT_MAX, DWE.FIRST_WORD_TIME, DWE.FIRST_WAIT_SOFT = 4, 0.9, 1.0, 0.8
function DWE.HoldFirst(st, pos, new, dt)
    if not st.holdFirst then return new end
    if (st.age or 0) >= (DWE.VOICE_WAIT or 1.2) then st.holdFirst = nil return new end
    -- Spoken n'a pas encore lance le son : le 1er mot se dessine a pas regulier (W lettres en
    -- FIRST_WORD_TIME s, le rythme d'un mot dit au bon moment), puis ralentit en douceur avant sa
    -- derniere lettre, sans s'arreter, tant que la voix n'est pas lancee.
    local W = st.firstW or 1
    local cap = math.max(DWE.FIRST_WAIT_MAX, W - 0.4)
    local lin = W * (st.age or 0) / DWE.FIRST_WORD_TIME
    local knee = cap - DWE.FIRST_WAIT_SOFT
    local v = lin
    if lin > knee then v = cap - DWE.FIRST_WAIT_SOFT * math.exp(-(lin - knee) / DWE.FIRST_WAIT_SOFT) end
    return math.max(pos, v)
end
function DWE.PreVoiceStep(pos, dt, age)
    local knee = DWE.PRE_VOICE_MAX * 0.6
    local k = pos < knee and 1 or math.max(0.15, (DWE.PRE_VOICE_MAX - pos) / (DWE.PRE_VOICE_MAX - knee))
    local rate = DWE.PRE_VOICE_SPEED
    if age then rate = math.min(rate, DWE.PRE_VOICE_ACCEL * age) end
    return pos + dt * rate * k
end

-- Correspondance lettres <-> "temps de voix" (lettres + pauses), par segments droits : pendant
-- une pause, le temps avance mais la lettre reste la meme.
local function BuildMap(words, total)
    local c, w, extra, stops = { 0 }, { 0 }, 0, {}
    local base = tonumber(DWE.SYNC_WORD) or 0
    for _, wd in ipairs(words or {}) do
        -- Temps fixe du mot : etale sur ses lettres (pas d'arret visible entre les mots).
        if base > 0 then
            local s0, e0 = math.min(total, wd.start), math.min(total, wd.start + wd.len)
            if e0 > s0 then
                c[#c + 1], w[#w + 1] = s0, s0 + extra
                extra = extra + base
                c[#c + 1], w[#w + 1] = e0, e0 + extra
            end
        end
        if (wd.pause or 0) > 0 then
            local e = math.min(total, wd.start + wd.len)
            stops[#stops + 1] = e
            c[#c + 1], w[#w + 1] = e, e + extra
            extra = extra + wd.pause
            c[#c + 1], w[#w + 1] = e, e + extra
        end
    end
    c[#c + 1], w[#w + 1] = total, total + extra
    return { c = c, w = w, totalW = total + extra, stops = stops }
end
local function MapLookup(from, to, x)
    if x <= from[1] then return to[1] end
    for i = 2, #from do
        if x <= from[i] then
            local a, b = from[i - 1], from[i]
            if b - a <= 0 then return to[i - 1] end
            return to[i - 1] + (x - a) / (b - a) * (to[i] - to[i - 1])
        end
    end
    return to[#to]
end
DWE.SyncBuildWords, DWE.SyncBuildMap, DWE.SyncMapLookup, DWE.SyncLineBreaks = BuildWords, BuildMap, MapLookup, AddLineBreaks

-- Ecriture reguliere sur une voix aux durees generees : pos (lettre ecrite), target (lettre
-- que dit la voix), rate (rythme moyen de la voix, lettres/s).
DWE.GEN_SPEED = 1.2 -- vitesse de base : part du rythme moyen (la voix parle plus vite que son rythme moyen, pauses comprises)
DWE.GEN_CATCH = 0.6 -- secondes pour combler doucement un ecart avec la voix
DWE.GEN_SMOOTH = 0.35 -- secondes : la vitesse change en douceur (jamais d'une image a l'autre)
DWE.GEN_EARLY = 0.15 -- secondes : on repart d'une pause un instant avant le mot suivant (nos durees le placent souvent un peu tard)
DWE.GEN_AHEAD = 12 -- lettres d'avance au-dela desquelles on ralentit fort
function DWE.GenSmoothStep(st, pos, target, rate, dt)
    st.genDbg = st.genDbg or {}
    st.genDbg.pos, st.genDbg.target, st.genDbg.next = pos, target, st.genNextIn
    local base = rate * DWE.GEN_SPEED
    -- Pauses : fin des mots suivis d'une ponctuation (ou d'une fin de page de la bulle).
    if not st.genStops then
        st.genStops = {}
        for _, w in ipairs(st.words or {}) do
            if (w.pause or 0) > 0 or w.pageEnd then st.genStops[#st.genStops + 1] = w.start + w.len end
        end
    end
    -- Prochaine pause devant nous : on ne la depasse que quand la voix l'a passee.
    local stop
    for _, p in ipairs(st.genStops) do
        if p >= pos - 0.01 then stop = p break end
    end
    local soon = st.genNextIn and st.genNextIn < DWE.GEN_EARLY
    if stop and pos >= stop - 0.01 and target < stop + 0.5 and not soon then
        st.genWaitAt = stop
        -- Arrivee a la ponctuation avant la voix : on l'attend la (pause naturelle). On repartira
        -- a la vitesse de base, sans demarrage lent.
        st.spd = base
        return math.max(pos, stop) -- pile sur la ponctuation (sinon elle restait cachee : « fact| »)
    end
    st.genWaitAt = nil
    local gap = target - pos
    local want = base + gap / DWE.GEN_CATCH
    if gap < -DWE.GEN_AHEAD then want = base * 0.25 end
    want = math.max(base * 0.45, math.min(base * 3, want))
    st.spd = st.spd and (st.spd + (want - st.spd) * math.min(1, dt / DWE.GEN_SMOOTH)) or want
    local new = pos + st.spd * dt
    if stop and target < stop + 0.5 and not soon then new = math.min(new, stop) end
    return new
end

-- Avance de l'ecriture sur la voix, en "temps de voix" (pauses comprises) ; rend la lettre.
local VoiceSpeed
local function VoiceStep(st, pos, share, length, dt)
    -- La voix n'est pas encore entendue : la bulle avance tout doucement sur les premieres
    -- lettres (ni figee, ni en avance sur la voix).
    local first = DWE.FirstWordStep(st, pos, length)
    if first then return first end
    if share <= 0 then return DWE.PreVoiceStep(pos, dt, st.age) end
    local map = not st.timed and st.wmap
    if not map then
        local rate = st.total / length
        if st.generated then
            -- Fluidite d'abord (25/11) : suivre chaque mot a la lettre pres faisait hacher
            -- l'ecriture (nos durees generees ne tombent jamais tout a fait juste : arrets au
            -- milieu de « within », « su|ch », « on|e »...). La bulle ecrit maintenant a vitesse
            -- reguliere, qui ne change qu'en douceur pour rester avec la voix, et ne s'arrete
            -- qu'aux ponctuations, quand la voix y fait vraiment une pause. Regle generale :
            -- marche pareil pour tous les PNJ, sans reglage par replique.
            return DWE.GenSmoothStep(st, pos, share * st.total, rate, dt)
        end
        return pos + VoiceSpeed(st, pos, share * st.total, rate, dt) * dt
    end
    -- (pos suit la cible avec un petit retard voulu, voir plus bas : on ne recale que si
    -- l'ecriture est passee devant, ex. clic pour finir la page.)
    if not st.posW or pos - MapLookup(map.w, map.c, st.posW) > 1.5 then
        st.posW = MapLookup(map.c, map.w, pos)
    end
    length = math.max(0.1, length - math.max(0, math.min(length * 0.3, tonumber(DWE.VOICE_LEAD) or 0)))
    local speed = VoiceSpeed(st, st.posW, share * map.totalW, map.totalW / length, dt)
    st.posW = math.min(map.totalW, st.posW + speed * dt)
    -- Arrets et reprises en douceur aux pauses (virgule, point) : l'ecriture ralentit puis
    -- repart sur un dixieme de seconde au lieu de s'arreter net, ce qui donnait des a-coups.
    local target = MapLookup(map.w, map.c, st.posW)
    local new = pos + (target - pos) * math.min(1, dt / DWE.SYNC_EASE)
    if target - new < 0.3 then new = target end
    return math.max(pos, new)
end

-- Part du texte deja lue d'apres le mot courant des sous-titres de Spoken (Spoken:GetCaption),
-- nil si ce n'est pas disponible pour cette replique.
-- Mot lu par Spoken pour `clip` : mots, poids total, progression et indice du mot, seulement
-- avec les vraies durees des mots (fournies par la voix). API publique (GetCaption) d'abord,
-- sinon l'objet interne SpokenEnv.Transcript d'un Spoken plus ancien.
-- (09/12 : 1re video, Mae « The » ecrit au lancement du son 7,60 s, 1er son entendu 7,86 s,
-- debut du mot a 0,08 s dans le fichier -> ~0,2 s. Le 0,45 d'ensuite venait d'une erreur de
-- lecture : je comparais la FIN de « The » au DEBUT de la voix.)
DWE.WORD_DELAY = 0.2 -- secondes entre le lancement du son et la voix entendue (vraies durees)
local function WordAtWeight(words, target)
    local low, high = 1, #words
    while low < high do
        local mid = math.floor((low + high) / 2)
        if (tonumber(words[mid].finish) or 0) <= target then low = mid + 1 else high = mid end
    end
    return low
end
local function SpokenWords(clip)
    local cap = SpokenCaption(clip)
    if cap then
        local prog = tonumber(cap.progress)
        if not cap.timed or not prog or #cap.words == 0 then return nil end
        local total = tonumber(cap.totalWeight) or 0
        return cap.words, total, prog, WordAtWeight(cap.words, prog * total)
    end
    local env = rawget(_G, "SpokenEnv")
    local T = type(env) == "table" and rawget(env, "Transcript")
    if type(T) ~= "table" or not T.timed or not rawequal(T.clip, clip) or type(T.words) ~= "table" then return nil end
    local okP, prog = pcall(T.GetProgress, T)
    if not okP or type(prog) ~= "number" then return nil end
    local okW, i = pcall(T.WordAt, T, prog)
    if not okW or type(i) ~= "number" then return nil end
    return T.words, tonumber(T.totalWeight) or 0, prog, i
end
DWE.SpokenWords = SpokenWords
-- Spoken vient de lancer le son : le 1er mot (au plus FIRST_WORD_MAX lettres) se dessine
-- regulierement, de la ou il en est jusqu'a entier quand la voix a fini de le dire (son entendu
-- WORD_DELAY s apres son lancement, fin du mot d'apres les durees des mots de Spoken). nil
-- ensuite : l'ecriture suit la voix normalement.
function DWE.FirstWordStep(st, pos, length)
    if not st.holdFirst then return nil end
    -- (le mot ENTIER, pas seulement ses FIRST_WORD_MAX premieres lettres : « Welc » finissait
    -- quand la voix finissait « Welcome », puis « ome » arrivait d'un coup, Nearyn 10/12)
    local W = st.firstLen or st.firstW or 1
    if not st.vAt then
        st.vAt, st.vPos = st.age or 0, math.min(pos, W)
        local words, totalW = SpokenWords(st.clip)
        if not (words and words[1] and tonumber(words[1].finish) and totalW and totalW > 0 and length and length > 0) then
            -- (sans les vraies durees des mots, ex. durees generees : leur propre calage, deja
            -- valide, prend la suite)
            st.holdFirst = nil
            return nil
        end
        local endT = words[1].finish / totalW * length
        st.vEnd = math.max(0.15, (DWE.WORD_DELAY or 0) + endT)
    end
    local f = ((st.age or 0) - st.vAt) / st.vEnd
    if f >= 1 or pos >= W then
        st.holdFirst = nil
        return nil
    end
    return math.max(pos, math.min(W, st.vPos + (W - st.vPos) * f))
end
local function WordShare(st, clip)
    -- Seulement avec les vraies durees des mots (fournies par la voix) : sans elles, Spoken les
    -- estime (un mot court y dure presque autant qu'un long), ce qui ferait hesiter l'ecriture
    -- sur certains mots. Le rythme moyen de la voix est alors plus regulier.
    local words, totalW, prog, i = SpokenWords(clip)
    if not words then return nil end
    local n, m = #words, st.words and #st.words or 0
    if n == 0 or m == 0 or not (st.total and st.total > 0) then return nil end
    -- Le son est entendu un peu apres que Spoken l'a lance (le jeu le demarre) : WORD_DELAY.
    -- (Nearyn 09/12, video : « The » ecrit a 7,60 s, voix entendue a 7,86 s, 1er mot du fichier
    -- a 0,08 s -> ~0,18 s ; les durees generees ont deja GEN_DELAY.)
    local length = tonumber(clip.length)
    if length and length > 0 and (DWE.WORD_DELAY or 0) > 0 then
        prog = prog - DWE.WORD_DELAY / length
        if prog <= 0 then return 0 end
        i = WordAtWeight(words, prog * totalW)
    end
    local w = words[i]
    if not w or type(w.start) ~= "number" or type(w.finish) ~= "number" then return nil end
    local tw = totalW * prog
    local dur = w.finish - w.start
    -- Duree d'un mot suivi d'une pause (« Ironforge. », « treasure. ») : dans les durees de
    -- Spoken, la pause qui suit compte dans le mot (1,28 s pour « Ironforge. »), et le mot
    -- s'ecrivait lentement sur toute la pause. On l'ecrit au rythme de la replique, puis on
    -- attend la fin de la pause (Nearyn 10/12, Mae). Rythme : mediane des mots sans ponctuation.
    if n == m then
        if st.splClip ~= clip then
            st.splClip = clip
            local r = {}
            for k = 1, n do
                local ww, ow = words[k], st.words[k]
                if ww and ow and ow.len and ow.len > 1 and type(ww.finish) == "number" and type(ww.start) == "number"
                    and not ((ow.pause or 0) > 0) then
                    r[#r + 1] = (ww.finish - ww.start) / ow.len
                end
            end
            table.sort(r)
            st.spl = #r >= 5 and r[math.ceil(#r / 2)] or nil
        end
        local ow = st.words[i]
        if st.spl and ow and ow.len and (ow.pause or 0) > 0 then dur = math.min(dur, math.max(ow.len * st.spl * 1.3, 0.05 * totalW / math.max(1, (clip.length or totalW)))) end
    end
    local frac = math.max(0, math.min(1, (tw - w.start) / math.max(1e-6, dur)))
    local pos
    if n == m then
        local ow = st.words[i]
        pos = ow.start + frac * ow.len
    else
        local x = (i - 1 + frac) / n * m
        local j = math.min(m, math.floor(x) + 1)
        local ow = st.words[j]
        pos = ow.start + math.min(1, x - (j - 1)) * ow.len
    end
    return math.max(0, math.min(1, pos / st.total))
end

-- Durees des mots generees (GeneratedTimings.lua) pour les repliques dont la voix n'en fournit
-- pas. Cle : nom du fichier son de la replique, sans .ogg. Seulement si le nombre de mots
-- correspond au texte de la voix, et pour un jeu en anglais (les packs de voix sont en anglais).
local genCache = setmetatable({}, { __mode = "k" })
-- Spoken : clip.path = Interface\AddOns\SpokenQuestsAudio<pack>\generated\sounds\<dossier>\<nom>.ogg
local function ClipSoundName(clip)
    -- Spoken (#1397) : la cle Public d'une ligne de quete ou de dialogue EST le nom de son fichier
    -- son. Le chemin ne suffit plus pour une ligne decoupee en phrases (...\<nom>\01.ogg).
    local src = type(clip.source) == "table" and clip.source.key
    if src == "quests" and type(clip.key) == "string" and clip.key ~= "" then return clip.key end
    local v = clip.path
    local name = type(v) == "string" and v:match("([^/\\]+)$")
    return name and (name:gsub("%.[Oo][Gg][Gg]$", "")) or nil
end
-- Nombre de mots du texte de la voix, comptes comme Spoken les compte (un temps par mot de
-- Spoken:CaptionWords) ; sans cette fonction, mots separes par des espaces.
local function CountWords(s)
    if type(s) ~= "string" then return 0 end
    local api = rawget(_G, "Spoken")
    if type(api) == "table" and type(api.CaptionWords) == "function" then
        local ok, words = pcall(api.CaptionWords, api, s)
        if ok and type(words) == "table" then return #words end
    end
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local n = 0
    for _ in s:gmatch("%S+") do n = n + 1 end
    return n
end
local function GeneratedTimes(clip)
    local c = genCache[clip]
    if c ~= nil then return c or nil end
    c = false
    local tbl = DWE.GeneratedTimings
    local loc = GetLocale and GetLocale() or "enUS"
    local key = type(tbl) == "table" and type(loc) == "string" and loc:sub(1, 2) == "en" and ClipSoundName(clip)
    local s = key and tbl[key]
    if type(s) == "string" then
        local t = {}
        for x in s:gmatch("%S+") do t[#t + 1] = tonumber(x) end
        local present = type(clip.present) == "table" and clip.present or {}
        if #t > 0 and #t == CountWords(present.transcript or clip.text) then c = t end
    end
    genCache[clip] = c
    return c or nil
end
DWE.BubbleGeneratedTimes = GeneratedTimes

-- Part du texte deja lue d'apres ces durees : temps ecoule depuis le debut du son, mot courant
-- plus la fraction de ce mot deja dite (comme avec les vraies durees). Un mot ne dure jamais plus
-- que sa longueur ne le permet : pendant une pause de la voix, l'ecriture attend au bout du mot.
DWE.GEN_DELAY = 0.25 -- secondes entre le lancement du son et la voix entendue (durees generees)
DWE.GEN_EASE = 0.12 -- secondes : retard de l'ecriture sur la lettre dite (durees generees)
DWE.GEN_FLOW = 0.8 -- secondes : blanc apres un mot sans ponctuation au-dela duquel la bulle attend (souffle)
local function GeneratedShare(st, clip, length)
    local t = GeneratedTimes(clip)
    local m = st.words and #st.words or 0
    if not t or m == 0 or not (st.total and st.total > 0) then return nil end
    -- Le son est entendu un peu apres son lancement par Spoken (chargement) : DWE.GEN_DELAY,
    -- mesure en jeu le 24/11 : 0,40 s d'avance sans delai, 0,27 s de retard avec 0,4 s.
    local start = ClipStart(clip, length)
    if not start then return nil end
    local e = GetTime() - start - DWE.GEN_DELAY
    if e <= t[1] then st.genNextIn = t[1] - e return 0 end
    local n, i = #t, #t
    for k = 1, n - 1 do
        if e < t[k + 1] then i = k break end
    end
    st.genNextIn = (t[i + 1] or length) - e
    local j = n == m and i or math.min(m, math.floor((i - 1) / n * m) + 1)
    local ow = st.words[j]
    -- Un mot s'ecrit pendant tout le temps qui le separe du suivant : l'ecriture coule d'un mot
    -- a l'autre. Avant, chaque mot s'ecrivait d'un coup puis attendait le debut du suivant :
    -- arrets et reprises a chaque mot, la bulle semblait ramer (vu en jeu, Theridran, 25/11).
    -- Seul un mot suivi d'une ponctuation (virgule, point...) ou d'un tres long blanc fait
    -- attendre la bulle au bout du mot : la voix y marque une vraie pause.
    local gap = (t[i + 1] or length) - t[i]
    local cap = 0.12 + 0.07 * (ow.len or 5)
    local pause = (ow.pause or 0) > 0 or ow.pageEnd or gap > cap + DWE.GEN_FLOW
    local dur = pause and math.min(gap, cap) or gap
    local frac = math.max(0, math.min(1, (e - t[i]) / math.max(0.05, dur)))
    local pos
    if n == m then
        pos = ow.start + frac * ow.len
    else
        local x = (i - 1 + frac) / n * m
        local jj = math.min(m, math.floor(x) + 1)
        local w = st.words[jj]
        pos = w.start + math.min(1, x - (jj - 1)) * w.len
    end
    return math.max(0, math.min(1, pos / st.total))
end

local function SpokenShare(st)
    if st.manual or not st.norm then return nil end
    local api = rawget(_G, "Spoken")
    if type(api) ~= "table" or type(api.GetNowPlaying) ~= "function" then return nil end
    local okP, paused = pcall(api.IsPaused, api)
    local okC, clip = pcall(api.GetNowPlaying, api)
    -- Replique sans son (texte seul, lu "a vue" par Spoken) : rien a suivre.
    if not okC or type(clip) ~= "table" or clip.textOnly then return nil end
    if clip ~= st.clip then
        st.clip = clip
        st.wordOff, st.offAt = nil, nil
        local present = type(clip.present) == "table" and clip.present or {}
        st.clipMatch = SameText(st, present.transcript or clip.text)
        -- Texte different (ex. noms remplaces, texte de quete ou de dialogue) : si la voix a
        -- commence juste apres l'ouverture de ce texte, c'est bien lui qu'elle lit.
        -- ... mais seulement si c'est la voix du PNJ a qui l'on parle : la voix d'un autre PNJ ou
        -- d'un livre (qui finit de parler) faisait attendre la bulle sur un texte qui n'est pas le sien.
        local started = not st.clipMatch and st.setAt and ClipStart(clip)
        if started and DWE.BubbleVoiceIsNPC(clip) then
            st.clipMatch = started >= st.setAt - 1 and started <= st.setAt + 6
        end
    end
    if not st.clipMatch then return nil end
    if okP and paused then return "paused" end
    local length = tonumber(clip.length)
    local start = length and length > 0 and ClipStart(clip, length)
    if not start then return "hold" end
    -- Voix bien trop courte pour ce texte (ex. la salutation du PNJ, encore en cours, prise pour
    -- la voix du texte de quete) : ce n'est pas elle qui lit ce texte. On ne la suit pas, sinon le
    -- texte defilait a toute vitesse.
    if st.total and st.total / length > 35 then
        st.clipMatch = false
        return nil
    end
    -- Le mieux : le mot que Spoken est en train de lire (meme calcul que ses sous-titres,
    -- avec les vraies durees des mots quand la voix les fournit).
    -- Base reguliere : le temps ecoule de la voix. Le mot lu par Spoken avance par sauts (un mot
    -- a la fois) : suivre ses sauts faisait hacher l'ecriture. Il ne sert plus qu'a corriger
    -- doucement l'ecart (rythme reel de la voix), sans a-coup.
    local now = GetTime()
    -- Le son met un instant a etre entendu apres son lancement (chargement, silence au debut du
    -- fichier) : la voix parle pendant (duree - delai), a partir du delai.
    local lead = math.max(0, math.min(length * 0.3, tonumber(DWE.VOICE_LEAD) or 0))
    local timeShare = math.max(0, math.min(1, (now - start - lead) / (length - lead)))
    -- Vraies durees des mots fournies par la voix : on suit directement le mot lu (pauses
    -- comprises), sans rien deviner ni ajouter (ni delai, ni pauses de page).
    local share = WordShare(st, clip)
    if share then
        st.timed, st.generated = true, nil
        return share, length
    end
    -- Pas de durees dans la voix : celles generees pour cette replique, si elles existent.
    share = GeneratedShare(st, clip, length)
    if share then
        st.timed, st.generated = true, true
        return share, length
    end
    st.timed, st.generated = nil, nil
    return timeShare, length
end

-- Vitesse d'ecriture qui suit la voix en douceur, sans saut : la vitesse de la voix (mesuree,
-- lissee) plus un rattrapage de l'ecart. En avance, on ralentit jusqu'a attendre la voix.
local CATCH_TIME = 1.2
DWE.BRAKE_MIN = 0.7
function VoiceSpeed(st, pos, target, rate, dt)
    -- Vitesse = rythme moyen de la voix (constant) + rattrapage doux de l'ecart. Pas de mesure
    -- de vitesse instantanee : elle variait d'une image a l'autre et faisait hacher l'ecriture.
    -- Zone morte : tant que l'ecart reste petit (quelques mots), on garde exactement le rythme de
    -- la voix, sans aucune correction ; on ne corrige que les vrais decalages.
    local gap = target - pos
    -- En retard : zone morte large (rattraper se voit peu). En avance : presque aucune, et on
    -- ralentit franchement, le texte ne doit pas devancer la voix.
    -- (Nearyn 10/12, video de Mae : sur une longue replique, l'ecriture prenait un peu d'avance
    -- puis freinait jusqu'a 40 % de la vitesse, toutes les une ou deux secondes : de petites
    -- accroches au milieu des mots. Le freinage est maintenant doux (pas sous 70 %), un peu plus
    -- tard (3 lettres d'avance, cachees par le fondu), et etale sur plus de temps.)
    local dead, deadAhead = math.max(6, rate * 0.6), math.max(3, rate * 0.25)
    local want = rate
    if gap > dead then want = rate + (gap - dead) / CATCH_TIME
    elseif gap < -deadAhead then want = rate + (gap + deadAhead) / CATCH_TIME end
    want = math.max(rate * DWE.BRAKE_MIN, math.min(rate * 1.5, want))
    -- La vitesse elle-meme change en douceur (comme un lecteur qui accelere ou ralentit un peu),
    -- jamais d'une image a l'autre : la correction ne se voit pas.
    -- (la bulle ecrivait deja en attendant la voix : on part de cette vitesse et on rejoint celle
    -- de la voix en douceur, sans a-coup au moment ou elle demarre ; Nearyn 09/12)
    st.spd = st.spd and (st.spd + (want - st.spd) * math.min(1, dt * 1.5))
        or (st.preVoice and math.min(want, DWE.PRE_VOICE_SPEED)) or want
    return st.spd
end

-- Voix a l'arret (pause de Spoken) : on attend un peu, puis on continue seul.
local HOLD_MAX = 1.0
-- Temps maximum d'attente de la voix au debut d'un texte (ensuite on ecrit seul).
DWE.VOICE_WAIT = 1.2
-- Delai entre le lancement du son par Spoken et la voix entendue (secondes).
DWE.VOICE_LEAD = 0.6
-- Juste apres un nouveau texte, la voix de Spoken met un instant a partir : on demarre
-- doucement plutot que de prendre de l'avance, pour ne pas avoir a ralentir ensuite.
local SLOW_START, SLOW_FACTOR = 0.4, 0.6
local function StartFactor(st)
    if st.voiced or not SpokenInstalled() then return 1 end
    local a = (st.age or 0) / SLOW_START
    if a >= 1 then return 1 end
    return SLOW_FACTOR + (1 - SLOW_FACTOR) * a -- montee progressive, sans a-coup
end

-- Position d'ecriture dans le texte entier (lettres depuis le debut du premier morceau).
local function SegStart(i)
    local start = 0
    for k = 1, i - 1 do start = start + (state.lens[k] or 0) end
    return start
end

local function CurrentPos()
    local start = SegStart(state.index)
    if state.phase == "reading" then return start + (state.lens[state.index] or 0) end
    return start + (state.typed or 0)
end

-- Place l'ecriture a la position `pos` (jamais en arriere) : change de morceau si besoin.
local function MoveTo(pos)
    local start = 0
    for i, len in ipairs(state.lens) do
        -- Pile a la fin d'une page (pause de la voix) : on reste sur cette page, la suivante
        -- ne s'ouvre qu'au moment d'ecrire sa premiere lettre (pas de bulle vide qui attend).
        if pos <= start + len or i == #state.lens then
            if i > state.index then StartSegment(i) end
            if i == state.index and state.phase == "typing" then
                local off = pos - start
                if off > (state.typed or 0) then state.typed = off end
                if state.typed >= len then FinishTyping() else Reveal() end
            end
            return
        end
        start = start + len
    end
end

-- Rejoindre une voix deja en cours (au moins JOIN_AFTER secondes entendues avant l'ouverture de
-- ce texte) : on place l'ecriture a l'endroit lu par la voix, une seule fois, a l'ouverture.
DWE.JOIN_AFTER = 1.5
function DWE.BubbleJoinVoice(st, share, length)
    local clip = st.clip
    if type(clip) ~= "table" or not st.setAt or share <= 0 then return end
    local len = tonumber(clip.length)
    local start = len and ClipStart(clip, len)
    if not start then return end
    local lead = math.max(0, math.min(len * 0.3, tonumber(DWE.VOICE_LEAD) or 0))
    if st.setAt - start - lead < DWE.JOIN_AFTER then return end
    local map = not st.timed and st.wmap
    local pos
    if map then
        st.posW = share * map.totalW
        pos = MapLookup(map.w, map.c, st.posW)
    else
        pos = share * (st.total or 0)
    end
    if pos > CurrentPos() then MoveTo(math.min(st.total or pos, pos)) end
end

-- Journal image par image des premieres images d'un texte (/storytale followlog).
local frameLog = { n = 0 }
local function LogFrames(tag)
    if not (DWE.followLog and DWE.FLog) then return end
    frameLog.n, frameLog.tag = 10, tag
end
local function FrameLogTick()
    if frameLog.n <= 0 then return end
    frameLog.n = frameLog.n - 1
    local tb = DWE.textBox
    local okA, ga = pcall(text.GetAlpha, text)
    DWE.FLog(("%s img%d : bulle vis=%s a=%s attente=%s | texte a=%s tape=%s phase=%s | popup vis=%s"):format(
        tostring(frameLog.tag), 10 - frameLog.n, tostring(bubble:IsVisible()), tostring(bubble:GetAlpha()),
        tostring(bubble.dweWaitHide), tostring(okA and ga), tostring(state.typed), tostring(state.phase),
        tostring(tb and tb:IsVisible())))
end
DWE.BubbleFrameLog = LogFrames
bubble:HookScript("OnShow", function() LogFrames("apparition") end)

bubble:SetScript("OnUpdate", DWE.Prof("bulle", function(_, elapsed)
    state.t = state.t + elapsed
    state.age = (state.age or 0) + elapsed
    FrameLogTick()
    if state.fresh then state.fresh = nil state.shownN = nil Reveal() end
    if state.phase == "typing" then Reveal() end -- garde le fondu en place, meme en pause
    if state.phase == "idle" then return end
    -- Page a la main : la page s'affiche entiere tout de suite et n'avance jamais seule.
    -- Avec la voix gardee (replique en phrases, Spoken:HoldAfter) : la page s'ecrit exactement
    -- comme en machine a ecrire (meme code, plus bas), mais s'arrete a sa fin et attend que le
    -- joueur la tourne (Nearyn 08/12).
    local manualEnd
    if ManualMode() and not state.dots then
        local voiced = DWE.ManualVoiceTyping and DWE.ManualVoiceTyping()
        -- (la voix part apres la bulle : la 1re page l'attend comme en machine a ecrire)
        local waiting = not voiced and DWE.ManualWaitVoice()
        if not voiced and not waiting then
            if state.phase == "typing" then DWE.BubbleManualShow() end
            return
        end
        if state.phase ~= "typing" then return end
        -- Page tournee avant que la voix ait fini la precedente, sans Spoken:PlayFromSentence :
        -- elle s'affiche entiere (la voix finit l'autre page puis lit celle-ci).
        if voiced and state.index > 1 and (state.typed or 0) <= 1 and not DWE.ManualVoiceJumps() then
            local sh = SpokenShare(state)
            if type(sh) == "number" and sh * (state.total or 0) < SegStart(state.index) - 3 then
                DWE.BubbleManualShow()
                return
            end
        end
        manualEnd = SegStart(state.index) + (state.lens[state.index] or 0)
    end

    local share, length = SpokenShare(state)
    -- Diagnostic (/storytale sync) : une ligne par seconde sur le suivi de la voix.
    if DWE.bubbleSyncDebug and state.phase ~= "idle" then
        state.dbgT = (state.dbgT or 0) + elapsed
        if state.dbgT >= 1 then
            state.dbgT = 0
            local clip = state.clip
            local present = type(clip) == "table" and type(clip.present) == "table" and clip.present or {}
            local who = type(clip) == "table" and DWE.SpokenFocus and DWE.SpokenFocus.SpeakerOf and DWE.SpokenFocus.SpeakerOf(clip)
            local tw, wi
            if type(clip) == "table" then local w, _, _, i = SpokenWords(clip) tw, wi = w, i end
            local cap = type(clip) == "table" and SpokenCaption(clip)
            wi = tw and tw[wi] and (wi .. ":" .. tostring(tw[wi].text)) or "-"
            print(("|cff33ff99Storytale|r sync: api=%s minutage=%s genere=%s motSpoken=%s"):format(
                tostring(cap ~= nil), tostring(tw ~= nil), tostring(state.generated == true), wi))
            print(("|cff33ff99Storytale|r sync: %s pos=%d/%d voix=%s match=%s duree=%s qui=%s texte=%s"):format(
                tostring(state.phase), CurrentPos(), state.total or 0,
                type(share) == "number" and string.format("%.0f%%", share * 100) or tostring(share),
                tostring(state.clipMatch), tostring(length and string.format("%.1f", length)),
                tostring(who), tostring(present.transcript or (type(clip) == "table" and clip.text) or "-"):sub(1, 40)))
        end
    end
    local waitVoice = false
    if manualEnd and share == "paused" then
        -- Avance manuelle : la voix arretee a la fin de cette page (ou deja au-dela) la finit ;
        -- sinon (page qu'on vient d'ouvrir, la voix y repart a l'instant) on attend.
        local h = DWE.ManualHeld
        if h.paused and ((h.page == state.index and (state.typed or 0) > 1)
            or (DWE.ManualVoicePast and DWE.ManualVoicePast(manualEnd))) then
            DWE.BubbleManualShow()
        end
        return
    end
    if share == "paused" then
        -- Spoken en pause (Stop) : on attend un peu, puis on continue seul.
        state.holdT = (state.holdT or 0) + elapsed
        if state.holdT < HOLD_MAX then return end
        share = nil
    elseif share == "hold" then
        -- La voix n'a pas encore demarre : on l'attend un instant (le texte prenait de l'avance
        -- et ne la rattrapait plus), puis on ecrit doucement si elle tarde.
        -- La voix n'a pas encore demarre : on ecrit doucement (la bulle apparait tout de suite
        -- avec son texte), sans prendre d'avance qu'on ne rattraperait pas.
        state.waitT = (state.waitT or 0) + elapsed
        share, waitVoice = nil, state.waitT < 1.2 and "slow" or true
    else
        state.holdT = 0
    end
    -- Avec Spoken, la voix met un instant a partir apres l'ouverture : on l'attend un peu au
    -- lieu d'ecrire seul (l'avance prise la n'etait jamais rattrapee).
    if share == nil and not state.voiced and state.phase == "typing" and SpokenInstalled()
        and not state.manual and (state.age or 0) < DWE.VOICE_WAIT then
        waitVoice = "slow"
    end
    if share and length then
        -- Voix deja bien partie quand ce texte s'ouvre (on revient voir le PNJ pendant qu'il lit
        -- encore ce texte) : la bulle s'ouvre directement la ou en est la voix, au lieu de
        -- repartir du debut et de rester tres loin derriere elle.
        if not state.voiced and type(share) == "number" then DWE.BubbleJoinVoice(state, share, length) end
        -- Voix de Spoken : on suit son rythme, en rattrapant les ecarts en douceur.
        state.voiced = true
        MoveTo(math.min(manualEnd or state.total, VoiceStep(state, CurrentPos(), share, length, elapsed)))
        return
    end

    -- Sans voix : vitesse fixe, puis temps de lecture avant le morceau suivant.
    if state.phase == "typing" then
        if waitVoice and not state.voiced and (state.age or 0) < DWE.VOICE_WAIT then
            -- En attendant que la voix de Spoken demarre : on ecrit deja, doucement, a vitesse reguliere
            -- (quelques lettres d'avance au plus, rattrapees ensuite).
            state.typed = DWE.HoldFirst(state, state.typed or 0, DWE.PreVoiceStep(state.typed or 0, elapsed, state.age), elapsed)
            state.preVoice = true
        else
            state.typed = (state.typed or 0) + elapsed * (state.dots and 3 or (SpokenInstalled() and SPOKEN_PACE or TYPE_SPEED))
                * (waitVoice == "slow" and 0.25 or waitVoice and 0.5 or StartFactor(state))
        end
        -- On va jusqu'au bout du fondu pour que les dernieres lettres apparaissent aussi en douceur.
        if state.typed >= (state.lens[state.index] or 0) then FinishTyping() else Reveal() end
    elseif state.phase == "reading" and state.index < #state.segs and not state.paused and not manualEnd then
        state.readT = (state.readT or 0) + elapsed
        if state.readT >= state.duration then StartSegment(state.index + 1) end
    end
end))

-- /storytale fluide : mesure en jeu des arrets de l'ecriture hors ponctuation (plus besoin de
-- video). A la fin de chaque replique : nombre d'arrets, le pire et sur quel mot, et le mode suivi
-- (durees Spoken, durees generees, rythme moyen, sans voix).
local fluid = {}
DWE.bubbleFluid = fluid
DWE.bubbleState = state
local function FluidMode()
    if not state.voiced then return "sans voix" end
    if state.generated then return "durees generees" end
    if state.timed then return "durees Spoken" end
    return "rythme moyen"
end
local function FluidWord(seg, n)
    local before = seg:sub(1, n):match("(%S*)$") or ""
    local after = seg:sub(n + 1):match("^(%S*)") or ""
    return before .. "|" .. after
end
function DWE.BubbleFluidReport()
    if fluid.done or not fluid.raw then return end
    local f = fluid
    fluid.done = true
    if not DWE.fluidLog then return end
    local worst = f.worst or 0
    print(("|cff33ff99Storytale|r fluidite : %d arret(s) hors ponctuation (> 0,15 s), le pire %.2f s%s | %s | %s"):format(
        f.count or 0, worst, f.where and (" sur « " .. f.where .. " »") or "", f.mode or "?",
        tostring(UnitName and UnitName("npc") or "?")))
    if f.detail and (f.count or 0) > 0 then print("|cff33ff99Storytale|r fluidite (detail) : " .. f.detail) end
end
bubble:HookScript("OnUpdate", function(_, elapsed)
    if not DWE.fluidLog then return end
    -- Chaque nouveau texte (meme identique : les trois maitres druides disent la meme chose)
    -- commence une nouvelle mesure.
    state.fluidId = state.fluidId or 0
    if state.fluidId ~= fluid.id then
        DWE.BubbleFluidReport()
        fluid.id = state.fluidId
        fluid.raw, fluid.done, fluid.count, fluid.worst, fluid.where, fluid.still, fluid.lastN, fluid.lastI = state.raw, nil, 0, 0, nil, 0, nil, nil
        fluid.detail, fluid.dbg0 = nil, nil
        DWE.fluidTrace = { t0 = GetTime and GetTime() or 0, who = UnitName and UnitName("npc") }
    end
    if state.phase == "reading" and state.index == #state.segs then DWE.BubbleFluidReport() return end
    if state.phase ~= "typing" or state.manual then fluid.still = 0 return end
    fluid.mode = FluidMode()
    local n, i = state.shownN or 0, state.index
    if n == fluid.lastN and i == fluid.lastI and n > 0 then
        fluid.still = fluid.still + elapsed
    else
        if fluid.still > 0.15 then
            local seg = state.segs[fluid.lastI or 1] or ""
            -- derniere lettre montree (une espace apres la virgule n'est plus la pause : la bulle
            -- est repartie, « town, |one » compte)
            local prev = seg:sub(fluid.lastN or 0, fluid.lastN or 0)
            -- (juste avant la ponctuation, « fact|, », c'est aussi la pause de la virgule)
            local nextc = seg:sub((fluid.lastN or 0) + 1, (fluid.lastN or 0) + 1)
            if not prev:find("[%.,!?;:%-]") and not nextc:find("[%.,!?;:%-]") then
                fluid.count = fluid.count + 1
                if fluid.still > fluid.worst then
                    fluid.worst, fluid.where = fluid.still, FluidWord(seg, fluid.lastN or 0)
                    local g0, g = fluid.dbg0, state.genDbg
                    fluid.detail = (g0 and g) and string.format("ecrit %.1f->%.1f, voix %.1f->%.1f, mot suivant dans %.2f s",
                        g0.pos or -1, g.pos or -1, g0.target or -1, g.target or -1, g0.next or -1) or nil
                end
            end
        end
        fluid.still, fluid.lastN, fluid.lastI = 0, n, i
        local g = state.genDbg
        fluid.dbg0 = g and { pos = g.pos, target = g.target, next = g.next } or nil
    end
end)

-- Retour a la partie precedente : en avance manuelle seulement (dans les autres modes, la bulle
-- repartirait seule vers l'avant).
-- Retour a la partie precedente. En avance manuelle, la bulle attend deja le joueur ; dans les
-- autres modes, la partie s'affiche entiere et la bulle se met en pause (le joueur relit) jusqu'a
-- ce qu'il passe a la suite (demande d'un joueur, 28/11).
local function Back()
    if state.dots or (state.index or 1) <= 1 then return false end
    -- (avance manuelle avec la voix gardee : la voix revient avec la page, comme dans un livre ;
    -- voix deja finie : elle est relancee depuis cette page)
    local replay = DWE.ManualCanReplay and DWE.ManualCanReplay()
    if not (ManualMode() and DWE.ManualVoiceTyping and DWE.ManualVoiceTyping()) and not replay then
        state.manual = true -- le joueur prend la main : on ne suit plus la voix
    end
    StartSegment(state.index - 1)
    if replay then DWE.ManualReplay(state.index) end
    if not ManualMode() then
        FinishTyping()
        state.paused = true
    end
    return true
end

-- Raccourcis "Texte : suite" et "Texte : precedent" (Raccourcis > AddOns > Storytale).
function DWE.BubbleNext()
    if not bubble:IsShown() or state.phase == "idle" then return false end
    Advance()
    return true
end
function DWE.BubblePrev()
    if not bubble:IsShown() or state.phase == "idle" then return false end
    return Back()
end
-- Manette en avance manuelle : le bouton "suite" n'est pris que s'il reste du texte (sinon A
-- choisit la reponse de la roue, comme avant) ; "precedent" seulement s'il y a une partie avant.
-- Manette : L1 / R1 dans la bulle, quel que soit le mode (avance manuelle : partie par partie ;
-- machine a ecrire : passer / revenir et relire ; tout d'un coup : faire defiler).
-- Le PNJ parle encore : texte en cours d'ecriture, ou d'autres parties a venir (option "la roue
-- attend la fin du texte", demande de Tiradox, 01/12).
function DWE.BubbleSpeaking()
    if state.dots or DWE.catSaying or not bubble:IsShown() or state.phase == "idle" then return false end
    if DWE.Bubble.Hushed and DWE.Bubble.Hushed() then return false end
    return state.phase == "typing" or (state.phase == "reading" and (state.index or 1) < #(state.segs or {}))
end
function DWE.BubblePadActive()
    return not state.dots and bubble:IsShown() and state.phase ~= "idle" or false
end
function DWE.BubblePadCan(dir)
    if state.dots or not bubble:IsShown() or state.phase == "idle" then return false end
    if scroll.max > 0 then
        if dir < 0 then return scroll.target > 1 end
        return scroll.target < scroll.max - 1
    end
    if dir < 0 then return (state.index or 1) > 1 end
    return state.phase == "typing" or (state.phase == "reading" and (state.index or 1) < #(state.segs or {}))
end
function DWE.BubblePadStep(dir)
    if not DWE.BubblePadCan(dir) then return false end
    if scroll.max > 0 then return DWE.BubbleScroll(dir) end
    if dir < 0 then return Back() end
    Advance()
    return true
end

bubble:SetScript("OnMouseUp", function(_, button)
    if DWE.JustDragged() then return end
    -- Bulle du chat des options : clic gauche comme sur un PNJ (texte entier d'abord), puis elle
    -- se ferme ; clic droit, elle se ferme tout de suite.
    if DWE.catSaying then
        -- ("Tout d'un coup" : le texte est deja entier pendant son ecriture invisible ; un clic
        -- suffit a fermer, comme dans les autres modes.)
        local more = (state.phase == "typing" and not PageMode())
            or (state.phase == "reading" and (state.index or 1) < #(state.segs or {}))
        if button == "LeftButton" and more then Advance() else DWE.BubbleCatEnd() end
        return
    end
    if button == "LeftButton" then Advance()
    elseif button == "RightButton" then Back() end
end)
if bubble.EnableMouseWheel then
    bubble:SetScript("OnMouseWheel", function(_, d) DWE.BubbleScroll(-d) end)
end
bubble:SetScript("OnDragStart", function() if not DWE.catSaying then DWE.DragStart("bubble") end end)
bubble:SetScript("OnDragStop", function() if not DWE.catSaying then DWE.DragStop("bubble") end end)

--------------------------------------------------------------------------------
-- Interface avec le reste de l'addon
--------------------------------------------------------------------------------

DWE.Bubble = {}

-- Theme Personnalise : applique les couleurs choisies a la bulle affichee.
function DWE.Bubble.RefreshCustom()
    if styleName ~= "custom" then return end
    local bg, bd, tx = DWE.CustomColor("bg"), DWE.CustomColor("border"), DWE.CustomColor("text")
    local op = tonumber(DialogueWheelE_Opacity) or 1
    local a = (DWE.CUSTOM_FILL_ALPHA or 0.86) * op
    -- (le jeu garde une seule transparence par image : SetAlpha apres la couleur l'ecrasait, la
    -- pointe restait opaque quelle que soit l'opacite, vu le 01/12 avec /storytale images)
    fantasyTail:SetAlpha(1); customTailEdge:SetAlpha(1)
    fantasy:SetVertexColor(bg[1], bg[2], bg[3], a)
    fantasyTail:SetVertexColor(bg[1], bg[2], bg[3], a)
    customEdge:SetVertexColor(bd[1], bd[2], bd[3], op)
    customTailEdge:SetVertexColor(bd[1], bd[2], bd[3], op)
    -- (bulle decoupee : l'alpha est deja dans la couleur)
    for _, t in pairs(split) do t:SetAlpha(1); t:SetVertexColor(bg[1], bg[2], bg[3], a) end
    for _, t in pairs(splitEdge) do t:SetAlpha(1); t:SetVertexColor(bd[1], bd[2], bd[3], op) end
    text:SetTextColor(tx[1], tx[2], tx[3])
end

-- Nouveau texte : le PNJ recommence a ecrire (sauf si c'est le meme texte, ex. livre recharge).
-- Option du mot surligne changee : la bulle se redessine a l'image suivante.
function DWE.Bubble.RefreshHighlight()
    if not state.hlStage then state.hlKey = "?" end
    if state.pgKey then state.pgKey = "?" end
end

-- Texte de la bulle si une voix de Spoken l'a deja lu (la bulle l'a suivie), sinon nil.
function DWE.Bubble.VoicedText()
    return state.voiced and state.raw or nil
end

function DWE.Bubble.SetText(s)
    LogFrames("nouveau texte")
    if s == nil then s = "" end
    if not IsSecret(s) and s == state.raw then return end
    state.raw = s
    HighlightReset()
    state.manual, state.clip, state.clipMatch, state.norm = nil, nil, nil, nil
    state.wmap, state.posW, state.timed, state.generated = nil, nil, nil, nil
    state.voiced, state.age, state.holdT, state.waitT = nil, 0, 0, 0
    state.lastTarget, state.tvel, state.spd, state.genStops, state.genWaitAt, state.genNextIn = nil, nil, nil, nil, nil, nil
    state.preVoice, state.holdFirst, state.vAt, state.firstLen, state.edgeAt = nil, nil, nil, nil, nil
    state.fadeCap, state.fadeT = nil, nil
    if state.drawText then state.drawText, state.startFade = nil, nil ghost:Hide() ghost2:Hide() end
    state.setAt = GetTime and GetTime() or nil
    state.fluidId = (state.fluidId or 0) + 1
    text:SetAlpha(1)
    if IsSecret(s) then
        -- Valeur protegee par le jeu : impossible a decouper, affichee telle quelle.
        state.segs, state.phase = {}, "idle"
        bubble:DWEWaitHide(false)
        HideTails()
        HideSoft()
        FitTo(s)
        return
    end
    state.segs = Split(s)
    -- "Tout d'un coup" : tout le texte dans une seule bulle (qui defile s'il est long).
    if ScrollMode() and #state.segs > 1 then state.segs = { table.concat(state.segs, " ") } end
    scroll.off, scroll.target, scroll.user = 0, 0, false
    state.paused = nil
    state.lens, state.total = {}, 0
    for i, seg in ipairs(state.segs) do
        state.lens[i] = Utf8Len(seg)
        state.total = state.total + state.lens[i]
    end
    state.norm = Normalize(s)
    state.words = BuildWords(state.segs)
    AddLineBreaks(state.words, s)
    state.wmap, state.posW = BuildMap(state.words, state.total), nil
    -- Pas de texte : "..." affiche d'un coup, centre dans la bulle.
    state.dots = nil
    text:SetJustifyH((#state.segs == 0 or DWE.BubbleCentered()) and "CENTER" or "LEFT")
    if #state.segs == 0 then
        state.phase = "idle"
        bubble:DWEWaitHide(false)
        -- Lignes deja ecrites du texte d'avant (dessinees a part) : effacees. Elles restaient par-
        -- dessus les "..." et debordaient de la bulle (vu le 30/11 : texte de quete puis accueil vide).
        HideTails()
        HideSoft()
        FitTo(DWE.L.NO_TEXT)
        if hasGradient then text:SetAlphaGradient(100, 1) end
        text:SetText(DWE.L.NO_TEXT)
    else
        StartSegment(1)
        DWE.PerfTypingStarted()
    end
end

-- Recalcule la taille (apres un changement de largeur, de police ou de style).
function DWE.Bubble.Refit()
    if state.phase == "typing" or state.phase == "reading" then
        local seg = state.segs[state.index]
        if seg then
            -- Page deja ecrite : ses lignes etaient dessinees a l'ancienne police / taille (elles
            -- debordaient de la bulle) ; la page entiere est remise dans le texte et remesuree.
            if state.phase == "reading" then
                HideSoft()
                state.customShown = nil
                text:SetAlpha(1)
            end
            FitTo(seg, (hasGradient or state.phase == "reading") and seg or text:GetText())
            state.shownN = nil
            if state.phase == "typing" then Reveal() end
        end
    elseif state.raw then
        FitTo(IsSecret(state.raw) and state.raw or (state.raw ~= "" and state.raw or DWE.L.NO_TEXT))
    end
end

function DWE.BubbleRecolor()
    CopyLook(measure)
    for _, t in ipairs(tails) do CopyLook(t) end
    for _, fs in ipairs(soft.lines) do CopyLook(fs) end
    for b = 1, SOFT_MAXBANDS do CopyLook(SoftClip(b).fs) end
    pcall(function() ghost:SetTextColor(text:GetTextColor()) end)
end
function DWE.BubbleRestyle()
    if styleName then local n = styleName; styleName = nil; pcall(ApplyStyle, n) end
end
-- Theme change dialogue ouvert : tout est redessine au prochain affichage (style, police,
-- couleur du texte, lignes deja ecrites et bord adouci gardes en cache avec l'ancienne couleur).
function DWE.Bubble.Restyle()
    styleName = nil
    bubble.fontKey = nil
    DWE.Bubble.RefreshHighlight()
end
function DWE.Bubble.SetShown(show)
    if DWE.catSaying and DWE.BubbleCatEnd then DWE.BubbleCatEnd() end -- une vraie conversation passe avant
    bubble.dweOff = not show
    if not show then
        bubble:Hide()
        return
    end
    local sk = DWE.BubbleSkin and DWE.BubbleSkin()
    if DWE.catStarting and DWE.ThemeBubbleSkin then sk = DWE.ThemeBubbleSkin() or sk end
    local name = sk and STYLES[sk.bubble] and sk.bubble or "game"
    local changed = styleName ~= name
    ApplyStyle(name)
    -- Police : celle des bulles du jeu pour le style "jeu", celle choisie dans les options
    -- pour le style "fantasy" ; taille de l'option "Taille de police" dans les deux cas.
    -- Meme taille que les choix de la roue (2 points de plus que le texte du popup).
    local size = (tonumber(DialogueWheelE_FontSize) or 13) + 2
    local face = (name == "fantasy" or STYLES[name].optFont) and DWE.FontPath(DWE.ThemeFontId())
        or (ChatBubbleFont and ChatBubbleFont:GetFont()) or STANDARD_TEXT_FONT
    -- Bulle de GW2 UI : sa police ; la taille reste celle de l'option "Taille de police" (a
    -- l'echelle de GW2 UI, 11 a l'echelle du monde, le texte etait juge trop gros).
    if DWE.Gw2Native and DWE.Gw2Native(name) then
        face = UNIT_NAME_FONT or STANDARD_TEXT_FONT
    end
    -- Police choisie dans les options : elle passe avant celle du style, quelle que soit la bulle.
    if DWE.FontChosen and DWE.FontChosen() then face = DWE.FontPath(DWE.ThemeFontId()) end
    if bubble.fontKey ~= face .. size then
        bubble.fontKey = face .. size
        DWE.SafeSetFont(text, face, size)
        -- (lignes deja ecrites et bord adouci : copies du texte, a remettre a la nouvelle police)
        if DWE.BubbleRecolor then DWE.BubbleRecolor() end
        changed = true
    end
    if changed then DWE.Bubble.Refit() end
    if not bubble.pinned then
        if DWE.EnsureTextPlaced then DWE.EnsureTextPlaced() end
        bubble:ClearAllPoints()
        bubble:SetPoint("BOTTOMRIGHT", textBox, "BOTTOMRIGHT", 0, 0)
        DWE.SetGripCorner(bubble, "BOTTOMRIGHT")
    end
    bubble:Show()
end

-- Bulle sans pointe (donjons) : redessinee tout de suite si elle change.
function DWE.Bubble.SetNoTail(on)
    on = on and true or false
    if (DWE.bubbleNoTail == true) == on then return end
    DWE.bubbleNoTail = on
    if styleName then local n = styleName; styleName = nil; pcall(ApplyStyle, n) end
end
-- Bulle posee a l'ecran (donjons), son bas au point (x, y) depuis le centre.
function DWE.Bubble.PinScreen(x, y)
    if DWE.catSaying and DWE.BubbleCatEnd then DWE.BubbleCatEnd() end
    bubble.dwePin = nil
    bubble:ClearAllPoints()
    bubble:SetPoint("BOTTOM", UIParent, "CENTER", x or 0, y or 0)
    bubble.pinned = true
    DWE.SetGripCorner(bubble, "BOTTOM")
end
-- Accroche la bulle au-dessus de la plaque du PNJ (nil = position fixe).
function DWE.Bubble.Pin(plate, x, y)
    if DWE.catSaying and DWE.BubbleCatEnd then DWE.BubbleCatEnd() end
    bubble:ClearAllPoints()
    if plate then
        local dx = DWE.bubbleTipDX or 0
        bubble:SetPoint("BOTTOM", plate, "CENTER", (x or 0) + dx, (y or 0) + (DWE.bubbleTipDY or 0))
        bubble.dwePin = { plate, x or 0, y or 0 }
        bubble.pinned = true
        DWE.SetGripCorner(bubble, "BOTTOM")
    else
        bubble.pinned = false
        bubble.dwePin = nil
        if DWE.EnsureTextPlaced then DWE.EnsureTextPlaced() end
        bubble:SetPoint("BOTTOMRIGHT", textBox, "BOTTOMRIGHT", 0, 0)
        DWE.SetGripCorner(bubble, "BOTTOMRIGHT")
    end
end

--------------------------------------------------------------------------------
-- Popup des autres themes : apparition progressive, seulement avec Spoken
--------------------------------------------------------------------------------
-- Si Spoken est installe, le texte du popup apparait lettre apres lettre : au rythme de la
-- voix quand Spoken lit ce texte, sinon a vitesse fixe (plus rapide que la bulle : tout le
-- texte est d'un seul bloc). Sans Spoken : texte affiche d'un coup, comme avant.
-- Clic gauche sur le popup : afficher tout le texte.

-- Ecriture fluide de Storytale pour le cadre de texte des themes sans bulle (Nearyn 07/12 :
-- « on utilise le fondu Storytale PARTOUT »). Avant, le cadre gardait le fondu du jeu
-- (SetAlphaGradient), qui avance lettre par lettre (texte saccade). Meme principe que la bulle :
-- chaque ligne est un texte ordinaire, la ligne en cours est devoilee au pixel pres et son bord
-- adouci par des bandes de plus en plus transparentes. Le vrai texte reste en place, invisible,
-- pour la taille du cadre ; il revient a la fin de l'ecriture.
do
    local BANDS, EDGE = 6, 26
    function DWE.NewSoftWriter(fs, parent)
        local o = { lines = {}, bands = {} }
        local holder = CreateFrame("Frame", nil, parent)
        holder:SetAllPoints(parent)
        if holder.SetFrameLevel and parent.GetFrameLevel then holder:SetFrameLevel((parent:GetFrameLevel() or 0) + 2) end
        local measure = holder:CreateFontString(nil, "OVERLAY")
        measure:Hide()
        if measure.SetWordWrap then measure:SetWordWrap(false) end
        local function Look(dst)
            pcall(function()
                local f, size, flags = fs:GetFont()
                if f and size then dst:SetFont(f, size, flags or "") end
            end)
            -- (couleur sans sa transparence : le vrai texte est cache par SetAlpha(0), que le jeu
            -- range dans la couleur du texte ; copiee telle quelle, la ligne en cours restait
            -- invisible et le texte apparaissait ligne par ligne, Nearyn 07/12)
            pcall(function() local r, g, b = fs:GetTextColor() dst:SetTextColor(r, g, b, 1) end)
            pcall(function() dst:SetShadowOffset(fs:GetShadowOffset()) end)
            pcall(function() dst:SetShadowColor(fs:GetShadowColor()) end)
        end
        local function Width(t)
            if t == "" then return 0 end
            measure:SetText(t)
            local ok, w = pcall(measure.GetUnboundedStringWidth or measure.GetStringWidth, measure)
            return (ok and type(w) == "number") and w or 0
        end
        -- Hauteur d'une ligne + l'espace du jeu entre les lignes (SetSpacing du vrai texte : sans
        -- lui, les lignes en cours d'ecriture etaient serrees puis s'ecartaient a la fin, 08/12).
        local function LineH()
            if measure.SetSpacing then pcall(measure.SetSpacing, measure, 0) end
            measure:SetText("Ag")
            local ok1, h1 = pcall(measure.GetStringHeight, measure)
            measure:SetText("Ag\nAg")
            local ok2, h2 = pcall(measure.GetStringHeight, measure)
            h1, h2 = ok1 and h1 or 14, ok2 and h2 or 30
            local lh = (h2 or 0) - (h1 or 0)
            if lh <= 4 then lh = h1 or 14 end
            local okS, sp = pcall(function() return fs:GetSpacing() end)
            sp = (okS and type(sp) == "number") and sp or (fs.dweSpacing or 0)
            return lh + sp
        end
        local function Line(i)
            local l = o.lines[i]
            if not l then
                l = holder:CreateFontString(nil, "OVERLAY")
                l:SetJustifyH("LEFT")
                l:SetJustifyV("TOP")
                if l.SetWordWrap then l:SetWordWrap(false) end
                o.lines[i] = l
            end
            return l
        end
        local function Band(i)
            local c = o.bands[i]
            if not c then
                local f = CreateFrame("Frame", nil, holder)
                if f.SetClipsChildren then f:SetClipsChildren(true) end
                local t = f:CreateFontString(nil, "OVERLAY")
                t:SetJustifyH("LEFT")
                t:SetJustifyV("TOP")
                if t.SetWordWrap then t:SetWordWrap(false) end
                c = { f = f, fs = t }
                o.bands[i] = c
            end
            return c
        end
        -- Lignes (memes coupures que le jeu : retour a la ligne quand le mot ne tient plus).
        local function Setup(seg)
            local okW, width = pcall(fs.GetWidth, fs)
            width = (okW and type(width) == "number" and width > 0) and width or 300
            local okF, face, size = pcall(fs.GetFont, fs)
            local okC, r, g, b = pcall(fs.GetTextColor, fs)
            local just = (fs.GetJustifyH and fs:GetJustifyH()) or "LEFT"
            local key = seg .. "\0" .. math.floor(width) .. "\0" .. tostring(okF and face) .. tostring(okF and size)
                .. "\0" .. (okC and string.format("%.2f%.2f%.2f", r or 0, g or 0, b or 0) or "") .. just
            if o.key == key then return end
            o.key = key
            Look(measure)
            local rows, line, lineStart, pos, eats = {}, "", 1, 1, {}
            -- Retours a la ligne demandes AU JEU : le texte jusqu'a chaque mot est pose dans un
            -- texte cache de la meme largeur, et son nombre de lignes dit ou le jeu coupe (nos
            -- propres mesures differaient parfois d'un mot : « a » changeait de ligne a la fin,
            -- vu en video le 08/12).
            local wrapFS = o.wrapFS
            if not wrapFS then
                wrapFS = holder:CreateFontString(nil, "OVERLAY")
                wrapFS:Hide()
                wrapFS:SetJustifyH("LEFT")
                if wrapFS.SetWordWrap then wrapFS:SetWordWrap(true) end
                o.wrapFS = wrapFS
            end
            Look(wrapFS)
            local okS, sp = pcall(function() return fs:GetSpacing() end)
            sp = (okS and type(sp) == "number") and sp or (fs.dweSpacing or 0)
            if wrapFS.SetSpacing then pcall(wrapFS.SetSpacing, wrapFS, sp) end
            wrapFS:SetWidth(width)
            local pitch = LineH()
            wrapFS:SetText("Ag")
            local okH, h1 = pcall(wrapFS.GetStringHeight, wrapFS)
            local function GameLines(t)
                if not (okH and type(h1) == "number" and h1 > 0 and pitch > 0) then return nil end
                wrapFS:SetText(t)
                local ok, h = pcall(wrapFS.GetStringHeight, wrapFS)
                if not (ok and type(h) == "number" and h > 0) then return nil end
                return 1 + math.max(0, math.floor((h - h1) / pitch + 0.5))
            end
            local useGame = GameLines("Ag") == 1
            local shownRows = 1
            for at, word, after in seg:gmatch("()(%S+)()") do
                local gap = seg:sub(pos, at - 1)
                local acc = 0
                for pi, piece in ipairs(CJKPieces(word)) do
                    local sep = pi == 1 and gap or ""
                    acc = acc + #piece
                    local cand = line == "" and piece or (line .. sep .. piece)
                    local nl = select(2, sep:gsub("\n", ""))
                    local brk, blanks = false, nl - 1
                    if line ~= "" and useGame then
                        local n = GameLines(seg:sub(1, at - 1 + acc))
                        if n and n > shownRows then brk, blanks = true, n - shownRows - 1; shownRows = n end
                    elseif line ~= "" then
                        brk = Width(cand) > width or nl > 0
                    end
                    if brk then
                        rows[#rows + 1] = { text = line, eat = Utf8Len(sep) }
                        -- (lignes vides entre deux paragraphes : gardees, 08/12)
                        for _ = 1, blanks do rows[#rows + 1] = { text = "", eat = 0 } end
                        line = piece
                    else
                        line = cand
                    end
                end
                pos = after
            end
            rows[#rows + 1] = { text = line, eat = 0 }
            -- (texte qui commence par des espaces : la premiere ligne commence apres elles)
            local lead = Utf8Len(seg:match("^%s*") or "")
            -- (lignes vides au debut du texte, ex. « \nWell now... » de Krom : le jeu les montre,
            -- l'ecriture les sautait et le texte descendait d'une ligne a la fin, Nearyn 10/12)
            local _, nlead = (seg:match("^%s*") or ""):gsub("\n", "")
            local lh = LineH()
            local start = lead + 1
            local okT, tw = pcall(fs.GetWidth, fs)
            for i, rw in ipairs(rows) do
                local l = Line(i)
                Look(l)
                l:SetText(rw.text)
                l:Hide()
                rw.chars = Utf8Len(rw.text)
                rw.start = start
                rw.y = -(i - 1 + nlead) * lh
                start = start + rw.chars + rw.eat
                rw.cum = { [0] = 0 }
                local k = 0
                for ch in rw.text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
                    k = k + 1
                    rw.cum[k] = Width(Utf8Prefix(rw.text, k))
                end
                local full = (okT and type(tw) == "number") and tw or 0
                local lw = rw.cum[rw.chars] or 0
                rw.x = (just == "CENTER" and full > lw) and math.floor((full - lw) / 2 + 0.5)
                    or ((just == "RIGHT" and full > lw) and (full - lw) or 0)
                l:ClearAllPoints()
                l:SetPoint("TOPLEFT", fs, "TOPLEFT", rw.x, rw.y)
            end
            for j = #rows + 1, #o.lines do o.lines[j]:Hide() end
            for bi = 1, 2 * BANDS + 2 do Look(Band(bi).fs) end
            o.rows, o.lh = rows, lh
        end
        local function Edge(c, row, x0, x1, a)
            if x1 - x0 < 0.5 or a <= 0.02 then c.f:Hide() return end
            c.f:ClearAllPoints()
            c.f:SetPoint("TOPLEFT", fs, "TOPLEFT", x0 + row.x, row.y + 2)
            c.f:SetSize(x1 - x0, o.lh + 4)
            c.fs:ClearAllPoints()
            c.fs:SetPoint("TOPLEFT", fs, "TOPLEFT", row.x, row.y)
            if c.fs:GetText() ~= row.text then c.fs:SetText(row.text) end
            c.f:SetAlpha(a)
            c.f:Show()
            c.fs:Show()
        end
        -- pos : lettres deja ecrites (avec la part de la lettre en cours) ; limit : derniere lettre
        -- que le bord adouci peut toucher.
        function o.Show(seg, pos, limit, edgeK)
            Setup(seg)
            local rows = o.rows
            local ri, row
            for i, r in ipairs(rows) do
                -- (ligne suivante des que sa 1re lettre commence : avant, on restait une lettre de
                -- trop sur la fin de ligne, l'ecriture s'arretait le temps d'une lettre a chaque
                -- passage a la ligne du cadre, Nearyn 10/12, video « hands of | the »)
                if pos < r.start + r.chars + r.eat - 1 or i == #rows then ri, row = i, r break end
            end
            if not row then return end
            for i, r in ipairs(rows) do
                local l = o.lines[i]
                if i < ri then l:SetAlpha(1) l:Show() else l:Hide() end
            end
            local col = math.max(0, math.min(row.chars, pos - row.start + 1))
            local c0 = math.floor(col)
            local x = row.cum[c0] + (col - c0) * ((row.cum[math.min(row.chars, c0 + 1)] or row.cum[c0]) - row.cum[c0])
            -- (espace avale en fin de ligne : le bord le traverse au lieu de se figer, comme la bulle)
            local spW = (row.eat or 0) > 0 and Width(" ") or 0
            if spW > 0 then x = x + math.max(0, math.min(row.eat, pos - row.start + 1 - row.chars)) * spW end
            local lc = math.max(0, math.min(row.chars, (limit or math.huge) - row.start + 1))
            local xmax = math.max(x, row.cum[math.floor(lc)] or x)
            local bw = EDGE * math.max(0.04, math.min(1, edgeK or 1)) / BANDS
            for bi = 1, BANDS + 1 do
                local x0, x1, a
                if bi == 1 then x0, x1, a = 0, x, 1
                else
                    x0 = x + (bi - 2) * bw
                    x1 = x0 + bw
                    a = 1 - (bi - 1.5) / BANDS
                end
                Edge(Band(bi), row, x0, math.min(x1, xmax), a)
            end
            -- Fin de ligne : le bord continue au debut de la ligne suivante.
            local nxt = rows[ri + 1]
            local rowW = row.cum[row.chars] or 0
            local xmax2 = 0
            if nxt and limit then
                local lc2 = math.max(0, math.min(nxt.chars, limit - nxt.start + 1))
                xmax2 = nxt.cum[math.floor(lc2)] or 0
            end
            for bi = 2, BANDS + 1 do
                local c = Band(BANDS + bi)
                if not nxt then c.f:Hide()
                else
                    local x0 = x + (bi - 2) * bw - rowW - (row.eat or 0) * spW
                    Edge(c, nxt, math.max(0, x0), math.min(x0 + bw, xmax2), 1 - (bi - 1.5) / BANDS)
                end
            end
            o.shown = true
        end
        -- 1er mot avant la voix : lettres entieres opaques, la lettre en cours seule avec une
        -- transparence uniforme, rien au-dela (comme la bulle). Le bord adouci normal montrait
        -- d'un coup tout « The » en fondu, puis s'etirait lentement sur « mountain » (Nearyn 09/12).
        function o.ShowLetters(seg, pos)
            Setup(seg)
            local row = o.rows and o.rows[1]
            if not row then return end
            for i, l in pairs(o.lines) do l:Hide() end
            local col = math.max(0, math.min(row.chars, pos - row.start + 1))
            local c0 = math.floor(col)
            local x0 = row.cum[c0] or 0
            local x1 = row.cum[math.min(row.chars, c0 + 1)] or x0
            Edge(Band(1), row, 0, x0, 1)
            Edge(Band(2), row, x0, x1, math.max(0.03, col - c0))
            for bi = 3, 2 * BANDS + 2 do Band(bi).f:Hide() end
            o.shown = true
        end
        -- Passages a la ligne : lettre ou commence l'espace avale par le retour a la ligne, et
        -- combien de lettres il avale (memes coupures que le jeu).
        function o.Wraps(seg)
            Setup(seg)
            if o.wrapKey == o.key then return o.wrapList end
            local list = {}
            for i, r in ipairs(o.rows or {}) do
                if i < #o.rows and (r.eat or 0) > 0 then list[#list + 1] = { at = r.start + r.chars, eat = r.eat } end
            end
            o.wrapKey, o.wrapList = o.key, list
            return list
        end
        function o.Hide()
            for _, l in pairs(o.lines) do l:Hide() end
            for _, c in pairs(o.bands) do c.f:Hide() end
            o.shown = nil
        end
        function o.Lines() local n = 0 for _, l in pairs(o.lines) do if l:IsShown() then n = n + 1 end end return n end
        return o
    end
end

-- Position affichee : l'espace avale par un retour a la ligne ne se voit pas, mais il prenait
-- le temps d'une lettre ; l'ecriture semblait s'arreter un instant a chaque debut de ligne
-- (Nearyn 09/12, videos : toutes les petites accroches hors ponctuation, bulle et cadre). Son
-- temps est reparti : un peu plus vite sur les WRAP_RAMP dernieres lettres de la ligne, un peu
-- moins vite sur les WRAP_RAMP premieres de la suivante. Aucun arret, et aucune avance qui
-- s'accumule de ligne en ligne (la voix et les pauses de ponctuation restent a leur place).
DWE.WRAP_RAMP = 3
-- (rendu du temps gagne : sur WRAP_AFTER lettres apres le retour a la ligne, et non sur 3 ; le
-- debut de chaque ligne ralentissait visiblement, « in | book », « able | to », Nearyn 10/12)
DWE.WRAP_AFTER = 30
function DWE.SkipWraps(p, wraps, len)
    if not wraps or #wraps == 0 then return p end
    local R, RA, extra = DWE.WRAP_RAMP, DWE.WRAP_AFTER, 0
    for _, w in ipairs(wraps) do
        local k = w.at - 1 -- lettres jusqu'a la fin de la ligne
        local e = w.eat
        if p <= k - R then break end
        if p <= k then extra = extra + e * (p - (k - R)) / R
        elseif p <= k + e then extra = extra + e
        elseif p < k + e + RA then extra = extra + e * (1 - (p - (k + e)) / RA) end
    end
    local d = p + extra
    if len and d > len then d = len end
    return d
end

-- Espaces entre les mots : invisibles, ils prenaient pourtant le temps d'une lettre ; le mot
-- ecrit restait fige un instant avant le suivant (« to | help », « in | book », Nearyn 10/12).
-- Comme pour les retours a la ligne : on passe l'espace vite (sur la lettre d'avant) et on rend
-- ce temps sur les lettres du mot suivant. Aucune avance ne s'accumule.
local gapCache = setmetatable({}, { __mode = "k" })
function DWE.TextGaps(seg, wraps)
    if type(seg) ~= "string" then return wraps end
    local key = seg
    local c = gapCache[wraps or gapCache] and gapCache[wraps or gapCache][key]
    if c then return c end
    local list, wrapAt = {}, {}
    for _, w in ipairs(wraps or {}) do wrapAt[w.at] = true list[#list + 1] = { k = w.at - 1, e = w.eat, R = DWE.WRAP_RAMP, RA = DWE.WRAP_AFTER } end
    local i, prevSpace, chars = 0, false, {}
    for ch in seg:gmatch("[%z\1-\127\194-\244][\128-\191]*") do i = i + 1 chars[i] = ch end
    for k = 2, #chars - 1 do
        if chars[k] == " " and chars[k - 1] ~= " " and chars[k + 1] ~= " " and chars[k - 1] ~= "\n" and not wrapAt[k] then
            local wl = 0
            for j = k + 1, #chars do if chars[j]:find("^%s") then break end wl = wl + 1 end
            list[#list + 1] = { k = k - 1, e = 1, R = 1, RA = math.max(2, math.min(8, wl)) }
        end
    end
    table.sort(list, function(a, b) return a.k < b.k end)
    local t = gapCache[wraps or gapCache] or {}
    gapCache[wraps or gapCache] = t
    t[key] = list
    return list
end
function DWE.WrapGaps(wraps)
    local list = {}
    for _, w in ipairs(wraps or {}) do list[#list + 1] = { k = w.at - 1, e = w.eat, R = DWE.WRAP_RAMP, RA = DWE.WRAP_AFTER } end
    return list
end
function DWE.SkipGaps(p, gaps, len)
    if not gaps or #gaps == 0 then return p end
    local extra = 0
    for _, g in ipairs(gaps) do
        local k, e, R, RA = g.k, g.e, g.R, g.RA
        if p <= k - R then break end
        if p <= k then extra = extra + e * (p - (k - R)) / R
        elseif p <= k + e then extra = extra + e
        elseif p < k + e + RA then extra = extra + e * (1 - (p - (k + e)) / RA) end
    end
    local d = p + extra
    if len and d > len then d = len end
    return d
end

local POPUP_SPEED = 45
local textBody = DWE.textBody
local popupHasGradient = textBody.SetAlphaGradient ~= nil
local pop = { phase = "idle" }
local popFrame = CreateFrame("Frame")
popFrame:Hide()
local popSoft = DWE.NewSoftWriter(textBody, DWE.textBox)
DWE.popupFrame = popFrame
DWE.popupSoft = popSoft

local function PopupShowAll()
    pop.phase = "idle"
    popFrame:Hide()
    -- Tout visible, quel que soit le texte affiche (ex. "(Aucun texte disponible)").
    if popupHasGradient then textBody:SetAlphaGradient(100000, 1) end
    popSoft.Hide()
    textBody:SetAlpha(1)
end

function DWE.Bubble.PopupText(s)
    if s == pop.raw and not IsSecret(s) then return end
    pop.raw = s
    pop.manual, pop.clip, pop.clipMatch = nil, nil, nil
    pop.wmap, pop.posW, pop.timed, pop.generated = nil, nil, nil, nil
    pop.voiced, pop.age, pop.holdT = nil, 0, 0
    pop.lastTarget, pop.tvel, pop.spd, pop.genStops, pop.genWaitAt, pop.genNextIn = nil, nil, nil, nil, nil, nil
    pop.setAt = GetTime and GetTime() or nil
    pop.len = (type(s) == "string" and not IsSecret(s)) and Utf8Len(s) or 0
    -- "Tout d'un coup" et "Avance manuelle" : le cadre de texte (themes sans bulle) n'a qu'une
    -- partie, montree entiere, sans suivre la voix.
    local whole = DialogueWheelE_BubbleMode == "page" or DialogueWheelE_BubbleMode == "manual"
    -- (texte retenu meme affiche d'un coup : l'avance manuelle s'en sert pour couper la voix)
    pop.norm = (type(s) == "string" and not IsSecret(s)) and Normalize(s) or nil
    -- (sans le fondu du jeu, versions Classic : l'ecriture de Storytale suffit ; seul un texte
    -- avec ses propres codes, qui en a besoin, se montre alors d'un coup)
    if whole or not SpokenInstalled() or IsSecret(s) or pop.len == 0
        or (not popupHasGradient and s:find("|", 1, true)) then
        PopupShowAll()
        return
    end
    pop.norm = Normalize(s)
    pop.words, pop.total = BuildWords({ s }), pop.len
    AddLineBreaks(pop.words, s)
    pop.wmap, pop.posW = BuildMap(pop.words, pop.len), nil
    pop.typed, pop.phase, pop.shownN = 0, "typing", 0
    -- Ecriture de Storytale (sans le fondu du jeu) ; le texte avec ses propres codes (couleur,
    -- lien) garde l'ancien fondu, ses codes ne se coupent pas en lignes.
    pop.soft = not s:find("|", 1, true) or nil
    -- Debut cale sur la voix, comme la bulle (Nearyn 09/12 23h : le cadre ecrivait « The
    -- mountain » avant la voix puis l'attendait) : 1er mot en fondu regulier jusqu'au lancement
    -- du son, puis fini quand la voix l'a dit (DWE.HoldFirst, DWE.FirstWordStep).
    -- (exactement comme la bulle, preVoice compris : la vitesse rejoint celle de la voix en
    -- douceur ; sans lui, le cadre accrochait entre « The » et « mountaineers », Nearyn 09/12)
    pop.holdFirst, pop.vAt, pop.firstW, pop.preVoice, pop.firstLen, pop.edgeAt = nil, nil, nil, nil, nil, nil
    if pop.soft then
        local word = s:match("^%s*([^%s%p]+)") or ""
        pop.holdFirst, pop.preVoice = true, true
        pop.firstW = math.max(1, math.min(DWE.FIRST_WORD_MAX or 4, Utf8Len(word)))
        pop.firstLen = math.max(1, Utf8Len(word))
    end
    if pop.soft then
        if popupHasGradient then textBody:SetAlphaGradient(100000, 1) end
        textBody:SetAlpha(0)
        popSoft.Hide()
    else
        textBody:SetAlpha(1)
        GradientAt(textBody, 0)
    end
    popFrame:Show()
    DWE.PerfTypingStarted()
end

-- Tout le texte d'un coup (double page d'un livre : l'ecriture progressive ne suit qu'une page).
function DWE.Bubble.PopupInstant()
    pop.phase = nil
    PopupShowAll()
end

popFrame:SetScript("OnUpdate", DWE.Prof("texte progressif", function(_, elapsed)
    if pop.phase ~= "typing" then popFrame:Hide() return end
    pop.age = (pop.age or 0) + elapsed
    local share, length = SpokenShare(pop)
    if share == "hold" then
        pop.holdT = (pop.holdT or 0) + elapsed
        if pop.holdT < HOLD_MAX then return end
        share = nil
    else
        pop.holdT = 0
    end
    if share and length then
        pop.voiced = true
        pop.typed = VoiceStep(pop, pop.typed, share, length, elapsed)
    else
        if pop.holdFirst and DWE.HoldFirst and (pop.age or 0) < DWE.VOICE_WAIT then
            pop.typed = DWE.HoldFirst(pop, pop.typed, pop.typed, elapsed)
        else
            pop.holdFirst = nil
            pop.typed = pop.typed + elapsed * SPOKEN_PACE * StartFactor(pop) -- le popup ne s'ecrit qu'avec Spoken
        end
    end
    if pop.typed >= pop.len then
        PopupShowAll()
    elseif pop.soft then
        -- (le cadre montre un autre texte, livre, note : tout de suite en entier)
        if textBody:GetText() ~= pop.raw then PopupShowAll() return end
        if not textBody:IsVisible() then popSoft.Hide() return end
        if pop.firstLen and pop.typed < pop.firstLen and not pop.edgeAt then
            pop.shownN = math.floor(pop.typed)
            popSoft.ShowLetters(pop.raw, pop.typed)
        else
            if pop.firstLen and not pop.edgeAt then pop.edgeAt = pop.age or 0 end
            local pw = popSoft.Wraps(pop.raw)
            local d = DWE.SkipGaps(pop.typed, pop.generated and DWE.WrapGaps(pw) or DWE.TextGaps(pop.raw, pw), pop.len)
            local n = math.floor(d)
            pop.shownN = n
            popSoft.Show(pop.raw, d, n + FADE_LETTERS, DWE.EdgeK(pop))
        end
    else
        local n = math.floor(pop.typed)
        if n ~= pop.shownN then
            pop.shownN = n
            GradientAt(textBody, n)
        end
    end
end))

-- Cadre de texte et sous-titres (themes sans bulle) : la suite n'est pas affichee pendant
-- l'ecriture. Avec l'option des points de progression, une fine barre en bas du cadre se remplit
-- du premier au dernier mot (01/12).
do
    local bar = CreateFrame("Frame", nil, textBox)
    bar:SetPoint("BOTTOM", textBox, "BOTTOM", 0, 6)
    bar:SetSize(120, 2)
    bar:Hide()
    bar.back = bar:CreateTexture(nil, "BACKGROUND")
    bar.back:SetTexture([[Interface\Buttons\WHITE8X8]])
    bar.back:SetAllPoints()
    -- (theme Cinematique : une jauge, option A choisie par Nearyn 09/12 sur maquette : contour
    -- d'un pixel en haut et en bas sur toute la longueur, qui s'efface vers les bouts comme les
    -- filets verticaux du theme ; la partie remplie, doree, au milieu ; le reste vide. Avant, une
    -- barre pleine sur un rail : on aurait dit deux barres l'une sur l'autre.)
    bar.lines = {}
    for i = 1, 4 do
        bar.lines[i] = bar:CreateTexture(nil, "BACKGROUND")
        bar.lines[i]:Hide()
    end
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetTexture([[Interface\Buttons\WHITE8X8]])
    bar.fill:SetPoint("TOPLEFT")
    bar.fill:SetPoint("BOTTOMLEFT")
    DWE.popupProgress = bar
    DWE.CINE_GAUGE_ALPHA = 0.45 -- contour de la jauge (comme sur la maquette)
    -- (A : jauge avec contour ; B : fine, rail apres la partie remplie. Nearyn essaie la B, 09/12)
    DWE.CINE_GAUGE = "B"
    function DWE.PopupProgress()
        if pop.phase ~= "typing" or DWE.bookMode or (pop.len or 0) <= 0 then return nil end
        return math.min(1, (pop.typed or 0) / pop.len)
    end
    local function Wanted()
        return DialogueWheelE_BubbleProgress == true and textBox:IsShown() and DWE.PopupProgress() ~= nil
    end
    bar:SetScript("OnUpdate", function(self)
        local part = Wanted() and DWE.PopupProgress()
        if not part then self:Hide() return end
        -- (sous-titres du theme Cinematique : la barre sous le texte, pas sur la ligne du nom)
        local cine = DWE.IsCinema and DWE.IsCinema()
        if cine ~= self.cine then
            self.cine = cine
            self:ClearAllPoints()
            -- (un peu plus d'air sous le texte : -8 collait a la derniere ligne, Nearyn 09/12)
            if cine then self:SetPoint("TOP", textBody, "BOTTOM", 0, -14)
            -- (cadre : sous la derniere ligne, pas au bas du cadre, ou elle barrait cette ligne
            -- quand le texte remplissait le cadre, Nearyn 09/12)
            -- (-11 : -6 touchait presque la derniere ligne ; reste dans la marge du cadre)
            else self:SetPoint("TOP", textBody, "BOTTOM", 0, -11) end
        end
        local okW, w = pcall(textBox.GetWidth, textBox)
        w = (okW and type(w) == "number") and math.max(60, math.min(240, w * 0.35)) or 120
        self:SetWidth(w)
        local px = (cine and DWE.PixelSize and DWE.PixelSize(self)) or 1
        local lay = cine and (tostring(px) .. tostring(DWE.CINE_GAUGE)) or false
        if self.layPx ~= lay then
            self.layPx = lay
            local L, f = self.lines, self.fill
            for _, t in ipairs(L) do t:ClearAllPoints() end
            f:ClearAllPoints()
            if cine and DWE.CINE_GAUGE == "A" then
                self:SetHeight(5 * px)
                for i, t in ipairs(L) do
                    local top = i <= 2
                    local left = i % 2 == 1
                    t:SetHeight(px)
                    t:SetPoint(top and (left and "TOPLEFT" or "TOPRIGHT") or (left and "BOTTOMLEFT" or "BOTTOMRIGHT"))
                    t:SetPoint(top and (left and "TOPRIGHT" or "TOPLEFT") or (left and "BOTTOMRIGHT" or "BOTTOMLEFT"),
                        self, top and "TOP" or "BOTTOM", 0, 0)
                end
                f:SetHeight(px)
                f:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -2 * px)
            elseif cine then
                -- option B : fine ; le rail ne commence qu'au bout de la partie remplie et
                -- s'efface vers la droite, il ne passe jamais dessous
                self:SetHeight(2)
                f:SetPoint("TOPLEFT"); f:SetPoint("BOTTOMLEFT")
                L[1]:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, 0)
                L[1]:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
            else
                self:SetHeight(2)
                f:SetPoint("TOPLEFT"); f:SetPoint("BOTTOMLEFT")
            end
        end
        local r, g, b = textBody:GetTextColor()
        if cine then
            -- (rail dans la couleur et l'opacite des filets verticaux du theme ; partie remplie
            -- dans la couleur du texte. Sans SetVertexColor apres le degrade : il le remplacait
            -- par du blanc opaque, la barre paraissait pleine, Nearyn 09/12)
            local st = DWE.THEME_STYLES and DWE.THEME_STYLES.cinema
            local c = (st and st.hdr) or { 0.85, 0.66, 0.32 }
            local a = DWE.CINE_GAUGE == "A" and DWE.CINE_GAUGE_ALPHA or (DWE.CINE_SEP_ALPHA or 0.3)
            local key = string.format("%.3f %.3f %.3f %.3f %s", c[1], c[2], c[3], a, tostring(DWE.CINE_GAUGE))
            if self.fadeKey ~= key then
                self.fadeKey = key
                local mk = rawget(_G, "CreateColor")
                for i, t in ipairs(self.lines) do
                    local rising = i % 2 == 1
                    if DWE.CINE_GAUGE ~= "A" then rising = false end
                    t:SetColorTexture(1, 1, 1, 1)
                    local ok = false
                    if t.SetGradient and mk then
                        ok = pcall(t.SetGradient, t, "HORIZONTAL", mk(c[1], c[2], c[3], rising and 0 or a), mk(c[1], c[2], c[3], rising and a or 0))
                    end
                    if not ok and t.SetGradientAlpha then
                        ok = pcall(t.SetGradientAlpha, t, "HORIZONTAL", c[1], c[2], c[3], rising and 0 or a, c[1], c[2], c[3], rising and a or 0)
                    end
                    if not ok then t:SetColorTexture(c[1], c[2], c[3], a * 0.6) end
                end
            end
            self.back:Hide()
            for i, t in ipairs(self.lines) do t:SetShown(DWE.CINE_GAUGE == "A" or i == 1) end
        else
            self.fadeKey = nil
            for _, t in ipairs(self.lines) do t:Hide() end
            self.back:Show()
        end
        self.back:SetVertexColor(r, g, b, 0.22)
        if cine then
            -- (partie remplie doree aussi, couleur du titre du theme, Nearyn 09/12)
            local st = DWE.THEME_STYLES and DWE.THEME_STYLES.cinema
            local c = (st and st.hdr) or { 0.85, 0.66, 0.32 }
            self.fill:SetVertexColor(c[1], c[2], c[3], 0.85)
        else
            self.fill:SetVertexColor(r, g, b, 0.85)
        end
        self.fill:SetWidth(math.max(0.01, w * part))
    end)
    local watch = CreateFrame("Frame", nil, textBox)
    watch:SetScript("OnUpdate", function()
        if Wanted() then
            if not bar:IsShown() then bar:Show() end
        elseif bar:IsShown() then bar:Hide() end
    end)
end

textBox:HookScript("OnMouseUp", function(_, button)
    if button == "LeftButton" and pop.phase == "typing" then
        pop.manual = true
        PopupShowAll()
    end
end)

DWE.choiceBox:HookScript("OnHide", function()
    bubble:Hide()
    state.raw, state.phase = nil, "idle"
    pop.raw = nil
    PopupShowAll()
end)

-- Poignee : largeur libre (la hauteur suit le texte).
DWE.MakeResizeGrip(bubble, {
    get = function() return MaxWidth(), 0 end,
    set = function(w)
        DialogueWheelE_BubbleWidth = math.floor(math.max(100, math.min(700, w)))
        DWE.Bubble.Refit()
    end,
})

ApplyStyle("game")

-- La voix vient-elle du PNJ a qui l'on parle ? (pas d'un livre, pas d'un autre PNJ)
function DWE.BubbleVoiceIsNPC(clip)
    local f = DWE.SpokenFocus
    if f and f.IsBook and f.IsBook(clip) then return false end
    local who = f and f.SpeakerOf and f.SpeakerOf(clip)
    local npc = UnitName and UnitName("npc")
    if type(who) ~= "string" or type(npc) ~= "string" then return true end
    if (issecretvalue and (issecretvalue(who) or issecretvalue(npc))) then return true end
    return who == npc
end

--------------------------------------------------------------------------------
-- Avance manuelle sans voix : on lit a son rythme, Spoken ne lit pas le dialogue. La voix de ce
-- texte est arretee des qu'elle commence (Skip de l'API publique de Spoken). (Une voix qui lirait
-- partie par partie demande a Spoken de reprendre une replique au milieu : pas encore possible.)
--------------------------------------------------------------------------------
local muteFrame = CreateFrame("Frame")
local muteAcc, mutedClip = 0, nil
local function VoiceOf(st, clip)
    if not (st and st.norm and st.setAt) then return false end
    local present = type(clip.present) == "table" and clip.present or {}
    if SameText(st, present.transcript or clip.text) then return true end
    local started = ClipStart(clip)
    return started ~= nil and DWE.BubbleVoiceIsNPC(clip) and started >= st.setAt - 1 and started <= st.setAt + 6
end
-- Avance manuelle avec la voix (Spoken:GetSentences / HoldAfter, #1395) : quand le pack de voix
-- garde la replique en phrases, la voix lit la partie affichee et s'arrete a sa fin ; elle repart
-- quand le joueur tourne la partie. Sans phrases, la voix reste coupee (Spoken ne sait que
-- reprendre au debut).
local held = { clip = nil, page = nil, paused = false }
local FirstSentence
DWE.ManualHeld = held
-- (trace pour un test en jeu : /run DWE.manualTraceOn = true, puis
-- /run for _,l in ipairs(DWE.manualTrace) do print(l) end)
DWE.manualTrace = {}
local function Trace(msg)
    if not DWE.manualTraceOn then return end
    local t = DWE.manualTrace
    if #t >= 60 then table.remove(t, 1) end
    t[#t + 1] = string.format("%.1f %s", GetTime() % 1000, msg)
end
local function SentencesOf(api, clip)
    if not (api and type(api.GetSentences) == "function" and type(api.HoldAfter) == "function") then return nil end
    local ok, list = pcall(api.GetSentences, api, clip)
    if ok and type(list) == "table" and #list > 1 then return list end
    return nil
end
-- Fin de la phrase de la voix (part de la replique) en lettres du texte de la bulle : avec les
-- vraies durees des mots, le premier mot de la phrase suivante ; sinon, la meme part du texte.
local function TextPos(clip, share)
    local total = state.total or 0
    local cap = SpokenCaption(clip)
    if cap and cap.timed and #cap.words > 0 and state.words and #state.words > 0 then
        local i = WordAtWeight(cap.words, share * (tonumber(cap.totalWeight) or 0))
        local n, m = #cap.words, #state.words
        local j = (n == m) and i or math.min(m, math.floor((i - 1) / n * m) + 1)
        local w = state.words[j]
        if w then return w.start end
    end
    return share * total
end
-- Premiere phrase de la voix dans la partie `k` : celle qui suit les phrases finies avant elle.
function FirstSentence(api, k)
    local list = SentencesOf(api, held.clip)
    if not list or not state.lens then return nil end
    local segStart = 0
    for i = 1, k - 1 do segStart = segStart + (state.lens[i] or 0) end
    local n = 0
    for j = 1, #list - 1 do
        if TextPos(held.clip, tonumber(list[j].finish) or 1) <= segStart + 3 then n = j else break end
    end
    return n + 1
end
function DWE.ManualVoiceJumps()
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    return api ~= nil and type(api.PlayFromSentence) == "function"
end
-- La voix s'arrete a la derniere phrase qui finit dans la partie affichee.
local function HoldPage(api)
    local clip = held.clip
    local list = SentencesOf(api, clip)
    if not list or not state.lens or not state.segs then return end
    local k = state.index or 1
    -- (recalcule aussi quand la bulle prend son nouveau texte, ouverte apres le depart de la voix)
    if held.page == k and held.setAt == state.setAt then return end
    held.page, held.setAt = k, state.setAt
    local best
    if k < #state.segs then
        local segEnd = 0
        for i = 1, k do segEnd = segEnd + (state.lens[i] or 0) end
        for j = 1, #list - 1 do
            if TextPos(clip, tonumber(list[j].finish) or 1) <= segEnd + 3 then best = j else break end
        end
    end
    local okH, res = pcall(api.HoldAfter, api, clip, best)
    Trace(string.format("page %d/%d segEnd=%s total=%s best=%s -> %s %s", k, #state.segs,
        tostring(state.lens[k]), tostring(state.total), tostring(best), tostring(okH), tostring(res)))
end
local function ReleaseHeld(api, why)
    local clip = held.clip
    if clip then
        Trace("release " .. tostring(why))
        -- (gardee pour la relire si le joueur revient en arriere une fois la voix finie)
        held.last, held.lastSetAt = clip, held.setAt
    end
    held.clip, held.page = nil, nil
    if not (clip and api) then return end
    pcall(api.HoldAfter, api, clip, nil)
    -- (sinon Spoken resterait en pause apres la conversation, et plus rien ne se lirait)
    if held.paused and type(api.IsPaused) == "function" and api:IsPaused() then pcall(api.Resume, api) end
    held.paused = false
end
DWE.ManualTrace = Trace
-- La voix (arretee ou non) est deja passee au-dela de la lettre `pos` du texte de la bulle.
function DWE.ManualVoicePast(pos)
    local cap = held.clip and SpokenCaption(held.clip)
    local p = cap and tonumber(cap.progress)
    return p ~= nil and TextPos(held.clip, p) >= pos - 3
end
-- 1re page en avance manuelle, avec Spoken : elle attend un instant que la voix parte (rien
-- d'affiche), pour s'ecrire avec elle ; sans voix en phrases, elle s'affiche entiere ensuite.
-- (sans cette attente, on voyait la page entiere un instant, puis effacee et reecrite)
DWE.MANUAL_VOICE_WAIT = 0.6
function DWE.ManualWaitVoice()
    -- (page revue apres la fin de la voix : elle attend la voix relancee)
    if held.want and held.want == state.index and state.phase == "typing" and not held.clip then return true end
    if state.phase ~= "typing" or (state.index or 1) ~= 1 or state.manual or state.dots then return false end
    if not SpokenInstalled() then return false end
    local age = state.age or 0
    if age < DWE.MANUAL_VOICE_WAIT then return true end
    return age < 3 and DWE.ManualVoicePending and DWE.ManualVoicePending() or false
end
-- Une replique en phrases de ce texte attend dans la file de Spoken (pas encore partie).
function DWE.ManualVoicePending()
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    if not (api and type(api.GetQueue) == "function") then return false end
    local ok, list = pcall(api.GetQueue, api)
    if not ok or type(list) ~= "table" then return false end
    for _, clip in ipairs(list) do
        if type(clip) == "table" and not clip.textOnly and SentencesOf(api, clip) and VoiceOf(state, clip) then return true end
    end
    return false
end
-- La page s'ecrit avec la voix gardee (sauf si le joueur est revenu en arriere : pages entieres).
function DWE.ManualVoiceTyping()
    return held.clip ~= nil and not state.manual
end
-- Voix finie, joueur qui revient en arriere : la replique peut etre relue (Spoken:Previous).
function DWE.ManualCanReplay()
    if not ManualMode() or held.clip or not held.last or held.lastSetAt ~= state.setAt or state.manual then return false end
    if DialogueWheelE_ManualReread == false then return false end
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    return api ~= nil and type(api.Previous) == "function" and DWE.ManualVoiceJumps()
end
function DWE.ManualReplay(index)
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    if not api then return end
    held.want = index
    Trace("retour page " .. index .. " : voix relancee")
    pcall(api.Previous, api)
end
local function KeepVoice(api, clip)
    local list = SentencesOf(api, clip)
    Trace("keep? " .. tostring(clip and clip.key) .. " sentences=" .. tostring(list and #list))
    if not list then return false end
    if not rawequal(held.clip, clip) then ReleaseHeld(api) end
    held.clip, held.page, held.paused, held.awayT = clip, nil, false, 0
    -- Relue apres un retour en arriere (Spoken:Previous) : la page revient avec la voix.
    if held.want and held.want == (state.index or 1) and bubble:IsShown() and StartSegment then
        Trace("page " .. held.want .. " relue")
        StartSegment(held.want)
    end
    -- (premiere page deja affichee entiere, la voix partie juste apres : elle s'ecrit avec la voix)
    if bubble:IsShown() and (state.index or 1) == 1 and state.phase == "reading" and not state.manual
        and (state.age or 0) < 3 and StartSegment then
        Trace("page 1 reprise avec la voix")
        StartSegment(1)
    end
    mutedClip = clip
    return true
end
local function TickHeld()
    if not held.clip then return end
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    if not api then return end
    local okN, now = pcall(api.GetNowPlaying, api)
    -- (la bulle peut s'ouvrir un peu apres le depart de la voix : on ne lache qu'apres une seconde)
    local away = not bubble:IsShown() or state.phase == "idle"
    held.awayT = away and ((held.awayT or 0) + 0.05) or 0
    if not ManualMode() or held.awayT > 1 or not (okN and rawequal(now, held.clip)) then
        ReleaseHeld(api, string.format("manual=%s shown=%s phase=%s now=%s", tostring(ManualMode()),
            tostring(bubble:IsShown()), tostring(state.phase), tostring(okN and now and now.key)))
        return
    end
    local paused = type(api.IsPaused) == "function" and api:IsPaused()
    local k = state.index or 1
    if held.want then
        -- (la voix vient d'etre relancee par Previous : elle part de la page affichee)
        local want = held.want
        held.want = nil
        local first = FirstSentence(api, want)
        if first and first > 1 and DWE.ManualVoiceJumps() then pcall(api.PlayFromSentence, api, held.clip, first) end
        held.page, held.setAt = nil, nil
    end
    if held.page and held.setAt == state.setAt and k ~= held.page and not away then
        local first = FirstSentence(api, k)
        -- La voix suit la page tournee : en avant seulement si elle n'y est pas encore arrivee
        -- (sinon elle continue), en arriere si l'option "relire" est cochee.
        local back = k < held.page
        local voiceAt = SpokenCaption(held.clip)
        voiceAt = voiceAt and tonumber(voiceAt.progress)
        local segStart = SegStart(k)
        local behind = not voiceAt or TextPos(held.clip, voiceAt) < segStart - 3
        if back and DialogueWheelE_ManualReread == false then first = nil
        elseif not back and not behind and not (held.paused and paused) then first = nil end
        if first and DWE.ManualVoiceJumps() then
            -- Page tournee (en avant ou en arriere) : la voix lit la page affichee, d'ou qu'elle
            -- en soit, comme pour les livres (Spoken:PlayFromSentence).
            Trace(string.format("page %d : la voix part de la phrase %d", k, first))
            held.paused, paused = false, false
            pcall(api.PlayFromSentence, api, held.clip, first)
        elseif k > held.page and held.paused and paused then
            -- (Spoken sans PlayFromSentence : la voix arretee a la fin de la page precedente repart)
            held.paused, paused = false, false
            pcall(api.Resume, api)
        end
    end
    if paused then held.paused = true end
    if not away then HoldPage(api) end
end

function DWE.ManualVoiceCheck()
    if not ManualMode() then return false end
    if not (bubble:IsShown() or (textBox and textBox:IsShown())) then return false end
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    if not (api and type(api.GetNowPlaying) == "function" and type(api.Skip) == "function") then return false end
    local ok, clip = pcall(api.GetNowPlaying, api)
    if not ok or type(clip) ~= "table" or clip.textOnly or rawequal(clip, mutedClip) then return false end
    -- (livre, plaque : jamais coupes, l'avance manuelle ne concerne que les dialogues ; une plaque
    -- s'affiche dans la bulle et etait coupee apres un mot)
    local f = DWE.SpokenFocus
    if f and f.IsBook and f.IsBook(clip) then return false end
    -- le texte ouvert le plus recemment (bulle ou cadre de texte)
    local st = state
    if pop.setAt and (not st.setAt or pop.setAt > st.setAt) then st = pop end
    if not VoiceOf(st, clip) then return false end
    if st == state and KeepVoice(api, clip) then return false end
    Trace("skip (check) " .. tostring(clip.key) .. " st=" .. (st == state and "bubble" or "pop"))
    mutedClip = clip
    pcall(api.Skip, api)
    return true
end
-- Le plus tot possible : des que Spoken lance la voix du PNJ a qui l'on parle (meme image), avant
-- qu'on l'entende ; avec seulement le controle ci-dessus, on entendait un bout de la voix.
local function TalkingTo()
    if not (UnitExists and UnitExists("npc")) then return false end
    return true
end
function DWE.ManualVoiceStarted(clip)
    if ManualMode() and type(clip) == "table" then Trace("started " .. tostring(clip.key)) end
    if not ManualMode() or type(clip) ~= "table" or clip.textOnly then return false end
    local f = DWE.SpokenFocus
    if f and f.IsBook and f.IsBook(clip) then return false end
    if not TalkingTo() or not DWE.BubbleVoiceIsNPC(clip) then return false end
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    if not (api and type(api.Skip) == "function") then return false end
    if KeepVoice(api, clip) then return false end
    Trace("skip (started) " .. tostring(clip.key))
    mutedClip = clip
    pcall(api.Skip, api)
    return true
end
-- (rappel pose une fois, au premier passage ou l'API de Spoken repond)
local voiceHooked = false
local function HookVoice()
    if voiceHooked then return end
    local api = DWE.SpokenAPI and DWE.SpokenAPI()
    if not (api and type(api.RegisterCallback) == "function") then return end
    voiceHooked = true
    pcall(api.RegisterCallback, api, "CLIP_STARTED", function(clip) DWE.ManualVoiceStarted(clip) end)
end
muteFrame:SetScript("OnUpdate", function(_, elapsed)
    muteAcc = muteAcc + elapsed
    if muteAcc < 0.05 then return end
    muteAcc = 0
    HookVoice()
    DWE.ManualVoiceCheck()
    TickHeld()
end)


--------------------------------------------------------------------------------
-- Le chat des options : clic (ou A a la manette) sur lui, il dit une phrase dans une vraie bulle
-- de Storytale au-dessus de sa tete : meme theme (personnalise compris), meme police, meme mode
-- d'affichage que les dialogues en jeu, a sa taille. Jamais pendant une vraie conversation.
--------------------------------------------------------------------------------
local catToken = 0
function DWE.BubbleCatEnd()
    if not DWE.catSaying then return end
    DWE.catSaying = nil
    catToken = catToken + 1
    bubble.dweNoGrip = nil
    bubble:SetScale(1)
    bubble:SetFrameStrata(DWE.ConvStrata and DWE.ConvStrata() or "DIALOG")
    bubble.pinned = false
    bubble:Hide()
    state.raw = nil
end
-- Couleurs du theme personnalise changees pendant que le chat parle : sa bulle les prend tout
-- de suite (fond, bord, texte), sans recommencer sa phrase.
function DWE.BubbleCatRestyle()
    if not (DWE.catSaying and bubble:IsShown()) then return end
    -- (comme a son debut : style, police et taille du theme ; sa place et sa taille restent)
    local scale, strata = bubble:GetScale(), bubble:GetFrameStrata()
    local p1, rel, p2, x, y = bubble:GetPoint(1)
    DWE.catSaying = nil
    styleName = nil
    bubble.fontKey = nil
    DWE.catStarting = true
    pcall(DWE.Bubble.SetShown, true)
    DWE.catStarting = nil
    DWE.catSaying = true
    bubble:SetFrameStrata(strata)
    bubble:SetScale(scale)
    if p1 then bubble:ClearAllPoints(); bubble:SetPoint(p1, rel, p2, x, y) end
    if DWE.BubbleRecolor then pcall(DWE.BubbleRecolor) end
    if DWE.Bubble.RefreshHighlight then pcall(DWE.Bubble.RefreshHighlight) end
    if DWE.Bubble.Refit then pcall(DWE.Bubble.Refit) end
    bubble:Show()
end
-- Pendant que le selecteur de couleur est ouvert, la bulle du chat reste affichee ; a sa
-- fermeture, elle repart pour sa duree habituelle.
function DWE.BubbleCatHold(on)
    DWE.catHold = on and true or nil
    if on or not DWE.catSaying then return end
    catToken = catToken + 1
    local mine = catToken
    if C_Timer and C_Timer.After then
        C_Timer.After(DWE.catStay or 5, function() if catToken == mine and not DWE.catHold then DWE.BubbleCatEnd() end end)
    end
end
function DWE.BubbleCatSay(anchor, phrase)
    if type(anchor) ~= "table" or type(phrase) ~= "string" then return false end
    -- Bulle deja prise par un PNJ : le chat se tait.
    if bubble:IsShown() and not DWE.catSaying then return false end
    if DWE.choiceBox and DWE.choiceBox:IsShown() then return false end
    if DWE.catSaying then DWE.BubbleCatEnd() end
    -- Style du theme (meme en mode cadre), police et taille : comme une bulle de PNJ.
    styleName = nil
    bubble.fontKey = nil
    DWE.catStarting = true
    pcall(DWE.Bubble.SetShown, true)
    DWE.catStarting = nil
    DWE.catSaying = true
    bubble.pinned = true
    bubble.dwePin = nil
    bubble:SetFrameStrata("TOOLTIP")
    bubble:SetScale(0.85)
    bubble:ClearAllPoints()
    -- Pointe sur la tete du chat, comme sur un PNJ (meme decalage que DWE.Bubble.Pin) ; pas de
    -- poignee de taille ni de deplacement : cette bulle n'est pas celle des PNJ (vu le 28/11).
    -- (un peu d'air au-dessus des oreilles : la pointe ne touche pas sa tete, vu le 28/11)
    bubble:SetPoint("BOTTOM", anchor, "TOP", DWE.bubbleTipDX or 0, 12)
    bubble.dweNoGrip = true
    if DWE.SetGripCorner then DWE.SetGripCorner(bubble, "BOTTOM") end
    state.raw = nil
    DWE.Bubble.SetText(phrase)
    -- Le chat n'a pas de voix : on n'attend pas que Spoken commence a lire (l'ecriture
    -- ralentissait et s'arretait sur des mots en l'attendant, vu le 28/11).
    state.manual = true
    bubble:Show()
    catToken = catToken + 1
    local mine = catToken
    local stay = math.max(5, Utf8Len(phrase) * 0.09 + 3)
    DWE.catStay = stay
    if C_Timer and C_Timer.After then
        C_Timer.After(stay, function() if catToken == mine and not DWE.catHold then DWE.BubbleCatEnd() end end)
    end
    return true
end

-- Le PNJ a qui l'on parle dit une phrase de lui-meme (bulle du jeu, ex. Arcaniste Laurain qui
-- annonce le vaisseau) : deux bulles l'une sur l'autre. La notre s'efface le temps de la sienne,
-- puis revient. L'ecriture continue dessous : elle suit toujours la voix de Spoken, qui n'est
-- pas touchee. (Le jeu interdit de cacher ses bulles dans les donjons : on s'efface, nous.)
DWE.HUSH_FADE = 0.25
function DWE.Bubble.HushTime(msg)
    local n = (type(msg) == "string" and not (issecretvalue and issecretvalue(msg))) and #msg or 60
    return math.max(3, math.min(10, 2.5 + n * 0.055))
end
do
    local hush = CreateFrame("Frame")
    DWE.Bubble.hushFrame = hush
    local untilT, startT, v = nil, nil, 1
    hush:Hide()
    hush:SetScript("OnUpdate", function(self, elapsed)
        local now = GetTime and GetTime() or 0
        if not bubble:IsShown() then untilT = nil end
        -- (hors donjon, on voit quand la bulle du jeu a disparu : on revient sans attendre)
        if untilT and startT and now - startT > 1 and C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles then
            local ok, list = pcall(C_ChatBubbles.GetAllChatBubbles)
            if ok and type(list) == "table" and #list == 0 then untilT = nil end
        end
        local target = (untilT and now < untilT) and 0 or 1
        local step = elapsed / DWE.HUSH_FADE
        if v < target then v = math.min(target, v + step) elseif v > target then v = math.max(target, v - step) end
        bubble:DWEHush(v)
        if v == 1 and target == 1 then untilT = nil self:Hide() end
    end)
    function DWE.Bubble.HushFor(seconds)
        local now = GetTime and GetTime() or 0
        startT, untilT = now, now + seconds
        hush:Show()
    end
    function DWE.Bubble.Hushed() return untilT ~= nil or v < 1 end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, _, msg, sender)
        if not bubble:IsShown() or type(sender) ~= "string" then return end
        if issecretvalue and issecretvalue(sender) then return end
        local okN, name = pcall(UnitName, "npc")
        if not okN or type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return end
        if name ~= sender then return end
        DWE.Bubble.HushFor(DWE.Bubble.HushTime(msg))
    end)
end

-- Ou en est-on dans la replique : un losange par morceau de texte (plein = lu, celui en cours se
-- remplit pendant l'ecriture), au-dessus de la bulle, a gauche (le "?" du PNJ est au milieu).
-- Plus de BUBBLE_DOTS_MAX morceaux : une barre a crans. Rien pour un seul morceau.
-- Option (decochee par defaut) : DialogueWheelE_BubbleProgress. (Idee de Tiradox, 01/12.)
DWE.BUBBLE_DOTS_MAX = 6
-- Couleur du papier des bulles claires (points de progression).
DWE.BUBBLE_PAPER = {
    default = { 0.93, 0.86, 0.70 }, bubble_fantasy = { 0.93, 0.85, 0.66 }, velin = { 0.93, 0.84, 0.64 },
    arcane = { 0.97, 0.92, 0.79 }, sylvan = { 0.95, 0.90, 0.72 }, parchment = { 0.91, 0.77, 0.57 },
    folio = { 0.86, 0.72, 0.55 }, dui_brown = { 0.91, 0.77, 0.57 },
}
do
    local prog = CreateFrame("Frame", nil, bubble)
    prog:SetPoint("BOTTOMLEFT", bubble, "TOPLEFT", 14, 7)
    prog:SetSize(10, 10)
    prog:Hide()
    DWE.bubbleProgress = prog
    local RING, FILL = "Interface\\AddOns\\Storytale\\GemRing.png", "Interface\\AddOns\\Storytale\\GemFill.png"
    local DOT, GAP, BAR_W, BAR_H = 9, 3, 120, 3
    local dots, cells = {}, {}
    local function Dot(i)
        local d = dots[i]
        if d then return d end
        d = CreateFrame("Frame", nil, prog)
        d:SetSize(DOT, DOT)
        d.back = d:CreateTexture(nil, "BACKGROUND")
        d.back:SetTexture(RING)
        d.back:SetAllPoints()
        d.fill = d:CreateTexture(nil, "ARTWORK")
        d.fill:SetTexture(FILL)
        d.fill:SetPoint("CENTER")
        dots[i] = d
        return d
    end
    local function Cell(i)
        local c = cells[i]
        if c then return c end
        c = CreateFrame("Frame", nil, prog)
        c.back = c:CreateTexture(nil, "BACKGROUND")
        c.back:SetTexture([[Interface\Buttons\WHITE8X8]])
        c.back:SetAllPoints()
        c.fill = c:CreateTexture(nil, "ARTWORK")
        c.fill:SetTexture([[Interface\Buttons\WHITE8X8]])
        c.fill:SetPoint("TOPLEFT")
        c.fill:SetPoint("BOTTOMLEFT")
        cells[i] = c
        return c
    end
    -- Nombre de morceaux, morceau en cours et part deja ecrite de celui-ci (nil : rien a montrer).
    function DWE.BubbleProgress()
        local n = #(state.segs or {})
        if n <= 1 or state.dots or DWE.catSaying or state.phase == "idle" then return n, nil end
        local i = state.index or 1
        local cur = 1
        if state.phase == "typing" and not PageMode() then
            local len = state.lens[i] or 0
            cur = len > 0 and math.min(1, (state.typed or 0) / len) or 1
        end
        return n, i, cur
    end
    local function Wanted()
        local _, i = DWE.BubbleProgress()
        return i and DialogueWheelE_BubbleProgress == true and (scroll.max or 0) <= 0
    end
    local key
    prog:SetScript("OnUpdate", function(self)
        if not Wanted() then self:Hide() return end
        local n, i, cur = DWE.BubbleProgress()
        local r, g, b = text:GetTextColor()
        -- Bulles claires : les points sont sur le decor, pas sur le papier ; l'encre du texte s'y
        -- voyait a peine. Couleur du papier de la bulle, et l'accent du theme pour le morceau en
        -- cours (Nearyn 08/12).
        local pal = DWE.WheelPalette and DWE.WheelPalette()
        local ar, ag, ab
        if pal and pal.ink then
            local th = DWE.ThemeId and DWE.ThemeId()
            local paper = DWE.BUBBLE_PAPER[th] or DWE.BUBBLE_PAPER.default
            r, g, b = paper[1], paper[2], paper[3]
            local acc = pal.selected or paper
            ar, ag, ab = acc[1], acc[2], acc[3]
        end
        local bar = n > DWE.BUBBLE_DOTS_MAX
        local k = n .. (bar and "b" or "d")
        if k ~= key then
            key = k
            for _, d in ipairs(dots) do d:Hide() end
            for _, c in ipairs(cells) do c:Hide() end
            if bar then
                local w = (BAR_W - GAP * (n - 1)) / n
                self:SetSize(BAR_W, BAR_H)
                for j = 1, n do
                    local c = Cell(j)
                    c:SetSize(w, BAR_H)
                    c:ClearAllPoints()
                    c:SetPoint("LEFT", self, "LEFT", (j - 1) * (w + GAP), 0)
                    c:Show()
                end
            else
                self:SetSize(n * DOT + (n - 1) * GAP, DOT)
                for j = 1, n do
                    local d = Dot(j)
                    d:ClearAllPoints()
                    d:SetPoint("LEFT", self, "LEFT", (j - 1) * (DOT + GAP), 0)
                    d:Show()
                end
            end
        end
        for j = 1, n do
            local part = (j < i and 1) or (j == i and cur) or 0
            if bar then
                local c = cells[j]
                c.back:SetVertexColor(r, g, b, 0.25)
                if ar and j == i then c.fill:SetVertexColor(ar, ag, ab, 1) else c.fill:SetVertexColor(r, g, b, 0.9) end
                c.fill:SetWidth(math.max(0.01, c:GetWidth() * part))
                c.fill:SetShown(part > 0)
            else
                local d = dots[j]
                d.back:SetVertexColor(r, g, b, 0.85)
                if ar and j == i then d.fill:SetVertexColor(ar, ag, ab, 1) else d.fill:SetVertexColor(r, g, b, 0.95) end
                -- l'anneau se remplit depuis le centre
                local sz = math.max(0.01, DOT * part)
                d.fill:SetSize(sz, sz)
                d.fill:SetShown(part > 0)
            end
        end
    end)
    local watch = CreateFrame("Frame", nil, bubble)
    watch:SetScript("OnUpdate", function()
        if Wanted() then
            if not prog:IsShown() then prog:Show() end
        elseif prog:IsShown() then prog:Hide() end
    end)
end

-- Couche d'affichage (sous les fenetres en conversation, devant en lecture) : remise a chaque
-- affichage, au cas ou le mode livre aurait change entre-temps.
for _, f in ipairs({ DWE.choiceBox, DWE.textBox, DWE.bubble }) do
    if f and f.HookScript then f:HookScript("OnShow", function() if DWE.ApplyConvStrata then DWE.ApplyConvStrata() end end) end
end
