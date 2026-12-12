-------------------------------------------------------------------------------
--  AutoTrack (WoW Forever, hunters)
--  When you target an enemy, switches your tracking to the Track spell for
--  its creature type (Beasts, Demons, Dragonkin, Elementals, Giants,
--  Humanoids, Undead), so Improved Tracking's damage bonus applies.
--  Switching costs a global cooldown, so it only switches while you are not
--  casting and the global cooldown is free; until then it keeps trying.
--
--  /autotrack on | off | status
-------------------------------------------------------------------------------

local ADDON = ...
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

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        AutoTrackDB = AutoTrackDB or {}
        db = AutoTrackDB
        if db.enabled == nil then db.enabled = true end
        local _, class = UnitClass("player")
        if class ~= "HUNTER" then return end
        self:RegisterEvent("PLAYER_TARGET_CHANGED")
        -- Talents can change: learning, a respec or a dual spec swap.
        for _, ev in ipairs({ "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "TRAIT_CONFIG_UPDATED" }) do
            if not (C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(ev)) then self:RegisterEvent(ev) end
        end
    elseif event ~= "PLAYER_TARGET_CHANGED" then
        hasTalent = nil -- re-checked on next use
    elseif event == "PLAYER_TARGET_CHANGED" then
        if db.enabled and not paused then Start() end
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
    else
        local _, class = UnitClass("player")
        local state = class ~= "HUNTER" and "inactive (not a hunter)"
            or paused and "paused after failed switches (/autotrack on to retry)"
            or (db.enabled and "on" or "off")
        if class == "HUNTER" and db.enabled and not CheckTalent() then
            state = state .. ", but waiting: no points in Improved Tracking"
        end
        Print(("%s. Switches this session: %d."):format(state, switches))
        Print("/autotrack on | /autotrack off")
    end
end
