-- Kappa — Saga de Rafael (Roblox), cliente.
-- Tudo o que é vivo roda aqui (jogo para um jogador): Rafael, criaturas, ciclo do rio,
-- interface, modo foto e caderno de campo. O terreno vem do servidor.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer

-- diagnóstico: qualquer erro aparece na tela (o jogador não vê o console do Roblox no celular)
local diagGui = Instance.new("ScreenGui")
diagGui.Name = "KappaDiagnostico"
diagGui.ResetOnSpawn = false
diagGui.DisplayOrder = 100
diagGui.Parent = player:WaitForChild("PlayerGui")
local diag = Instance.new("TextLabel")
diag.Size = UDim2.new(1, -20, 0, 0)
diag.AutomaticSize = Enum.AutomaticSize.Y
diag.Position = UDim2.new(0, 10, 1, -10)
diag.AnchorPoint = Vector2.new(0, 1)
diag.BackgroundColor3 = Color3.fromRGB(90, 20, 16)
diag.TextColor3 = Color3.new(1, 1, 1)
diag.Font = Enum.Font.Code
diag.TextSize = 14
diag.TextWrapped = true
diag.TextXAlignment = Enum.TextXAlignment.Left
diag.Visible = false
diag.Parent = diagGui
local function showErr(msg)
	diag.Text = "Erro (v0.1.1): " .. tostring(msg)
	diag.Visible = true
end

local function main()
	-- moldes, animações e colisões das criaturas ficam nesta tabela: o Luau tem um teto de registradores
	-- por função, e main() já tem muitas variáveis locais
	local rig = {}
local camera = workspace.CurrentCamera
local S = 3 -- studs por metro

-- ================================================================ utilidades
local seed = 1234567
local function rnd() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end
local function R(a, b) return a + (b - a) * rnd() end
local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
local function lerp(a, b, t) return a + (b - a) * t end
local TAU = math.pi * 2
local function hash(x, z) local v = math.sin(x * 127.1 + z * 311.7) * 43758.5453 return v - math.floor(v) end
local function noise(x, z)
	local xi, zi = math.floor(x), math.floor(z)
	local fx, fz = x - xi, z - zi
	local sx, sz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
	local a, b, c, d = hash(xi, zi), hash(xi + 1, zi), hash(xi, zi + 1), hash(xi + 1, zi + 1)
	local ab = a + (b - a) * sx
	local cd = c + (d - c) * sx
	return (ab + (cd - ab) * sz) * 2 - 1
end
local function cxAt(z) return 60 * math.sin(z / 130) + 18 * math.sin(z / 47 + 1) end   -- o Merbos: curvas largas
local function hwAt(z) return 34 + 10 * math.sin(z / 80 + 2) + 4 * math.sin(z / 23) end   -- 50 a 95 m de largura
local H
local function H0(x, z)
	local d, w = math.abs(x - cxAt(z)), hwAt(z)
	local n = noise(x * 0.07, z * 0.07) * 0.9 + noise(x * 0.23, z * 0.23) * 0.35
	if d < w then
		local t = d / w
		local extra = 0
		if t > 0.85 then extra = n * 0.3 end
		return -7.6 * math.pow(1 - t * t, 0.7) - 0.35 + n * 0.5 * (1 - t) + extra
	end
	return -0.35 + math.min(3.2, (d - w) * 0.42) + n * (0.6 + math.min(1, (d - w) * 0.05))
end
-- o mapa além do trecho do rio: rio abaixo, o estuário e o mar raso (de água salgada, que as tartarugas
-- ainda não toleram); nas laterais e rio acima, o chão sobe até os paredões de pedra
local Z_MAR = 470
H = function(x, z)
	local h = H0(x, z)
	local ax = math.abs(x)
	if ax > 215 then h = h + (ax - 215) * 0.35 end
	if z < -505 then h = h + (-505 - z) * 0.35 * math.min(1, math.abs(x - cxAt(z)) / (hwAt(z) + 6)) end
	if z > Z_MAR then
		local f = math.min(1, (z - Z_MAR) / 75)
		f = f * f * (3 - 2 * f)
		local n = noise(x * 0.05, z * 0.05)
		h = h + (-4.2 + n * 0.5 - h) * f
	end
	return h
end
local ZMIN, ZMAX, XMIN, XMAX = -450, 450, -200, 200   -- o trecho do rio onde vivem os bichos
-- até onde se pode ir: as planícies, o pé dos paredões e o mar (rio abaixo)
rig.LIM, rig.Z_MAR = {x0 = -246, x1 = 246, z0 = -538, z1 = 565}, Z_MAR
local function V(x, y, z) return Vector3.new(x, y, z) end
local function W(v) return v * S end -- metros -> studs
-- chão de verdade: o terreno de voxels do Roblox arredonda a função H; um raio para baixo acha a
-- superfície real (ignorando a água), para patas e câmera não afundarem
local rayTerreno = RaycastParams.new()
rayTerreno.FilterType = Enum.RaycastFilterType.Include
rayTerreno.FilterDescendantsInstances = {workspace.Terrain}
rayTerreno.IgnoreWater = true
local function chao(x, z)
	local h = H(x, z)
	local r = workspace:Raycast(Vector3.new(x * S, (h + 5) * S, z * S), Vector3.new(0, -12 * S, 0), rayTerreno)
	if r then return r.Position.Y / S end
	return h
end
-- o ponto mais alto sob as quatro patas (hx, hz: meia largura e meio comprimento entre as patas)
local function chaoPes(x, z, yaw, hx, hz)
	local c, s = math.cos(yaw), math.sin(yaw)
	local m = chao(x, z)
	for _, q in ipairs({{hx, hz}, {-hx, hz}, {hx, -hz}, {-hx, -hz}}) do
		m = math.max(m, chao(x + q[1] * c + q[2] * s, z - q[1] * s + q[2] * c))
	end
	return m
end
-- obstáculos (taboas lenhosas, árvores, Jacintos, rochas) numa grade de 4 m. Taboas e juncos macios não
-- barram ninguém; e cada obstáculo tem um topo, para o observador poder passar por cima
local obst = {}
-- topo (opcional): altura do alto do obstáculo; quem passa por cima dele (nadando) não é barrado
-- posterior: obstáculo de uma planta que ainda não existe na semeadura (Episódio I): não barra ninguém
local function addObst(x, z, r, topo, posterior)
	local k = math.floor(x / 4) .. "," .. math.floor(z / 4)
	obst[k] = obst[k] or {}
	table.insert(obst[k], {x, z, r, topo, posterior})
end
local function sairObst(pos, r)
	local cx, cz = math.floor(pos.X / 4), math.floor(pos.Z / 4)
	for i = -1, 1 do
		for j = -1, 1 do
			local l = obst[(cx + i) .. "," .. (cz + j)]
			if l then
				for _, o in ipairs(l) do
					local dx, dz = pos.X - o[1], pos.Z - o[2]
					local d = math.sqrt(dx * dx + dz * dz)
					local m = o[3] + r
					if d < m and d > 1e-3 and (not o[4] or pos.Y < o[4]) and not (o[5] and rig.semeadura) then pos = Vector3.new(o[1] + dx / d * m, pos.Y, o[2] + dz / d * m) end
				end
			end
		end
	end
	return pos
end

-- ================================================================ caderno (textos do dossiê)
local ESP = require(script:WaitForChild("Textos"))
local ESPmap = {}
for _, e in ipairs(ESP) do ESPmap[e.id] = e end
local caderno = {rafael = true}

-- ================================================================ modelos feitos de peças
local world = Instance.new("Folder")
world.Name = "KappaCliente"
world.Parent = workspace

local function newModel(name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = world
	return {model = m, parts = {}, offs = {}, base = {}, anim = {}, cf = CFrame.new(), visible = true}
end
local function addPart(mdl, kind, size, color, off, material)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if kind == "ell" then
		p.Size = size * S
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	elseif kind == "cyl" then
		p.Shape = Enum.PartType.Cylinder
		p.Size = size * S
	elseif kind == "wedge" then
		p:Destroy()
		p = Instance.new("WedgePart")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = material or Enum.Material.SmoothPlastic
		p.Color = color
		p.Size = size * S
	else
		p.Size = size * S
	end
	p.Parent = mdl.model
	table.insert(mdl.parts, p)
	local o = off or CFrame.new()
	table.insert(mdl.offs, o)
	table.insert(mdl.base, o)
	return #mdl.parts
end
local function OFF(x, y, z, rx, ry, rz) return CFrame.new(x * S, y * S, z * S) * CFrame.Angles(rx or 0, ry or 0, rz or 0) end
-- parte animada: gira em torno de um pivô
local function animPart(mdl, idx, pivot)
	mdl.anim[idx] = {pivot = pivot, loc = pivot:Inverse() * mdl.base[idx]}
end
local function setAnim(mdl, idx, rot)
	local a = mdl.anim[idx]
	mdl.offs[idx] = a.pivot * rot * a.loc
end
local function setVisible(mdl, on)
	if mdl.eraOculto then on = false end   -- Episódio I: espécies que ainda não existem
	if mdl.visible == on then return end
	mdl.visible = on
	if on then mdl.model.Parent = world else mdl.model.Parent = nil end
end
-- todas as peças visíveis são movidas juntas no fim do quadro
local moveParts, moveCFs = {}, {}
local function pose(mdl, cf)
	mdl.cf = cf
	if not mdl.visible then return end
	for i, p in ipairs(mdl.parts) do
		moveParts[#moveParts + 1] = p
		moveCFs[#moveCFs + 1] = cf * mdl.offs[i]
	end
end

require(script:WaitForChild("Provisorios"))({V = V, OFF = OFF, R = R, TAU = TAU, newModel = newModel, addPart = addPart, animPart = animPart}, rig)

-- ---------------------------------------------------------------- plantas (estáticas)
local plantFolder = Instance.new("Folder")
plantFolder.Name = "Plantas"
plantFolder.Parent = world
-- Desempenho: o cenário parado (plantas, pedras, modelos da loja) fica em blocos de 32 m; o que está a
-- mais de ~130 m da câmera sai do mundo (Parent = nil) e volta quando ela se aproxima. A cada 2 s, o que
-- foi plantado de novo entra num bloco; a cada 0,4 s, os blocos conferem a distância.
rig.decor = {blocos = {}, visto = {}}
function rig.registrarDecor()
	local D = rig.decor
	for _, o in ipairs(plantFolder:GetChildren()) do
		if not D.visto[o] and not o:IsA("Folder") then
			local p
			if o:IsA("BasePart") then p = o.Position
			elseif o:IsA("Model") then local ok, cf = pcall(function() return o:GetPivot() end) if ok then p = cf.Position end end
			if p then
				D.visto[o] = true
				local k = math.floor(p.X / (32 * S)) .. "," .. math.floor(p.Z / (32 * S))
				local b = D.blocos[k]
				if not b then
					b = {c = Vector3.new((math.floor(p.X / (32 * S)) + 0.5) * 32 * S, 0, (math.floor(p.Z / (32 * S)) + 0.5) * 32 * S), itens = {}, on = true}
					D.blocos[k] = b
				end
				b.itens[#b.itens + 1] = o
				if not b.on then o.Parent = nil end
			end
		end
	end
end
function rig.cullDecor()
	local cam = camera.CFrame.Position
	local c2 = Vector3.new(cam.X, 0, cam.Z)
	for _, b in pairs(rig.decor.blocos) do
		local d = (b.c - c2).Magnitude / S
		local on = d < (b.on and 140 or 125)   -- folga, para não piscar na borda
		if on ~= b.on or b.era ~= rig.semeadura then
			b.on, b.era = on, rig.semeadura
			for _, o in ipairs(b.itens) do
				local ver = on and not (rig.semeadura and o:GetAttribute("posterior"))
				if (o.Parent ~= nil) ~= ver then pcall(function() o.Parent = ver and plantFolder or nil end) end
			end
		end
	end
end
task.spawn(function()
	local n = 0
	while true do
		task.wait(0.4)
		n = n + 1
		if n % 5 == 0 then rig.registrarDecor() end
		rig.cullDecor()
	end
end)
local function staticPart(kind, size, color, cf, material)
	local p
	if kind == "wedge" then p = Instance.new("WedgePart") else p = Instance.new("Part") end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	if kind == "cyl" then p.Shape = Enum.PartType.Cylinder end
	p.Size = size * S
	if kind == "ell" then local m = Instance.new("SpecialMesh") m.MeshType = Enum.MeshType.Sphere m.Parent = p end
	p.CFrame = cf
	p.Parent = plantFolder
	return p
end
local function at(x, y, z) return CFrame.new(x * S, y * S, z * S) end
local fixedEnts = {}
-- juncos e taboas lenhosas: os lugares são sorteados agora; as plantas são montadas
-- quando o servidor avisar se os modelos da Creator Store carregaram
local juncoSpots = {}
for i = 1, 700 do
	local z = R(ZMIN + 4, ZMAX - 4)
	local side = (rnd() < 0.5) and -1 or 1
	local x = cxAt(z) + side * (hwAt(z) + R(-2.5, 9))
	local tall, lean, yaw, pick = R(3.5, 7.5), R(-0.12, 0.12), R(0, TAU), rnd()
	if x > XMIN + 2 and x < XMAX - 2 then
		juncoSpots[#juncoSpots + 1] = {x = x, z = z, h = H(x, z), tall = tall, lean = lean, yaw = yaw, pick = pick, i = i}
	end
end
function rig.juncoPrimitivo(sp)
	local base = at(sp.x, sp.h, sp.z) * CFrame.Angles(sp.lean, sp.yaw, sp.lean)
	staticPart("cyl", V(sp.tall, 0.2, 0.2), Color3.fromRGB(107, 98, 52), base * CFrame.new(0, sp.tall * S / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Wood)
	staticPart("cyl", V(1.1, 0.44, 0.44), Color3.fromRGB(90, 58, 32), base * CFrame.new(0, (sp.tall - 0.2) * S, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Fabric)
end
-- coloca uma cópia do modelo com a base no chão e a altura pedida (em metros)
-- marca um modelo do cenário como de uma era posterior (some no Episódio I, na semeadura)
function rig.marcarPosterior(ok, m) if ok and m and m.SetAttribute then m:SetAttribute("posterior", true) end return ok, m end
function rig.plantarModelo(template, x, groundY, z, alturaM, yaw, lean)
	local m = template:Clone()
	local _, size = m:GetBoundingBox()
	if size.Y > 0.01 then pcall(function() m:ScaleTo(m:GetScale() * (alturaM * S) / size.Y) end) end
	m:PivotTo(CFrame.new(x * S, groundY * S, z * S) * CFrame.Angles(lean, yaw, lean))
	local cf, sz = m:GetBoundingBox()
	local bottom = cf.Position.Y - sz.Y / 2
	m:PivotTo(m:GetPivot() + Vector3.new(0, groundY * S - bottom - 0.2, 0))
	m.Parent = plantFolder
	return m
end
task.spawn(function()
	local t0 = os.clock()
	while workspace:GetAttribute("ModelosProntos") == nil and os.clock() - t0 < 60 do task.wait(0.5) end
	local pasta = game:GetService("ReplicatedStorage"):FindFirstChild("ModelosKappa")
	local taboas, juncos, rochas, folhas, arvores = {}, {}, {}, {}, {}
	rig.lenhosas = {}   -- taboas e juncos lenhosos esculpidos (o taboal da lâmina do dossiê)
	if pasta then
		for _, m in ipairs(pasta:GetChildren()) do
			local tp = m:GetAttribute("tipo")
			if tp == "taboa" then taboas[#taboas + 1] = m
			elseif tp == "junco" then juncos[#juncos + 1] = m
			elseif tp == "rocha" then rochas[#rochas + 1] = m
			elseif tp == "folha" then folhas[#folhas + 1] = m
			elseif tp == "arvore" then arvores[#arvores + 1] = m
			elseif tp == "lenhosa" then table.insert(rig.lenhosas, m) end
		end
	end
	local erro = workspace:GetAttribute("ModelosErro")
	if erro then showErr("Aviso (modelos da loja): " .. erro) end
	for n, sp in ipairs(juncoSpots) do   -- taboas e juncos macios: dobram e deixam passar (sem colisão)
		local ok = false
		-- touceiras de juncos (pesadas): só uma a cada 8 lugares, na beira da água
		if #juncos > 0 and sp.i % 8 == 0 and sp.h < 0.6 then
			ok = pcall(rig.plantarModelo, juncos[(sp.i % #juncos) + 1], sp.x, sp.h, sp.z, sp.tall * 0.7, sp.yaw, 0)
		elseif #taboas > 0 then
			ok = pcall(rig.plantarModelo, taboas[math.floor(sp.pick * #taboas) + 1], sp.x, sp.h, sp.z, sp.tall, sp.yaw, sp.lean)
		end
		if not ok then rig.juncoPrimitivo(sp) end
		if n % 40 == 0 then task.wait() end
	end
	-- rochas com musgo: metade nas margens, metade no leito do rio
	if #rochas > 0 then
		for k = 1, 80 do
			local z = R(ZMIN + 6, ZMAX - 6)
			local x
			if k % 2 == 0 then
				x = cxAt(z) + ((rnd() < 0.5) and -1 or 1) * (hwAt(z) + R(-1, 6))
			else
				x = cxAt(z) + R(-0.7, 0.7) * hwAt(z)
			end
			if x > XMIN + 3 and x < XMAX - 3 then
				-- escala pela altura, mede a base REAL (rochas largas passam do raio estimado) numa
				-- grade 5x5 sob a caixa da rocha e apoia no ponto mais baixo, afundando um pouco;
				-- em encosta íngreme demais, desiste do lugar
				pcall(function()
					local alt = R(0.8, 3.2)
					local m = rochas[math.floor(rnd() * #rochas) + 1]:Clone()
					local _, size = m:GetBoundingBox()
					if size.Y > 0.01 then m:ScaleTo(m:GetScale() * (alt * S) / size.Y) end
					m:PivotTo(CFrame.new(x * S, 0, z * S) * CFrame.Angles(R(-0.12, 0.12), R(0, TAU), R(-0.12, 0.12)))
					local cf, sz = m:GetBoundingBox()
					local gmin, gmax = math.huge, -math.huge
					for i = -2, 2 do
						for j = -2, 2 do
							local q = cf * Vector3.new(sz.X * 0.5 * i / 2, 0, sz.Z * 0.5 * j / 2)
							local g = H(q.X / S, q.Z / S)
							gmin, gmax = math.min(gmin, g), math.max(gmax, g)
						end
					end
					if gmax - gmin > alt * 1.2 then m:Destroy() return end
					local bottom = cf.Position.Y - sz.Y / 2
					m:PivotTo(m:GetPivot() + Vector3.new(0, (gmin - alt * 0.12) * S - bottom, 0))
					m.Parent = plantFolder
					-- todas barram a passagem (no leito também), menos para quem nada por cima delas
					addObst(x, z, math.max(sz.X, sz.Z) / S * 0.42, gmin - alt * 0.12 + sz.Y / S + 0.2)
				end)
			end
			if k % 6 == 0 then task.wait() end
		end
	end
	-- o taboal lenhoso (Episódio VII): juncos e taboas que viraram árvores, como pinheiros.
	-- Uma floresta densa num trecho do rio e árvores esparsas no resto das margens.
	if #rig.lenhosas > 0 or #arvores > 0 then
		local soltas, manchas = {}, {}
		for _, a in ipairs(arvores) do
			local _, sz = a:GetBoundingBox()
			if math.max(sz.X, sz.Z) > sz.Y * 2.5 then manchas[#manchas + 1] = a else soltas[#soltas + 1] = a end
		end
		local function lugarEmTerra(zmin, zmax, dmin, dmax)
			for _ = 1, 12 do
				local z = R(zmin, zmax)
				local x = cxAt(z) + ((rnd() < 0.5) and -1 or 1) * (hwAt(z) + R(dmin, dmax))
				if x > XMIN + 3 and x < XMAX - 3 and H(x, z) > 0.3 then return x, z end
			end
			return nil
		end
		-- taboais lenhosos esculpidos: um denso (onde ficava a floresta) e dois bosques menores
		local L = rig.lenhosas
		local bosques = {{180, 380, 8, 40, 90}, {-300, -210, 6, 30, 30}, {-60, 30, 6, 30, 26}}
		for _, bq in ipairs(bosques) do
			for k = 1, ((#L > 0) and bq[5] or 0) do
				local x, z = lugarEmTerra(bq[1], bq[2], bq[3], bq[4])
				if x then
					local g, alt = math.min(H(x, z), H(x + 0.8, z), H(x - 0.8, z), H(x, z + 0.8), H(x, z - 0.8)) - 0.05, R(7.5, 12.5)
					addObst(x, z, 0.6, g + alt * 0.92, true)   -- o caule lenhoso barra; por cima da espiga, passa-se
					rig.marcarPosterior(pcall(rig.plantarModelo, L[math.floor(rnd() * #L) + 1], x, g, z, alt, R(0, TAU), R(-0.05, 0.05)))
				end
				if k % 5 == 0 then task.wait() end
			end
		end
		if #soltas > 0 then
			-- árvores da loja (3256343670): esparsas pelas margens; sem os lenhosos, fazem também a floresta densa
			for k = 1, ((#L > 0) and 30 or 80) do   -- poucas árvores: o celular sente o peso de cada uma
				local denso = #L == 0 and k <= 45
				local x, z
				if denso then x, z = lugarEmTerra(180, 380, 8, 40) else x, z = lugarEmTerra(ZMIN + 8, ZMAX - 8, 10, 45) end
				if x then
					local g, alt = math.min(H(x, z), H(x + 0.8, z), H(x - 0.8, z), H(x, z + 0.8), H(x, z - 0.8)) - 0.1, R(7, 12.5)
					addObst(x, z, 0.55, g + alt * 0.7, true)   -- o tronco barra até a copa
					rig.marcarPosterior(pcall(rig.plantarModelo, soltas[math.floor(rnd() * #soltas) + 1], x, g, z, alt, R(0, TAU), R(-0.06, 0.06)))
				end
				if k % 5 == 0 then task.wait() end
			end
		end
		for k = 1, ((#L > 0) and 0 or math.min(6, #manchas * 3)) do   -- manchas prontas do pacote, só sem os lenhosos
			local x, z = lugarEmTerra(90, 435, 15, 50)
			if x then
				pcall(function()
					local m = manchas[(k - 1) % #manchas + 1]:Clone() m:SetAttribute("posterior", true)
					local _, sz = m:GetBoundingBox()
					m:ScaleTo(m:GetScale() * (30 * S) / math.max(sz.X, sz.Z))
					m:PivotTo(CFrame.new(x * S, H(x, z) * S, z * S) * CFrame.Angles(0, R(0, TAU), 0))
					local cf, sz2 = m:GetBoundingBox()
					m:PivotTo(m:GetPivot() + Vector3.new(0, H(x, z) * S - (cf.Position.Y - sz2.Y / 2) - 0.3, 0))
					m.Parent = plantFolder
				end)
			end
			task.wait()
		end
	end
	-- vitórias-régias flutuando junto às margens, onde a água é mais calma
	if #folhas > 0 then
		for k = 1, 120 do
			local z = R(ZMIN + 6, ZMAX - 6)
			local x = cxAt(z) + ((rnd() < 0.5) and -1 or 1) * hwAt(z) * R(0.55, 0.95)
			if H(x, z) < -0.8 then
				pcall(function()
					local m = folhas[math.floor(rnd() * #folhas) + 1]:Clone()
					local _, size = m:GetBoundingBox()
					local larg = math.max(size.X, size.Z)
					if larg > 0.01 then m:ScaleTo(m:GetScale() * (R(1.6, 3.2) * S) / larg) end
					m:PivotTo(CFrame.new(x * S, 0, z * S) * CFrame.Angles(0, R(0, TAU), 0))
					local cf, sz = m:GetBoundingBox()
					m:PivotTo(m:GetPivot() + Vector3.new(0, 0.05 - (cf.Position.Y - sz.Y / 2), 0))
					m.Parent = plantFolder
				end)
			end
			if k % 10 == 0 then task.wait() end
		end
	end
end)
-- Lírios-Lança perto das margens
for i = 1, 450 do
	local z = R(ZMIN + 5, ZMAX - 5)
	local side = (rnd() < 0.5) and -1 or 1
	local x = cxAt(z) + side * hwAt(z) * R(0.45, 0.95)
	local h = H(x, z)
	if h < -1 then
		staticPart("cyl", V(0.9 - h, 0.16, 0.16), Color3.fromRGB(138, 160, 64), at(x, (h + 0.9) / 2, z) * CFrame.Angles(0, 0, math.rad(90)))
		for k = 1, 2 do
			staticPart("cyl", V(0.05, 1.1, 1.1), Color3.fromRGB(95, 138, 50), at(x + R(-1.4, 1.4), 0.04, z + R(-1.4, 1.4)) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Grass)
		end
		if i % 12 == 0 then fixedEnts[#fixedEnts + 1] = {sp = "lirio", pos = V(x, 0.6, z)} end
	end
end
-- Soberanas do Pântano: plantas aquáticas gigantes (lâmina do dossiê). Um emaranhado de caules
-- escuros e finos sobe do leito até acima da água, onde ficam a coroa de folhas e as flores roxas.
function rig.cylBetween(a, b, r, color, material)
	local d = b - a
	local L = d.Magnitude
	if L < 0.01 then return end
	staticPart("cyl", V(L, r * 2, r * 2), color, CFrame.lookAt(W((a + b) / 2), W(b)) * CFrame.Angles(0, math.rad(90), 0), material or Enum.Material.SmoothPlastic)
end
local CAULE, RAIZ, FOLHA_S, FLOR = Color3.fromRGB(28, 40, 28), Color3.fromRGB(52, 28, 50), Color3.fromRGB(40, 84, 40), Color3.fromRGB(196, 92, 200)
local nSob = 0
local soberanasPos = {}
local sobFolder = Instance.new("Folder")   -- as Soberanas provisórias (peças simples) ficam juntas, para sumir
sobFolder.Name = "SoberanasProvisorias"    -- quando o modelo esculpido carregar
sobFolder.Parent = world
local pastaPlantas = plantFolder
plantFolder = sobFolder
for i = 0, 40 do
	if nSob >= 18 then break end
	local z = ZMIN + 10 + (i / 40) * (ZMAX - ZMIN - 20) + R(-3, 3)
	local side = (i % 2 == 1) and 1 or -1
	local x = cxAt(z) + side * hwAt(z) * R(0.42, 0.7)
	local h = H(x, z)
	if h < -2.5 then
		nSob = nSob + 1
		soberanasPos[#soberanasPos + 1] = V(x, h, z)
		local top = R(5, 7)
		local crown = V(x + R(-0.5, 0.5), top, z + R(-0.5, 0.5))
		for k = 1, 10 do
			local a0 = R(0, TAU)
			local r0 = R(0.4, 1.8)
			local p0 = V(x + math.cos(a0) * r0, h, z + math.sin(a0) * r0)
			local p1 = V(x + math.cos(a0 + R(-1.2, 1.2)) * r0 * 0.9, h * 0.45 + R(-0.5, 0.5), z + math.sin(a0 + R(-1.2, 1.2)) * r0 * 0.9)
			local p2 = V(x + R(-0.8, 0.8), R(0.5, 2), z + R(-0.8, 0.8))
			local p3 = crown + V(R(-0.4, 0.4), R(-1.2, -0.3), R(-0.4, 0.4))
			local rr = R(0.07, 0.13)
			rig.cylBetween(p0, p1, rr, CAULE)
			rig.cylBetween(p1, p2, rr * 0.9, CAULE)
			rig.cylBetween(p2, p3, rr * 0.8, CAULE)
		end
		for k = 1, 6 do   -- raízes pretas e roxas no leito
			local a0 = R(0, TAU)
			rig.cylBetween(V(x, h + 0.2, z), V(x + math.cos(a0) * R(1.5, 3), h - 0.1, z + math.sin(a0) * R(1.5, 3)), 0.12, RAIZ, Enum.Material.Wood)
		end
		for l = 0, 5 do   -- coroa de folhas
			local a0 = l / 6 * TAU + R(0, 0.5)
			staticPart("ell", V(3.6, 0.18, 1.1), FOLHA_S, CFrame.new(W(crown)) * CFrame.Angles(0, -a0, 0) * CFrame.new(1.6 * S, R(-0.6, 0.2) * S, 0) * CFrame.Angles(0, 0, R(-0.45, -0.15)), Enum.Material.Grass)
		end
		for f = 1, 3 do   -- umbelas de flores roxas (é uma asclépia)
			local c = crown + V(R(-0.8, 0.8), R(0.2, 0.8), R(-0.8, 0.8))
			for q = 1, 3 do staticPart("ell", V(0.45, 0.45, 0.45), FLOR, CFrame.new(W(c + V(R(-0.3, 0.3), R(-0.1, 0.2), R(-0.3, 0.3))))) end
		end
		for q = 1, 4 do   -- folhas flutuando em volta
			staticPart("cyl", V(0.05, 1.3, 1.3), FOLHA_S, at(x + R(-3, 3), 0.04, z + R(-3, 3)) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Grass)
		end
		fixedEnts[#fixedEnts + 1] = {sp = "soberana", pos = V(x, 5, z)}
	end
end
plantFolder = pastaPlantas
-- Miriofilo de Gavinhas no leito
for i = 1, 600 do
	local z = R(ZMIN + 5, ZMAX - 5)
	local x = cxAt(z) + R(-1, 1) * hwAt(z) * 0.8
	local h = H(x, z)
	if h < -2 then
		local t = R(1.5, math.min(4.5, -h - 0.8))
		staticPart("box", V(0.25, t, 0.08), Color3.fromRGB(63, 107, 58), at(x, h + t / 2, z) * CFrame.Angles(R(-0.25, 0.25), R(0, TAU), R(-0.25, 0.25)), Enum.Material.Grass)
	end
end

-- ================================================================ tapete da floração
local CELL = 3.2   -- células do tapete (o rio é grande: 3,2 m mantém o número de peças baixo)
local cells, cellMap = {}, {}
for z = ZMIN + 2, ZMAX - 2, CELL do
	for x = XMIN + 2, XMAX - 2, CELL do
		if H(x, z) < -0.9 then cells[#cells + 1] = {x = x, z = z, ord = rnd(), hole = false, cleared = 0} end
	end
end
table.sort(cells, function(a, b) return a.ord < b.ord end)
local padFolder = Instance.new("Folder")
padFolder.Name = "Tapete"
padFolder.Parent = world
for i, c in ipairs(cells) do
	c.i = i
	cellMap[math.floor(c.x / CELL + 0.5) .. "," .. math.floor(c.z / CELL + 0.5)] = c
	local f = rnd()
	local col = Color3.new(0.2 + 0.08 * f, 0.33 + 0.1 * f, 0.12 + 0.04 * f)
	if f > 0.95 then col = Color3.new(0.74, 0.58, 0.68) end
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.15, CELL * 1.12 * S, CELL * 1.12 * S)
	p.Material = Enum.Material.Grass
	p.Color = col
	p.CFrame = at(c.x + R(-0.2, 0.2), 0.05, c.z + R(-0.2, 0.2)) * CFrame.Angles(0, R(0, TAU), math.rad(90))
	p.Transparency = 1
	p.Parent = padFolder
	c.part = p
	c.shown = false
end
local function cellAt(x, z) return cellMap[math.floor(x / CELL + 0.5) .. "," .. math.floor(z / CELL + 0.5)] end
local padCount, bloom = 0, 0
-- só desenha as folhas perto da câmera (c.perto, atualizado a cada 0,4 s); a lógica do tapete vale no rio todo
local function aplicarCell(c)
	local vis = (c.shown == true) and (c.perto ~= false)
	if vis == c.vis then return end
	c.vis = vis
	c.part.Parent = vis and padFolder or nil   -- fora da cena: nem Decal aparece, nem pesa
	if c.modelos then for _, m in ipairs(c.modelos) do m.Parent = vis and padFolder or nil end end
end
local function refreshCell(c)
	local on = c.i <= padCount and not c.hole and c.cleared <= 0
	if on ~= c.shown then
		c.shown = on
		c.part.Transparency = (on and not c.marcador) and 0 or 1
	end
	aplicarCell(c)
end
task.spawn(function()
	while true do
		task.wait(0.4)
		local cp = camera.CFrame.Position / S
		local R2 = 80 * 80
		for n, c in ipairs(cells) do
			local dx, dz = c.x - cp.X, c.z - cp.Z
			c.perto = dx * dx + dz * dz < R2
			aplicarCell(c)
			if n % 500 == 0 then task.wait() end
		end
	end
end)
local function covered(x, z)
	local c = cellAt(x, z)
	return c ~= nil and c.i <= padCount and (not c.hole) and c.cleared <= 0
end
local function clearAround(x, z, r, t)
	local n = math.ceil(r / CELL)
	local r2 = (r + CELL * 0.5) ^ 2   -- conta a célula que o círculo toca, não só a que tem o centro dentro
	for iz = -n, n do
		local dz = iz * CELL
		for ix = -n, n do
			local dx = ix * CELL
			if dx * dx + dz * dz <= r2 then
				local c = cellAt(x + dx, z + dz)
				if c and not c.hole then c.cleared = t refreshCell(c) end
			end
		end
	end
end

-- ================================================================ entidades
local ents = {}
local function waterPoint(margin, minDepth)
	margin = margin or 0.7
	minDepth = minDepth or -2.5
	for k = 1, 50 do
		local z = R(ZMIN + 10, ZMAX - 10)
		local x = cxAt(z) + R(-margin, margin) * hwAt(z)
		local h = H(x, z)
		if h < minDepth then return V(x, R(h + 1, -1), z) end
	end
	return V(cxAt(0), -2, 0)
end
local threllCols = {Color3.fromRGB(200, 116, 58), Color3.fromRGB(196, 80, 42), Color3.fromRGB(63, 154, 156), Color3.fromRGB(58, 160, 100)}
local schools = {}
for s = 1, 9 do
	local sc = {c = waterPoint(), tgt = waterPoint(), speed = R(1.5, 2.5), fish = {}}
	for k = 1, 10 do
		local f = {sp = "threll", m = rig.makeThrell(threllCols[(s - 1) % 4 + 1]), food = 6, alive = true, respawn = 0, off = V(R(-2, 2), R(-0.8, 0.8), R(-2, 2)), ph = R(0, TAU), pos = V(0, 0, 0)}
		sc.fish[#sc.fish + 1] = f
		ents[#ents + 1] = f
	end
	schools[#schools + 1] = sc
end
local broads = {}
for k = 1, 9 do
	local e = {sp = "broad", m = rig.makeBroad(), pos = waterPoint(), tgt = waterPoint(), food = 14, alive = true, respawn = 0, ph = R(0, TAU), yaw = 0}
	broads[#broads + 1] = e
	ents[#ents + 1] = e
end
local cupulas = {}
for k = 1, 16 do
	local p = waterPoint(0.6, -3.5)
	p = V(p.X, H(p.X, p.Z), p.Z)
	local e = {sp = "cupula", m = rig.makeCupula(), pos = p, yaw = R(0, TAU), food = 26, hp = 2, alive = true, respawn = 0}
	cupulas[#cupulas + 1] = e
	ents[#ents + 1] = e
end
local gulmars = {}
for _, gz in ipairs({{-330, -1}, {-180, 1}, {-30, -1}, {75, -1}, {200, 1}, {330, -1}}) do
	local z, side = gz[1], gz[2]
	local x = cxAt(z) + side * hwAt(z) * 0.35
	for _, c in ipairs({cellAt(x, z), cellAt(x + CELL, z), cellAt(x, z + CELL)}) do if c then c.hole = true end end
	local e = {sp = "gulmar", m = rig.makeGulmar(1), home = V(x, 0, z), pos = V(x + 1.8, 0.12, z), state = "topo", t = R(5, 15), food = 42, alive = true, respawn = 0, yaw = R(0, TAU), kids = {}}
	gulmars[#gulmars + 1] = e
	ents[#ents + 1] = e
	for k = 1, 3 do
		local kid = {sp = "gulmar", kid = true, m = rig.makeGulmar(0.35), pos = V(x, 0.05, z), food = 10, alive = true, respawn = 0, mother = e}
		e.kids[k] = kid
		ents[#ents + 1] = kid
	end
end
local tambores = {}
for _, tz in ipairs({{-380, -1}, {-240, 1}, {-90, 1}, {-30, -1}, {120, 1}, {260, -1}, {360, 1}}) do
	local z, side = tz[1], tz[2]
	local hx = cxAt(z) + side * (hwAt(z) + 11)
	local home = V(hx, H(hx, z), z)
	for k = 1, 3 do
		local p = home + V(R(-6, 6), 0, R(-6, 6))
		local e = {sp = "tambor", m = rig.makeTambor(), home = home, pos = p, tgt = p, yaw = R(0, TAU), hp = 30, alive = true, cool = 0, flee = 0, step = R(0, 6), atkT = 0, spdNow = 0, golpe = false}
		tambores[#tambores + 1] = e
		ents[#ents + 1] = e
	end
end
-- Urfa: uma família (2 adultos, 2 jovens adultos com espinhos, 2 filhotes). Corpo provisório até o
-- modelo esculpido carregar.
function rig.makeUrfa(esc, pel)
	local m = newModel("Urfa")
	local casco = (pel == "bege") and Color3.fromRGB(167, 151, 127) or Color3.fromRGB(93, 101, 115)
	local pele = (pel == "bege") and Color3.fromRGB(143, 133, 116) or Color3.fromRGB(98, 100, 104)
	addPart(m, "ell", V(2.1, 1.5, 3.0) * esc, casco, OFF(0, 1.7 * esc, 0))
	addPart(m, "ell", V(0.6, 0.5, 0.8) * esc, pele, OFF(0, 1.95 * esc, 2.1 * esc))
	for _, q in ipairs({{-0.85, 1}, {0.85, 1}, {-0.85, -1}, {0.85, -1}}) do
		addPart(m, "cyl", V(1.3 * esc, 0.55 * esc, 0.55 * esc), pele, OFF(q[1] * esc, 0.65 * esc, q[2] * esc, 0, 0, math.rad(90)))
	end
	return m
end
local urfas = {}
local urfaG = {ph = 0, lado = -1, modo = "pasto", dueloT = 25, duelo = 0}
do
	local z0 = 285
	urfaG.c = V(cxAt(z0) + urfaG.lado * (hwAt(z0) + 7), 0, z0)
	for k, d in ipairs({{1, true, V(0, 0, 0)}, {1, true, V(4, 0, -3.5)}, {0.85, true, V(-3.5, 0, 3)}, {0.85, true, V(3, 0, 4)},
			{0.45, false, V(1.6, 0, 1.4)}, {0.45, false, V(-1.4, 0, -2.2)}}) do
		local pel = (rnd() < 0.5) and "bege" or "cinza"
		local p = urfaG.c + d[3]
		local e = {sp = "urfa", m = rig.makeUrfa(d[1], pel), esc = d[1], espinhos = d[2], pel = pel, off = d[3], jovem = (k == 3 or k == 4),
			pos = V(p.X, H(p.X, p.Z), p.Z), yaw = R(0, TAU), step = R(0, 6), modo = "pasta", alive = true, spd = 0, roll = 0, pastaT = R(0, 10)}
		urfas[#urfas + 1] = e
		ents[#ents + 1] = e
	end
end
-- Nohu: dois machos (barcos vivos com jardim no casco) e suas fêmeas, pequenas e caçadoras
function rig.makeNohuProv(macho)
	local m = newModel(macho and "NohuMacho" or "NohuFemea")
	if macho then
		addPart(m, "ell", V(5.2, 1.4, 6.6), Color3.fromRGB(62, 87, 71), OFF(0, -0.4, 0))
		addPart(m, "ell", V(4.6, 0.3, 5.8), Color3.fromRGB(150, 190, 80), OFF(0, 0.25, 0), Enum.Material.Grass)
		addPart(m, "ell", V(1.4, 1.2, 4.0), Color3.fromRGB(62, 87, 71), OFF(0, -0.8, 5.0))
	else
		addPart(m, "ell", V(1.0, 0.32, 1.3), Color3.fromRGB(46, 143, 124), OFF(0, 0, 0))
		addPart(m, "ell", V(0.22, 0.22, 1.0), Color3.fromRGB(46, 143, 124), OFF(0, 0.05, 1.0))
	end
	return m
end
local nohus = {}
for k, zc in ipairs({-300, -135, 225, 380}) do
	local x = cxAt(zc)
	local macho = {sp = "nohu", macho = true, m = rig.makeNohuProv(true), zc = zc, pos = V(x, 0, zc), yaw = 0, ph = R(0, TAU), alive = true, clearT = 0}
	local femea = {sp = "nohu", macho = false, m = rig.makeNohuProv(false), par = macho, pos = V(x + 4, -1.5, zc), yaw = 0, ph = R(0, TAU), alive = true, estado = "segue", cool = 3}
	nohus[#nohus + 1] = macho
	nohus[#nohus + 1] = femea
	ents[#ents + 1] = macho
	ents[#ents + 1] = femea
end
-- Jacintos-Palácio: torres de 3 m sobre o tapete; metade abriga uma colônia de Mariposas-lança
function rig.makeMariposaProv()
	local m = newModel("MariposaLanca")
	addPart(m, "ell", V(0.05, 0.05, 0.17), Color3.fromRGB(229, 72, 30))
	for _, sx in ipairs({-1, 1}) do addPart(m, "ell", V(0.16, 0.01, 0.12), Color3.fromRGB(208, 71, 143), OFF(sx * 0.09, 0.012, 0)) end
	return m
end
local jacintos = {}
do
	local pasta0 = plantFolder
	for k = 1, 14 do
		for _ = 1, 12 do
			local z = -430 + k * 57 + R(-12, 12)
			local x = cxAt(z) + ((k % 2 == 0) and 1 or -1) * hwAt(z) * R(0.2, 0.55)
			if H(x, z) < -1.6 then
				local jac = {x = x, z = z, colonia = (k % 2 == 1), ataque = 0, cool = 0, mariposas = {}}
				jac.prov = Instance.new("Folder")
				jac.prov.Name = "JacintoProvisorio"
				jac.prov.Parent = world
				plantFolder = jac.prov
				staticPart("cyl", V(1.8, 0.9, 0.9), Color3.fromRGB(60, 110, 45), at(x, 0.9, z) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Grass)
				staticPart("ell", V(0.5, 1.3, 0.5), Color3.fromRGB(223, 60, 207), at(x, 2.4, z))
				plantFolder = pasta0
				jac.ent = {sp = "jacinto", pos = V(x, 2, z), fixed = true, alive = true}
				fixedEnts[#fixedEnts + 1] = jac.ent
				addObst(x, z, 0.8, 3.2, true)
				if jac.colonia then
					for i = 1, 8 do
						local a, h = R(0, TAU), R(0.5, 1.5)
						local e = {sp = "mariposa", m = rig.makeMariposaProv(), jac = jac, ph = R(0, 1), alive = true, pousa = (i % 3 == 0),
							poso = V(math.cos(a) * (0.12 + 0.55 * (1 - h / 1.8)), h, math.sin(a) * (0.12 + 0.55 * (1 - h / 1.8))),
							pos = V(x, 1.5, z), yaw = 0, troca = R(5, 15)}
						jac.mariposas[#jac.mariposas + 1] = e
						ents[#ents + 1] = e
					end
				end
				jacintos[#jacintos + 1] = jac
				break
			end
		end
	end
end
-- Blundriths: centopeias de 5,5 m que andam pelo leito como um trem de carga
function rig.makeBlundrithProv()
	local m = newModel("Blundrith")
	for k = 0, 5 do addPart(m, "ell", V(1.0, 0.4, 1.0), Color3.fromRGB(217, 201, 192), OFF(0, 0.45, 2.2 - k * 0.9)) end
	return m
end
local blundriths = {}
for k, z0 in ipairs({-360, -210, 120, 330}) do
	local x0 = cxAt(z0)
	local e = {sp = "blundrith", m = rig.makeBlundrithProv(), pos = V(x0, H(x0, z0), z0), yaw = 0, trilha = {}, alive = true, ph = R(0, TAU),
		alvo = V(x0, 0, z0 + 10), estado = "anda", respT = R(10, 30), passo = 0, lift = 0}
	for i = 0, 60 do e.trilha[#e.trilha + 1] = V(x0, e.pos.Y, z0 - i * 0.12) end
	blundriths[#blundriths + 1] = e
	ents[#ents + 1] = e
end
function rig.makeGlormProv()
	local m = newModel("Glorm")
	local pele = Color3.fromRGB(36, 65, 76)
	addPart(m, "ell", V(3.2, 1.9, 4.6), pele, OFF(0, 1.5, -0.1))
	addPart(m, "ell", V(1.3, 1.1, 1.6), pele, OFF(0, 1.65, 2.9))
	addPart(m, "ell", V(0.55, 0.5, 0.9), Color3.fromRGB(220, 202, 160), OFF(0, 1.5, 3.9))
	for _, p in ipairs({{-1.25, 1.4}, {1.25, 1.4}, {-1.2, -1.6}, {1.2, -1.6}}) do
		addPart(m, "cyl", V(1.3, 0.8, 0.8), pele, OFF(p[1], 0.6, p[2]) * CFrame.Angles(0, 0, math.rad(90)))
	end
	return m
end
rig.nohus = nohus   -- as borboletas pousam no jardim dos machos
-- Lagartas-Larva-de-Bolha: colônias de sinos de mergulho no leito, perto dos ninhos da Gulmar
rig.lagartas = {}
for gi, gm in ipairs(gulmars) do
	for c = 1, 2 do
		local cx, cz
		for _ = 1, 20 do
			local a, d = R(0, TAU), R(5, 12)
			local x, z = gm.home.X + math.cos(a) * d, gm.home.Z + math.sin(a) * d
			if H(x, z) < -2.2 then cx, cz = x, z break end
		end
		if cx then
			for k = 1, 3 + (gi + c) % 2 do
				local x, z = cx + R(-1.4, 1.4), cz + R(-1.4, 1.4)
				local m = newModel("SinoDeMergulho")
				addPart(m, "ell", V(0.48, 0.46, 0.48), Color3.fromRGB(205, 225, 228), OFF(0, 0, 0), Enum.Material.Glass)
				m.parts[1].Transparency = 0.4
				m.lagarta = addPart(m, "ell", V(0.07, 0.06, 0.26), Color3.fromRGB(124, 138, 78), OFF(0, 0.04, 0))
				local e = {sp = "lagarta", m = m, pos = V(x, H(x, z), z), yaw = R(0, TAU), ph = R(0, TAU), alive = true,
					estado = "dentro", t = R(4, 30), h = 0.05}
				rig.lagartas[#rig.lagartas + 1] = e
				ents[#ents + 1] = e
			end
		end
	end
end
-- dois Glorms, cada um com o esconderijo sob as raízes de uma Soberana (ou num poço fundo)
rig.glorms = {}
for k = 1, 4 do
	local home
	local sob = soberanasPos[(k * 3) % math.max(1, #soberanasPos) + 1]
	if sob then
		for _ = 1, 20 do
			local q = sob + V(R(-6, 6), 0, R(-6, 6))
			if H(q.X, q.Z) < -2.8 then home = V(q.X, 0, q.Z) break end
		end
	end
	if not home then local p = waterPoint(0.5, -3) home = V(p.X, 0, p.Z) end
	local e = {sp = "glorm", m = rig.makeGlormProv(), pos = V(home.X, H(home.X, home.Z), home.Z), home = home, alvo = home, yaw = R(0, TAU), ph = R(0, TAU),
		alive = true, estado = "esconde", t = R(10, 40), cool = 0, atkT = 0}
	rig.glorms[#rig.glorms + 1] = e
	ents[#ents + 1] = e
end
local asas = {}
for k = 1, 10 do
	local e = {sp = "asa", m = rig.makeAsa(), ph = R(0, TAU), r = R(10, 25), h = R(6, 14), zc = R(-400, 400), sp2 = R(0.08, 0.16), alive = true, pos = V(0, 10, 0), yaw = 0}
	asas[#asas + 1] = e
	ents[#ents + 1] = e
end
local chul = {sp = "chul", m = rig.makeChul(), z = -60, dir = 1, alive = true, pos = V(0, 0, 0), clearT = 0, headPos = V(0, 0, 0)}
ents[#ents + 1] = chul
for _, f in ipairs(fixedEnts) do f.alive = true f.fixed = true ents[#ents + 1] = f end
-- Episódio I: o que já existe na semeadura. Tartaruga-aligátor, Triops (os Thrells, pequenos) e, depois que
-- os Triops se blindam, a Cúpula-do-lodo e o Broadthrell; plantas: só taboas, juncos, aguapés e ninfeias.
rig.DA_SEMEADURA = {threll = true, lirio = true}
rig.TRIOPS_BLINDADOS = {cupula = true, broad = true}
function rig.aplicarEra()
	local sem, triops = rig.semeadura, rig.eraChave == 2
	for _, e in ipairs(ents) do
		local oculto = sem and not rig.DA_SEMEADURA[e.sp] and not (triops and rig.TRIOPS_BLINDADOS[e.sp])
		if e.m then
			e.m.eraOculto = oculto or nil
			if oculto then setVisible(e.m, false) end
		end
		e.eraOculto = oculto or nil
	end
	for _, l in ipairs(rig.lagartas or {}) do
		if l.m then l.m.eraOculto = sem or nil if sem then setVisible(l.m, false) end end
	end
	for _, j in ipairs(jacintos) do if j.prov and j.prov.Parent ~= nil or (j.prov and not sem) then pcall(function() j.prov.Parent = (not sem) and world or nil end) end end
	if sobFolder.Parent ~= nil or not sem then pcall(function() sobFolder.Parent = (not sem) and world or nil end) end
	rig.cullDecor()
end
local carcasses = {}
for k = 1, 24 do
	local p = waterPoint(0.6, -3)
	local m = rig.makeCupula(Color3.fromRGB(122, 112, 92))
	carcasses[#carcasses + 1] = {m = m, cf = at(p.X, H(p.X, p.Z) + 0.5, p.Z) * CFrame.Angles(math.pi, R(0, TAU), 0)}
	setVisible(m, false)
end

-- ================================================================ jogador
local rafael = rig.makeRafael()
local foco = Instance.new("Part")
foco.Name = "FocoDaCamera"
foco.Anchored, foco.CanCollide, foco.CanQuery, foco.CanTouch = true, false, false, false
foco.Transparency = 1
foco.Size = Vector3.new(1, 1, 1)
foco.Parent = world
require(script:WaitForChild("Criaturas"))({V = V, S = S, W = W, OFF = OFF, R = R, TAU = TAU, lerp = lerp, clamp = clamp, chao = chao, newModel = newModel, addPart = addPart, animPart = animPart, setAnim = setAnim, world = world, plantFolder = plantFolder, chul = chul, cxAt = cxAt}, rig)
task.spawn(function()
	local t0 = os.clock()
	while workspace:GetAttribute("ModelosProntos") == nil and os.clock() - t0 < 60 do task.wait(0.5) end
	local pasta = game:GetService("ReplicatedStorage"):FindFirstChild("ModelosKappa")
	if not pasta then return end
	for _, tpl in ipairs(pasta:GetChildren()) do
		if tpl:GetAttribute("tipo") == "tambor" then
			for _, tb in ipairs(tambores) do
				local okT, novoT = pcall(rig.makeTamborMesh, tpl)
				if okT and novoT then
					local antigo = tb.m
					setVisible(antigo, false)
					antigo.model:Destroy()
					tb.m = novoT
				else
					showErr("Aviso (modelo do Tambor-mordedor): " .. tostring(novoT))
					break
				end
			end
		end
		if tpl:GetAttribute("tipo") == "gulmar" then
			local okG, errG = pcall(function()
				for _, gm in ipairs(gulmars) do
					local novo = rig.makeGulmarMesh(tpl, 1)
					local vis = gm.m.visible
					setVisible(gm.m, false)
					gm.m.model:Destroy()
					gm.m = novo
					if not vis then setVisible(novo, false) end
					for _, k in ipairs(gm.kids) do
						local nk = rig.makeGulmarMesh(tpl, 0.35)
						local kv = k.m.visible
						setVisible(k.m, false)
						k.m.model:Destroy()
						k.m = nk
						if not kv then setVisible(nk, false) end
					end
				end
			end)
			if not okG then showErr("Aviso (modelo da Gulmar): " .. tostring(errG)) end
		end
		if tpl:GetAttribute("tipo") == "threll" then
			local okT2, errT2 = pcall(function()
				for si, sc in ipairs(schools) do
					local esp = rig.THRELL_ESP[(si - 1) % 4 + 1]
					for _, f in ipairs(sc.fish) do
						local novo = rig.makeThrellMesh(tpl, esp)
						local vis = f.m.visible
						setVisible(f.m, false)
						f.m.model:Destroy()
						f.m = novo
						if not vis then setVisible(novo, false) end
					end
					task.wait()
				end
			end)
			if not okT2 then showErr("Aviso (modelo dos Thrells): " .. tostring(errT2)) end
		end
		if tpl:GetAttribute("tipo") == "broad" then
			local okB, errB = pcall(function()
				for _, b in ipairs(broads) do
					local novo = rig.makeBroadMesh(tpl)
					local vis = b.m.visible
					setVisible(b.m, false)
					b.m.model:Destroy()
					b.m = novo
					if not vis then setVisible(novo, false) end
				end
			end)
			if not okB then showErr("Aviso (modelo do Broadthrell): " .. tostring(errB)) end
		end
		if tpl:GetAttribute("tipo") == "urfa" then
			local okU, errU = pcall(function()
				for _, e in ipairs(urfas) do
					local novo = rig.makeUrfaMesh(tpl, e.pel, e.esc, e.espinhos)
					local vis = e.m.visible
					setVisible(e.m, false)
					e.m.model:Destroy()
					e.m = novo
					if not vis then setVisible(novo, false) end
				end
			end)
			if not okU then showErr("Aviso (modelo dos Urfa): " .. tostring(errU)) end
		end
		if tpl:GetAttribute("tipo") == "asa" then
			local okA, errA = pcall(function()
				for _, a in ipairs(asas) do
					local novo = rig.makeAsaMesh(tpl)
					local vis = a.m.visible
					setVisible(a.m, false)
					a.m.model:Destroy()
					a.m = novo
					if not vis then setVisible(novo, false) end
				end
			end)
			if not okA then showErr("Aviso (modelo da Asa-de-Espada): " .. tostring(errA)) end
		end
		if tpl:GetAttribute("tipo") == "cupula" then
			local okC2, errC2 = pcall(function()
				for _, c in ipairs(cupulas) do
					local novo = rig.makeCupulaMesh(tpl)
					local vis = c.m.visible
					setVisible(c.m, false)
					c.m.model:Destroy()
					c.m = novo
					if not vis then setVisible(novo, false) end
				end
			end)
			if not okC2 then showErr("Aviso (modelo da Cúpula-do-lodo): " .. tostring(errC2)) end
		end
		if tpl:GetAttribute("tipo") == "soberana" then
			-- Soberana do Pântano esculpida: y = 0 do modelo é a linha d'água (raízes até -7,3 m, flor a ~10 m)
			local okS, errS = pcall(function()
				local _, sz0 = tpl:GetBoundingBox()
				local alturaM = 17.27
				local modelos = {}
				for n, sp in ipairs(soberanasPos) do
					local esc = 0.85 + ((n * 37) % 10) / 40
					local m = tpl:Clone()
					m:ScaleTo(m:GetScale() * (alturaM * esc * S) / sz0.Y)
					m:PivotTo(CFrame.new(sp.X * S, 0, sp.Z * S) * CFrame.Angles(0, n * 2.1, 0))
					local cf, sz = m:GetBoundingBox()
					m:PivotTo(m:GetPivot() + Vector3.new(0, -7.31 * esc * S - (cf.Position.Y - sz.Y / 2), 0))
					m.Parent = world
					modelos[#modelos + 1] = {m, sp}
					for _, fe in ipairs(fixedEnts) do   -- o cartão da foto mostra este modelo
						if fe.sp == "soberana" and math.abs(fe.pos.X - sp.X) < 0.01 and math.abs(fe.pos.Z - sp.Z) < 0.01 then fe.retrato = m end
					end
					task.wait()
				end
				sobFolder:Destroy()
				-- só desenha as Soberanas perto da câmera
				task.spawn(function()
					while true do
						local cp = camera.CFrame.Position / S
						for _, q in ipairs(modelos) do
							local dx, dz = q[2].X - cp.X, q[2].Z - cp.Z
							local perto = dx * dx + dz * dz < 120 * 120 and not rig.semeadura
							if (q[1].Parent ~= nil) ~= perto then q[1].Parent = perto and world or nil end
						end
						task.wait(1)
					end
				end)
			end)
			if not okS then showErr("Aviso (modelo da Soberana): " .. tostring(errS)) end
		end
		if tpl:GetAttribute("tipo") == "nohu" then
			local okN, errN = pcall(function()
				for _, e in ipairs(nohus) do
					local novo = e.macho and rig.makeNohuMacho(tpl) or rig.makeNohuFemea(tpl)
					local vis = e.m.visible
					setVisible(e.m, false)
					e.m.model:Destroy()
					e.m = novo
					if not vis then setVisible(novo, false) end
				end
			end)
			if not okN then showErr("Aviso (modelo do Nohu): " .. tostring(errN)) end
		end
		if tpl:GetAttribute("tipo") == "jacinto" then
			pcall(function()
				local _, sz0 = tpl:GetBoundingBox()
				local modelos = {}
				for _, jac in ipairs(jacintos) do
					local m = tpl:Clone()
					m:ScaleTo(m:GetScale() * (4.408 * S) / sz0.Y)
					m:PivotTo(CFrame.new(jac.x * S, 0, jac.z * S) * CFrame.Angles(0, R(0, TAU), 0))
					local cf, sz = m:GetBoundingBox()
					m:PivotTo(m:GetPivot() + Vector3.new(0, -1.26 * S - (cf.Position.Y - sz.Y / 2), 0))
					m.Parent = world
					jac.prov:Destroy()
					jac.ent.retrato = m
					modelos[#modelos + 1] = {m, jac}
				end
				task.spawn(function()   -- só desenha os jacintos perto da câmera
					while true do
						local cp = camera.CFrame.Position / S
						for _, q in ipairs(modelos) do
							local dx, dz = q[2].x - cp.X, q[2].z - cp.Z
							local perto = dx * dx + dz * dz < 110 * 110 and not rig.semeadura
							if (q[1].Parent ~= nil) ~= perto then q[1].Parent = perto and world or nil end
						end
						task.wait(1)
					end
				end)
			end)
		end
		if tpl:GetAttribute("tipo") == "mariposa" then
			pcall(function()
				for _, jac in ipairs(jacintos) do
					for _, e in ipairs(jac.mariposas) do
						local novo = rig.makeMariposaMesh(tpl)
						local vis = e.m.visible
						setVisible(e.m, false)
						e.m.model:Destroy()
						e.m = novo
						if not vis then setVisible(novo, false) end
					end
				end
			end)
		end
		if tpl:GetAttribute("tipo") == "lirio_loja" or tpl:GetAttribute("tipo") == "superficie" then
			pcall(function()   -- enfeites flutuantes perto das margens, onde a água é calma
				local lirio = tpl:GetAttribute("tipo") == "lirio_loja"
				for k = 1, lirio and 18 or 22 do
					local z = R(ZMIN + 8, ZMAX - 8)
					local x = cxAt(z) + ((rnd() < 0.5) and -1 or 1) * hwAt(z) * R(0.6, 0.92)
					if H(x, z) < -0.8 then rig.deitarNaAgua(tpl, x, z, lirio and R(1.0, 1.6) or R(1.2, 2.2), plantFolder) end
					if k % 6 == 0 then task.wait() end
				end
			end)
		end
		if tpl:GetAttribute("tipo") == "borboleta" then
			pcall(function()   -- Chelonoriptera: três espécies; voam alto e às vezes pousam no jardim do Nohu
				local voos = {}
				local esp = {"jade", "cobalto", "cobre"}
				for k = 1, 18 do
					local m = tpl:Clone()
					local minha = esp[(k - 1) % 3 + 1]
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") and not string.find(d.Name, "_" .. minha, 1, true) then d:Destroy() end
					end
					local b = rig.prepararBorboleta(m, R(0.6, 0.8))
					b.zc, b.r, b.h, b.ph, b.v = R(-400, 400), R(8, 22), R(6, 14), R(0, TAU), R(0.12, 0.25)
					b.m.Parent = world
					voos[#voos + 1] = b
				end
				RunService.Heartbeat:Connect(function()
					local tt0 = os.clock()
					for _, b in ipairs(voos) do
						if rig.semeadura then   -- Episódio I: só as monarcas da semeadura (as Chelonoriptera vêm depois)
							if b.m.Parent then b.m.Parent = nil end
						else
							if not b.m.Parent then b.m.Parent = world end
							rig.voarBorboleta(b, tt0)
						end
					end
				end)
			end)
		end
		if tpl:GetAttribute("tipo") == "carcaca" then
			pcall(function()
				for k, cc in ipairs(carcasses) do
					local m = tpl:Clone()
					local escolhida = "Carcaca" .. ((k - 1) % 3 + 1)
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") then
							if d.Name ~= escolhida then d:Destroy() else d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false end
						end
					end
					local _, sz = m:GetBoundingBox()
					local real = ({2.71, 4.59, 3.5})[(k - 1) % 3 + 1] * R(0.8, 1.15)   -- maior medida de cada variação, em metros
					if math.max(sz.X, sz.Y, sz.Z) > 0.01 then m:ScaleTo(m:GetScale() * real * S / math.max(sz.X, sz.Y, sz.Z)) end
					local p = cc.cf.Position / S
					m:PivotTo(CFrame.new(p.X * S, 0, p.Z * S) * CFrame.Angles(0, R(0, TAU), 0))
					local cf, s2 = m:GetBoundingBox()
					m:PivotTo(m:GetPivot() + Vector3.new(0, (chao(p.X, p.Z) - 0.08) * S - (cf.Position.Y - s2.Y / 2), 0))
					setVisible(cc.m, false)
					cc.modelo, cc.vis = m, nil
				end
			end)
		end
		if tpl:GetAttribute("tipo") == "lagarta" then
			local okL, errL = pcall(function()
				for _, e in ipairs(rig.lagartas) do
					local novo = rig.makeLagartaMesh(tpl)
					setVisible(e.m, false)
					e.m.model:Destroy()
					e.m = novo
				end
			end)
			if not okL then showErr("Aviso (modelo da Lagarta-Larva-de-Bolha): " .. tostring(errL)) end
		end
		if tpl:GetAttribute("tipo") == "glorm" then
			local okG, errG = pcall(function()
				for _, e in ipairs(rig.glorms) do
					local novo = rig.makeGlormMesh(tpl)
					local vis = e.m.visible
					setVisible(e.m, false)
					e.m.model:Destroy()
					e.m = novo
					if not vis then setVisible(novo, false) end
				end
			end)
			if not okG then showErr("Aviso (modelo do Glorm): " .. tostring(errG)) end
		end
		if tpl:GetAttribute("tipo") == "blundrith" then
			local okB2, errB2 = pcall(function()
				for _, e in ipairs(blundriths) do
					local novo = rig.makeBlundrithMesh(tpl)
					local vis = e.m.visible
					setVisible(e.m, false)
					e.m.model:Destroy()
					e.m = novo
					if not vis then setVisible(novo, false) end
				end
			end)
			if not okB2 then showErr("Aviso (modelo do Blundrith): " .. tostring(errB2)) end
		end
		if tpl:GetAttribute("tipo") == "grama" then
			pcall(function()   -- tufos de grama baixa nas margens, apoiados no chão de verdade
				local n = 0
				for k = 1, 320 do
					if n >= 120 then break end
					local z = R(ZMIN + 6, ZMAX - 6)
					local x = cxAt(z) + ((rnd() < 0.5) and -1 or 1) * (hwAt(z) + R(0.5, 14))
					if x > XMIN + 3 and x < XMAX - 3 and H(x, z) > 0.1 then
						pcall(function() if rig.gramaNoChao(tpl, x, z) then n = n + 1 end end)
					end
					if k % 10 == 0 then task.wait() end
				end
			end)
		end
		if tpl:GetAttribute("tipo") == "grama_alta" then
			pcall(function()   -- capim alto (3118703356) na beira d'água, onde o barranco encontra o rio
				local n = 0
				for k = 1, 220 do
					if n >= 55 then break end
					local z = R(ZMIN + 6, ZMAX - 6)
					local x = cxAt(z) + ((rnd() < 0.5) and -1 or 1) * (hwAt(z) + R(-0.3, 4))
					if x > XMIN + 3 and x < XMAX - 3 and H(x, z) > -0.2 then
						pcall(function() if rig.gramaNoChao(tpl, x, z, 0.9, 1.7) then n = n + 1 end end)
					end
					if k % 10 == 0 then task.wait() end
				end
			end)
		end
		if tpl:GetAttribute("tipo") == "caule" then
			pcall(function()   -- caules (290276836) que saem da água rasa junto às margens
				for k = 1, 70 do
					local z = R(ZMIN + 8, ZMAX - 8)
					local x = cxAt(z) + ((rnd() < 0.5) and -1 or 1) * hwAt(z) * R(0.72, 1.0)
					local g = H(x, z)
					if g < -0.3 and g > -1.8 then pcall(rig.cauleNaAgua, tpl, x, z, g) end
					if k % 6 == 0 then task.wait() end
				end
			end)
		end
		if tpl:GetAttribute("tipo") == "chul" then
			local okC, novoC = pcall(rig.makeChulMesh, tpl)
			if okC and novoC then
				setVisible(chul.m, false)
				chul.m.model:Destroy()
				chul.m = novoC
			else
				showErr("Aviso (modelo da Chulnogroth): " .. tostring(novoC))
			end
		end
		if tpl:GetAttribute("tipo") == "folha_leve" then
			-- o tapete da floração passa a usar a vitória-régia leve da Creator Store
			local src = tpl:FindFirstChildWhichIsA("BasePart", true)
			if src then
				local sz = src.Size
				local rot = CFrame.new()
				if sz.Z < sz.Y and sz.Z <= sz.X then rot = CFrame.Angles(math.rad(90), 0, 0) sz = Vector3.new(sz.X, sz.Z, sz.Y)
				elseif sz.X < sz.Y and sz.X <= sz.Z then rot = CFrame.Angles(0, 0, math.rad(90)) sz = Vector3.new(sz.Y, sz.X, sz.Z) end
				local f = 2.45 * S / math.max(sz.X, sz.Z)
				for n, c in ipairs(cells) do
					local np = src:Clone()
					np.Size = src.Size * f
					np.Anchored, np.CanCollide, np.CanQuery, np.CanTouch, np.CastShadow = true, false, false, false, false
					np.CFrame = CFrame.new(c.part.Position.X, 0.05 * S + sz.Y * f / 2, c.part.Position.Z) * CFrame.Angles(0, R(0, TAU), 0) * rot
					np.Transparency = c.shown and 0 or 1
					c.part:Destroy()
					c.part = np
					c.vis = nil
					aplicarCell(c)
					if n % 150 == 0 then task.wait() end
				end
			end
		end
	end
	-- vitória-régia (1789103495) em parte do tapete; raízes (9069605580) e gavinhas (16078553656)
	-- pendendo sob o tapete e sob as Soberanas
	local porTipo = {}
	for _, tpl in ipairs(pasta:GetChildren()) do
		local tp = tpl:GetAttribute("tipo")
		if tp then porTipo[tp] = porTipo[tp] or {} table.insert(porTipo[tp], tpl) end
	end
	local function partesDe(m)
		local l = {}
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
				d:SetAttribute("t0", d.Transparency)
				l[#l + 1] = d
			end
		end
		return l
	end
	-- deita o maior eixo na vertical, escala para "alt" metros e pendura com o topo em "topoY"
	local function pendurar(tpl, x, z, topoY, alt)
		local m = tpl:Clone()
		local _, sz = m:GetBoundingBox()
		local rot = CFrame.new()
		if sz.X >= sz.Y and sz.X >= sz.Z then rot = CFrame.Angles(0, 0, math.rad(90)) elseif sz.Z >= sz.Y then rot = CFrame.Angles(math.rad(90), 0, 0) end
		local maior = math.max(sz.X, sz.Y, sz.Z)
		if maior > 0.01 then m:ScaleTo(m:GetScale() * (alt * S) / maior) end
		local virar = (tpl:GetAttribute("tipo") ~= "gavinha") and CFrame.Angles(math.pi, 0, 0) or CFrame.new()   -- as Vines já pendem
		m:PivotTo(CFrame.new(x * S, topoY * S, z * S) * CFrame.Angles(0, R(0, TAU), 0) * rot * virar)
		local cf, s2 = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() + Vector3.new(0, topoY * S - (cf.Position.Y + s2.Y / 2), 0))
		m.Parent = padFolder
		return m
	end
	pcall(function()
		local vit = porTipo.vitoria and porTipo.vitoria[1]
		local pend = {}
		for _, tp in ipairs({"raiz", "gavinha", "cipo"}) do for _, t in ipairs(porTipo[tp] or {}) do pend[#pend + 1] = t end end
		local nPend = 0
		for n, c in ipairs(cells) do
			if vit and n % 16 == 2 and H(c.x, c.z) < -1.5 then   -- só em água funda: na beira a folha some no barranco e a flor fica de fora
				pcall(function()
					local m = vit:Clone()
					local partes = {}
					for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then partes[#partes + 1] = d end end
					if #partes == 0 then return end
					-- a folha é a maior peça; a normal dela (eixo mais fino), virada para o lado da flor, vai para cima
					table.sort(partes, function(p1, p2) return p1.Size.Magnitude > p2.Size.Magnitude end)
					local folha = partes[1]
					local sz = folha.Size
					local n, w = folha.CFrame.YVector, math.max(sz.X, sz.Z)
					if sz.X <= sz.Y and sz.X <= sz.Z then n, w = folha.CFrame.XVector, math.max(sz.Y, sz.Z)
					elseif sz.Z <= sz.Y and sz.Z <= sz.X then n, w = folha.CFrame.ZVector, math.max(sz.X, sz.Y) end
					local resto = Vector3.new()
					for k = 2, #partes do resto = resto + (partes[k].Position - folha.Position) end
					if #partes > 1 then
						if resto:Dot(n) < 0 then n = -n end
					elseif n.Y < 0 then n = -n end
					local up = Vector3.new(0, 1, 0)
					local giro = CFrame.new()
					local eixo = n:Cross(up)
					if eixo.Magnitude > 1e-4 then giro = CFrame.fromAxisAngle(eixo.Unit, math.acos(clamp(n:Dot(up), -1, 1)))
					elseif n.Y < 0 then giro = CFrame.Angles(math.pi, 0, 0) end
					local p0 = folha.Position
					local yaw = CFrame.Angles(0, R(0, TAU), 0)
					m:PivotTo(CFrame.new(p0) * yaw * giro * CFrame.new(-p0) * m:GetPivot())
					if w > 0.01 then m:ScaleTo(m:GetScale() * (2.6 * S) / w) end
					local alvo = Vector3.new(c.part.Position.X, 0.06 * S, c.part.Position.Z)
					m:PivotTo(m:GetPivot() + (alvo - folha.Position) + Vector3.new(0, math.min(folha.Size.X, folha.Size.Y, folha.Size.Z) / 2, 0))
					for _, d in ipairs(partes) do
						d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
					end
					c.part:Destroy()
					c.part = Instance.new("Part")   -- a célula passa a ser só o modelo (a peça antiga fica como marcador invisível)
					c.part.Anchored, c.part.CanCollide, c.part.CanQuery, c.part.CanTouch = true, false, false, false
					c.part.Size = Vector3.new(0.1, 0.1, 0.1)
					c.part.CFrame = CFrame.new(alvo)
					c.part.Transparency = 1
					c.marcador = true
					c.modelos = c.modelos or {}
					table.insert(c.modelos, m)
					m.Parent = padFolder
					c.shown = nil
					c.vis = nil
					refreshCell(c)
				end)
			end
			if #pend > 0 and nPend < 90 and rnd() < 0.05 and H(c.x, c.z) < -2.5 then
				nPend = nPend + 1
				local m = pendurar(pend[math.floor(rnd() * #pend) + 1], c.x, c.z, -0.1, R(1.6, 3.2))
				partesDe(m)
				c.modelos = c.modelos or {}
				table.insert(c.modelos, m)
				c.shown = nil
				c.vis = nil
				refreshCell(c)
			end
			if n % 60 == 0 then task.wait() end
		end
	end)
	for _, tpl in ipairs(pasta:GetChildren()) do
		if tpl:GetAttribute("tipo") == "rafael" then
			local okM, novo = pcall(rig.makeRafaelMesh, tpl)
			if okM and novo then
				local antigo = rafael
				local estavaVisivel = antigo.visible
				setVisible(antigo, false)
				antigo.model:Destroy()
				if not estavaVisivel then setVisible(novo, false) end
				rafael = novo
			else
				showErr("Aviso (modelo do Rafael): " .. tostring(novo))
			end
			break
		end
	end
end)
local pl = {pos = V(cxAt(-330), -1.6, -330), yaw = 0, vida = 100, fome = 85, ar = 100, calor = 70, mode = "agua", bite = 0, biteT = 0, poison = 0, hurtT = 0, anim = 0, dead = false}

-- ================================================================ ciclo do rio
local FASES = {
	{id = "aberto", n = "Rio aberto", d = 150, msg = "Merbos. A correnteza arrasta as plantas e mantém a água aberta: escura, turva e viva."},
	{id = "calmaria", n = "Calmaria", d = 60, msg = "Meses sem tempestade. Os Lírios-Lança começam a se multiplicar sobre o rio."},
	{id = "floracao", n = "Floração podre", d = 170, msg = "Os tapetes bloqueiam a luz e o ar. O leito vira um túmulo verde. Só os buracos da Gulmar levam à superfície."},
	{id = "furacao", n = "Furacão", d = 45, msg = "O furacão rasga os tapetes. Folhas e pétalas por toda parte: o rio volta a se abrir."},
}
local fase, faseT = 1, 0

-- ================================================================ interface
local gui = Instance.new("ScreenGui")
gui.Name = "KappaUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")
local INK, PANEL, MOSS, COPPER = Color3.fromRGB(238, 242, 230), Color3.fromRGB(12, 24, 18), Color3.fromRGB(143, 176, 74), Color3.fromRGB(224, 138, 60)
local function corner(o, r) local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r or 12) c.Parent = o return o end
local function frame(parent, size, pos, color, alpha)
	local f = Instance.new("Frame")
	f.Size, f.Position = size, pos
	f.BackgroundColor3 = color or PANEL
	f.BackgroundTransparency = alpha or 0.3
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end
local function label(parent, text, size, pos, font, ts, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size, l.Position = size, pos
	l.Font = font or Enum.Font.SourceSansSemibold
	l.TextSize = ts or 16
	l.TextColor3 = color or INK
	l.Text = text
	l.TextWrapped = true
	l.Parent = parent
	return l
end
local function button(parent, text, size, pos, color)
	local b = Instance.new("TextButton")
	b.Size, b.Position = size, pos
	b.BackgroundColor3 = color or PANEL
	b.BackgroundTransparency = 0.25
	b.BorderSizePixel = 0
	b.Font = Enum.Font.SourceSansBold
	b.TextSize = 16
	b.TextColor3 = INK
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = parent
	return b
end

local hud = frame(gui, UDim2.fromScale(1, 1), UDim2.new(), PANEL, 1)
hud.Visible = false
local meters = corner(frame(hud, UDim2.fromOffset(190, 104), UDim2.fromOffset(10, 10)))
local bars = {}
for i, mInfo in ipairs({{"Vida", Color3.fromRGB(216, 87, 74)}, {"Fome", COPPER}, {"Fôlego", Color3.fromRGB(111, 195, 217)}, {"Calor", Color3.fromRGB(230, 195, 74)}}) do
	local y = 6 + (i - 1) * 20
	local l = label(meters, mInfo[1], UDim2.fromOffset(60, 18), UDim2.fromOffset(8, y), Enum.Font.SourceSansBold, 15)
	l.TextXAlignment = Enum.TextXAlignment.Left
	local bg = corner(frame(meters, UDim2.fromOffset(110, 8), UDim2.fromOffset(70, y + 5), Color3.new(1, 1, 1), 0.85), 4)
	local fill = corner(frame(bg, UDim2.fromScale(0.5, 1), UDim2.new(), mInfo[2], 0), 4)
	bars[i] = {fill = fill, label = l}
end
local status = label(hud, "", UDim2.fromOffset(240, 20), UDim2.fromOffset(12, 116), Enum.Font.SourceSansBold, 15, Color3.fromRGB(224, 83, 60))
status.TextXAlignment = Enum.TextXAlignment.Left
local phaseBox = corner(frame(hud, UDim2.fromOffset(170, 40), UDim2.new(0.5, -85, 0, 10)))
local phaseName = label(phaseBox, "Rio aberto", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 2), Enum.Font.Merriweather, 16)
local phaseBg = corner(frame(phaseBox, UDim2.new(1, -20, 0, 4), UDim2.fromOffset(10, 30), Color3.new(1, 1, 1), 0.85), 2)
local phaseFill = corner(frame(phaseBg, UDim2.fromScale(0, 1), UDim2.new(), MOSS, 0), 2)
local bCad = corner(button(hud, "Caderno 1/10", UDim2.fromOffset(130, 44), UDim2.new(1, -196, 0, 10)))
local bMenu = corner(button(hud, "II", UDim2.fromOffset(52, 44), UDim2.new(1, -60, 0, 10)))
local toastL = label(hud, "", UDim2.new(0.8, 0, 0, 60), UDim2.new(0.1, 0, 1, -250), Enum.Font.Merriweather, 18)
toastL.TextStrokeTransparency = 0.4
toastL.TextTransparency = 1
-- joystick
local joy = corner(frame(hud, UDim2.fromOffset(140, 140), UDim2.new(0, 20, 1, -160), PANEL, 0.5), 70)
joy.Active = true
local knob = corner(frame(joy, UDim2.fromOffset(58, 58), UDim2.fromOffset(41, 41), INK, 0.15), 29)
-- sem o botão "Reiniciar personagem" (o personagem é só um corpo invisível para o joystick padrão)
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function() game:GetService("StarterGui"):SetCore("ResetButtonCallback", false) end) then break end
		task.wait(1)
	end
end)
-- com o joystick padrão do Roblox na tela, o nosso some (fica só como reserva se ele não aparecer)
joy.Visible = UIS.TouchEnabled
-- o joystick padrão chega com o personagem, às vezes bem depois do jogo abrir (o terreno demora):
-- vigia o tempo todo e some com o de reserva assim que ele aparece (ou assim que ele mover o Rafael)
task.spawn(function()
	local pg = player:WaitForChild("PlayerGui")
	local function achou() if pg:FindFirstChild("TouchGui") then joy.Visible = false rig.joyPadrao = true return true end end
	if achou() then return end
	local con
	con = pg.ChildAdded:Connect(function(c) if c.Name == "TouchGui" and achou() and con then con:Disconnect() end end)
	while not rig.joyPadrao do
		achou()
		task.wait(1)
	end
end)
-- botões de ação
local bBite = corner(button(hud, "Morder", UDim2.fromOffset(88, 88), UDim2.new(1, -104, 1, -150), Color3.fromRGB(180, 110, 50)), 44)
local bUp = corner(button(hud, "Subir", UDim2.fromOffset(64, 64), UDim2.new(1, -184, 1, -170)), 32)
local bDown = corner(button(hud, "Descer", UDim2.fromOffset(64, 64), UDim2.new(1, -184, 1, -96)), 32)
local bPhoto = corner(button(hud, "Foto", UDim2.fromOffset(64, 64), UDim2.new(1, -92, 1, -236)), 32)
-- ícones próprios (icones/gerar_icones.py) no lugar do texto dos botões; se a imagem não carregar,
-- o botão continua com o texto
rig.ICONES = {mordida = 136979958861734, subir = 119038078907908, descer = 129281612552447, foto = 112511685600565,
	caderno = 119835729970289, pausa = 88170139005675}
function rig.iconar(btn, nome, manterTexto)
	local img = Instance.new("ImageLabel")
	img.Name = "Icone"
	img.BackgroundTransparency = 1
	img.Image = "rbxassetid://" .. rig.ICONES[nome]
	img.ScaleType = Enum.ScaleType.Fit
	img.ImageTransparency = 1
	if manterTexto then
		img.Size = UDim2.new(0, 30, 0, 30)
		img.Position = UDim2.new(0, 8, 0.5, -15)
	else
		img.Size = UDim2.fromScale(0.62, 0.62)
		img.Position = UDim2.fromScale(0.19, 0.19)
	end
	img.Parent = btn
	task.spawn(function()
		local ok = false
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync({img}, function(_, estado) ok = estado == Enum.AssetFetchStatus.Success end)
		end)
		if not ok then task.wait(3) ok = img.IsLoaded end
		if ok then
			img.ImageTransparency = 0
			if manterTexto then btn.TextXAlignment = Enum.TextXAlignment.Right btn.Text = btn.Text .. "  " else btn.Text = "" end
			btn:SetAttribute("icone", true)
		else
			img:Destroy()
		end
	end)
end
rig.iconar(bBite, "mordida")
rig.iconar(bUp, "subir")
rig.iconar(bDown, "descer")
rig.iconar(bPhoto, "foto")
rig.iconar(bMenu, "pausa")
rig.iconar(bCad, "caderno", true)
local obsTag = corner(frame(hud, UDim2.fromOffset(230, 58), UDim2.fromOffset(10, 10)))
local obsTagL = label(obsTag, "Modo observador\nSem fome, sem frio, sem perigo.", UDim2.new(1, -16, 1, 0), UDim2.fromOffset(8, 0), Enum.Font.SourceSansBold, 16)
obsTagL.TextXAlignment = Enum.TextXAlignment.Left
obsTag.Visible = false
-- telas
local function overlay()
	local o = frame(gui, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(8, 16, 12), 0.35)
	o.Visible = false
	return o
end
local titleO = overlay()
titleO.Visible = true
label(titleO, "Kappa", UDim2.new(0.9, 0, 0, 90), UDim2.new(0.05, 0, 0.12, 0), Enum.Font.Merriweather, 80).TextXAlignment = Enum.TextXAlignment.Left
label(titleO, "O Mundo das Tartarugas · A Saga de Rafael", UDim2.new(0.9, 0, 0, 30), UDim2.new(0.05, 0, 0.12, 92), Enum.Font.Merriweather, 22, Color3.fromRGB(169, 184, 160)).TextXAlignment = Enum.TextXAlignment.Left
local intro = label(titleO, "Bacia do Merbos, Litocariano. Uma curva de rio de água escura, turva e viva. Você é Rafael, um Ossipteroth ainda não adulto: o predador que esmaga presas blindadas. Sobreviva ao ciclo do rio e registre a vida do pântano no caderno de campo.", UDim2.new(0.9, 0, 0, 110), UDim2.new(0.05, 0, 0.12, 130), Enum.Font.SourceSans, 19)
intro.TextXAlignment = Enum.TextXAlignment.Left
intro.TextYAlignment = Enum.TextYAlignment.Top
local bPlay = corner(button(titleO, "Carregando o pântano…", UDim2.fromOffset(220, 54), UDim2.new(0.05, 0, 0.12, 250), MOSS), 27)
bPlay.TextColor3 = Color3.fromRGB(16, 34, 26)
bPlay.TextSize = 20
local bCad2 = corner(button(titleO, "Caderno de campo", UDim2.fromOffset(200, 54), UDim2.new(0.05, 230, 0.12, 250)), 27)
local bObs = corner(button(titleO, "Explorar livremente", UDim2.fromOffset(200, 54), UDim2.new(0.05, 440, 0.12, 250)), 27)
local bCont = corner(button(titleO, "Continuar", UDim2.fromOffset(220, 54), UDim2.new(0.05, 0, 0.12, 250), MOSS), 27)
bCont.TextColor3 = Color3.fromRGB(16, 34, 26)
bCont.TextSize = 20
bCont.Visible = false
local keysL = label(titleO, "Joystick para nadar, arraste a tela para olhar. Teclado: WASD, Espaço sobe, Shift desce, E morde, F foto. 'Explorar livremente' passeia por terra, água e ar sem perigo. Protótipo v0.3. O jogo salva sozinho.", UDim2.new(0.9, 0, 0, 40), UDim2.new(0.05, 0, 0.12, 316), Enum.Font.SourceSans, 15, Color3.fromRGB(169, 184, 160))
keysL.TextXAlignment = Enum.TextXAlignment.Left

local pauseO = overlay()
local pBox = corner(frame(pauseO, UDim2.fromOffset(340, 300), UDim2.new(0.5, -170, 0.5, -150), PANEL, 0.1), 16)
label(pBox, "Pausa", UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 10), Enum.Font.Merriweather, 28)
local pInfo = label(pBox, "", UDim2.new(1, -30, 0, 40), UDim2.fromOffset(15, 50), Enum.Font.SourceSans, 16)
local pGo = corner(button(pBox, "Continuar", UDim2.new(1, -40, 0, 44), UDim2.fromOffset(20, 96), MOSS), 22)
pGo.TextColor3 = Color3.fromRGB(16, 34, 26)
local pObs = corner(button(pBox, "Modo observador", UDim2.new(1, -40, 0, 44), UDim2.fromOffset(20, 148)), 22)
local pNext = corner(button(pBox, "Avançar fase", UDim2.new(1, -40, 0, 44), UDim2.fromOffset(20, 200)), 22)
local pRestart = corner(button(pBox, "Recomeçar", UDim2.new(1, -40, 0, 44), UDim2.fromOffset(20, 252)), 22)
local pTitle = corner(button(pBox, "Tela inicial", UDim2.new(1, -40, 0, 44), UDim2.fromOffset(20, 304)), 22)
pBox.Size = UDim2.fromOffset(340, 362)
pBox.Position = UDim2.new(0.5, -170, 0.5, -181)

local deadO = overlay()
local dBox = corner(frame(deadO, UDim2.fromOffset(360, 260), UDim2.new(0.5, -180, 0.5, -130), PANEL, 0.1), 16)
label(dBox, "Rafael morreu", UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 12), Enum.Font.Merriweather, 28)
local dWhy = label(dBox, "", UDim2.new(1, -30, 0, 90), UDim2.fromOffset(15, 56), Enum.Font.SourceSans, 17)
local dGo = corner(button(dBox, "Tentar de novo", UDim2.new(1, -40, 0, 46), UDim2.fromOffset(20, 150), MOSS), 23)
dGo.TextColor3 = Color3.fromRGB(16, 34, 26)
local dTitle = corner(button(dBox, "Tela inicial", UDim2.new(1, -40, 0, 46), UDim2.fromOffset(20, 202)), 23)

local cadO = overlay()
local cBox = corner(frame(cadO, UDim2.new(0.92, 0, 0.86, 0), UDim2.new(0.04, 0, 0.07, 0), PANEL, 0.08), 16)
label(cBox, "Caderno de campo", UDim2.new(1, -20, 0, 40), UDim2.fromOffset(16, 8), Enum.Font.Merriweather, 26).TextXAlignment = Enum.TextXAlignment.Left
local cadCount = label(cBox, "", UDim2.new(1, -20, 0, 20), UDim2.fromOffset(16, 46), Enum.Font.SourceSans, 16, Color3.fromRGB(169, 184, 160))
cadCount.TextXAlignment = Enum.TextXAlignment.Left
local cadList = Instance.new("ScrollingFrame")
cadList.Size = UDim2.new(1, -24, 1, -130)
cadList.Position = UDim2.fromOffset(12, 72)
cadList.BackgroundTransparency = 1
cadList.BorderSizePixel = 0
cadList.ScrollBarThickness = 6
cadList.AutomaticCanvasSize = Enum.AutomaticSize.Y
cadList.CanvasSize = UDim2.new()
cadList.Parent = cBox
local lay = Instance.new("UIListLayout")
lay.Padding = UDim.new(0, 8)
lay.Parent = cadList
local cadClose = corner(button(cBox, "Fechar", UDim2.fromOffset(160, 44), UDim2.new(0, 16, 1, -54), MOSS), 22)
cadClose.TextColor3 = Color3.fromRGB(16, 34, 26)
local cadReset = corner(button(cBox, "Apagar caderno", UDim2.fromOffset(200, 44), UDim2.new(0, 186, 1, -54), Color3.fromRGB(120, 40, 32)), 22)

-- modo foto
local photoO = frame(gui, UDim2.fromScale(1, 1), UDim2.new(), PANEL, 1)
photoO.Visible = false
local fr = frame(photoO, UDim2.fromScale(0.6, 0.6), UDim2.fromScale(0.2, 0.2), PANEL, 1)
local st = Instance.new("UIStroke")
st.Color = INK
st.Thickness = 2
st.Parent = fr
local bShotX = corner(button(photoO, "Sair", UDim2.fromOffset(110, 50), UDim2.new(0.5, -120, 1, -70)), 25)
local bShot = corner(button(photoO, "Fotografar", UDim2.fromOffset(150, 50), UDim2.new(0.5, 0, 1, -70), INK), 25)
bShot.TextColor3 = Color3.fromRGB(16, 34, 26)
local flash = frame(gui, UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 1)
local card = corner(frame(gui, UDim2.fromOffset(320, 400), UDim2.new(0.5, -160, 0.5, -200), Color3.fromRGB(243, 241, 228), 0), 8)
card.Visible = false
card.Rotation = -2
local vp = Instance.new("ViewportFrame")
vp.Size = UDim2.new(1, -20, 0, 190)
vp.Position = UDim2.fromOffset(10, 10)
vp.BackgroundColor3 = Color3.fromRGB(40, 60, 50)
vp.Ambient = Color3.fromRGB(150, 150, 140)
vp.LightColor = Color3.fromRGB(255, 245, 225)
vp.Parent = card
local vpCam = Instance.new("Camera")
vpCam.Parent = vp
vp.CurrentCamera = vpCam
local cName = label(card, "", UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 206), Enum.Font.Merriweather, 22, Color3.fromRGB(27, 38, 31))
cName.TextXAlignment = Enum.TextXAlignment.Left
local cSci = label(card, "", UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 236), Enum.Font.SourceSansItalic, 16, Color3.fromRGB(75, 90, 79))
cSci.TextXAlignment = Enum.TextXAlignment.Left
local cTxt = label(card, "", UDim2.new(1, -20, 0, 100), UDim2.fromOffset(10, 258), Enum.Font.SourceSans, 15, Color3.fromRGB(27, 38, 31))
cTxt.TextXAlignment = Enum.TextXAlignment.Left
cTxt.TextYAlignment = Enum.TextYAlignment.Top
local cOk = corner(button(card, "Guardar no caderno", UDim2.new(1, -20, 0, 40), UDim2.new(0, 10, 1, -50), Color3.fromRGB(31, 58, 42)), 20)

local toastT = 0
local function toast(msg, secs)
	toastL.Text = msg
	toastL.TextTransparency = 0
	toastL.TextStrokeTransparency = 0.4
	toastT = secs or 4
end
local seen = {}
local function once(key, msg, secs) if seen[key] then return end seen[key] = true toast(msg, secs) end
local function cadN()
	local n = 0
	for _, e in ipairs(ESP) do if caderno[e.id] then n = n + 1 end end
	bCad.Text = bCad:GetAttribute("icone") and (n .. "/" .. #ESP .. "  ") or ("Caderno " .. n .. "/" .. #ESP)
	return n
end
local function renderCad()
	cadCount.Text = cadN() .. " de " .. #ESP .. " espécies registradas na Bacia do Merbos."
	for _, ch in ipairs(cadList:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	for i, e in ipairs(ESP) do
		local ok = caderno[e.id]
		local f = corner(frame(cadList, UDim2.new(1, -10, 0, 0), UDim2.new(), Color3.new(1, 1, 1), 0.94), 10)
		f.AutomaticSize = Enum.AutomaticSize.Y
		f.LayoutOrder = i
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 8), UDim.new(0, 8)
		pad.Parent = f
		local t = label(f, "", UDim2.new(1, 0, 0, 0), UDim2.new(), Enum.Font.SourceSans, 16)
		t.AutomaticSize = Enum.AutomaticSize.Y
		t.RichText = true
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextYAlignment = Enum.TextYAlignment.Top
		if ok then
			t.Text = "<b><font size=\"19\">" .. e.n .. "</font></b>\n<i>" .. e.s .. "</i>\n" .. e.t
		else
			t.Text = "<b><font size=\"19\">???</font></b>\n<i>Ainda não fotografada</i>\nEncontre e fotografe esta espécie para preencher a página."
			t.TextTransparency = 0.45
		end
	end
end

-- ================================================================ entrada
local input = {x = 0, y = 0, up = 0, down = 0, bite = false}
local joyInput = nil
joy.InputBegan:Connect(function(io)
	if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then joyInput = io end
end)
UIS.InputChanged:Connect(function(io)
	if joyInput and (io == joyInput or (io.UserInputType == Enum.UserInputType.MouseMovement and joyInput.UserInputType == Enum.UserInputType.MouseButton1)) then
		local c = joy.AbsolutePosition + joy.AbsoluteSize / 2
		local d = Vector2.new(io.Position.X, io.Position.Y) - c
		if d.Magnitude > 50 then d = d.Unit * 50 end
		knob.Position = UDim2.fromOffset(41 + d.X, 41 + d.Y)
		input.x, input.y = d.X / 50, -d.Y / 50
	end
end)
UIS.InputEnded:Connect(function(io)
	if joyInput and (io == joyInput or (io.UserInputType == Enum.UserInputType.MouseButton1 and joyInput.UserInputType == Enum.UserInputType.MouseButton1)) then
		joyInput = nil
		input.x, input.y = 0, 0
		knob.Position = UDim2.fromOffset(41, 41)
	end
end)
local function hold(b, key)
	b.InputBegan:Connect(function(io) if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then input[key] = 1 end end)
	b.InputEnded:Connect(function(io) if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then input[key] = 0 end end)
end
hold(bUp, "up")
hold(bDown, "down")
bBite.MouseButton1Down:Connect(function() input.bite = true end)

-- ================================================================ sons (sons embutidos do Roblox)
local function sound(id, vol)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.5
	s.Parent = gui
	return s
end
local sBite = sound("rbxasset://sounds/swordlunge.wav", 0.4)
local sSplash = sound("rbxasset://sounds/impact_water.mp3", 0.5)
local sShot = sound("rbxasset://sounds/electronicpingshort.wav", 0.4)
local sBaque = sound("rbxasset://sounds/hit.wav", 0.7)   -- o choque dos ombros dos Urfa
sBaque.PlaybackSpeed = 0.55
local function play(s) s:Play() end
-- sons próprios do jogo (sintetizados em sons/gerar_sons.py e enviados à conta). Ambiente em laço:
-- chuva, vento nas folhas e o som abafado de debaixo d'água; mais os sons do Rafael e dos bichos.
-- Mybos é "quase silêncio: sem pássaros nem insetos cantando, só chuva, folhas e vento".
rig.SONS = {bolhas = 124556183393060, chuva = 74038223638021, vento = 82121227136284, submerso = 134578813291718,
	trovao = 119583794777355, zumbido = 110886509573652, mordida = 131958499493923, respiro = 102010812821612,
	chul = 100514417820232, rosnado = 88882643819598}
rig.sons = {}
for nome, id in pairs(rig.SONS) do
	local sd = sound("rbxassetid://" .. id, 0)
	sd.Name = "Som_" .. nome
	rig.sons[nome] = sd
end
for _, nome in ipairs({"chuva", "vento", "submerso", "zumbido"}) do
	rig.sons[nome].Looped = true
	rig.sons[nome].Volume = 0
	rig.sons[nome]:Play()
end
rig.sons.mordida.Volume = 0.6
rig.sons.respiro.Volume = 0.45
rig.sons.bolhas.Volume = 0.4
rig.sons.trovao.Volume = 1
-- Reserva: se um som próprio não carregar (o Roblox pode recusar áudio enviado pela API), ele troca
-- sozinho por um som público da biblioteca licenciada da própria Roblox (ProSoundEffects), parecido.
-- vel: velocidade base (o gemido da Chulnogroth sai do canto de baleia, mais grave); corte: segundos
-- tocados de um som longo (o trovão distante tem mais de um minuto).
rig.SONS_RESERVA = {
	chuva = {id = 9112854469}, vento = {id = 9114057104}, submerso = {id = 9112889917},
	trovao = {id = 9120018411, corte = 8}, zumbido = {id = 9113752989}, mordida = {id = 9125466463},
	respiro = {id = 9113586144}, bolhas = {id = 9125409816}, chul = {id = 9126210261, vel = 0.6},
	rosnado = {id = 9114628818, vel = 0.9},
}
rig.velSom, rig.corteSom = {}, {}
function rig.tocar(nome)
	local sd = rig.sons[nome]
	sd:Play()
	local c = rig.corteSom[nome]
	if c then task.delay(c, function() if sd.IsPlaying then sd:Stop() end end) end
end
local function usarReserva(nome)
	local r = rig.SONS_RESERVA[nome]
	local sd = rig.sons[nome]
	if not r or sd:GetAttribute("reserva") then return end
	sd:SetAttribute("reserva", true)
	local tocando = sd.IsPlaying or sd.Looped
	sd.SoundId = "rbxassetid://" .. r.id
	rig.velSom[nome], rig.corteSom[nome] = r.vel, r.corte
	sd.PlaybackSpeed = r.vel or 1
	if tocando and sd.Looped then sd:Play() end
end
-- diagnóstico: o Roblox não avisa quando um áudio não carrega. Os que falham passam para a reserva;
-- se nem a reserva carregar, uma faixa amarela no pé da tela lista os nomes (some sozinha).
task.spawn(function()
	local porId = {}
	local lista = {}
	for nome, sd in pairs(rig.sons) do table.insert(lista, sd) porId[tostring(rig.SONS[nome])] = nome end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(lista, function(id, estado)
			if estado ~= Enum.AssetFetchStatus.Success then
				local nome = porId[tostring(id):match("%d+$") or ""]
				if nome then usarReserva(nome) end
			end
		end)
	end)
	task.wait(6)
	for nome, sd in pairs(rig.sons) do
		if not sd.IsLoaded or sd.TimeLength <= 0 then usarReserva(nome) end
	end
	task.wait(8)
	local nomes, reservas = {}, 0
	for nome, sd in pairs(rig.sons) do
		if sd:GetAttribute("reserva") then reservas = reservas + 1 end
		if not sd.IsLoaded or sd.TimeLength <= 0 then table.insert(nomes, nome) end
	end
	rig.sonsReserva = reservas
	if #nomes > 0 then
		table.sort(nomes)
		rig.sonsFalhos = nomes
		diag.BackgroundColor3 = Color3.fromRGB(120, 96, 10)
		diag.Text = "Sons que não carregaram (" .. #nomes .. " de " .. #lista .. "): " .. table.concat(nomes, ", ")
		diag.Visible = true
		task.delay(25, function() if diag.Text:sub(1, 4) == "Sons" then diag.Visible = false end end)
	end
end)
-- um som que sai de um ponto do mundo (a cabeça da Chulnogroth, uma Tambor-mordedora): 3D, some com a distância
function rig.somEm(nome, parte, vol, velocidade)
	if not (parte and parte.Parent) then return end
	local sd = rig.sons[nome]:Clone()
	sd.Looped = false
	sd.Volume = vol or 0.8
	sd.PlaybackSpeed = (velocidade or 1) * (rig.velSom[nome] or 1)
	sd.RollOffMode = Enum.RollOffMode.InverseTapered
	sd.RollOffMinDistance = 6 * S
	sd.RollOffMaxDistance = 140 * S
	sd.Parent = parte
	sd:Play()
	task.delay(12, function() sd:Destroy() end)
end
-- volumes do ambiente, a cada quadro: chuva e vento por fora; debaixo d'água, tudo abafado
function rig.ambienteSons(dt, rainK, storm, under, enxame)
	local S2 = rig.sons
	local function para(sd, alvo)
		sd.Volume = lerp(sd.Volume, alvo, math.min(1, dt * 1.5))
		if alvo > 0.01 and not sd.IsPlaying then sd:Play() end   -- se o laço parou (ou nem começou), recomeça
	end
	para(S2.chuva, (under and 0.15 or 0.9) * clamp(rainK * 1.5, 0.25, 1))
	para(S2.vento, (under and 0.06 or 1) * (storm and 1 or 0.4))
	para(S2.submerso, under and 0.75 or 0)
	para(S2.zumbido, enxame or 0)
end

-- ================================================================ estados
local state = "titulo"
local prevState = "jogo"
local DEFAULT_MIN, DEFAULT_MAX = 22, 70
-- modo observador: um naturalista invisível que passeia por terra, água e ar, em primeira pessoa.
-- O Rafael fica guardado fora do mapa (ninguém o ataca nem foge dele) e volta ao mesmo lugar.
local obs = {on = false, pos = V(0, 0, 0), plSave = nil}
local function setCameraNormal()
	if obs.on then
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = 0.5
	else
		local g = rig.tam and rig.tam() or 1   -- Rafael maior, câmera mais afastada
		player.CameraMinZoomDistance = DEFAULT_MIN * g
		player.CameraMaxZoomDistance = DEFAULT_MAX * g
	end
	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = foco
end
-- o Roblox aponta a câmera para o personagem quando ele nasce: devolve a câmera para o Rafael
player.CharacterAdded:Connect(function()
	task.wait(0.3)
	if state == "jogo" or state == "foto" or state == "pausa" then setCameraNormal() end
end)
local function setFase(i)
	fase = ((i - 1) % #FASES) + 1
	faseT = 0
	phaseName.Text = FASES[fase].n
	toast(FASES[fase].msg, 6)
end
-- salvamento automático: o servidor guarda o caderno e a partida em andamento
local remotes = nil
local savedRun = nil
local function obsSet(on)
	if on == obs.on then return end
	obs.on = on
	if on then
		obs.plSave = pl.pos
		obs.pos = pl.pos + V(0, 1.6, 0)
		pl.pos = V(0, -500, ZMIN - 400)
		setVisible(rafael, false)
		toast("Modo observador: joystick para andar, arraste para olhar, Subir e Descer para voar ou mergulhar.", 6)
	else
		if obs.plSave then pl.pos = obs.plSave end
		obs.plSave = nil
		setVisible(rafael, true)
	end
	meters.Visible, status.Visible, bBite.Visible = not on, not on, not on
	obsTag.Visible = on
	pObs.Text = on and "Voltar a ser Rafael" or "Modo observador"
	setCameraNormal()
end
-- joystick padrão do Roblox: lê o vetor de movimento do PlayerModule (thumbstick no celular, WASD no PC)
local controles = nil
task.spawn(function()
	local okPM, pm = pcall(function() return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 20)) end)
	if okPM and pm then controles = pm:GetControls() end
end)
local function moverPadrao()
	if not controles then return 0, 0 end
	local okM, v = pcall(function() return controles:GetMoveVector() end)
	if okM and v then
		if v.Magnitude > 0.1 and joy.Visible and not UIS.KeyboardEnabled then joy.Visible = false rig.joyPadrao = true end   -- o padrão já move: some o de reserva
		return v.X, -v.Z
	end
	return 0, 0
end
local function updateObs(dt)
	local kx, ky = 0, 0
	if UIS:IsKeyDown(Enum.KeyCode.D) or UIS:IsKeyDown(Enum.KeyCode.Right) then kx = kx + 1 end
	if UIS:IsKeyDown(Enum.KeyCode.A) or UIS:IsKeyDown(Enum.KeyCode.Left) then kx = kx - 1 end
	if UIS:IsKeyDown(Enum.KeyCode.W) or UIS:IsKeyDown(Enum.KeyCode.Up) then ky = ky + 1 end
	if UIS:IsKeyDown(Enum.KeyCode.S) or UIS:IsKeyDown(Enum.KeyCode.Down) then ky = ky - 1 end
	local mx, my = moverPadrao()
	local ix, iy = clamp(input.x + kx + mx, -1, 1), clamp(input.y + ky + my, -1, 1)
	local up = (input.up == 1 or UIS:IsKeyDown(Enum.KeyCode.Space)) and 1 or 0
	local down = (input.down == 1 or UIS:IsKeyDown(Enum.KeyCode.LeftShift)) and 1 or 0
	input.bite = false
	local look, right = camera.CFrame.LookVector, camera.CFrame.RightVector
	local fl, rt = V(look.X, 0, look.Z), V(right.X, 0, right.Z)
	if fl.Magnitude > 0.01 then fl = fl.Unit end
	if rt.Magnitude > 0.01 then rt = rt.Unit end
	local mv = fl * iy + rt * ix
	if mv.Magnitude > 1 then mv = mv.Unit end
	local sp = (obs.pos.Y > 2) and 11 or 7
	local p = obs.pos + mv * sp * dt
	local x, z = clamp(p.X, rig.LIM.x0, rig.LIM.x1), clamp(p.Z, rig.LIM.z0, rig.LIM.z1)
	local y = clamp(p.Y + (up - down) * 4.5 * dt, math.max(H(x, z), chao(x, z)) + 1.1, 45)
	obs.pos = rig.colisoesObservador(V(x, y, z), 0.6)
	x, y, z = obs.pos.X, obs.pos.Y, obs.pos.Z
	local fy = y
	if math.abs(fy) < 0.25 then fy = (fy < 0) and -0.25 or 0.25 end   -- nunca exatamente na linha d'água
	foco.CFrame = CFrame.new(W(V(x, fy, z)))
end
local function runAtual()
	if pl.dead then return nil end
	local pp = (obs.on and obs.plSave) or pl.pos
	return {x = pp.X, y = pp.Y, z = pp.Z, yaw = pl.yaw, vida = pl.vida, fome = pl.fome, ar = pl.ar, calor = pl.calor, fase = fase, faseT = faseT, poison = pl.poison, hora = rig.hora, cresc = pl.cresc}
end
local function salvar(comPartida)
	if not remotes then return end
	local run = nil
	if comPartida then run = runAtual() end
	if rig.saga and rig.saga.ativa then run = savedRun end   -- a saga não apaga a partida livre guardada
	local sg = rig.saga and rig.saga.progresso() or nil
	pcall(function() remotes.Salvar:FireServer({caderno = caderno, run = run, saga = sg}) end)
end
local function atualizarTitulo()
	if savedRun then
		bCont.Visible = true
		bCont.Position = UDim2.new(0.05, 0, 0.12, 250)
		bPlay.Position = UDim2.new(0.05, 0, 0.12, 314)
		bCad2.Position = UDim2.new(0.05, 230, 0.12, 314)
		bObs.Position = UDim2.new(0.05, 440, 0.12, 314)
		keysL.Position = UDim2.new(0.05, 0, 0.12, 444)
		if rig.saga then rig.saga.botao.Position = UDim2.new(0.05, 0, 0.12, 378) end
		if workspace:GetAttribute("TerrenoPronto") then bPlay.Text = "Novo jogo" end
	else
		bCont.Visible = false
		bPlay.Position = UDim2.new(0.05, 0, 0.12, 250)
		bCad2.Position = UDim2.new(0.05, 230, 0.12, 250)
		bObs.Position = UDim2.new(0.05, 440, 0.12, 250)
		keysL.Position = UDim2.new(0.05, 0, 0.12, 380)
		if rig.saga then rig.saga.botao.Position = UDim2.new(0.05, 0, 0.12, 314) end
		if workspace:GetAttribute("TerrenoPronto") then bPlay.Text = "Jogar" end
	end
	if rig.saga then rig.saga.textoBotao() end
end
local function startGame(continuar)
	obsSet(false)
	pl.pos = V(cxAt(-330), -1.6, -330)
	pl.yaw, pl.vida, pl.fome, pl.ar, pl.calor, pl.poison, pl.dead, pl.cresc = 0, 100, 85, 100, 70, 0, false, 0
	bloom, padCount = 0, 0
	for _, c in ipairs(cells) do c.cleared = 0 refreshCell(c) end
	setFase(1)
	local r = (continuar == true) and savedRun or nil
	if r then
		pl.pos = V(clamp(r.x or 0, rig.LIM.x0, rig.LIM.x1), r.y or -1.6, clamp(r.z or -330, rig.LIM.z0, rig.LIM.z1))
		pl.yaw = r.yaw or 0
		pl.vida, pl.fome, pl.ar, pl.calor, pl.poison = r.vida or 100, r.fome or 85, r.ar or 100, r.calor or 70, r.poison or 0
		if pl.vida < 10 then pl.vida = 10 end
		pl.cresc = clamp(tonumber(r.cresc) or 0, 0, 1)
		setFase(math.floor(r.fase or 1))
		faseT = r.faseT or 0
		rig.hora = r.hora or rig.hora
		toast("Partida retomada. " .. FASES[fase].msg, 6)
	end
	titleO.Visible, deadO.Visible, pauseO.Visible, cadO.Visible = false, false, false, false
	hud.Visible = true
	state = "jogo"
	setCameraNormal()
end
local function pause(on)
	if on then
		state = "pausa"
		pInfo.Text = "Fase: " .. FASES[fase].n .. ". Caderno: " .. cadN() .. "/" .. #ESP .. " espécies."
		pauseO.Visible = true
	else
		pauseO.Visible = false
		state = "jogo"
	end
end
local function openCad(from)
	prevState = from
	renderCad()
	cadO.Visible = true
	state = "caderno"
end
local function die(why)
	if pl.dead then return end
	pl.dead = true
	state = "morto"
	dWhy.Text = why .. "\n\nNo Merbos, a complacência é mortal. O caderno de campo foi mantido."
	deadO.Visible = true
	hud.Visible = false
	if rig.saga and rig.saga.ativa then return end
	savedRun = nil
	salvar(false)
	atualizarTitulo()
end
bPlay.MouseButton1Click:Connect(function() if workspace:GetAttribute("TerrenoPronto") then startGame(false) end end)
bCont.MouseButton1Click:Connect(function() if workspace:GetAttribute("TerrenoPronto") then startGame(true) end end)
bObs.MouseButton1Click:Connect(function()
	if workspace:GetAttribute("TerrenoPronto") then
		startGame(savedRun ~= nil)
		obsSet(true)
	end
end)
local confirmaAte = 0
cadReset.MouseButton1Click:Connect(function()
	if os.clock() < confirmaAte then
		confirmaAte = 0
		for k in pairs(caderno) do caderno[k] = nil end
		caderno.rafael = true
		renderCad()
		salvar(prevState == "jogo")
		cadReset.Text = "Caderno apagado"
		task.delay(2, function() cadReset.Text = "Apagar caderno" end)
	else
		confirmaAte = os.clock() + 4
		cadReset.Text = "Toque de novo para apagar"
		task.delay(4, function() if os.clock() >= confirmaAte then cadReset.Text = "Apagar caderno" end end)
	end
end)
bCad2.MouseButton1Click:Connect(function() openCad("titulo") end)
bCad.MouseButton1Click:Connect(function() openCad("jogo") end)
cadClose.MouseButton1Click:Connect(function()
	cadO.Visible = false
	state = prevState
	if state == "jogo" then setCameraNormal() end
end)
bMenu.MouseButton1Click:Connect(function() pause(true) end)
pGo.MouseButton1Click:Connect(function() pause(false) end)
pNext.MouseButton1Click:Connect(function() if not (rig.saga and rig.saga.ativa) then setFase(fase + 1) end pause(false) end)
pObs.MouseButton1Click:Connect(function() pause(false) obsSet(not obs.on) end)
pRestart.MouseButton1Click:Connect(function()
	if rig.saga and rig.saga.ativa then pauseO.Visible = false rig.saga.reiniciar() else startGame(false) end
end)
local function toTitle()
	if rig.saga and rig.saga.ativa then
		rig.saga.sair()
	elseif not pl.dead then
		savedRun = runAtual()
		salvar(true)
	end
	pauseO.Visible, deadO.Visible, hud.Visible = false, false, false
	titleO.Visible = true
	state = "titulo"
	atualizarTitulo()
end
pTitle.MouseButton1Click:Connect(toTitle)
rig.saga = require(script:WaitForChild("Saga"))({V = V, S = S, W = W, R = R, clamp = clamp, H = H, chao = chao, cxAt = cxAt, hwAt = hwAt,
	pl = pl, chul = chul, gulmars = gulmars, glorms = rig.glorms, soberanasPos = soberanasPos, ZMAX = ZMAX,
	tambores = tambores, cupulas = cupulas, schools = schools, nohus = nohus, toast = toast,
	frame = frame, label = label, button = button, corner = corner, overlay = overlay, PANEL = PANEL, MOSS = MOSS, COPPER = COPPER,
	hud = hud, titleO = titleO, world = world, clearAround = clearAround, startGame = startGame, toTitle = toTitle,
	salvar = function() salvar(false) end, setFase = setFase, setFaseT = function(v) faseT = v end, setBloom = function(v) bloom = v end,
	getState = function() return state end, setState = function(v) state = v end,
	rig = rig, enfeitarLabirinto = function(p) rig.enfeitarLabirinto(p) end, pedraLisa = function(p) rig.pedraLisa(p) end})
require(script:WaitForChild("Crescimento"))({pl = pl, V = V, toast = toast, label = label, frame = frame, corner = corner,
	meters = meters, status = status}, rig)
require(script:WaitForChild("Povoar"))({V = V, S = S, W = W, R = R, TAU = TAU, H = H, chao = chao, cxAt = cxAt, hwAt = hwAt,
	plantFolder = plantFolder}, rig)
task.spawn(function()   -- a terra firme ganha capim, taboas, pedras, cogumelos, musgo... depois dos modelos
	while not (workspace:GetAttribute("TerrenoPronto") and workspace:GetAttribute("ModelosProntos")) do task.wait(1) end
	local pasta = game:GetService("ReplicatedStorage"):WaitForChild("ModelosKappa", 30)
	task.wait(4)
	if pasta then local okP, errP = pcall(rig.povoarTerra, pasta) if not okP then warn(errP) end end
end)
require(script:WaitForChild("EpisodioI"))({V = V, S = S, W = W, R = R, TAU = TAU, clamp = clamp, H = H, chao = chao,
	pose = pose, setAnim = setAnim, world = world}, rig)
rig.ajustarCamera = function() if state == "jogo" and not obs.on then setCameraNormal() end end
if workspace:GetAttribute("KappaTeste") then shared.Kappa = {rig = rig, pl = pl, chul = chul, ents = ents, tambores = tambores} end   -- só no teste automático
atualizarTitulo()
dGo.MouseButton1Click:Connect(function()
	if rig.saga and rig.saga.ativa then deadO.Visible = false rig.saga.reiniciar() else startGame(false) end
end)
dTitle.MouseButton1Click:Connect(toTitle)

-- ================================================================ foto
local RAIO = {lagarta = 0.5, glorm = 2.6, blundrith = 2, jacinto = 2.5, mariposa = 0.4, nohu = 3, urfa = 2, threll = 0.35, broad = 0.7, cupula = 1, gulmar = 1.1, tambor = 1.4, asa = 1.3, chul = 8, soberana = 5, lirio = 1.6}
-- cenário da saga: cipós, raízes e gavinhas pendendo em volta da Soberana do labirinto, e a pedra lisa
local function moldesDe(tipos)
	local l = {}
	local pasta = game:GetService("ReplicatedStorage"):FindFirstChild("ModelosKappa")
	if pasta then for _, m in ipairs(pasta:GetChildren()) do if tipos[m:GetAttribute("tipo") or ""] then l[#l + 1] = m end end end
	return l
end
function rig.enfeitarLabirinto(c)
	if rig.labirinto then rig.labirinto:Destroy() end
	local pasta = Instance.new("Folder")
	pasta.Name = "LabirintoDeRaizes"
	pasta.Parent = plantFolder
	rig.labirinto = pasta
	local moldes = moldesDe({cipo = true, raiz = true, gavinha = true})
	for k = 1, 22 do
		local a, d = k * 2.4 + R(-0.3, 0.3), R(2.5, 11)
		local x, z = c.X + math.cos(a) * d, c.Z + math.sin(a) * d
		local fundo = chao(x, z)
		local alt = math.max(1.5, -fundo - 0.4)
		if #moldes > 0 then
			pcall(function()
				local m = moldes[(k - 1) % #moldes + 1]:Clone()
				local _, sz = m:GetBoundingBox()
				local rot = CFrame.new()
				if sz.X >= sz.Y and sz.X >= sz.Z then rot = CFrame.Angles(0, 0, math.rad(90)) elseif sz.Z >= sz.Y then rot = CFrame.Angles(math.rad(90), 0, 0) end
				m:ScaleTo(m:GetScale() * (alt * S) / math.max(sz.X, sz.Y, sz.Z, 0.01))
				local virar = (m:GetAttribute("tipo") ~= "gavinha") and CFrame.Angles(math.pi, 0, 0) or CFrame.new()   -- igual ao tapete
				m:PivotTo(CFrame.new(x * S, 0, z * S) * CFrame.Angles(0, R(0, TAU), 0) * rot * virar)
				local cf, s2 = m:GetBoundingBox()
				m:PivotTo(m:GetPivot() + Vector3.new(0, -0.1 * S - (cf.Position.Y + s2.Y / 2), 0))
				for _, d2 in ipairs(m:GetDescendants()) do
					if d2:IsA("BasePart") then d2.Anchored, d2.CanCollide, d2.CanQuery, d2.CanTouch, d2.CastShadow = true, false, false, false, false end
				end
				m.Parent = pasta
			end)
		else
			rig.cylBetween(V(x, -0.1, z), V(x + R(-0.4, 0.4), fundo + 0.3, z + R(-0.4, 0.4)), 0.06, Color3.fromRGB(40, 26, 44))
		end
	end
end
function rig.pedraLisa(p)
	if rig.pedra then rig.pedra:Destroy() rig.pedra = nil end
	local moldes = moldesDe({rocha = true})
	if #moldes == 0 then return end
	pcall(function()
		local m = moldes[1]:Clone()
		for _, mm in ipairs(moldes) do if string.find(mm.Name, "4038061999") then m:Destroy() m = mm:Clone() break end end
		local _, sz = m:GetBoundingBox()
		m:ScaleTo(m:GetScale() * (3.2 * S) / math.max(sz.Y, 0.01))
		m:PivotTo(CFrame.new(p.X * S, 0, p.Z * S) * CFrame.Angles(0, R(0, TAU), 0))
		local cf, s2 = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() + Vector3.new(0, (chao(p.X, p.Z) - 0.3) * S - (cf.Position.Y - s2.Y / 2), 0))
		m.Parent = plantFolder
		rig.pedra = m
	end)
end
-- modo observador: a câmera também não atravessa pedras, plantas e bichos
function rig.colisoesObservador(p, r)
	p = sairObst(p, r)
	if chul.m.mesh and chul.ccf then p = rig.colideChul(chul.m, chul.ccf, p, r) end
	for _, e in ipairs(nohus) do if e.macho and e.cf then p = rig.colideNohu(e, p, r) end end
	for _, e in ipairs(ents) do
		local raio = RAIO[e.sp]
		if raio and e.alive and e.sp ~= "chul" and not (e.sp == "nohu" and e.macho) and e.pos and (e.fixed or (e.m and e.m.visible)) then
			if e.sp == "blundrith" and e.pts then
				for _, q in ipairs(e.pts) do p = rig.sairElipsoide(p, q + V(0, 0.42, 0), V(0.9 + r, 0.6 + r, 0.9 + r)) end
			elseif e.sp == "soberana" or e.sp == "jacinto" or e.sp == "lirio" then
				-- plantas: o caule, do leito até a altura dele (a copa e as flores não barram)
				local topo = (e.sp == "soberana") and 5 or ((e.sp == "jacinto") and 3 or 1)
				local d = V(p.X - e.pos.X, 0, p.Z - e.pos.Z)
				local m = ((e.sp == "soberana") and 1.2 or 0.7) + r
				if p.Y < topo and d.Magnitude < m and d.Magnitude > 1e-3 then p = V(e.pos.X, p.Y, e.pos.Z) + d.Unit * m end
			else
				local c = e.pos + V(0, (e.sp == "glorm") and 1.4 or ((e.sp == "urfa") and 1.3 * (e.esc or 1) or 0), 0)
				p = rig.sairElipsoide(p, c, V(raio + r, raio * 0.7 + r, raio + r))
			end
		end
	end
	return p
end
local function entPos(e)
	if e.sp == "chul" then
		if camera.CFrame.Position.Y > 0 then return e.headPos end
		return e.pos + V(0, 4.5, 0)
	end
	return e.pos
end
local function photoMode(on)
	if on then
		state = "foto"
		hud.Visible = false
		photoO.Visible = true
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = 0.5
		setVisible(rafael, false)
	else
		state = "jogo"
		photoO.Visible = false
		card.Visible = false
		hud.Visible = true
		if not obs.on then setVisible(rafael, true) end
		setCameraNormal()
	end
end
local function takePhoto()
	play(sShot)
	flash.BackgroundTransparency = 0.1
	local camPos = camera.CFrame.Position
	local best, bs = nil, math.huge
	for _, e in ipairs(ents) do
		local vis = e.alive and (e.fixed or (e.m and e.m.visible))
		if vis then
			local p = entPos(e)
			local d = (W(p) - camPos).Magnitude / S
			local camUp = camPos.Y > 0
			local okMedium = not ((camUp and p.Y < -2.2) or ((not camUp) and p.Y > 1.5))
			if okMedium and d < 70 then
				local sp, onScreen = camera:WorldToViewportPoint(W(p))
				if onScreen then
					local vs = camera.ViewportSize
					local nx, ny = (sp.X / vs.X) * 2 - 1, (sp.Y / vs.Y) * 2 - 1
					local size = RAIO[e.sp] / math.max(d, 0.1)
					if math.abs(nx) < 0.62 and math.abs(ny) < 0.62 and size > 0.035 then
						local s = (math.sqrt(nx * nx + ny * ny) + 0.15) / size
						if s < bs then bs, best = s, e end
					end
				end
			end
		end
	end
	for _, ch in ipairs(vp:GetChildren()) do if not ch:IsA("Camera") then ch:Destroy() end end
	if best then
		local info = ESPmap[best.sp]
		local novo = not caderno[best.sp]
		caderno[best.sp] = true
		if novo then salvar(true) end
		cadN()
		cName.Text = info.n .. (novo and " · nova!" or "")
		cSci.Text = info.s
		cTxt.Text = info.t
		cOk.Text = novo and "Guardar no caderno" or "Fechar"
		-- o retrato: uma cópia do modelo dentro do cartão
		local src = (best.m and best.m.model) or best.retrato
		if src then
			local clone = src:Clone()
			clone.Parent = vp
			local cf, size = clone:GetBoundingBox()
			local r = math.max(size.X, size.Y, size.Z)
			vpCam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(r * 0.9, r * 0.5, r * 0.9), cf.Position)
		end
	else
		cName.Text = "Nada de novo no quadro"
		cSci.Text = "Só água, chuva e folhas."
		cTxt.Text = "Aproxime-se e mantenha o animal ou a planta dentro do quadro."
		cOk.Text = "Fechar"
	end
	card.Visible = true
	state = "cartao"
end
bPhoto.MouseButton1Click:Connect(function() if state == "jogo" then photoMode(true) end end)
bShotX.MouseButton1Click:Connect(function() photoMode(false) end)
bShot.MouseButton1Click:Connect(function() if state == "foto" then takePhoto() end end)
cOk.MouseButton1Click:Connect(function() photoMode(false) end)

UIS.InputBegan:Connect(function(io, processed)
	if processed then return end
	local k = io.KeyCode
	if k == Enum.KeyCode.E and state == "jogo" then input.bite = true end
	if k == Enum.KeyCode.F then
		if state == "jogo" then photoMode(true) elseif state == "foto" then takePhoto() end
	end
	if k == Enum.KeyCode.C and state == "jogo" then openCad("jogo") end
end)

-- ================================================================ mecânicas do jogador
local function fwdVec() return V(math.sin(pl.yaw), 0, math.cos(pl.yaw)) end
local function headPos() local g = rig.tam() return pl.pos + fwdVec() * (2.6 * g) + V(0, 0.2 * g, 0) end
local function eat(e)
	if rig.saga then rig.saga.evento("come", e) end
	e.alive = false
	if e.sp == "gulmar" then e.respawn = 90 elseif e.sp == "cupula" then e.respawn = 60 else e.respawn = 30 end
	setVisible(e.m, false)
	pl.fome = math.min(100, pl.fome + e.food)
	rig.crescer(e.food)
	local flor = FASES[fase].id == "floracao"
	if e.sp == "broad" and flor then
		pl.poison = math.max(pl.poison, 10)
		toast("Gosto de veneno. A presa estava fraca porque estava envenenada: uma armadilha de flores.", 5)
	elseif e.sp == "gulmar" and e.kid then
		toast("Um filhote de Gulmar. A mãe não estava perto o bastante.", 4)
	elseif e.sp == "gulmar" then
		if rnd() < 0.35 then
			pl.poison = math.max(pl.poison, 12)
			toast("A Gulmar guarda toxinas no fígado. Rafael mordeu o ponto errado.", 5)
		else
			toast("Uma Gulmar no alto do tapete: vulnerável. Refeição farta.", 4)
		end
	elseif e.sp == "cupula" then
		e.hp = 2
		toast("Presa blindada esmagada. É para isso que serve o bico de ferro.", 3)
	else
		once("come1", "Cada mordida afia as bordas do bico, umas contra as outras.", 3)
	end
end
local function doBite()
	if pl.biteT > 0 then return end
	pl.biteT, pl.bite = 0.55, 0.3
	rig.tocar("mordida")
	if pl.pos.Y < -0.8 then rig.sons.bolhas.PlaybackSpeed = 0.8 + math.random() * 0.4 rig.tocar("bolhas") end
	local hp = headPos()
	local gT = rig.tam()
	local hit, hd = nil, math.max(2.6 * gT, 1.3)
	for _, e in ipairs(ents) do
		if e.alive and not e.fixed and e.sp ~= "asa" and e.sp ~= "chul" and e.sp ~= "urfa" and e.sp ~= "nohu" and e.sp ~= "mariposa" and e.sp ~= "blundrith" and e.sp ~= "glorm" and e.sp ~= "lagarta" and e.m.visible then
			local d = (e.pos - hp).Magnitude
			local r = 1.8
			if e.sp == "tambor" then r = 3 elseif e.sp == "cupula" then r = 2.3 elseif e.sp == "gulmar" and e.kid then r = 1.5 elseif e.sp == "gulmar" then r = 2.2 end
			r = math.max(r * math.sqrt(gT), 1.2)   -- maior, alcança mais longe
			if d < r and d < hd then hd, hit = d, e end
		end
	end
	if not hit then
		for _, g in ipairs(rig.glorms) do
			if g.m.visible and (g.pos + V(0, 1.4, 0) - hp).Magnitude < 3.4 then
				g.recuaT, g.estado = 10, "recua"
				toast("A mordida empurra o Glorm para a escuridão.", 4)
				rig.saga.evento("mordeGlorm", g)
				return
			end
		end
	end
	if hit then
		if hit.sp == "tambor" then
			hit.hp = hit.hp - 15
			hit.cool = 1
			if hit.hp <= 0 then hit.flee, hit.hp = 8, 30 toast("A Tambor-mordedora recua, ferida.", 3) else toast("Na água, a mordida de Rafael é a mais forte do pântano.", 3) end
			return
		end
		if hit.sp == "cupula" then
			hit.hp = hit.hp - 1
			if hit.hp > 0 then toast("A carapaça racha. Mais uma mordida.", 2) return end
		end
		eat(hit)
		return
	end
	if pl.mode == "agua" and pl.pos.Y > -1.6 and covered(hp.X, hp.Z) then
		clearAround(hp.X, hp.Z, 1.6, 25)
		play(sSplash)
		once("rompe", "Rafael rompe o tapete por baixo e abre uma fresta para respirar.", 4)
	end
end

local function updatePlayer(dt)
	local kx, ky = 0, 0
	if UIS:IsKeyDown(Enum.KeyCode.D) or UIS:IsKeyDown(Enum.KeyCode.Right) then kx = kx + 1 end
	if UIS:IsKeyDown(Enum.KeyCode.A) or UIS:IsKeyDown(Enum.KeyCode.Left) then kx = kx - 1 end
	if UIS:IsKeyDown(Enum.KeyCode.W) or UIS:IsKeyDown(Enum.KeyCode.Up) then ky = ky + 1 end
	if UIS:IsKeyDown(Enum.KeyCode.S) or UIS:IsKeyDown(Enum.KeyCode.Down) then ky = ky - 1 end
	local mx, my = moverPadrao()
	local ix, iy = clamp(input.x + kx + mx, -1, 1), clamp(input.y + ky + my, -1, 1)
	local up = (input.up == 1 or UIS:IsKeyDown(Enum.KeyCode.Space)) and 1 or 0
	local down = (input.down == 1 or UIS:IsKeyDown(Enum.KeyCode.LeftShift)) and 1 or 0
	if input.bite then input.bite = false doBite() end
	local g = H(pl.pos.X, pl.pos.Z)
	if g > -0.7 then pl.mode = "terra" else pl.mode = "agua" end
	local cold = (pl.calor < 20) and 0.6 or 1
	local weak = (pl.vida < 25) and 0.75 or 1
	-- direção relativa à câmera (como no Roblox): o Rafael vira para onde o joystick aponta
	local look = camera.CFrame.LookVector
	local right = camera.CFrame.RightVector
	local fl = V(look.X, 0, look.Z)
	local rt = V(right.X, 0, right.Z)
	if fl.Magnitude > 0.01 then fl = fl.Unit end
	if rt.Magnitude > 0.01 then rt = rt.Unit end
	local mv = fl * iy + rt * ix
	local mag = math.min(1, mv.Magnitude)
	if mag > 0.05 then
		local want = math.atan2(mv.X, mv.Z)
		local diff = (want - pl.yaw + math.pi) % TAU - math.pi
		local turn = (pl.mode == "agua") and 2.4 or 1.2
		pl.yaw = pl.yaw + clamp(diff, -turn * dt, turn * dt)
	end
	local gT = rig.tam()
	local sp = ((pl.mode == "agua") and 6.2 * cold * weak or 1.3 * weak) * (1 + 0.2 * (gT - 1))
	local f = fwdVec()
	local nx = clamp(pl.pos.X + f.X * mag * sp * dt, rig.LIM.x0, rig.LIM.x1)
	local nz = clamp(pl.pos.Z + f.Z * mag * sp * dt, rig.LIM.z0, rig.LIM.z1)
	if FASES[fase].id == "furacao" and pl.mode == "agua" and pl.pos.Y > -3 then nz = math.min(ZMAX - 3, nz + dt * 2.2) end
	local ny = pl.pos.Y
	do
		local q = sairObst(V(nx, pl.pos.Y - 0.35, nz), 0.9 * gT)
		nx, nz = q.X, q.Z
	end
	local g2 = H(nx, nz)
	if pl.mode == "agua" and g2 <= -0.7 then
		-- na superfície, as folhas do tapete barram o caminho (para passar: mergulhar ou morder)
		local naSup = pl.pos.Y > -1.0
		local frente = covered(nx + f.X * 2.4, nz + f.Z * 2.4) or covered(nx, nz)
		if naSup and frente and not covered(pl.pos.X, pl.pos.Z) then
			nx, nz = pl.pos.X, pl.pos.Z
			g2 = H(nx, nz)
			once("trava", "As folhas do tapete barram o caminho na superfície. Mergulhe para passar por baixo, ou morda para abrir.", 5)
		end
		ny = ny + (up - down) * 3.2 * dt
		local cov = covered(nx, nz) or ((not naSup) and covered(nx + f.X * 2.4, nz + f.Z * 2.4))
		local top = cov and -1.25 or -0.3
		ny = clamp(ny, math.min(g2 + 0.75 * gT, top), top)
		if cov and ny > -1.35 and up == 1 then once("bate", "O tapete de Lírios-Lança fecha a superfície. Procure uma fresta, ou rompa-o com uma mordida.", 5) end
	else
		ny = lerp(ny, math.max(chao(nx, nz) + 0.5 * gT, -0.3), math.min(1, dt * 6))
	end
	if rig.saga then nx, ny, nz = rig.saga.movimento(pl.pos.X, pl.pos.Z, nx, ny, nz, dt) end
	pl.pos = V(nx, ny, nz)
	-- medidores
	local breathing = (pl.mode == "terra") or (pl.pos.Y > -0.6)
	if breathing then
		if pl.ar < 60 and pl.ar + dt * 40 >= 60 then play(sSplash) rig.tocar("respiro") end
		pl.ar = math.min(100, pl.ar + dt * 40)
	else
		pl.ar = math.max(0, pl.ar - dt * 100 / (55 * math.sqrt(gT)))   -- pulmões maiores, mais fôlego
	end
	pl.fome = math.max(0, pl.fome - dt * 0.5 * (1 + 0.5 * (gT - 1)))   -- e mais fome
	if pl.mode == "terra" then
		pl.calor = math.min(100, pl.calor + dt * 4)
		once("terra", "Em terra para se aquecer e digerir. Mas aqui ele só se arrasta pela lama.", 5)
	else
		pl.calor = math.max(0, pl.calor - dt * 0.75)
	end
	local dmg, why = 0, nil
	-- o mar: as tartarugas ainda só toleram água doce ou salobra; quanto mais longe no sal, mais dói
	local sal = (pl.mode == "agua") and clamp((pl.pos.Z - (Z_MAR + 25)) / 50, 0, 1) or 0
	pl.sal = sal
	if sal > 0 then
		dmg = dmg + 2 + 6 * sal
		why = "A água salgada. As tartarugas de Kappa ainda não toleram o mar: ele pertence aos Triops."
		once("mar", "Água salgada! O sal queima: as tartarugas só toleram água doce ou salobra. Volte para o rio.", 6)
	end
	if pl.ar <= 0 then dmg = dmg + 7 why = why or "Afogou-se sob o tapete. Não seria a primeira vez que uma floração afogaria um viajante desavisado." end
	if pl.fome <= 0 then dmg = dmg + 1.5 why = why or "Morreu de fome. No calor de Kappa, o metabolismo acelerado exige comer com frequência." end
	if pl.poison > 0 then pl.poison = pl.poison - dt dmg = dmg + 2 why = why or "O veneno do túmulo verde foi mais forte." end
	if dmg > 0 then
		pl.vida = pl.vida - dmg * dt * ((pl.ar <= 0 or pl.fome <= 0 or pl.sal > 0) and 1 or rig.defesa())
		pl.hurtT = math.max(pl.hurtT, 0.3)
	elseif pl.fome > 45 then
		pl.vida = math.min(100, pl.vida + dt * 1.2)
	end
	if pl.vida <= 0 then die(why or "Ferimentos demais.") end
	pl.biteT = math.max(0, pl.biteT - dt)
	pl.bite = math.max(0, pl.bite - dt)
	pl.hurtT = math.max(0, pl.hurtT - dt)
	-- pose e animação
	local moving = mag > 0.1
	local rate = 1.2
	if moving then rate = (pl.mode == "agua") and 5 or 3 end
	pl.anim = pl.anim + dt * rate
	local a = pl.anim
	local amp = (pl.mode == "agua") and 0.45 or 0.25
	for i, fin in ipairs(rafael.fins) do
		local ph = (i <= 2) and 0 or math.pi
		local rot = CFrame.Angles(0, fin.sx * math.cos(a + ph) * 0.3, fin.sx * math.sin(a + ph) * amp)
		setAnim(rafael, fin.idx, rot)
		for _, c in ipairs(fin.claws) do setAnim(rafael, c, rot) end
	end
	local hrot = CFrame.Angles(0, math.sin(a * 0.5) * 0.08, 0)
	for _, i in ipairs(rafael.headParts) do setAnim(rafael, i, hrot) end
	local jawOpen = 0
	if pl.bite > 0 then jawOpen = 0.55 * math.sin(pl.bite / 0.3 * math.pi) end
	setAnim(rafael, rafael.jaw, hrot * CFrame.Angles(jawOpen, 0, 0))
	setAnim(rafael, rafael.tail, CFrame.Angles(0, math.sin(a) * 0.2, 0))
	local pitch = 0
	if pl.mode == "agua" then pitch = clamp((up - down) * -0.25, -0.3, 0.3) else pitch = -(H(pl.pos.X + f.X * 2, pl.pos.Z + f.Z * 2) - H(pl.pos.X - f.X * 2, pl.pos.Z - f.Z * 2)) / 4 end
	local cf = CFrame.new(W(pl.pos)) * CFrame.Angles(0, pl.yaw, 0) * CFrame.Angles(pitch, 0, 0)
	rig.aplicarTamanho(rafael)
	pose(rafael, cf)
	foco.CFrame = CFrame.new(W(pl.pos + V(0, 1.2 * gT, 0)))
	if state == "foto" then foco.CFrame = CFrame.new(W(headPos() + V(0, 0.7, 0))) end
end

-- o Glorm: esconde-se sob as raízes (das Soberanas e do tapete), ronda pelo leito, abre as carcaças
-- blindadas na floração (depois chegam a Gulmar e o Blundrith) e não tolera o Rafael por perto
function rig.atualizarGlorms(dt, t, flor)
	local camP = camera.CFrame.Position
	for _, e in ipairs(rig.glorms) do
		if e.m and e.m.eraOculto then continue end   -- Episódio I: ainda não existe
		e.t = e.t - dt
		e.cool = math.max(0, e.cool - dt)
		local alvo, vel = nil, 0.7
		local dp = math.sqrt((pl.pos.X - e.pos.X) ^ 2 + (pl.pos.Z - e.pos.Z) ^ 2)   -- no plano
		local naAgua = pl.mode == "agua" and pl.pos.Y < -0.6 and pl.pos.Y < e.pos.Y + 4   -- mergulhado e perto da altura dele
		local carcaca = nil
		if flor and faseT > 25 then
			local md = 70
			for _, cc in ipairs(carcasses) do
				local d = (cc.cf.Position / S - e.pos).Magnitude
				if d < md then carcaca, md = cc, d end
			end
		end
		if (e.estado == "ameaca" or e.estado == "ataca") and (state ~= "jogo" or obs.on) then e.estado, e.t = "ronda", 3 end
		e.recuaT = math.max(0, (e.recuaT or 0) - dt)
		if e.recuaT > 0 then
			local fora = V(e.pos.X - pl.pos.X, 0, e.pos.Z - pl.pos.Z)
			if fora.Magnitude < 0.01 then fora = V(0, 0, 1) end
			alvo, vel, e.estado = e.pos + fora.Unit * 8, 2.2, "recua"
			if e.recuaT <= dt then e.estado, e.t, e.cool = "ronda", 5, 8 end
		elseif e.estado == "ameaca" then
			alvo, vel = nil, 0
			if e.t <= 0 then
				if dp < 6 and naAgua then e.estado, e.atkT, e.golpe = "ataca", 0.9, true else e.estado, e.t = "ronda", 4 end
			end
		elseif e.estado == "ataca" then
			e.atkT = e.atkT - dt
			alvo, vel = pl.pos, 3.6
			if e.golpe and e.atkT < 0.35 then
				e.golpe = false
				if dp < 3.4 and naAgua then
					pl.vida = pl.vida - 14 * rig.defesa()
					pl.hurtT = 0.6
					once("glorm_ataque", "O Glorm investiu! Quase tão feroz quanto um hipopótamo: não chegue perto do esconderijo dele.", 6)
					if pl.vida <= 0 then die("Esmagado pelo bico de um Glorm. O maior dos carniceiros não divide o território.") end
				end
			end
			if e.atkT <= 0 then e.estado, e.t, e.cool = "ronda", 4, 6 end
		elseif dp < 6.5 and naAgua and e.cool <= 0 and state == "jogo" and not obs.on then
			e.estado, e.t = "ameaca", 1.4
			rig.somEm("rosnado", e.m.parts[1], 1, 0.55)
			once("glorm_ameaca", "Um Glorm escancara o bico: é um aviso. Afaste-se!", 5)
		elseif carcaca then
			local cp = carcaca.cf.Position / S
			if (V(cp.X, 0, cp.Z) - V(e.pos.X, 0, e.pos.Z)).Magnitude > 3 then
				e.estado, alvo = "vaiCarcaca", cp
			else
				e.estado, alvo, vel = "come", nil, 0
				e.yawAlvo = math.atan2(cp.X - e.pos.X, cp.Z - e.pos.Z)
				if dp < 25 then once("glorm_come", "O Glorm força a carcaça blindada com o bico. Depois dele vêm a Gulmar e o Blundrith.", 7) end
			end
		elseif e.estado == "esconde" then
			if e.t <= 0 then
				e.estado, e.t = "ronda", R(25, 45)
				local p = waterPoint(0.5, -2.5)
				if (p - e.home).Magnitude > 45 then p = e.home + V(R(-15, 15), 0, R(-15, 15)) end
				e.alvo = V(p.X, 0, p.Z)
			end
			alvo = e.home
		else
			if e.estado ~= "ronda" then e.estado, e.t = "ronda", R(20, 40) end
			if e.t <= 0 then
				e.estado, e.t = "esconde", R(30, 60)
			elseif (V(e.alvo.X, 0, e.alvo.Z) - V(e.pos.X, 0, e.pos.Z)).Magnitude < 1.5 then
				local p = e.home + V(R(-25, 25), 0, R(-25, 25))
				e.alvo = V(p.X, 0, p.Z)
			end
			alvo = e.alvo
		end
		e.vel = 0
		if H(e.pos.X, e.pos.Z) > -1.8 and e.estado ~= "ataca" then alvo = V(cxAt(e.pos.Z), 0, e.pos.Z) vel = 0.8 end   -- fora d'água: volta ao rio
		if alvo then
			local d = V(alvo.X - e.pos.X, 0, alvo.Z - e.pos.Z)
			if d.Magnitude > 0.6 then
				local ya = math.atan2(d.X, d.Z)
				e.yaw = e.yaw + ((((ya - e.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * ((vel > 2) and 3 or 0.9))
				local nx, nz = e.pos.X + math.sin(e.yaw) * vel * dt, e.pos.Z + math.cos(e.yaw) * vel * dt
				if H(nx, nz) < -1.8 or H(nx, nz) < H(e.pos.X, e.pos.Z) - 0.005 then   -- em terra, só desce para a água
					e.pos = V(nx, e.pos.Y, nz)
					e.vel = vel
				else
					e.yaw = e.yaw + dt * 1.5   -- a margem: vira e procura outro caminho
					if e.estado == "ronda" then e.alvo = V(e.home.X, 0, e.home.Z) end
				end
			end
		elseif e.yawAlvo then
			e.yaw = e.yaw + ((((e.yawAlvo - e.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * 1.5)
		end
		if e.estado == "ameaca" then
			local d = pl.pos - e.pos
			e.yaw = e.yaw + ((((math.atan2(d.X, d.Z) - e.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * 4)
		end
		e.pos = sairObst(e.pos, 1.4)
		e.pos = rig.desviar(e.pos, 2, -1.8)
		local yG, incG, rolG = rig.terrenoPatas(e.pos.X, e.pos.Z, e.yaw, 1.2, 1.4)
		e.pos = V(e.pos.X, lerp(e.pos.Y, yG - 0.05, math.min(1, dt * 3)), e.pos.Z)
		e.inc = lerp(e.inc or incG, incG, math.min(1, dt * 4))
		e.rol = lerp(e.rol or rolG, rolG, math.min(1, dt * 4))
		local vis = (W(e.pos) - camP).Magnitude < 90 * S
		setVisible(e.m, vis)
		if vis then
			local bob = 0
			if e.m.mesh then bob = rig.animarGlorm(e.m, t, dt, e) end
			local balanco = (e.estado == "come") and math.sin(t * 2.2 + e.ph) * 0.03 or 0
			local cfG = CFrame.new(W(e.pos + V(0, bob, 0))) * CFrame.Angles(0, e.yaw, 0) * CFrame.Angles(0.04 + balanco + e.inc, 0, e.rol)
			if e.m.mesh then rig.pernasNoChao(e.m, cfG, -1) end
			pose(e.m, cfG)
		end
		-- ninguém atravessa o Glorm (corpo como elipse, mais a cabeça)
		local lp = CFrame.new(W(e.pos)) * CFrame.Angles(0, e.yaw, 0)
		local p = lp:PointToObjectSpace(W(pl.pos)) / S
		if p.Y > -0.6 and p.Y < 3.2 then
			local dx, dz = p.X / (1.7 + 0.45), (p.Z + 0.1) / (2.4 + 0.45)
			local dd = math.sqrt(dx * dx + dz * dz)
			if dd < 1 and dd > 1e-4 then p = V(dx / dd * 2.15, p.Y, dz / dd * 2.85 - 0.1) end
			local q = rig.sairCapsula(V(p.X, 0, p.Z), V(0, 0, 2.3), V(0, 0, 4.2), 0.75 + 0.45)
			local w = lp:PointToWorldSpace(V(q.X, p.Y, q.Z) * S) / S
			pl.pos = V(w.X, pl.pos.Y, w.Z)
		end
		if dp < 14 then once("glorm", "Um Glorm, o maior dos carniceiros: quase do tamanho do Rafael, peito largo e patas de hipopótamo. Esconde-se sob as cortinas de raízes.", 7) end
	end
end
-- todos contornam a Chulnogroth (corpo, patas e pescoço) e os Nohu machos (casco e pescoço).
-- limH: para bichos de água, a altura do terreno acima da qual o desvio não empurra (ninguém vai parar
-- na margem por dar passagem à titã: nesse caso fica onde está e espera)
function rig.desviar(pos, r, limH)
	local p = rig.contornaChul(pos, r)
	for _, e in ipairs(nohus) do
		if e.m and e.m.eraOculto then continue end   -- Episódio I: ainda não existe
		if e.macho and e.cf then p = rig.colideNohu(e, p, r) end
	end
	if limH and H(p.X, p.Z) > limH and H(p.X, p.Z) > H(pos.X, pos.Z) then return pos end
	return p
end
-- Gulmar fora da floração: passeia devagar perto do ninho, com os filhotes em fila atrás dela, sempre
-- de frente para onde nada; com o Rafael perto, foge nadando rápido, e os filhotes vão junto
function rig.passeioGulmar(gm, dt, t)
	local dp = V(pl.pos.X - gm.pos.X, 0, pl.pos.Z - gm.pos.Z).Magnitude
	if dp < 9 and state == "jogo" and not obs.on then gm.foge = true end
	if gm.foge and dp > 18 then gm.foge = false gm.alvo = nil end
	local vel, alvo = 0.5, nil
	if gm.foge then
		local fora = V(gm.pos.X - pl.pos.X, 0, gm.pos.Z - pl.pos.Z)
		if fora.Magnitude < 0.01 then fora = V(1, 0, 0) end
		alvo = gm.pos + fora.Unit * 6
		vel = 2.3
		gm.modo = "nado"
		once("gulmar_foge", "A Gulmar foge com os filhotes. Fora da floração, ela é uma presa como outra qualquer.", 5)
	else
		if not gm.alvo or V(gm.alvo.X - gm.pos.X, 0, gm.alvo.Z - gm.pos.Z).Magnitude < 1.2 then
			for _ = 1, 8 do
				local q = gm.home + V(R(-12, 12), 0, R(-12, 12))
				if H(q.X, q.Z) < -1.2 then gm.alvo = q break end
			end
			gm.alvo = gm.alvo or gm.home
		end
		alvo = gm.alvo
		gm.modo = "boia"
	end
	local d = V(alvo.X - gm.pos.X, 0, alvo.Z - gm.pos.Z)
	gm.v = lerp(gm.v or 0, (d.Magnitude > 0.5) and vel or 0, math.min(1, dt * 1.5))
	if d.Magnitude > 0.05 then
		local ya = math.atan2(d.X, d.Z)
		gm.yaw = gm.yaw + ((((ya - gm.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * (gm.foge and 3 or 1))
	end
	local nx, nz = gm.pos.X + math.sin(gm.yaw) * gm.v * dt, gm.pos.Z + math.cos(gm.yaw) * gm.v * dt
	if H(nx, nz) < -1.0 then gm.pos = V(nx, 0.05, nz) else gm.alvo = nil gm.yaw = gm.yaw + dt * 2 end
end
-- filhotes da Gulmar: cada um nada solto, escolhendo um lugar em volta da mãe (ou do ninho) e trocando de
-- tempos em tempos; se ficar longe, apressa-se para alcançá-la; na fuga, todos colam nela
function rig.filhotesGulmar(gm, dt, t, centro)
	for i, k in ipairs(gm.kids) do
		k.troca = (k.troca or 0) - dt
		local raio = gm.foge and 1.6 or 4.5
		if not k.alvoRel or k.troca <= 0 or k.alvoRel.Magnitude > raio then
			local a = R(0, TAU)
			k.alvoRel = V(math.cos(a), 0, math.sin(a)) * R(1.2, raio)
			k.troca = R(3, 8)
		end
		local alvo = V(centro.X, 0.04, centro.Z) + k.alvoRel
		if H(alvo.X, alvo.Z) > -0.9 then alvo = V(centro.X, 0.04, centro.Z) k.troca = 0 end
		local d = V(alvo.X - k.pos.X, 0, alvo.Z - k.pos.Z)
		local longe = d.Magnitude > 6
		local vel = (gm.foge or longe) and 2.6 or 0.7
		k.v = lerp(k.v or 0, (d.Magnitude > 0.3) and vel or 0, math.min(1, dt * 2))
		if d.Magnitude > 0.05 then
			local ya = math.atan2(d.X, d.Z)
			k.yaw = (k.yaw or 0) + ((((ya - (k.yaw or 0) + math.pi) % TAU) - math.pi)) * math.min(1, dt * 3)
		end
		local passo = math.min(d.Magnitude, k.v * dt)
		k.pos = V(k.pos.X + math.sin(k.yaw) * passo, 0.04 + math.sin(t * 1.3 + i) * 0.02, k.pos.Z + math.cos(k.yaw) * passo)
	end
end
-- Lagartas-Larva-de-Bolha: de tempos em tempos sobem até a tona (ou até a fresta mais próxima) para
-- prender ar na penugem, e voltam ao sino; com o Rafael perto, mergulham de volta na hora
function rig.atualizarLagartas(dt, t)
	local camP = camera.CFrame.Position
	for _, e in ipairs(rig.lagartas) do
		if not e.noChao and workspace:GetAttribute("TerrenoPronto") then
			local g = chao(e.pos.X, e.pos.Z)
			for k = 0, 5 do
				local a = k / 6 * TAU
				g = math.min(g, chao(e.pos.X + math.cos(a) * 0.34, e.pos.Z + math.sin(a) * 0.34))
			end
			e.pos = V(e.pos.X, g - 0.03, e.pos.Z)
			e.noChao = true
		end
		local perto = (pl.pos - e.pos).Magnitude < 6 and not obs.on
		local topo = -0.35 - e.pos.Y
		e.t = e.t - dt
		if perto and (e.estado == "sobe" or e.estado == "respira") then
			e.estado = "desce"
			once("lagarta", "Lagartas-Larva-de-Bolha mergulham de volta para os sinos de seda cheios de ar.", 6)
		end
		if e.estado == "dentro" then
			e.h = 0.05
			if e.t <= 0 and not perto then e.estado = "sobe" end
		elseif e.estado == "sobe" then
			e.h = math.min(topo, e.h + dt * 0.7)
			if e.h >= topo then e.estado, e.t = "respira", R(2, 4) end
		elseif e.estado == "respira" then
			if e.t <= 0 then e.estado = "desce" end
		else
			e.h = math.max(0.05, e.h - dt * (perto and 2.2 or 0.8))
			if e.h <= 0.05 then e.estado, e.t = "dentro", R(15, 40) end
		end
		local vis = (W(e.pos) - camP).Magnitude < 60 * S
		setVisible(e.m, vis)
		if vis then
			local pitch = (e.estado == "sobe") and -math.pi / 2 or ((e.estado == "desce") and math.pi / 2 or 0)
			local rel = OFF(math.sin(t * 0.8 + e.ph) * 0.1 * math.min(1, e.h), e.h, 0) * CFrame.Angles(pitch, 0, 0)
			if e.m.mesh then rig.poseLagarta(e.m, rel, t, e.ph) else e.m.offs[e.m.lagarta] = rel end
			pose(e.m, CFrame.new(W(e.pos)) * CFrame.Angles(0, e.yaw, 0))
		end
	end
end
-- ================================================================ IA das criaturas
local function updateCreatures(dt, t)
	local F = FASES[fase].id
	local flor = F == "floracao"
	for si, sc in ipairs(schools) do
		local hidden = flor and si > 2
		local toT = sc.tgt - sc.c
		if toT.Magnitude < 3 then sc.tgt = waterPoint() end
		local v = Vector3.new()
		if toT.Magnitude > 0.01 then
			-- o cardume vira aos poucos e serpenteia: o caminho faz curvas
			local ondula = math.sin(t * 0.5 + si * 2.1) * 0.6
			local quer = (toT.Unit + V(-toT.Unit.Z, 0, toT.Unit.X) * ondula).Unit
			sc.hd = ((sc.hd or quer):Lerp(quer, math.min(1, dt * 0.9))).Unit
			v = sc.hd * sc.speed
		end
		local perto = (sc.c - pl.pos).Magnitude < 7 and not (rig.saga and rig.saga.ativa and rig.saga.presasIngenuas)   -- no Episódio I, os Triops nem conhecem predadores
		sc.medo = lerp(sc.medo or 0, perto and 1 or 0, math.min(1, dt * 3))
		if perto then
			local away = sc.c - pl.pos
			away = V(away.X, 0, away.Z)
			if away.Magnitude > 0.01 then v = away.Unit * 6 end
		end
		local c = sc.c + v * dt
		local gh = H(c.X, c.Z)
		local cx = c.X
		if gh > -1.2 then cx = lerp(cx, cxAt(c.Z), 0.05) end
		sc.c = rig.desviar(V(cx, clamp(c.Y, gh + 0.6, -0.6), c.Z), 1.2, -1.2)
		local yaw = math.atan2(v.X, v.Z)
		for _, f in ipairs(sc.fish) do
			if not f.alive then
				f.respawn = f.respawn - dt
				if f.respawn <= 0 then f.alive = true end
			end
			setVisible(f.m, f.alive and not hidden)
			if f.m.mesh then
				-- com medo, o cardume se espalha e acelera: os reflexos confundem o predador
				f.fase = (f.fase or f.ph) + dt * (2 + 2.5 * sc.medo)
				local ph, abre = f.fase, 1 + 1.4 * sc.medo
				local fx, fz = sc.c.X + f.off.X * abre + math.sin(ph) * 0.6, sc.c.Z + f.off.Z * abre + math.cos(ph) * 0.6
				if H(fx, fz) > -0.9 then fx, fz = lerp(fx, sc.c.X, 0.8), lerp(fz, sc.c.Z, 0.8) end   -- nada de Threll sobre a margem
				local fy = math.min(math.max(sc.c.Y + f.off.Y * abre + math.sin(ph * 1.3) * 0.2, H(fx, fz) + 0.3), -0.35)   -- nem no ar
				f.pos = V(fx, fy, fz)
				local d = f.pos - (f.prev or f.pos)
				f.prev = f.pos
				local hor = math.sqrt(d.X * d.X + d.Z * d.Z)
				if hor > 1e-4 then
					local alvo = math.atan2(d.X, d.Z)
					local dy = ((alvo - (f.yawS or alvo) + math.pi) % TAU) - math.pi
					f.yawS = (f.yawS or alvo) + dy * math.min(1, dt * 8)
					f.pitch = lerp(f.pitch or 0, clamp(-math.atan2(d.Y, hor), -0.6, 0.6), math.min(1, dt * 5))
				end
				if f.m.visible and (W(f.pos) - camera.CFrame.Position).Magnitude < 45 * S then
					rig.animarThrell(f.m, t, f.ph, 1 + 1.5 * sc.medo)
				end
				local roll = math.sin(ph * 2.3) * 0.15
				pose(f.m, CFrame.new(W(f.pos)) * CFrame.Angles(0, f.yawS or yaw, 0) * CFrame.Angles(f.pitch or 0, 0, roll))
			else
				local ph = t * 2 + f.ph
				f.pos = V(sc.c.X + f.off.X + math.sin(ph) * 0.6, math.min(-0.35, sc.c.Y + f.off.Y + math.sin(ph * 1.3) * 0.2), sc.c.Z + f.off.Z + math.cos(ph) * 0.6)
				pose(f.m, CFrame.new(W(f.pos)) * CFrame.Angles(0, yaw + math.sin(ph * 3) * 0.2, 0))
			end
		end
	end
	for _, b in ipairs(broads) do
		if not b.alive then
			b.respawn = b.respawn - dt
			setVisible(b.m, false)
			if b.respawn <= 0 then b.alive = true b.pos = waterPoint() end
		else
			setVisible(b.m, true)
			if (b.pos - b.tgt).Magnitude < 2 then b.tgt = waterPoint() end
			local dir = b.tgt - b.pos
			if dir.Magnitude > 0.01 then dir = dir.Unit else dir = V(0, 0, 1) end
			-- vira aos poucos, serpenteando (não nada em linha reta até o destino)
			local ondula = math.sin(b.ph * 0.13) * 0.7
			local quer = (dir + V(-dir.Z, 0, dir.X) * ondula).Unit
			b.hd = ((b.hd or quer):Lerp(quer, math.min(1, dt * 1.2))).Unit
			dir = b.hd
			local spd = flor and 0.8 or (2.6 + 0.8 * math.sin(b.ph * 0.07))
			if not flor and (b.pos - pl.pos).Magnitude < 6 then
				local away = b.pos - pl.pos
				away = V(away.X, 0, away.Z)
				if away.Magnitude > 0.01 then dir = away.Unit end
				spd = 5.5
			end
			b.ph = b.ph + dt * (flor and 4 or 6)
			if flor then dir = V(dir.X + math.sin(b.ph * 1.7) * 0.9, dir.Y, dir.Z + math.cos(b.ph * 1.3) * 0.9) end
			local p = b.pos + dir * spd * dt
			local gh = H(p.X, p.Z)
			local px = p.X
			if gh > -1.3 then px = lerp(px, cxAt(p.Z), 0.1) end
			local py = p.Y
			if flor then py = py + math.sin(b.ph) * dt end
			b.pos = V(px, clamp(py, gh + 0.5, -0.5), p.Z)
			local roll = flor and math.sin(b.ph * 2) * 0.8 or math.sin(b.ph) * 0.1
			if b.m.mesh then
				local alvo = math.atan2(dir.X, dir.Z)
				local dy = ((alvo - (b.yawS or alvo) + math.pi) % TAU) - math.pi
				b.yawS = (b.yawS or alvo) + dy * math.min(1, dt * (flor and 3 or 5))
				local pitch = flor and math.sin(b.ph * 0.7) * 0.5 or -dir.Y * 0.5
				if (W(b.pos) - camera.CFrame.Position).Magnitude < 60 * S then
					rig.animarBroad(b.m, t, b.ph, spd / 3.2, flor)
				end
				b.pos = rig.desviar(b.pos, 0.6, -1.0)
				pose(b.m, CFrame.new(W(b.pos)) * CFrame.Angles(0, b.yawS, 0) * CFrame.Angles(pitch, 0, roll))
			else
				pose(b.m, CFrame.new(W(b.pos)) * CFrame.Angles(0, math.atan2(dir.X, dir.Z), roll))
			end
		end
	end
	for _, c in ipairs(cupulas) do
		if not c.alive then
			c.respawn = c.respawn - dt
			setVisible(c.m, false)
			if c.respawn <= 0 then
				c.alive = true
				local p = waterPoint(0.6, -3.5)
				c.pos = V(p.X, H(p.X, p.Z), p.Z)
			end
		else
			setVisible(c.m, true)
			-- anda, para e pasta; com o Rafael perto, se fecha no chão
			c.ph = c.ph or R(0, TAU)
			c.ciclo = (c.ciclo or R(0, 20)) + dt
			if (c.pos - pl.pos).Magnitude < 5 then c.estado = "fecha"
			elseif (c.ciclo % 20) < 12 then c.estado = "anda" else c.estado = "pasta" end
			local vel = (c.estado == "anda") and 0.25 or 0
			c.yaw = c.yaw + math.sin(t * 0.2 + c.pos.X) * dt * 0.3 * ((vel > 0) and 1 or 0)
			local nx, nz = c.pos.X + math.sin(c.yaw) * dt * vel, c.pos.Z + math.cos(c.yaw) * dt * vel
			if H(nx, nz) > -2.5 then c.yaw = c.yaw + math.pi nx, nz = c.pos.X, c.pos.Z end
			c.pos = rig.desviar(V(nx, chao(nx, nz) + 0.02, nz), 1.0, -2.5)
			local desce = 0
			if c.m.mesh and c.m.visible and (W(c.pos) - camera.CFrame.Position).Magnitude < 70 * S then desce = rig.animarCupula(c.m, t, c, dt) end
			pose(c.m, CFrame.new(W(c.pos + V(0, desce, 0))) * CFrame.Angles(0, c.yaw, 0))
		end
	end
	local verCarc = flor and faseT > 25 and not rig.semeadura
	for _, cc in ipairs(carcasses) do
		if cc.modelo then
			if cc.vis ~= verCarc then cc.vis = verCarc cc.modelo.Parent = verCarc and world or nil end
		else
			setVisible(cc.m, verCarc)
			pose(cc.m, cc.cf)
		end
	end
	for _, gm in ipairs(gulmars) do
		if gm.m and gm.m.eraOculto then continue end   -- Episódio I: ainda não existe
		for _, k in ipairs(gm.kids) do
			if not k.alive then
				k.respawn = k.respawn - dt
				if k.respawn <= 0 then k.alive = true setVisible(k.m, true) end
			end
		end
		if not gm.alive then
			gm.respawn = gm.respawn - dt
			if gm.respawn <= 0 then
				gm.alive = true
				setVisible(gm.m, true)
			end
		else
			gm.t = gm.t - dt
			local tilt = 0
			local topo = V(gm.home.X + 1.8, 0.15, gm.home.Z)
			if flor then
				-- desce até a carcaça mais próxima do ninho (ou ao leito ao lado dele), apoiada no chão de verdade
				if not gm.fundo or gm.state == "topo" then
					local alvoC, md = nil, 28
					for _, cc in ipairs(carcasses) do
						local p = cc.cf.Position / S
						local d = V(p.X - gm.home.X, 0, p.Z - gm.home.Z).Magnitude
						if d < md then alvoC, md = p, d end
					end
					local bx, bz = alvoC and alvoC.X + 1.2 or gm.home.X, alvoC and alvoC.Z or gm.home.Z
					gm.fundo = V(bx, chao(bx, bz) + 0.7, bz)
				end
				local fundo = gm.fundo
				if gm.state == "topo" then
					gm.pos = gm.pos:Lerp(topo, math.min(1, dt))
					gm.modo = ((t + gm.home.Z) % 10 < 4) and "poda" or "boia"
					if gm.t <= 0 then gm.state, gm.t = "desce", 6 end
				elseif gm.state == "desce" then
					gm.pos = gm.pos:Lerp(fundo, math.min(1, dt * 0.8))
					tilt, gm.modo = 0.6, "nado"
					if gm.t <= 0 then gm.state, gm.t = "come", 9 end
				elseif gm.state == "come" then
					gm.pos = gm.pos:Lerp(fundo, math.min(1, dt))
					tilt, gm.modo = 0.15, "come"
					if gm.t <= 0 then gm.state, gm.t = "sobe", 7 end
				else
					gm.modo = "nado"
					gm.pos = gm.pos:Lerp(topo, math.min(1, dt * 0.9))
					tilt = -0.6
					if gm.t <= 0 then gm.state, gm.t = "topo", R(15, 25) end
				end
				rig.filhotesGulmar(gm, dt, t, V(gm.home.X + 1.8, 0, gm.home.Z))   -- enquanto ela come, os filhotes ficam no ninho
			else
				gm.state = "topo"
				rig.passeioGulmar(gm, dt, t)
				rig.filhotesGulmar(gm, dt, t, gm.pos)
			end
			rig.animarGulmar(gm.m, t, gm.modo or "boia", 0)
			-- quando a Chulnogroth passa, a Gulmar nada para o lado (desvio guardado) e depois volta devagar
			gm.fuga = gm.fuga or V(0, 0, 0)
			local pd = rig.desviar(gm.pos + gm.fuga, 0.8, -1.0)
			gm.fuga = V(pd.X - gm.pos.X, 0, pd.Z - gm.pos.Z) * (1 - math.min(1, dt * 0.25))
			pose(gm.m, CFrame.new(W(gm.pos + gm.fuga)) * CFrame.Angles(0, gm.yaw + math.sin(t * 0.3) * 0.08, 0) * CFrame.Angles(tilt, 0, 0))
			for i, k in ipairs(gm.kids) do
				if k.alive then
					rig.animarGulmar(k.m, t * 1.3, (gm.foge and "nado") or (flor and "boia") or "nado", i * 1.7)
					local kf = rig.desviar(k.pos + (gm.fuga or V(0, 0, 0)), 0.35)
					pose(k.m, CFrame.new(W(kf)) * CFrame.Angles(0, (k.yaw or gm.yaw) + math.sin(t * 0.9 + i) * 0.1, 0))
				end
			end
			if (gm.pos - pl.pos).Magnitude < 12 then once("gulmar", "Uma Gulmar. As toxinas da água a protegem dos predadores. Da maioria deles.", 5) end
		end
	end
	for _, tb in ipairs(tambores) do
		if tb.m and tb.m.eraOculto then continue end   -- Episódio I: ainda não existe
		tb.cool = math.max(0, tb.cool - dt)
		tb.flee = math.max(0, tb.flee - dt)
		local dp = (tb.pos - pl.pos).Magnitude
		local plLand = H(pl.pos.X, pl.pos.Z) > -1.6
		local tgt, spd = tb.tgt, 1.1
		if tb.flee > 0 then
			local away = tb.pos - pl.pos
			away = V(away.X, 0, away.Z)
			if away.Magnitude > 0.01 then tgt = tb.pos + away.Unit * 8 end
			spd = 3
		elseif plLand and dp < 22 and state == "jogo" and not (rig.saga.ativa and rig.saga.semPredadores) then   -- Episódio I: sem predadores
			tgt, spd = pl.pos, 3.4
			once("tambor", "Tambor-mordedoras. Uma sozinha raramente enfrentaria Rafael. Em bando, e em terra, elas levam vantagem.", 6)
		elseif (V(tb.pos.X, 0, tb.pos.Z) - V(tb.tgt.X, 0, tb.tgt.Z)).Magnitude < 1.8 or (tb.travadoT or 0) > 2 then
			-- chegou: fica um pouco parada, farejando, e escolhe um destino adiante (sempre em terra)
			if (tb.travadoT or 0) <= 2 and not tb.pausa then tb.pausa = R(1.5, 5) end
			local q = rig.destinoAdiante(tb, tb.home, 14, function(x, z) return H(x, z) > -0.6 end)
			if q then tb.tgt = q end
			tb.travadoT = 0
		end
		if tb.pausa then
			tb.pausa = tb.pausa - dt
			if tb.pausa <= 0 or tgt ~= tb.tgt then tb.pausa = nil end
		end
		local dir = tgt - tb.pos
		dir = V(dir.X, 0, dir.Z)
		tb.spdNow = 0
		if dir.Magnitude > 1.6 and tb.atkT <= 0 and not tb.pausa then
			local passo = rig.rumar(tb, tgt, spd, dt, (spd > 2) and 3.2 or 1.6, 2.5, (tgt == tb.tgt) and 1 or 0.25)
			local nx, nz = tb.pos.X + passo.X, tb.pos.Z + passo.Z
			if H(nx, nz) > -1.2 then
				tb.pos = V(nx, tb.pos.Y, nz)
				tb.spdNow = tb.vNow or 0
				tb.travadoT = 0
			else
				tb.travadoT = (tb.travadoT or 0) + dt   -- a água barra: depois de 2 s, escolhe outro caminho
			end
			tb.step = tb.step + dt * (tb.vNow or 0) * 2.2
		else
			tb.vNow = 0
		end
		if (dir.Magnitude <= 1.6 or tb.atkT > 0) and dir.Magnitude > 0.01 and tgt == pl.pos then   -- encara o Rafael de perto
			local want = math.atan2(dir.X, dir.Z)
			local diff = (want - tb.yaw + math.pi) % TAU - math.pi
			tb.yaw = tb.yaw + clamp(diff, -3 * dt, 3 * dt)
		end
		-- o bote: o corpo avança, o pescoço estica e a mandíbula fecha no meio do movimento
		tb.atkT = math.max(0, tb.atkT - dt)
		if plLand and dp < 3.4 and tb.cool <= 0 and tb.flee <= 0 and state == "jogo" and not (rig.saga.ativa and rig.saga.semPredadores) then
			tb.cool, tb.atkT, tb.golpe = 1.4, 0.6, true
			if math.random() < 0.5 then rig.somEm("rosnado", tb.m.parts[1], 0.7, 0.9 + math.random() * 0.3) end
		end
		if tb.golpe and tb.atkT > 0 and tb.atkT < 0.3 then
			tb.golpe = false
			if plLand and dp < 4 and state == "jogo" then
				pl.vida = pl.vida - 7 * rig.defesa()
				pl.hurtT = 0.5
				if pl.vida <= 0 then die("Cercado em terra pelo bando de Tambor-mordedoras.") end
			end
		end
		tb.pos = sairObst(tb.pos, 0.8)
		local yT, incT, rolT = rig.terrenoPatas(tb.pos.X, tb.pos.Z, tb.yaw or 0, 0.62, 0.62)
		tb.pos = V(tb.pos.X, yT - 0.03, tb.pos.Z)
		tb.inc = lerp(tb.inc or incT, incT, math.min(1, dt * 5))
		tb.rol = lerp(tb.rol or rolT, rolT, math.min(1, dt * 5))
		local bob, pitch = 0, 0
		if tb.m.mesh then
			bob, pitch = rig.animarTambor(tb, t)
		else
			for i, l in ipairs(tb.m.legs) do
				local ph = (i == 1 or i == 4) and 0 or math.pi
				setAnim(tb.m, l, CFrame.Angles(math.sin(tb.step + ph) * 0.4, 0, 0))
			end
		end
		local cfT = CFrame.new(W(tb.pos + V(0, bob, 0))) * CFrame.Angles(0, tb.yaw, 0) * CFrame.Angles(pitch + tb.inc, 0, tb.rol)
		if tb.m.mesh then rig.pernasNoChao(tb.m, cfT, 1) end
		pose(tb.m, cfT)
	end
	local storm = F == "furacao"
	for _, a in ipairs(asas) do
		if a.m and a.m.eraOculto then continue end   -- Episódio I: ainda não existe
		a.alive = not storm
		setVisible(a.m, not storm)
		a.ph = a.ph + dt * a.sp2
		local z = a.zc + math.sin(a.ph * 0.7) * 30
		local np = V(cxAt(z) + math.cos(a.ph) * a.r, a.h + math.sin(a.ph * 2) * 2, z)
		local d = np - a.pos
		local yaw0 = a.yaw
		if d.Magnitude > 0.001 then a.yaw = math.atan2(d.X, d.Z) end
		a.pos = np
		local glide = math.sin(t * 0.7 + a.ph * 3) > 0.2
		if a.m.mesh then
			a.glide = glide
			local bob = 0
			if a.m.visible and (W(a.pos) - camera.CFrame.Position).Magnitude < 90 * S then bob = rig.animarAsa(a.m, a, dt) end
			local giro = (((a.yaw - yaw0 + math.pi) % TAU) - math.pi) / math.max(dt, 1e-3)
			a.roll = lerp(a.roll or 0, clamp(-giro * 0.35, -0.6, 0.6), math.min(1, dt * 3))
			local hor = math.sqrt(d.X * d.X + d.Z * d.Z)
			local pitch = (hor > 1e-4) and clamp(-math.atan2(d.Y, hor), -0.5, 0.5) or 0
			pose(a.m, CFrame.new(W(a.pos + V(0, bob, 0))) * CFrame.Angles(0, a.yaw, 0) * CFrame.Angles(pitch, 0, a.roll))
		else
			local flap = math.sin(t * 6 + a.ph * 10)
			for _, w in ipairs(a.m.wings) do
				local ang = glide and 0.12 or flap * 0.7
				for _, i in ipairs(w.parts) do setAnim(a.m, i, CFrame.Angles(0, 0, w.sx * ang)) end
			end
			pose(a.m, CFrame.new(W(a.pos)) * CFrame.Angles(0, a.yaw, 0))
		end
	end
	-- a Chulnogroth
	local alvoZ = rig.saga and rig.saga.ativa and rig.saga.chulAlvoZ
	if alvoZ then   -- na saga, ela vai até o Rafael (ou rio abaixo), um pouco mais depressa
		chul.dir = (alvoZ > chul.z) and 1 or -1
		chul.z = chul.z + chul.dir * dt * math.min(2.2, math.abs(alvoZ - chul.z) + 0.3)
	else
		chul.z = chul.z + chul.dir * dt * 0.9
	end
	if chul.z > ZMAX - 25 then chul.dir = -1 end
	if chul.z < ZMIN + 25 then chul.dir = 1 end
	local cz = chul.z
	-- ela anda pela parte mais rasa do rio (leito a uns 5,8 m, sem chegar à beira), onde o casco chega à superfície
	local function trilhaOff(z)
		local c, hw = cxAt(z), hwAt(z)
		local lo, hi = 0, 0.5
		if H(c + chul.lado * hi * hw, z) < -5.8 then return chul.lado * hi * hw end
		for _ = 1, 10 do
			local mid = (lo + hi) / 2
			if H(c + chul.lado * mid * hw, z) < -5.8 then lo = mid else hi = mid end
		end
		return chul.lado * lo * hw
	end
	local function trilhaX(z) return cxAt(z) + trilhaOff(z) end
	chul.lado = chul.lado or 1
	chul.off = chul.off and lerp(chul.off, trilhaOff(cz), math.min(1, dt * 0.5)) or trilhaOff(cz)
	chul.x = cxAt(cz) + chul.off
	local cx = chul.x
	local bed = chao(cx, cz)   -- o centro do corpo (as patas na beira levantariam a titã inteira)
	chul.pos = V(cx, bed - 0.4, cz)
	local dz = 0.8 * chul.dir
	local ang = math.atan2(trilhaX(cz + dz * 4) - cx, dz * 4)
	chul.ang = chul.ang and (chul.ang + (((ang - chul.ang + math.pi) % TAU) - math.pi) * math.min(1, dt * 0.8)) or ang
	ang = chul.ang
	if chul.m.mesh then
		local pastando = bloom > 0.2
		chul.pos = V(cx, bed - 0.1, cz)
		local bob = rig.animarChul(chul.m, t, dt, bed, pastando, true)
		local ccf = CFrame.new(W(chul.pos + V(0, bob, 0))) * CFrame.Angles(0, ang, 0)
		pose(chul.m, ccf)
		chul.headPos = (ccf * chul.m.headOff).Position / S
		chul.ccf = ccf
	else
	for i, l in ipairs(chul.m.legs) do
		local ph = (i == 1 or i == 4) and 0 or math.pi
		setAnim(chul.m, l, CFrame.Angles(math.sin(t * 1.2 + ph) * 0.18, 0, 0))
	end
	-- o pescoço inclina para a cabeça chegar à superfície
	local reach = clamp((-bed - 6) * 0.06, -0.25, 0.3)
	local nrot = CFrame.Angles(reach + math.sin(t * 0.6) * 0.03, 0, 0)
	for _, i in ipairs(chul.m.neck) do setAnim(chul.m, i, nrot) end
	for _, i in ipairs(chul.m.headParts) do setAnim(chul.m, i, nrot) end
	local ccf = CFrame.new(W(chul.pos)) * CFrame.Angles(0, ang, 0)
	pose(chul.m, ccf)
	chul.headPos = (ccf * chul.m.anim[chul.m.headParts[1]].pivot * nrot * chul.m.anim[chul.m.headParts[1]].loc).Position / S
	end
	local hp = chul.headPos
	chul.chamadoT = (chul.chamadoT or R(15, 30)) - dt
	if chul.chamadoT <= 0 then
		chul.chamadoT = R(35, 70)
		local cab = chul.m.parts[(chul.m.seg and chul.m.seg[4]) or 1]
		if not rig.semeadura then rig.somEm("chul", cab, 1, 0.9 + rnd() * 0.2) end
		if (chul.pos - pl.pos).Magnitude < 60 then once("chul_chamado", "Um gemido grave atravessa a água: a Chulnogroth chamando.", 5) end
	end
	chul.mergT = (chul.mergT or R(30, 60)) - dt
	if chul.mergT <= 0 then   -- mergulho ocasional da cabeça
		chul.mergT = R(45, 90)
		chul.m.mergulhoT = math.max(chul.m.mergulhoT or 0, R(4, 7))
	end
	chul.clearT = chul.clearT - dt
	if chul.clearT <= 0 and bloom > 0 then
		chul.clearT = 0.6
		clearAround(hp.X, hp.Z, 5, 40)
	end
	if (chul.pos - pl.pos).Magnitude < 14 then once("chul", "Uma Chulnogroth, a titã de Kappa. Ao pastar, ela abre o tapete, e salva quem está preso embaixo sem perceber.", 6) end
	if chul.m.mesh and chul.ccf then
		pl.pos = rig.colideChul(chul.m, chul.ccf, pl.pos, 0.45)
	else
		local off = pl.pos - chul.pos
		off = V(off.X, 0, off.Z)
		if off.Magnitude < 6 and off.Magnitude > 0.01 then pl.pos = pl.pos + off.Unit * dt * 4 end
	end
	-- os Urfa: a família passeia e pasta na margem do taboal; na floração, entra na água atrás da
	-- Chulnogroth e come nas clareiras que ela abre; os jovens adultos às vezes batem os ombros
	local G = urfaG
	local floracao = F == "floracao" or bloom > 0.2
	local perto = math.abs(chul.z - G.c.Z) < 70
	local alvoG
	if floracao and perto and chul.headPos then
		G.modo = "agua"
		local hz = chul.headPos.Z - 7 * chul.dir
		alvoG = V(lerp(chul.headPos.X, cxAt(hz), 0.35), 0, hz)
	else
		G.modo = "pasto"
		G.ph = G.ph + dt * 0.02
		local tz = 285 + math.sin(G.ph) * 40
		alvoG = V(cxAt(tz) + G.lado * (hwAt(tz) + 7), 0, tz)
	end
	local dG = V(alvoG.X - G.c.X, 0, alvoG.Z - G.c.Z)
	local velG = (G.modo == "agua") and 1.3 or 0.6
	if dG.Magnitude > 1.5 then G.c = G.c + dG.Unit * math.min(dG.Magnitude, velG * dt) end
	G.andando = dG.Magnitude > 1.5
	-- duelo dos jovens adultos (só em terra, com o grupo parado ou devagar)
	G.dueloT = G.dueloT - dt
	if G.duelo > 0 then G.duelo = G.duelo - dt end
	if G.modo == "pasto" and G.dueloT <= 0 then G.duelo, G.dueloT = 7, 40 end
	local camPos = camera.CFrame.Position
	for k, e in ipairs(urfas) do
		if e.m and e.m.eraOculto then continue end   -- Episódio I: ainda não existe
		local alvo = G.c + e.off * ((G.modo == "agua") and 1.6 or 1)
		if G.modo == "agua" and H(alvo.X, alvo.Z) > -1.2 then alvo = G.c + e.off * 0.4 end   -- o lugar dele também na água
		local dueloAtivo = e.jovem and G.duelo > 0 and G.modo == "pasto"
		local lunge = 0
		if dueloAtivo then
			-- lado a lado, cabeças em sentidos opostos, ombros encostados; a cada investida, um baque
			local dc = G.c + V(0, 0, 6)
			local fase = 7 - G.duelo
			lunge = math.max(0, math.sin(fase * 2.4)) ^ 3
			local sx = (k == 3) and -1 or 1
			alvo = dc + V(sx * (0.95 - 0.35 * lunge) * e.esc, 0, -sx * 0.6)
			if k == 3 then
				local pico = math.sin(fase * 2.4) > 0.97
				if pico and not G.bateu then
					G.bateu = true
					if (W(alvo) - camPos).Magnitude < 60 * S then pcall(play, sBaque) end
					if (pl.pos - dc).Magnitude < 25 then once("urfa_duelo", "Os jovens Urfa testam os espinhos dos ombros: um baque seco, como troncos colidindo num rio.", 6) end
				elseif not pico then G.bateu = false end
			end
		end
		-- preso atrás de uma rocha ou moita? se não saiu do lugar em 2 s, contorna por um lado por 3 s
		e.chk = (e.chk or 0) + dt
		if e.chk > 2 then
			e.chk = 0
			local falta = V(alvo.X - e.pos.X, 0, alvo.Z - e.pos.Z)
			if falta.Magnitude > 2 and (e.pos - (e.ultimo or e.pos)).Magnitude < 0.8 and not dueloAtivo then
				e.desvioT = 3
				e.desvio = V(-falta.Z, 0, falta.X).Unit * ((rnd() < 0.5) and -5 or 5)
			end
			e.ultimo = e.pos
		end
		if e.desvioT and e.desvioT > 0 then
			e.desvioT = e.desvioT - dt
			alvo = alvo + e.desvio
		end
		local d = V(alvo.X - e.pos.X, 0, alvo.Z - e.pos.Z)
		local want = 0
		if d.Magnitude > 0.4 then want = math.min(1.4, d.Magnitude * 0.8) end
		e.spd = lerp(e.spd, want, math.min(1, dt * 2))
		local np = e.pos
		e.rumo = not dueloAtivo and d.Magnitude > 1.2
		if e.rumo then
			-- anda para a frente e vira aos poucos, com um leve vaivém no caminho (não desliza de lado)
			e.vag = (e.vag or k * 13) + dt
			local quer = math.atan2(d.X, d.Z) + math.sin(e.vag * 0.4) * 0.3 * clamp(d.Magnitude / 6, 0, 1)
			local diff = (quer - e.yaw + math.pi) % TAU - math.pi
			e.yaw = e.yaw + clamp(diff, -1.1 * dt, 1.1 * dt)
			np = e.pos + V(math.sin(e.yaw), 0, math.cos(e.yaw)) * (e.spd * dt * clamp(1 - math.abs(diff) / 1.7, 0.2, 1))
		elseif d.Magnitude > 0.05 then np = e.pos + d.Unit * math.min(d.Magnitude, e.spd * dt) end
		np = sairObst(np, 1.0 * e.esc)
		np = rig.desviar(np, 1.5 * e.esc)
		local h = H(np.X, np.Z)
		local y
		if h < -1.7 * e.esc then
			e.modo = "nada"
			y = math.max(h, 0.35 - 2.4 * e.esc)   -- boiando: o topo da carapaça (pulmões) fica fora d'água
		else
			local yU, incU, rolU = rig.terrenoPatas(np.X, np.Z, e.yaw, 0.86 * e.esc, 1.0 * e.esc)
			y = yU
			e.incT, e.rolT = incU, rolU
			if dueloAtivo then e.modo = "duelo"
			elseif e.spd > 0.15 then e.modo = "anda"
			else e.modo = "pasta" end
		end
		e.pos = V(np.X, lerp(e.pos.Y, y, math.min(1, dt * 3)), np.Z)
		e.step = e.step + dt * (e.modo == "nada" and 2.2 or e.spd * 2.2 / math.max(0.45, e.esc))
		local yawAlvo = e.yaw
		if dueloAtivo then yawAlvo = (k == 3) and 0 or math.pi
		elseif e.spd > 0.15 and d.Magnitude > 0.05 and not e.rumo then yawAlvo = math.atan2(d.X, d.Z) end
		e.yaw = e.yaw + ((((yawAlvo - e.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * 2)
		e.roll = lerp(e.roll, dueloAtivo and ((k == 3) and 0.22 or -0.22) * lunge or 0, math.min(1, dt * 8))
		local vis = (W(e.pos) - camPos).Magnitude < 140 * S
		setVisible(e.m, vis)
		if vis then
			local animado = e.m.mesh and (W(e.pos) - camPos).Magnitude < 70 * S
			if animado then rig.animarUrfa(e.m, t, e) end
			local nada = e.modo == "nada"
			e.inc = lerp(e.inc or 0, nada and 0 or (e.incT or 0), math.min(1, dt * 4))
			e.rol = lerp(e.rol or 0, nada and 0 or (e.rolT or 0), math.min(1, dt * 4))
			local cfU = CFrame.new(W(e.pos)) * CFrame.Angles(0, e.yaw, 0) * CFrame.Angles(e.inc, 0, e.roll + e.rol)
			if animado and not nada then rig.pernasNoChao(e.m, cfU, 1) end
			pose(e.m, cfU)
		end
		-- empurrão: ninguém atravessa um Urfa
		local off = pl.pos - (e.pos + V(0, 1.3 * e.esc, 0))
		local r = 1.7 * e.esc
		if math.abs(off.Y) < 1.6 * e.esc then
			local oh = V(off.X, 0, off.Z)
			if oh.Magnitude < r and oh.Magnitude > 0.01 then pl.pos = pl.pos + oh.Unit * (r - oh.Magnitude) end
		end
		if (e.pos - pl.pos).Magnitude < 12 then once("urfa", "Uma família de Urfas. Herbívoros pacíficos: os pulmões no topo da carapaça os fazem flutuar.", 6) end
	end
	-- ninguém atravessa ninguém: separa Tambores e Urfa uns dos outros (no plano)
	local corpos = {}
	for _, tb in ipairs(tambores) do if tb.alive ~= false then corpos[#corpos + 1] = {tb, 0.9} end end
	for _, e in ipairs(urfas) do corpos[#corpos + 1] = {e, 1.45 * e.esc} end
	for i = 1, #corpos do
		for j = i + 1, #corpos do
			local a, b = corpos[i][1], corpos[j][1]
			local dx, dz = b.pos.X - a.pos.X, b.pos.Z - a.pos.Z
			local d = math.sqrt(dx * dx + dz * dz)
			local m = corpos[i][2] + corpos[j][2]
			if d < m and d > 1e-3 then
				local k = (m - d) / d * 0.5
				a.pos = V(a.pos.X - dx * k, a.pos.Y, a.pos.Z - dz * k)
				b.pos = V(b.pos.X + dx * k, b.pos.Y, b.pos.Z + dz * k)
			end
		end
	end
	-- os Nohu: o macho deriva devagar pelo meio do rio, pastando (na floração abre o tapete por onde passa);
	-- a fêmea nada em volta dele e caça Thrells
	local camP = camera.CFrame.Position
	for _, e in ipairs(nohus) do
		if e.m and e.m.eraOculto then continue end   -- Episódio I: ainda não existe
		if e.macho then
			e.ph = e.ph + dt * 0.012
			local tz = e.zc + math.sin(e.ph) * 40
			local alvo = V(cxAt(tz) + math.sin(e.ph * 3) * 2, 0, tz)
			local d = V(alvo.X - e.pos.X, 0, alvo.Z - e.pos.Z)
			if d.Magnitude > 0.5 then
				e.pos = e.pos + d.Unit * math.min(d.Magnitude, 0.6 * dt)
				local ya = math.atan2(d.X, d.Z)
				e.yaw = e.yaw + ((((ya - e.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * 0.4)
			end
			e.pos = rig.contornaChul(e.pos, 3)   -- o macho também dá passagem para a titã
			-- quase submerso, com o jardim na linha d'água; de tempos em tempos sobe, ergue o pescoço e respira
			e.arT = (e.arT or R(20, 40)) - dt
			if e.arT <= 0 and not e.respira then e.respira = R(7, 10) end
			if e.respira then
				e.respira = e.respira - dt
				if e.respira <= 0 then e.respira, e.arT = nil, R(40, 70) end
			end
			e.subir = lerp(e.subir or 0, e.respira and 1 or 0, math.min(1, dt * 0.35))
			e.pos = V(e.pos.X, lerp(-0.75, 0.02, e.subir) + 0.02 * math.sin(t * 0.5 + e.ph * 9), e.pos.Z)
			e.cf = CFrame.new(W(e.pos)) * CFrame.Angles(0, e.yaw, 0) * CFrame.Angles(-0.04 * e.subir, 0, 0.015 * math.sin(t * 0.4))
			if e.respira and e.subir > 0.8 and (e.pos - pl.pos).Magnitude < 25 then once("nohu_ar", "O Nohu sobe e ergue o pescoço: os pulmões ficam no topo da carapaça, e ele precisa vir à tona para respirar.", 7) end
			local vis = (W(e.pos) - camP).Magnitude < 150 * S
			setVisible(e.m, vis)
			if vis then
				if e.m.mesh and (W(e.pos) - camP).Magnitude < 90 * S then rig.animarNohuMacho(e.m, t, e) end
				pose(e.m, e.cf)
			end
			e.clearT = e.clearT - dt
			if e.clearT <= 0 and bloom > 0 then
				e.clearT = 1
				local cab = e.cf * OFF(0, 0, 7.2)
				clearAround(cab.Position.X / S, cab.Position.Z / S, 3, 30)
			end
			pl.pos = rig.colideNohu(e, pl.pos, 0.6)
			if (e.pos - pl.pos).Magnitude < 16 then once("nohu", "Um Nohu macho, do tamanho de um barco: um jardim de orquídeas no casco e uma cortina de plantas embaixo, onde os Thrells se abrigam.", 7) end
		else
			local par = e.par
			e.cool = e.cool - dt
			local alvo
			if e.estado == "caca" and e.presa and e.presa.alive and e.presa.m.visible then
				alvo = e.presa.pos
				if (alvo - e.pos).Magnitude < 0.9 then
					e.presa.alive = false
					e.presa.respawn = 25
					e.estado, e.presa, e.cool = "segue", nil, 8
				end
			elseif e.estado == "respira" then   -- sobe à tona, respira e volta
				local fr = V(math.sin(e.yaw), 0, math.cos(e.yaw))
				alvo = V(e.pos.X + fr.X * 1.5, -0.1, e.pos.Z + fr.Z * 1.5)
				if e.pos.Y > -0.35 then e.respT = e.respT - dt end
				if e.respT <= 0 then e.estado, e.arT = "segue", R(25, 45) end
			else
				e.estado, e.presa = "segue", nil
				local a = t * 0.12 + e.ph
				alvo = par.pos + V(math.cos(a) * 7, -1.6 + math.sin(t * 0.3) * 0.5, math.sin(a) * 7)
				e.arT = (e.arT or R(15, 35)) - dt
				if e.arT <= 0 then e.estado, e.respT = "respira", 3.5 end
				if e.cool <= 0 and e.estado == "segue" then   -- procura um Threll por perto
					local melhor, md = nil, 10
					for _, sc in ipairs(schools) do
						if (sc.c - e.pos).Magnitude < 16 then
							for _, f in ipairs(sc.fish) do
								if f.alive and f.m.visible then
									local dd = (f.pos - e.pos).Magnitude
									if dd < md then melhor, md = f, dd end
								end
							end
						end
					end
					if melhor then e.estado, e.presa = "caca", melhor end
					e.cool = 1
				end
			end
			local d = alvo - e.pos
			local vel = (e.estado == "caca") and 4.5 or 1.6
			if d.Magnitude > 0.05 then e.pos = e.pos + d.Unit * math.min(d.Magnitude, vel * dt) end
			local gh = H(e.pos.X, e.pos.Z)
			e.pos = V(e.pos.X, clamp(e.pos.Y, gh + 0.4, (e.estado == "respira") and -0.1 or -0.4), e.pos.Z)
			e.pos = rig.colideNohu(par, e.pos, 0.5)
			local hor = math.sqrt(d.X * d.X + d.Z * d.Z)
			if hor > 0.05 then
				e.yaw = e.yaw + ((((math.atan2(d.X, d.Z) - e.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * 3)
			end
			e.pitch = lerp(e.pitch or 0, clamp(-math.atan2(d.Y, math.max(hor, 0.1)), -0.5, 0.5), math.min(1, dt * 3))
			local vis = (W(e.pos) - camP).Magnitude < 90 * S
			setVisible(e.m, vis)
			if vis then
				if e.m.mesh then rig.animarNohuFemea(e.m, t, e, dt) end
				pose(e.m, CFrame.new(W(e.pos)) * CFrame.Angles(0, e.yaw, 0) * CFrame.Angles(e.pitch, 0, 0))
			end
		end
	end
	-- Jacintos-Palácio: a guarnição de Mariposas-lança patrulha, pousa e defende o palácio
	local picadas = 0
	local enxame = 0
	for _, jac in ipairs(jacintos) do
		if jac.colonia and not rig.semeadura then
			jac.cool = jac.cool - dt
			jac.ataque = math.max(0, jac.ataque - dt)
			local dxp, dzp = pl.pos.X - jac.x, pl.pos.Z - jac.z
			local submerso = pl.pos.Y < -0.8   -- mergulhado, o Rafael fica fora do alcance: elas não entram na água
			if dxp * dxp + dzp * dzp < 3.5 * 3.5 and not submerso then jac.ataque, jac.alvo = 8, "rafael" end
			if submerso and jac.alvo == "rafael" then jac.ataque = math.max(0, jac.ataque - dt * 2) end
			local hp = chul.headPos
			if hp then
				local dxc, dzc = hp.X - jac.x, hp.Z - jac.z
				if dxc * dxc + dzc * dzc < 7 * 7 then
					jac.ataque, jac.alvo = 8, "chul"
					chul.m.mergulhoT = math.max(chul.m.mergulhoT or 0, 5)   -- afunda a cabeça para fugir das picadas"
					if jac.cool <= 0 then   -- a titã é repelida e dá meia-volta
						jac.cool = 40
						chul.dir = -chul.dir
						if (V(jac.x, 0, jac.z) - pl.pos).Magnitude < 40 then once("mariposa_chul", "A Chulnogroth invadiu a fortaleza: as Mariposas-lança se aglomeram e picam até a titã recuar.", 7) end
					end
				end
			end
			local base = V(jac.x, 0, jac.z)
			for _, e in ipairs(jac.mariposas) do
				local alvo, vel
				e.troca = e.troca - dt
				if e.troca <= 0 then e.troca, e.pousa = R(6, 16), rnd() < 0.35 end
				if jac.ataque > 0 then
					local dc = (W(e.pos) - camP).Magnitude / S
					if dc < 40 then enxame = math.max(enxame, 0.7 * (1 - dc / 40)) end
					e.modo = "ataque"
					local cen = (jac.alvo == "chul" and hp and V(hp.X, math.max(hp.Y, 0.7), hp.Z)) or V(pl.pos.X, math.max(pl.pos.Y + 0.7, 0.6), pl.pos.Z)   -- nunca abaixo da superfície
					local a = t * 4 + e.ph * 6.3
					alvo, vel = cen + V(math.cos(a) * 1.3, math.sin(t * 3 + e.ph * 9) * 0.6, math.sin(a) * 1.3), 7
					if jac.alvo == "rafael" and not submerso and (e.pos - cen).Magnitude < 2.2 then picadas = picadas + 1 end
				elseif e.pousa then
					e.modo, alvo, vel = "pousada", base + e.poso, 1.5
				else
					e.modo = "patrulha"
					local a = t * 0.8 + e.ph * 6.3
					local r = 1.2 + 0.8 * math.sin(e.ph * 19)
					alvo, vel = base + V(math.cos(a) * r, 1.7 + math.sin(t * 0.7 + e.ph * 7) * 0.9, math.sin(a) * r), 2.5
				end
				local d = alvo - e.pos
				local dist = d.Magnitude
				if dist > 0.01 then e.pos = e.pos + d / dist * math.min(dist, vel * dt) end
				local hor = math.sqrt(d.X * d.X + d.Z * d.Z)
				if hor > 0.05 and e.modo ~= "pousada" then e.yaw = e.yaw + ((((math.atan2(d.X, d.Z) - e.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * 6) end
				local vis = (W(e.pos) - camP).Magnitude < 70 * S
				setVisible(e.m, vis)
				if vis then
					if e.m.mesh then rig.animarMariposa(e.m, e, t) end
					pose(e.m, CFrame.new(W(e.pos)) * CFrame.Angles(0, e.yaw, 0))
				end
			end
		end
	end
	rig.enxameVol = enxame
	if picadas > 0 and state == "jogo" and not obs.on then
		pl.vida = pl.vida - math.min(4, picadas * 0.8) * dt * rig.defesa()
		pl.hurtT = math.max(pl.hurtT, 0.25)
		pl.poison = math.max(pl.poison, 1.5)
		once("mariposa", "Picadas! A guarnição de Mariposas-lança defende o Jacinto-Palácio. Afaste-se.", 5)
		if pl.vida <= 0 then die("Picado pela guarnição de um Jacinto-Palácio. Nem todo palácio é uma iguaria.") end
	end
	-- Blundriths: andam pelo leito como um trem; na floração vão ao raso, erguem a cauda, rasgam o tapete
	-- e estendem o sifão para respirar
	local flora = F == "floracao" or bloom > 0.2
	for _, e in ipairs(blundriths) do
		e.respT = e.respT - dt
		if e.estado == "anda" and flora and e.respT <= 0 then
			e.estado = "vaiRespirar"
			for _ = 1, 60 do   -- um ponto com ~2,6 m de fundo, onde a cauda alcança a superfície
				local z = clamp(e.pos.Z + R(-60, 60), ZMIN + 10, ZMAX - 10)
				local x = cxAt(z) + ((rnd() < 0.5) and -1 or 1) * hwAt(z) * R(0.4, 0.95)
				local h = H(x, z)
				if h < -1.8 and h > -3.2 then e.alvo = V(x, 0, z) break end
			end
		end
		local d = V(e.alvo.X - e.pos.X, 0, e.alvo.Z - e.pos.Z)
		local anda = false
		if e.estado == "respira" then
			e.respiraT = e.respiraT - dt
			local bed = e.pos.Y
			e.lift = lerp(e.lift, clamp(-bed - 0.6, 0, 2.6), math.min(1, dt * 0.8))
			if e.pontaCauda and e.lift > 1 then clearAround(e.pontaCauda.X, e.pontaCauda.Z, 2, 25) end
			if e.respiraT <= 0 then e.estado, e.respT = "anda", R(35, 55) end
		else
			e.lift = lerp(e.lift, 0, math.min(1, dt * 0.8))
			if d.Magnitude < 1.5 then
				if e.estado == "vaiRespirar" and e.pos.Y < -3.4 then
					e.estado, e.respT = "anda", 0   -- fundo demais: procura outro lugar
				elseif e.estado == "vaiRespirar" then
					e.estado, e.respiraT = "respira", 12
					if (e.pos - pl.pos).Magnitude < 30 then once("blundrith_resp", "Um Blundrith prendeu o fôlego até não ter escolha: rasga o tapete com a ponta da cauda e estende o tubo respiratório.", 7) end
				else
					local p = waterPoint(0.6, -2.5)
					e.alvo = V(p.X, 0, p.Z)
				end
			else
				anda = true
				local ya = math.atan2(d.X, d.Z)
				e.yaw = e.yaw + ((((ya - e.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * 0.6)
				local v = ((F == "aberto") and 0.45 or 0.7) * (0.85 + 0.15 * math.sin(t * 0.7 + e.ph))
				e.v = lerp(e.v or 0, v, math.min(1, dt * 0.8))
				local nx, nz = e.pos.X + math.sin(e.yaw) * e.v * dt, e.pos.Z + math.cos(e.yaw) * e.v * dt
				e.pos = rig.desviar(V(nx, lerp(e.pos.Y, chao(nx, nz), math.min(1, dt * 4)), nz), 1.0, -0.8)
				if (e.pos - e.trilha[1]).Magnitude > 0.12 then
					table.insert(e.trilha, 1, e.pos)
					if #e.trilha > 62 then table.remove(e.trilha) end
				end
			end
		end
		if not anda then e.v = lerp(e.v or 0, 0, math.min(1, dt * 1.5)) end
		e.andaAmt = lerp(e.andaAmt or 0, anda and 1 or 0, math.min(1, dt * 1.5))
		e.passo = e.passo + dt * 9 * (e.v or 0)
		local vis = (W(e.pos) - camP).Magnitude < 90 * S
		setVisible(e.m, vis)
		if e.m.mesh then
			if vis then
				rig.poseBlundrith(e, t, anda)
				pose(e.m, CFrame.new())
			end
			-- ninguém atravessa o Blundrith
			if e.pts then
				for _, q in ipairs(e.pts) do
					local c = q + V(0, rig.BLU.ALT, 0)
					local off = pl.pos - c
					if off.Magnitude < 1.1 and off.Magnitude > 0.01 then pl.pos = c + off.Unit * 1.1 end
				end
			end
		else
			pose(e.m, CFrame.new(W(e.pos)) * CFrame.Angles(0, e.yaw, 0))
		end
		if (e.pos - pl.pos).Magnitude < 10 then once("blundrith", "Um Blundrith passa como um trem de carga: uma centopeia de 5,5 m, parente distante dos Triops.", 6) end
	end
	rig.atualizarGlorms(dt, t, flor)
	rig.atualizarLagartas(dt, t)
end

-- ================================================================ mundo: fase, floração, clima
local rainPart = Instance.new("Part")
rainPart.Anchored, rainPart.CanCollide, rainPart.CanQuery, rainPart.CanTouch = true, false, false, false
rainPart.Transparency = 1
rainPart.Size = Vector3.new(160, 1, 160)
rainPart.Parent = world
local rain = Instance.new("ParticleEmitter")
rain.Color = ColorSequence.new(Color3.fromRGB(200, 212, 200))
rain.LightEmission = 0
rain.Size = NumberSequence.new(0.15)
rain.Transparency = NumberSequence.new(0.35)
rain.Speed = NumberRange.new(70, 90)
rain.Lifetime = NumberRange.new(1.2, 1.6)
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Rate = 300
rain.Squash = NumberSequence.new(3)
rain.Parent = rainPart
local cc = Instance.new("ColorCorrectionEffect")
cc.Parent = Lighting
local atm = Lighting:FindFirstChildOfClass("Atmosphere")
local terrain = workspace.Terrain
local rainK, lightning = 0.35, 0
local lastWaterBloom = -1
local function updateWorld(dt, t)
	local F = FASES[fase]
	faseT = faseT + dt
	if rig.saga and rig.saga.ativa then faseT = math.min(faseT, F.d * 0.95) end   -- na saga, a fase do capítulo fica
	if state == "jogo" and faseT > F.d then setFase(fase + 1) end
	phaseFill.Size = UDim2.fromScale(math.min(1, faseT / F.d), 1)
	local target = 0
	if F.id == "calmaria" then target = faseT / F.d * 0.25
	elseif F.id == "floracao" then target = math.min(0.92, 0.25 + faseT / 60 * 0.67)
	elseif F.id == "furacao" then target = math.max(0, 0.92 - faseT / 12) end
	bloom = lerp(bloom, target, math.min(1, dt * 0.8))
	local newCount = math.floor(bloom * #cells)
	if newCount ~= padCount then
		local a, b = math.min(newCount, padCount), math.max(newCount, padCount)
		padCount = newCount
		for i = a + 1, b do refreshCell(cells[i]) end
	end
	for _, c in ipairs(cells) do
		if c.cleared > 0 then
			c.cleared = c.cleared - dt
			if c.cleared <= 0 then refreshCell(c) end
		end
	end
	local storm = F.id == "furacao"
	local rk = 0.35
	if storm then rk = 1 elseif F.id == "floracao" then rk = 0.08 elseif F.id == "calmaria" then rk = 0.05 end
	rainK = lerp(rainK, rk, dt * 0.5)
	rain.Rate = 450 * rainK   -- menos gotas: pesa menos no celular
	rainPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 60, 0))
	if storm then rain.Acceleration = Vector3.new(40, 0, 0) else rain.Acceleration = Vector3.new() end
	lightning = math.max(0, lightning - dt * 3)
	if storm and rnd() < dt * 0.25 then
		lightning = 1
		task.delay(0.3 + rnd() * 1.4, function() rig.sons.trovao.PlaybackSpeed = (0.85 + rnd() * 0.3) * (rig.velSom.trovao or 1) rig.tocar("trovao") end)
	end
	rig.ambienteSons(dt, rainK, storm, camera.CFrame.Position.Y < 0, rig.enxameVol)
	local under = camera.CFrame.Position.Y < 0
	local coveredHere = covered(camera.CFrame.Position.X / S, camera.CFrame.Position.Z / S)
	if math.abs(bloom - lastWaterBloom) > 0.02 then
		lastWaterBloom = bloom
		terrain.WaterColor = Color3.fromRGB(58, 84, 66):Lerp(Color3.fromRGB(70, 110, 36), bloom)
		terrain.WaterTransparency = lerp(0.35, 0.08, bloom)
	end
	if under then
		cc.Brightness = -0.25 * bloom * (coveredHere and 1 or 0.4)
		cc.TintColor = Color3.fromRGB(255, 255, 255):Lerp(Color3.fromRGB(170, 220, 150), bloom)
	else
		cc.Brightness = lightning * 0.4
		cc.TintColor = Color3.new(1, 1, 1)
	end
	if atm then
		atm.Density = lerp(atm.Density, storm and 0.6 or 0.42, dt * 0.5)
		atm.Color = Color3.fromRGB(170, 180, 160):Lerp(Color3.fromRGB(90, 96, 92), storm and 0.7 or 0)
	end
	-- dia e noite: um dia inteiro leva 12 min (o dia, 8; a noite, mais curta, 4); a noite é azulada, com lua
	local hora = rig.hora or 9
	local diurno = hora >= 6 and hora < 18
	hora = (hora + dt * 12 / ((diurno and 480) or 240)) % 24
	rig.hora = hora
	Lighting.ClockTime = hora
	local luz = clamp(math.sin((hora - 6) / 12 * math.pi) * 2.5 + 0.35, 0, 1)   -- 0 de noite, 1 de dia (com crepúsculo)
	Lighting.Brightness = (storm and 0.8 or 1.6) * lerp(0.3, 1, luz)
	Lighting.Ambient = Color3.fromRGB(36, 42, 62):Lerp(Color3.fromRGB(70, 78, 64), luz)
	Lighting.OutdoorAmbient = Color3.fromRGB(58, 66, 100):Lerp(Color3.fromRGB(120, 130, 110), luz)
	if atm then atm.Color = atm.Color:Lerp(Color3.fromRGB(40, 46, 70), (1 - luz) * 0.8) end
	if luz < 0.25 and state == "jogo" then once("noite", "Anoitece sobre o Merbos. A água escura fica ainda mais escura.", 5) end
end

-- ================================================================ laço
local tt = 0
local loopFailed = false
local function frameStep(dt)
	dt = math.min(dt, 0.05)
	tt = tt + dt
	table.clear(moveParts)
	table.clear(moveCFs)
	if state == "jogo" or state == "foto" then
		if obs.on then
			updateObs(state == "jogo" and dt or 0)
		elseif state == "jogo" then updatePlayer(dt) else updatePlayer(0) end
	end
	if state == "jogo" then rig.saga.atualizar(dt) end
	rig.atualizarEpI(dt, os.clock())
	do   -- a era do mundo: no Episódio I, só as espécies da semeadura (e, depois, os Triops que se blindaram)
		local sg = rig.saga
		local chave = (sg.ativa and sg.escala) and (sg.triops and 2 or 1) or 0
		if chave ~= (rig.eraChave or 0) then rig.eraChave = chave rig.semeadura = chave > 0 rig.aplicarEra() rig.eraT = os.clock()
		elseif rig.semeadura and os.clock() - (rig.eraT or 0) > 2 then rig.eraT = os.clock() rig.aplicarEra() end   -- modelos que chegaram depois também somem
	end
	if state ~= "pausa" and state ~= "caderno" then
		updateCreatures(dt, tt)
		updateWorld(dt, tt)
	end
	if state == "titulo" or (state == "caderno" and prevState == "titulo") then
		-- tela inicial: a câmera passeia pelo rio
		camera.CameraType = Enum.CameraType.Scriptable
		local a = tt * 0.05
		local c = V(cxAt(-120), -1, -120)
		camera.CFrame = CFrame.lookAt(W(c + V(math.sin(a) * 30, 8, math.cos(a) * 30)), W(c))
		pose(rafael, CFrame.new(W(pl.pos)) * CFrame.Angles(0, pl.yaw, 0))
	end
	if toastT > 0 then
		toastT = toastT - dt
		if toastT <= 0 then toastL.TextTransparency = 1 toastL.TextStrokeTransparency = 1 end
	end
	if flash.BackgroundTransparency < 1 then flash.BackgroundTransparency = math.min(1, flash.BackgroundTransparency + dt * 2) end
	if state == "jogo" then
		rig.hudTamanho()
		local vals = {pl.vida, pl.fome, pl.ar, pl.calor}
		local lows = {30, 25, 30, 20}
		for i, b in ipairs(bars) do
			b.fill.Size = UDim2.fromScale(clamp(vals[i], 0, 100) / 100, 1)
			if vals[i] < lows[i] then b.label.TextColor3 = Color3.fromRGB(224, 83, 60) else b.label.TextColor3 = INK end
		end
		local stt = {}
		if pl.poison > 0 then stt[#stt + 1] = "Envenenado" end
		if pl.calor < 20 then stt[#stt + 1] = "Frio e lento" end
		if pl.ar < 30 and pl.mode == "agua" then stt[#stt + 1] = "Sem ar!" end
		if pl.fome < 20 then stt[#stt + 1] = "Faminto" end
		status.Text = table.concat(stt, " · ")
	end
	if #moveParts > 0 then workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged) end
end
RunService.RenderStepped:Connect(function(dt)
	if loopFailed then return end
	local okF, errF = pcall(frameStep, dt)
	if not okF then loopFailed = true showErr(errF) end
end)

-- espera o terreno do servidor
setFase(1)
toastL.TextTransparency = 1
toastT = 0
cadN()
task.spawn(function()
	local t0 = os.clock()
	while not workspace:GetAttribute("TerrenoPronto") do
		local e = workspace:GetAttribute("TerrenoErro")
		if e then showErr("servidor: " .. e) bPlay.Text = "Erro no terreno" return end
		local pr = workspace:GetAttribute("TerrenoProgresso")
		if pr then bPlay.Text = "Gerando o rio " .. math.floor(pr * 100) .. "%" end
		if os.clock() - t0 > 40 and not diag.Visible then showErr("o terreno ainda não ficou pronto depois de 40 s (continuo esperando)") end
		task.wait(0.3)
	end
	bPlay.Text = "Jogar"
	atualizarTitulo()
end)

-- carrega o salvamento e salva sozinho a cada 10 s enquanto se joga
task.spawn(function()
	local pastaR = game:GetService("ReplicatedStorage"):WaitForChild("KappaRemotes", 90)
	if not pastaR then showErr("Aviso: o salvamento não ficou disponível (o progresso não será salvo).") return end
	remotes = pastaR
	local okL, dados = pcall(function() return remotes.Carregar:InvokeServer() end)
	if okL and type(dados) == "table" then
		if dados.erro then showErr("Aviso: não foi possível carregar o salvamento: " .. tostring(dados.erro)) end
		if type(dados.caderno) == "table" then
			for k, v in pairs(dados.caderno) do if ESPmap[k] and v == true then caderno[k] = true end end
			cadN()
		end
		if type(dados.run) == "table" and dados.run.x then savedRun = dados.run end
		if type(dados.saga) == "table" then rig.saga.carregar(dados.saga) end
		if state == "titulo" then atualizarTitulo() end
	end
	while true do
		task.wait(10)
		if state == "jogo" or state == "foto" or state == "cartao" or state == "pausa" or (state == "caderno" and prevState == "jogo") then
			salvar(true)
		end
	end
end)
end

local ok, err = xpcall(main, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
if not ok then showErr(err) end
