-- Camera de conversation (option decochee par defaut ; demande de Tiradox, 01/12).
-- Mode de reglage plein ecran : l'interface s'efface, le clavier n'agit plus sur le jeu (le
-- personnage ne bouge pas), un panneau explique les commandes :
--   clic maintenu + glisser : tourner la camera ; molette : zoom (la vraie camera du jeu) ;
--   fleches ou ZQSD / WASD : decaler la camera a gauche, a droite, en haut, en bas ;
--   F : la camera se tourne vers le PNJ ; R : decalages a zero ;
--   Entree : enregistrer ; Echap : annuler.
-- A chaque conversation avec un PNJ, la camera glisse jusqu'a cette vue, et revient ou elle
-- etait a la fin.
-- Le jeu ne laisse pas un addon placer la camera directement : il retient des vues (2 a 5) et y
-- revient. La vue de conversation est la 5, celle d'avant la conversation la 4 ; elles sont
-- relatives au personnage (la vue suit sa direction). Les decalages sont des variables de la
-- camera du jeu, mises le temps de la conversation, puis remises comme le joueur les avait.
local DWE = DWE
if not DWE then return end
local L = DWE.L or {}

local VIEW, BACK = 5, 4
DWE.CONV_VIEW, DWE.CONV_BACK = VIEW, BACK

local cam = { on = false, saved = {} }
DWE.convCam = cam

local function CVarNum(name)
    if not GetCVar then return nil end
    local ok, v = pcall(GetCVar, name)
    return ok and tonumber(v) or nil
end
local function Has(name) return CVarNum(name) ~= nil end
DWE.CamCVarNum = CVarNum

-- Variables de la camera du jeu voulues pour un reglage { side, height, focus }.
-- (Les decalages sont ignores par le jeu tant que "Garder le personnage au centre" est active,
-- comme par defaut : coupee le temps de la conversation.)
local function Wanted(c)
    local w = {}
    local side, height = tonumber(c.side) or 0, tonumber(c.height) or 0
    if side ~= 0 then
        w.test_cameraOverShoulder = side
        w.CameraKeepCharacterCentered = 0
    end
    if height ~= 0 then
        w.test_cameraDynamicPitch = 1
        w.test_cameraDynamicPitchBaseFovPad = height
        w.CameraKeepCharacterCentered = 0
    end
    if c.focus then
        w.test_cameraTargetFocusInteractEnable = 1
        w.CameraKeepCharacterCentered = 0
    end
    return w
end
-- Le jeu affiche un avertissement ("fonctions de camera experimentales") a chaque changement :
-- l'evenement est tu, et la fenetre fermee si elle s'ouvre quand meme (sans "Desactiver" : les
-- reglages restent).
local function HidePopup()
    for _, which in ipairs({ "EXPERIMENTAL_CVAR_WARNING", "EXPERIMENTAL_CVAR_CONFIRMATION" }) do
        if StaticPopup_Hide then pcall(StaticPopup_Hide, which) end
    end
    for i = 1, (STATICPOPUP_NUMDIALOGS or 4) do
        local p = _G["StaticPopup" .. i]
        if p and p:IsShown() and type(p.which) == "string" and p.which:find("EXPERIMENTAL") then pcall(p.Hide, p) end
    end
end
local function Quiet()
    if UIParent and UIParent.UnregisterEvent then pcall(UIParent.UnregisterEvent, UIParent, "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED") end
    if not cam.hooked and hooksecurefunc and StaticPopup_Show then
        cam.hooked = true
        hooksecurefunc("StaticPopup_Show", function(which)
            if type(which) == "string" and which:find("EXPERIMENTAL") and (cam.on or cam.setup or next(cam.saved)) then
                if C_Timer and C_Timer.After then C_Timer.After(0, HidePopup) else HidePopup() end
            end
        end)
    end
end
-- Met les variables voulues (la valeur du joueur est gardee la premiere fois) ; celles qui ne
-- sont plus voulues reprennent la valeur du joueur.
local function Push(c)
    if not SetCVar then return end
    Quiet()
    local w = Wanted(c)
    for k, v in pairs(w) do
        if Has(k) then
            if cam.saved[k] == nil then cam.saved[k] = CVarNum(k) end
            if CVarNum(k) ~= v then pcall(SetCVar, k, tostring(v)) end
        end
    end
    HidePopup()
    for k, old in pairs(cam.saved) do
        if w[k] == nil then
            if CVarNum(k) ~= old then pcall(SetCVar, k, tostring(old)) end
            cam.saved[k] = nil
        end
    end
end
local function Pop()
    if SetCVar then
        for k, old in pairs(cam.saved) do
            if CVarNum(k) ~= old then pcall(SetCVar, k, tostring(old)) end
        end
    end
    cam.saved = {}
end
local function Saved()
    return { side = DialogueWheelE_ConvCamShoulder, height = DialogueWheelE_ConvCamHeight, focus = DialogueWheelE_ConvCamFocus == true }
end
function DWE.CamShoulderAvailable() return Has("test_cameraOverShoulder") end

function DWE.ConvCamOn()
    return DialogueWheelE_ConvCam == true and DialogueWheelE_ConvCamSaved == true and SetView ~= nil
end

local function Apply()
    if cam.on then return end
    cam.on = true
    pcall(SaveView, BACK)
    pcall(SetView, VIEW)
    Push(Saved())
end
local function Restore()
    if not cam.on then return end
    cam.on = false
    pcall(SetView, BACK)
    Pop()
end
DWE.ConvCamRestore = Restore

-- Appele par DWE.UpdateCinemaBars a chaque changement (texte, roue, bulle montres ou caches).
-- Fin de conversation : un court delai, pour ne pas faire l'aller-retour entre deux fenetres
-- d'un meme PNJ (dialogue -> quete).
function DWE.ConvCamUpdate(talking)
    local want = talking and DWE.ConvCamOn() and not DWE.bookMode and not cam.setup
        and not (DWE.libraryBook) and true or false
    if want then
        cam.leaveAt = nil
        Apply()
    elseif cam.on and not cam.leaveAt then
        cam.leaveAt = (GetTime and GetTime() or 0) + 0.35
        local function Check()
            if not cam.leaveAt then return end
            if (GetTime and GetTime() or 0) < cam.leaveAt then
                if C_Timer and C_Timer.After then C_Timer.After(0.1, Check) end
                return
            end
            cam.leaveAt = nil
            local still = DWE.ConvTalking and DWE.ConvTalking()
            if not (still and DWE.ConvCamOn()) then Restore() end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0.1, Check) else cam.leaveAt = nil; Restore() end
    end
end

--------------------------------------------------------------------------------
-- Mode de reglage plein ecran
--------------------------------------------------------------------------------
local SIDE_MAX, SIDE_SPEED = 3, 1.6     -- decalage de cote (unites du jeu), par seconde
local HEIGHT_MAX, HEIGHT_SPEED = 1, 0.5 -- decalage en hauteur (0 a 1), par seconde
-- Touches : les fleches, et celles de deplacement du joueur (ses raccourcis, quelle que soit
-- la disposition de son clavier : ZQSD, WASD, ou autre).
local KEYS
local MOVES = { up = { "MOVEFORWARD" }, down = { "MOVEBACKWARD" },
    left = { "STRAFELEFT", "TURNLEFT" }, right = { "STRAFERIGHT", "TURNRIGHT" } }
local function BuildKeys()
    KEYS = { LEFT = "left", RIGHT = "right", UP = "up", DOWN = "down" }
    local names = {}
    for _, dir in ipairs({ "up", "left", "down", "right" }) do
        local shown
        for _, act in ipairs(MOVES[dir]) do
            local keys = GetBindingKey and { GetBindingKey(act) } or {}
            for _, k in ipairs(keys) do
                if type(k) == "string" and not k:find("-") and not KEYS[k] then
                    KEYS[k] = dir
                    if not shown then
                        shown = (GetBindingText and GetBindingText(k, "KEY_")) or k
                    end
                end
            end
        end
        if shown then names[#names + 1] = shown end
    end
    return #names > 0 and table.concat(names, " ") or nil
end
local over

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function Live() Push({ side = over.side, height = over.height, focus = over.focus }) end
local function Status()
    if not over then return end
    local on = L.CAM_ON or "on"
    local off = L.CAM_OFF or "off"
    over.state:SetText(string.format(L.CAM_STATE or "Left / right: %+.1f   Up / down: %.2f   Turn towards the NPC: %s",
        over.side or 0, over.height or 0, over.focus and on or off))
end

local function MakeOverlay()
    -- (sur WorldFrame : reste visible quand l'interface du jeu est effacee)
    local f = CreateFrame("Frame", "StorytaleCameraSetup", WorldFrame)
    f:SetAllPoints(WorldFrame)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(false) -- la souris va au jeu : tourner et zoomer, comme d'habitude
    -- Sobre, comme les sous-titres de Storytale : du texte a meme l'ecran, avec son ombre ; rien
    -- d'autre devant le decor.
    local face = DWE.FontPath and DWE.ThemeFontId and DWE.FontPath(DWE.ThemeFontId()) or STANDARD_TEXT_FONT
    local function Text(size, r, g, b)
        local fs = f:CreateFontString(nil, "OVERLAY")
        if not pcall(fs.SetFont, fs, face, size, "") then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
        fs:SetTextColor(r, g, b)
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetShadowOffset(1.5, -1.5)
        fs:SetJustifyH("CENTER")
        return fs
    end
    local title = Text(22, 1, 0.82, 0.35)
    title:SetPoint("TOP", f, "TOP", 0, -34)
    title:SetText(L.CAM_SETUP_TITLE or "Conversation camera")
    local help = Text(14, 0.95, 0.95, 0.95)
    help:SetPoint("TOP", title, "BOTTOM", 0, -12)
    help:SetWidth(900)
    help:SetSpacing(5)
    f.help = help
    f.state = Text(13, 1, 0.82, 0.35)
    f.state:SetPoint("TOP", help, "BOTTOM", 0, -12)
    -- En bas : les deux touches, cliquables aussi.
    local function KeyButton(label, fn)
        local b = CreateFrame("Button", nil, f)
        local fs = Text(16, 1, 1, 1)
        fs:SetParent(b)
        fs:SetPoint("CENTER")
        fs:SetText(label)
        b:SetSize((fs:GetStringWidth() or 120) + 24, 30)
        b:SetScript("OnEnter", function() fs:SetTextColor(1, 0.82, 0.35) end)
        b:SetScript("OnLeave", function() fs:SetTextColor(1, 1, 1) end)
        b:SetScript("OnClick", fn)
        return b
    end
    local save = KeyButton(L.CAM_SAVE or "Save this view (Enter)", function() DWE.CamSetupEnd(true) end)
    save:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -24, 48)
    local cancel = KeyButton(L.CAM_CANCEL or "Cancel (Esc)", function() DWE.CamSetupEnd(false) end)
    cancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 24, 48)
    -- Clavier : pris au jeu pendant le reglage (le personnage ne bouge pas).
    f.held = {}
    f:EnableKeyboard(true)
    if f.SetPropagateKeyboardInput then pcall(f.SetPropagateKeyboardInput, f, false) end
    f:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then DWE.CamSetupEnd(false) return end
        if key == "ENTER" then DWE.CamSetupEnd(true) return end
        if key == "PRINTSCREEN" and self.SetPropagateKeyboardInput then
            -- (capture d'ecran : laissee au jeu)
            pcall(self.SetPropagateKeyboardInput, self, true)
            if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(self.SetPropagateKeyboardInput, self, false) end) end
            return
        end
        if key == "F" then self.focus = not self.focus; Live(); Status() return end
        if key == "R" then self.side, self.height = 0, 0; Live(); Status() return end
        local dir = KEYS[key]
        if dir then self.held[dir] = true end
    end)
    f:SetScript("OnKeyUp", function(self, key)
        local dir = KEYS[key]
        if dir then self.held[dir] = nil end
    end)
    f:SetScript("OnUpdate", function(self, el)
        local h = self.held
        local dx = (h.right and 1 or 0) - (h.left and 1 or 0)
        local dy = (h.up and 1 or 0) - (h.down and 1 or 0)
        if dx == 0 and dy == 0 then return end
        self.side = Clamp((self.side or 0) + dx * SIDE_SPEED * el, -SIDE_MAX, SIDE_MAX)
        self.height = Clamp((self.height or 0) + dy * HEIGHT_SPEED * el, 0, HEIGHT_MAX)
        Live()
        Status()
    end)
    f:Hide()
    return f
end

function DWE.CamSetupStart()
    -- (en combat, le jeu interdit de prendre le clavier)
    if InCombatLockdown and InCombatLockdown() then
        if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT or "You can't do that while in combat", 1, 0.2, 0.2) end
        return
    end
    over = over or MakeOverlay()
    local moveKeys = BuildKeys()
    local txt = L.CAM_SETUP_HELP or "Hold a mouse button and drag: turn the camera.   Mouse wheel: zoom.\nArrows or %s: move the camera left, right, up, down.\nF: turn the camera towards the NPC.   R: reset the offsets.\nThe view follows your character's facing. Your character does not move meanwhile."
    -- (sans touche de deplacement : seulement les fleches)
    if moveKeys then txt = txt:gsub("%%s", function() return moveKeys end)
    else txt = txt:gsub("[^\n]-%%s", function(m) return (m:gsub("%s*%S+%s*%%s$", "")) end) end
    over.help:SetText(txt)
    if cam.on then Restore() end
    cam.setup = true
    -- (camera du joueur gardee : elle revient a la fin du reglage)
    pcall(SaveView, BACK)
    -- (on part de la vue deja enregistree, s'il y en a une)
    if DialogueWheelE_ConvCamSaved == true and SetView then pcall(SetView, VIEW) end
    local c = Saved()
    over.side, over.height, over.focus = tonumber(c.side) or 0, tonumber(c.height) or 0, c.focus and true or false
    over.held = {}
    Live()
    Status()
    cam.reopen = DWE.OptionsWindowShown and DWE.OptionsWindowShown()
    if DWE.CloseOptionsWindow then DWE.CloseOptionsWindow() end
    -- L'interface s'efface (comme Alt+Z), le cadre de la camera se voit en entier.
    cam.uiAlpha = UIParent and UIParent:GetAlpha() or 1
    if UIParent then UIParent:SetAlpha(0) end
    -- (et ce qui ne suit pas l'interface : noms, icones de la mini-carte... comme en dialogue)
    DWE.camSetupActive = true
    if DWE.UpdateCinemaBars then DWE.UpdateCinemaBars() end
    over:Show()
end

function DWE.CamSetupEnd(save)
    if not cam.setup then return end
    cam.setup = nil
    if over then over:Hide(); over.held = {} end
    if UIParent then UIParent:SetAlpha(cam.uiAlpha or 1) end
    DWE.camSetupActive = nil
    if save then
        pcall(SaveView, VIEW)
        DialogueWheelE_ConvCamSaved = true
        DialogueWheelE_ConvCam = true
        local side, height = over and over.side or 0, over and over.height or 0
        DialogueWheelE_ConvCamShoulder = side ~= 0 and side or nil
        DialogueWheelE_ConvCamHeight = height ~= 0 and height or nil
        DialogueWheelE_ConvCamFocus = over and over.focus and true or nil
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cffd4af37Storytale|r : " .. (L.CAM_SAVED or "conversation view saved."))
        end
    end
    -- (option cochee puis reglage annule sans vue enregistree : elle se decoche)
    if not save and DialogueWheelE_ConvCamSaved ~= true then DialogueWheelE_ConvCam = nil end
    -- La camera du joueur reprend sa place et ses reglages d'avant.
    pcall(SetView, BACK)
    Pop()
    if cam.reopen and DWE.OpenOptionsWindow then DWE.OpenOptionsWindow() end
    cam.reopen = nil
    for _, r in ipairs(DWE.optionRefreshers or {}) do pcall(r) end
    if DWE.UpdateCinemaBars then DWE.UpdateCinemaBars() end
end
