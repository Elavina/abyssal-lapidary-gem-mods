-- GemGrid: a settings file with nonsense in it
-- mods: GemGrid
---- before the mods start
local f = io.open(MODS .. 'GemGrid/settings.txt', 'w')
f:write('open=true\ncols=7\ngroup=none\nsort=light\nsmall=maybe\ntab=nonsense\ncols\n=\ninvcols=999\n\0\255\n')
f:close()

---- test: settings are read, and nonsense in them is ignored
at_the_bench()
run(60)
assert(label('Not grouped') and label('Lightest first'))
