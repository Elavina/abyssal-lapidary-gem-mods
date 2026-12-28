-- helpers over the tree
function walk(w,f,x,y,vis) vis=vis and w.vis~=1 and w.vis~=2; local s=w.slot or {}; x,y=x+(s.x or 0),y+(s.y or 0); f(w,x,y,vis); for _,k in ipairs(w.kids) do walk(k,f,x,y,vis) end end
function root() local k={}; for _,h in ipairs(HOSTS) do if h.inview then k[#k+1]=h.WidgetTree.RootWidget end end return {kids=k,class='All',vis=0,Font={}} end
function label(str) local r,x; walk(root(),function(w,_,_,v) if v and w.str and w.str:find(str,1,true) and w.parent.parent and w.parent.parent.class=='Button' then if w.str==str then x=w.parent.parent end r=w.parent.parent end end,0,0,true); return x or r end
function tiles(vis) local t={}; walk(root(),function(w,x,y,v) if w.class=='Button' and w.slot and w.slot.w==92 and w.slot.h==100 and v then t[#t+1]={w=w,x=x,y=y} end end,0,0,true); return t end
function name(t) local r={}; walk(t.w,function(w) if w.str then r[#r+1]=w.str end end,0,0,true); return table.concat(r,'/') end
