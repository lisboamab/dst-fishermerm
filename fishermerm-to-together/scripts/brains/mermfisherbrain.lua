require("behaviours/wander")
require("behaviours/runaway")
require("behaviours/doaction")
require("behaviours/panic")
require("behaviours/chattynode")
local BrainCommon = require("brains/braincommon")

local WANDER_DIST = 15
local FLEE_DIST, FLEE_STOP_DIST = 5, 8
local TRIP_TIMEOUT = 45
local DELIVER_DIST = 5

local MermFisherBrain = Class(Brain, function(self, inst)
    Brain._ctor(self, inst)
end)

local function HouseUsable(inst)
    local home = inst:GetHome()
    return home ~= nil and home.components.childspawner ~= nil
        and not home:HasTag("burnt")
        and not (home.components.burnable ~= nil and home.components.burnable:IsBurning())
        and home or nil
end

-- De dia vão para casa, mas um sempre fica do lado de fora.
local function ShouldGoHome(inst)
    local home = TheWorld.state.isday and HouseUsable(inst) or nil
    return home ~= nil and home.components.childspawner:CountChildrenOutside() > 1
end

local function GoHomeAction(inst)
    local home = HouseUsable(inst)
    return home ~= nil and BufferedAction(inst, home, ACTIONS.GOHOME) or nil
end

-- longe = false: lago ao lado de casa; true: viagem até a água mais próxima.
local function FishAction(inst, longe)
    if not inst:CanFish() or inst:TooMuchCatch() then return end
    local lugar = inst:FindSpot()
    if lugar == nil or lugar.longe ~= longe or not inst:TrySpot(lugar) then return end
    return BufferedAction(inst, lugar.pond, ACTIONS.MERMFISHER_FISH, nil, lugar.pond == nil and lugar.stand or nil)
end

local function ShouldDeliver(inst)
    return inst:CountCarried() > 0 and (inst:IsCarryFull() or inst.trip == nil or inst:TooMuchCatch())
end

local function NearHome(inst)
    local pos = inst:GetHomePos()
    return pos == nil or inst:GetDistanceSqToPoint(pos:Get()) < DELIVER_DIST * DELIVER_DIST
end

local function WanderCenter(inst)
    return inst.trip ~= nil and inst.trip.stand or inst:GetHomePos()
end

function MermFisherBrain:OnStart()
    local inst = self.inst

    local flee = ChattyNode(inst, "MERMFISHER_TALK_FLEE",
        PriorityNode({
            RunAway(inst, { getfn = function() return inst.components.combat.target end }, FLEE_DIST, FLEE_STOP_DIST),
            Wander(inst, function() return WanderCenter(inst) end, WANDER_DIST),
        }, .25))

    local deliver = ChattyNode(inst, "MERMFISHER_TALK_HOME",
        PriorityNode({
            IfNode(function() return NearHome(inst) end, "At Home", ActionNode(function() inst:DropCatch() end)),
            Leash(inst, function() return inst:GetHomePos() end, DELIVER_DIST - 1, DELIVER_DIST - 1, true),
        }, .25))

    local calmo = PriorityNode(
    {
        WhileNode(function() return inst.components.combat.target ~= nil end, "Threatened", flee),
        WhileNode(function() return ShouldGoHome(inst) end, "Go Home",
            ChattyNode(inst, "MERMFISHER_TALK_HOME", DoAction(inst, GoHomeAction, "Go Home", true))),
        WhileNode(function() return ShouldDeliver(inst) end, "Deliver", deliver),
        ChattyNode(inst, "MERMFISHER_TALK_FISH", DoAction(inst, function() return FishAction(inst, false) end, "Fish Near", false, 20)),
        ChattyNode(inst, "MERMFISHER_TALK_SEA", DoAction(inst, function() return FishAction(inst, true) end, "Fish Far", true, TRIP_TIMEOUT)),
        Wander(inst, function() return WanderCenter(inst) end, WANDER_DIST),
    }, .25)

    self.bt = BT(inst, PriorityNode(
    {
        BrainCommon.PanicTrigger(inst),
        BrainCommon.ElectricFencePanicTrigger(inst),
        WhileNode(function() return not inst.sg:HasStateTag("fishing") end, "Not Fishing", calmo),
    }, .25))
end

return MermFisherBrain
