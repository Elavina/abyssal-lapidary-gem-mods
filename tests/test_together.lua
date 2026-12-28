-- Both mods: paste stones as a tab in the grid, and many in a row
-- mods: GemGrid MeleeStones
---- shared
-- pulls the edge of GemGrid's panel until it has this many columns
function pull_to_columns(columns)
  local edge
  walk(root(), function(w)
    if w.class == "Button" and w.slot and w.slot.w == 9 then
      edge = w
    end
  end, 0, 0, true)
  MOUSE = 40 + 34 + columns * 97
  PRESSED = edge
  run(8)
  PRESSED = nil
  run(10)
end

---- test: many paste stones in a row, in the tab
with_a_ring()
place_a_row()

-- wider panel: the page follows and stays usable with a stone in hand
press(label("Pick up a stone"))
run(5)
local last = HAND
pull_to_columns(8)
assert(paste() and paste().w >= 484)
place_in_ring()
run(20)
assert(HAND ~= last, "goes on")
put_down()
run(130)
assert(grid().w == 805 and paste().w == 775, "wide again " .. grid().w)
pull_to_columns(4)
assert(paste().w == 387)
pull_to_columns(5)

-- the gems tab with a stone in hand, and how many are in the piece
press(label("Pick up a stone"))
run(5)
press(label("Faceted gems"))
run(10)
assert(not paste() and #tiles() == 106, #tiles())
place_in_ring()
run(70)
assert(text_shown("10 paste stones in this piece"))
put_down()
run(130)
assert(#INV == 106)

-- the game's list: the stones get a window of their own; back again
press(label("Game's list"))
run(60)
assert(label("Gem grid") and label("Paste stones") and not grid())
press(label("Paste stones"))
run(20)
assert(label("Close"))
press(label("Gem grid"))
run(60)
assert(grid() and not label("Close"))

-- leaving with a stone in hand
press(label("Paste stones"))
run(12)
press(label("Pick up a stone"))
run(5)
assert(#INV == 107)
pc.Pawn = null
run(10)
assert(#INV == 106 and #root().kids == 0)
pawn.CurrentJewelryCompPhantom = null
pc.Pawn = pawn
run(90)
assert(grid() and paste(), "the tab is remembered")
pc.dead = true
MAPHOOK()
run(5)

---- test: the wheel does not zoom the bench while the mouse is on the tab
with_a_piece()
run(90)
press(label("Paste stones"))
run(20)
assert(not zooms(label("Pick up a stone")), "the paste stones")
assert(not zooms(label("Faceted gems")), "the tabs")
assert(zooms(beside_the_panel()), "beside the panel")
