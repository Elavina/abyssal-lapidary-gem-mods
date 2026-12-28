-- GemGrid: clicks on gems and prices, by the game's own list
-- mods: GemGrid
---- test: a gem that is in the piece cannot be picked again
at_the_bench()
bench.DockedGemGuids = { GEMS[1][ID] }
run(60)
calls = {}
press(tile("66.6 g").w)
run(10)
for _, c in ipairs(calls) do
  assert(not c:find("^OnCompIt"), "picked: " .. c)
end
assert(text_shown("already in this piece"))

---- test: nothing is picked when the game's list and its rows disagree
at_the_bench()
run(60)
ENTRIES()
for i, row in ipairs(list.EntryWidgetPool.ActiveWidgets) do
  row["Item Data"] = GEMS[i + 20]
end -- the rows show other gems
expect_log("rows that agree with the list")
calls = {}
press(tile("66.6 g").w)
run(10)
for _, c in ipairs(calls) do
  assert(not c:find("^OnCompIt"), "picked: " .. c)
end

---- test: nothing is picked when the list is in another order
at_the_bench()
run(60)
list.GetItemAt = function()
  return ENT[5]
end -- the entry of some other gem
expect_log("the list is in another order")
calls = {}
press(tile("66.6 g").w)
run(10)
assert(#calls == 0, calls[1])

---- test: a click in the inventory selects that gem, by the game's own number for it
in_the_inventory()
for i = 1, #GEMS do
  page.SortedSourceIndices[i] = 500 + i
end -- the page is sorted, the inventory behind it is not
local clicked
page.ItemLine_ClickByGuid = function(_, guid, source)
  clicked = { guid = guid, source = source }
  page.CurrentItemData = GEMS[1]
end
run(90)
press(tile("66.6 g").w)
run(10)
assert(clicked.guid.A == GEMS[1][ID].A and clicked.source == 501, "number " .. tostring(clicked.source))

---- test: it says so when the game selected another gem
in_the_inventory()
page.ItemLine_ClickByGuid = function()
  page.CurrentItemData = GEMS[5]
end
run(90)
press(tile("66.6 g").w)
run(3)
assert(logged("but the page shows another gem"))

---- test: a changed price is shown, also while the panel is open
in_the_inventory()
run(90)
assert(name(tile("66.6 g")):find("1,000", 1, true), name(tile("66.6 g")))
GEMS[1][PRICE] = 777777
page.ListView_Inventory_0.EntryWidgetPool.ActiveWidgets[1].WBP_CurrencyCost.Cost = 777777
run(120)
assert(name(tile("66.6 g")):find("777,777", 1, true), name(tile("66.6 g")))

---- test: prices are hidden when the game's own rows show others
expect_log("price in the row")
in_the_inventory()
page.ListView_Inventory_0.EntryWidgetPool.ActiveWidgets[1].WBP_CurrencyCost.Cost = 1
run(120)
assert(tile("66.6 g") and not name(tile("66.6 g")):find("1,000", 1, true), "a price that may be wrong is not shown")
