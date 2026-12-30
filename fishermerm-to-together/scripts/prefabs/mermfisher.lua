local Catch = require("mermfisher_catch")
local brain = require("brains/mermfisherbrain")

local assets =
{
    Asset("ANIM", "anim/merm_fisherman_build.zip"),
    Asset("ANIM", "anim/merm_fishing.zip"),
    Asset("ANIM", "anim/ds_pig_basic.zip"),
    Asset("ANIM", "anim/ds_pig_actions.zip"),
    Asset("ANIM", "anim/ds_pig_attacks.zip"),
    Asset("ANIM", "anim/merm_actions.zip"),   -- comemoração do rei
    Asset("SOUND", "sound/merm.fsb"),
}

local prefabs = {}
for prefab in pairs(Catch.all) do table.insert(prefabs, prefab) end
table.insert(prefabs, "froglegs")
table.insert(prefabs, "merm_splash")

local SEARCH_DIST = 160       -- até onde procura água, contado da casa
local NEAR_DIST = 20          -- num lago até aqui, larga a pesca ao lado; mais longe, leva para casa
local SHORE_STEP = 4
local SPOT_CACHE = 1
local MAX_TRIES = 2           -- tentativas de chegar antes de escolher outro lugar
local AVOID_TIME = 120
local MAX_CARRY = 3
local MAX_GROUND_CATCH = 12   -- pausa a pesca quando já há muita coisa no chão

-- Além do que sempre cai: peixe, coxa de rã e alga.
local CHANCE_LOOT =
{
    pondfish = .5,
    boneshard = .35,
    cutreeds = .35,
    messagebottleempty = .15,
    bullkelp_root = .1,
    tentaclespots = .05,
}

local FISHABLE_TAGS = { "fishable" }
local ITEM_TAGS = { "_inventoryitem" }
local ITEM_NO_TAGS = { "INLIMBO" }

---------------------------------------------------------------- Lugares
local function GetHome(inst)
    local home = inst.components.homeseeker ~= nil and inst.components.homeseeker.home or nil
    return home ~= nil and home:IsValid() and home or nil
end

local function GetHomePos(inst)
    local home = GetHome(inst)
    return home ~= nil and home:GetPosition() or inst.components.knownlocations:GetLocation("home")
end

-- Praias em volta de um ponto, da mais próxima para a mais distante, uma por direção.
local function FindShores(origem)
    local map, praias, feitas = TheWorld.Map, {}, {}
    local DIRECOES = 24
    for raio = SHORE_STEP, SEARCH_DIST, SHORE_STEP do
        for i = 1, DIRECOES do
            if not feitas[i] then
                local ang = i * TWOPI / DIRECOES
                local dx, dz = math.cos(ang), -math.sin(ang)
                if map:IsOceanAtPoint(origem.x + dx * raio, 0, origem.z + dz * raio) then
                    feitas[i] = true
                    -- Volta até pisar em terra firme.
                    for r = raio - .5, math.max(raio - SHORE_STEP * 2, 0), -.5 do
                        local x, z = origem.x + dx * r, origem.z + dz * r
                        if map:IsAboveGroundAtPoint(x, 0, z) then
                            table.insert(praias, {
                                dist = r,
                                stand = Vector3(x, 0, z),
                                water = Vector3(origem.x + dx * (r + 3), 0, origem.z + dz * (r + 3)),
                            })
                            break
                        end
                    end
                end
            end
        end
    end
    return praias
end

local function Evitado(inst, chave)
    local ate = inst._evitar[chave]
    return ate ~= nil and GetTime() < ate
end

-- O lago ou a praia mais perto da casa. Um lago só sem peixe ainda conta: vale esperar por ele.
local function ProcurarLugar(inst)
    local centro = GetHomePos(inst) or inst:GetPosition()
    local melhor
    for _, lago in ipairs(TheSim:FindEntities(centro.x, 0, centro.z, SEARCH_DIST, FISHABLE_TAGS)) do
        local fishable = lago.components.fishable
        if fishable ~= nil and not fishable:IsFrozenOver() and not Evitado(inst, lago) then
            melhor = { chave = lago, pond = lago, stand = lago:GetPosition(), dist = math.sqrt(lago:GetDistanceSqToPoint(centro:Get())) }
            break   -- vêm em ordem de distância
        end
    end
    inst._praias = inst._praias or FindShores(centro)   -- o terreno não muda: basta uma vez
    for _, praia in ipairs(inst._praias) do
        if not Evitado(inst, praia) then
            if melhor == nil or praia.dist < melhor.dist then
                melhor = { chave = praia, stand = praia.stand, water = praia.water, dist = praia.dist }
            end
            break
        end
    end
    if melhor ~= nil then
        melhor.longe = melhor.pond == nil or melhor.dist > NEAR_DIST
    end
    return melhor
end

local function PondReady(pond)
    local fishable = pond:IsValid() and pond.components.fishable or nil
    return fishable ~= nil and not fishable:IsFrozenOver() and fishable.fishleft > 0
end

-- Durante uma viagem, continua no mesmo lugar até encher as mãos.
local function FindSpot(inst)
    local viagem = inst.trip
    if viagem ~= nil then
        if viagem.pond == nil or PondReady(viagem.pond) then return viagem end
        inst.trip = nil
        inst._lugar = nil
    end
    if inst._lugar == nil or GetTime() - inst._lugartime > SPOT_CACHE then
        inst._lugar = ProcurarLugar(inst)
        inst._lugartime = GetTime()
    end
    local lugar = inst._lugar
    if lugar ~= nil and lugar.pond ~= nil and not PondReady(lugar.pond) then return nil end
    return lugar
end

-- Conta uma tentativa de chegar (StartFishing zera). Falso: desistiu desse lugar por um tempo.
local function TrySpot(inst, lugar)
    if inst._tentado ~= lugar.chave then
        inst._tentado, inst._tentativas = lugar.chave, 0
    end
    inst._tentativas = inst._tentativas + 1
    if inst._tentativas > MAX_TRIES then
        inst._evitar[lugar.chave] = GetTime() + AVOID_TIME
        inst._tentado, inst._lugar, inst.trip = nil, nil, nil
        return false
    end
    inst.trip = lugar.longe and lugar or nil
    return true
end

---------------------------------------------------------------- Pesca
local function IsCatch(item) return Catch.all[item.prefab] == true end

local function CountCarried(inst)
    return #inst.components.inventory:FindItems(IsCatch)
end

local function TooMuchCatch(inst)
    local pos = GetHomePos(inst) or inst:GetPosition()
    local n = 0
    for _, item in ipairs(TheSim:FindEntities(pos.x, 0, pos.z, NEAR_DIST + 5, ITEM_TAGS, ITEM_NO_TAGS)) do
        if IsCatch(item) then n = n + 1 end
    end
    return n >= MAX_GROUND_CATCH
end

local function GetMaxCarry(inst)
    return MAX_CARRY + (inst.kingbuff ~= nil and inst.kingbuff.carry or 0)
end

local function CanFish(inst)
    return not inst.components.timer:TimerExists("fish") and CountCarried(inst) < GetMaxCarry(inst)
end

local function StartFishing(inst, pond)
    inst.fishing = nil
    if pond ~= nil then
        if not PondReady(pond) then return false end
        inst.fishing = { pond = pond, guardar = inst.trip ~= nil }
    elseif inst.trip ~= nil and inst.trip.water ~= nil then
        inst:ForceFacePoint(inst.trip.water:Get())
        inst.fishing = { guardar = true }
    end
    inst._tentativas = 0
    return inst.fishing ~= nil
end

local function GetWaitTime(inst)
    local t, cheio = TUNING.MERMFISHER, math.random()
    local pond = inst.fishing ~= nil and inst.fishing.pond or nil
    if pond ~= nil and pond:IsValid() then cheio = pond.components.fishable:GetFishPercent() end
    return Lerp(t.wait_max, t.wait_min, cheio)
end

-- Fisga: decide o que veio e tira um peixe do lago.
local function HookCatch(inst)
    local f = inst.fishing
    if f == nil then return nil end
    if f.pond ~= nil then
        if not PondReady(f.pond) then return nil end
        local fishable = f.pond.components.fishable
        fishable.fishleft = fishable.fishleft - 1
        if fishable.respawntask == nil then fishable:RefreshFish() end
    end
    f.prefab = Catch.Pick(f.pond == nil)
    return f.prefab
end

local function GiveCatch(inst, prefab, guardar)
    local item = SpawnPrefab(prefab)
    if item == nil then return end
    if guardar then
        inst.components.inventory:GiveItem(item, nil, inst:GetPosition())
    else
        inst.components.lootdropper:FlingItem(item)
    end
end

local function CollectCatch(inst)
    local f = inst.fishing
    if f == nil or f.prefab == nil then return end
    inst.fishing = nil
    -- Longe de casa a pesca vai na mão (solta na praia, pularia de volta para a água).
    GiveCatch(inst, f.prefab, f.guardar)
    local rei = inst.kingbuff
    if math.random() < TUNING.MERMFISHER.double + (rei ~= nil and rei.double or 0) then
        GiveCatch(inst, Catch.Pick(f.pond == nil), f.guardar)
    end
    inst.components.timer:StopTimer("fish")
    inst.components.timer:StartTimer("fish", TUNING.MERMFISHER.cooldown * (f.guardar and .5 or 1) * (rei ~= nil and rei.cooldown or 1))
end

local function DropCatch(inst)
    for _, item in ipairs(inst.components.inventory:FindItems(IsCatch)) do
        inst.components.inventory:DropItem(item, true, true)
    end
    inst.trip = nil
end

---------------------------------------------------------------- Rei Merm
local function UpdateKingBuff(inst, comemorar)
    if inst.components.health:IsDead() then return end
    local t, manager = TUNING.MERMFISHER, TheWorld.components.mermkingmanager
    local rei = t.king ~= nil and manager ~= nil and manager:HasKingAnywhere() and t.king or nil
    if rei == inst.kingbuff then return end
    inst.kingbuff = rei

    -- Mantém a mesma proporção de vida ao ganhar ou perder o bônus.
    local vida = inst.components.health:GetPercent()
    inst.components.health:SetMaxHealth(t.health * (rei ~= nil and rei.health or 1))
    inst.components.health:SetPercent(vida)

    if rei ~= nil then
        inst.components.locomotor:SetExternalSpeedMultiplier(inst, "mermking", rei.speed)
    else
        inst.components.locomotor:RemoveExternalSpeedMultiplier(inst, "mermking")
    end

    local escala = rei ~= nil and 1.05 or 1
    inst.Transform:SetScale(escala, escala, escala)

    if comemorar and rei ~= nil and not inst:IsAsleep()
        and not inst.sg:HasAnyStateTag("busy", "fishing", "sleeping")
        and inst.components.combat.target == nil then
        inst.sg:GoToState("kingbuff")
    end
end

---------------------------------------------------------------- Combate: só foge
local RETARGET_NO_TAGS = { "merm", "INLIMBO", "playerghost", "notarget", "companion" }
local RETARGET_TAGS = TUNING.MERMFISHER.shy and { "player", "monster", "character" } or { "monster" }

local function Retarget(inst)
    return FindEntity(inst, 20, function(guy)
        return inst.components.combat:CanTarget(guy)
    end, nil, RETARGET_NO_TAGS, RETARGET_TAGS)
end

local function KeepTarget(inst, target)
    return inst.components.combat:CanTarget(target) and inst:IsNear(target, 25)
end

local DEFENSORES = { merm = true, mermguard = true }
local HELP_DIST, HOUSE_HELP_DIST, MAX_HELPERS = 40, 20, 5
local FISHER_TAGS = { "mermfisher" }
local HOUSE_TAGS = { "structure" }
local HOUSE_NO_TAGS = { "INLIMBO", "burnt" }

local function IsDefender(guy)
    return guy:HasTag("merm") and not guy:HasTag("mermfisher") and not guy.isplayer
end

-- Os merms comuns e guardas revidam (até contra a Wurt, como já fazem entre si);
-- os outros pescadores largam a pesca e fogem.
local function CallForHelp(inst, attacker)
    inst.components.combat:ShareTarget(attacker, HELP_DIST, IsDefender, MAX_HELPERS)

    local x, y, z = inst.Transform:GetWorldPosition()
    for _, casa in ipairs(TheSim:FindEntities(x, y, z, HOUSE_HELP_DIST, HOUSE_TAGS, HOUSE_NO_TAGS)) do
        local spawner = casa.components.childspawner
        if spawner ~= nil and DEFENSORES[spawner.childname] then
            spawner:ReleaseAllChildren(attacker)
        end
    end

    for _, amigo in ipairs(TheSim:FindEntities(x, y, z, HOUSE_HELP_DIST, FISHER_TAGS)) do
        if amigo ~= inst and not amigo.components.health:IsDead()
            and amigo.components.combat:SuggestTarget(attacker)
            and amigo.sg:HasStateTag("fishing") then
            amigo.sg:GoToState("idle")
        end
    end
end

local function OnAttacked(inst, data)
    local attacker = data ~= nil and data.attacker or nil
    if attacker == nil or not attacker:IsValid() or not inst.components.combat:CanTarget(attacker) then return end
    inst.components.combat:SetTarget(attacker)
    -- Golpe perdido de outro merm não vira briga entre eles.
    if attacker.isplayer or not attacker:HasTag("merm") then
        CallForHelp(inst, attacker)
    end
end

---------------------------------------------------------------- Sono (só os sem casa)
local function Ocupado(inst)
    return inst.components.combat.target ~= nil
        or GetHome(inst) ~= nil
        or inst.components.burnable:IsBurning()
        or inst.components.freezable:IsFrozen()
end
local function ShouldSleep(inst) return TheWorld.state.isday and not Ocupado(inst) and not inst.sg:HasStateTag("fishing") end
local function ShouldWake(inst) return not TheWorld.state.isday or Ocupado(inst) end

local function OnTalk(inst) inst.SoundEmitter:PlaySound("dontstarve/creatures/merm/idle") end

local function ResolveChatter(inst, strid, strtbl)
    local falas = STRINGS[strtbl:value()]
    local fala = falas ~= nil and falas[strid:value()] or nil
    return fala ~= nil and fala[ThePlayer ~= nil and ThePlayer:HasTag("mermfluent") and 1 or 2] or nil
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddDynamicShadow()
    inst.entity:AddNetwork()

    MakeCharacterPhysics(inst, 50, .5)
    inst.DynamicShadow:SetSize(1.5, .75)
    inst.Transform:SetFourFaced()

    inst.AnimState:SetBank("pigman")
    inst.AnimState:SetBuild("merm_fisherman_build")
    inst.AnimState:PlayAnimation("idle_loop", true)
    inst.AnimState:Hide("hat")
    inst.AnimState:Hide("ARM_carry_up")

    inst:AddTag("character")
    inst:AddTag("merm")
    inst:AddTag("mermfisher")
    inst:AddTag("wet")
    inst:AddTag("mermguard")   -- só para nunca ser escolhido como candidato a rei

    local talker = inst:AddComponent("talker")
    talker.fontsize = 35
    talker.font = TALKINGFONT
    talker.offset = Vector3(0, -400, 0)
    talker.ontalk = OnTalk
    talker.resolvechatterfn = ResolveChatter
    talker:MakeChatter()

    inst:AddTag("_named")

    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst:RemoveTag("_named")

    local t = TUNING.MERMFISHER

    inst:AddComponent("locomotor")
    inst.components.locomotor.runspeed = TUNING.MERM_RUN_SPEED * t.speed
    inst.components.locomotor.walkspeed = TUNING.MERM_WALK_SPEED * t.speed

    inst:AddComponent("health")
    inst.components.health:SetMaxHealth(t.health)
    if t.regen > 0 then
        inst.components.health:StartRegen(t.regen, 10)
    end

    inst:AddComponent("combat")
    inst.components.combat.hiteffectsymbol = "pig_torso"
    inst.components.combat:SetRetargetFunction(3, Retarget)
    inst.components.combat:SetKeepTargetFunction(KeepTarget)

    inst:AddComponent("eater")
    inst.components.eater:SetDiet({ FOODGROUP.VEGETARIAN }, { FOODGROUP.VEGETARIAN })

    inst:AddComponent("sleeper")
    inst.components.sleeper:SetSleepTest(ShouldSleep)
    inst.components.sleeper:SetWakeTest(ShouldWake)

    inst:AddComponent("lootdropper")
    inst.components.lootdropper:SetLoot({ "pondfish", "froglegs", "kelp" })
    for prefab, chance in pairs(CHANCE_LOOT) do
        inst.components.lootdropper:AddChanceLoot(prefab, chance)
    end

    inst:AddComponent("inventory")
    inst:AddComponent("inspectable")
    inst:AddComponent("knownlocations")
    inst:AddComponent("timer")

    inst:AddComponent("named")
    inst.components.named.possiblenames = STRINGS.MERMNAMES
    inst.components.named:PickNewName()

    MakeMediumBurnableCharacter(inst, "pig_torso")
    MakeMediumFreezableCharacter(inst, "pig_torso")
    MakeHauntablePanic(inst)

    inst.GetHome = GetHome
    inst.GetHomePos = GetHomePos
    inst._evitar = setmetatable({}, { __mode = "k" })
    inst.FindSpot = FindSpot
    inst.TrySpot = TrySpot
    inst.CanFish = CanFish
    inst.CountCarried = CountCarried
    inst.IsCarryFull = function() return CountCarried(inst) >= GetMaxCarry(inst) end
    inst.TooMuchCatch = TooMuchCatch
    inst.StartFishing = StartFishing
    inst.GetWaitTime = GetWaitTime
    inst.HookCatch = HookCatch
    inst.CollectCatch = CollectCatch
    inst.DropCatch = DropCatch

    inst:ListenForEvent("attacked", OnAttacked)

    inst:SetStateGraph("SGmermfisher")
    inst:SetBrain(brain)

    -- Um pequeno atraso sorteado, para não reagirem todos no mesmo instante.
    local function OnKingChanged()
        inst:DoTaskInTime(math.random(), UpdateKingBuff, true)
    end
    inst:ListenForEvent("onmermkingcreated_anywhere", OnKingChanged, TheWorld)
    inst:ListenForEvent("onmermkingdestroyed_anywhere", OnKingChanged, TheWorld)
    inst:DoTaskInTime(0, UpdateKingBuff)

    return inst
end

return Prefab("mermfisher", fn, assets, prefabs)
