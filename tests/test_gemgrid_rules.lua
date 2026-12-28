-- GemGrid: one rule at a time
-- mods: GemGrid
---- test: a damaged picture shows a round one and is drawn again
at_the_bench()
expect_log('picture cannot be read')
local note = MODS .. 'GemGrid/icons/cut-Bow2dTie.txt'
local f = io.open(note, 'w'); f:write('1.4\nBow-Tie\n'); f:close() -- the note is there, the pictures are not
add_gem('Perfect Musgravite Fancy Bow-Tie Cut', 901, true)
run(120)
assert(#tiles() == 107, 'the grid is open, with all gems')
assert(not io.open(note, 'r'), 'the note is gone, so that the cut is drawn next time')

---- test: a full disk leaves no half pictures and no broken grid
at_the_bench()
expect_log('no picture of the cut')
local open = io.open
io.open = function(path, mode)
  local file, why = open(path, mode)
  if not file or not (mode or ''):find('w') or not path:find('/icons/') then return file, why end
  return { write = function() return nil, 'No space left on device' end, close = function() return file:close() end }
end
add_gem('Perfect Musgravite Fancy Bow-Tie Cut', 901, true)
run(120)
assert(#tiles() == 107)
for _, end_ in ipairs({ '.png', '-lines.png', '-side.png', '-side-lines.png', '.txt' }) do
  assert(not open(MODS .. 'GemGrid/icons/cut-Bow2dTie' .. end_, 'r'), 'left behind: ' .. end_)
end

---- test: a cut drawn while the panel is open gets its picture in the list of cuts too
at_the_bench()
run(60)
press(label('All cuts')); run(5)
add_gem('Perfect Musgravite Fancy Bow-Tie Cut', 901, true)
run(60) -- the list of cuts has it now, with no picture yet
press(label('Back to gems')); run(200) -- drawn as soon as the gem itself is to be shown
press(label('All cuts')); run(5)
assert(pictures(tile('Bow-Tie'))[1] == 'cut-Bow2dTie.png', pictures(tile('Bow-Tie'))[1])

---- test: gem shapes that come late are waited for
at_the_bench()
local find_first = FindFirstOf
FindFirstOf = function(class) if class == 'BP_FacetStoneSaveActor_C' then return null end return find_first(class) end
expect_log('no picture of the cut Ghost') -- one gem in the stand-in has no shape
run(60)
assert(#tiles() == 0, 'no gems without their shapes yet')
FindFirstOf = find_first
run(120)
assert(#tiles() == 106)
assert(pictures(tile('66.6 g'))[1] == 'mosaic.png', pictures(tile('66.6 g'))[1])

---- test: without any gem shapes the grid opens after a while
at_the_bench()
local find_first = FindFirstOf
FindFirstOf = function(class) if class == 'BP_FacetStoneSaveActor_C' then return null end return find_first(class) end
run(300)
assert(tile('Musgravite'), 'gems whose cut is known are shown')

---- test: a changed price is shown, also while the panel is open
in_the_inventory()
run(90)
assert(name(tile('66.6 g')):find('1,000', 1, true), name(tile('66.6 g')))
GEMS[1][PRICE] = 777777
page.ListView_Inventory_0.EntryWidgetPool.ActiveWidgets[1].WBP_CurrencyCost.Cost = 777777
run(120)
assert(name(tile('66.6 g')):find('777,777', 1, true), name(tile('66.6 g')))

---- test: prices are hidden when the game's own rows show others
expect_log('price in the row')
in_the_inventory()
page.ListView_Inventory_0.EntryWidgetPool.ActiveWidgets[1].WBP_CurrencyCost.Cost = 1
run(120)
assert(tile('66.6 g') and not name(tile('66.6 g')):find('1,000', 1, true), 'a price that may be wrong is not shown')

---- test: a gem that is in the piece cannot be picked again
at_the_bench()
bench.DockedGemGuids = { GEMS[1][ID] }
run(60)
calls = {}
press(tile('66.6 g').w); run(10)
for _, c in ipairs(calls) do assert(not c:find('^OnCompIt'), 'picked: ' .. c) end
assert(text_shown('already in this piece'))

---- test: nothing is picked when the game's list and its rows disagree
at_the_bench()
run(60)
ENTRIES()
for i, row in ipairs(list.EntryWidgetPool.ActiveWidgets) do row['Item Data'] = GEMS[i + 20] end -- the rows show other gems
expect_log('rows that agree with the list')
calls = {}
press(tile('66.6 g').w); run(10)
for _, c in ipairs(calls) do assert(not c:find('^OnCompIt'), 'picked: ' .. c) end

---- test: a click in the inventory selects that gem, by the game's own number for it
in_the_inventory()
for i = 1, #GEMS do page.SortedSourceIndices[i] = 500 + i end -- the page is sorted, the inventory behind it is not
local clicked
page.ItemLine_ClickByGuid = function(_, guid, source) clicked = { guid = guid, source = source }; page.CurrentItemData = GEMS[1] end
run(90)
press(tile('66.6 g').w); run(10)
assert(clicked.guid.A == GEMS[1][ID].A and clicked.source == 501, 'number ' .. tostring(clicked.source))

---- test: it says so when the game selected another gem
in_the_inventory()
page.ItemLine_ClickByGuid = function() page.CurrentItemData = GEMS[5] end
run(90)
press(tile('66.6 g').w); run(3)
assert(logged('but the page shows another gem'))

---- test: nothing is picked when the list is in another order
at_the_bench()
run(60)
list.GetItemAt = function() return ENT[5] end -- the entry of some other gem
expect_log('the list is in another order')
calls = {}
press(tile('66.6 g').w); run(10)
assert(#calls == 0, calls[1])

---- test: sorting
at_the_bench()
run(60)
local function first()
  local best
  for _, t in ipairs(tiles()) do if not best or t.y < best.y or t.y == best.y and t.x < best.x then best = t end end
  return tonumber(name(best):match('([%d.]+) g'))
end
press(label('By colour')); run(3); press(label('Not grouped')); run(5)
press(label('Heaviest first')); run(3); press(label('Lightest first')); run(5)
local lightest = first()
press(label('Lightest first')); run(3); press(label('Heaviest first')); run(5)
assert(first() > lightest, 'heaviest ' .. first() .. ', lightest ' .. lightest)
for _, g in ipairs(GEMS) do assert(lightest <= tonumber(g[DETAILS].kv.NetWeight) + .06, 'a lighter one than ' .. lightest) end

---- test: colours
at_the_bench()
run(60)
for gem, colour in pairs({ ['Red Diamond'] = 'Red', ['Pink Diamond'] = 'Pink', Sapphire = 'Blue', Diamond = 'White' }) do
  local t
  for _, x in ipairs(tiles()) do if name(x):match('^[^/]+') == gem then t = x end end
  on(t.w); run(10)
  assert(text_shown('  ·  ' .. colour), gem .. ' should be ' .. colour)
end

---- test: the game's own list comes back when something breaks
at_the_bench()
run(60)
assert(list.op == 0, 'hidden while the grid is open')
expect_log('ERROR'); expect_log('no picture of the cut')
local construct = StaticConstructObject
StaticConstructObject = function() error('broken on purpose') end
add_gem('Perfect Diamond Pear Cut', 902); run(60)
StaticConstructObject = construct
assert(list.op == 1 and not HOST.inview, 'the list is back, the panel is gone')

---- test: after a new level nothing of the old one is touched
at_the_bench()
run(60)
pc.dead, bench.dead, list.dead, HOST.dead = true, true, true, true
MAPHOOK()
run(30)

---- test: another save has its own gems
at_the_bench()
run(60)
assert(tile('66.6 g'))
MAPHOOK()
GEMS[1][DETAILS].kv.NetWeight = '99.900000' -- the same gem number, another weight
HOST.inview = false
run(120)
assert(tile('99.9 g') and not tile('66.6 g'), 'the old weight was remembered')

---- test: no grid while the page lies behind another one
at_the_bench()
local switcher, other = cls(widget('CanvasPanel'), 'WidgetSwitcher'), widget('CanvasPanel')
switcher.kids, ec.parent = { ec, other }, switcher
switcher.GetActiveWidget = function() return other end
switcher.GetActiveWidgetIndex = function() return 1 end
run(60)
assert(#tiles() == 0, 'shown over another page')
switcher.GetActiveWidget = function() return ec end
switcher.GetActiveWidgetIndex = function() return 0 end
run(60)
assert(#tiles() > 0, 'and it comes back')

---- test: the wheel does not zoom the bench while the mouse is on the panel
at_the_bench()
run(60)
assert(not zooms(tiles()[1].w), 'a gem')
assert(not zooms(label('All')), 'the colours')
assert(not zooms(label('All').parent), 'between the buttons')
assert(not zooms(label("Game's list")), 'the first line')
press(label('Heaviest first')); run(3)
assert(not zooms(label('Lightest first')), 'an open list')
assert(zooms(beside_the_panel()), 'beside the panel')
press(tiles()[1].w); pawn.CurrentJewelryCompPhantom = piece(); run(30)
assert(zooms(beside_the_panel()), 'beside the panel, with a gem in hand')

---- test: two cuts with the same translation stay apart
at_the_bench()
expect_log('no picture of the cut 椭圆')
local count = { oval = 0, pear = 0 }
for _, g in ipairs(GEMS) do
  local cut = g.full:match(' (%a+) Cut$')
  if (cut == 'Oval' or cut == 'Pear') and not g.full:find('Double') and mesh_of(g) then
    count[cut:lower()] = count[cut:lower()] + 1
    g.full = g.full:gsub(cut .. ' Cut$', '椭圆')
    mesh_of(g).DA_Item.Name = str('椭圆')
  end
end
add_gem('Perfect Musgravite 椭圆', 901) -- has no shape, so it could be either
run(60)
local function same_name()
  press(label('All cuts')); run(5)
  local found = {}
  for _, t in ipairs(tiles()) do if name(t):find('椭圆', 1, true) then found[pictures(t)[1]] = t end end
  return found
end
for _, cut in ipairs({ 'oval', 'pear' }) do
  press(same_name()[cut .. '.png'].w); run(10)
  assert(#tiles() == count[cut], cut .. ': ' .. #tiles() .. ' gems, not ' .. count[cut])
  for _, t in ipairs(tiles()) do assert(pictures(t)[1] == cut .. '.png', pictures(t)[1]) end
  press(label('椭圆  ×')); run(5)
end
assert(pictures(tile('66.6 g'))[1] == 'mosaic.png')
press(same_name()['round.png'].w); run(10)
assert(#tiles() == 1 and pictures(tiles()[1])[1] == 'round.png', 'the gem that could be either has a neutral picture')
press(label('椭圆  ×')); run(5)
press(label('By colour')); run(3); press(label('By cut')); run(10)
assert(text_shown('椭圆   ' .. count.oval) and text_shown('椭圆   ' .. count.pear), 'a group for each')

---- test: a gem without a shape goes with the cut that is written the same
at_the_bench()
run(60)
assert(not mesh_of(GEMS[7]) and GEMS[7].full:find('Round Brilliant Cut'))
assert(pictures(tile('28.9 g'))[1] == 'round.png')
press(label('All cuts')); run(5)
local n = 0
for _, t in ipairs(tiles()) do if name(t):find('^Round Brilliant') then n = n + 1 end end
assert(n == 1, n .. ' cuts called Round Brilliant')

---- test: the filter stays on a cut whose shape arrives later
at_the_bench()
expect_log('no picture of the cut Fancy Bow%-Tie')
add_gem('Perfect Musgravite Fancy Bow-Tie Cut', 901)
run(60)
press(label('All cuts')); run(5)
press(tile('Bow-Tie').w); run(5)
assert(#tiles() == 1)
add_gem('Perfect Musgravite Fancy Bow-Tie Cut', 902, true)
run(200)
assert(#tiles() == 2, #tiles() .. ' gems')

---- test: a cut without a name of its own is called what its gems say
for _, g in ipairs(GEMS) do if g.full:find('Oval Rose Cut') then mesh_of(g).DA_Item.Name = str('') end end
at_the_bench()
run(60)
press(label('All cuts')); run(5)
assert(tile('Oval Rose'))
