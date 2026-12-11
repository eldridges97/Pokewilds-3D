class_name SourceRouteData
extends RefCounted

# PokeWilds 0.8.11 Route.java, with approved forest Cleffa/Igglybuff/Sunkern
# and mountain Mawile additions (.102). Existing day/night restrictions apply.
# Ordering and duplicate
# entries are intentional: the Java game samples uniformly by list index, so
# duplicates are encounter weights.
const ALLOWED_POKEMON := {
    "mountain1": ["rhydon", "rhyhorn", "onix", "machop", "machoke", "cubone", "phanpy", "skarmory", "whismur", "makuhita", "duraludon", "mawile"],
    "mountain1_water1": ["magikarp", "poliwag", "goldeen"],
    "deep_forest": ["zubat", "golbat", "houndour", "murkrow", "nidorina", "nidorino", "scyther", "pinsir", "growlithe", "vulpix", "breloom", "sableye", "ralts", "gastly", "volbeat", "noibat"],
    "forest1": ["oddish", "gloom", "pidgey", "spearow", "taillow", "hoppip", "bulbasaur", "charmander", "chikorita", "paras", "pikachu", "weedle", "caterpie", "spinarak", "ledyba", "hoothoot", "shroomish", "combee", "cleffa", "igglybuff", "sunkern"],
    "savanna1": [
        "ponyta", "miltank",
        "drowzee", "oddish", "chikorita", "bulbasaur", "hoppip", "pidgey", "taillow", "charmander", "cyndaquil", "mareep", "ekans", "doduo", "sentret", "rattata", "yanma", "poochyena", "eevee", "cutiefly", "shinx",
        "drowzee", "oddish", "chikorita", "bulbasaur", "hoppip", "pidgey", "taillow", "charmander", "cyndaquil", "mareep", "ekans", "doduo", "sentret", "rattata", "yanma", "poochyena", "eevee", "cutiefly", "shinx"
    ],
    "savanna2": ["ponyta", "miltank", "tauros", "drowzee", "spearow", "girafarig", "aipom", "doduo", "sentret", "rattata", "yanma", "eevee", "shinx", "chansey", "scyther", "pinsir", "rhyhorn", "nidoran_m", "nidoran_f", "kangaskhan", "phanpy", "natu", "mankey", "mareep", "plusle", "minun"],
    "beach1": ["squirtle", "krabby", "totodile", "shellder", "wooper", "staryu", "marill", "slowpoke", "psyduck", "wingull", "corphish"],
    "beach2": ["squirtle", "krabby", "totodile", "shellder", "wooper", "staryu", "marill", "slowpoke", "psyduck", "corphish", "octillery", "araichu", "aexeggutor", "sandygast", "pikipek"],
    "beach2_rocks": ["corsola", "corsola", "corsola", "corsola", "squirtle", "krabby", "totodile", "shellder", "staryu", "corphish"],
    "beach2_plateau": ["corsola", "corsola", "corsola", "corsola", "squirtle", "krabby", "totodile", "shellder", "staryu", "corphish", "wingull"],
    "beach2_water": [
        "staryu", "squirtle", "mantine", "totodile", "tentacool", "magikarp",
        "staryu", "squirtle", "mantine", "totodile", "tentacool", "magikarp",
        "staryu", "squirtle", "mantine", "totodile", "tentacool", "magikarp",
        "lapras", "araichu"
    ],
    "desert1": ["kangaskhan", "cubone", "numel", "camerupt", "drapion"],
    # Creature Game: small offshore islets (island_features.gd). The first
    # names of each list are found nowhere else.
    "sandbar1": ["crabrawler", "crabrawler", "oricorio", "squawkabilly", "flamigo", "wingull", "pyukumuku", "clobbopus", "mareanie"],
    "islet_peak1": ["rockruff", "rockruff", "minior", "aerodactyl", "hawlucha", "rufflet", "vullaby", "bombirdier"],
    "islet_volcano1": ["turtonator", "salandit", "sizzlipede", "salandit", "larvesta", "torkoal", "heatmor", "charcadet"],
    "iceberg1": ["bergmite", "eiscue", "cubchoo", "bergmite", "spheal", "cetoddle", "delibird", "swinub"],
    "legend_faraway": ["tropius", "exeggcute", "aipom", "smoochum"],
    "legend_spear": ["bronzor", "chingling", "solrock", "lunatone"],
    "legend_distortion": ["misdreavus", "duskull", "sableye", "gastly"],
    "legend_origin": ["clefairy", "togepi", "chingling"],
    "legend_sky": ["swablu", "bagon", "noibat", "rufflet"],
    "legend_abyss": ["wailmer", "relicanth", "clamperl", "chinchou"],
    "legend_magma": ["numel", "slugma", "magby", "torkoal"],
    "legend_frost": ["snorunt", "sneasel", "swinub", "vanillite"],
    "legend_storm": ["elekid", "shinx", "blitzle", "joltik"],
    "legend_ember": ["ponyta", "growlithe", "vulpix", "litleo"],
    "legend_bell": ["natu", "hoothoot", "vulpix", "chingling"],
    "legend_whirl": ["tentacool", "mantyke", "wingull", "staryu"],
    "legend_lunar": ["clefairy", "munna", "drowzee", "lunatone"],
    "legend_nightmare": ["gastly", "drowzee", "murkrow", "duskull"],
    "legend_triangle": ["lunatone", "solrock", "elgyem", "clefairy"],
    "fairy_forest1": ["spritzee", "swirlix", "morelull", "hatenna", "fidough", "snubbull", "cutiefly", "ralts", "comfey", "togepi", "marill", "impidimp", "milcery", "shroomish"],
    "cave_rock1": ["zubat", "zubat", "zubat", "geodude", "geodude", "geodude", "diglett", "machop", "makuhita", "whismur", "aron", "woobat", "drilbur", "onix", "nosepass", "noibat"],
    "cave_deep1": ["sableye", "sableye", "mawile", "mawile", "carbink", "bronzor", "larvitar", "gible", "golbat", "onix", "aron", "nosepass"],
    "cave_sea1": ["zubat", "zubat", "krabby", "krabby", "shellos", "binacle", "spheal", "seel", "slowpoke", "corphish", "dwebble", "wingull", "golbat", "shuckle", "tentacool", "shellder", "staryu", "chinchou", "clamperl"],
    "mushroom_forest1": ["shroomish", "shroomish", "paras", "paras", "foongus", "foongus", "morelull", "morelull", "toedscool", "breloom", "phantump", "grubbin"],
    "bamboo_grove1": ["pancham", "pancham", "pancham", "bellsprout", "bellsprout", "scyther", "treecko", "nincada", "tropius", "oddish", "chikorita", "hoothoot"],
    "ash_field1": ["numel", "numel", "slugma", "slugma", "torkoal", "trubbish", "grimer", "koffing", "larvesta", "salandit", "sizzlipede", "rolycoly", "charcadet", "houndour", "magby"],
    "alpine1": ["swablu", "swablu", "skiddo", "skiddo", "mareep", "flabebe_red", "snover", "stantler", "deerling", "hoppip", "bergmite", "cubchoo", "rufflet", "natu"],
    "blossom1": ["cherubi", "cherubi", "combee", "flabebe_red", "cottonee", "petilil", "spritzee", "swirlix", "skitty", "togepi", "budew", "deerling", "hoppip", "comfey"],
    "salt_flat1": ["nacli", "nacli", "nacli", "sandile", "trapinch", "helioptile", "wattrel", "hippopotas", "sandshrew", "baltoy", "silicobra", "drilbur"],
    "glacier1": ["snorunt", "snorunt", "bergmite", "bergmite", "cryogonal", "vanillite", "spheal", "cubchoo", "swinub", "frigibax", "cetoddle", "snom", "eiscue", "sneasel", "delibird"],
    "badlands1": ["sandile", "sandile", "gligar", "gligar", "larvitar", "rhyhorn", "onix", "diglett", "geodude", "roggenrola", "nosepass", "skarmory", "hippopotas", "mudbray", "rolycoly", "klawf"],
    "trench1": ["chinchou", "chinchou", "lanturn", "relicanth", "wailmer", "finneon", "mantyke", "frillish", "inkay", "clamperl", "skrelp", "dhelmise", "carvanha", "huntail", "gorebyss"],
    "maple1": ["sewaddle", "sewaddle", "teddiursa", "pineco", "phantump", "pumpkaboo", "skwovet", "deerling", "seedot", "hoothoot", "spinarak", "sentret", "ledyba", "nickit", "fomantis"],
    "taiga1": ["snover", "snover", "sneasel", "swinub", "teddiursa", "stantler", "pineco", "hoothoot", "cubchoo", "delibird", "snorunt", "skwovet", "vulpix", "noctowl", "murkrow"],
    "kelp1": ["tentacool", "tentacool", "horsea", "staryu", "shellder", "finneon", "luvdisc", "qwilfish", "corsola", "dhelmise", "clauncher", "skrelp", "arrokuda", "bruxish", "mantyke", "remoraid", "chinchou"],
    "mudflat1": ["wingull", "wingull", "shellos", "krabby", "corphish", "wooper", "stunfisk", "barboach", "binacle", "clobbopus", "wiglett", "slowpoke", "psyduck", "tympole", "mudbray"],
    "mangrove1": ["wingull", "crabrawler", "wooper", "lotad", "surskit", "shellos", "corphish", "croagunk", "mareanie", "dewpider", "chewtle", "wiglett"],
    "orchard1": ["combee", "combee", "cherubi", "cherubi", "bounsweet", "bounsweet", "aipom", "pikipek", "applin", "teddiursa", "heracross", "pinsir", "munchlax", "spinda", "seedot", "tropius"],
    "meadow1": ["combee", "cutiefly", "petilil", "oddish", "hoppip", "skiddo", "deerling", "budew", "cherubi", "sunkern", "smoliv", "bellsprout", "scatterbug", "comfey"],
    "ruined_city1": ["trubbish", "magnemite", "voltorb", "grimer", "rattata", "meowth", "klink", "porygon", "rotom", "bronzor", "tynamo", "pawniard", "varoom", "koffing", "ditto"],
    "swamp1": ["wooper", "croagunk", "lotad", "surskit", "barboach", "tympole", "stunfisk", "goomy", "yanma", "grimer", "foongus", "morelull", "dewpider", "toedscool", "shroomish", "skrelp"],
    "graveyard_haunted1": ["gastly", "phantump", "pumpkaboo", "litwick", "misdreavus", "murkrow", "shuppet", "duskull", "sableye", "zorua", "impidimp", "greavard", "sinistea", "drifloon", "honedge", "noibat"],
    "wooded_lake1": ["pidgey", "ledyba", "cutiefly", "hoothoot", "zubat", "paras", "scyther", "pinsir", "spinarak", "murkrow", "chingling", "pichu", "ekans", "oddish", "natu", "taillow", "ralts", "shroomish", "phanpy", "wooper", "yanma", "azurill", "exeggcute", "slowpoke", "poliwag", "makuhita"],
    "wooded_lake_water1": ["magikarp", "surskit", "lotad", "wooper", "azurill", "goldeen", "buizel"],
    "wooded_lake_fishing1": ["magikarp", "poliwag", "goldeen", "dratini", "feebas", "corphish"],
    "graveyard1": ["gastly", "litwick", "murkrow", "drifloon", "misdreavus", "zubat", "chingling", "chimecho", "cubone", "houndour", "hoothoot", "spinarak", "absol", "duskull"],
    "sand_pit1": ["diglett", "sandile"],
    "oasis1": ["surskit", "poliwag", "lotad", "lombre", "zigzagoon", "sandshrew", "exeggcute"],
    "ruins1_outer": ["sigilyph", "natu", "nosepass", "beldum", "metang", "smeargle", "solrock", "bronzor"],
    "ruins1_inner": ["lunatone", "elgyem", "duskull", "sandile", "sandshrew"],
    "snow1": ["larvitar", "sneasel", "aron", "swinub", "piloswine", "jynx", "delibird", "snorunt", "riolu", "gdarumaka"],
    "fossil_lab1": [],
    "pkmnmansion1": ["magmar", "grimer", "rattata", "koffing", "vulpix", "growlithe", "ponyta", "ditto"],
    "regi_cave1": [],
    "oasis_pond1": ["poliwag", "goldeen", "feebas", "remoraid"],
    "sea1": ["tentacool", "magikarp", "corsola", "horsea", "qwilfish"],
    # Creature Game (Dec 9): wading water off beaches and marshes, and the
    # lighter Surf shallows beyond it (reefs; calm species).
    "wade1": ["wingull", "wingull", "shellos", "krabby", "corphish", "psyduck", "slowpoke", "wooper", "marill", "buizel", "staryu", "wiglett", "surskit", "chewtle"],
    "shallows1": ["luvdisc", "luvdisc", "corsola", "corsola", "staryu", "shellder", "finneon", "mantyke", "alomomola", "clamperl", "wishiwashi", "pyukumuku", "horsea", "remoraid", "finizen"],
    "ocean1": ["carvanha"],
    "river1": ["magikarp", "poliwag", "goldeen", "remoraid"],
    "sand_fishing1": ["trapinch", "trapinch", "sandile", "sandile", "gible"],
    "rock_smash1": ["geodude", "geodude", "shuckle"],
    "": [],
    "volcano1": ["slugma", "geodude", "charmander", "magmar", "torkoal", "cubone", "koffing", "diglett", "numel", "amarowak"]
}

# Creature Game: every remaining non-legendary base species (Gen 1-9) gets a home route.
# allowed_pokemon() repeats the original list as needed so the classic spawns stay at least half.
const EXTRA_POKEMON := {
    "forest1": ["venonat", "meowth", "bellsprout", "tangela", "pineco", "treecko", "seedot", "tropius", "turtwig", "cherubi", "buneary", "snover", "snivy", "sewaddle", "venipede", "cottonee", "karrablast", "ferroseed", "larvesta", "fletchling", "skiddo", "swirlix", "fomantis", "grookey", "applin", "milcery", "sprigatito", "fidough", "squawkabilly", "capsakid", "flamigo"],
    "wooded_lake1": ["abra", "seel", "togepi", "snubbull", "nincada", "illumise", "spoink", "cacnea", "bagon", "budew", "shellos", "mime_jr", "mantyke", "pansage", "woobat", "maractus", "dwebble", "solosis", "durant", "froakie", "espurr", "popplio", "wishiwashi", "bruxish", "rookidee", "blipbug", "gossifleur", "cramorant", "tarountula", "smoliv", "bramblin", "rellor", "flittle", "tinkatink", "bombirdier", "cyclizar", "poltchageist"],
    "savanna2": ["magnemite", "farfetch_d", "porygon", "dunsparce", "elekid", "torchic", "slakoth", "meditite", "electrike", "pachirisu", "happiny", "munchlax", "carnivine", "rotom", "lillipup", "petilil", "foongus", "heatmor", "chespin", "fennekin", "litleo", "hawlucha", "rowlet", "litten", "morelull", "bounsweet", "scorbunny", "pincurchin", "fuecoco", "pawmi", "charcadet"],
    "savanna1": ["voltorb", "lickitung", "teddiursa", "stantler", "skitty", "spinda", "swablu", "castform", "starly", "bidoof", "audino", "deerling", "tynamo", "rufflet", "dedenne", "stufful", "oranguru", "drampa", "wooloo", "toxel", "lechonk", "tandemaus", "tadbulb", "wattrel"],
    "mountain1": ["tyrogue", "bonsly", "drilbur", "timburr", "axew", "golett", "pancham", "honedge", "goomy", "klefki", "minior", "clobbopus", "falinks", "stonjourner", "nacli", "klawf", "varoom", "frigibax"],
    "desert1": ["gligar", "stunfisk", "toedscool"],
    "deep_forest": ["heracross", "wurmple", "gulpin", "shuppet", "burmy_plant", "trubbish", "zorua", "joltik", "shelmet", "pawniard", "grubbin", "dhelmise", "nymble", "maschiff", "shroodle", "greavard", "gimmighoul"],
    "snow1": ["smoochum", "spheal", "vanillite", "snom", "cetoddle"],
    "volcano1": ["magby", "chimchar", "tepig", "darumaka"],
    "beach1": ["mudkip", "clamperl", "relicanth", "piplup", "finneon", "oshawott", "alomomola", "pyukumuku", "sobble", "quaxly"],
    "ruins1_outer": ["wynaut", "gothita", "carbink", "hatenna", "indeedee_female", "cufant", "orthworm", "glimmet"],
    "beach2": ["luvdisc", "basculin"],
    "graveyard1": ["spiritomb", "skorupi", "croagunk", "purrloin", "yamask", "vullaby", "deino", "phantump", "pumpkaboo", "mimikyu", "sinistea"],
    "oasis1": ["hippopotas"],
    "wooded_lake_water1": ["chinchou", "tatsugiri"],
    "beach2_water": ["wiglett", "finizen", "veluza", "dondozo", "wailmer"],
}

const DEFAULT_ALLOWED_POKEMON := ["mamoswine", "weavile", "magmortar", "electivire", "metagross"]
const GOOD_ROD_POKEMON := ["corsola", "horsea"]
const SUPER_ROD_POKEMON := ["feebas", "remoraid", "qwilfish", "gible"]
const DAY_POKEMON := ["ledyba", "ledian", "sunkern", "sunflora", "spearow", "fearow", "pidgey", "pidgeotto", "pidgeot", "ponyta", "rapidash", "growlithe", "arcanine", "doduo", "dodrio", "hoppip", "skiploom", "jumpluff", "miltank", "tauros", "solrock", "sentret", "furret", "bellossom", "mawile", "yanma"]
const NIGHT_POKEMON := ["hoothoot", "noctowl", "spinarak", "ariados", "houndour", "houndoom", "poochyena", "mightyena", "oddish", "gloom", "vileplume", "murkrow", "honchkrow", "sneasel", "zubat", "golbat", "crobat", "lunatone", "cleffa", "clefairy", "clefable", "igglybuff", "jigglypuff", "wigglytuff", "sableye", "gastly", "haunter", "gengar"]

const DUNGEON_ROUTES := {
    "pkmnmansion1": true,
    "fossil_lab1": true,
    "regi_cave1": true,
    "ruins1_inner": true
}

const ROUTE_MUSIC := {
    "ruins1_inner": ["relic_castle2", "relic_castle2"],
    "fossil_lab1": ["silence1", "silence1"],
    "graveyard1": ["old_chateau3", "old_chateau3"],
    "graveyard_haunted1": ["old_chateau3", "old_chateau3"],
    "pkmnmansion1": ["pkmnmansion", "pkmnmansion"],
    "regi_cave1": ["sealed_chamber2", "sealed_chamber2"],
    "desert1": ["route_111-2", "route_111-2"],
    "ruins1_outer": ["route_111-2", "route_111-2"],
    "oasis1": ["route_111-2", "route_111-2"],
    "sand_pit1": ["route_111-2", "route_111-2"],
    "volcano1": ["ambient_rumbling", "ambient_rumbling"],
    "deep_forest": ["DP_EternaForest", "DP_EternaForest"],
    "wooded_lake1": ["lake6", "BW_Dreamyard-stitched", "national_park1", "pokemon_tcg_gym1", "overw3", "DP_League"],
    "swamp1": ["lake6", "BW_Dreamyard-stitched", "national_park1", "DP_League"],
    "fairy_forest1": ["BW_Dreamyard-stitched", "national_park1", "lake6"],
    "meadow1": ["national_park1", "route_42", "overw3"],
    "ruined_city1": ["old_chateau3", "DP_League", "pokemon_tcg_gym1"],
    "wooded_lake_water1": ["lake6", "BW_Dreamyard-stitched", "national_park1", "pokemon_tcg_gym1", "overw3", "DP_League"],
    "snow1": ["pokemon_tcg_gym1", "overw3", "DP_Route216-stitched", "national_park1"]
}

const DEFAULT_MUSIC := ["pokemon_tcg_gym1", "overw3", "route_42", "national_park1", "viridian_forest_gs", "route_3_gs", "route_3_rb", "route_1", "route_idk1"]

static func allowed_pokemon(route_name: String) -> Array:
    if ALLOWED_POKEMON.has(route_name):
        var original := (ALLOWED_POKEMON[route_name] as Array).duplicate()
        var extra: Array = EXTRA_POKEMON.get(route_name, [])
        if original.is_empty() or extra.is_empty():
            return original
        var result: Array = []
        for _copy in range(ceili(float(extra.size()) / float(original.size()))):
            result.append_array(original)
        result.append_array(extra)
        return result
    return DEFAULT_ALLOWED_POKEMON.duplicate()

static func is_dungeon(route_name: String) -> bool:
    return DUNGEON_ROUTES.has(route_name)

static func route_type(route_name: String) -> String:
    if route_name in ["desert1", "ruins1_outer", "oasis1", "sand_pit1"]:
        return "desert"
    if route_name in ["graveyard1", "graveyard_haunted1"]:
        return "graveyard"
    if route_name in ["volcano1", "ash_field1"]:
        return "volcano"
    if route_name in ["salt_flat1", "badlands1"]:
        return "desert"
    if route_name == "deep_forest":
        return "deep_forest"
    return ""

static func music(route_name: String) -> Array:
    if ROUTE_MUSIC.has(route_name):
        return (ROUTE_MUSIC[route_name] as Array).duplicate()
    return DEFAULT_MUSIC.duplicate()

static func good_rod_pokemon() -> Array:
    return GOOD_ROD_POKEMON.duplicate()

static func super_rod_pokemon() -> Array:
    return SUPER_ROD_POKEMON.duplicate()

static func day_pokemon() -> Array:
    return DAY_POKEMON.duplicate()

static func night_pokemon() -> Array:
    return NIGHT_POKEMON.duplicate()
