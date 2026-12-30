local pt = locale == "pt" or locale == "br"
local zh = locale == "zh" or locale == "zhr" or locale == "zht" or locale == "ch"
local function T(en, br, cn) return zh and cn or pt and br or en end

-- No Mod Uploader ("locale" não existe) o nome fica só em inglês: ele quebra outras letras.
name = zh and "Fishermerm to Together (沃特的渔夫鱼人)" or "Fishermerm to Together (Wurt)"
version = "1.4.0"
author = "lisboamab"
description = T(
[[Wurt can build the Shipwrecked Fishermerm's hut and a pond (her own crafting tab, Alchemy Engine).

- Two peaceful fishers per hut. They fish on their own and leave the catch near home.
- They fish in whatever water is closest to the hut, pond or sea, and bring home what they catch far away. The pond freezes in winter.
- Common local fish, kelp, driftwood, bottles and more. Rare fish are rare.
- Hit one and nearby merms fight back, even against Wurt.
- A living Merm King makes them tougher, faster and better at fishing.

Fishing pace and bonuses can be changed in the options.]],
[[A Wurt pode construir a casa do Fishermerm de Shipwrecked e um lago (na aba dela, com a Máquina de Alquimia).

- Dois pescadores pacíficos por casa. Pescam sozinhos e deixam a pesca perto de casa.
- Pescam na água mais próxima da casa, lago ou mar, e trazem o que pescam longe. O lago congela no inverno.
- Peixes comuns do lugar, algas, madeira, garrafas e mais. Peixes raros são raros.
- Bata em um deles e os merms próximos revidam, até contra a Wurt.
- Um Rei Merm vivo os deixa mais fortes, rápidos e melhores de pesca.

Ritmo de pesca e bônus mudam nas opções. Detalhes em DESCRICAO.md, na pasta do mod.]],
[[沃特可以建造渔夫鱼人小屋和池塘（在她的专属制作栏，需要炼金引擎）。

- 每座小屋住两位和平的渔夫。它们会自己钓鱼，并把收获留在家附近。
- 它们会去离小屋最近的水域钓鱼，池塘或大海都行，并把远处的收获带回家。池塘冬天会结冰。
- 能钓到当地常见的鱼、海带、浮木、瓶子等。稀有鱼很少见。
- 攻击渔夫，附近的鱼人会反击，沃特也不例外。
- 有鱼人之王时，它们更强壮、更快，也更会钓鱼。

钓鱼频率和加成可在选项中调整。详细说明见模组文件夹中的 DESCRIPTION_ZH.md。]])

forumthread = ""
api_version = 10
dst_compatible = true
dont_starve_compatible = false
reign_of_giants_compatible = false
shipwrecked_compatible = false
client_only_mod = false
all_clients_require_mod = true
icon_atlas = "modicon.xml"
icon = "modicon.tex"
server_filter_tags = { "fishermerm", "wurt", "merm" }

local function op(texto, valor) return { description = texto, data = valor } end
configuration_options =
{
    { name = "boost", label = T("Fishermerm boost", "Bônus dos Fishermerms", "渔夫鱼人加成"), default = "small",
      hover = T("Health, speed and chance of a double catch", "Vida, velocidade e chance de pesca dupla", "生命、速度和双倍收获几率"),
      options = { op(T("None (original)", "Nenhum (original)", "无（原版）"), "none"), op(T("Small", "Pequeno", "小"), "small"), op(T("Big", "Grande", "大"), "big") } },
    { name = "king", label = T("Merm King bonus", "Bônus do Rei Merm", "鱼人之王加成"), default = true,
      hover = T("With a king: +50% health, +10% speed, 30% less rest, +10% double catch, carries 4", "Com um rei: +50% de vida, +10% de velocidade, 30% menos descanso, +10% de pesca dupla, carrega 4", "有国王时：生命+50%，速度+10%，休息时间-30%，双倍收获+10%，可携带4件"),
      options = { op(T("On", "Ligado", "开启"), true), op(T("Off", "Desligado", "关闭"), false) } },
    { name = "pace", label = T("Fishing pace", "Ritmo de pesca", "钓鱼频率"), default = "normal",
      hover = T("Rest between catches", "Descanso entre uma pesca e outra", "两次钓鱼之间的休息时间"),
      options = { op(T("Slow", "Lento", "慢"), "slow"), op(T("Normal", "Normal", "普通"), "normal"), op(T("Fast (original)", "Rápido (original)", "快（原版）"), "original") } },
    { name = "shy", label = T("Afraid of other players", "Medo de outros jogadores", "害怕其他玩家"), default = true,
      hover = T("In Shipwrecked they run from anyone who is not a merm", "Em Shipwrecked eles fogem de quem não é merm", "在海难中，它们会躲避所有非鱼人角色"),
      options = { op(T("Yes (original)", "Sim (original)", "是（原版）"), true), op(T("Only if attacked", "Só se atacados", "仅在被攻击时"), false) } },
    { name = "language", label = T("Language", "Idioma", "语言"), default = "auto",
      options = { op("Auto", "auto"), op("English", "en"), op("Português", "pt"), op("简体中文", "zh") } },
}
