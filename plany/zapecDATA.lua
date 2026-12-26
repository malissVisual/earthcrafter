-- spočítá DATA z plánků
local Z=game.ReplicatedStorage.Zakladna:Clone() Z.Name="ZkouskaZak3" Z.Parent=game.ReplicatedStorage
local rows,info={},{}
local ok,err=pcall(function()
	local St=require(Z.Stavitel)
	local function n(v) return string.format("%.4g",math.round(v*100)/100) end
	for id,m in META do
		local p=require(Z.Plany[id]) local r=St.make(p,CFrame.new(),0)
		local lo,hi=Vector3.one*1e9,Vector3.one*-1e9
		local digs,waters={},{}
		for _,st in r.stages do
			for _,q in st.pieces do
				local ps=q:IsA("Model") and q:GetDescendants() or {q}
				for _,part in ps do if part:IsA("BasePart") then
					local c,s=part.CFrame,part.Size/2
					local e=Vector3.new(math.abs(c.RightVector.X)*s.X+math.abs(c.UpVector.X)*s.Y+math.abs(c.LookVector.X)*s.Z,math.abs(c.RightVector.Y)*s.X+math.abs(c.UpVector.Y)*s.Y+math.abs(c.LookVector.Y)*s.Z,math.abs(c.RightVector.Z)*s.X+math.abs(c.UpVector.Z)*s.Y+math.abs(c.LookVector.Z)*s.Z)
					lo=lo:Min(c.Position-e) hi=hi:Max(c.Position+e)
				end end
			end
			for _,d in st.digs do local c,s=d.frame.Position,d.size/2 table.insert(digs,{c.X-s.X,c.Z-s.Z,c.X+s.X,c.Z+s.Z,s.Y-c.Y}) end
			for _,d in st.waters do local c,s=d.frame.Position,d.size/2 table.insert(waters,{c.X-s.X,c.Z-s.Z,c.X+s.X,c.Z+s.Z,c.Y-s.Y,c.Y+s.Y}) end
		end
		local rot=180
		if id=="fishing_dock" then rot=0 digs={{-9,-12,9,1,5}} waters={{-9.5,-12.5,9.5,1.5,-5,-0.9}} end
		if #digs==0 then digs={{-p.size.X/2,-p.size.Z/2,p.size.X/2,p.size.Z/2,2}} end
		local dl,dh,deep=Vector2.new(1e9,1e9),Vector2.new(-1e9,-1e9),0
		for _,d in digs do dl=dl:Min(Vector2.new(d[1],d[2])) dh=dh:Max(Vector2.new(d[3],d[4])) deep=math.max(deep,d[5]) end
		local slab=m[5]
		local s=math.min(1,39.4/(hi.X-lo.X),35/(hi.Z-lo.Z),36/(dh.X-dl.X),28/(dh.Y-dl.Y),slab and 1 or 11/deep)
		s=math.floor(s*1000)/1000
		if slab then for _,d in digs do d[5]=2/s end end
		local k=rot==180 and -1 or 1
		local function span(a,b) a,b=a*s*k,b*s*k return math.min(a,b),math.max(a,b) end
		local bx0,bx1=span(lo.X,hi.X) local bz0,bz1=span(lo.Z,hi.Z) local gx0,gx1=span(dl.X,dh.X) local gz0,gz1=span(dl.Y,dh.Y)
		local function shift(b0,b1,g0,g1,min,max,half) local t=math.clamp(0,min-b0,math.max(min-b0,max-b1)) if b1-b0<=max-min then t=math.clamp(0,min-b0,max-b1) end return math.clamp(t,-half-g0,half-g1) end
		local x=shift(bx0,bx1,gx0,gx1,-21,18.5,18) local z=shift(bz0,bz1,gz0,gz1,-17.5,17.5,14)
		local function rects(list,w) local o={} for _,d in list do local a,b=span(d[1],d[3]) local c,e=span(d[2],d[4]) local q={n(a+x),n(c+z),n(b+x),n(e+z)} if w then table.insert(q,n(d[5]*s)) table.insert(q,n(d[6]*s)) else table.insert(q,n(d[5]*s)) end table.insert(o,"{ "..table.concat(q,", ").." }") end return "{ "..table.concat(o,", ").." }" end
		table.insert(rows,{m[1],string.format('\t%s = {\n\t\torder = %d, stars = %d, name = %q, info = %q,\n\t\ts = %s, x = %s, z = %s, rot = %d,%s\n\t\tdigs = %s,\n\t\twaters = %s,\n\t},',id,m[1],m[2],m[3],m[4],s,n(x),n(z),rot,slab and string.format(" slab = %q,",slab) or "",rects(digs),rects(waters,true))})
		table.insert(info,{m[1],id.." s"..s.." x "..n(bx0+x).." .. "..n(bx1+x).." z "..n(bz0+z).." .. "..n(bz1+z).." vys "..n(hi.Y*s)})
		task.wait()
	end
end)
Z:Destroy() assert(ok,err)
table.sort(rows,function(a,b) return a[1]<b[1] end) table.sort(info,function(a,b) return a[1]<b[1] end)
local t={} for i,v in rows do t[i]=v[2] end local DATA_TEXT="local DATA = {\n"..table.concat(t,"\n").."\n}"
for i,v in info do t[i]=v[2] end local INFO=table.concat(t,"\n")
