-- ScooterBros retrieval: what the app looks like. This file belongs in scripts/lib.
--
-- The colors and the build of the page follow the game's own Scooter Bros app; the road and the wordmark are drawn here.
-- No picture or font of the game is in this mod: VISE's drawing library takes the letters from the running game.

local Screen = {}

local TEAL, ROAD = { 34, 232, 205, 1 }, { 108, 240, 222, 1 } -- the app's accent, and the lighter road on it
local BLACK, BODY, CARD, ROW = { 0, 0, 0, 1 }, { 40, 40, 52, 1 }, { 15, 15, 26, 1 }, { 32, 32, 44, 1 }
local TEXT, SOFT, OFF, LINE = { 249, 249, 249, 1 }, { 195, 195, 202, 1 }, { 103, 103, 103, 1 }, { 64, 64, 76, 1 }

Screen.W, Screen.H = 420, 760
local EDGE = 12 -- the phone around the screen

-- A road that goes up, over and down again, twice. foot: where it ends.
local function road(d, x, y, w, foot, thick)
	for i = 0, 3 do
		local wide, color = w - 2 * thick * i, i % 2 == 0 and ROAD or TEAL
		d.shape("circle", x + thick * i, y + thick * i, wide, wide, color)
		d.rect(x + thick * i, y + w / 2, wide, foot - y - w / 2, color)
	end
end

local function phone(d, x, y, color)
	d.round_rect(x - EDGE, y - EDGE, Screen.W + 2 * EDGE, Screen.H + 2 * EDGE, 44, BLACK)
	d.round_rect(x, y, Screen.W, Screen.H, 34, color)
end

function Screen.splash(d, x, y)
	phone(d, x, y, TEAL)
	road(d, x + 90, y + 340, 240, y + Screen.H, 34)
	d.text("Scooter Bros", x + Screen.W / 2, y + 180, { size = 62, face = "heavy", color = BLACK, align = "center", max_width = Screen.W - 40 })
	d.text("RETRIEVAL", x + Screen.W / 2, y + 252, { size = 30, face = "bold", color = BLACK, align = "center" })
end

-- page: { title, lines = { { left, right } }, note, rows = { { text, off } }, selected, foot }
function Screen.page(d, x, y, page)
	phone(d, x, y, BODY)
	d.round_rect(x, y, Screen.W, 150, 34, TEAL)
	road(d, x + 256, y + 26, 140, y + 130, 20)
	d.rect(x, y + 118, Screen.W, 34, BODY)
	d.text("Scooter Bros", x + 24, y + 28, { size = 40, face = "heavy", color = BLACK })
	d.text("RETRIEVAL", x + 24, y + 76, { size = 22, face = "bold", color = BLACK })

	d.round_rect(x + 16, y + 136, Screen.W - 32, 300, 16, CARD)
	d.text(page.title, x + 34, y + 154, { size = 32, face = "bold", color = TEXT, max_width = Screen.W - 68 })
	d.rect(x + 34, y + 200, Screen.W - 68, 2, LINE)
	for i, l in ipairs(page.lines) do
		local at = y + 214 + (i - 1) * 36
		d.text(l[1], x + 34, at, { size = 23, color = SOFT })
		local size = 23
		while size > 16 and d.measure(l[2], size, "bold") > Screen.W - 130 do size = size - 1 end -- long names in smaller letters
		d.text(l[2], x + Screen.W - 34, at + (23 - size) / 2, { size = size, face = "bold", color = l[3] and TEAL or TEXT, align = "right", max_width = Screen.W - 130 })
	end
	if page.note then d.text(page.note, x + 34, y + 398, { size = 22, color = TEAL, max_width = Screen.W - 68 }) end

	for i, r in ipairs(page.rows) do
		local at, chosen = y + 454 + (i - 1) * 72, i == page.selected
		d.round_rect(x + 16, at, Screen.W - 32, 62, 14, chosen and TEAL or ROW)
		d.text(r[1], x + 34, at + 16, { size = 28, face = "bold", color = r[2] and OFF or chosen and BLACK or TEXT, max_width = Screen.W - 68 })
	end
	d.text(page.foot, x + Screen.W / 2, y + Screen.H - 38, { size = 20, color = SOFT, align = "center" })
end

return Screen
