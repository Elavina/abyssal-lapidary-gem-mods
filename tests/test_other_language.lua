-- The game in Chinese: no English names to go by
-- mods: GemGrid MeleeStones
---- before the mods start
LANG = "zh"
for _, g in ipairs(GEMS) do
  g.keep = g.full
end
methods()
for i, g in ipairs(GEMS) do
  g.full = "极佳 矿" .. i .. " 切法"
end
---- test: paste stones and pictures
game_cuts("RoundBrilliant", "Princess", "DoubleCrown_Marquise", "Heart")
with_a_ring()
place_a_row()
press(label("Faceted gems"))
run(10)
local shown = {}
walk(root(), function(w)
  if w.tex then
    shown[w.tex:match("[^/]+$")] = true
  end
end, 0, 0, true)
for _, file in ipairs({ "cut-RoundBrilliant.png", "cut-Princess.png", "cut-DoubleCrown5fMarquise.png", "cut-Heart.png" }) do
  assert(shown[file], "no picture " .. file)
end
