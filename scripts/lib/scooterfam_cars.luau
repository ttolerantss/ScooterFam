-- The cars that are fetched, for the Scooter Fam app. This file belongs in scripts/lib.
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

-- Cars out of the ordinary. special: what kind of place they turn up at (the theme of a place), one word or more.
-- look: the game's own ready-made look for that model, by number. Its name is the game's too. Without a look: just a rare car.
local function special(stash, cars)
	for _, c in ipairs(cars) do
		local at = {}
		for word in c[3]:gmatch("%a+") do at[word] = true end
		table.insert(list, { model = c[1], name = c[2], grade = 3, stash = stash, special = at, look = c[4] })
	end
end

special("trunk", {
	-- the race track, the drag strip, the drive-in
	{ "akane", "Cousin Carlo's Akane", "race street", 0x5DDB8DEA }, { "banshee", "DriveShaft Banshee", "race", 0xAE1F0B09 },
	{ "chavosxs", "DIY Chavos", "race rough", 0xA5F685C8 }, { "cypher", "Burning Cypher", "race", 0x13D7A18D },
	{ "dominator7", "Murica Dominator", "race", 0x084B316A }, { "dominator7", "Kinetic Dominator", "race street", 0xB1C9AB7C },
	{ "dominator7", "Darkling Dominator", "street law", 0x883DA9E1 }, { "elegy", "Drifter Elegy", "race street", 0xB3F46357 },
	{ "elegy", "Chameleon Elegy", "race party", 0x53AAEDF4 }, { "elegy", "Venturas BLVD Elegy", "street", 0xCBDEC502 },
	{ "futo", "Monster Futo", "race rough", 0xB5999686 }, { "gauntlet5", "DriveShaft Gauntlet", "race", 0xD5A96FF8 },
	{ "gauntlet5", "Revenant Gauntlet", "race law", 0xCA351FF3 }, { "gauntlet5", "Bullion Gauntlet", "rich street", 0xF6F782C9 },
	{ "hustler", "DriveShaft Hustler", "race", 0x2FFE9BE7 }, { "penumbraff", "Blue Drake Penumbra", "race street", 0xD1C6B30C },
	{ "phoenix", "Blazin' Phoenix", "race", 0x9B7157CF }, { "phoenix", "Soaring Phoenix", "race farm", 0x56E2E2F9 },
	{ "ruiner", "Turbo Ruiner", "race street", 0x7BEF7717 }, { "stallion", "Rampant Stallion", "race", 0x389FA419 },
	{ "stallion", "Apocalypse Stallion", "rough law", 0xE55B138E }, { "vigero3", "Twinstripe Vigero", "race", 0x1C1470AF },
	{ "dominatorclassic", "Anarchist Dominator", "law street", 0xBF21B971 },
	-- big houses, the country club, hotels
	{ "baller8", "Big Shot Baller-STD", "rich party", 0xA8AFCFC9 }, { "windsor2", "GILF Windsor", "rich", 0x3E07A5D6 },
	{ "windsor2", "Gold Scarab Windsor", "rich party", 0xEC526709 }, { "jubilee", "Princess Jubilee", "rich party", 0xB80C8DB9 },
	{ "jubilee", "Diamond Jubilee", "rich", 0x6733DE34 }, { "paragon", "Queen Bee Paragon", "rich", 0x2858D6BF },
	{ "devanity", "Cotton Candy Devanity", "rich beach", 0xFCDD35E0 }, { "sungrazer", "Springtime Sungrazer", "rich beach", 0xE39DD5A4 },
	{ "transgressor", "Axanthic Transgressor", "rich", 0xCAD4DF57 }, { "toros", "Lustrous Toros", "rich", 0x5016BD80 },
	{ "schafters", "Lagoon Schafter", "rich beach", 0xC632596D }, { "dubsta", "Gilded Dubsta", "rich law", 0x5772EB1F },
	-- casino, theater, a night out
	{ "schafter3", "Nightlight Schafter", "party", 0xFDDADF1D }, { "zion2", "Glitterbomb APOC", "party", 0x65806164 },
	{ "penumbra", "Party Girl Penumbra", "party beach", 0x03DDEEF4 }, { "cavalcade3", "Booty Bang Cavalcade", "party", 0x83320098 },
	{ "dubsta", "Red Queen Dubsta", "party", 0x58E721F3 }, { "dubsta", "Freddie's Dubsta", "party", 0xBEA54383 },
	{ "dubsta", "Fatstaks Dubsta", "party street", 0x0D410244 }, { "grouse", "Thirsty Grouse", "party", 0xE10576E1 },
	{ "cypher", "Pop Art Cypher", "party", 0x9BF92BEB }, { "cypher", "Bareback Cypher", "party", 0x01CBDEF4 },
	-- held by the law
	{ "cavalcade3", "Narcos Cavalcade", "law street", 0x148E3B60 }, { "grouse", "Getaway Grouse", "law street", 0xAE4E9174 },
	{ "dorado", "Allegiance Dorado", "law camp", 0xEC7E898F },
	-- the beach
	{ "astron", "Pink Licorice Astron", "beach rich", 0x993E3CB6 }, { "baller2", "Pink Sunset Baller", "beach", 0x0420945D },
	{ "blista2", "She's All That Blista", "beach", 0x328DCDD4 }, { "emperor", "Sunrise Emperor", "beach", 0x9CC2E20E },
	{ "stanierg2", "Peppermint Stanier", "beach camp", 0x3390171F },
	-- out of town
	{ "woodland", "Flower Child Woodland", "camp", 0x14B94CEA }, { "riataclassic", "Survivor Riata", "camp rough swamp", 0x0459C52D },
	-- no look of their own, but not seen every day
	{ "hermes", "Hermes", "rich race" }, { "chino", "Chino", "party street" }, { "vamos", "Vamos", "rough race" }, { "tulip", "Tulip", "rough farm" },
	{ "parkland", "Parkland", "camp farm" }, { "hellion", "Hellion", "rough camp" }, { "mesa", "Mesa", "swamp beach" },
})
special("bed", {
	{ "walton", "Gravekeeper Walton", "farm swamp", 0x77B61B90 }, { "walton", "Fruit Outlet Walton", "farm", 0x4B445E4C },
	{ "walton", "Tap-Tap Walton", "farm beach", 0x4ACFE1DF }, { "walton", "Blue Silk Walton", "farm rough", 0x235764F0 },
	{ "declasse500", "Broken Oak Bobcat", "farm", 0xA450E72B }, { "rancher", "Red Apple Orchard Rancher", "farm", 0x9406B65D },
	{ "ganado", "Citrus Ganado", "farm beach", 0x5429B908 }, { "ganado", "Smush! Ganado", "beach race", 0x09695F4E },
	{ "rancher", "Mud Crasher Rancher", "rough swamp race", 0xFD180FC3 }, { "bison900", "Gator Shack Bison", "swamp", 0x513AD221 },
	{ "reclaimerclassic", "Finns Reclaimer", "swamp beach", 0x7B2B0A02 }, { "rebel", "Trash Rebel", "rough swamp", 0xF916EB7D },
	{ "rebel", "Cheshire Rebel", "rough camp", 0xBB27F000 }, { "bobcatxl", "Flamingo Bobcat", "beach swamp", 0x1ED9AB07 },
	{ "yosemite1500", "Beer Nuts Yosemite", "swamp party race", 0x4027CD57 }, { "caracara4x4", "Old Glory Caracara", "farm race", 0xE3517767 },
	{ "caracara4x4", "Jackals Caracara", "street law", 0x9330C9C3 }, { "kamacho", "Black Moth Kamacho", "rough camp", 0x0D86C547 },
	{ "picador", "Battler Picador", "rough street", 0x3D0AE4D0 }, { "picador", "Trippin' Picador", "camp party", 0x06EC0AEC },
	{ "picador", "Seafoam Picador", "beach", 0xB769CBE3 }, { "slamvan", "Rocket Slamvan", "race", 0x0302BD72 },
	{ "crawler", "Crawler", "rough swamp" }, { "swamp", "Swamp Blaster", "swamp" }, { "wastelander", "Wastelander", "rough" },
})
special("van", {
	{ "youga2", "Love Fist Youga", "party camp", 0xF388C1D5 }, { "youga2", "Third Eye Youga", "camp", 0x0CDDB44C },
	{ "youga2", "King of Swing Youga", "party", 0xFDD4B4AD }, { "yougaxl", "Acid Youga", "camp party", 0x22FBA983 },
	{ "yougaxl", "DriveShaft Youga", "race camp", 0x178F37A4 }, { "moocher", "Preacher's Moocher", "camp farm swamp", 0xC9C8417D },
	{ "journey", "DriveShaft Journey", "race camp", 0xDBAD8E5D }, { "journey", "Erotic Journey", "camp swamp", 0xDFAD0EA9 },
	{ "shifter", "Shrimp and Save Shifter", "beach", 0x1E64B305 }, { "stockade", "Stockade", "law street" },
})

return list
