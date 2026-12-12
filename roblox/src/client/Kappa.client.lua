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
local function cxAt(z) return 26 * math.sin(z / 46) + 8 * math.sin(z / 17 + 1) end
local function hwAt(z) return 13 + 4 * math.sin(z / 29 + 2) end
local function H(x, z)
	local d, w = math.abs(x - cxAt(z)), hwAt(z)
	local n = noise(x * 0.07, z * 0.07) * 0.9 + noise(x * 0.23, z * 0.23) * 0.35
	if d < w then
		local t = d / w
		local extra = 0
		if t > 0.85 then extra = n * 0.3 end
		return -7.2 * math.pow(1 - t * t, 0.85) - 0.35 + n * 0.5 * (1 - t) + extra
	end
	return -0.35 + math.min(3.2, (d - w) * 0.42) + n * (0.6 + math.min(1, (d - w) * 0.05))
end
local ZMIN, ZMAX, XMIN, XMAX = -150, 150, -100, 100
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
-- obstáculos (taboas, juncos, árvores, rochas) numa grade de 4 m: ninguém atravessa as plantas
local obst = {}
-- topo (opcional): altura do alto do obstáculo; quem passa por cima dele (nadando) não é barrado
local function addObst(x, z, r, topo)
	local k = math.floor(x / 4) .. "," .. math.floor(z / 4)
	obst[k] = obst[k] or {}
	table.insert(obst[k], {x, z, r, topo})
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
					if d < m and d > 1e-3 and (not o[4] or pos.Y < o[4]) then pos = Vector3.new(o[1] + dx / d * m, pos.Y, o[2] + dz / d * m) end
				end
			end
		end
	end
	return pos
end

-- ================================================================ caderno (textos do dossiê)
local ESP = {
	{id = "rafael", n = "Ossipteroth", s = "Comprimens archon", t = "Descende dos caçadores de Triops. Cabeça colossal, crista sagital e bico como um par duplo de alicates, com ferro na queratina. Mais de 4 m e quase 1 t (Rafael, ainda não adulto). Em terra, só se arrasta pela lama."},
	{id = "threll", n = "Thrells", s = "Lustrocaris spp.", t = "Pequenos Triops velozes de carapaça reflexiva. O brilho vem de cristais microscópicos de cobre e ferro e confunde predadores, como o reflexo de peixes prateados."},
	{id = "broad", n = "Broadthrell", s = "Threllichthys laticarpa", t = "Triops nadador de corpo largo, carapaça turquesa com bordas avermelhadas e três olhos. Nas florações, nada de forma errática, cheio de veneno."},
	{id = "cupula", n = "Cúpula-do-lodo", s = "Blindado de fundo", t = "Triops de corpo maciço em domo, que tritura matéria vegetal no leito. Um Triops que \"virou tartaruga\": o tipo de presa blindada que fez o Ossipteroth crescer."},
	{id = "gulmar", n = "Gulmar", s = "Diurostrum purtredinis", t = "Tartaruga necrófaga de ~1,5 m. Carapaça em disco que imita folhas, bico longo e recurvado. Mantém buracos de respiração no tapete. Acumula toxinas no fígado: cuidado onde morder."},
	{id = "tambor", n = "Grande Tambor-mordedor", s = "Forosaevus scalpo", t = "Onívoro terrestre do tamanho de um urso-negro, descendente dos Andarilhos. As fêmeas formam bandos que atacam em grupo. Na água, Rafael venceria; em terra, elas levam vantagem."},
	{id = "asa", n = "Asa-de-Espada", s = "Aeroptera vastis", t = "A maior borboleta de Kappa, com mais de 1 m de envergadura e asas longas e retas para planar. Some do céu durante as tempestades."},
	{id = "chul", n = "Chulnogroth", s = "Palupondicollum nicoleii", t = "A primeira verdadeira titã de Kappa: 15 m e 22 t. Caminha pelo leito e estica o pescoço até a superfície; o \"chifre\" é um snorkel. Ao pastar o tapete, abre clareiras."},
	{id = "soberana", n = "Soberana do Pântano", s = "Asclepias regalis", t = "A gigante de dez metros das margens. As raízes pretas e roxas descem ao leito e abrigam vida aquática. É tóxica: destruída, espalha veneno."},
	{id = "urfa", n = "Urfa", s = "linhagem dos andarilhos", t = "Herbívoros em grupos familiares. Ao amadurecer ganham espinhos nos ombros, que os jovens adultos batem uns contra os outros, \"como troncos colidindo num rio\". Os pulmões no topo da carapaça os fazem flutuar: entram nas águas que a Chulnogroth abre."},
	{id = "nohu", n = "Nohu", s = "Nohochklao caseyii", t = "Herbívoro gigante que flutua quase submerso, com os pulmões no topo da carapaça. O macho, do tamanho de um barco, carrega um jardim de orquídeas e uma cortina de plantas onde os Thrells se abrigam; a fêmea, de até 2 m, é uma predadora ágil de pescoço de cobra."},
	{id = "jacinto", n = "Jacinto-Palácio", s = "Palatornia turrita", t = "Uma planta em forma de torre que se ergue três metros acima do tapete. Muitas são uma iguaria rica em energia; outras escondem uma guarnição de Mariposas-lança, com ninhos construídos dentro da planta."},
	{id = "mariposa", n = "Mariposa-lança", s = "Phalangopteris custodia", t = "Descendente da monarca. Vive em grandes grupos sem rainha dentro do Jacinto-Palácio e o defende com a própria vida, mordendo e picando com peças bucais de seringa e ovipositores farpados."},
	{id = "blundrith", n = "Blundrith", s = "Siphonopodus baleii", t = "Descendente dos Triops, parecido com uma centopeia de 5,5 m. Detritívoro: come os restos que os necrófagos maiores deixam. Na floração, rasga o tapete com a ponta afiada da cauda e estende um tubo respiratório."},
	{id = "glorm", n = "Glorm", s = "Necrochelus parksihuii", t = "O maior dos carniceiros: quase do comprimento do Rafael e meia tonelada mais pesado, peito largo e patas curtas de hipopótamo, e quase tão feroz quanto um. Esconde-se sob as cortinas de raízes. Com o enorme bico curvo, força as carcaças blindadas e abre caminho para a Gulmar e o Blundrith."},
	{id = "lirio", n = "Lírio-Lança", s = "Hastillium inundata", t = "Brotos que perfuram a vegetação com uma ponta endurecida e abrem folhas do tamanho de pratos. Em anos calmos, cobre o rio e causa o túmulo verde."},
}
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

-- ---------------------------------------------------------------- Rafael, o Ossipteroth
local SHELL, SKIN, BEAK, BELLY = Color3.fromRGB(76, 74, 48), Color3.fromRGB(92, 84, 55), Color3.fromRGB(43, 44, 46), Color3.fromRGB(139, 124, 82)
function rig.makeRafael()
	local m = newModel("Rafael")
	addPart(m, "ell", V(2.5, 1.0, 3.2), SHELL, OFF(0, 0.15, 0))
	addPart(m, "ell", V(2.25, 0.45, 2.9), BELLY, OFF(0, -0.1, 0))
	for _, kx in ipairs({-0.62, 0, 0.62}) do
		for z = -1.25, 1.15, 0.4 do
			local yy = 1 - (kx / 1.25) ^ 2 - (z / 1.6) ^ 2
			if yy > 0 then
				local sz = 0.32
				if kx ~= 0 then sz = 0.24 end
				addPart(m, "wedge", V(0.14, sz, 0.32), SHELL, OFF(kx, 0.15 + 0.5 * math.sqrt(yy) + sz * 0.4, z))
			end
		end
	end
	addPart(m, "cyl", V(0.8, 0.9, 0.9), SKIN, OFF(0, 0.12, 1.7, 0, math.rad(90), 0))
	local head = OFF(0, 0.18, 2.2)
	local hi = {}
	hi[#hi + 1] = addPart(m, "ell", V(1.24, 0.96, 1.44), SKIN, head)
	hi[#hi + 1] = addPart(m, "box", V(0.1, 0.28, 0.8), SKIN, head * OFF(0, 0.45, -0.05))
	for _, sx in ipairs({-1, 1}) do
		hi[#hi + 1] = addPart(m, "ell", V(0.18, 0.18, 0.18), Color3.fromRGB(217, 178, 58), head * OFF(sx * 0.47, 0.16, 0.25))
		hi[#hi + 1] = addPart(m, "ell", V(0.1, 0.1, 0.1), Color3.fromRGB(17, 17, 17), head * OFF(sx * 0.54, 0.17, 0.28))
		for k = 0, 2 do
			hi[#hi + 1] = addPart(m, "wedge", V(0.08, 0.16, 0.2), SKIN, head * OFF(sx * 0.52, -0.05 + k * 0.12, -0.05 - k * 0.15, 0, 0, -sx * 1.2))
		end
	end
	hi[#hi + 1] = addPart(m, "wedge", V(0.5, 0.36, 0.75), BEAK, head * OFF(0, 0.05, 0.75), Enum.Material.Metal)
	hi[#hi + 1] = addPart(m, "wedge", V(0.16, 0.22, 0.2), BEAK, head * OFF(0, -0.1, 1.12, math.pi, 0, 0), Enum.Material.Metal)
	local jaw = addPart(m, "wedge", V(0.44, 0.22, 0.68), BEAK, head * OFF(0, -0.2, 0.68, math.pi, math.pi, 0), Enum.Material.Metal)
	animPart(m, jaw, head * OFF(0, -0.12, 0.15))
	for _, i in ipairs(hi) do animPart(m, i, head) end
	local fins = {}
	for _, f in ipairs({{-1, 0.85, 1}, {1, 0.85, 1}, {-1, -1.05, 0.65}, {1, -1.05, 0.65}}) do
		local sx, z, L = f[1], f[2], f[3]
		local piv = OFF(sx * 1.05, -0.02, z)
		local idx = addPart(m, "ell", V(1.7 * L, 0.22, 0.72 * L), SKIN, piv * OFF(sx * 0.75 * L, 0, 0))
		animPart(m, idx, piv)
		local claws = {}
		for k = 0, 2 do
			local c = addPart(m, "wedge", V(0.06, 0.08, 0.22), Color3.fromRGB(207, 194, 160), piv * OFF(sx * (1.5 * L + 0.05), 0, -0.15 + k * 0.15, 0, sx * math.rad(90), 0))
			animPart(m, c, piv)
			claws[#claws + 1] = c
		end
		fins[#fins + 1] = {idx = idx, claws = claws, sx = sx}
	end
	local tail = addPart(m, "wedge", V(0.5, 0.4, 1.7), SKIN, OFF(0, 0, -2.2, 0, math.pi, 0))
	animPart(m, tail, OFF(0, 0, -1.5))
	m.head, m.headParts, m.jaw, m.fins, m.tail = head, hi, jaw, fins, tail
	return m
end

-- ---------------------------------------------------------------- outras criaturas
function rig.makeThrell(col)
	local m = newModel("Threll")
	addPart(m, "ell", V(0.28, 0.12, 0.44), col, nil, Enum.Material.Foil)
	addPart(m, "wedge", V(0.08, 0.08, 0.3), col, OFF(0, 0, -0.32, 0, math.pi, 0), Enum.Material.Foil)
	return m
end
function rig.makeBroad()
	local m = newModel("Broadthrell")
	addPart(m, "ell", V(0.72, 0.24, 0.92), Color3.fromRGB(47, 179, 168), nil, Enum.Material.Glass)
	addPart(m, "ell", V(0.8, 0.14, 1.0), Color3.fromRGB(181, 67, 47), OFF(0, -0.03, 0))
	for _, e in ipairs({{-0.12, 0.32}, {0.12, 0.32}, {0, 0.38}}) do
		addPart(m, "ell", V(0.07, 0.07, 0.07), Color3.fromRGB(17, 17, 17), OFF(e[1], 0.1, e[2]))
	end
	addPart(m, "wedge", V(0.2, 0.1, 0.55), Color3.fromRGB(42, 143, 134), OFF(0, 0, -0.6, 0, math.pi, 0))
	return m
end
function rig.makeCupula(col)
	local m = newModel("Cupula")
	col = col or Color3.fromRGB(91, 80, 64)
	addPart(m, "ell", V(1.6, 1.2, 2.0), col, OFF(0, 0, 0))
	for k = -2, 2 do
		addPart(m, "ell", V(1.5 - 0.1 * math.abs(k), 0.25, 0.14), Color3.fromRGB(67, 58, 46), OFF(0, 0.38 - 0.05 * math.abs(k), k * 0.3))
	end
	for k = 0, 5 do
		local sx = (k % 2 == 1) and 1 or -1
		addPart(m, "box", V(0.06, 0.06, 0.4), Color3.fromRGB(58, 50, 38), OFF(sx * 0.75, -0.05, -0.5 + math.floor(k / 2) * 0.5, 0, sx * 1.2, 0))
	end
	return m
end
function rig.makeGulmar(s)
	local m = newModel("Gulmar")
	local skin = Color3.fromRGB(107, 106, 69)
	addPart(m, "cyl", V(0.18, 1.55, 1.6) * s, Color3.fromRGB(93, 122, 52), OFF(0, 0, 0, 0, 0, math.rad(90)), Enum.Material.Grass)
	addPart(m, "box", V(0.06, 0.2, 1.4) * s, Color3.fromRGB(138, 166, 74), OFF(0, 0.02 * s, 0))
	addPart(m, "cyl", V(0.5, 0.26, 0.26) * s, skin, OFF(0, 0.02 * s, 0.95 * s, 0, math.rad(90), 0))
	addPart(m, "ell", V(0.32, 0.32, 0.36) * s, skin, OFF(0, 0.04 * s, 1.2 * s))
	addPart(m, "wedge", V(0.1, 0.12, 0.45) * s, Color3.fromRGB(44, 42, 34), OFF(0, -0.04 * s, 1.45 * s, -0.4, 0, 0))
	for _, f in ipairs({{-0.8, 0.45}, {0.8, 0.45}, {-0.6, -0.6}, {0.6, -0.6}}) do
		addPart(m, "ell", V(0.7, 0.1, 0.32) * s, skin, OFF(f[1] * s, -0.02 * s, f[2] * s))
	end
	return m
end
function rig.makeTambor()
	local m = newModel("Tambor")
	local shell, skin = Color3.fromRGB(74, 55, 38), Color3.fromRGB(106, 86, 64)
	local k = 0.78
	addPart(m, "ell", V(1.9, 1.44, 2.3) * k, shell, OFF(0, 1.15 * k, 0))
	for z = -0.8, 0.8, 0.4 do
		addPart(m, "wedge", V(0.12, 0.24, 0.28) * k, shell, OFF(0, (1.15 + 0.72 * math.sqrt(math.max(0, 1 - (z / 1.15) ^ 2)) + 0.08) * k, z * k))
	end
	m.legs = {}
	for _, l in ipairs({{-0.65, 0.6}, {0.65, 0.6}, {-0.65, -0.6}, {0.65, -0.6}}) do
		local piv = OFF(l[1] * k, 1.0 * k, l[2] * k)
		local idx = addPart(m, "cyl", V(1.05, 0.38, 0.38) * k, skin, piv * OFF(0, -0.5 * k, 0, 0, 0, math.rad(90)))
		animPart(m, idx, piv)
		m.legs[#m.legs + 1] = idx
	end
	addPart(m, "ell", V(0.76, 0.65, 0.95) * k, skin, OFF(0, 1.25 * k, 1.35 * k))
	addPart(m, "wedge", V(0.3, 0.22, 0.35) * k, Color3.fromRGB(43, 38, 32), OFF(0, 1.18 * k, 1.8 * k))
	for _, sx in ipairs({-1, 1}) do addPart(m, "ell", V(0.1, 0.1, 0.1) * k, Color3.fromRGB(224, 192, 64), OFF(sx * 0.28 * k, 1.35 * k, 1.55 * k)) end
	return m
end
function rig.makeAsa()
	local m = newModel("AsaDeEspada")
	local orange, black = Color3.fromRGB(229, 138, 42), Color3.fromRGB(29, 26, 22)
	addPart(m, "cyl", V(0.7, 0.1, 0.1), black, OFF(0, 0, 0, 0, math.rad(90), 0))
	m.wings = {}
	for _, sx in ipairs({-1, 1}) do
		local piv = OFF(0, 0, 0)
		local a = addPart(m, "box", V(1.25, 0.02, 0.42), orange, OFF(sx * 0.66, 0, 0.08))
		local b = addPart(m, "box", V(0.18, 0.025, 0.44), black, OFF(sx * 1.25, 0, 0.08))
		local c = addPart(m, "box", V(0.55, 0.02, 0.4), orange, OFF(sx * 0.32, 0, -0.3))
		for _, i in ipairs({a, b, c}) do animPart(m, i, piv) end
		m.wings[#m.wings + 1] = {sx = sx, parts = {a, b, c}}
	end
	return m
end
function rig.makeChul()
	local m = newModel("Chulnogroth")
	local shell, skin, moss = Color3.fromRGB(92, 100, 80), Color3.fromRGB(111, 112, 92), Color3.fromRGB(79, 106, 52)
	addPart(m, "ell", V(8, 4.8, 12), shell, OFF(0, 4.6, 0), Enum.Material.Slate)
	for k = 1, 14 do
		local a, b = R(0, TAU), R(0.2, 1.2)
		local r = R(1, 2)
		addPart(m, "ell", V(r, r * 0.6, r), moss, OFF(math.cos(a) * 3.4 * math.sin(b), 4.6 + 2.2 * math.cos(b), math.sin(a) * 5 * math.sin(b)), Enum.Material.Grass)
	end
	m.legs = {}
	for _, l in ipairs({{-2.8, 3.5}, {2.8, 3.5}, {-2.8, -3.5}, {2.8, -3.5}}) do
		local piv = OFF(l[1], 3.6, l[2])
		local idx = addPart(m, "cyl", V(3.6, 1.8, 1.8), skin, piv * OFF(0, -1.8, 0, 0, 0, math.rad(90)))
		animPart(m, idx, piv)
		m.legs[#m.legs + 1] = idx
	end
	-- pescoço longo inclinado para a frente e para cima, até a superfície
	m.neck = {}
	local base = OFF(0, 5, 5.5)
	for k = 0, 5 do
		local idx = addPart(m, "cyl", V(1.35, 1.2 - k * 0.08, 1.2 - k * 0.08), skin, base * OFF(0, 0.6 + k * 1.15, 0.25 * k, 0, 0, math.rad(90)))
		animPart(m, idx, base)
		m.neck[#m.neck + 1] = idx
	end
	local headOff = base * OFF(0, 7.6, 1.6)
	local h1 = addPart(m, "ell", V(1.4, 1.1, 2.0), skin, headOff)
	local h2 = addPart(m, "cyl", V(1.2, 0.3, 0.3), skin, headOff * OFF(0, 0.8, 0.5, 0, 0, math.rad(80)))
	animPart(m, h1, base)
	animPart(m, h2, base)
	m.headParts = {h1, h2}
	m.headLocal = headOff
	return m
end

-- ---------------------------------------------------------------- plantas (estáticas)
local plantFolder = Instance.new("Folder")
plantFolder.Name = "Plantas"
plantFolder.Parent = world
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
for i = 1, 380 do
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
	if pasta then
		for _, m in ipairs(pasta:GetChildren()) do
			local tp = m:GetAttribute("tipo")
			if tp == "taboa" then taboas[#taboas + 1] = m
			elseif tp == "junco" then juncos[#juncos + 1] = m
			elseif tp == "rocha" then rochas[#rochas + 1] = m
			elseif tp == "folha" then folhas[#folhas + 1] = m
			elseif tp == "arvore" then arvores[#arvores + 1] = m end
		end
	end
	local erro = workspace:GetAttribute("ModelosErro")
	if erro then showErr("Aviso (modelos da loja): " .. erro) end
	for n, sp in ipairs(juncoSpots) do
		addObst(sp.x, sp.z, 0.3)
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
		for k = 1, 36 do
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
	if #arvores > 0 then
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
		if #soltas > 0 then
			for k = 1, 55 do   -- poucas árvores: o celular sente o peso de cada uma
				local denso = k <= 45
				local x, z
				if denso then x, z = lugarEmTerra(60, 125, 8, 32) else x, z = lugarEmTerra(ZMIN + 8, ZMAX - 8, 10, 45) end
				if x then
					addObst(x, z, 0.55)
					pcall(rig.plantarModelo, soltas[math.floor(rnd() * #soltas) + 1], x, math.min(H(x, z), H(x + 0.8, z), H(x - 0.8, z), H(x, z + 0.8), H(x, z - 0.8)) - 0.1, z, R(7, 12.5), R(0, TAU), R(-0.06, 0.06))
				end
				if k % 5 == 0 then task.wait() end
			end
		end
		for k = 1, math.min(6, #manchas * 3) do   -- o pacote veio como manchas de floresta prontas
			local x, z = lugarEmTerra(30, 145, 15, 40)
			if x then
				pcall(function()
					local m = manchas[(k - 1) % #manchas + 1]:Clone()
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
		for k = 1, 60 do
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
for i = 1, 200 do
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
	if nSob >= 10 then break end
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
for i = 1, 260 do
	local z = R(ZMIN + 5, ZMAX - 5)
	local x = cxAt(z) + R(-1, 1) * hwAt(z) * 0.8
	local h = H(x, z)
	if h < -2 then
		local t = R(1.5, math.min(4.5, -h - 0.8))
		staticPart("box", V(0.25, t, 0.08), Color3.fromRGB(63, 107, 58), at(x, h + t / 2, z) * CFrame.Angles(R(-0.25, 0.25), R(0, TAU), R(-0.25, 0.25)), Enum.Material.Grass)
	end
end

-- ================================================================ tapete da floração
local CELL = 2.2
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
	p.Size = Vector3.new(0.15, 2.45 * S, 2.45 * S)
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
	for dz = -r, r, CELL do
		for dx = -r, r, CELL do
			if dx * dx + dz * dz <= r * r then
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
for s = 1, 5 do
	local sc = {c = waterPoint(), tgt = waterPoint(), speed = R(1.5, 2.5), fish = {}}
	for k = 1, 10 do
		local f = {sp = "threll", m = rig.makeThrell(threllCols[(s - 1) % 4 + 1]), food = 6, alive = true, respawn = 0, off = V(R(-2, 2), R(-0.8, 0.8), R(-2, 2)), ph = R(0, TAU), pos = V(0, 0, 0)}
		sc.fish[#sc.fish + 1] = f
		ents[#ents + 1] = f
	end
	schools[#schools + 1] = sc
end
local broads = {}
for k = 1, 5 do
	local e = {sp = "broad", m = rig.makeBroad(), pos = waterPoint(), tgt = waterPoint(), food = 14, alive = true, respawn = 0, ph = R(0, TAU), yaw = 0}
	broads[#broads + 1] = e
	ents[#ents + 1] = e
end
local cupulas = {}
for k = 1, 8 do
	local p = waterPoint(0.6, -3.5)
	p = V(p.X, H(p.X, p.Z), p.Z)
	local e = {sp = "cupula", m = rig.makeCupula(), pos = p, yaw = R(0, TAU), food = 26, hp = 2, alive = true, respawn = 0}
	cupulas[#cupulas + 1] = e
	ents[#ents + 1] = e
end
local gulmars = {}
for _, gz in ipairs({{-60, 1}, {25, -1}, {95, 1}}) do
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
for _, tz in ipairs({{-80, 1}, {-10, -1}, {60, 1}, {120, -1}}) do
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
	local z0 = 95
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
for k, zc in ipairs({-45, 75}) do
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
	for k = 1, 6 do
		for _ = 1, 12 do
			local z = -125 + k * 38 + R(-8, 8)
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
				addObst(x, z, 0.8)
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
for k, z0 in ipairs({-70, 40}) do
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
-- dois Glorms, cada um com o esconderijo sob as raízes de uma Soberana (ou num poço fundo)
rig.glorms = {}
for k = 1, 2 do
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
for k = 1, 6 do
	local e = {sp = "asa", m = rig.makeAsa(), ph = R(0, TAU), r = R(10, 25), h = R(6, 14), zc = R(-120, 120), sp2 = R(0.08, 0.16), alive = true, pos = V(0, 10, 0), yaw = 0}
	asas[#asas + 1] = e
	ents[#ents + 1] = e
end
local chul = {sp = "chul", m = rig.makeChul(), z = -20, dir = 1, alive = true, pos = V(0, 0, 0), clearT = 0, headPos = V(0, 0, 0)}
ents[#ents + 1] = chul
for _, f in ipairs(fixedEnts) do f.alive = true f.fixed = true ents[#ents + 1] = f end
local carcasses = {}
for k = 1, 10 do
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
-- Rafael esculpido (modelo próprio enviado à conta). Medidas originais de cada peça, em metros,
-- usadas para corrigir escala e orientação que o Roblox possa ter mudado na importação.
rig.RAFAEL_CENTROS = {
	Corpo = V(0.000, 0.284, 0.130), Cabeca = V(0.004, 0.339, 2.530), Mandibula = V(0.001, -0.048, 2.693),
	NadadeiraFE = V(-1.743, -0.035, 0.907), NadadeiraFD = V(1.749, -0.038, 0.914),
	NadadeiraTE = V(-1.512, -0.029, -1.003), NadadeiraTD = V(1.513, -0.030, -1.010), Cauda = V(0.002, 0.065, -2.225),
}
-- Monta um modelo esculpido (enviado à conta) a partir das medidas originais das peças.
-- refA é a peça-raiz (o corpo) e refB uma peça distante dela (a cabeça): a direção e a distância
-- entre as duas revelam a escala e a rotação que a importação do Roblox aplicou.
local function buildRig(tpl, CENTROS, refA, refB, nomeModelo, escala)
	escala = escala or 1
	local clone = tpl:Clone()
	local found = {}
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") and CENTROS[d.Name] then found[d.Name] = d end
	end
	for nome in pairs(CENTROS) do
		if not found[nome] then clone:Destroy() error("peça " .. nome .. " não encontrada no modelo") end
	end
	local c0 = found[refA].Position
	local hv = found[refB].Position - c0
	local ev = CENTROS[refB] - CENTROS[refA]
	local Rfix = CFrame.Angles(0, math.atan2(ev.X, ev.Z) - math.atan2(hv.X, hv.Z), 0)
	local k = hv.Magnitude / (ev.Magnitude * S)
	if not (k > 0.001 and k < 1000) then clone:Destroy() error("escala inválida") end
	local m = {model = Instance.new("Model"), parts = {}, offs = {}, base = {}, anim = {}, cf = CFrame.new(), visible = true, mesh = true}
	m.model.Name = nomeModelo
	local idx = {}
	for nome, p in pairs(found) do
		local rel = Rfix * (CFrame.new(-c0) * p.CFrame)
		local off = CFrame.new((W(CENTROS[refA]) + rel.Position / k) * escala) * rel.Rotation
		p.Size = p.Size / k * escala
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Parent = m.model
		m.parts[#m.parts + 1] = p
		m.offs[#m.offs + 1] = off
		m.base[#m.base + 1] = off
		idx[nome] = #m.parts
	end
	clone:Destroy()
	m.model.Parent = world
	return m, idx
end
function rig.makeRafaelMesh(tpl)
	local m, idx = buildRig(tpl, rig.RAFAEL_CENTROS, "Corpo", "Cabeca", "RafaelEsculpido")
	local head = OFF(0, 0.18, 2.2)
	m.head = head
	m.headParts = {idx.Cabeca}
	animPart(m, idx.Cabeca, head)
	m.jaw = idx.Mandibula
	animPart(m, m.jaw, head * OFF(0, -0.12, 0.15))
	m.fins = {}
	for _, nome in ipairs({"NadadeiraFE", "NadadeiraFD", "NadadeiraTE", "NadadeiraTD"}) do
		local i = idx[nome]
		local sx = (m.offs[i].Position.X >= 0) and 1 or -1
		local frente = string.sub(nome, -2, -2) == "F"
		animPart(m, i, OFF(sx * 1.05, -0.02, frente and 0.85 or -1.05))
		m.fins[#m.fins + 1] = {idx = i, claws = {}, sx = sx}
	end
	m.tail = idx.Cauda
	animPart(m, m.tail, OFF(0, 0, -1.5))
	return m
end
-- Tambor-mordedor esculpido: pernas em duas partes (coxa e canela) para os joelhos dobrarem
rig.TAMBOR_CENTROS = {
	Corpo = V(0.001, 1.276, 0.012), Cabeca = V(-0.001, 1.054, 1.625), Mandibula = V(-0.001, 0.852, 1.652),
	CoxaFE = V(-0.629, 0.820, 0.690), CanelaFE = V(-0.721, 0.349, 0.890), CoxaFD = V(0.630, 0.818, 0.688), CanelaFD = V(0.721, 0.351, 0.887),
	CoxaTE = V(-0.597, 0.805, -0.582), CanelaTE = V(-0.701, 0.349, -0.516), CoxaTD = V(0.598, 0.806, -0.580), CanelaTD = V(0.697, 0.349, -0.516),
}
rig.TAMBOR_PATAS = {
	{"FE", OFF(-0.6, 1.05, 0.62), OFF(-0.7, 0.55, 0.8), true}, {"FD", OFF(0.6, 1.05, 0.62), OFF(0.7, 0.55, 0.8), true},
	{"TE", OFF(-0.58, 1.0, -0.62), OFF(-0.68, 0.55, -0.48), false}, {"TD", OFF(0.58, 1.0, -0.62), OFF(0.68, 0.55, -0.48), false},
}
function rig.makeTamborMesh(tpl)
	local m, idx = buildRig(tpl, rig.TAMBOR_CENTROS, "Corpo", "Cabeca", "TamborEsculpido")
	m.Hpiv = OFF(0, 1.02, 1.28)
	m.Jpiv = OFF(0, 0.92, 1.40)
	m.head = idx.Cabeca
	animPart(m, m.head, m.Hpiv)
	m.jaw = idx.Mandibula
	m.locJ = m.Jpiv:Inverse() * m.base[m.jaw]
	m.pernas = {}
	for _, pt in ipairs(rig.TAMBOR_PATAS) do
		local coxa, canela = idx["Coxa" .. pt[1]], idx["Canela" .. pt[1]]
		animPart(m, coxa, pt[2])
		m.pernas[#m.pernas + 1] = {coxa = coxa, canela = canela, S = pt[2], K = pt[3], locK = pt[3]:Inverse() * m.base[canela], frente = pt[4]}
	end
	return m
end
-- Gulmar esculpida: pescoço e cabeça em cadeia, para esticar, abaixar e virar
rig.GULMAR_CENTROS = {
	Corpo = V(-0.009, 0.024, -0.037), Pescoco = V(0.000, 0.008, 0.660), Cabeca = V(0.001, 0.012, 1.036), Mandibula = V(0.000, -0.024, 0.879),
	NadadeiraFE = V(-0.729, -0.011, 0.274), NadadeiraFD = V(0.727, -0.011, 0.275), NadadeiraTE = V(-0.550, -0.017, -0.434), NadadeiraTD = V(0.551, -0.019, -0.435),
}
function rig.makeGulmarMesh(tpl, esc)
	local m, idx = buildRig(tpl, rig.GULMAR_CENTROS, "Corpo", "Cabeca", "GulmarEsculpida", esc)
	local function P(x, y, z) return OFF(x * esc, y * esc, z * esc) end
	m.Npiv, m.Hpiv, m.Jpiv = P(0, 0, 0.5), P(0, 0.03, 0.86), P(0, -0.01, 0.91)
	m.neck, m.head, m.jaw = idx.Pescoco, idx.Cabeca, idx.Mandibula
	m.locN = m.Npiv:Inverse() * m.base[m.neck]
	m.locH = m.Hpiv:Inverse() * m.base[m.head]
	m.locJ = m.Jpiv:Inverse() * m.base[m.jaw]
	m.nad = {}
	for _, nd in ipairs({{"NadadeiraFE", -1, P(-0.42, 0, 0.3), true}, {"NadadeiraFD", 1, P(0.42, 0, 0.3), true},
			{"NadadeiraTE", -1, P(-0.36, -0.01, -0.42), false}, {"NadadeiraTD", 1, P(0.36, -0.01, -0.42), false}}) do
		local i = idx[nd[1]]
		animPart(m, i, nd[3])
		m.nad[#m.nad + 1] = {idx = i, sx = nd[2], frente = nd[4]}
	end
	return m
end
-- modos: "boia" (rema de leve), "nado" (bate as nadadeiras), "poda" (abaixa a cabeça e corta a borda do
-- buraco de respiração), "come" (cabeça enfiada nas carcaças, bicando)
function rig.animarGulmar(m, t, modo, fase)
	if not m.mesh then return end
	local forte = (modo == "nado") and 1 or 0.25
	local vel = (modo == "nado") and 3.2 or 1.4
	for _, nd in ipairs(m.nad) do
		local a = t * vel + fase + (nd.frente and 0 or math.pi * 0.5)
		local flap = math.sin(a) * (nd.frente and 0.55 or 0.3) * forte
		local sweep = math.cos(a) * (nd.frente and 0.35 or 0.25) * forte
		setAnim(m, nd.idx, CFrame.Angles(0, nd.sx * sweep, nd.sx * flap))
	end
	local pN, yN, pH, jaw = 0.05, math.sin(t * 0.5 + fase) * 0.3, 0, 0.03
	if modo == "nado" then
		pN, yN, pH = -0.05, math.sin(t * 1.2 + fase) * 0.08, 0.05
	elseif modo == "poda" then
		pN = 0.55 + math.sin(t * 2.5 + fase) * 0.08
		pH = 0.35
		yN = math.sin(t * 0.9 + fase) * 0.35
		jaw = math.max(0, math.sin(t * 9 + fase)) * 0.45
	elseif modo == "come" then
		pN = 0.75 + math.sin(t * 3 + fase) * 0.15
		pH = 0.45 + math.max(0, math.sin(t * 3 + fase)) * 0.2
		yN = math.sin(t * 0.7 + fase) * 0.2
		jaw = math.max(0, math.sin(t * 6 + fase)) * 0.6
	end
	local cN = m.Npiv * CFrame.Angles(pN, yN, 0)
	m.offs[m.neck] = cN * m.locN
	local cH = cN * (m.Npiv:Inverse() * m.Hpiv) * CFrame.Angles(pH, yN * 0.4, 0)
	m.offs[m.head] = cH * m.locH
	m.offs[m.jaw] = cH * (m.Hpiv:Inverse() * m.Jpiv) * CFrame.Angles(jaw, 0, 0) * m.locJ
end
-- Chulnogroth esculpida: pescoço em três segmentos (curva como uma tromba) e patas-coluna
rig.CHUL_CENTROS = {
	Corpo = V(0.005, 4.093, -0.648), Pescoco1 = V(-0.002, 5.133, 5.387), Pescoco2 = V(0.002, 6.418, 7.214), Pescoco3 = V(0.003, 7.420, 8.671),
	Cabeca = V(-0.004, 7.930, 10.192), Mandibula = V(0.001, 7.216, 10.103),
	CoxaFE = V(-2.609, 2.835, 3.161), CanelaFE = V(-2.801, 1.303, 3.245), CoxaFD = V(2.612, 2.839, 3.151), CanelaFD = V(2.800, 1.300, 3.242),
	CoxaTE = V(-2.567, 2.768, -3.348), CanelaTE = V(-2.754, 1.285, -3.356), CoxaTD = V(2.560, 2.756, -3.353), CanelaTD = V(2.749, 1.282, -3.357),
}
rig.CHUL_PATAS = {
	{"FE", OFF(-2.55, 3.6, 3.1), OFF(-2.8, 1.9, 3.3)}, {"FD", OFF(2.55, 3.6, 3.1), OFF(2.8, 1.9, 3.3)},
	{"TE", OFF(-2.5, 3.5, -3.3), OFF(-2.75, 1.85, -3.5)}, {"TD", OFF(2.5, 3.5, -3.3), OFF(2.75, 1.85, -3.5)},
}
function rig.makeChulMesh(tpl)
	local m, idx = buildRig(tpl, rig.CHUL_CENTROS, "Corpo", "Cabeca", "ChulnogrothEsculpida")
	m.piv = {OFF(0, 4.6, 4.5), OFF(0, 5.9, 6.5), OFF(0, 7.1, 8.1), OFF(0, 7.9, 9.4)}   -- P0, P1, P2, cabeça
	m.Jpiv = OFF(0, 7.44, 9.65)   -- canto da boca, logo abaixo da borda do bico superior
	m.seg = {idx.Pescoco1, idx.Pescoco2, idx.Pescoco3, idx.Cabeca}
	m.loc = {}
	for i = 1, 4 do m.loc[i] = m.piv[i]:Inverse() * m.base[m.seg[i]] end
	m.jaw = idx.Mandibula
	m.locJ = m.Jpiv:Inverse() * m.base[m.jaw]
	m.pernas = {}
	for _, pt in ipairs(rig.CHUL_PATAS) do
		local coxa, canela = idx["Coxa" .. pt[1]], idx["Canela" .. pt[1]]
		animPart(m, coxa, pt[2])
		m.pernas[#m.pernas + 1] = {coxa = coxa, canela = canela, S = pt[2], K = pt[3], locK = pt[3]:Inverse() * m.base[canela]}
	end
	m.theta, m.step, m.jp = 0, 0, {}
	return m
end
-- passada pesada, pescoço que leva o snorkel até a superfície, e o pastar (varre, acena e mastiga)
function rig.animarChul(m, t, dt, bed, pastando, andando)
	if andando then m.step = m.step + dt * 1.4 end
	for i, pn in ipairs(m.pernas) do
		local ph = (i == 1 or i == 4) and 0 or math.pi
		local sw = andando and math.sin(m.step + ph) * 0.16 or 0
		local lift = andando and math.max(0, math.cos(m.step + ph)) * 0.22 or 0
		local cS = pn.S * CFrame.Angles(sw, 0, 0)
		m.offs[pn.coxa] = cS * m.anim[pn.coxa].loc
		m.offs[pn.canela] = cS * (pn.S:Inverse() * pn.K) * CFrame.Angles(lift, 0, 0) * pn.locK
	end
	-- De tempos em tempos ela ERGUE o pescoço num arco alto acima da água e olha em volta (a cena do
	-- dossiê); no resto do tempo os olhos ficam pouco acima da linha d'água; ao pastar, a boca desce
	-- até a superfície para arrancar o tapete. Controle por realimentação: mede onde a cabeça ficou no
	-- quadro anterior e corrige o ângulo do pescoço aos poucos.
	m.ciclo = (m.ciclo or 0) + dt
	local erguer = (m.ciclo % 26) < 9
	if pastando then erguer = (m.ciclo % 30) < 5 end
	-- mergulho: de vez em quando (e sempre que as Mariposas-lança atacam) ela afunda a cabeça
	m.mergulhoT = math.max(0, (m.mergulhoT or 0) - dt)
	m.mergulho = lerp(m.mergulho or 0, (m.mergulhoT > 0) and 1 or 0, math.min(1, dt * 1.2))
	if m.mergulho > 0.05 then erguer = false end
	m.arco = lerp(m.arco or 0, erguer and 1 or 0, math.min(1, dt * 0.45))
	local arco = m.arco
	local agua = (0.1 - bed) * S                       -- altura da superfície no espaço do modelo (studs)
	local ref, alvo = m.eyeOff, lerp(0.6 + 0.12 * math.sin(t * 0.25), 3.4, arco)
	if pastando and arco < 0.5 then ref, alvo = m.headOff, 0.02 end
	if m.mergulho > 0.05 then ref, alvo = m.eyeOff, lerp(alvo, -1.5, m.mergulho) end
	if ref then
		local erro = (ref.Position.Y - agua) / S - alvo
		local rapido = 1 + 2 * m.mergulho
		m.theta = clamp(m.theta + clamp(erro * 0.5 * rapido, -0.4 * rapido, 0.4 * rapido) * dt, -0.85, 1.3)
	end
	local yaw = (pastando and math.sin(t * 0.45) * 0.35 or math.sin(t * 0.2) * 0.12) * (1 - arco) + arco * math.sin(t * 0.3) * 0.55
	local aceno = (pastando and math.sin(t * 1.1) * 0.08 or 0) * (1 - arco)
	-- forma do pescoço: reto e inclinado, ou em arco (a base sobe, o alto curva para a frente)
	local parts = {lerp(0.6, 1.3, arco), 0.25, lerp(0.15, -0.55, arco)}
	local total = m.theta * (parts[1] + parts[2] + parts[3])
	local cf = CFrame.new()
	for i = 1, 3 do
		local rel = (i == 1) and m.piv[1] or (m.piv[i - 1]:Inverse() * m.piv[i])
		cf = cf * rel * CFrame.Angles(m.theta * parts[i] + aceno * 0.3, yaw / 3, 0)
		m.offs[m.seg[i]] = cf * m.loc[i]
		m.jp[i] = cf.Position / S
	end
	-- a cabeça compensa a inclinação do pescoço e fica quase nivelada (olhando um pouco para baixo quando erguida)
	local hcf = cf * (m.piv[3]:Inverse() * m.piv[4]) * CFrame.Angles(-total * lerp(0.6, 1, arco) + arco * 0.2 + aceno, yaw * 0.3, 0)
	m.offs[m.seg[4]] = hcf * m.loc[4]
	m.jp[4] = hcf.Position / S
	m.cabA, m.cabB = (hcf * OFF(0, 0, -0.2)).Position / S, (hcf * OFF(0, 0.6, 1.7)).Position / S
	m.eyeOff = hcf * OFF(0, 0.3, 0.75)
	local jaw = pastando and arco < 0.5 and math.max(0, math.sin(t * 3.5)) * 0.3 or 0
	m.offs[m.jaw] = hcf * (m.piv[4]:Inverse() * m.Jpiv) * CFrame.Angles(jaw, 0, 0) * m.locJ
	m.headOff = hcf * OFF(0, -0.3, 1.2)   -- a boca, para abrir clareiras no tapete
	return andando and math.abs(math.sin(m.step)) * 0.04 or 0
end
-- colisão da Chulnogroth: formas que seguem o corpo (casco, patas, cauda, pescoço animado e cabeça)
function rig.sairElipsoide(p, c, r)
	local q = (p - c) / r
	local d = q.Magnitude
	if d < 1 and d > 1e-4 then return c + (q / d) * r end
	return p
end
function rig.sairCapsula(p, a, b, raio)
	local ab = b - a
	local l2 = ab:Dot(ab)
	local h = l2 > 1e-6 and clamp((p - a):Dot(ab) / l2, 0, 1) or 0
	local c = a + ab * h
	local d = p - c
	local mag = d.Magnitude
	if mag < raio and mag > 1e-4 then return c + d / mag * raio end
	return p
end
rig.CHUL_PERNAS_COL = {{V(-2.8, 0, 3.2), V(-2.55, 3.4, 3.1)}, {V(2.8, 0, 3.2), V(2.55, 3.4, 3.1)},
	{V(-2.75, 0, -3.4), V(-2.5, 3.3, -3.3)}, {V(2.75, 0, -3.4), V(2.5, 3.3, -3.3)}}
-- versão no plano: empurra só para os lados (Gulmares, Urfa, Broadthrells contornam a titã)
function rig.contornaChul(pos, r)
	if not (chul.m.mesh and chul.ccf and chul.m.jp and chul.m.jp[4]) then return pos end
	local m, ccf = chul.m, chul.ccf
	local p = ccf:PointToObjectSpace(W(pos)) / S
	if p.Y > 7.5 or math.abs(p.X) > 12 or math.abs(p.Z) > 16 then return pos end
	local function ell2(q, cx, cz, rx, rz)
		local dx, dz = (q.X - cx) / rx, (q.Z - cz) / rz
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 1 and d > 1e-4 then return V(cx + dx / d * rx, q.Y, cz + dz / d * rz) end
		return q
	end
	if p.Y < 6.6 then p = ell2(p, 0, -0.1, 3.9 + r, 5.5 + r) end          -- casco (e cauda) até o topo
	for i = 1, 3 do                                                          -- pescoço, na altura em que estiver
		local a, b = m.jp[i], m.jp[i + 1]
		local q = rig.sairCapsula(V(p.X, clamp(p.Y, math.min(a.Y, b.Y), math.max(a.Y, b.Y)), p.Z), a, b, 1.2 + r)
		p = V(q.X, p.Y, q.Z)
	end
	local w = ccf:PointToWorldSpace(p * S) / S
	return V(w.X, pos.Y, w.Z)
end
function rig.colideChul(m, ccf, pos, pr)
	if not m.jp[4] then return pos end
	local p = ccf:PointToObjectSpace(W(pos)) / S
	p = rig.sairElipsoide(p, V(0, 4.1, -0.1), V(3.9 + pr, 2.3 + pr, 5.5 + pr))
	for _, pn in ipairs(rig.CHUL_PERNAS_COL) do p = rig.sairCapsula(p, pn[1], pn[2], 0.95 + pr) end
	p = rig.sairCapsula(p, V(0, 3.6, -4.9), V(0, 2.6, -7.3), 0.75 + pr)
	local raios = {1.35, 1.15, 0.95}
	for i = 1, 3 do p = rig.sairCapsula(p, m.jp[i], m.jp[i + 1], raios[i] + pr) end
	p = rig.sairCapsula(p, m.cabA, m.cabB, 0.7 + pr)
	return ccf:PointToWorldSpace(p * S) / S
end
-- ---------------------------------------------------------------- Thrells esculpidos (quatro espécies, mesma escultura)
rig.THRELL_C = {Escudo = V(0.0002, 0.0059, 0.0743), RemoE = V(-0.1022, 0.0040, -0.0865), RemoD = V(0.1026, 0.0042, -0.0870),
	PatasE = V(-0.0329, -0.0234, -0.1269), PatasD = V(0.0331, -0.0231, -0.1271), Abdomen1 = V(-0.0002, -0.0018, -0.1225), Abdomen2 = V(0.0006, 0, -0.2949)}
rig.THRELL_ESP = {"cobre", "ferroso", "patinado", "esmeralda"}   -- na ordem de threllCols
function rig.makeThrellMesh(tpl, esp)
	local C = {}
	for n, c in pairs(rig.THRELL_C) do C[n .. "_" .. esp] = c end
	local m, idx = buildRig(tpl, C, "Escudo_" .. esp, "Abdomen2_" .. esp, "ThrellEsculpido")
	local function i(n) return idx[n .. "_" .. esp] end
	m.remos = {{i("RemoE"), -1}, {i("RemoD"), 1}}
	m.patas = {{i("PatasE"), -1}, {i("PatasD"), 1}}
	for _, r in ipairs(m.remos) do animPart(m, r[1], OFF(r[2] * 0.03, 0.004, -0.07)) end
	for _, r in ipairs(m.patas) do animPart(m, r[1], OFF(r[2] * 0.012, -0.014, -0.125)) end
	m.A1, m.A2 = i("Abdomen1"), i("Abdomen2")
	m.pA1, m.pA2 = OFF(0, 0, -0.06), OFF(0, 0, -0.2)
	m.locA1 = m.pA1:Inverse() * m.base[m.A1]
	m.locA2 = m.pA2:Inverse() * m.base[m.A2]
	m.relA = m.pA1:Inverse() * m.pA2
	for _, p in ipairs(m.parts) do
		if p.Name:find("Escudo") or p.Name:find("Remo") then p.Reflectance = 0.22 end   -- carapaça cintilante
	end
	return m
end
-- nado do Threll: remos em braçadas, patas batendo rápido e o abdômen ondulando; k = agitação (1 a 2,5)
function rig.animarThrell(m, t, ph, k)
	local w = t * (8 + 5 * k) + ph
	for _, r in ipairs(m.remos) do
		local sx = r[2]
		setAnim(m, r[1], CFrame.Angles(0, sx * math.sin(w * 0.5) * 0.32 * k, sx * math.cos(w * 0.5) * 0.22))
	end
	for _, r in ipairs(m.patas) do
		local sx = r[2]
		setAnim(m, r[1], CFrame.Angles(math.sin(w * 1.6 + sx) * 0.5, 0, sx * math.sin(w * 1.6) * 0.2))
	end
	local a1, a2 = math.sin(w * 0.45) * 0.16 * k, math.sin(w * 0.45 - 1.1) * 0.3 * k
	local cfA1 = m.pA1 * CFrame.Angles(0, a1, 0)
	m.offs[m.A1] = cfA1 * m.locA1
	m.offs[m.A2] = cfA1 * m.relA * CFrame.Angles(0, a2, 0) * m.locA2
end
-- ---------------------------------------------------------------- Broadthrell esculpido
rig.BROAD_C = {Escudo = V(-0.0006, 0.0481, 0.1535),
	Remo1E = V(-0.2982, -0.0722, 0.0171), Remo1D = V(0.3043, -0.0715, 0.0146), Remo2E = V(-0.2784, -0.0705, -0.1323),
	Remo2D = V(0.2789, -0.0716, -0.1281), Remo3E = V(-0.2533, -0.0715, -0.2588), Remo3D = V(0.2540, -0.0707, -0.2494),
	FranjaE = V(-0.0947, -0.1187, -0.0085), FranjaD = V(0.0982, -0.1213, -0.0068),
	Abdomen1 = V(-0.0002, -0.0097, -0.3689), Abdomen2 = V(0.0109, -0.0104, -0.7402)}
function rig.makeBroadMesh(tpl)
	local m, idx = buildRig(tpl, rig.BROAD_C, "Escudo", "Abdomen2", "BroadthrellEsculpido")
	m.remos = {}
	for k, z in ipairs({0.08, -0.07, -0.21}) do
		for _, sx in ipairs({-1, 1}) do
			local i = idx["Remo" .. k .. (sx < 0 and "E" or "D")]
			animPart(m, i, OFF(sx * 0.13, -0.06, z))
			m.remos[#m.remos + 1] = {i, sx, k}
		end
	end
	m.franjas = {}
	for _, sx in ipairs({-1, 1}) do
		local i = idx[sx < 0 and "FranjaE" or "FranjaD"]
		animPart(m, i, OFF(sx * 0.07, -0.1, 0.02))
		m.franjas[#m.franjas + 1] = {i, sx}
	end
	m.A1, m.A2 = idx.Abdomen1, idx.Abdomen2
	m.pA1, m.pA2 = OFF(0, -0.01, -0.26), OFF(0, -0.01, -0.5)
	m.locA1 = m.pA1:Inverse() * m.base[m.A1]
	m.locA2 = m.pA2:Inverse() * m.base[m.A2]
	m.relA = m.pA1:Inverse() * m.pA2
	m.parts[idx.Escudo].Reflectance = 0.15
	return m
end
-- nado do Broadthrell: remos em onda (de trás para a frente), franjas batendo e o abdômen ondulando.
-- Envenenado na floração: espasmos, o abdômen se curva e o ritmo fica irregular.
function rig.animarBroad(m, t, ph, k, envenenado)
	local w = t * (5 + 3 * k) + ph
	local espasmo = 0
	if envenenado then
		espasmo = math.max(0, math.sin(t * 0.9 + ph * 3)) ^ 6
		w = w + math.sin(t * 2.3 + ph) * 1.5
	end
	for _, r in ipairs(m.remos) do
		local i, sx, kk = r[1], r[2], r[3]
		local f = w - kk * 0.9
		setAnim(m, i, CFrame.Angles(0, sx * (math.sin(f) * 0.42 + espasmo * 0.5), sx * (math.cos(f) * 0.28 - espasmo * 0.3)))
	end
	for _, r in ipairs(m.franjas) do
		setAnim(m, r[1], CFrame.Angles(math.sin(w * 2.2 + r[2]) * 0.35, 0, r[2] * math.sin(w * 2.2) * 0.12))
	end
	local curva = envenenado and (-0.25 - espasmo * 0.5) or 0
	local a1 = math.sin(w * 0.5) * 0.12 + curva * 0.4
	local a2 = math.sin(w * 0.5 - 1.0) * 0.25 + curva
	local cfA1 = m.pA1 * CFrame.Angles(a1, math.sin(w * 0.25) * 0.08, 0)
	m.offs[m.A1] = cfA1 * m.locA1
	m.offs[m.A2] = cfA1 * m.relA * CFrame.Angles(a2, math.sin(w * 0.25 - 0.8) * 0.15, 0) * m.locA2
end
-- ---------------------------------------------------------------- Urfa esculpido
rig.URFA_C = {Corpo = V(0.0038, 1.5269, -0.0015), EspinhosE = V(-0.9634, 1.8660, 0.9806), EspinhosD = V(0.9659, 1.8684, 0.9836),
	Pescoco = V(0.0022, 1.7282, 1.5436), Cabeca = V(0.0003, 2.0098, 2.2098), Mandibula = V(-0.0003, 1.7899, 2.3032),
	Cauda1 = V(0.0011, 1.2084, -1.6684), Cauda2 = V(-0.0025, 0.8573, -2.3777),
	CoxaFE = V(-0.8038, 1.0166, 0.9510), CanelaFE = V(-0.8570, 0.3680, 1.0099), CoxaFD = V(0.8036, 1.0149, 0.9515), CanelaFD = V(0.8607, 0.3806, 1.0074),
	CoxaTE = V(-0.8022, 0.9926, -0.9475), CanelaTE = V(-0.8617, 0.3759, -0.9645), CoxaTD = V(0.8085, 0.9942, -0.9459), CanelaTD = V(0.8570, 0.3740, -0.9651)}
rig.URFA_PATAS = {{"FE", V(-0.78, 1.3, 0.92), V(-0.86, 0.66, 1.02), true}, {"FD", V(0.78, 1.3, 0.92), V(0.86, 0.66, 1.02), true},
	{"TE", V(-0.78, 1.28, -0.9), V(-0.86, 0.64, -1.06), false}, {"TD", V(0.78, 1.28, -0.9), V(0.86, 0.64, -1.06), false}}
function rig.makeUrfaMesh(tpl, pel, esc, espinhos)
	local C = {}
	for n, c in pairs(rig.URFA_C) do C[n .. "_" .. pel] = c end
	local m, idx = buildRig(tpl, C, "Corpo_" .. pel, "Cabeca_" .. pel, "UrfaEsculpido", esc)
	local function i(n) return idx[n .. "_" .. pel] end
	local function P(v) return CFrame.new(v * S * esc) end
	m.Npiv, m.Hpiv, m.Jpiv = P(V(0, 1.62, 1.3)), P(V(0, 1.98, 2.02)), P(V(0, 1.84, 2.14))
	m.T0piv, m.T1piv = P(V(0, 1.32, -1.42)), P(V(0, 0.98, -2.12))
	m.neck, m.head, m.jaw, m.c1, m.c2 = i("Pescoco"), i("Cabeca"), i("Mandibula"), i("Cauda1"), i("Cauda2")
	m.locN = m.Npiv:Inverse() * m.base[m.neck]
	m.locH = m.Hpiv:Inverse() * m.base[m.head]
	m.locJ = m.Jpiv:Inverse() * m.base[m.jaw]
	m.locC1 = m.T0piv:Inverse() * m.base[m.c1]
	m.locC2 = m.T1piv:Inverse() * m.base[m.c2]
	m.pernas = {}
	for _, pt in ipairs(rig.URFA_PATAS) do
		local coxa, canela = i("Coxa" .. pt[1]), i("Canela" .. pt[1])
		local S0, K = P(pt[2]), P(pt[3])
		animPart(m, coxa, S0)
		m.pernas[#m.pernas + 1] = {coxa = coxa, canela = canela, S = S0, K = K, locK = K:Inverse() * m.base[canela], frente = pt[4]}
	end
	if not espinhos then   -- filhotes: os espinhos só crescem na maturidade
		m.parts[i("EspinhosE")].Transparency = 1
		m.parts[i("EspinhosD")].Transparency = 1
	end
	return m
end
-- modos: "anda", "pasta" (cabeça no chão, mastigando), "nada" (boiando, patas remando), "duelo"
function rig.animarUrfa(m, t, e)
	local modo = e.modo
	local amp = clamp(e.spd / 1.2, 0, 1)
	local nadando = modo == "nada"
	for k, pn in ipairs(m.pernas) do
		local ph = (k == 1 or k == 4) and 0 or math.pi
		local sw, lift
		if nadando then
			sw = math.sin(e.step * 0.8 + ph) * 0.6
			lift = (math.cos(e.step * 0.8 + ph) * 0.5 + 0.5) * 0.7
		else
			sw = math.sin(e.step + ph) * 0.3 * amp
			lift = math.max(0, math.cos(e.step + ph)) * 0.45 * amp
		end
		local cS = pn.S * CFrame.Angles(sw, 0, 0)
		m.offs[pn.coxa] = cS * m.anim[pn.coxa].loc
		m.offs[pn.canela] = cS * (pn.S:Inverse() * pn.K) * CFrame.Angles(lift, 0, 0) * pn.locK
	end
	-- pescoço e cabeça
	local np, ny = math.sin(e.step * 2) * 0.04 * amp, math.sin(t * 0.3 + e.step) * 0.15
	local hp = 0
	local jaw = 0
	if modo == "pasta" then
		local desce = clamp(math.sin(t * 0.35 + e.pastaT) * 1.5 + 0.6, 0, 1)
		np = 0.55 * desce + math.sin(t * 0.9) * 0.04
		hp = 0.25 * desce
		jaw = desce * math.max(0, math.sin(t * 4.2)) * 0.22
		ny = ny * 0.5
	elseif modo == "nada" then
		np, hp = -0.25, 0.1
	elseif modo == "duelo" then
		np, hp, ny = 0.3, -0.1, 0
	end
	local cfN = m.Npiv * CFrame.Angles(np, ny, 0)
	m.offs[m.neck] = cfN * m.locN
	local hcf = cfN * (m.Npiv:Inverse() * m.Hpiv) * CFrame.Angles(-np * 0.5 + hp, ny * 0.5, 0)
	m.offs[m.head] = hcf * m.locH
	m.offs[m.jaw] = hcf * (m.Hpiv:Inverse() * m.Jpiv) * CFrame.Angles(jaw, 0, 0) * m.locJ
	-- cauda em dois segmentos
	local ty = math.sin(e.step * 0.5 + t * 0.4) * (nadando and 0.3 or 0.15)
	local c1 = m.T0piv * CFrame.Angles(nadando and -0.2 or 0.05, ty, 0)
	m.offs[m.c1] = c1 * m.locC1
	m.offs[m.c2] = c1 * (m.T0piv:Inverse() * m.T1piv) * CFrame.Angles(nadando and -0.1 or 0.08, ty * 1.4, 0) * m.locC2
end
-- ---------------------------------------------------------------- Asa-de-Espada esculpida
rig.ASA_C = {Corpo = V(-0.0001, 0.0178, 0.0901), Abdomen = V(0, 0, -0.1934), AsaAE = V(-0.3555, 0.0246, 0.0920),
	AsaAD = V(0.3641, 0.0249, 0.0946), AsaPE = V(-0.2300, 0.0068, -0.1870), AsaPD = V(0.2121, 0.0065, -0.1747)}
function rig.makeAsaMesh(tpl)
	local m, idx = buildRig(tpl, rig.ASA_C, "Corpo", "Abdomen", "AsaDeEspada")
	m.asas = {}
	for _, d in ipairs({{"AsaAE", -1, true}, {"AsaAD", 1, true}, {"AsaPE", -1, false}, {"AsaPD", 1, false}}) do
		local i = idx[d[1]]
		animPart(m, i, d[3] and OFF(d[2] * 0.024, 0.012, 0.022) or OFF(d[2] * 0.02, 0.006, -0.012))
		m.asas[#m.asas + 1] = {i, d[2], d[3]}
		m.parts[i].Reflectance = 0.12   -- escamas iridescentes
	end
	m.abd = idx.Abdomen
	animPart(m, m.abd, OFF(0, 0, -0.032))
	return m
end
-- voo de borboleta: batidas amplas (as posteriores um pouco atrasadas) alternadas com planeio de asas
-- abertas; o abdômen acompanha a batida. Devolve o sobe-e-desce do corpo.
function rig.animarAsa(m, a, dt)
	a.bate = lerp(a.bate or 1, a.glide and 0 or 1, math.min(1, dt * 3))
	a.w = (a.w or 0) + dt * 7.5 * (0.35 + 0.65 * a.bate)
	local k = a.bate
	for _, w in ipairs(m.asas) do
		local i, sx, frente = w[1], w[2], w[3]
		local f = frente and a.w or (a.w - 0.3)
		local ang = (0.14 + 0.03 * math.sin(a.w * 0.3)) * (1 - k) + (0.2 + 0.85 * math.sin(f)) * k
		local giro = frente and 0.12 * math.cos(f) * k or 0
		setAnim(m, i, CFrame.Angles(0, sx * giro, sx * ang))
	end
	setAnim(m, m.abd, CFrame.Angles(0.1 * math.sin(a.w + 1) * k - 0.04, 0, 0))
	return -0.05 * math.sin(a.w) * k
end
-- ---------------------------------------------------------------- Cúpula-do-lodo esculpida
rig.CUPULA_C = {Domo = V(0.0008, 0.5630, -0.0694), Cauda = V(0.0011, 0.3931, -1.2798), AntenasE = V(-0.8225, 0.7023, 1.3975),
	AntenasD = V(0.8188, 0.6679, 1.4018), PatasE = V(-0.8264, 0.0543, 0.0094), PatasD = V(0.8121, 0.0532, 0.0080)}
function rig.makeCupulaMesh(tpl)
	local m, idx = buildRig(tpl, rig.CUPULA_C, "Domo", "Cauda", "CupulaDoLodo")
	m.antenas = {{idx.AntenasE, -1}, {idx.AntenasD, 1}}
	m.patas = {{idx.PatasE, -1}, {idx.PatasD, 1}}
	for _, a in ipairs(m.antenas) do animPart(m, a[1], OFF(a[2] * 0.3, 0.2, 0.9)) end
	for _, a in ipairs(m.patas) do animPart(m, a[1], OFF(a[2] * 0.72, 0.1, 0)) end
	m.cauda = idx.Cauda
	animPart(m, m.cauda, OFF(0, 0.18, -0.98))
	m.parts[idx.Domo].Reflectance = 0.08
	return m
end
-- anda (patas ondulando), pasta (tritura o lodo, antenas tateando) e se fecha (domo rente ao chão,
-- patas recolhidas, antenas dobradas para trás). Devolve quanto o domo desce.
function rig.animarCupula(m, t, c, dt)
	c.fecha = lerp(c.fecha or 0, (c.estado == "fecha") and 1 or 0, math.min(1, dt * 4))
	local f = c.fecha
	local anda = (c.estado == "anda") and 1 or 0
	c.passo = (c.passo or 0) + dt * (2.5 * anda + 0.6)
	for _, a in ipairs(m.patas) do
		local sx = a[2]
		setAnim(m, a[1], CFrame.Angles(math.sin(c.passo * 3 + sx) * 0.25 * (1 - f), 0, sx * (0.15 * math.sin(c.passo * 3) * anda - 0.5 * f)))
	end
	local tateia = (c.estado == "pasta") and 1 or 0
	for _, a in ipairs(m.antenas) do
		local sx = a[2]
		local varre = math.sin(t * 0.9 + sx * 1.3 + c.ph) * (0.18 + 0.2 * tateia)
		setAnim(m, a[1], CFrame.Angles(0.25 * tateia + 0.15 * math.sin(t * 1.7 + sx), sx * (varre - 1.1 * f), 0))
	end
	setAnim(m, m.cauda, CFrame.Angles(-0.1 * f + 0.05 * math.sin(t * 0.8 + c.ph), 0.12 * math.sin(c.passo * 0.7) * (1 - f), 0))
	local mastiga = tateia * math.max(0, math.sin(t * 5 + c.ph)) * 0.025
	return -0.07 * f + mastiga
end
-- ---------------------------------------------------------------- Nohu esculpido (macho e fêmea no mesmo arquivo)
rig.NOHU_M = {Casco = V(0.0183, -0.6003, -0.1841), Jardim = V(0.0246, 0.5899, -0.0446), Cortina = V(0.0024, -2.7957, -0.2764),
	Pescoco = V(-0.0008, -0.7334, 4.6395), Cabeca = V(0.0112, -0.9663, 6.7744), Mandibula = V(0.0026, -1.2891, 6.8985),
	NadFE = V(-2.8885, -1.71, 1.3939), NadFD = V(2.8818, -1.709, 1.401), NadTE = V(-2.2688, -1.0296, -2.9366), NadTD = V(2.2768, -1.0359, -2.9513)}
rig.NOHU_F = {FCasco = V(0.0024, 0.0007, -0.0767), FPescoco1 = V(0.0002, 0.0342, 0.7135), FPescoco2 = V(0.0008, 0.0597, 1.1835),
	FCabeca = V(-0.0005, 0.0707, 1.5252), FNadFE = V(-0.6745, -0.0706, 0.141), FNadFD = V(0.6664, -0.0731, 0.1564),
	FNadTE = V(-0.4437, -0.0428, -0.5709), FNadTD = V(0.4477, -0.0469, -0.577)}
function rig.makeNohuMacho(tpl)
	local m, idx = buildRig(tpl, rig.NOHU_M, "Casco", "Cabeca", "NohuMacho")
	m.Npiv, m.Hpiv, m.Jpiv = OFF(0, -0.62, 3.05), OFF(0, -1.0, 6.4), OFF(0, -1.28, 6.65)
	m.neck, m.head, m.jaw = idx.Pescoco, idx.Cabeca, idx.Mandibula
	m.locN = m.Npiv:Inverse() * m.base[m.neck]
	m.locH = m.Hpiv:Inverse() * m.base[m.head]
	m.locJ = m.Jpiv:Inverse() * m.base[m.jaw]
	m.nad = {}
	for _, d in ipairs({{"NadFE", -1, OFF(-2.1, -0.78, 1.9), true}, {"NadFD", 1, OFF(2.1, -0.78, 1.9), true},
			{"NadTE", -1, OFF(-1.85, -0.72, -2.3), false}, {"NadTD", 1, OFF(1.85, -0.72, -2.3), false}}) do
		animPart(m, idx[d[1]], d[3])
		m.nad[#m.nad + 1] = {idx[d[1]], d[2], d[4]}
	end
	m.cortina = idx.Cortina
	animPart(m, m.cortina, OFF(0, -0.45, 0))
	return m
end
function rig.makeNohuFemea(tpl)
	local m, idx = buildRig(tpl, rig.NOHU_F, "FCasco", "FCabeca", "NohuFemea")
	m.P0, m.P1, m.PH = OFF(0, 0.03, 0.52), OFF(0, 0.06, 0.98), OFF(0, 0.07, 1.44)
	m.n1, m.n2, m.head = idx.FPescoco1, idx.FPescoco2, idx.FCabeca
	m.loc1 = m.P0:Inverse() * m.base[m.n1]
	m.loc2 = m.P1:Inverse() * m.base[m.n2]
	m.locH = m.PH:Inverse() * m.base[m.head]
	m.nad = {}
	for _, d in ipairs({{"FNadFE", -1, OFF(-0.38, -0.03, 0.32), true}, {"FNadFD", 1, OFF(0.38, -0.03, 0.32), true},
			{"FNadTE", -1, OFF(-0.33, -0.03, -0.42), false}, {"FNadTD", 1, OFF(0.33, -0.03, -0.42), false}}) do
		animPart(m, idx[d[1]], d[3])
		m.nad[#m.nad + 1] = {idx[d[1]], d[2], d[4]}
	end
	return m
end
-- macho: remadas lentas, pescoço balançando, cabeça baixando para pastar; a cortina balança na água
function rig.animarNohuMacho(m, t, e)
	local w = t * 0.6 + e.ph
	for _, n in ipairs(m.nad) do
		local sx, frente = n[2], n[3]
		local f = frente and w or (w + 1.2)
		setAnim(m, n[1], CFrame.Angles(0, sx * math.sin(f) * 0.3, sx * math.cos(f) * (frente and 0.22 or 0.15)))
	end
	local sobe = e.subir or 0
	local pasta = math.max(0, math.sin(t * 0.25 + e.ph)) ^ 2 * (1 - sobe)
	local cfN = m.Npiv * CFrame.Angles(0.12 * pasta + 0.04 * math.sin(t * 0.4) - 0.3 * sobe, math.sin(t * 0.18 + e.ph) * 0.25 * (1 - 0.6 * sobe), 0)
	m.offs[m.neck] = cfN * m.locN
	local hcf = cfN * (m.Npiv:Inverse() * m.Hpiv) * CFrame.Angles(0.25 * pasta + 0.12 * sobe, math.sin(t * 0.3) * 0.15, 0)
	m.offs[m.head] = hcf * m.locH
	m.offs[m.jaw] = hcf * (m.Hpiv:Inverse() * m.Jpiv) * CFrame.Angles(pasta * math.max(0, math.sin(t * 2.4)) * 0.25, 0, 0) * m.locJ
	setAnim(m, m.cortina, CFrame.Angles(math.sin(t * 0.5 + e.ph) * 0.03, 0, math.sin(t * 0.37) * 0.03))
	m.cabeca = hcf * OFF(0, -0.3, 1.0)
end
-- fêmea: o pescoço de cobra ondula em S; no bote, estica para a frente; nadadeiras batem rápido
function rig.animarNohuFemea(m, t, e, dt)
	e.w = (e.w or 0) + dt * (e.estado == "caca" and 7 or 3.5)
	local w = e.w
	for _, n in ipairs(m.nad) do
		local sx, frente = n[2], n[3]
		local f = frente and w or (w + 1.5)
		setAnim(m, n[1], CFrame.Angles(0, sx * math.sin(f) * 0.45, sx * math.cos(f) * 0.3))
	end
	local caca = (e.estado == "caca") and 1 or 0
	local a1 = math.sin(t * 2.2 + e.ph) * 0.35 * (1 - caca * 0.7)
	local a2 = math.sin(t * 2.2 + e.ph - 1.3) * 0.5 * (1 - caca * 0.7)
	local c1 = m.P0 * CFrame.Angles(0.05 * math.sin(t * 1.3), a1, 0)
	m.offs[m.n1] = c1 * m.loc1
	local c2 = c1 * (m.P0:Inverse() * m.P1) * CFrame.Angles(0.05 * math.sin(t * 1.7), a2, 0)
	m.offs[m.n2] = c2 * m.loc2
	m.offs[m.head] = c2 * (m.P1:Inverse() * m.PH) * CFrame.Angles(0, -(a1 + a2) * 0.6, 0) * m.locH
end
-- ninguém atravessa o macho: casco (elipse) e pescoço, no plano
function rig.colideNohu(e, pos, r)
	if not e.cf then return pos end
	local p = e.cf:PointToObjectSpace(W(pos)) / S
	if p.Y > 1.2 or p.Y < -3.2 or math.abs(p.X) > 9 or math.abs(p.Z) > 12 then return pos end
	local dx, dz = p.X / (3.0 + r), (p.Z + 0.1) / (3.7 + r)
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1 and d > 1e-4 then p = V(dx / d * (3.0 + r), p.Y, dz / d * (3.7 + r) - 0.1) end
	local q = rig.sairCapsula(V(p.X, -0.8, p.Z), V(0, -0.8, 3.0), V(0, -0.8, 7.2), 0.85 + r)
	p = V(q.X, p.Y, q.Z)
	local w = e.cf:PointToWorldSpace(p * S) / S
	return V(w.X, pos.Y, w.Z)
end
-- ---------------------------------------------------------------- Mariposa-lança esculpida
rig.MARIPOSA_C = {Corpo = V(0, -0.0124, -0.0074), AsaE = V(-0.0948, 0.0111, -0.0013), AsaD = V(0.0946, 0.0111, -0.0013)}
function rig.makeMariposaMesh(tpl)
	local m, idx = buildRig(tpl, rig.MARIPOSA_C, "Corpo", "AsaE", "MariposaLanca")
	m.asas = {{idx.AsaE, -1}, {idx.AsaD, 1}}
	for _, a in ipairs(m.asas) do animPart(m, a[1], OFF(a[2] * 0.012, 0.012, 0.02)) end
	return m
end
-- voando, as asas batem rápido (mais ainda no ataque); pousada, ficam erguidas e juntas, tremendo
function rig.animarMariposa(m, e, t)
	for _, a in ipairs(m.asas) do
		local ang
		if e.modo == "pousada" then ang = 1.25 + 0.05 * math.sin(t * 3 + e.ph * 20)
		else ang = 0.25 + 0.95 * math.sin(t * ((e.modo == "ataque") and 38 or 24) + e.ph * 30) end
		setAnim(m, a[1], CFrame.Angles(0, 0, a[2] * ang))
	end
end
-- deita um modelo da loja na água pela própria geometria: a maior peça (a folha) fica com a normal para
-- cima, do lado das outras peças (flores); escala pela largura e apoia na linha d'água
function rig.deitarNaAgua(tpl, x, z, largura, pai)
	local m = tpl:Clone()
	local partes = {}
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then partes[#partes + 1] = d end end
	if #partes == 0 then m:Destroy() return nil end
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
	m:PivotTo(CFrame.new(p0) * CFrame.Angles(0, R(0, TAU), 0) * giro * CFrame.new(-p0) * m:GetPivot())
	if w > 0.01 then m:ScaleTo(m:GetScale() * (largura * S) / w) end
	local alvo = Vector3.new(x * S, 0.04 * S + math.min(folha.Size.X, folha.Size.Y, folha.Size.Z) / 2, z * S)
	m:PivotTo(m:GetPivot() + (alvo - folha.Position))
	for _, d in ipairs(partes) do d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false end
	m.Parent = pai
	return m
end
-- ---------------------------------------------------------------- Blundrith esculpido (segmentos que seguem a trilha da cabeça)
rig.BLU = {Z0 = 2.2, PASSO = 0.36, ALT = 0.42, ZH = 2.62, ZT = -2.6}
function rig.makeBlundrithMesh(tpl)
	local C = {Cabeca = V(-0.0012, 0.4042, 2.7783), Cauda = V(-0.0005, 0.5479, -2.8404), Sifao = V(0, 0.49, -3.47)}
	for i = 1, 14 do
		local nome = string.format("%02d", i)
		C["Seg" .. nome] = V(0, 0.436, rig.BLU.Z0 - (i - 1) * 0.36)
		C["Pernas" .. nome] = V(0, 0.23, rig.BLU.Z0 - (i - 1) * 0.36)
	end
	local m, idx = buildRig(tpl, C, "Cabeca", "Cauda", "Blundrith")
	-- peças em ordem da cabeça para a cauda: {índice, z do quadro, índice das pernas}
	m.pecas = {{idx.Cabeca, rig.BLU.ZH}}
	for i = 1, 14 do
		local nome = string.format("%02d", i)
		m.pecas[#m.pecas + 1] = {idx["Seg" .. nome], rig.BLU.Z0 - (i - 1) * 0.36, idx["Pernas" .. nome]}
	end
	m.pecas[#m.pecas + 1] = {idx.Cauda, rig.BLU.ZT}
	m.sifao = idx.Sifao
	for _, pc in ipairs(m.pecas) do
		pc.loc = OFF(0, 0, pc[2]):Inverse() * m.base[pc[1]]
		if pc[3] then pc.locP = OFF(0, 0, pc[2]):Inverse() * m.base[pc[3]] end
	end
	m.locS = OFF(0, rig.BLU.ALT + 0.05, -2.88):Inverse() * m.base[m.sifao]
	return m
end
-- ponto da trilha a uma distância s (m) atrás da cabeça (a trilha guarda um ponto a cada 0,12 m);
-- com "cab" (a posição atual da cabeça), o trecho entre ela e o último ponto guardado entra na conta,
-- e o corpo desliza contínuo em vez de pular de ponto em ponto
function rig.trilhaEm(tr, s, cab)
	if cab then
		local l0 = (cab - tr[1]).Magnitude
		if s <= l0 then return (l0 > 1e-4) and cab:Lerp(tr[1], s / l0) or cab end
		s = s - l0
	end
	local f = s / 0.12 + 1
	local i = math.floor(f)
	if i >= #tr then return tr[#tr] end
	if i < 1 then return tr[1] end
	return tr[i]:Lerp(tr[i + 1], f - i)
end
-- monta as peças ao longo da trilha; e.lift ergue o fim do corpo (respirar na floração)
function rig.poseBlundrith(e, t, anda)
	local m = e.m
	local n = #m.pecas
	local pts = {}
	local zh = m.pecas[1][2]
	local amt = e.andaAmt or 0
	for j, pc in ipairs(m.pecas) do
		local p = rig.trilhaEm(e.trilha, zh - pc[2], e.pos)
		local k = (j - (n - 7)) / 7
		if e.lift > 0 and k > 0 then p = p + V(0, e.lift * (k * k * (3 - 2 * k)), 0) end
		pts[j] = p
	end
	for j, pc in ipairs(m.pecas) do
		local a, b = pts[math.max(1, j - 1)], pts[math.min(n, j + 1)]
		local d = a - b
		if d.Magnitude < 1e-3 then d = V(math.sin(e.yaw), 0, math.cos(e.yaw)) end
		local cf = CFrame.lookAt(W(pts[j]), W(pts[j] + d)) * CFrame.Angles(0, math.pi, 0)   -- frente para +Z local
		-- ondulação: uma onda lateral suave corre da cabeça à cauda, e o corpo sobe e desce de leve
		local onda = e.passo * 0.35 - j * 0.45
		cf = cf * CFrame.new(math.sin(onda) * 0.05 * S * amt, math.sin(e.passo * 0.5 + j * 0.6) * 0.012 * S * amt, 0) * CFrame.Angles(0, math.cos(onda) * 0.06 * amt, math.sin(onda) * 0.03 * amt)
		m.offs[pc[1]] = cf * pc.loc
		if pc[3] then
			-- onda metacrônica: cada par de pernas um pouco atrás do anterior, com volta mais rápida que a ida
			local fase = e.passo - j * 0.55
			local sw = (math.sin(fase) + 0.25 * math.sin(2 * fase)) * 0.3 * amt
			m.offs[pc[3]] = cf * OFF(0, rig.BLU.ALT - 0.12, 0) * CFrame.Angles(sw, 0, 0) * OFF(0, -(rig.BLU.ALT - 0.12), 0) * pc.locP
		end
		if j == n then
			local ergue = math.clamp(e.lift / 1.5, 0, 1)
			m.offs[m.sifao] = cf * OFF(0, rig.BLU.ALT + 0.05, -0.28) * CFrame.Angles(ergue * math.pi / 2, 0, 0) * m.locS
			e.pontaCauda = pts[j]
		end
	end
	e.pts = pts
end
-- ---------------------------------------------------------------- grama e caules da loja, no chão de verdade
-- o tufo é medido depois de escalado: o chão (raio no terreno) sob o centro e os quatro cantos; em
-- encosta íngreme desiste, e no plano apoia no ponto mais baixo, afundando um pouco
function rig.gramaNoChao(tpl, x, z, altMin, altMax)
	local m = tpl:Clone()
	local _, sz = m:GetBoundingBox()
	if sz.Y < 0.01 then m:Destroy() return false end
	local alt = R(altMin or 0.35, altMax or 0.7)
	m:ScaleTo(m:GetScale() * math.min(alt * S / sz.Y, (0.6 + alt) * S / math.max(sz.X, sz.Z, 0.01)))
	m:PivotTo(CFrame.new(x * S, 0, z * S) * CFrame.Angles(0, R(0, TAU), 0))
	local cf, s2 = m:GetBoundingBox()
	local gmin, gmax = math.huge, -math.huge
	for _, q in ipairs({{0, 0}, {1, 1}, {-1, 1}, {1, -1}, {-1, -1}}) do
		local p = cf * Vector3.new(s2.X * 0.42 * q[1], 0, s2.Z * 0.42 * q[2])
		local g = chao(p.X / S, p.Z / S)
		gmin, gmax = math.min(gmin, g), math.max(gmax, g)
	end
	if gmax - gmin > 0.22 then m:Destroy() return false end
	m:PivotTo(m:GetPivot() + Vector3.new(0, (gmin - 0.05) * S - (cf.Position.Y - s2.Y / 2), 0))
	m.Parent = plantFolder
	return true
end
-- caule em pé na água rasa: o maior eixo na vertical, a base no leito e o topo acima da água
function rig.cauleNaAgua(tpl, x, z, g)
	local m = tpl:Clone()
	local _, sz = m:GetBoundingBox()
	local rot = CFrame.new()
	if sz.X > sz.Y * 1.5 and sz.X >= sz.Z then rot = CFrame.Angles(0, 0, math.rad(90)) elseif sz.Z > sz.Y * 1.5 then rot = CFrame.Angles(math.rad(90), 0, 0) end
	local maior = math.max(sz.X, sz.Y, sz.Z)
	if maior < 0.01 then m:Destroy() return end
	m:ScaleTo(m:GetScale() * (-g + R(0.9, 2.2)) * S / maior)
	m:PivotTo(CFrame.new(x * S, 0, z * S) * CFrame.Angles(R(-0.08, 0.08), R(0, TAU), R(-0.08, 0.08)) * rot)
	local cf, s2 = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + Vector3.new(0, (chao(x, z) - 0.15) * S - (cf.Position.Y - s2.Y / 2), 0))
	m.Parent = plantFolder
end
-- ---------------------------------------------------------------- Glorm esculpido
rig.GLORM_C = {
	Corpo = V(0.0032, 1.5301, 0.0663), Cabeca = V(-0.0002, 1.6136, 3.2670), Mandibula = V(0.0001, 1.0796, 3.2639),
	CoxaFE = V(-1.1813, 0.9629, 1.3324), CanelaFE = V(-1.3234, 0.4400, 1.4558), CoxaFD = V(1.1796, 0.9360, 1.3311), CanelaFD = V(1.3230, 0.4383, 1.4586),
	CoxaTE = V(-1.1414, 0.9310, -1.6051), CanelaTE = V(-1.2827, 0.4279, -1.5706), CoxaTD = V(1.1394, 0.9310, -1.6031), CanelaTD = V(1.2811, 0.4319, -1.5688),
	Cauda = V(-0.0014, 1.1016, -2.6485),
}
rig.GLORM_PATAS = {
	{"FE", OFF(-1.12, 1.25, 1.3), OFF(-1.3, 0.62, 1.42)}, {"FD", OFF(1.12, 1.25, 1.3), OFF(1.3, 0.62, 1.42)},
	{"TE", OFF(-1.08, 1.2, -1.55), OFF(-1.26, 0.6, -1.72)}, {"TD", OFF(1.08, 1.2, -1.55), OFF(1.26, 0.6, -1.72)},
}
function rig.makeGlormMesh(tpl)
	local m, idx = buildRig(tpl, rig.GLORM_C, "Corpo", "Cabeca", "Glorm")
	m.Hpiv, m.Jpiv = OFF(0, 1.5, 2.55), OFF(0, 1.32, 2.85)
	m.head, m.jaw = idx.Cabeca, idx.Mandibula
	m.locH = m.Hpiv:Inverse() * m.base[m.head]
	m.locJ = m.Jpiv:Inverse() * m.base[m.jaw]
	m.pernas = {}
	for _, pt in ipairs(rig.GLORM_PATAS) do
		local coxa, canela = idx["Coxa" .. pt[1]], idx["Canela" .. pt[1]]
		animPart(m, coxa, pt[2])
		m.pernas[#m.pernas + 1] = {coxa = coxa, canela = canela, S = pt[2], K = pt[3], locK = pt[3]:Inverse() * m.base[canela]}
	end
	m.tail = idx.Cauda
	animPart(m, m.tail, OFF(0, 1.15, -2.35))
	return m
end
-- passada pesada de hipopótamo (pares em diagonal); a cabeça: espreita, rasga carcaças ou ameaça
-- com o bico escancarado e dá o bote
function rig.animarGlorm(m, t, dt, e)
	local amp = clamp((e.vel or 0) / 1.2, 0, 1.4)
	m.step = (m.step or 0) + dt * (1.2 + 2.4 * amp) * ((e.vel or 0) > 0.05 and 1 or 0)
	for i, pn in ipairs(m.pernas) do
		local ph = (i == 1 or i == 4) and 0 or math.pi
		local sw = math.sin(m.step + ph) * 0.28 * math.min(1, amp)
		local dobra = math.max(0, math.cos(m.step + ph)) * 0.35 * math.min(1, amp)
		local cS = pn.S * CFrame.Angles(sw, 0, 0)
		m.offs[pn.coxa] = cS * m.anim[pn.coxa].loc
		m.offs[pn.canela] = cS * (pn.S:Inverse() * pn.K) * CFrame.Angles(-dobra, 0, 0) * pn.locK
	end
	setAnim(m, m.tail, CFrame.Angles(0, math.sin(m.step * 0.5 + t * 0.3) * 0.15, 0))
	local pitch, yaw, jaw, puxa = 0.05 + math.sin(t * 0.4 + e.ph) * 0.04, math.sin(t * 0.25 + e.ph) * 0.2, 0.02, 0
	if e.estado == "come" then
		-- o bico prende a carcaça, a cabeça puxa para trás e torce: força a abertura da armadura
		local c = t * 2.2 + e.ph
		pitch = 0.42 + math.sin(c) * 0.12
		yaw = math.sin(c * 0.5) * 0.25
		jaw = math.max(0, math.sin(c + 1.6)) * 0.45
		puxa = math.max(0, -math.sin(c)) * 0.15
	elseif e.estado == "ameaca" then
		pitch, yaw, jaw = -0.12, math.sin(t * 6) * 0.05, 0.62
	elseif e.estado == "ataca" then
		local k = clamp(e.atkT / 0.9, 0, 1)
		pitch, yaw, jaw = 0.1 - 0.15 * k, 0, (k > 0.35) and 0.6 or 0.02
	elseif e.estado == "esconde" then
		pitch, yaw = 0.18 + math.sin(t * 0.3 + e.ph) * 0.03, math.sin(t * 0.15 + e.ph) * 0.35
	end
	m.pitch = lerp(m.pitch or pitch, pitch, math.min(1, dt * 5))
	m.yawH = lerp(m.yawH or yaw, yaw, math.min(1, dt * 4))
	m.jawA = lerp(m.jawA or 0, jaw, math.min(1, dt * ((jaw < (m.jawA or 0)) and 14 or 6)))   -- fecha rápido, abre devagar
	local hcf = m.Hpiv * CFrame.new(0, 0, -puxa * S) * CFrame.Angles(m.pitch, m.yawH, 0)
	m.offs[m.head] = hcf * m.locH
	m.offs[m.jaw] = hcf * (m.Hpiv:Inverse() * m.Jpiv) * CFrame.Angles(m.jawA, 0, 0) * m.locJ
	m.boca = hcf * OFF(0, -0.15, 1.6)
	return math.abs(math.sin(m.step)) * 0.03 * math.min(1, amp)
end
-- anima o Tambor esculpido: passada com joelhos, balanço do corpo e o bote
function rig.animarTambor(tb, t)
	local m = tb.m
	local amp = clamp((tb.spdNow or 0) / 3.4, 0, 1)
	local andando = (tb.spdNow or 0) > 0.05
	for i, pn in ipairs(m.pernas) do
		local ph = (i == 1 or i == 4) and 0 or math.pi
		local sw = andando and math.sin(tb.step + ph) or 0
		local lift = andando and math.max(0, math.cos(tb.step + ph)) or 0
		local cS = pn.S * CFrame.Angles(sw * (0.25 + 0.3 * amp), 0, 0)
		m.offs[pn.coxa] = cS * m.anim[pn.coxa].loc
		m.offs[pn.canela] = cS * (pn.S:Inverse() * pn.K) * CFrame.Angles(lift * (0.35 + 0.6 * amp), 0, 0) * pn.locK
	end
	local p = (tb.atkT > 0) and (1 - tb.atkT / 0.6) or 0
	local lunge = (tb.atkT > 0) and math.sin(p * math.pi) or 0
	local olhar = (1 - lunge) * math.sin(t * 0.7 + tb.step * 0.3) * 0.18
	local hcf = m.Hpiv * CFrame.new(0, -lunge * 0.1 * S, lunge * 0.4 * S) * CFrame.Angles(lunge * 0.25, olhar, 0)
	m.offs[m.head] = hcf * m.anim[m.head].loc
	local jaw = 0.04 + 0.04 * math.sin(t * 2 + tb.step)
	if tb.atkT > 0 then jaw = math.sin(math.min(1, p * 1.7) * math.pi) * 0.75 end
	m.offs[m.jaw] = hcf * (m.Hpiv:Inverse() * m.Jpiv) * CFrame.Angles(jaw, 0, 0) * m.locJ
	local bob = andando and math.abs(math.sin(tb.step)) * 0.05 * amp or 0
	return bob, lunge * 0.12
end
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
							local perto = dx * dx + dz * dz < 120 * 120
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
							local perto = dx * dx + dz * dz < 110 * 110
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
		if tpl:GetAttribute("tipo") == "borboletas" then
			pcall(function()   -- borboletas do tamanho de pássaros; as asas são as peças dos lados, e batem por aqui
				local voos = {}
				for k = 1, 8 do
					local m = tpl:Clone()
					local cf0, sz = m:GetBoundingBox()
					local maior = math.max(sz.X, sz.Y, sz.Z)
					if maior > 0.01 then m:ScaleTo(m:GetScale() * (1.0 * S) / maior) end
					cf0, sz = m:GetBoundingBox()
					local eixoX = sz.X >= sz.Z
					local asasB = {}
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") then
							local loc = cf0:PointToObjectSpace(d.Position)
							local lado = eixoX and loc.X or loc.Z
							local meia = (eixoX and sz.X or sz.Z) / 2
							if math.abs(lado) > meia * 0.2 then asasB[#asasB + 1] = {d, (lado > 0) and 1 or -1, cf0:ToObjectSpace(d.CFrame)} end
						end
					end
					m.Parent = world
					voos[#voos + 1] = {m = m, cf0 = cf0, rel = cf0:ToObjectSpace(m:GetPivot()), asas = asasB, eixoX = eixoX, zc = R(-120, 120), r = R(8, 22), h = R(6, 14), ph = R(0, TAU), v = R(0.12, 0.25)}
				end
				RunService.Heartbeat:Connect(function()
					local tt0 = os.clock()
					for _, b in ipairs(voos) do
						local a = tt0 * b.v + b.ph
						local z = b.zc + math.sin(a * 0.6) * 25
						local p = V(cxAt(z) + math.cos(a) * b.r, b.h + math.sin(tt0 * 1.7 + b.ph) * 0.8, z + math.sin(a) * b.r * 0.4)
						local cf = CFrame.new(W(p)) * CFrame.Angles(0, -a, 0)
						b.m:PivotTo(cf * b.rel)
						local ang = 0.15 + 0.75 * math.sin(tt0 * 11 + b.ph * 5)
						for _, w in ipairs(b.asas) do
							local rot = b.eixoX and CFrame.Angles(0, 0, w[2] * ang) or CFrame.Angles(-w[2] * ang, 0, 0)
							w[1].CFrame = cf * rot * w[3]
						end
					end
				end)
			end)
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
				for k = 1, 160 do
					if n >= 60 then break end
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
				for k = 1, 120 do
					if n >= 45 then break end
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
				for k = 1, 36 do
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
		m:PivotTo(CFrame.new(x * S, topoY * S, z * S) * CFrame.Angles(0, R(0, TAU), 0) * rot * CFrame.Angles(math.pi, 0, 0))
		local cf, s2 = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() + Vector3.new(0, topoY * S - (cf.Position.Y + s2.Y / 2), 0))
		m.Parent = padFolder
		return m
	end
	pcall(function()
		local vit = porTipo.vitoria and porTipo.vitoria[1]
		local pend = {}
		for _, tp in ipairs({"raiz", "gavinha"}) do for _, t in ipairs(porTipo[tp] or {}) do pend[#pend + 1] = t end end
		local nPend = 0
		for n, c in ipairs(cells) do
			if vit and n % 9 == 2 and H(c.x, c.z) < -1.5 then   -- só em água funda: na beira a folha some no barranco e a flor fica de fora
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
			if #pend > 0 and nPend < 45 and rnd() < 0.05 and H(c.x, c.z) < -2.5 then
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
local pl = {pos = V(cxAt(-110), -1.6, -110), yaw = 0, vida = 100, fome = 85, ar = 100, calor = 70, mode = "agua", bite = 0, biteT = 0, poison = 0, hurtT = 0, anim = 0, dead = false}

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
task.spawn(function()
	local pg = player:WaitForChild("PlayerGui")
	local t0 = os.clock()
	while os.clock() - t0 < 15 do
		if pg:FindFirstChild("TouchGui") then joy.Visible = false return end
		task.wait(0.5)
	end
end)
-- botões de ação
local bBite = corner(button(hud, "Morder", UDim2.fromOffset(88, 88), UDim2.new(1, -104, 1, -150), Color3.fromRGB(180, 110, 50)), 44)
local bUp = corner(button(hud, "Subir", UDim2.fromOffset(64, 64), UDim2.new(1, -184, 1, -170)), 32)
local bDown = corner(button(hud, "Descer", UDim2.fromOffset(64, 64), UDim2.new(1, -184, 1, -96)), 32)
local bPhoto = corner(button(hud, "Foto", UDim2.fromOffset(64, 64), UDim2.new(1, -92, 1, -236)), 32)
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
	bCad.Text = "Caderno " .. n .. "/" .. #ESP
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
		player.CameraMinZoomDistance = DEFAULT_MIN
		player.CameraMaxZoomDistance = DEFAULT_MAX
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
	if okM and v then return v.X, -v.Z end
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
	local x, z = clamp(p.X, XMIN + 2, XMAX - 2), clamp(p.Z, ZMIN + 2, ZMAX - 2)
	local y = clamp(p.Y + (up - down) * 4.5 * dt, math.max(H(x, z), chao(x, z)) + 1.1, 45)
	obs.pos = V(x, y, z)
	local fy = y
	if math.abs(fy) < 0.25 then fy = (fy < 0) and -0.25 or 0.25 end   -- nunca exatamente na linha d'água
	foco.CFrame = CFrame.new(W(V(x, fy, z)))
end
local function runAtual()
	if pl.dead then return nil end
	local pp = (obs.on and obs.plSave) or pl.pos
	return {x = pp.X, y = pp.Y, z = pp.Z, yaw = pl.yaw, vida = pl.vida, fome = pl.fome, ar = pl.ar, calor = pl.calor, fase = fase, faseT = faseT, poison = pl.poison}
end
local function salvar(comPartida)
	if not remotes then return end
	local run = nil
	if comPartida then run = runAtual() end
	pcall(function() remotes.Salvar:FireServer({caderno = caderno, run = run}) end)
end
local function atualizarTitulo()
	if savedRun then
		bCont.Visible = true
		bCont.Position = UDim2.new(0.05, 0, 0.12, 250)
		bPlay.Position = UDim2.new(0.05, 0, 0.12, 314)
		bCad2.Position = UDim2.new(0.05, 230, 0.12, 314)
		bObs.Position = UDim2.new(0.05, 440, 0.12, 314)
		keysL.Position = UDim2.new(0.05, 0, 0.12, 380)
		if workspace:GetAttribute("TerrenoPronto") then bPlay.Text = "Novo jogo" end
	else
		bCont.Visible = false
		bPlay.Position = UDim2.new(0.05, 0, 0.12, 250)
		bCad2.Position = UDim2.new(0.05, 230, 0.12, 250)
		bObs.Position = UDim2.new(0.05, 440, 0.12, 250)
		keysL.Position = UDim2.new(0.05, 0, 0.12, 316)
		if workspace:GetAttribute("TerrenoPronto") then bPlay.Text = "Jogar" end
	end
end
local function startGame(continuar)
	obsSet(false)
	pl.pos = V(cxAt(-110), -1.6, -110)
	pl.yaw, pl.vida, pl.fome, pl.ar, pl.calor, pl.poison, pl.dead = 0, 100, 85, 100, 70, 0, false
	bloom, padCount = 0, 0
	for _, c in ipairs(cells) do c.cleared = 0 refreshCell(c) end
	setFase(1)
	local r = (continuar == true) and savedRun or nil
	if r then
		pl.pos = V(clamp(r.x or 0, XMIN + 3, XMAX - 3), r.y or -1.6, clamp(r.z or -110, ZMIN + 3, ZMAX - 3))
		pl.yaw = r.yaw or 0
		pl.vida, pl.fome, pl.ar, pl.calor, pl.poison = r.vida or 100, r.fome or 85, r.ar or 100, r.calor or 70, r.poison or 0
		if pl.vida < 10 then pl.vida = 10 end
		setFase(math.floor(r.fase or 1))
		faseT = r.faseT or 0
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
pNext.MouseButton1Click:Connect(function() setFase(fase + 1) pause(false) end)
pObs.MouseButton1Click:Connect(function() pause(false) obsSet(not obs.on) end)
pRestart.MouseButton1Click:Connect(function() startGame(false) end)
local function toTitle()
	if not pl.dead then
		savedRun = runAtual()
		salvar(true)
	end
	pauseO.Visible, deadO.Visible, hud.Visible = false, false, false
	titleO.Visible = true
	state = "titulo"
	atualizarTitulo()
end
pTitle.MouseButton1Click:Connect(toTitle)
dGo.MouseButton1Click:Connect(function() startGame(false) end)
dTitle.MouseButton1Click:Connect(toTitle)

-- ================================================================ foto
local RAIO = {glorm = 2.6, blundrith = 2, jacinto = 2.5, mariposa = 0.4, nohu = 3, urfa = 2, threll = 0.35, broad = 0.7, cupula = 1, gulmar = 1.1, tambor = 1.4, asa = 1.3, chul = 8, soberana = 5, lirio = 1.6}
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
local function headPos() return pl.pos + fwdVec() * 2.6 + V(0, 0.2, 0) end
local function eat(e)
	e.alive = false
	if e.sp == "gulmar" then e.respawn = 90 elseif e.sp == "cupula" then e.respawn = 60 else e.respawn = 30 end
	setVisible(e.m, false)
	pl.fome = math.min(100, pl.fome + e.food)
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
	play(sBite)
	local hp = headPos()
	local hit, hd = nil, 2.6
	for _, e in ipairs(ents) do
		if e.alive and not e.fixed and e.sp ~= "asa" and e.sp ~= "chul" and e.sp ~= "urfa" and e.sp ~= "nohu" and e.sp ~= "mariposa" and e.sp ~= "blundrith" and e.sp ~= "glorm" and e.m.visible then
			local d = (e.pos - hp).Magnitude
			local r = 1.8
			if e.sp == "tambor" then r = 3 elseif e.sp == "cupula" then r = 2.3 elseif e.sp == "gulmar" and e.kid then r = 1.5 elseif e.sp == "gulmar" then r = 2.2 end
			if d < r and d < hd then hd, hit = d, e end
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
	local sp = (pl.mode == "agua") and 6.2 * cold * weak or 1.3 * weak
	local f = fwdVec()
	local nx = clamp(pl.pos.X + f.X * mag * sp * dt, XMIN + 3, XMAX - 3)
	local nz = clamp(pl.pos.Z + f.Z * mag * sp * dt, ZMIN + 3, ZMAX - 3)
	if FASES[fase].id == "furacao" and pl.mode == "agua" and pl.pos.Y > -3 then nz = math.min(ZMAX - 3, nz + dt * 2.2) end
	local ny = pl.pos.Y
	do
		local q = sairObst(V(nx, pl.pos.Y - 0.35, nz), 0.9)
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
		ny = clamp(ny, g2 + 0.75, top)
		if cov and ny > -1.35 and up == 1 then once("bate", "O tapete de Lírios-Lança fecha a superfície. Procure uma fresta, ou rompa-o com uma mordida.", 5) end
	else
		ny = lerp(ny, math.max(chao(nx, nz) + 0.5, -0.3), math.min(1, dt * 6))
	end
	pl.pos = V(nx, ny, nz)
	-- medidores
	local breathing = (pl.mode == "terra") or (pl.pos.Y > -0.6)
	if breathing then
		if pl.ar < 60 and pl.ar + dt * 40 >= 60 then play(sSplash) end
		pl.ar = math.min(100, pl.ar + dt * 40)
	else
		pl.ar = math.max(0, pl.ar - dt * 100 / 55)
	end
	pl.fome = math.max(0, pl.fome - dt * 0.5)
	if pl.mode == "terra" then
		pl.calor = math.min(100, pl.calor + dt * 4)
		once("terra", "Em terra para se aquecer e digerir. Mas aqui ele só se arrasta pela lama.", 5)
	else
		pl.calor = math.max(0, pl.calor - dt * 0.75)
	end
	local dmg, why = 0, nil
	if pl.ar <= 0 then dmg = dmg + 7 why = "Afogou-se sob o tapete. Não seria a primeira vez que uma floração afogaria um viajante desavisado." end
	if pl.fome <= 0 then dmg = dmg + 1.5 why = why or "Morreu de fome. No calor de Kappa, o metabolismo acelerado exige comer com frequência." end
	if pl.poison > 0 then pl.poison = pl.poison - dt dmg = dmg + 2 why = why or "O veneno do túmulo verde foi mais forte." end
	if dmg > 0 then
		pl.vida = pl.vida - dmg * dt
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
	pose(rafael, cf)
	foco.CFrame = CFrame.new(W(pl.pos + V(0, 1.2, 0)))
	if state == "foto" then foco.CFrame = CFrame.new(W(headPos() + V(0, 0.7, 0))) end
end

-- o Glorm: esconde-se sob as raízes (das Soberanas e do tapete), ronda pelo leito, abre as carcaças
-- blindadas na floração (depois chegam a Gulmar e o Blundrith) e não tolera o Rafael por perto
function rig.atualizarGlorms(dt, t, flor)
	local camP = camera.CFrame.Position
	for _, e in ipairs(rig.glorms) do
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
		if e.estado == "ameaca" then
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
					pl.vida = pl.vida - 14
					pl.hurtT = 0.6
					once("glorm_ataque", "O Glorm investiu! Quase tão feroz quanto um hipopótamo: não chegue perto do esconderijo dele.", 6)
					if pl.vida <= 0 then die("Esmagado pelo bico de um Glorm. O maior dos carniceiros não divide o território.") end
				end
			end
			if e.atkT <= 0 then e.estado, e.t, e.cool = "ronda", 4, 6 end
		elseif dp < 6.5 and naAgua and e.cool <= 0 and state == "jogo" and not obs.on then
			e.estado, e.t = "ameaca", 1.4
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
		if alvo then
			local d = V(alvo.X - e.pos.X, 0, alvo.Z - e.pos.Z)
			if d.Magnitude > 0.6 then
				local ya = math.atan2(d.X, d.Z)
				e.yaw = e.yaw + ((((ya - e.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * ((vel > 2) and 3 or 0.9))
				local nx, nz = e.pos.X + math.sin(e.yaw) * vel * dt, e.pos.Z + math.cos(e.yaw) * vel * dt
				if H(nx, nz) < -1.8 then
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
		e.pos = rig.contornaChul(e.pos, 2)
		e.pos = V(e.pos.X, lerp(e.pos.Y, chaoPes(e.pos.X, e.pos.Z, e.yaw, 1.2, 1.4) - 0.05, math.min(1, dt * 3)), e.pos.Z)
		local vis = (W(e.pos) - camP).Magnitude < 90 * S
		setVisible(e.m, vis)
		if vis then
			local bob = 0
			if e.m.mesh then bob = rig.animarGlorm(e.m, t, dt, e) end
			local balanco = (e.estado == "come") and math.sin(t * 2.2 + e.ph) * 0.03 or 0
			pose(e.m, CFrame.new(W(e.pos + V(0, bob, 0))) * CFrame.Angles(0, e.yaw, 0) * CFrame.Angles(0.04 + balanco, 0, 0))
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
-- ================================================================ IA das criaturas
local function updateCreatures(dt, t)
	local F = FASES[fase].id
	local flor = F == "floracao"
	for si, sc in ipairs(schools) do
		local hidden = flor and si > 2
		local toT = sc.tgt - sc.c
		if toT.Magnitude < 3 then sc.tgt = waterPoint() end
		local v = Vector3.new()
		if toT.Magnitude > 0.01 then v = toT.Unit * sc.speed end
		local perto = (sc.c - pl.pos).Magnitude < 7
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
		sc.c = V(cx, clamp(c.Y, gh + 0.6, -0.6), c.Z)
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
			local spd = flor and 0.8 or 3.2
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
				b.pos = rig.contornaChul(b.pos, 0.6)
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
			c.pos = V(nx, chao(nx, nz) + 0.02, nz)
			local desce = 0
			if c.m.mesh and c.m.visible and (W(c.pos) - camera.CFrame.Position).Magnitude < 70 * S then desce = rig.animarCupula(c.m, t, c, dt) end
			pose(c.m, CFrame.new(W(c.pos + V(0, desce, 0))) * CFrame.Angles(0, c.yaw, 0))
		end
	end
	for _, cc in ipairs(carcasses) do
		setVisible(cc.m, flor and faseT > 25)
		pose(cc.m, cc.cf)
	end
	for _, gm in ipairs(gulmars) do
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
				local fundo = V(gm.home.X, H(gm.home.X, gm.home.Z) + 0.6, gm.home.Z)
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
				for i, k in ipairs(gm.kids) do
					k.pos = V(gm.home.X + 2 + math.cos(i * 2.1) * 1.3, 0.12, gm.home.Z + math.sin(i * 2.1) * 1.3)
				end
			else
				gm.state = "topo"
				gm.modo = "boia"
				local a = t * 0.05 + gm.home.Z
				gm.pos = gm.pos:Lerp(V(gm.home.X + math.cos(a) * 5, 0.05, gm.home.Z + math.sin(a) * 5), math.min(1, dt * 0.5))
				for i, k in ipairs(gm.kids) do
					k.pos = k.pos:Lerp(V(gm.pos.X + math.cos(t * 0.3 + i * 2) * 2, 0.04, gm.pos.Z + math.sin(t * 0.3 + i * 2) * 2), math.min(1, dt * 2))
				end
			end
			rig.animarGulmar(gm.m, t, gm.modo or "boia", 0)
			-- quando a Chulnogroth passa, a Gulmar nada para o lado (desvio guardado) e depois volta devagar
			gm.fuga = gm.fuga or V(0, 0, 0)
			local pd = rig.contornaChul(gm.pos + gm.fuga, 0.8)
			gm.fuga = V(pd.X - gm.pos.X, 0, pd.Z - gm.pos.Z) * (1 - math.min(1, dt * 0.25))
			pose(gm.m, CFrame.new(W(gm.pos + gm.fuga)) * CFrame.Angles(0, gm.yaw + math.sin(t * 0.2) * 0.3, 0) * CFrame.Angles(tilt, 0, 0))
			for i, k in ipairs(gm.kids) do
				if k.alive then
					rig.animarGulmar(k.m, t * 1.3, flor and "boia" or "nado", i * 1.7)
					local kf = rig.contornaChul(k.pos + (gm.fuga or V(0, 0, 0)), 0.35)
					pose(k.m, CFrame.new(W(kf)) * CFrame.Angles(0, gm.yaw + math.sin(t * 0.4 + i) * 0.5, 0))
				end
			end
			if (gm.pos - pl.pos).Magnitude < 12 then once("gulmar", "Uma Gulmar. As toxinas da água a protegem dos predadores. Da maioria deles.", 5) end
		end
	end
	for _, tb in ipairs(tambores) do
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
		elseif plLand and dp < 22 and state == "jogo" then
			tgt, spd = pl.pos, 3.4
			once("tambor", "Tambor-mordedoras. Uma sozinha raramente enfrentaria Rafael. Em bando, e em terra, elas levam vantagem.", 6)
		elseif (tb.pos - tb.tgt).Magnitude < 1.5 then
			tb.tgt = tb.home + V(R(-12, 12), 0, R(-12, 12))
		end
		local dir = tgt - tb.pos
		dir = V(dir.X, 0, dir.Z)
		tb.spdNow = 0
		if dir.Magnitude > 1.6 and tb.atkT <= 0 then
			dir = dir.Unit
			local nx, nz = tb.pos.X + dir.X * spd * dt, tb.pos.Z + dir.Z * spd * dt
			if H(nx, nz) > -1.2 then tb.pos = V(nx, tb.pos.Y, nz) tb.spdNow = spd end
			local want = math.atan2(dir.X, dir.Z)
			local diff = (want - tb.yaw + math.pi) % TAU - math.pi
			tb.yaw = tb.yaw + clamp(diff, -3 * dt, 3 * dt)
			tb.step = tb.step + dt * spd * 2.2
		elseif dir.Magnitude > 0.01 and tgt == pl.pos then
			local want = math.atan2(dir.X, dir.Z)
			local diff = (want - tb.yaw + math.pi) % TAU - math.pi
			tb.yaw = tb.yaw + clamp(diff, -3 * dt, 3 * dt)
		end
		-- o bote: o corpo avança, o pescoço estica e a mandíbula fecha no meio do movimento
		tb.atkT = math.max(0, tb.atkT - dt)
		if plLand and dp < 3.4 and tb.cool <= 0 and tb.flee <= 0 and state == "jogo" then
			tb.cool, tb.atkT, tb.golpe = 1.4, 0.6, true
		end
		if tb.golpe and tb.atkT > 0 and tb.atkT < 0.3 then
			tb.golpe = false
			if plLand and dp < 4 and state == "jogo" then
				pl.vida = pl.vida - 7
				pl.hurtT = 0.5
				if pl.vida <= 0 then die("Cercado em terra pelo bando de Tambor-mordedoras.") end
			end
		end
		tb.pos = sairObst(tb.pos, 0.8)
		tb.pos = V(tb.pos.X, chaoPes(tb.pos.X, tb.pos.Z, tb.yaw or 0, 0.62, 0.62) - 0.03, tb.pos.Z)
		local bob, pitch = 0, 0
		if tb.m.mesh then
			bob, pitch = rig.animarTambor(tb, t)
		else
			for i, l in ipairs(tb.m.legs) do
				local ph = (i == 1 or i == 4) and 0 or math.pi
				setAnim(tb.m, l, CFrame.Angles(math.sin(tb.step + ph) * 0.4, 0, 0))
			end
		end
		pose(tb.m, CFrame.new(W(tb.pos + V(0, bob, 0))) * CFrame.Angles(0, tb.yaw, 0) * CFrame.Angles(pitch, 0, 0))
	end
	local storm = F == "furacao"
	for _, a in ipairs(asas) do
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
	chul.z = chul.z + chul.dir * dt * 0.9
	if chul.z > 130 then chul.dir = -1 end
	if chul.z < -130 then chul.dir = 1 end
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
		local tz = 95 + math.sin(G.ph) * 24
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
		if d.Magnitude > 0.05 then np = e.pos + d.Unit * math.min(d.Magnitude, e.spd * dt) end
		np = sairObst(np, 1.0 * e.esc)
		np = rig.contornaChul(np, 1.5 * e.esc)
		local h = H(np.X, np.Z)
		local y
		if h < -1.7 * e.esc then
			e.modo = "nada"
			y = math.max(h, 0.35 - 2.4 * e.esc)   -- boiando: o topo da carapaça (pulmões) fica fora d'água
		else
			y = chaoPes(np.X, np.Z, e.yaw, 0.86 * e.esc, 1.0 * e.esc)
			if dueloAtivo then e.modo = "duelo"
			elseif e.spd > 0.15 then e.modo = "anda"
			else e.modo = "pasta" end
		end
		e.pos = V(np.X, lerp(e.pos.Y, y, math.min(1, dt * 3)), np.Z)
		e.step = e.step + dt * (e.modo == "nada" and 2.2 or e.spd * 2.2 / math.max(0.45, e.esc))
		local yawAlvo = e.yaw
		if dueloAtivo then yawAlvo = (k == 3) and 0 or math.pi
		elseif e.spd > 0.15 and d.Magnitude > 0.05 then yawAlvo = math.atan2(d.X, d.Z) end
		e.yaw = e.yaw + ((((yawAlvo - e.yaw + math.pi) % TAU) - math.pi)) * math.min(1, dt * 2)
		e.roll = lerp(e.roll, dueloAtivo and ((k == 3) and 0.22 or -0.22) * lunge or 0, math.min(1, dt * 8))
		local vis = (W(e.pos) - camPos).Magnitude < 140 * S
		setVisible(e.m, vis)
		if vis then
			if e.m.mesh and (W(e.pos) - camPos).Magnitude < 70 * S then rig.animarUrfa(e.m, t, e) end
			local inc = 0
			if e.modo ~= "nada" then
				local fw = V(math.sin(e.yaw), 0, math.cos(e.yaw))
				inc = -(H(e.pos.X + fw.X, e.pos.Z + fw.Z) - H(e.pos.X - fw.X, e.pos.Z - fw.Z)) / 2.5
			end
			pose(e.m, CFrame.new(W(e.pos)) * CFrame.Angles(0, e.yaw, 0) * CFrame.Angles(clamp(inc, -0.35, 0.35), 0, e.roll))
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
	for _, jac in ipairs(jacintos) do
		if jac.colonia then
			jac.cool = jac.cool - dt
			jac.ataque = math.max(0, jac.ataque - dt)
			local dxp, dzp = pl.pos.X - jac.x, pl.pos.Z - jac.z
			if dxp * dxp + dzp * dzp < 3.5 * 3.5 and pl.pos.Y > -2 then jac.ataque, jac.alvo = 8, "rafael" end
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
					e.modo = "ataque"
					local cen = (jac.alvo == "chul" and hp and V(hp.X, math.max(hp.Y, 0.7), hp.Z)) or (pl.pos + V(0, 0.7, 0))
					local a = t * 4 + e.ph * 6.3
					alvo, vel = cen + V(math.cos(a) * 1.3, math.sin(t * 3 + e.ph * 9) * 0.6, math.sin(a) * 1.3), 7
					if jac.alvo == "rafael" and (e.pos - cen).Magnitude < 2.2 then picadas = picadas + 1 end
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
	if picadas > 0 and state == "jogo" and not obs.on then
		pl.vida = pl.vida - math.min(4, picadas * 0.8) * dt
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
				local z = clamp(e.pos.Z + R(-40, 40), ZMIN + 10, ZMAX - 10)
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
				e.pos = V(nx, lerp(e.pos.Y, chao(nx, nz), math.min(1, dt * 4)), nz)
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
	rain.Rate = 900 * rainK
	rainPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 60, 0))
	if storm then rain.Acceleration = Vector3.new(40, 0, 0) else rain.Acceleration = Vector3.new() end
	lightning = math.max(0, lightning - dt * 3)
	if storm and rnd() < dt * 0.25 then lightning = 1 end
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
	Lighting.Brightness = storm and 0.8 or 1.6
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
	if state ~= "pausa" and state ~= "caderno" then
		updateCreatures(dt, tt)
		updateWorld(dt, tt)
	end
	if state == "titulo" or (state == "caderno" and prevState == "titulo") then
		-- tela inicial: a câmera passeia pelo rio
		camera.CameraType = Enum.CameraType.Scriptable
		local a = tt * 0.05
		local c = V(cxAt(-40), -1, -40)
		camera.CFrame = CFrame.lookAt(W(c + V(math.sin(a) * 30, 8, math.cos(a) * 30)), W(c))
		pose(rafael, CFrame.new(W(pl.pos)) * CFrame.Angles(0, pl.yaw, 0))
	end
	if toastT > 0 then
		toastT = toastT - dt
		if toastT <= 0 then toastL.TextTransparency = 1 toastL.TextStrokeTransparency = 1 end
	end
	if flash.BackgroundTransparency < 1 then flash.BackgroundTransparency = math.min(1, flash.BackgroundTransparency + dt * 2) end
	if state == "jogo" then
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
