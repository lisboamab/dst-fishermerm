local _G = GLOBAL
local STRINGS, TUNING, TECH = _G.STRINGS, _G.TUNING, _G.TECH

PrefabFiles = { "mermfisher", "mermhouse_fisher", "mermfisher_pond" }

Assets =
{
    Asset("ATLAS", "images/mermhouse_fisher.xml"),
    Asset("IMAGE", "images/mermhouse_fisher.tex"),
    Asset("ATLAS", "images/mermfisher_pond.xml"),
    Asset("IMAGE", "images/mermfisher_pond.tex"),
    Asset("ATLAS", "images/mermhouse_fisher_map.xml"),
    Asset("IMAGE", "images/mermhouse_fisher_map.tex"),
}
AddMinimapAtlas("images/mermhouse_fisher_map.xml")

-- Som original. O Island Adventures já carrega o mesmo banco, então não o repetimos.
if not _G.KnownModIndex:IsModEnabledAny("workshop-1467214795") then
    table.insert(Assets, Asset("SOUNDPACKAGE", "sound/dontstarve_DLC002.fev"))
    table.insert(Assets, Asset("SOUND", "sound/dontstarve_shipwreckedSFX.fsb"))
end

---------------------------------------------------------------- Ajustes
TUNING.MERMFISHER = ({
    none  = { health = 150, regen = 0, speed = 1,    double = 0 },   -- como em Shipwrecked
    small = { health = 250, regen = 2, speed = 1.15, double = .05 },
    big   = { health = 400, regen = 5, speed = 1.3,  double = .15 },
})[GetModConfigData("boost") or "small"]
-- Descanso entre uma pesca e outra e espera pelo peixe, em segundos.
local ritmo = ({
    slow     = { 240, 8, 30 },
    normal   = { 150, 6, 24 },
    original = { 60, 4, 20 },
})[GetModConfigData("pace") or "normal"]
TUNING.MERMFISHER.cooldown, TUNING.MERMFISHER.wait_min, TUNING.MERMFISHER.wait_max = ritmo[1], ritmo[2], ritmo[3]
-- Somado ao bônus normal enquanto houver um Rei Merm.
TUNING.MERMFISHER.king = GetModConfigData("king") ~= false
    and { health = 1.5, speed = 1.1, cooldown = .7, double = .1, carry = 1 } or nil
TUNING.MERMFISHER.shy = GetModConfigData("shy") ~= false

---------------------------------------------------------------- Textos
local tradutor = _G.rawget(_G, "LanguageTranslator")
local lang = GetModConfigData("language", true)
if lang == nil or lang == "auto" then lang = tradutor ~= nil and tradutor.defaultlang or "en" end
local pt = lang == "pt" or lang == "br"
local zh = lang == "zh" or lang == "zhr" or lang == "zht" or lang == "ch"
local function T(en, br, cn) return zh and cn or pt and br or en end

STRINGS.NAMES.MERMFISHER = T("Fishermerm", "Fishermerm", "渔夫鱼人")
STRINGS.NAMES.MERMHOUSE_FISHER = T("Fishermerm's Hut", "Casa do Fishermerm", "渔夫鱼人小屋")
STRINGS.NAMES.MERMFISHER_POND = T("Dug Pond", "Lago Cavado", "人工池塘")
STRINGS.RECIPE_DESC.MERMHOUSE_FISHER = T("Home for two quiet anglers.", "Lar de dois pescadores tranquilos.", "两位安静渔夫的家。")
STRINGS.RECIPE_DESC.MERMFISHER_POND = T("A fishing hole. Freezes in winter.", "Um lugar para pescar. Congela no inverno.", "钓鱼的好地方。冬天会结冰。")

local function Falar(quem, prefab, texto)
    local tabela = STRINGS.CHARACTERS[quem]
    if tabela ~= nil and tabela.DESCRIBE ~= nil then tabela.DESCRIBE[prefab] = texto end
end
Falar("GENERIC", "MERMFISHER", T("It only cares about the fish.", "Esse só quer saber dos peixes.", "它眼里只有鱼。"))
Falar("GENERIC", "MERMHOUSE_FISHER", T("I can smell the bait from here.", "Dá para sentir o cheiro da isca daqui.", "在这儿就能闻到鱼饵味。"))
Falar("GENERIC", "MERMFISHER_POND", T("Somebody dug that by hand.", "Alguém cavou isso à mão.", "有人亲手挖了这个。"))
Falar("WURT", "MERMFISHER", T("Best fish-catcher, florp!", "Melhor pescador, florp!", "最会抓鱼的，浮浪噗！"))
Falar("WURT", "MERMHOUSE_FISHER", T("Made home for fisher friends!", "Fiz casa para amigos pescadores!", "给渔夫朋友盖了家！"))
Falar("WURT", "MERMFISHER_POND", T("Splishy hole, florp.", "Buraco de água, florp.", "水汪汪的坑，浮浪噗。"))

-- {o que a Wurt entende, o que os outros ouvem}
STRINGS.MERMFISHER_TALK_FISH =
{
    { T("Shh. Fish listening.", "Shh. Peixe tá ouvindo.", "嘘。鱼在听。"), "Shlup. Glub blorp." },
    { T("Big one today!", "Hoje vem um grandão!", "今天有大鱼！"), "Blorgu flup!" },
    { T("Water smell good.", "Água tá cheirosa.", "水好好闻。"), "Flish glurba." },
}
STRINGS.MERMFISHER_TALK_SEA =
{
    { T("Go to big water!", "Vou pra água grande!", "去大水那边！"), "Glurba GLOSH!" },
    { T("Sea have fish too.", "Mar também tem peixe.", "海里也有鱼。"), "Glosh blup flish." },
}
STRINGS.MERMFISHER_TALK_HOME =
{
    { T("Bring catch home.", "Levando pesca pra casa.", "把鱼带回家。"), "Flish glub hurp." },
    { T("Sleepy. Go home.", "Soninho. Vou pra casa.", "困了。回家。"), "Blurb hurp." },
}
STRINGS.MERMFISHER_TALK_KING =
{
    { T("King here! Fish for King!", "Tem Rei! Pescar pro Rei!", "有国王了！为国王抓鱼！"), "GLORB! Flish GLORB!" },
    { T("Feel strong, florp!", "Tô forte, florp!", "感觉好强壮，浮浪噗！"), "Blup GRUMP, florp!" },
}
STRINGS.MERMFISHER_TALK_FLEE =
{
    { T("No hurt! Only fish!", "Não machuca! Só pesco!", "别打！只抓鱼！"), "GLAP! Flish glup!" },
    { T("Go away, scary!", "Sai, assustador!", "走开，好可怕！"), "SHLORP GLAP!" },
}

---------------------------------------------------------------- Ação e receitas
local FISH = _G.Action({})
FISH.id = "MERMFISHER_FISH"
FISH.str = T("Fish", "Pescar", "钓鱼")
FISH.fn = function(act)
    return act.doer ~= nil and act.doer.StartFishing ~= nil and act.doer:StartFishing(act.target)
end
AddAction(FISH)

local Ing = _G.Ingredient
AddCharacterRecipe("mermhouse_fisher",
    { Ing("boards", 6), Ing("cutreeds", 6), Ing("pondfish", 3), Ing("tentaclespots", 1) }, TECH.SCIENCE_TWO,
    { builder_tag = "merm_builder", placer = "mermhouse_fisher_placer",
      atlas = "images/mermhouse_fisher.xml", image = "mermhouse_fisher.tex" })
AddCharacterRecipe("mermfisher_pond",
    { Ing("ice", 20), Ing("cutreeds", 8), Ing("pondfish", 4) }, TECH.SCIENCE_TWO,
    { builder_tag = "merm_builder", placer = "mermfisher_pond_placer", min_spacing = 4,
      atlas = "images/mermfisher_pond.xml", image = "mermfisher_pond.tex" })
