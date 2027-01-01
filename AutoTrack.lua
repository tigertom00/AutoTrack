-------------------------------------------------------------------------------
--  AutoTrack (WoW Forever, hunters)
--  When you target an enemy, switches your tracking to the Track spell for
--  its creature type (Beasts, Demons, Dragonkin, Elementals, Giants,
--  Humanoids, Undead), so Improved Tracking's damage bonus applies.
--  Switching costs a global cooldown, so it only switches while you are not
--  casting and the global cooldown is free; until then it keeps trying.
--
--  In dungeons and raids (where the target's type is hidden) it reminds you
--  to set tracking instead and suggests which (the list is in Instances.lua);
--  see "Instance reminders" below.
--
--  /autotrack on | off | status | debug
--  /autotrack reminder on | off | reset,  /autotrack enter on | off
-------------------------------------------------------------------------------

local ADDON, ns = ...
local PREFIX = "|cffabd473AutoTrack:|r "

-- Creature type (as UnitCreatureType reports it, English client) -> Track spell.
local TYPE_SPELL = {
    Beast = 1494,       -- Track Beasts
    Demon = 19878,      -- Track Demons
    Dragonkin = 19879,  -- Track Dragonkin
    Elemental = 19880,  -- Track Elementals
    Giant = 19882,      -- Track Giants
    Humanoid = 19883,   -- Track Humanoids
    Undead = 19884,     -- Track Undead
}

local TICK = 0.2          -- seconds between tries while a switch is waiting
local VERIFY_DELAY = 0.6  -- seconds after a switch before checking it took
local MAX_FAILS = 3       -- failed switches in a row before pausing

local db
local wanted              -- spell ID we want active, or nil
local pendingVerify       -- spell ID of a switch we are checking
local fails = 0
local paused = false
local switches = 0
local ticker

local issecret = issecretvalue or function() return false end
local function IsSet(v) return v ~= nil and not issecret(v) and v ~= false end
local function Print(msg) print(PREFIX .. msg) end

-- The tracking list entry for a spell: its index and whether it is active.
local function FindTracking(spellID)
    if not (C_Minimap and C_Minimap.GetNumTrackingTypes) then return nil end
    local name = C_Spell.GetSpellName(spellID)
    for i = 1, (C_Minimap.GetNumTrackingTypes() or 0) do
        local info = C_Minimap.GetTrackingInfo(i)
        if type(info) == "table" and not issecret(info.name) then
            if info.spellID == spellID or (name and info.name == name) then
                return i, info.active == true
            end
        end
    end
end

-- The Track spell your current target calls for, or nil.
local function TargetSpell()
    if not UnitExists("target") or UnitIsDead("target") then return nil end
    local attackable = UnitCanAttack("player", "target")
    if not IsSet(attackable) then return nil end
    local ctype = UnitCreatureType("target")
    if not IsSet(ctype) then return nil end
    return TYPE_SPELL[ctype]
end

-- Improved Tracking (talent). Rank 5 is spell 24293; any rank is found by name.
local IMPROVED_TRACKING_ID = 24293
local IMPROVED_TRACKING_NAME = "Improved Tracking"
local hasTalent -- cached; nil = not checked yet

local function CheckTalent()
    local known = false
    if IsPlayerSpell and IsPlayerSpell(IMPROVED_TRACKING_ID) then
        known = true
    elseif C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(IMPROVED_TRACKING_NAME)
        if type(info) == "table" and info.spellID and not issecret(info.spellID) and IsPlayerSpell then
            known = IsPlayerSpell(info.spellID) and true or false
        end
    end
    hasTalent = known
    return known
end

local function HasTalent()
    if hasTalent == nil then return CheckTalent() end
    return hasTalent
end

local function Busy()
    if IsSet(UnitCastingInfo("player")) or IsSet(UnitChannelInfo("player")) then return true end
    if IsSet(SpellIsTargeting()) or IsSet(GetCursorInfo()) then return true end
    return false
end

-- Global cooldown running? A tracking spell has no cooldown of its own, so its
-- cooldown is the global cooldown (a secret counts as running).
local function OnGCD(spellID)
    local info = C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(spellID)
    if info == nil then return false end
    if issecret(info) or type(info) ~= "table" then return true end
    if issecret(info.isActive) then return true end
    if info.isActive ~= nil then return info.isActive == true end
    return (info.startTime or 0) > 0 and (info.duration or 0) > 0
end

local function StopTicker()
    if ticker then ticker:Cancel(); ticker = nil end
end

local function Verify(spellID)
    if pendingVerify ~= spellID then return end
    pendingVerify = nil
    local _, active = FindTracking(spellID)
    if active then
        fails = 0
        switches = switches + 1
        return
    end
    fails = fails + 1
    if fails >= MAX_FAILS then
        paused = true
        wanted = nil
        StopTicker()
        Print("tracking didn't change after " .. MAX_FAILS .. " tries, so AutoTrack is paused. /autotrack on to try again.")
    end
end

local function Try()
    if paused or not (db and db.enabled) or not HasTalent() then StopTicker() return end
    if pendingVerify then return end -- wait for the last switch's verdict
    -- The target may have changed or died since we started waiting.
    wanted = TargetSpell()
    if not wanted then StopTicker() return end
    local index, active = FindTracking(wanted)
    if not index or active then StopTicker() return end -- not learned, or already on
    if Busy() or OnGCD(wanted) or UnitIsDeadOrGhost("player") then return end -- try again next tick
    pendingVerify = wanted
    C_Minimap.SetTracking(index, true)
    local spellID = wanted
    C_Timer.After(VERIFY_DELAY, function() Verify(spellID) end)
end

local function Start()
    Try()
    if not ticker and wanted and not paused then
        ticker = C_Timer.NewTicker(TICK, Try)
    end
end

-------------------------------------------------------------------------------
--  Instance reminders. Inside dungeons and raids the game hides the target's
--  creature type, so tracking can't be switched for you there. Instead:
--    * on entering a dungeon or raid, a raid-warning style message suggests
--      what to track (once per instance, and again in a wing or part where
--      something else is better);
--    * while inside with no creature tracking, or still the one you came in
--      with when another is better, a pulsing on-screen reminder shows until
--      you pick one (click it to take the suggestion, Shift+drag to move it,
--      right-click to hide it for this instance).
--  Both only for hunters with points in Improved Tracking.
-------------------------------------------------------------------------------
local reminder
local dismissed = false

-- The active creature Track spell's name and spell ID, or nil.
local function ActiveCreatureTracking()
    for _, spellID in pairs(TYPE_SPELL) do
        local _, active = FindTracking(spellID)
        if active then return C_Spell.GetSpellName(spellID) or "creature tracking", spellID end
    end
end

-- "party" or "raid" while in a dungeon or raid, else nil.
local function InstanceKind()
    local inInst, kind = IsInInstance()
    if issecret(inInst) or issecret(kind) or not inInst then return nil end
    if kind == "party" or kind == "raid" then return kind end
end

local function InstanceKey()
    local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    if instanceID and not issecret(instanceID) then return instanceID end
    if name and not issecret(name) then return name end
    return "?"
end

-- What Instances.lua says about where you are: the wing or floor if the map
-- tells, else the whole instance. nil = not in the list.
local function InstanceEntry()
    if not InstanceKind() then return nil end
    local entry = ns.INSTANCES and ns.INSTANCES[InstanceKey()]
    if entry and entry.maps then
        local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        if map and not issecret(map) and entry.maps[map] then return entry.maps[map] end
    end
    return entry
end

local PLURAL = { Beast = "Beasts", Demon = "Demons", Dragonkin = "Dragonkin", Elemental = "Elementals",
    Giant = "Giants", Humanoid = "Humanoids", Undead = "Undead" }

-- The Track spell suggested here (spell ID, creature type): the best type, or
-- the next one in the list whose Track spell you have learned.
local function SuggestedSpell(entry)
    if not (entry and entry.best) then return nil end
    if FindTracking(TYPE_SPELL[entry.best]) then return TYPE_SPELL[entry.best], entry.best end
    for _, a in ipairs(entry.also or {}) do
        if FindTracking(TYPE_SPELL[a[1]]) then return TYPE_SPELL[a[1]], a[1] end
    end
end

-- "Demons (satyrs, imps), Undead (ghosts)": the other useful types, or nil.
local function AlsoText(entry, suggested)
    local parts = {}
    if entry.best and entry.best ~= suggested then parts[1] = PLURAL[entry.best] .. " (best here, not learned)" end
    for _, a in ipairs(entry.also or {}) do
        if a[1] ~= suggested then parts[#parts + 1] = ("%s (%s)"):format(PLURAL[a[1]], a[2]) end
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

local function SaveReminderPos()
    local point, _, relPoint, x, y = reminder:GetPoint(1)
    db.reminderPos = { point, relPoint, x, y }
end

local function BuildReminder()
    reminder = CreateFrame("Frame", "AutoTrackReminder", UIParent)
    reminder:SetSize(340, 50)
    local p = db.reminderPos
    if p then
        reminder:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        reminder:SetPoint("TOP", UIParent, "TOP", 0, -170)
    end
    reminder:SetFrameStrata("HIGH")
    reminder:SetMovable(true)
    reminder:SetClampedToScreen(true)
    reminder:EnableMouse(true)
    reminder:RegisterForDrag("LeftButton")
    reminder:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
    reminder:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SaveReminderPos() end)
    reminder:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            dismissed = true
            self:Hide()
        elseif button == "LeftButton" and not IsShiftKeyDown() then
            local spellID = SuggestedSpell(InstanceEntry())
            local index = spellID and FindTracking(spellID)
            if index then C_Minimap.SetTracking(index, true) end
        end
    end)
    reminder:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("AutoTrack")
        GameTooltip:AddLine("Improved Tracking only works while you track the enemy's creature type.", 1, 1, 1, true)
        local entry = InstanceEntry()
        local spellID, ctype = SuggestedSpell(entry)
        if spellID then
            local also = AlsoText(entry, ctype)
            if also then GameTooltip:AddLine("Also here: " .. also, 1, 0.82, 0, true) end
            GameTooltip:AddLine("Click to switch to " .. (C_Spell.GetSpellName(spellID) or "it") .. ".", 0.7, 0.7, 0.7, true)
        end
        if entry and entry.note then GameTooltip:AddLine(entry.note, 1, 0.82, 0, true) end
        GameTooltip:AddLine("Shift+drag to move. Right-click to hide for this instance.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    reminder:SetScript("OnLeave", GameTooltip_Hide)

    local title = reminder:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    title:SetPoint("TOP")
    title:SetTextColor(1, 0.35, 0.2)
    reminder.title = title
    local sub = reminder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    sub:SetPoint("TOP", title, "BOTTOM", 0, -4)
    reminder.sub = sub

    local pulse = reminder:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.45)
    fade:SetDuration(0.8)
    reminder:SetScript("OnShow", function() pulse:Play() end)
    reminder:SetScript("OnHide", function() pulse:Stop() end)
    reminder:Hide()
end

-- Does the active tracking need a reminder? db.enterTracking is what was active
-- when the suggestion was made (spell ID, 0 = none); false = you have picked one
-- since, and your pick is left alone.
local function TrackingIsFine(entry)
    local _, active = ActiveCreatureTracking()
    if entry and entry.none then return true end
    if not active then return false end
    local suggested = SuggestedSpell(entry)
    return not suggested or active == suggested or db.enterTracking == false
end

local function UpdateReminder()
    local entry = InstanceEntry()
    local show = db.reminder and not dismissed and InstanceKind() ~= nil
        and HasTalent() and not UnitIsDeadOrGhost("player") and not TrackingIsFine(entry)
    if show then
        if not reminder then BuildReminder() end
        local spellID = SuggestedSpell(entry)
        local now = ActiveCreatureTracking()
        if spellID then
            reminder.title:SetText((C_Spell.GetSpellName(spellID) or "Set your tracking") .. "!")
            reminder.sub:SetText((now and ("Now: " .. now) or "No creature tracking active") .. ". Click to switch.")
        else
            reminder.title:SetText("No creature tracking active!")
            reminder.sub:SetText(entry and entry.note or "Pick the Track spell for this instance's enemies.")
        end
        reminder:Show()
    elseif reminder then
        reminder:Hide()
    end
end

-- Tracking changed: inside an instance, remember that you picked one yourself.
local function TrackingChanged()
    if db.enterTracking and InstanceKind() then
        local _, active = ActiveCreatureTracking()
        if active and active ~= db.enterTracking then db.enterTracking = false end
    end
    UpdateReminder()
end

local function Announce(entry)
    local now, active = ActiveCreatureTracking()
    local spellID, ctype = SuggestedSpell(entry)
    local state = now and ("(now: " .. now .. ")") or "(none active)"
    local msg
    if spellID then
        local name = C_Spell.GetSpellName(spellID) or PLURAL[ctype]
        msg = (entry.name and (entry.name .. ": ") or "Suggested here: ") .. name
            .. (active == spellID and " (already on)" or " " .. state)
    elseif entry and entry.none then
        Print(entry.note) -- nothing to set: no warning
        return
    else
        msg = "Remember to set your tracking! " .. state
    end
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.5, b = 0 })
    end
    Print(msg)
    local also = spellID and AlsoText(entry, ctype)
    if also then Print("Also here: " .. also .. ".") end
    if entry and entry.note then Print(entry.note) end
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
end

-- Once per instance (a reload or relog inside it doesn't repeat it), and again
-- where the suggestion changes: another wing, or a new part of the dungeon.
local function CheckEnter()
    if not InstanceKind() then
        db.lastInstance, db.lastSuggested, db.enterTracking = nil, nil, nil
        dismissed = false
        UpdateReminder()
        return
    end
    local key = InstanceKey()
    local entry = InstanceEntry()
    local suggested = SuggestedSpell(entry)
    if db.lastInstance ~= key or (suggested and db.lastSuggested ~= suggested) then
        db.lastInstance, db.lastSuggested = key, suggested
        db.enterTracking = select(2, ActiveCreatureTracking()) or 0
        dismissed = false
        if db.enterReminder and HasTalent() then Announce(entry) end
    end
    UpdateReminder()
end

-------------------------------------------------------------------------------
--  Titan Panel / LibDataBroker plugin: shows the active tracking; left-click
--  for a menu of every tracking type you know (creature tracking, Find Herbs,
--  Find Minerals, ...), right-click for AutoTrack's settings.
-------------------------------------------------------------------------------
local DEFAULT_ICON = "Interface\\Minimap\\Tracking\\None"

-- Spell tracking (one active at a time): hunter Track spells, Find Herbs,
-- Find Minerals, Sense Undead, ... Everything else in the list (town NPCs,
-- quests, map markers) is an on/off toggle and several can be on at once.
local SPELL_TRACK_NAMES = { ["Track Hidden"] = true, ["Sense Undead"] = true, ["Sense Demons"] = true }
for _, id in pairs(TYPE_SPELL) do
    local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
    if n then SPELL_TRACK_NAMES[n] = true end
end

local function IsSpellTracking(info)
    if type(info.type) == "string" and not issecret(info.type) then
        return info.type == "spell"
    end
    local name = info.name
    return SPELL_TRACK_NAMES[name] or name:find("^Find ") ~= nil
        or (name:find("^Track ") ~= nil and not name:find("Quest") and not name:find("Digsite"))
end

-- Map and quest markers; the rest of the toggles are town NPCs
local function IsMapEntry(name)
    return name:find("Quest") or name:find("Point") or name:find("Target") or name:find("Digsite")
end

-- Every entry in the tracking list: { index, name, icon, active, spell }
local function TrackingList()
    local list = {}
    if not (C_Minimap and C_Minimap.GetNumTrackingTypes) then return list end
    for i = 1, (C_Minimap.GetNumTrackingTypes() or 0) do
        local info = C_Minimap.GetTrackingInfo(i)
        if type(info) == "table" and info.name and not issecret(info.name) then
            list[#list + 1] = {
                index = i,
                name = info.name,
                icon = not issecret(info.texture) and info.texture or nil,
                active = info.active == true,
                spell = IsSpellTracking(info) and true or false,
            }
        end
    end
    return list
end

local function ActiveTracking()
    for _, e in ipairs(TrackingList()) do
        if e.active and e.spell then return e end
    end
end

-- "Track Beasts" -> "Beasts", "Find Herbs" -> "Herbs"
local function ShortName(name)
    return (name:gsub("^Track ", ""):gsub("^Find ", ""))
end

local function IconText(tex)
    if not tex then return "" end
    return "|T" .. tex .. ":14:14:0:0:64:64:5:59:5:59|t "
end

local broker

local function UpdateBroker()
    if not broker then return end
    local e = ActiveTracking()
    if e then
        broker.icon = e.icon or DEFAULT_ICON
        broker.text = ShortName(e.name)
    else
        broker.icon = DEFAULT_ICON
        broker.text = "|cff888888none|r"
    end
end

local function IsActive(index)
    local info = C_Minimap.GetTrackingInfo(index)
    return type(info) == "table" and info.active == true
end

local function ShowTrackingMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    local refresh = MenuResponse and MenuResponse.Refresh
    MenuUtil.CreateContextMenu(owner, function(_, root)
        local creature, gathering, town, map = {}, {}, {}, {}
        for _, e in ipairs(TrackingList()) do
            if e.spell then
                if e.name:find("^Find ") then
                    gathering[#gathering + 1] = e
                else
                    creature[#creature + 1] = e
                end
            elseif IsMapEntry(e.name) then
                map[#map + 1] = e
            else
                town[#town + 1] = e
            end
        end

        -- One spell tracking at a time: radio buttons
        local suggestedID = SuggestedSpell(InstanceEntry())
        local suggested = suggestedID and C_Spell.GetSpellName(suggestedID)
        local function AddSpells(title, list)
            if #list == 0 then return end
            root:CreateTitle(title)
            for _, e in ipairs(list) do
                local index = e.index
                root:CreateRadio(IconText(e.icon) .. e.name .. (e.name == suggested and "  |cff33ff33(suggested here)|r" or ""),
                    function() return IsActive(index) end,
                    function() C_Minimap.SetTracking(index, true) end)
            end
        end
        AddSpells("Tracking", creature)
        AddSpells("Gathering", gathering)
        if #creature + #gathering == 0 then
            root:CreateTitle("|cff888888No tracking spells known|r")
        end

        -- On/off toggles in submenus
        local function AddToggles(label, list)
            if #list == 0 then return end
            local on = 0
            for _, e in ipairs(list) do if e.active then on = on + 1 end end
            local sub = root:CreateButton(("%s  |cff888888(%d on)|r"):format(label, on))
            for _, e in ipairs(list) do
                local index = e.index
                sub:CreateCheckbox(IconText(e.icon) .. e.name,
                    function() return IsActive(index) end,
                    function()
                        C_Minimap.SetTracking(index, not IsActive(index))
                        return refresh
                    end)
            end
        end
        if #town + #map > 0 then root:CreateDivider() end
        AddToggles("Town", town)
        AddToggles("Quests & map", map)
    end)
end

local function ShowSettingsMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) or not db then return end
    local refresh = MenuResponse and MenuResponse.Refresh
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("AutoTrack")
        root:CreateCheckbox("Switch tracking to my target's type",
            function() return db.enabled and not paused end,
            function()
                if db.enabled and not paused then
                    db.enabled = false
                    StopTicker()
                else
                    db.enabled, paused, fails = true, false, 0
                    Start()
                end
                return refresh
            end)
        root:CreateCheckbox("Reminder in dungeons and raids",
            function() return db.reminder end,
            function()
                db.reminder = not db.reminder
                dismissed = false
                UpdateReminder()
                return refresh
            end)
        root:CreateCheckbox("Message when entering an instance",
            function() return db.enterReminder end,
            function()
                db.enterReminder = not db.enterReminder
                return refresh
            end)
    end)
end

local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
if LDB then
    broker = LDB:NewDataObject("AutoTrack", {
        type = "data source",
        label = "Tracking",
        text = "",
        icon = DEFAULT_ICON,
        OnClick = function(self, button)
            GameTooltip:Hide()
            if button == "LeftButton" then
                ShowTrackingMenu(self)
            elseif button == "RightButton" and select(2, UnitClass("player")) == "HUNTER" then
                ShowSettingsMenu(self)
            end
        end,
        OnTooltipShow = function(tt)
            tt:AddLine("AutoTrack")
            local e = ActiveTracking()
            tt:AddDoubleLine("Tracking:", e and (IconText(e.icon) .. e.name) or "|cff888888none|r", 1, 1, 1, 1, 1, 1)
            local _, class = UnitClass("player")
            if class == "HUNTER" and db then
                local state
                if paused then state = "|cffff3333paused|r"
                elseif not db.enabled then state = "|cff888888off|r"
                elseif not HasTalent() then state = "|cffffd100no Improved Tracking|r"
                else state = "|cff33ff33on|r" end
                tt:AddDoubleLine("Auto-switch:", state, 1, 1, 1)
                local entry = InstanceEntry()
                local spellID, ctype = SuggestedSpell(entry)
                if spellID then
                    tt:AddDoubleLine("Suggested here:", C_Spell.GetSpellName(spellID) or PLURAL[ctype], 1, 1, 1, 0.2, 1, 0.2)
                    local also = AlsoText(entry, ctype)
                    if also then tt:AddLine("Also here: " .. also, 1, 0.82, 0, true) end
                end
                if entry and entry.note then tt:AddLine(entry.note, 1, 0.82, 0, true) end
            end
            tt:AddLine(" ")
            tt:AddLine("|cffaaaaaaLeft-click: change tracking|r")
            if class == "HUNTER" then
                tt:AddLine("|cffaaaaaaRight-click: AutoTrack settings|r")
            end
        end,
    })
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("MINIMAP_UPDATE_TRACKING") -- panel text, every class
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, arg1)
    if event == "MINIMAP_UPDATE_TRACKING" or event == "PLAYER_LOGIN" then
        UpdateBroker()
        if event == "PLAYER_LOGIN" or not db then return end
        local _, class = UnitClass("player")
        if class == "HUNTER" then TrackingChanged() end
        return
    end
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        AutoTrackDB = AutoTrackDB or {}
        db = AutoTrackDB
        if db.enabled == nil then db.enabled = true end
        if db.reminder == nil then db.reminder = true end
        if db.enterReminder == nil then db.enterReminder = true end
        local _, class = UnitClass("player")
        if class ~= "HUNTER" then return end
        self:RegisterEvent("PLAYER_TARGET_CHANGED")
        -- Talents can change: learning, a respec or a dual spec swap.
        for _, ev in ipairs({ "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "TRAIT_CONFIG_UPDATED",
                              "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
                              "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
            if not (C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(ev)) then self:RegisterEvent(ev) end
        end
    elseif event == "PLAYER_TARGET_CHANGED" then
        if db.enabled and not paused then Start() end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        hasTalent = nil
        C_Timer.After(2, CheckEnter) -- the tracking list and instance info settle after loading
    elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then
        if InstanceKind() and db.lastInstance == InstanceKey() then CheckEnter() end -- maybe another wing
    elseif event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        UpdateReminder()
    else
        hasTalent = nil -- talents changed: re-checked on next use
        UpdateReminder()
    end
end)

SLASH_AUTOTRACK1 = "/autotrack"
SlashCmdList.AUTOTRACK = function(msg)
    if not db then return end
    msg = strlower(strtrim(msg or ""))
    if msg == "on" then
        db.enabled, paused, fails = true, false, 0
        Print("on.")
        Start()
    elseif msg == "debug" then
        local s = tostring
        Print(("target: exists=%s dead=%s canAttack=%s type=%s"):format(
            s(UnitExists("target")), s(UnitIsDead("target")),
            s(UnitCanAttack("player", "target")), s(UnitCreatureType("target"))))
        local function sec(v)
            if issecret(v) then return "|cffff4040<secret>|r" end
            return s(v)
        end
        local guid = UnitGUID("target")
        local npcID = "?"
        if guid and not issecret(guid) then
            local kind, _, _, _, _, id = strsplit("-", guid)
            npcID = s(kind) .. " " .. s(id)
        end
        local inInst, instType = IsInInstance()
        Print(("secret check: type=%s canAttack=%s name=%s guid=%s npcID=%s"):format(
            sec(UnitCreatureType("target")), sec(UnitCanAttack("player", "target")),
            sec(UnitName("target")), sec(guid), npcID))
        Print(("instance=%s (%s) combat=%s"):format(sec(inInst), sec(instType), s(InCombatLockdown())))
        Print(("instance ID=%s map=%s suggested=%s"):format(s(InstanceKey()),
            sec(C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")), s(SuggestedSpell(InstanceEntry()))))
        local want = TargetSpell()
        Print(("wanted spell: %s (%s)"):format(s(want), s(want and C_Spell.GetSpellName(want))))
        local n = C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetNumTrackingTypes()
        Print("tracking list entries: " .. s(n))
        for i = 1, (n or 0) do
            local info = C_Minimap.GetTrackingInfo(i)
            if type(info) == "table" then
                Print(("  %d: %s spellID=%s active=%s"):format(i, s(info.name), s(info.spellID), s(info.active)))
            else
                Print(("  %d: %s"):format(i, s(info)))
            end
        end
        if want then
            local idx, active = FindTracking(want)
            local cd = C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(want)
            Print(("found index=%s active=%s busy=%s onGCD=%s"):format(s(idx), s(active), s(Busy()), s(OnGCD(want))))
            if type(cd) == "table" then
                Print(("cooldown: start=%s duration=%s isActive=%s enabled=%s"):format(
                    s(cd.startTime), s(cd.duration), s(cd.isActive), s(cd.isEnabled)))
            end
        end
        Print(("enabled=%s paused=%s ticker=%s switches=%d improvedTracking=%s"):format(s(db.enabled), s(paused), s(ticker ~= nil), switches, s(CheckTalent())))
    elseif msg == "off" then
        db.enabled = false
        StopTicker()
        Print("off.")
    elseif msg == "reminder on" or msg == "reminder off" then
        db.reminder = msg == "reminder on"
        dismissed = false
        UpdateReminder()
        Print("on-screen reminder (no tracking in a dungeon/raid) " .. (db.reminder and "on." or "off."))
    elseif msg == "enter on" or msg == "enter off" then
        db.enterReminder = msg == "enter on"
        Print("reminder when entering a dungeon/raid " .. (db.enterReminder and "on." or "off."))
    elseif msg == "reminder reset" then
        db.reminderPos = nil
        if reminder then
            reminder:ClearAllPoints()
            reminder:SetPoint("TOP", UIParent, "TOP", 0, -170)
        end
        Print("reminder position reset.")
    else
        local _, class = UnitClass("player")
        local state = class ~= "HUNTER" and "inactive (not a hunter)"
            or paused and "paused after failed switches (/autotrack on to retry)"
            or (db.enabled and "on" or "off")
        if class == "HUNTER" and db.enabled and not CheckTalent() then
            state = state .. ", but waiting: no points in Improved Tracking"
        end
        Print(("%s. Switches this session: %d."):format(state, switches))
        Print(("Reminders: on-screen %s, on entering %s."):format(
            db.reminder and "on" or "off", db.enterReminder and "on" or "off"))
        Print("/autotrack on|off, /autotrack reminder on|off|reset, /autotrack enter on|off")
    end
end
