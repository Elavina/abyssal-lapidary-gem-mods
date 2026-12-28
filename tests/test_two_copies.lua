-- The same mod installed twice: only one may show
-- mods: GemGrid GemGrid
---- test: GemGrid
at_the_bench()
bench.DockedGemGuids = { GEMS[34][ID] }
run(60)
assert(HOST and HOST.inview)
assert(#tiles() == 106, #tiles())
assert(grid().w == 514, "5 columns " .. grid().w)
assert(info.tr == 0)
assert(list.op == 0 and bench.GemSortControls_0.op == 0 and bench.Window_ItemList.op ~= 0)
assert(#HOSTS == 1, "both copies opened a panel")
