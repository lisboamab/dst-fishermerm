require("stategraphs/commonstates")

local Catch = require("mermfisher_catch")

local function Som(caminho) return function(inst) inst.SoundEmitter:PlaySound(caminho) end end
local function IrPara(estado)
    return EventHandler("animover", function(inst)
        if inst.AnimState:AnimDone() then inst.sg:GoToState(estado) end
    end)
end

local actionhandlers =
{
    ActionHandler(ACTIONS.GOHOME, "gohome"),
    ActionHandler(ACTIONS.EAT, "eat"),
    ActionHandler(ACTIONS.MERMFISHER_FISH, "fishing_pre"),
}

local events =
{
    CommonHandlers.OnLocomote(true, true),
    CommonHandlers.OnSleep(),
    CommonHandlers.OnFreeze(),
    CommonHandlers.OnElectrocute(),
    CommonHandlers.OnAttacked(),
    CommonHandlers.OnDeath(),
}

-- Só estes dois peixes têm o desenho que a animação de pesca usa.
local FISH_BUILD = { pondfish = "fish01", pondeel = "eel01" }

local states =
{
    State{
        name = "fishing_pre",
        tags = { "fishing", "canrotate" },
        onenter = function(inst)
            inst.components.locomotor:StopMoving()
            inst.AnimState:PlayAnimation("fish_pre")
        end,
        events =
        {
            EventHandler("animover", function(inst)
                if not inst.AnimState:AnimDone() then return end
                inst:PerformBufferedAction()
                inst.sg:GoToState(inst.fishing ~= nil and "fishing" or "fishing_pst")
            end),
        },
        onexit = function(inst)
            -- Interrompido no meio: não deixa a ação presa.
            if inst.bufferedaction ~= nil and inst.bufferedaction.action == ACTIONS.MERMFISHER_FISH then
                inst:ClearBufferedAction()
            end
        end,
    },

    State{
        name = "fishing",
        tags = { "fishing", "canrotate" },
        onenter = function(inst)
            inst.AnimState:PlayAnimation("fish_loop", true)
            inst.sg:SetTimeout(inst:GetWaitTime())
        end,
        ontimeout = function(inst)
            local prefab = inst:HookCatch()
            inst.sg:GoToState(prefab ~= nil and "catchfish" or "fishing_pst", prefab)
        end,
    },

    State{
        name = "fishing_pst",
        tags = { "fishing", "canrotate" },
        onenter = function(inst)
            inst.fishing = nil
            inst.AnimState:PlayAnimation("fish_pst")
        end,
        events = { IrPara("idle") },
    },

    State{
        name = "catchfish",
        tags = { "fishing", "catchfish", "canrotate" },
        onenter = function(inst, prefab)
            inst.AnimState:PlayAnimation("fishcatch")
            if Catch.fish[prefab] then
                local original = FISH_BUILD[prefab]
                inst.AnimState:OverrideSymbol("fish01", original or "merm_fishing", "fish01")
            else
                inst.AnimState:HideSymbol("fish01")
            end
        end,
        timeline =
        {
            TimeEvent(10 * FRAMES, Som("dontstarve_DLC002/creatures/Merm/whoosh_throw")),
            TimeEvent(14 * FRAMES, Som("dontstarve_DLC002/creatures/Merm/spear_water")),
            TimeEvent(34 * FRAMES, function(inst) inst:CollectCatch() end),
        },
        events = { IrPara("idle") },
        onexit = function(inst)
            inst.AnimState:ShowSymbol("fish01")
            inst.AnimState:ClearOverrideSymbol("fish01")
        end,
    },
}

table.insert(states, State{
    name = "kingbuff",
    tags = { "busy" },
    onenter = function(inst)
        inst.components.locomotor:StopMoving()
        inst.AnimState:PlayAnimation("buff")
        inst.SoundEmitter:PlaySound("dontstarve/characters/wurt/merm/buff")
        SpawnPrefab("merm_splash").Transform:SetPosition(inst.Transform:GetWorldPosition())
        inst.components.talker:Chatter("MERMFISHER_TALK_KING", math.random(#STRINGS.MERMFISHER_TALK_KING))
    end,
    events = { IrPara("idle") },
})

CommonStates.AddIdle(states)
CommonStates.AddWalkStates(states, { walktimeline = { TimeEvent(0, PlayFootstep), TimeEvent(12 * FRAMES, PlayFootstep) } })
CommonStates.AddRunStates(states, { runtimeline = { TimeEvent(0, PlayFootstep), TimeEvent(10 * FRAMES, PlayFootstep) } })
CommonStates.AddSleepStates(states, { sleeptimeline = { TimeEvent(35 * FRAMES, Som("dontstarve/creatures/merm/sleep")) } })
CommonStates.AddCombatStates(states,
{
    hittimeline = { TimeEvent(0, Som("dontstarve/creatures/merm/hurt")) },
    deathtimeline = { TimeEvent(0, Som("dontstarve/creatures/merm/death")) },
})
CommonStates.AddFrozenStates(states)
CommonStates.AddElectrocuteStates(states)
CommonStates.AddSimpleActionState(states, "eat", "eat", 10 * FRAMES, { "busy" })
CommonStates.AddSimpleActionState(states, "gohome", "pig_pickup", 4 * FRAMES, { "busy" }, nil,
{
    TimeEvent(4 * FRAMES, function(inst)
        inst:DropCatch()   -- entrar em casa apaga o merm e o que ele carrega
        inst:PerformBufferedAction()
    end),
})

return StateGraph("mermfisher", states, events, "idle", actionhandlers)
