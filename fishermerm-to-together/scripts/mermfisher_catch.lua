-- O que um Fishermerm pode fisgar. Quase sempre algo comum no lugar e na estação;
-- qualquer outro peixe do jogo ainda pode vir, mas é raro.
local fishdefs = require("prefabs/oceanfishdef")

local CHANCE_TRALHA = .3
local CHANCE_RARO = .03       -- peixe de outra região ou estação
local CHANCE_MAR_NO_LAGO = .07 -- peixe comum da costa, pescado num lago

local Catch = { fish = {}, all = {} }

local peixes = { "pondfish", "pondeel", "wobster_sheller_land" }
for prefab in pairs(fishdefs.fish) do
    table.insert(peixes, prefab.."_inv")   -- "_inv" é o peixe já fora d'água
end
for _, prefab in ipairs(peixes) do
    Catch.fish[prefab], Catch.all[prefab] = true, true
end

local tralha =
{
    kelp = 40,
    bullkelp_root = 14,      -- pé de alga, pode ser replantado
    driftwood_log = 14,
    messagebottleempty = 12,
    cutreeds = 10,
    boneshard = 6,
    messagebottle = 4,
    tentaclespots = 3,       -- cerca de 1% de tudo que se pesca
}
for prefab in pairs(tralha) do Catch.all[prefab] = true end

-- Os cardumes que o próprio jogo põe na costa nesta estação, com os pesos dele.
local function PeixesDaCosta()
    local pesos = {}
    local estacao = fishdefs.school[TheWorld.state.season] or fishdefs.school[SEASONS.AUTUMN]
    for prefab, peso in pairs(estacao[WORLD_TILES.OCEAN_COASTAL]) do
        pesos[prefab.."_inv"] = peso
    end
    pesos.wobster_sheller_land = .25
    return pesos
end

local function PeixesDoLago()
    return TheWorld:HasTag("cave") and { pondeel = 9, pondfish = 1 } or { pondfish = 1 }
end

function Catch.Pick(nomar)
    if math.random() < CHANCE_TRALHA then
        return weighted_random_choice(tralha)
    end
    local dado = math.random()
    if dado < CHANCE_RARO then
        local locais = nomar and PeixesDaCosta() or PeixesDoLago()
        local raros = {}
        for _, prefab in ipairs(peixes) do
            if locais[prefab] == nil then table.insert(raros, prefab) end
        end
        return raros[math.random(#raros)]
    end
    if nomar or dado < CHANCE_RARO + CHANCE_MAR_NO_LAGO then
        return weighted_random_choice(PeixesDaCosta())
    end
    return weighted_random_choice(PeixesDoLago())
end

return Catch
