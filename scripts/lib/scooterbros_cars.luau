-- The cars that are fetched, for the ScooterBros retrieval app. This file belongs in scripts/lib.
-- Model and names are the game's own. grade: 1 plain, 2 good, 3 dear. stash: where the scooter rides.
--   trunk  under the lid: put there when the lid opens, so that nothing sticks out on the road
--   bed    lying in the bed of a pickup
--   van    standing behind the rear doors
-- Only cars with storage at the back in the game's own data are here (vehicle_trunk_storage_2 to _10).

local list = {}
local function add(grade, stash, cars)
	for _, c in ipairs(cars) do table.insert(list, { model = c[1], name = c[2], grade = grade, stash = stash }) end
end

add(1, "trunk", { { "asterope2", "Asterope GZ" }, { "blista2", "Blista" }, { "bogan", "Bogan" }, { "emperor", "Emperor" }, { "feroci", "Feroci" },
	{ "futo", "Futo" }, { "impaler5", "Impaler SZ" }, { "intruder", "Intruder" }, { "primo", "Primo" }, { "stanier", "Stanier" },
	{ "willard", "Willard" }, { "manana", "Manana" }, { "minivan", "Sojourn" } })
add(1, "bed", { { "bison900", "Bison 900" }, { "bobcatxl", "Bobcat XL" }, { "rebel", "Rebel" }, { "walton", "Walton" } })
add(1, "van", { { "burrito", "Burrito" }, { "rumpo", "Rumpo" }, { "speedo", "Speedo" }, { "youga2", "Youga" } })
add(2, "trunk", { { "buffalo6", "Buffalo" }, { "cypher", "Cypher" }, { "drafter", "8F Drafter" }, { "dominator", "Dominator" }, { "gauntlet4", "Gauntlet Hellfire" },
	{ "greta", "Greta" }, { "raiden", "Raiden" }, { "schafter3", "Schafter V12" }, { "sultan", "Sultan" }, { "tailgater2", "Tailgater S" },
	{ "vstr", "V-STR" }, { "baller2", "Baller" }, { "granger", "Granger" }, { "landstalker2", "Landstalker XL" }, { "buccaneer", "Buccaneer" } })
add(2, "bed", { { "bison3800", "Bison 3800" }, { "yosemite1500", "Yosemite 1500" }, { "sandkingxt", "Sandking XT" } })
add(3, "trunk", { { "jugular", "Jugular" }, { "paragon", "Paragon" }, { "windsor2", "Windsor Drop" }, { "dominator9", "Dominator GT" },
	{ "elegy", "Elegy" }, { "toros", "Toros" }, { "stallion", "Stallion" }, { "stanier55", "Stanier '55" }, { "neon", "Neon" }, { "xls", "XLS" } })

return list
