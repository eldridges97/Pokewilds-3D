extends RefCounted

# Rare legendaries roaming their home biomes. Each one has a small chance per
# step to appear nearby (as a visible wild Pokemon) while you are in one of its
# biomes and its conditions hold; once caught it never returns.
# Creature Game: extended from 8 to the full set of legendaries and mythicals,
# with weather, time of day and season conditions.

const HABITATS := {
    # Original PokeWilds set (no extra conditions).
    "articuno":"SNOW", "moltres":"VOLCANO", "zapdos":"OASIS",
    "entei":"MOUNTAIN", "suicune":"SNOW", "raikou":"OASIS",
    "arceus":"ANYWHERE", "celebi":"DEEP_FOREST",
    # Creature Game: Mew's islet (legend_faraway); also the deep-forest Mew.
    "mew":["DEEP_FOREST"],
    # Creature Game additions.
    "lugia":["BEACH"], "ho_oh":["MOUNTAIN"],
    "latias":["RIVER", "WOODED_LAKE"], "latios":["RIVER", "WOODED_LAKE"],
    "kyogre":["BEACH"], "groudon":["DESERT", "VOLCANO"], "rayquaza":["MOUNTAIN"],
    "jirachi":["OASIS"], "deoxys_normal":["RUINS"],
    "uxie":["WOODED_LAKE"], "mesprit":["WOODED_LAKE"], "azelf":["WOODED_LAKE"],
    "dialga":["RUINS"], "palkia":["BEACH"], "giratina":["GRAVEYARD"],
    "heatran":["VOLCANO"], "cresselia":["FOREST"], "darkrai":["GRAVEYARD"],
    "phione":["BEACH"], "manaphy":["BEACH"], "shaymin":["FOREST"],
    "victini":["SAVANNA"],
    "cobalion":["MOUNTAIN"], "terrakion":["DESERT"], "virizion":["FOREST"],
    "tornadus":["SAVANNA"], "thundurus":["FOREST"], "landorus":["SAVANNA"],
    "reshiram":["DESERT"], "zekrom":["RUINS"], "kyurem":["SNOW"],
    "keldeo":["RIVER"], "meloetta":["OASIS"], "genesect":["RUINS"],
    "xerneas":["DEEP_FOREST"], "yveltal":["GRAVEYARD"], "zygarde":["DEEP_FOREST"],
    "diancie":["MOUNTAIN"], "hoopa":["DESERT"], "volcanion":["VOLCANO"],
    "tapu_koko":["BEACH"], "tapu_lele":["OASIS"], "tapu_bulu":["SAVANNA"], "tapu_fini":["BEACH"],
    "cosmog":["RUINS"], "solgaleo":["MOUNTAIN"], "lunala":["MOUNTAIN"], "necrozma":["RUINS"],
    "magearna":["RUINS"], "marshadow":["GRAVEYARD"], "zeraora":["SAVANNA"], "meltan":["RUINS"],
    "zacian":["DEEP_FOREST"], "zamazenta":["DEEP_FOREST"], "eternatus":["VOLCANO"],
    "kubfu":["MOUNTAIN"], "zarude":["DEEP_FOREST"],
    "glastrier":["SNOW"], "spectrier":["GRAVEYARD"], "calyrex":["SNOW"],
    "enamorus":["FOREST"],
    "wo_chien":["FOREST"], "chien_pao":["SNOW"], "ting_lu":["DESERT"], "chi_yu":["VOLCANO"],
    "koraidon":["DESERT"], "miraidon":["RUINS"],
    "ogerpon":["MOUNTAIN"], "terapagos":["OASIS"],
    "okidogi":["MOUNTAIN"], "munkidori":["FOREST"], "fezandipiti":["FOREST"], "pecharunt":["GRAVEYARD"]}

## Extra conditions. "weather": any of these (at some strength); "time": "day"
## or "night"; "season": any of these.
const CONDITIONS := {
    "lugia": {"weather": ["storm"], "time": "night"},
    "ho_oh": {"weather": ["clear"], "time": "day"},
    "latias": {"time": "day"}, "latios": {"time": "night"},
    "kyogre": {"weather": ["rain", "storm"]},
    "groudon": {"weather": ["clear"], "time": "day", "season": ["summer"]},
    "rayquaza": {"weather": ["storm"]},
    "jirachi": {"weather": ["clear"], "time": "night"},
    "deoxys_normal": {"time": "night"},
    "uxie": {"season": ["winter"]}, "mesprit": {"season": ["spring"]}, "azelf": {"season": ["autumn"]},
    "dialga": {"time": "day"}, "palkia": {"time": "night", "weather": ["clear"]},
    "giratina": {"time": "night", "weather": ["fog"]},
    "cresselia": {"time": "night", "weather": ["clear"]}, "darkrai": {"time": "night"},
    "phione": {"weather": ["rain"]}, "manaphy": {"weather": ["rain", "storm"]},
    "shaymin": {"time": "day", "season": ["spring"]},
    "victini": {"time": "day", "season": ["summer"]},
    "tornadus": {"weather": ["storm", "sandstorm"]}, "thundurus": {"weather": ["storm"]},
    "landorus": {"weather": ["clear"], "time": "day"},
    "reshiram": {"time": "day", "weather": ["clear"]}, "zekrom": {"weather": ["storm"]},
    "kyurem": {"weather": ["blizzard"]},
    "keldeo": {"weather": ["rain"]}, "meloetta": {"time": "day"},
    "xerneas": {"time": "day", "season": ["spring", "summer"]},
    "yveltal": {"time": "night", "season": ["autumn", "winter"]},
    "zygarde": {"weather": ["fog"]},
    "hoopa": {"time": "night"}, "volcanion": {"weather": ["rain"]},
    "tapu_koko": {"weather": ["storm"]}, "tapu_lele": {"weather": ["fog"]},
    "tapu_bulu": {"weather": ["clear"], "time": "day"}, "tapu_fini": {"weather": ["fog", "rain"]},
    "cosmog": {"time": "night", "weather": ["clear"]},
    "solgaleo": {"time": "day", "weather": ["clear"]}, "lunala": {"time": "night", "weather": ["clear"]},
    "necrozma": {"time": "night"}, "marshadow": {"time": "night"},
    "zeraora": {"weather": ["storm"]},
    "zacian": {"weather": ["fog"]}, "zamazenta": {"weather": ["fog"]},
    "eternatus": {"time": "night"},
    "glastrier": {"weather": ["snow", "blizzard"]}, "spectrier": {"time": "night"},
    "calyrex": {"weather": ["snow", "blizzard"], "season": ["winter"]},
    "enamorus": {"season": ["spring"]},
    "wo_chien": {"season": ["autumn"]}, "chien_pao": {"weather": ["snow", "blizzard"]},
    "ting_lu": {"weather": ["sandstorm"]}, "chi_yu": {"time": "night"},
    "koraidon": {"time": "day", "season": ["summer"]}, "miraidon": {"weather": ["storm"]},
    "ogerpon": {"season": ["autumn"]}, "terapagos": {"time": "night", "weather": ["clear"]},
    "okidogi": {"time": "night"}, "munkidori": {"time": "night"},
    "fezandipiti": {"time": "day"}, "pecharunt": {"time": "night", "weather": ["fog"]}}

## Younger or smaller ones appear at a lower level.
const LEVELS := {"phione": 40, "manaphy": 50, "cosmog": 25, "meltan": 30, "kubfu": 35}

const DEFAULT_LEVEL := 70

static func odds(species: String) -> int:
    if species == "arceus": return 10000
    # The original eight keep their odds; the newer ones need their conditions
    # too, so they are a little more likely once those line up.
    return 12500 if HABITATS[species] is String else 9000

static func level(species: String) -> int:
    return int(LEVELS.get(species, DEFAULT_LEVEL))

static func biomes(species: String) -> Array:
    var value = HABITATS.get(species, [])
    return [value] if value is String else value

static func home_biome(species: String) -> String:
    var list := biomes(species)
    return "ANYWHERE" if list.is_empty() else String(list[0])

