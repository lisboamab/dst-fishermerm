local ARTE = "merm_fisherman_house"

local assets =
{
    Asset("ANIM", "anim/"..ARTE..".zip"),
}

local prefabs = { "mermfisher", "collapse_big", "boards", "rocks", "pondfish" }

local MORADORES = 2

local function IsBurnt(inst) return inst:HasTag("burnt") end

local function ReleaseAll(inst, alvo)
    if inst.components.childspawner ~= nil and not IsBurnt(inst) then
        inst.components.childspawner:ReleaseAllChildren(alvo)
    end
end

-- De dia sai só um; no resto do tempo, todos. Vale também no inverno, para irem ao mar.
local function UpdateSpawning(inst)
    local spawner = inst.components.childspawner
    if spawner == nil or IsBurnt(inst) then return end
    if TheWorld.state.isday and spawner:CountChildrenOutside() >= 1 then
        spawner:StopSpawning()
    else
        spawner:StartSpawning()
    end
end

local function OnDoor(inst)
    if IsBurnt(inst) then return end
    inst.SoundEmitter:PlaySound("dontstarve/common/pighouse_door")
    -- Espera o childspawner terminar de contar quem entrou ou saiu.
    inst:DoTaskInTime(0, UpdateSpawning)
end

local function OnIsDay(inst, isday)
    if not isday then ReleaseAll(inst) end
    UpdateSpawning(inst)
end

local function OnHit(inst, worker)
    if IsBurnt(inst) then return end
    ReleaseAll(inst, worker)
    inst.AnimState:PlayAnimation("hit")
    inst.AnimState:PushAnimation("idle")
end

local function OnHammered(inst)
    if inst.components.burnable ~= nil and inst.components.burnable:IsBurning() then
        inst.components.burnable:Extinguish()
    end
    inst:RemoveComponent("childspawner")
    inst.components.lootdropper:DropLoot()
    local fx = SpawnPrefab("collapse_big")
    fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
    fx:SetMaterial("wood")
    inst:Remove()
end

local function OnBuilt(inst)
    inst.SoundEmitter:PlaySound("dontstarve/characters/wurt/merm/hut/place")
    inst.AnimState:PlayAnimation("hit")
    inst.AnimState:PushAnimation("idle")
end

local function OnSave(inst, data)
    data.burnt = IsBurnt(inst) or inst.components.burnable ~= nil and inst.components.burnable:IsBurning() or nil
end

local function OnLoad(inst, data)
    if data ~= nil and data.burnt then inst.components.burnable.onburnt(inst) end
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddMiniMapEntity()
    inst.entity:AddNetwork()

    MakeObstaclePhysics(inst, 1)

    inst.MiniMapEntity:SetIcon("mermhouse_fisher_map.tex")

    inst.AnimState:SetBank(ARTE)
    inst.AnimState:SetBuild(ARTE)
    inst.AnimState:PlayAnimation("idle")

    inst:AddTag("structure")

    MakeSnowCoveredPristine(inst)

    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst:AddComponent("inspectable")
    inst:AddComponent("lootdropper")
    -- Sem loot fixo: com receita, o martelo já devolve metade do material.

    inst:AddComponent("workable")
    inst.components.workable:SetWorkAction(ACTIONS.HAMMER)
    inst.components.workable:SetWorkLeft(2)
    inst.components.workable:SetOnWorkCallback(OnHit)
    inst.components.workable:SetOnFinishCallback(OnHammered)

    local spawner = inst:AddComponent("childspawner")
    spawner.childname = "mermfisher"
    spawner:SetSpawnedFn(OnDoor)
    spawner:SetGoHomeFn(OnDoor)
    spawner:SetRegenPeriod(TUNING.TOTAL_DAY_TIME * 4)
    spawner:SetSpawnPeriod(10)
    spawner:SetMaxChildren(MORADORES)

    MakeMediumBurnable(inst, nil, nil, true)
    MakeLargePropagator(inst)
    MakeSnowCovered(inst)
    MakeHauntableWork(inst)

    inst:ListenForEvent("onignite", function() ReleaseAll(inst) end)
    inst:ListenForEvent("burntup", function() inst.AnimState:PlayAnimation("burnt") end)
    inst:ListenForEvent("onbuilt", OnBuilt)
    inst:WatchWorldState("isday", OnIsDay)
    inst:DoTaskInTime(0, UpdateSpawning)

    inst.OnSave = OnSave
    inst.OnLoad = OnLoad

    return inst
end

return Prefab("mermhouse_fisher", fn, assets, prefabs),
    MakePlacer("mermhouse_fisher_placer", ARTE, ARTE, "idle")
