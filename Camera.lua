-- Camera de conversation (option decochee par defaut ; demande de Tiradox, 01/12).
-- Mode de reglage plein ecran : l'interface s'efface, le clavier n'agit plus sur le jeu (le
-- personnage ne bouge pas), un panneau explique les commandes :
--   clic maintenu + glisser : tourner la camera ; molette : zoom (la vraie camera du jeu) ;
--   touches gauche / droite (fleches, ou celles de deplacement du joueur) : decaler la camera ;
--   touches haut / bas : l'incliner ;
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

-- Variables de la camera du jeu voulues pour un reglage { side, focus }.
-- (Les decalages sont ignores par le jeu tant que "Garder le personnage au centre" est active,
-- comme par defaut : coupee le temps de la conversation.)
local function Wanted(c)
    local w = {}
    local side = tonumber(c.side) or 0
    if side ~= 0 then
        w.test_cameraOverShoulder = side
        w.CameraKeepCharacterCentered = 0
    end
    -- Hauteur du cadre (variable de la camera dynamique du jeu, comme la reglette du debut).
    -- Hauteur du cadre : la "marge" de la camera dynamique du jeu. Le jeu ignore 0 et 1 exacts
    -- (le cadre revient a sa place par defaut, d'ou les sauts du 01/12) ; sa reduction et sa
    -- coupure de pivot sont fixees pour que le cadre ne bouge pas avec le zoom.
    local height = tonumber(c.height)
    if height then
        w.test_cameraDynamicPitchBaseFovPad = math.max(0.02, math.min(0.98, height))
        w.test_cameraDynamicPitchBaseFovPadDownScale = 0.25
        w.test_cameraDynamicPitchSmartPivotCutoffDist = 39
        w.test_cameraDynamicPitch = 1
        w.CameraKeepCharacterCentered = 0
        w.CameraReduceUnexpectedMovement = 0
    end
    -- Champ de vision (objectif plus serre ou plus large), si le jeu le permet.
    local fov = tonumber(c.fov)
    if fov then w.cameraFov = fov end
    return w
end
-- Camera tournee vers le PNJ : le jeu decide de tourner au tout debut de l'interaction, avant que
-- Storytale n'affiche la conversation. Le reglage reste donc actif tant que l'option et la case
-- sont cochees (pas seulement pendant la conversation), et reprend la valeur du joueur sinon.
-- (les options "Garder le personnage au centre" et "Reduire les mouvements de camera" du jeu
-- bloquent cette rotation : coupees le temps que la case est cochee)
local FOCUS = { test_cameraTargetFocusInteractEnable = 1, test_cameraTargetFocusInteractStrengthYaw = 1,
    test_cameraTargetFocusInteractStrengthPitch = 0.75, CameraKeepCharacterCentered = 0, CameraReduceUnexpectedMovement = 0 }
cam.focusSaved = {}
function DWE.ConvCamFocusSync(force)
    if not SetCVar then return end
    local want = force
    if want == nil then
        want = DialogueWheelE_ConvCam == true and DialogueWheelE_ConvCamSaved == true and DialogueWheelE_ConvCamFocus == true
    end
    for k, v in pairs(FOCUS) do
        if want and Has(k) then
            if cam.focusSaved[k] == nil then cam.focusSaved[k] = CVarNum(k) end
            if CVarNum(k) ~= v then pcall(SetCVar, k, tostring(v)) end
        elseif not want and cam.focusSaved[k] ~= nil then
            if CVarNum(k) ~= cam.focusSaved[k] then pcall(SetCVar, k, tostring(cam.focusSaved[k])) end
            cam.focusSaved[k] = nil
        end
    end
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
    -- (la marge avant d'allumer la camera dynamique : sinon le cadre saute)
    local function Set(k, v)
        if Has(k) then
            if cam.saved[k] == nil then cam.saved[k] = CVarNum(k) end
            if CVarNum(k) ~= v then pcall(SetCVar, k, tostring(v)) end
        end
    end
    for k, v in pairs(w) do if k ~= "test_cameraDynamicPitch" then Set(k, v) end end
    if w.test_cameraDynamicPitch then Set("test_cameraDynamicPitch", w.test_cameraDynamicPitch) end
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
    return { side = DialogueWheelE_ConvCamShoulder, focus = DialogueWheelE_ConvCamFocus == true, fov = DialogueWheelE_ConvCamFov, height = DialogueWheelE_ConvCamHeight }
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
    if DWE.ConvCamFocusSync then DWE.ConvCamFocusSync() end
end
DWE.ConvCamRestore = Restore

-- Appele par DWE.UpdateCinemaBars a chaque changement (texte, roue, bulle montres ou caches).
-- Fin de conversation : un court delai, pour ne pas faire l'aller-retour entre deux fenetres
-- d'un meme PNJ (dialogue -> quete).
function DWE.ConvCamUpdate(talking)
    if not cam.setup then DWE.ConvCamFocusSync() end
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
local TILT_SPEED = 0.35                 -- inclinaison (vitesse de la camera du jeu)
local HEIGHT_SPEED = 0.3                -- hauteur du cadre (marge de 0 a 1), par seconde
local FOV_MIN, FOV_MAX, FOV_SPEED = 50, 90, 20 -- champ de vision (degres), par seconde
-- (champ de vision : touches fixes, les memes sur tous les claviers)
local FOV_KEYS = { PAGEUP = "narrow", PAGEDOWN = "wide", NUMPADPLUS = "narrow", NUMPADMINUS = "wide" }
-- Touches : les fleches, et celles de deplacement du joueur (ses raccourcis, quelle que soit
-- la disposition de son clavier : ZQSD, WASD, ou autre).
local KEYS
local MOVES = { up = { "MOVEFORWARD" }, down = { "MOVEBACKWARD" },
    left = { "STRAFELEFT", "TURNLEFT" }, right = { "STRAFERIGHT", "TURNRIGHT" } }
local function BuildKeys()
    KEYS = { LEFT = "left", RIGHT = "right", UP = "up", DOWN = "down" }
    local names = {}
    for _, dir in ipairs({ "up", "left", "down", "right" }) do
        for _, act in ipairs(MOVES[dir]) do
            local keys = GetBindingKey and { GetBindingKey(act) } or {}
            for _, k in ipairs(keys) do
                if type(k) == "string" and not k:find("-") and not KEYS[k] then
                    KEYS[k] = dir
                    if not names[dir] then names[dir] = (GetBindingText and GetBindingText(k, "KEY_")) or k end
                end
            end
        end
    end
    return names
end
local over

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function Live() Push({ side = over.side, focus = over.focus, fov = over.fov, height = over.height }) end
local function Status()
    if not over then return end
    local on, off = L.CAM_ON or "on", L.CAM_OFF or "off"
    local st = string.format(L.CAM_STATE2 or "Side offset: %+.1f", over.side or 0)
    if over.height then st = st .. "   ·   " .. string.format(L.CAM_HEIGHT_STATE or "Height: %d%%", math.floor((1 - over.height) * 100 + 0.5)) end
    if over.fov then st = st .. "   ·   " .. string.format(L.CAM_FOV_STATE or "Field of view: %d°", math.floor(over.fov + 0.5)) end
    over.state:SetText(st)
end
-- Inclinaison : la camera du jeu tourne vers le haut ou le bas tant que la touche est tenue.
local function Tilt(dir)
    if not over or over.tilt == dir then return end
    if over.tilt == "up" and MoveViewUpStop then pcall(MoveViewUpStop) end
    if over.tilt == "down" and MoveViewDownStop then pcall(MoveViewDownStop) end
    over.tilt = dir
    if dir == "up" and MoveViewUpStart then pcall(MoveViewUpStart, TILT_SPEED) end
    if dir == "down" and MoveViewDownStart then pcall(MoveViewDownStart, TILT_SPEED) end
end

local function MakeOverlay()
    -- (sur WorldFrame : reste visible quand l'interface du jeu est effacee)
    local f = CreateFrame("Frame", "StorytaleCameraSetup", WorldFrame)
    f:SetAllPoints(WorldFrame)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(false) -- la souris va au jeu : tourner et zoomer, comme d'habitude
    -- Sobre, comme les sous-titres de Storytale : du texte a meme l'ecran, avec son ombre, reparti
    -- autour de l'ecran pour laisser le centre (le PNJ) libre.
    local face = DWE.FontPath and DWE.ThemeFontId and DWE.FontPath(DWE.ThemeFontId()) or STANDARD_TEXT_FONT
    local function Text(size, r, g, b, justify)
        local fs = f:CreateFontString(nil, "OVERLAY")
        if not pcall(fs.SetFont, fs, face, size, "") then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
        fs:SetTextColor(r, g, b)
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetShadowOffset(1.5, -1.5)
        fs:SetJustifyH(justify or "CENTER")
        fs:SetSpacing(6)
        return fs
    end
    -- En haut au centre : le titre, et une ligne d'explication.
    local title = Text(24, 1, 0.82, 0.35)
    title:SetPoint("TOP", f, "TOP", 0, -40)
    title:SetText(L.CAM_SETUP_TITLE or "Conversation camera")
    local note = Text(14, 0.92, 0.92, 0.92)
    note:SetPoint("TOP", title, "BOTTOM", 0, -8)
    note:SetText(L.CAM_NOTE or "Frame the conversation as you like. The view follows your character's facing.")
    -- En bas a gauche : la souris ; en bas a droite : le clavier.
    f.mouse = Text(15, 0.95, 0.95, 0.95, "LEFT")
    f.mouse:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 60, 60)
    f.keys = Text(15, 0.95, 0.95, 0.95, "RIGHT")
    f.keys:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -60, 60)
    -- Au centre en bas : pour voir le vrai cadrage, parler a un PNJ pendant le reglage (clic
    -- droit dessus : la souris va au jeu). "Tournee vers le PNJ" ne se voit qu'en conversation.
    f.hint = Text(15, 1, 0.82, 0.35)
    f.hint:SetPoint("BOTTOM", f, "BOTTOM", 0, 150)
    f.hint:SetText(L.CAM_HINT or "Right-click an NPC to frame a real conversation.")
    -- Case "tournee vers le PNJ" : son effet ne se voit qu'en conversation, alors son etat se
    -- voit ici, coche ou non (clic, ou F).
    local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    cb:SetSize(28, 28)
    local cbText = Text(16, 1, 1, 1, "LEFT")
    cbText:SetParent(cb)
    cbText:SetPoint("LEFT", cb, "RIGHT", 4, 1)
    cbText:SetText(L.CAM_FOCUS_BOX or "Turn the camera towards the NPC during conversations (F)")
    if cb.Text and cb.Text ~= cbText and cb.Text.SetText then cb.Text:SetText("") end
    local w = 28 + 4 + (cbText:GetStringWidth() or 300)
    cb:SetPoint("BOTTOMLEFT", f, "BOTTOM", -w / 2, 104)
    cb:SetScript("OnClick", function(self)
        f.focus = self:GetChecked() and true or false
        DWE.ConvCamFocusSync(f.focus)
        Live(); Status()
    end)
    f.focusCb = cb
    -- Hauteur : une reglette (au-dessus de la case).
    local sl = CreateFrame("Slider", nil, f, "OptionsSliderTemplate")
    sl:SetWidth(320)
    sl:SetPoint("BOTTOM", f, "BOTTOM", 0, 200)
    sl:SetMinMaxValues(0, 1)
    sl:SetValueStep(0.05)
    if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
    local function FS(x) return type(x) == "table" and x.SetText and x or nil end
    if FS(sl.Low) then sl.Low:SetText("") end
    if FS(sl.High) then sl.High:SetText("") end
    if FS(sl.Text) then sl.Text:SetText("") end
    local slText = Text(15, 1, 1, 1)
    slText:SetPoint("BOTTOM", sl, "TOP", 0, 6)
    slText:SetText(L.CAM_HEIGHT or "Height")
    sl:SetScript("OnValueChanged", function(_, v)
        if f.loading then return end
        f.height = math.floor(v * 100 + 0.5) / 100
        Live()
    end)
    f.heightSl = sl
    -- En haut a droite : les valeurs du moment.
    f.state = Text(13, 1, 0.82, 0.35, "RIGHT")
    f.state:SetPoint("TOPRIGHT", f, "TOPRIGHT", -60, -48)
    -- En bas au centre : enregistrer, annuler (cliquables aussi).
    local function KeyButton(label, fn)
        local b = CreateFrame("Button", nil, f)
        local fs = Text(18, 1, 1, 1)
        fs:SetParent(b)
        fs:SetPoint("CENTER")
        fs:SetText(label)
        b:SetSize((fs:GetStringWidth() or 120) + 24, 32)
        b:SetScript("OnEnter", function() fs:SetTextColor(1, 0.82, 0.35) end)
        b:SetScript("OnLeave", function() fs:SetTextColor(1, 1, 1) end)
        b:SetScript("OnClick", fn)
        return b
    end
    local save = KeyButton(L.CAM_SAVE or "Save this view (Enter)", function() DWE.CamSetupEnd(true) end)
    save:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -30, 56)
    local cancel = KeyButton(L.CAM_CANCEL or "Cancel (Esc)", function() DWE.CamSetupEnd(false) end)
    cancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 30, 56)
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
        if key == "F" and self.focusCb:IsShown() then
            self.focus = not self.focus; self.focusCb:SetChecked(self.focus)
            DWE.ConvCamFocusSync(self.focus); Live(); Status() return
        end
        if key == "R" then
            self.side, self.fov, self.height = 0, nil, nil
            Live(); Status() return
        end
        local dir = KEYS[key] or FOV_KEYS[key]
        if dir then self.held[dir] = true end
    end)
    f:SetScript("OnKeyUp", function(self, key)
        local dir = KEYS[key] or FOV_KEYS[key]
        if dir then self.held[dir] = nil end
    end)
    f:SetScript("OnUpdate", function(self, el)
        local talking = UnitExists and UnitExists("npc")
        self.hint:SetShown(not talking)
        local h = self.held
        -- (haut / bas : la hauteur du cadre ; l'inclinaison reste a la souris)
        local dy = (h.up and 1 or 0) - (h.down and 1 or 0)
        local dx = (h.right and 1 or 0) - (h.left and 1 or 0)
        local df = (h.wide and 1 or 0) - (h.narrow and 1 or 0)
        if dx == 0 and df == 0 and dy == 0 then return end
        if dy ~= 0 and Has("test_cameraDynamicPitchBaseFovPad") then
            -- (le personnage monte a l'ecran quand la marge baisse)
            local base = self.height or cam.saved.test_cameraDynamicPitchBaseFovPad or CVarNum("test_cameraDynamicPitchBaseFovPad") or 0.4
            self.height = Clamp(base - dy * HEIGHT_SPEED * el, 0.02, 0.98)
        end
        self.side = Clamp((self.side or 0) + dx * SIDE_SPEED * el, -SIDE_MAX, SIDE_MAX)
        if df ~= 0 and Has("cameraFov") then
            self.fov = Clamp((self.fov or cam.saved.cameraFov or CVarNum("cameraFov") or 90) + df * FOV_SPEED * el, FOV_MIN, FOV_MAX)
        end
        Live()
        Status()
    end)
    f:SetScript("OnHide", function(self) self.held = {}; Tilt(nil) end)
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
    local n = BuildKeys()
    local function Pair(a, b) return (n[a] and n[b]) and (n[a] .. " " .. n[b]) or nil end
    local lr, ud = Pair("left", "right"), Pair("up", "down")
    local arrows = L.CAM_ARROWS or "arrows"
    over.mouse:SetText(L.CAM_MOUSE or "Mouse\nHold a button and drag: turn the camera\nWheel: closer / further")
    local kt = string.format(L.CAM_KEYS or "Keyboard\n%s: move the camera left / right\n%s: tilt the camera up / down\nF: face the NPC (during the conversation)\nR: no side offset",
        lr and (lr .. " / " .. arrows) or arrows, ud and (ud .. " / " .. arrows) or arrows)
    -- (ce que le jeu de ce client ne permet pas n'est pas propose)
    local lines = {}
    for line in (kt .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
    if Has("cameraFov") then table.insert(lines, #lines, L.CAM_FOV_KEYS or "Page Up / Page Down: narrower / wider view") end
    table.remove(lines, 4) -- (F : la case a cocher au centre le montre)
    if not Has("test_cameraOverShoulder") then table.remove(lines, #lines); table.remove(lines, 2) end
    over.keys:SetText(table.concat(lines, "\n"))
    if cam.on then Restore() end
    cam.setup = true
    -- (camera du joueur gardee : elle revient a la fin du reglage)
    pcall(SaveView, BACK)
    -- (on part de la vue deja enregistree, s'il y en a une)
    if DialogueWheelE_ConvCamSaved == true and SetView then pcall(SetView, VIEW) end
    local c = Saved()
    over.side, over.focus, over.fov = tonumber(c.side) or 0, c.focus and true or false, tonumber(c.fov)
    over.held = {}
    over.focusCb:SetChecked(over.focus)
    over.height = tonumber(c.height)
    over.heightSl:Hide() -- (la hauteur se regle avec haut / bas)
    over.focusCb:SetShown(Has("test_cameraTargetFocusInteractEnable"))
    DWE.ConvCamFocusSync(over.focus)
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
        local side = over and over.side or 0
        DialogueWheelE_ConvCamShoulder = side ~= 0 and side or nil
        DialogueWheelE_ConvCamHeight = over and over.height and math.floor(over.height * 100 + 0.5) / 100 or nil
        DialogueWheelE_ConvCamFocus = over and over.focus and true or nil
        DialogueWheelE_ConvCamFov = over and over.fov and math.floor(over.fov + 0.5) or nil
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cffd4af37Storytale|r : " .. (L.CAM_SAVED or "conversation view saved."))
        end
    end
    -- (option cochee puis reglage annule sans vue enregistree : elle se decoche)
    if not save and DialogueWheelE_ConvCamSaved ~= true then DialogueWheelE_ConvCam = nil end
    -- La camera du joueur reprend sa place et ses reglages d'avant.
    pcall(SetView, BACK)
    Pop()
    DWE.ConvCamFocusSync()
    if cam.reopen and DWE.OpenOptionsWindow then DWE.OpenOptionsWindow() end
    cam.reopen = nil
    for _, r in ipairs(DWE.optionRefreshers or {}) do pcall(r) end
    if DWE.UpdateCinemaBars then DWE.UpdateCinemaBars() end
end

-- A la connexion : le reglage "tournee vers le PNJ" suit l'option (voir ConvCamFocusSync).
do
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function() pcall(DWE.ConvCamFocusSync) end)
end
