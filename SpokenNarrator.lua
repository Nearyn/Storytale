-- Storytale : style de narrateur "Storytale" pour Spoken (API publique, RegisterNarrator).
-- Le joueur le choisit parmi les styles de Spoken. Spoken ne montre alors aucune de ses fenetres
-- et nous dit quelle ligne montrer : on la montre dans un cadre du theme choisi (celui des
-- themes en cadre, ou la bulle du theme), avec les pieces de Spoken (portrait, sous-titres,
-- boutons). Rien de l'interieur de Spoken : ce style tient quelle que soit l'evolution de ses
-- propres fenetres.

local L = DWE.L or {}
local N = {}
DWE.Narrator = N

-- Meme disposition, memes tailles que la petite fenetre de Spoken habillee par Storytale (la
-- "carte", DWE.SPOKEN_CARD), a la meme echelle : "Taille de la fenetre" de Spoken (Nearyn 06/12).
local CARD = DWE.SPOKEN_CARD or { scale = 0.65 / 0.7, width = 580, side = 26, inset = 18, face = 58, faceX = 47,
    faceY = 35, textX = 86, nameY = -1, titleY = -22, nameSize = 16, titleSize = 23, wordsSize = 19, wordsGap = 7,
    buttons = 1.5, buttonsY = -27, buttonsX = -1, wordsY = -88, wordsPad = 37 }
local WIDTH = CARD.width - 2 * CARD.side -- largeur du contenu, par defaut
-- Largeur choisie a la poignee (DialogueWheelE_NarratorCW), sinon celle par defaut (Nearyn 06/12).
local function Width()
    local w = tonumber(DialogueWheelE_NarratorCW)
    if w then return math.max(260, math.min(900, w)) end
    -- (plus la largeur de la petite fenetre : elle est rendue a Spoken, qui la dessine etroite)
    return WIDTH
end
N.Width = Width
local LINE_H = CARD.wordsSize + CARD.wordsGap
-- Echelle : celle de la petite fenetre habillee (Taille de la fenetre de Spoken x la carte).
function N.Scale()
    local fs = DWE.SpokenPlayerOpt and DWE.SpokenPlayerOpt("scale")
    return (tonumber(fs) or 0.7) * CARD.scale
end

local frame = CreateFrame("Frame", "StorytaleNarratorFrame", UIParent)
frame:SetSize(WIDTH + 32, 90)
frame:SetFrameStrata("MEDIUM")
frame:SetMovable(true)
frame:SetClampedToScreen(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:Hide()
N.frame = frame
-- Largeur a la poignee, comme les autres fenetres de Storytale ; la hauteur suit le texte.
if DWE.MakeResizeGrip then
    DWE.MakeResizeGrip(frame, {
        -- (en unites de l'ecran : la fenetre a sa propre echelle)
        get = function() local k = N.Scale() return Width() * k, N.Rows() * LINE_H * k end,
        set = function(w, h)
            local k = N.Scale()
            DialogueWheelE_NarratorCW = math.floor(math.max(260, math.min(900, w / k)))
            if h and h > 0 then N.SetRows(h / k / LINE_H) end
            if N.clip and N.Relayout then N.Relayout() end
        end,
    })
end

-- Contenu : le theme se dessine autour (ses marges sont prises en dehors du contenu).
local content = CreateFrame("Frame", nil, frame)
content:SetPoint("TOPLEFT", frame, "TOPLEFT", CARD.side, -CARD.inset)
content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -CARD.side, CARD.inset)
N.content = content
N.paintArea = CreateFrame("Frame", nil, frame)
N.paintArea:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 4)
N.paintArea:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, 0)

local header = content:CreateFontString(nil, "OVERLAY")
header:SetJustifyH("LEFT")
header:SetJustifyV("MIDDLE")
header:SetWordWrap(false)
-- L'intitule dans sa boite, suivi comme chez Spoken de "· (Stopped)", "+3" (lignes en attente)...
local titleBox = CreateFrame("Frame", nil, content)
titleBox:SetHeight(CARD.titleSize + 6)
local label = titleBox:CreateFontString(nil, "OVERLAY")
label:SetJustifyH("LEFT")
label:SetJustifyV("MIDDLE") -- (centre dans sa boite, comme l'intitule de Spoken)
label:SetWordWrap(false)
label:SetPoint("TOPLEFT")
label:SetPoint("BOTTOMRIGHT")
local tailParts = {}
for i = 1, 3 do
    local fs = titleBox:CreateFontString(nil, "OVERLAY")
    fs:SetJustifyH("LEFT")
    fs:Hide()
    tailParts[i] = fs
end
N.titleBox, N.tailParts = titleBox, tailParts
local captions = CreateFrame("Frame", nil, content)
captions:SetSize(1, 1)
local controls = CreateFrame("Frame", nil, content)
controls:SetSize(1, 16)
N.header, N.label, N.captions = header, label, captions
-- Notre bouton +/- (celui de Spoken est cache quand on choisit le nombre de lignes).
N.expand = CreateFrame("Button", nil, content)
N.expand:SetSize(20, 20) -- (14 : trop petit pour cliquer, 06/12)
N.expand:SetFrameLevel(content:GetFrameLevel() + 10)
N.expand:Hide()
N.expand:SetScript("OnClick", function()
    DialogueWheelE_NarratorBig = not N.Big()
    if N.Relayout then N.Relayout() end
end)
-- (texte invisible pour mesurer la hauteur reelle de la replique)
N.measure = content:CreateFontString(nil, "OVERLAY")
N.measure:SetJustifyH("LEFT")
N.measure:SetSpacing(CARD.wordsGap)
N.measure:SetAlpha(0)

local function Api() return DWE.SpokenAPI and DWE.SpokenAPI() end

-- Pieces de Spoken, faites une fois (a la premiere ligne montree).
local portrait, actions, buttons
local function Build(api)
    if portrait then return true end
    local ok = pcall(function()
        -- (fait a la taille de Spoken, 90, puis reduit, comme la carte : a 58 directement,
        -- l'insigne du portrait (bulle, "!") n'avait pas tout a fait les memes proportions)
        portrait = api:CreatePortrait(content, 90)
        local pk = CARD.face / 90
        portrait:SetScale(pk)
        portrait:SetPoint("CENTER", content, "TOPLEFT", CARD.faceX / pk, -CARD.faceY / pk)
        buttons = {}
        local prev
        for _, kind in ipairs({ "previous", "pause", "stop", "skip", "stopall" }) do
            local b = api:CreateControl(controls, kind)
            if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", controls, "LEFT", 0, 0) end
            buttons[#buttons + 1] = b
            prev = b
        end
        if type(api.CreateActions) == "function" then
            actions = api:CreateActions(content)
        end
        -- (la "queue" de l'intitule de Spoken, son propre code : etat et attente comme sa fenetre)
        local env = rawget(_G, "SpokenEnv")
        local A = type(env) == "table" and rawget(env, "Actions")
        if type(A) == "table" and type(A.Tail) == "function" then
            local okT, t = pcall(A.Tail, tailParts[1], tailParts[2], tailParts[3])
            if okT then N.tail = t end
        end
    end)
    if not ok then portrait = nil end
    return portrait ~= nil
end

local function Theme()
    -- (livre ou plaque ouvert : le theme choisi aussi, pas de fond a part)
    local id = DWE.SpokenStyleId and DWE.SpokenStyleId() or DialogueWheelE_Theme
    local cfg = DWE.THEME_STYLES and DWE.THEME_STYLES[id]
    return id, cfg
end

-- Lignes de texte : petit mode (2 par defaut) ou grand (8), au bouton +/- ; la poignee regle la
-- hauteur du mode en cours (Nearyn 06/12 : garder le +/- et pouvoir tirer la hauteur).
function N.Big() return DialogueWheelE_NarratorBig == true end
function N.Rows()
    local v = N.Big() and tonumber(DialogueWheelE_NarratorRowsL) or (not N.Big() and tonumber(DialogueWheelE_NarratorRowsS))
    -- (petit mode : jamais moins de 2 lignes, comme la petite fenetre de Spoken ; une poignee
    -- tiree trop haut l'avait laisse a 1, Nearyn 06/12)
    return math.max(N.Big() and 1 or 2, math.min(20, math.floor(v or (N.Big() and 8 or 2))))
end
function N.SetRows(r)
    r = math.max(N.Big() and 1 or 2, math.min(20, math.floor(r + 0.5)))
    if N.Big() then DialogueWheelE_NarratorRowsL = r else DialogueWheelE_NarratorRowsS = r end
end
-- Taille du texte : celle de la carte (l'echelle de Spoken l'agrandit ou la reduit).
function N.TextSize() return CARD.wordsSize end
-- Ce qui oblige a redessiner : theme, police, taille, opacite.
local function Signature()
    local id = Theme()
    return table.concat({ tostring(id), tostring(DialogueWheelE_Font), tostring(N.Scale()),
        tostring(DialogueWheelE_Opacity), tostring(DialogueWheelE_PaperOpaque) }, "|")
end
N.Signature = Signature

local parts
local function Paint()
    if not (DWE.CreateThemeParts and DWE.PaintThemeParts) then return end
    parts = parts or DWE.CreateThemeParts(frame, frame:GetFrameLevel())
    local id, cfg = Theme()
    -- (sans filet sous le nom : la petite fenetre de Spoken habillee par Storytale n'en a pas, 06/12)
    -- (le cadre dessine 4 plus haut que le contenu, comme celui de la petite fenetre)
    DWE.PaintThemeParts(parts, N.paintArea, nil, id)
    local hdr = cfg and cfg.hdr or { 1, 0.82, 0 }
    local body = cfg and cfg.body or { 1, 1, 1 }
    local face = DWE.FontPath and DWE.ThemeFontId and DWE.FontPath(DWE.ThemeFontId()) or STANDARD_TEXT_FONT
    -- (comme la carte : le nom petit, dans la couleur du texte ; l'intitule en grand, couleur du titre)
    if DWE.SafeSetFont then
        DWE.SafeSetFont(header, face, CARD.nameSize)
        DWE.SafeSetFont(label, face, CARD.titleSize)
    else
        header:SetFont(face, CARD.nameSize)
        label:SetFont(face, CARD.titleSize)
    end
    -- (encre de la carte : couleur adoucie vers le gris, pas transparente ; ombre pleine)
    local function Dim(c, k) return c[1] * k + 0.5 * (1 - k), c[2] * k + 0.5 * (1 - k), c[3] * k + 0.5 * (1 - k) end
    header:SetTextColor(Dim(body, 0.8))
    label:SetTextColor(hdr[1], hdr[2], hdr[3])
    for _, fs in ipairs(tailParts) do
        if DWE.SafeSetFont then DWE.SafeSetFont(fs, face, 12) else fs:SetFont(face, 12) end
        fs:SetTextColor(Dim(body, 0.7))
    end
    frame:SetScale(N.Scale())
    -- (themes en cadre : le contour ne retrecit pas avec l'echelle du narrateur ; a 14 dans un
    -- cadre reduit, il etait plus fin et ses coins plus petits que ceux des autres cadres du theme,
    -- Nearyn 09/12)
    local border = parts and parts.border
    if border and cfg and cfg.border and not cfg.noBorder and border:IsShown() then
        local okR, ref = pcall(UIParent.GetEffectiveScale, UIParent)
        local okE, eff = pcall(frame.GetEffectiveScale, frame)
        local k = (okR and okE and type(ref) == "number" and type(eff) == "number" and eff > 0) and (ref / eff) or 1
        if math.abs(k - 1) > 0.01 then
            border:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 * k })
            border:SetBackdropBorderColor(unpack(cfg.border))
        end
    end
    local shadow = (not cfg) or cfg.shadow == 1
    for _, fs in ipairs({ header, label, tailParts[1], tailParts[2], tailParts[3] }) do
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, shadow and 1 or 0)
    end
    N.themeId = id
    N.sig = Signature()
    -- Poignee de taille au coin visible du cadre du theme (dessine autour du contenu).
    if frame.dweGrip and DWE.SetGripCorner then
        frame.dweGripAnchor = content
        frame.dweGripX, frame.dweGripY = 8, 8
        if DWE.ThemeGripPad then frame.dweGripX, frame.dweGripY = DWE.ThemeGripPad(cfg) end
        local p = DialogueWheelE_NarratorSpot
        DWE.SetGripCorner(frame, type(p) == "table" and p[1] or "BOTTOMLEFT")
    end
end

-- Le texte de Spoken (ses sous-titres) aux couleurs du theme. Seule touche a l'interieur de
-- Spoken, facultative : sans elle, ses sous-titres gardent leurs couleurs.
local function InkCaptions()
    N.capStyle = nil
    local env = rawget(_G, "SpokenEnv")
    local tr = type(env) == "table" and rawget(env, "Transcript")
    local api = Api()
    -- (Spoken avec ShowCaptions(parent, largeur, style), #1569, arrive avec GetPlayerWindows)
    local byCall = api and type(api.ShowCaptions) == "function" and type(api.GetPlayerWindows) == "function"
    if not byCall and (type(tr) ~= "table" or type(tr.SetStyle) ~= "function") then return end
    local _, cfg = Theme()
    if not cfg or not cfg.body then N.linesSet = nil return end
    local face = DWE.FontPath and DWE.ThemeFontId and DWE.FontPath(DWE.ThemeFontId()) or nil
    -- (lines : nombre de lignes de la page, choisi ici ; Spoken cache alors son bouton +/-, notre
    -- propre bouton +/- le remplace, et la poignee regle la hauteur de chaque mode)
    N.linesSet = true
    -- (taille : celle du texte de Storytale, comme sa bulle et son cadre ; Nearyn 06/12)
    local style = { color = cfg.body, shadow = cfg.shadow == 1, font = face, size = CARD.wordsSize,
        lineGap = CARD.wordsGap, lines = N.Rows(),
        highlight = DWE.ThemeMark and DWE.ThemeMark(cfg) or nil }
    N.capStyle = byCall and style or nil
    if not byCall then DWE.SpokenCaptionStyle(style) end
end

-- Mise en page, celle de la carte : portrait a gauche ; a sa droite le nom (petit) puis l'intitule
-- (grand) ; sur leur ligne, a droite, les boutons de la ligne puis ceux de lecture ; dessous, le
-- texte, en retrait des deux cotes.
local function Layout(clip)
    local api = Api()
    local present = type(clip) == "table" and type(clip.present) == "table" and clip.present or {}
    local W = Width()
    -- Rangee de boutons (lecture a droite, ceux de la ligne avant) : rechainee a chaque fois,
    -- un bouton cache par Spoken laissait un trou (06/12).
    local w, prev = 0, nil
    for _, b in ipairs(buttons or {}) do
        if b:IsShown() then
            b:ClearAllPoints()
            if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", controls, "LEFT", 0, 0) end
            prev = b
            w = w + (b:GetWidth() or 16) + 4
        end
    end
    -- (sans l'ecart apres le dernier bouton : la rangee finissait 5 px trop a gauche, 06/12)
    controls:SetWidth(math.max(1, w - 4))
    controls:SetScale(CARD.buttons)
    controls:ClearAllPoints()
    controls:SetPoint("RIGHT", content, "TOPRIGHT", CARD.buttonsX / CARD.buttons, CARD.buttonsY / CARD.buttons)
    local rowLeft = controls
    if actions then
        if actions.SetScale then actions:SetScale(CARD.buttons) end
        actions:ClearAllPoints()
        actions:SetPoint("RIGHT", controls, "LEFT", -4, 0)
        pcall(actions.SetClip, actions, clip)
        rowLeft = actions
    end
    local ui = DWE.SpokenQueueUI
    local queue = ui and ui.OwnButton and ui.OwnButton(content)
    N.queue = queue
    if queue then
        if queue.SetScale then queue:SetScale(CARD.buttons) end
        queue:ClearAllPoints()
        queue:SetPoint("RIGHT", rowLeft, "LEFT", -4, 0)
        queue:Show()
    end
    local x = portrait and CARD.textX or 0
    -- (bord droit du nom et de l'intitule : avant la rangee de boutons, mesuree ; ancres a la
    -- rangee elle-meme, ils se retrouvaient sans largeur : "...")
    local rowW = (controls:GetWidth() or 0) * CARD.buttons
    if actions and actions:IsShown() then rowW = rowW + (actions:GetWidth() or 0) * CARD.buttons end
    if queue then rowW = rowW + ((queue:GetWidth() or 0) + 4) * CARD.buttons end
    -- (meme place que l'intitule de la petite fenetre : il s'arretait un mot plus tot, 06/12)
    local textR = math.max(40, W - x - rowW + CARD.buttonsX)
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT", content, "TOPLEFT", x, CARD.nameY)
    header:SetWidth(textR)
    header:SetHeight(CARD.nameSize + 4) -- (centre dans sa hauteur, comme le nom de Spoken)
    header:SetText(type(present.header) == "string" and present.header or "")
    titleBox:ClearAllPoints()
    titleBox:SetPoint("TOPLEFT", content, "TOPLEFT", x, CARD.titleY)
    titleBox:SetWidth(textR)
    local title = type(present.label) == "string" and present.label or ""
    local env = rawget(_G, "SpokenEnv")
    local A = type(env) == "table" and rawget(env, "Actions")
    if type(A) == "table" and type(A.Label) == "function" then
        local okL, t = pcall(A.Label, clip)
        if okL and type(t) == "string" and t ~= "" then title = t end
    end
    label:SetText(title)
    N.TailUpdate(clip)
    -- Le texte : en retrait de chaque cote ; notre +/- dans le retrait de droite.
    local capW = math.max(40, W - 2 * CARD.wordsPad)
    captions:ClearAllPoints()
    captions:SetPoint("TOPLEFT", content, "TOPLEFT", CARD.wordsPad, CARD.wordsY)
    captions:SetWidth(capW)
    local capH = 0
    if api and type(api.ShowCaptions) == "function" then
        local ok, h = pcall(api.ShowCaptions, api, captions, capW, N.capStyle)
        capH = ok and tonumber(h) or 0
    end
    -- Hauteur : les lignes du mode (+/-, poignee), mais jamais plus que la replique (Spoken
    -- reserve ses lignes meme pour une replique courte ; Nearyn 06/12).
    if capH > 0 and N.linesSet then capH = N.Rows() * LINE_H end
    if capH > 0 then
        local txt = present.transcript or clip.text
        if type(txt) == "string" and txt ~= "" then
            local face = DWE.FontPath and DWE.ThemeFontId and DWE.FontPath(DWE.ThemeFontId()) or STANDARD_TEXT_FONT
            if DWE.SafeSetFont then DWE.SafeSetFont(N.measure, face, CARD.wordsSize) else N.measure:SetFont(face, CARD.wordsSize) end
            N.measure:SetWidth(math.max(40, capW - 16)) -- (un peu plus etroit : jamais moins de lignes que Spoken)
            N.measure:SetText((txt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
            local rows = math.max(1, math.floor(((N.measure:GetStringHeight() or LINE_H) + CARD.wordsGap) / LINE_H + 0.5))
            capH = math.min(capH, rows * LINE_H)
        end
    end
    captions:SetHeight(math.max(1, capH))
    -- (Spoken n'a aucun mot a montrer : pas de cadre vide avec seulement "Gossip", Nearyn 06-07/12)
    N.empty = capH <= 0
    -- Les sous-titres a notre hauteur, comme la carte le fait : Spoken les place a la hauteur de
    -- ses propres lignes (plus petites), et n'en montrait qu'une en petit mode (Nearyn 06/12).
    if capH > 0 and N.linesSet then
        local env = rawget(_G, "SpokenEnv")
        local tr = type(env) == "table" and rawget(env, "Transcript")
        if type(tr) == "table" and type(tr.Dock) == "function" then
            pcall(tr.Dock, tr, captions, captions, "TOPLEFT", 0, 0, capW, capH + 4)
        end
    end
    N.expand:ClearAllPoints()
    N.expand:SetPoint("TOPLEFT", captions, "TOPRIGHT", 8, -2)
    local tex = "Interface\\Buttons\\UI-" .. (N.Big() and "Minus" or "Plus") .. "Button-"
    N.expand:SetNormalTexture(tex .. "Up")
    N.expand:SetPushedTexture(tex .. "Down")
    N.expand:SetShown(N.linesSet and capH > 0 and true or false)
    if portrait then pcall(portrait.SetClip, portrait, clip) end
    -- Les mots de Spoken (cliquables) gardent leurs lignes reservees sous la replique : nos
    -- boutons passent au-dessus (ils ne repondaient plus, 06/12).
    local lvl = captions:GetFrameLevel() + 20
    for _, f in ipairs({ controls, N.expand, actions or controls, queue or controls }) do
        if f and f.SetFrameLevel then f:SetFrameLevel(lvl) end
    end
    for _, b in ipairs(buttons or {}) do if b.SetFrameLevel then b:SetFrameLevel(lvl + 1) end end
    if actions and actions.GetChildren then
        for _, c in ipairs({ actions:GetChildren() }) do if c.SetFrameLevel then c:SetFrameLevel(lvl + 1) end end
    end
    -- (marge sous la derniere ligne : "two." depassait du cadre)
    -- (marge sous la derniere ligne : celle de la petite fenetre ; "two." depassait du cadre)
    local h = capH > 0 and (-CARD.wordsY + capH + 26.5) or (CARD.faceY + CARD.face / 2 + 6)
    frame:SetSize(W + 2 * CARD.side, h + 2 * CARD.inset)
end

-- Etat de la ligne apres l'intitule, comme la petite fenetre de Spoken (meme code que le sien).
function N.TailUpdate(clip)
    local t = N.tail
    if not t then return end
    local env = rawget(_G, "SpokenEnv")
    local Q = type(env) == "table" and rawget(env, "SoundQueue")
    local A = type(env) == "table" and rawget(env, "Actions")
    pcall(function()
        if Q and Q.GetHeldReason then t:SetHeld(Q:GetHeldReason(clip)) end
        if Q and Q.IsPaused then t:SetStopped(Q:IsPaused()) end
        if A and A.Waiting then t:SetCount(A.Waiting()) end
        t:Fit(label, titleBox:GetWidth() or 0)
    end)
end
-- (fondus de "(Stopped)" a chaque image, comme chez Spoken)
frame:HookScript("OnUpdate", function(_, el)
    local t = N.tail
    if not (t and N.clip) then return end
    local okS, freed = pcall(t.Step, t, el)
    if okS and freed then N.TailUpdate(N.clip) end
end)

-- Position : gardee d'une session a l'autre ; par defaut en bas, au centre.
-- (positions en unites de l'ecran ; la fenetre a sa propre echelle. Par defaut : la ou est la
-- petite fenetre de Spoken, que ce cadre remplace.)
local function Place()
    frame:ClearAllPoints()
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if k <= 0 then k = 1 end
    local p = DialogueWheelE_NarratorSpot
    if type(p) == "table" and type(p[1]) == "string" and tonumber(p[2]) and tonumber(p[3]) then
        frame:SetPoint(p[1], UIParent, p[1], tonumber(p[2]) / k, tonumber(p[3]) / k)
        return
    end
    -- Par defaut, exactement la place de la petite fenetre habillee par Storytale (meme calcul que
    -- DWE.SpokenPlayersPlace : bord droit a 0,26 hauteur d'ecran de la droite, haut a 0,427), ancree
    -- en bas pour qu'un long texte agrandisse le cadre vers le haut (Nearyn 06/12).
    local Hs, Ws = UIParent:GetHeight(), UIParent:GetWidth()
    local pos = DWE.SPOKEN_DUI_POS
    if Hs and Ws and pos then
        local fw = Width() + 2 * CARD.side
        local left = (Ws - pos.right * Hs) / k - fw + 9
        local top = pos.top * Hs / k + 3
        local h0 = (-CARD.wordsY + 2 * LINE_H + 26.5) + 2 * CARD.inset -- (hauteur pour 2 lignes)
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, top - h0)
        N.placedDefault = true
    else
        frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 190 / k)
    end
end
-- Place par defaut seulement : une plaque ou un livre ouvert par Storytale ne doit pas etre
-- recouvert. Le narrateur descend juste sous la fenetre (et son "Fermer"), puis revient a sa place
-- a la fermeture (Nearyn 09/12). Une place choisie par le joueur n'est jamais touchee.
local BOOK_GAP = 16 -- (sous le bas de la plaque et de son choix "Fermer")
local function KeepClearOfBook()
    if not N.placedDefault then return end
    local tb = DWE.textBox
    local open = DWE.BookByAddon and DWE.BookByAddon() and tb and tb:IsShown()
    if not open then
        if N.dodged then N.dodged = nil; Place() end
        return
    end
    local fs, ts = frame:GetEffectiveScale(), tb:GetEffectiveScale()
    local fl, fr, fh = frame:GetLeft(), frame:GetRight(), frame:GetHeight()
    local tl, tr, tbot = tb:GetLeft(), tb:GetRight(), tb:GetBottom()
    if not (fl and fr and fh and tl and tr and tbot and fs > 0 and ts > 0) then return end
    -- (sous le choix "Fermer" aussi, pas seulement sous la plaque : il le touchait, Nearyn 09/12)
    local cb = DWE.choiceBox
    local cbot = cb and cb:IsShown() and cb:GetBottom()
    if cbot then
        local cs = cb:GetEffectiveScale()
        if cs > 0 and cbot * cs < tbot * ts then tbot = cbot * cs / ts end
    end
    if N.dodged then Place() end -- (repart de sa place : le livre a pu changer de taille)
    local fb = frame:GetBottom()
    if not fb then return end
    if fr * fs <= tl * ts or fl * fs >= tr * ts then N.dodged = nil return end
    local limit = (tbot - BOOK_GAP) * ts
    if (fb + fh) * fs <= limit then N.dodged = nil return end
    local bottom = math.max(0, (limit - fh * fs) / fs)
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", fl, bottom)
    N.placedDefault, N.dodged = true, true
end
N.KeepClearOfBook = KeepClearOfBook
frame:SetScript("OnDragStart", function(self)
    if DialogueWheelE_Locked or (DWE.BlizzMoveShift and DWE.BlizzMoveShift()) then return end
    self:StartMoving()
end)
frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    -- (garde le coin bas-gauche : le cadre grandit vers le haut)
    local x, y = self:GetLeft(), self:GetBottom()
    if x and y then
        local s = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        DialogueWheelE_NarratorSpot = { "BOTTOMLEFT", math.floor(x * s + 0.5), math.floor(y * s + 0.5) }
        N.placedDefault = nil
        Place()
    end
end)

-- Cache pendant ce que Storytale montre lui-meme (meme regle que les fenetres de Spoken : la
-- bulle ou le cadre de Storytale dit deja la ligne).
local function Hidden()
    -- Dialogue, livre ou plaque ferme : on n'attend pas la fin de l'animation de fermeture (0,6 s,
    -- pour Spoken et DialogueUI) ; le narrateur reapparaissait avec ce retard (Nearyn 09/12).
    if DWE.choiceBox and not DWE.choiceBox:IsShown() then return false end
    return DWE.ShouldHideCore and DWE.ShouldHideCore(false, frame) and true or false
end
-- Replique mise de cote dans la file (elle ne reprend que si on la choisit) et retenue en tete :
-- pas de narrateur pour elle, seule l'icone de la file d'attente reste (Nearyn 07/12).
function N.HeldManual(clip)
    if type(clip) ~= "table" or not clip.dweManual then return false end
    local env = rawget(_G, "SpokenEnv")
    local Q = type(env) == "table" and rawget(env, "SoundQueue")
    if not (Q and Q.GetHeldReason) then return false end
    local ok, why = pcall(Q.GetHeldReason, Q, clip)
    return ok and why ~= nil and why ~= false and why ~= "" or false
end

function N.Relayout()
    if not N.clip then return end
    InkCaptions()
    Layout(N.clip)
end
local placed = false
function N.Update(clip)
    if type(clip) ~= "table" then
        N.clip, DWE.narratorClip = nil, nil
        frame:Hide()
        return
    end
    N.clip, DWE.narratorClip = clip, clip
    local api = Api()
    if api then Build(api) end
    Paint()
    -- (place par defaut : suit la petite fenetre de Spoken, deplacee selon manette ou clavier)
    if not placed or N.placedDefault then Place(); placed = true end
    InkCaptions()
    Layout(clip)
    KeepClearOfBook()
    frame:SetShown(not Hidden() and not N.empty and not N.HeldManual(clip) and not N.LineOver(clip) and not N.SettingAside(clip))
end

-- Theme change, police, dialogue ouvert ou ferme : redessine et revoit s'il faut se cacher.
local acc = 0
-- Replique terminee : le cadre disparait d'un coup, sans se vider d'abord (les mots s'effacaient,
-- puis il retrecissait au seul intitule avant de partir ; Nearyn 07/12). Seulement pour une
-- replique qu'on a vue jouer (au debut, Spoken nous la donne avant de la lancer).
function N.LineOver(clip)
    if type(clip) ~= "table" then return false end
    local env = rawget(_G, "SpokenEnv")
    local Q = type(env) == "table" and rawget(env, "SoundQueue")
    if not (Q and Q.IsPlaying) then return false end
    local okP, on = pcall(Q.IsPlaying, Q, clip)
    if okP and on then N.sawPlaying = clip return false end
    if N.sawPlaying ~= clip then return false end
    if Q.IsPaused then
        local okZ, paused = pcall(Q.IsPaused, Q)
        if okZ and paused then return false end
    end
    if Q.GetHeldReason then
        local okH, why = pcall(Q.GetHeldReason, Q, clip)
        if okH and why ~= nil and why ~= false and why ~= "" then return false end
    end
    return true
end
-- Une autre plaque (ou un autre livre) s'ouvre alors que le narrateur montre un ecrit deja
-- entendu en entier : celui-ci va etre mis de cote dans la file (regle "nouveau livre"), une
-- fraction de seconde plus tard. On le cache tout de suite : il apparaissait puis disparaissait
-- (Nearyn 09/12). Un ecrit pas encore fini reste, lui, affiche (il garde sa priorite).
local opening = CreateFrame("Frame")
opening:RegisterEvent("ITEM_TEXT_BEGIN")
opening:SetScript("OnEvent", function()
    local F = DWE.SpokenFocus
    local c = N.clip
    if not (F and F.IsBook and F.Heard and F.GroupKey and c and F.IsBook(c) and F.Heard(c)) then return end
    local title = ItemTextGetItem and ItemTextGetItem()
    if type(title) == "string" and F.GroupKey(c) == "book:" .. title then return end
    N.setAside, N.setAsideUntil = c, (GetTime and GetTime() or 0) + 0.8
    frame:Hide()
    -- (des que la nouvelle lecture entre dans la file, la regle a joue : mise de cote ou non. Si
    -- elle ne l'a pas ete, il revient aussitot, sans attendre ; il revenait avec un delai, 09/12)
    local api = Api()
    if not N.queuedHooked and api and type(api.RegisterCallback) == "function" then
        N.queuedHooked = true
        pcall(api.RegisterCallback, api, "CLIP_QUEUED", function()
            if N.setAside and C_Timer and C_Timer.After then C_Timer.After(0, function() N.setAside = nil end) end
        end)
    end
end)
function N.SettingAside(clip)
    return clip ~= nil and N.setAside == clip and GetTime and GetTime() < (N.setAsideUntil or 0) or false
end

local watcher = CreateFrame("Frame")
N.watcher = watcher
-- (fermeture : on regarde tout de suite, pas au tour suivant)
if DWE.choiceBox then DWE.choiceBox:HookScript("OnHide", function() acc = 1 end) end
watcher:SetScript("OnUpdate", function(_, dt)
    -- (a chaque image, pas tous les 0,2 s : la fin d'une replique se voit tout de suite)
    if N.clip and frame:IsShown() and N.LineOver(N.clip) then frame:Hide() end
    -- Replique finie : on l'oublie. Sinon, la meme plaque rouverte (Spoken en refait une ligne,
    -- meme cle, autre table) n'etait jamais montree : on gardait l'ancienne, finie, et le
    -- narrateur restait cache (Nearyn 08/12). Plus bas, la ligne en train de jouer est reprise.
    if N.clip and N.LineOver(N.clip) then N.clip, DWE.narratorClip = nil, nil end
    -- Ligne mise de cote qui ne joue pas : on la lache aussi, pour reprendre plus bas celle qui
    -- parle (une plaque rouverte jouait sans narrateur, il restait sur l'autre ; Nearyn 09/12).
    if N.clip and N.HeldManual(N.clip) then N.clip, DWE.narratorClip = nil, nil end
    acc = acc + dt
    if acc < 0.2 then return end
    acc = 0
    -- Spoken nous dit parfois "rien a montrer" alors qu'une ligne est toujours en tete (en pause,
    -- plusieurs dialogues ouverts : Nearyn 06/12, il fallait changer de style pour la revoir).
    -- Tant que notre style est le sien, on reprend la ligne de tete, comme sa fenetre le ferait.
    if not N.clip then
        local env = rawget(_G, "SpokenEnv")
        local PF = type(env) == "table" and rawget(env, "PlayerFrame")
        local api = Api()
        if PF and PF.Current and api and api.GetPlayerStyle then
            local okS, st = pcall(api.GetPlayerStyle, api)
            local okC, cur = pcall(PF.Current, PF)
            -- (seulement en pause, et une ligne qui a du texte : sinon il restait un cadre vide,
            -- "Gossip" sans rien, quand Spoken n'avait plus rien a dire ; 06/12)
            local Q = type(env) == "table" and rawget(env, "SoundQueue")
            local okP, paused = false, false
            if Q and Q.IsPaused then okP, paused = pcall(Q.IsPaused, Q) end
            local txt = type(cur) == "table" and ((type(cur.present) == "table" and cur.present.transcript) or cur.text)
            -- (ou la ligne qu'il est en train de lire : une plaque ou un livre referme pendant
            -- la voix, la fenetre ne revenait pas, Nearyn 06/12)
            local playing = false
            -- (vraiment en train de jouer, pas seulement en tete de file : sinon cadre vide "Gossip")
            if Q and Q.IsPlaying then
                local okG, on = pcall(Q.IsPlaying, Q, cur)
                playing = okG and on and true or false
            end
            if okS and st == "storytale" and okC and type(cur) == "table" and ((okP and paused) or playing)
                and type(txt) == "string" and txt ~= "" and not N.HeldManual(cur) then N.Update(cur) end
        end
        return
    end
    -- (sans mots : on revoit a chaque tour si Spoken en a maintenant)
    if N.empty and not Hidden() then Layout(N.clip) end
    local hide = Hidden() or N.empty or N.HeldManual(N.clip) or N.LineOver(N.clip) or N.SettingAside(N.clip)
    if hide then
        if frame:IsShown() then frame:Hide() end
        return
    end
    if Signature() ~= N.sig or not frame:IsShown() then
        Paint()
        InkCaptions()
        Layout(N.clip)
        frame:Show()
    else
        -- (bouton +/- de Spoken, page suivante : la hauteur suit sans attendre la ligne suivante)
        Layout(N.clip)
    end
    KeepClearOfBook()
end)

-- Enregistre le style aupres de Spoken (Spoken se charge avant : dependance facultative).
function N.Register()
    local api = Api()
    if not (api and type(api.RegisterNarrator) == "function") or N.registered then return false end
    local ok = pcall(api.RegisterNarrator, api, "storytale", {
        addon = "Storytale",
        title = L.NARRATOR_TITLE or "Storytale",
        description = L.NARRATOR_DESC or "Lines in a Storytale frame, in your theme: bubble or frame, with Spoken's portrait, captions and buttons.",
        picture = "Interface\\AddOns\\Storytale\\SpokenPicture", -- (dessin 2:1 : le logo carre etait etire)
        Update = function(clip) N.Update(clip) end,
    })
    N.registered = ok or nil
    -- Options du lecteur de Spoken changees (#1543) : le narrateur suit tout de suite.
    if ok and type(api.RegisterCallback) == "function" and type(api.GetPlayerOptions) == "function" and not N.optWatch then
        N.optWatch = true
        pcall(api.RegisterCallback, api, "PLAYER_OPTIONS_CHANGED", function() N.Relayout() end)
    end
    return ok
end
N.Register()

-- Bascule unique (1.19.5) : les joueurs qui avaient la petite fenetre de Spoken habillee par
-- Storytale passent au style "Cadre du theme", identique a l'oeil, une seule fois (Nearyn 06/12).
-- Spoken n'a pas d'appel public pour cela : on passe par son reglage, protege. Si quoi que ce soit
-- manque ou echoue, rien ne change et l'ancien habillage reste en place.
-- (par personnage : le style de Spoken est propre a chaque personnage ; un drapeau commun au
-- compte laissait les autres personnages sur l'ancienne petite fenetre, Nearyn 07/12)
local function MigrateKey()
    local okN, n = pcall(UnitName, "player")
    local okR, r = pcall(GetRealmName)
    return tostring(okN and n or "?") .. "-" .. tostring(okR and r or "?")
end
function N.Migrate()
    if type(DialogueWheelE_NarratorMigrated) ~= "table" then DialogueWheelE_NarratorMigrated = {} end
    local key = MigrateKey()
    if DialogueWheelE_NarratorMigrated[key] or not N.registered then return false end
    local env = rawget(_G, "SpokenEnv")
    local A = type(env) == "table" and rawget(env, "Addon")
    if type(A) ~= "table" or type(A.PlayerStyle) ~= "function" or type(A.SetPlayerStyle) ~= "function" then return false end
    local okS, style = pcall(A.PlayerStyle, A)
    if not okS then return false end
    DialogueWheelE_NarratorMigrated[key] = true -- (une seule fois, quoi qu'il arrive ensuite)
    local skinned = DWE.SpokenOwnStyle and DWE.SpokenOwnStyle() ~= nil
    if style ~= "minimal" or not skinned then return false end
    if not pcall(A.SetPlayerStyle, A, "storytale") then return false end
    local okN, now = pcall(A.PlayerStyle, A)
    if not okN or now ~= "storytale" then
        pcall(A.SetPlayerStyle, A, style) -- (refuse par Spoken : on remet comme avant)
        return false
    end
    local PF, T = rawget(env, "PlayerFrame"), rawget(env, "Transcript")
    if type(PF) == "table" and PF.RefreshConfig then pcall(PF.RefreshConfig, PF) end
    if type(T) == "table" and T.RefreshConfig then pcall(T.RefreshConfig, T) end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[Storytale]|r " .. (L.NARRATOR_SWITCHED
            or "Spoken's narrator now uses the \"Theme Frame - Storytale\" style: same look."))
    end
    return true
end
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        if C_Timer and C_Timer.After then C_Timer.After(4, function() pcall(N.Migrate) end) else pcall(N.Migrate) end
    end)
end
