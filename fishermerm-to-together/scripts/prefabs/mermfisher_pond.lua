-- Lago construído: usa o visual do lago comum, sem sapos nem mosquitos.
local assets =
{
    Asset("ANIM", "anim/marsh_tile.zip"),
}

local prefabs = { "marsh_plant", "pondfish", "collapse_small" }

local PLANTAS = 3

local function ShowPlants(inst, mostrar)
    if mostrar and inst.plantas == nil then
        inst.plantas = {}
        for i = 1, PLANTAS do
            local ang = (i + (inst.giro or 0)) * TWOPI / PLANTAS
            local planta = SpawnPrefab("marsh_plant")
            planta.persists = false
            planta.entity:SetParent(inst.entity)
            planta.Transform:SetPosition(math.cos(ang) * 2, 0, math.sin(ang) * 2)
            table.insert(inst.plantas, planta)
        end
    elseif not mostrar and inst.plantas ~= nil then
        for _, planta in ipairs(inst.plantas) do planta:Remove() end
        inst.plantas = nil
    end
end

local function SetFrozen(inst, congelado)
    if inst.frozen == congelado then return end
    local mudou = inst.frozen ~= nil
    inst.frozen = congelado
    ShowPlants(inst, not congelado)
    inst.components.watersource.available = not congelado
    if congelado then
        inst.components.fishable:Freeze()
        inst.AnimState:PlayAnimation("frozen")
        if mudou then inst.SoundEmitter:PlaySound("dontstarve/winter/pondfreeze") end
        -- Gelo firme: dá para andar por cima.
        inst.Physics:SetCollisionGroup(COLLISION.LAND_OCEAN_LIMITS)
        inst.Physics:SetCollisionMask(COLLISION.WORLD, COLLISION.ITEMS)
    else
        inst.components.fishable:Unfreeze()
        inst.AnimState:PlayAnimation("idle", true)
        inst.Physics:SetCollisionGroup(COLLISION.OBSTACLES)
        inst.Physics:SetCollisionMask(COLLISION.ITEMS, COLLISION.CHARACTERS, COLLISION.GIANTS)
    end
end

local function OnSnowLevel(inst, neve) SetFrozen(inst, neve > .02) end

local function OnDug(inst)
    inst.components.lootdropper:DropLoot()
    SpawnPrefab("collapse_small").Transform:SetPosition(inst.Transform:GetWorldPosition())
    inst:Remove()
end

local function OnBuilt(inst)
    inst.SoundEmitter:PlaySound("turnoftides/common/together/water/splash/small")
end

local function OnSave(inst, data) data.giro = inst.giro end
local function OnLoad(inst, data) inst.giro = data ~= nil and data.giro or inst.giro end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddMiniMapEntity()
    inst.entity:AddNetwork()

    MakePondPhysics(inst, 1.95)

    inst.AnimState:SetBank("marsh_tile")
    inst.AnimState:SetBuild("marsh_tile")
    inst.AnimState:PlayAnimation("idle", true)
    inst.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
    inst.AnimState:SetLayer(LAYER_BACKGROUND)
    inst.AnimState:SetSortOrder(3)

    inst.MiniMapEntity:SetIcon("pond.png")

    inst:AddTag("watersource")
    inst:AddTag("pond")
    inst:AddTag("antlion_sinkhole_blocker")
    inst:AddTag("birdblocker")
    inst.no_wet_prefix = true
    inst:SetDeploySmartRadius(2)

    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst.giro = math.random()

    inst:AddComponent("inspectable")
    inst:AddComponent("lootdropper")
    inst:AddComponent("watersource")

    inst:AddComponent("fishable")
    inst.components.fishable:SetRespawnTime(TUNING.FISH_RESPAWN_TIME)
    inst.components.fishable:AddFish("pondfish")

    -- Uma pá desfaz o lago.
    inst:AddComponent("workable")
    inst.components.workable:SetWorkAction(ACTIONS.DIG)
    inst.components.workable:SetWorkLeft(4)
    inst.components.workable:SetOnFinishCallback(OnDug)

    inst:AddComponent("hauntable")
    inst.components.hauntable:SetHauntValue(TUNING.HAUNT_TINY)

    inst:ListenForEvent("onbuilt", OnBuilt)
    inst:WatchWorldState("snowlevel", OnSnowLevel)
    inst:DoTaskInTime(0, function() OnSnowLevel(inst, TheWorld.state.snowlevel) end)

    inst.OnSave = OnSave
    inst.OnLoad = OnLoad

    return inst
end

return Prefab("mermfisher_pond", fn, assets, prefabs),
    MakePlacer("mermfisher_pond_placer", "marsh_tile", "marsh_tile", "idle", true)
