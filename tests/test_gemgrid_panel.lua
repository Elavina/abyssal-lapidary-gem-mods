-- GemGrid: sorting, the wheel, other pages, errors and new levels
-- mods: GemGrid
---- test: sorting
at_the_bench()
run(60)
local function first()
  local best
  for _, t in ipairs(tiles()) do
    if not best or t.y < best.y or t.y == best.y and t.x < best.x then
      best = t
    end
  end
  return tonumber(name(best):match("([%d.]+) g"))
end
press(label("By colour"))
run(3)
press(label("Not grouped"))
run(5)
press(label("Heaviest first"))
run(3)
press(label("Lightest first"))
run(5)
local lightest = first()
press(label("Lightest first"))
run(3)
press(label("Heaviest first"))
run(5)
assert(first() > lightest, "heaviest " .. first() .. ", lightest " .. lightest)
for _, g in ipairs(GEMS) do
  assert(lightest <= tonumber(g[DETAILS].kv.NetWeight) + 0.06, "a lighter one than " .. lightest)
end

---- test: the wheel does not zoom the bench while the mouse is on the panel
at_the_bench()
run(60)
assert(not zooms(tiles()[1].w), "a gem")
assert(not zooms(label("All")), "the colours")
assert(not zooms(label("All").parent), "between the buttons")
assert(not zooms(label("Game's list")), "the first line")
press(label("Heaviest first"))
run(3)
assert(not zooms(label("Lightest first")), "an open list")
assert(zooms(beside_the_panel()), "beside the panel")
press(tiles()[1].w)
pawn.CurrentJewelryCompPhantom = piece()
run(30)
assert(zooms(beside_the_panel()), "beside the panel, with a gem in hand")

---- test: no grid while the page lies behind another one
at_the_bench()
local switcher, other = cls(widget("CanvasPanel"), "WidgetSwitcher"), widget("CanvasPanel")
switcher.kids, ec.parent = { ec, other }, switcher
switcher.GetActiveWidget = function()
  return other
end
switcher.GetActiveWidgetIndex = function()
  return 1
end
run(60)
assert(#tiles() == 0, "shown over another page")
switcher.GetActiveWidget = function()
  return ec
end
switcher.GetActiveWidgetIndex = function()
  return 0
end
run(60)
assert(#tiles() > 0, "and it comes back")

---- test: the game's own list comes back when something breaks
at_the_bench()
run(60)
assert(list.op == 0, "hidden while the grid is open")
expect_log("ERROR")
local construct = StaticConstructObject
StaticConstructObject = function()
  error("broken on purpose")
end
add_gem("Perfect Diamond Pear Cut", 902)
run(60)
StaticConstructObject = construct
assert(list.op == 1 and not HOST.inview, "the list is back, the panel is gone")

---- test: after a new level nothing of the old one is touched
at_the_bench()
run(60)
pc.dead, bench.dead, list.dead, HOST.dead = true, true, true, true
MAPHOOK()
run(30)

---- test: a panel that the game has destroyed is not touched any more
at_the_bench()
run(60)
local destroyed = HOST
local function destroy(w)
  w.dead = true
  for key, value in pairs(w) do
    if type(value) == "function" and key ~= "IsValid" then
      w[key] = function()
        error("used after it was destroyed: " .. key)
      end
    end
  end
end
walk(HOST.WidgetTree.RootWidget, destroy, 0, 0, true)
destroy(HOST)
destroyed.inview = false
run(60)
assert(HOST ~= destroyed and #tiles() == 106, "a new one opens")

---- test: the panel closes when another copy of the mod is started
at_the_bench()
run(60)
local first = HOST
dofile(MODS .. "GemGrid/Scripts/main.lua")
run(60)
assert(not first.inview, "the panel of the first copy is still there")
assert(HOST ~= first and HOST.inview and #tiles() == 106 and list.op == 0)
