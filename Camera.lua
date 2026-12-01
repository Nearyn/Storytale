-- Camera de conversation (option decochee par defaut ; demande de Tiradox, 01/12).
-- Le joueur place sa camera comme il veut (souris, molette, decalage gauche / droite), puis
-- l'enregistre. A chaque conversation avec un PNJ, la camera glisse jusqu'a cette vue, et
-- revient ou elle etait a la fin.
-- Le jeu ne laisse pas un addon placer la camera directement : il retient des vues (2 a 5) et y
-- revient. La vue de conversation est la 5, celle d'avant la conversation la 4 ; elles sont
-- relatives au personnage (la vue suit sa direction).
local DWE = DWE
if not DWE then return end
local L = DWE.L or {}

local VIEW, BACK = 5, 4
local SHOULDER = "test_cameraOverShoulder"
DWE.CONV_VIEW, DWE.CONV_BACK = VIEW, BACK

local cam = { on = false }
DWE.convCam = cam

local function CVarNum(name)
    if not GetCVar then return nil end
    local ok, v = pcall(GetCVar, name)
    return ok and tonumber(v) or nil
end
-- Decalage gauche / droite : variable "experimentale" du jeu. Sans elle (client qui ne l'a pas),
-- pas de reglette. Le jeu demande sinon une confirmation a chaque changement : on la tait.
function DWE.CamShoulderAvailable() return CVarNum(SHOULDER) ~= nil end
-- Le jeu ignore ce decalage tant que l'option "Garder le personnage au centre" est active
-- (CameraKeepCharacterCentered, active par defaut) : elle est coupee le temps du decalage, puis
-- remise comme le joueur l'avait.
local CENTER = "CameraKeepCharacterCentered"
local function SetShoulder(v)
    if not (SetCVar and DWE.CamShoulderAvailable()) then return end
    if UIParent and UIParent.UnregisterEvent then pcall(UIParent.UnregisterEvent, UIParent, "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED") end
    v = tonumber(v) or 0
    local c = CVarNum(CENTER)
    if v ~= 0 and c ~= nil and c ~= 0 then
        if cam.center == nil then cam.center = c end
        pcall(SetCVar, CENTER, "0")
    end
    pcall(SetCVar, SHOULDER, tostring(v))
    if v == 0 and cam.center ~= nil then
        pcall(SetCVar, CENTER, tostring(cam.center))
        cam.center = nil
    end
end
DWE.CamSetShoulder = SetShoulder

function DWE.ConvCamOn()
    return DialogueWheelE_ConvCam == true and DialogueWheelE_ConvCamSaved == true and SetView ~= nil
end

local function Apply()
    if cam.on then return end
    cam.on = true
    pcall(SaveView, BACK)
    cam.shoulder = CVarNum(SHOULDER)
    pcall(SetView, VIEW)
    local s = tonumber(DialogueWheelE_ConvCamShoulder)
    if s and cam.shoulder ~= nil and s ~= cam.shoulder then SetShoulder(s) end
end
local function Restore()
    if not cam.on then return end
    cam.on = false
    pcall(SetView, BACK)
    if cam.shoulder ~= nil and CVarNum(SHOULDER) ~= cam.shoulder then SetShoulder(cam.shoulder) end
    cam.shoulder = nil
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
-- Reglage : la fenetre des options se ferme, un petit panneau en haut de l'ecran guide le
-- joueur ; la camera bouge comme d'habitude (clic maintenu + glisser, molette).
--------------------------------------------------------------------------------
local panel
local function MakePanel()
    local f = CreateFrame("Frame", "StorytaleCameraSetup", UIParent, "BackdropTemplate")
    f:SetSize(440, 150)
    f:SetPoint("TOP", UIParent, "TOP", 0, -60)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = [[Interface\DialogFrame\UI-DialogBox-Background-Dark]],
            edgeFile = [[Interface\DialogFrame\UI-DialogBox-Border]], tile = true, tileSize = 32, edgeSize = 24,
            insets = { left = 6, right = 6, top = 6, bottom = 6 } })
    end
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOP", 0, -16)
    f.title:SetText(L.CAM_SETUP_TITLE or "Conversation camera")
    f.help = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.help:SetPoint("TOP", f.title, "BOTTOM", 0, -8)
    f.help:SetWidth(400)
    f.help:SetText(L.CAM_SETUP_HELP or "Place your camera as you like: hold a mouse button and drag to turn it, use the wheel to zoom. Then save.")
    -- Decalage gauche / droite
    local sl = CreateFrame("Slider", nil, f, "OptionsSliderTemplate")
    sl:SetPoint("TOP", f.help, "BOTTOM", 0, -18)
    sl:SetWidth(260)
    sl:SetMinMaxValues(-2, 2)
    sl:SetValueStep(0.1)
    if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
    local function FS(x) return type(x) == "table" and x.SetText and x or nil end
    local lbl = FS(sl.Text)
    if not lbl then
        lbl = sl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("BOTTOM", sl, "TOP", 0, 2)
    end
    lbl:SetText(L.CAM_SHOULDER or "Left / right")
    if FS(sl.Low) then sl.Low:SetText("") end
    if FS(sl.High) then sl.High:SetText("") end
    sl:SetScript("OnValueChanged", function(_, v)
        if f.loading then return end
        v = math.floor(v * 10 + 0.5) / 10
        f.shoulder = v
        SetShoulder(v)
    end)
    f.slider = sl
    local save = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    save:SetSize(130, 24)
    save:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 14)
    save:SetText(L.CAM_SAVE or "Save this view")
    save:SetScript("OnClick", function() DWE.CamSetupEnd(true) end)
    local cancel = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    cancel:SetSize(130, 24)
    cancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 14)
    cancel:SetText(L.CAM_CANCEL or CANCEL or "Cancel")
    cancel:SetScript("OnClick", function() DWE.CamSetupEnd(false) end)
    f.save, f.cancel = save, cancel
    -- Echap ferme le panneau : reglage annule.
    f:SetScript("OnHide", function() if cam.setup then DWE.CamSetupEnd(false) end end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "StorytaleCameraSetup") end
    f:Hide()
    return f
end

function DWE.CamSetupStart()
    panel = panel or MakePanel()
    if cam.on then Restore() end
    cam.setup = true
    cam.setupShoulder = CVarNum(SHOULDER)
    -- (on part de la vue deja enregistree, s'il y en a une)
    if DialogueWheelE_ConvCamSaved == true and SetView then pcall(SetView, VIEW) end
    local s = tonumber(DialogueWheelE_ConvCamShoulder) or cam.setupShoulder or 0
    panel.loading = true
    panel.slider:SetValue(s)
    panel.loading = nil
    panel.shoulder = s
    panel.slider:SetShown(DWE.CamShoulderAvailable())
    panel:SetHeight(DWE.CamShoulderAvailable() and 150 or 110)
    if cam.setupShoulder ~= nil and s ~= cam.setupShoulder then SetShoulder(s) end
    cam.reopen = DWE.OptionsWindowShown and DWE.OptionsWindowShown()
    if DWE.CloseOptionsWindow then DWE.CloseOptionsWindow() end
    panel:Show()
end

function DWE.CamSetupEnd(save)
    if not cam.setup then return end
    cam.setup = nil
    if panel then panel:Hide() end
    if save then
        pcall(SaveView, VIEW)
        DialogueWheelE_ConvCamSaved = true
        DialogueWheelE_ConvCam = true
        DialogueWheelE_ConvCamShoulder = DWE.CamShoulderAvailable() and panel and panel.shoulder or nil
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cffd4af37Storytale|r : " .. (L.CAM_SAVED or "conversation view saved."))
        end
    end
    -- (option cochee puis reglage annule sans vue enregistree : elle se decoche)
    if not save and DialogueWheelE_ConvCamSaved ~= true then DialogueWheelE_ConvCam = nil end
    -- La camera du joueur reprend son decalage d'avant le reglage.
    if cam.setupShoulder ~= nil and CVarNum(SHOULDER) ~= cam.setupShoulder then SetShoulder(cam.setupShoulder) end
    cam.setupShoulder = nil
    if cam.reopen and DWE.OpenOptionsWindow then DWE.OpenOptionsWindow() end
    cam.reopen = nil
    for _, r in ipairs(DWE.optionRefreshers or {}) do pcall(r) end
    if DWE.UpdateCinemaBars then DWE.UpdateCinemaBars() end
end
