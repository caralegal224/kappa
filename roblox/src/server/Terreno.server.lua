-- Kappa — Saga de Rafael (Roblox)
-- Servidor: monta o terreno da Bacia do Merbos (lama, solo negro e água de verdade),
-- o céu nublado, e desliga o personagem padrão (o jogador controla o Rafael).

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")

-- As configurações do jogador (sem personagem padrão, controles por script) vão
-- no próprio arquivo do jogo (tools/build.py). Aqui só tentamos reforçar, sem quebrar.
pcall(function() Players.CharacterAutoLoads = false end)

-- ---------------------------------------------------------------- geografia (igual ao cliente)
local S = 3 -- studs por metro
local function hash(x, z)
	local v = math.sin(x * 127.1 + z * 311.7) * 43758.5453
	return v - math.floor(v)
end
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

local function gerar()
-- ---------------------------------------------------------------- terreno
local terrain = workspace.Terrain
terrain:Clear()
local VX0, VX1 = -780, 780      -- ±260 m (o mapa cresceu: planícies, paredões e o mar)
local VZ0, VZ1 = -1656, 1740    -- de -552 m (rio acima, a garganta) a +580 m (o mar)
local VY0, NY = -28, 11
local NZ = (VZ1 - VZ0) / 4
local CHUNK = 25

for cx0 = VX0, VX1 - 4, CHUNK * 4 do
	local nx = math.min(CHUNK, (VX1 - cx0) / 4)
	local mats, occs = {}, {}
	for i = 1, nx do
		mats[i], occs[i] = {}, {}
		for j = 1, NY do
			mats[i][j], occs[i][j] = {}, {}
		end
		local xm = (cx0 + (i - 0.5) * 4) / S
		for k = 1, NZ do
			local zm = (VZ0 + (k - 0.5) * 4) / S
			local h = H(xm, zm) * S
			for j = 1, NY do
				local y0 = VY0 + (j - 1) * 4
				local y1 = y0 + 4
				local occ = math.clamp((h - y0) / 4, 0, 1)
				local mat, o = Enum.Material.Air, 0
				local ground = Enum.Material.Mud
				if h > 0.6 * S then
					-- (sem o material Grass: a grama automática dele ficava enorme e pesava demais no celular)
					ground = Enum.Material.LeafyGrass
				elseif h > -0.2 * S then ground = Enum.Material.Ground end
				if zm > Z_MAR - 15 and h > -1.6 * S and h < 1.2 * S then ground = Enum.Material.Sand end   -- a praia do estuário
				if math.abs(xm) > 228 or zm < -520 then ground = Enum.Material.Slate end                  -- o pé dos paredões
				if y1 <= 0 then
					-- voxel totalmente submerso: sem frestas de ar entre o leito e a água
					if occ >= 0.5 then mat, o = ground, 1 else mat, o = Enum.Material.Water, 1 end
					if occ > 0 and occ < 0.5 then mat, o = Enum.Material.Water, 1 end
				elseif occ > 0 then
					mat, o = ground, occ
				end
				mats[i][j][k] = mat
				occs[i][j][k] = o
			end
		end
	end
	local region = Region3.new(Vector3.new(cx0, VY0, VZ0), Vector3.new(cx0 + nx * 4, VY0 + NY * 4, VZ1))
	terrain:WriteVoxels(region, 4, mats, occs)
	workspace:SetAttribute("TerrenoProgresso", (cx0 - VX0) / (VX1 - VX0))
	task.wait()
end

terrain.WaterColor = Color3.fromRGB(58, 84, 66)
terrain.WaterTransparency = 0.35
terrain.WaterReflectance = 0.25
terrain.WaterWaveSize = 0.08
terrain.WaterWaveSpeed = 6
terrain.Decoration = false   -- a grama automática do terreno: gigante e pesada no celular
terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(58, 52, 36))
terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(34, 30, 22))
terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(52, 74, 34))

-- ---------------------------------------------------------------- céu de Kappa: nublado, úmido, quente
Lighting.ClockTime = 13.5
Lighting.Brightness = 1.6
Lighting.Ambient = Color3.fromRGB(70, 78, 64)
Lighting.OutdoorAmbient = Color3.fromRGB(120, 130, 110)
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.4
local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
atm.Density = 0.42
atm.Offset = 0.1
atm.Color = Color3.fromRGB(170, 180, 160)
atm.Decay = Color3.fromRGB(90, 100, 80)
atm.Glare = 0
atm.Haze = 2.2
atm.Parent = Lighting
local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
clouds.Cover = 0.88
clouds.Density = 0.7
clouds.Color = Color3.fromRGB(170, 175, 165)
clouds.Parent = terrain

-- vulcões de Vosum no horizonte
local function cone(pos, r, h, color)
	for k = 0, 5 do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.Material = Enum.Material.Basalt
		p.Color = color
		local f = 1 - k / 6
		p.Shape = Enum.PartType.Cylinder
		p.CFrame = CFrame.new(pos + Vector3.new(0, k * h / 6, 0)) * CFrame.Angles(0, 0, math.rad(90))
		p.Size = Vector3.new(h / 6, r * 2 * f, r * 2 * f)
		p.Parent = workspace
	end
end
cone(Vector3.new(-900, -10, -2900), 260, 320, Color3.fromRGB(60, 58, 58))   -- rio acima, além dos paredões
cone(Vector3.new(800, -10, -2600), 170, 200, Color3.fromRGB(72, 68, 67))

-- paredões de pedra: nas duas laterais e rio acima (com a garganta por onde o rio chega); o mapa acaba
-- num lugar de verdade, não numa parede invisível
local pedras = Instance.new("Folder")
pedras.Name = "Paredoes"
pedras.Parent = workspace
local rng = Random.new(77)
local function bloco(cx, cz, larg, alt, prof, giro)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CastShadow = true, true, false
	p.Material = (rng:NextNumber() < 0.5) and Enum.Material.Slate or Enum.Material.Basalt
	local c = rng:NextInteger(58, 84)
	p.Color = Color3.fromRGB(c, c - 4, c - 10)
	p.Size = Vector3.new(larg, alt, prof) * S
	local base = H(cx, cz) - 2
	p.CFrame = CFrame.new(cx * S, (base + alt / 2) * S, cz * S) * CFrame.Angles(rng:NextNumber(-0.08, 0.08), giro, rng:NextNumber(-0.1, 0.1))
	p.Parent = pedras
	-- um degrau mais baixo na frente, para o paredão não ser uma caixa lisa
	local q = p:Clone()
	q.Size = Vector3.new(larg * 0.7, alt * rng:NextNumber(0.35, 0.6), prof * 0.8) * S
	q.CFrame = p.CFrame * CFrame.new(0, -(alt - q.Size.Y / S) / 2 * S, -prof * 0.35 * S) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0)
	q.Parent = pedras
end
for z = -548, 520, 15 do
	local alt = (z > 440) and math.max(8, 40 - (z - 440) * 0.4) or rng:NextNumber(28, 52)
	bloco(-262 + rng:NextNumber(-3, 3), z + rng:NextNumber(-3, 3), 22, alt, 20, rng:NextNumber(-0.3, 0.3))
	bloco(262 + rng:NextNumber(-3, 3), z + rng:NextNumber(-3, 3), 22, alt * rng:NextNumber(0.8, 1.1), 20, rng:NextNumber(-0.3, 0.3))
end
local cg = 60 * math.sin(-552 / 130) + 18 * math.sin(-552 / 47 + 1)   -- o centro do rio na garganta
for x = -262, 262, 15 do
	local naGarganta = math.abs(x - cg) < 26
	bloco(x + rng:NextNumber(-3, 3), -560 + rng:NextNumber(-3, 3), 20, naGarganta and rng:NextNumber(10, 16) or rng:NextNumber(32, 56), 22, rng:NextNumber(-0.3, 0.3))
end
-- o mar aberto até o horizonte, além do fim do terreno
local mar = Instance.new("Part")
mar.Anchored, mar.CanCollide, mar.CastShadow = true, false, false
mar.Material = Enum.Material.SmoothPlastic
mar.Color = Color3.fromRGB(52, 86, 82)
mar.Transparency = 0.15
mar.Size = Vector3.new(4000, 1, 3000)
mar.CFrame = CFrame.new(0, -0.6, 1740 + 1500)
mar.Name = "MarAberto"
mar.Parent = workspace

end

local ok, err = pcall(gerar)
if not ok then
	warn("Kappa: erro ao gerar o terreno: " .. tostring(err))
	workspace:SetAttribute("TerrenoErro", tostring(err))
end
workspace:SetAttribute("TerrenoPronto", true)

-- ---------------------------------------------------------------- modelos da Creator Store
-- Carregados pelo ID (o dono do jogo precisa tê-los "obtido" na loja).
-- Por segurança, só fica o que é visual: scripts, sons e qualquer outra coisa são apagados
-- antes de o modelo entrar no jogo.
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MODELOS = {
	{id = 13261235137, tipo = "taboa"},
	{id = 108910389501197, tipo = "taboa"},
	{id = 2579936254, tipo = "junco"},
	{id = 13503798787, tipo = "folha"},
	-- rochas próprias, esculpidas e fechadas (modelos/gerar_rochas.py): as da loja tinham faces faltando
	-- e ficavam "metade invisíveis". Cada uma das cinco peças vira uma variação.
	{id = 129510537494174, tipo = "rocha", separar = true},
	-- modelos próprios, gerados por modelos/gerar_*.py e enviados pela API Open Cloud
	{id = 98794674328284, tipo = "rafael"},
	{id = 136181930550215, tipo = "tambor"},
	{id = 91389887040236, tipo = "gulmar"},
	{id = 75665298984427, tipo = "chul"},
	{id = 79052198141408, tipo = "threll"},
	{id = 111340987548839, tipo = "broad"},
	{id = 96601893167552, tipo = "urfa"},
	{id = 119377688034246, tipo = "asa"},
	{id = 112289694610841, tipo = "cupula"},
	{id = 83606086239502, tipo = "soberana"},
	{id = 105306358637029, tipo = "nohu"},
	{id = 89371863232933, tipo = "jacinto"},
	{id = 121795574959430, tipo = "mariposa"},
	{id = 108916333070025, tipo = "blundrith"},
	{id = 129559429487596, tipo = "glorm"},
	{id = 138380309383460, tipo = "lagarta"},
	{id = 108603905233436, tipo = "capim"}, -- tufos de capim leves (modelos/gerar_capim.py), espalhados pela planície
	{id = 111001297746679, tipo = "monarca"}, -- as monarcas da Grande Revoada (modelos/gerar_monarcas.py)
	{id = 133758280010516, tipo = "carcaca"}, -- três carcaças esculpidas (modelos/gerar_carcacas.py)
	{id = 15524357856, tipo = "lirio_loja"}, -- "Lily" (Creator Store), flutuando perto das margens
	{id = 14557012510, tipo = "grama_alta"}, -- "Tall grass" (Creator Store): capim alto, junto com o 3118703356
	{id = 102430142649143, tipo = "cipo"}, -- "Vines" (Creator Store): cipós pendentes nas raízes e no labirinto
	{id = 449666652, tipo = "grama"}, -- "short grass" (Creator Store), nas margens
	{id = 3118703356, tipo = "grama_alta"}, -- "tall grass / plant" (Creator Store): capim alto na beira d'água
	{id = 290276836, tipo = "caule"}, -- "Stem" (Creator Store): caules saindo da água rasa nas margens
	{id = 76112552450314, tipo = "borboleta"}, -- Chelonoriptera esculpidas (modelos/gerar_borboleta.py): três espécies
	{id = 1789103495, tipo = "vitoria"}, -- vitória-régia (Creator Store) em parte do tapete
	{id = 9069605580, tipo = "raiz"}, -- raízes que pendem sob o tapete e as Soberanas
	{id = 16078553656, tipo = "gavinha"}, -- gavinhas, idem
	{id = 5044238410, tipo = "folha_leve"}, -- vitória-régia leve (Creator Store) para o tapete da floração
	{id = 76653766252271, tipo = "lenhosa"}, -- taboa lenhosa esculpida (modelos/gerar_lenhosos.py)
	{id = 89396921738693, tipo = "lenhosa"}, -- junco lenhoso esculpido
	{id = 3256343670, tipo = "arvore", arvores = true}, -- "Realistic Trees": juncos e taboas lenhosos (mais leve que o pacote 13913287259)
}
local VISUAL = {"BasePart", "Model", "Folder", "SurfaceAppearance", "Decal", "Texture", "SpecialMesh", "Attachment", "WeldConstraint", "Weld", "MaterialVariant"}
local function visual(o)
	for _, c in ipairs(VISUAL) do if o:IsA(c) then return true end end
	return false
end
local pasta = Instance.new("Folder")
pasta.Name = "ModelosKappa"
local erros = {}
for _, info in ipairs(MODELOS) do
	local ok, res = pcall(function() return InsertService:LoadAsset(info.id) end)
	if ok and res then
		local removidos = 0
		for _, d in ipairs(res:GetDescendants()) do
			if not visual(d) then d:Destroy() removidos = removidos + 1 end
		end
		for _, d in ipairs(res:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
			end
		end
		if info.arvores then
			-- desce pelos contêineres de um filho só; cada filho (modelo ou peça) vira uma árvore
			local raiz = res
			while true do
				local filhos = raiz:GetChildren()
				if #filhos == 1 and (filhos[1]:IsA("Model") or filhos[1]:IsA("Folder")) then raiz = filhos[1] else break end
			end
			local n = 0
			for _, c in ipairs(raiz:GetChildren()) do
				if n >= 24 then break end
				if c:IsA("Model") or c:IsA("BasePart") or c:IsA("Folder") then
					local temParte = c:IsA("BasePart") or c:FindFirstChildWhichIsA("BasePart", true) ~= nil
					if temParte then
						n = n + 1
						local m = Instance.new("Model")
						m.Name = info.tipo .. "_" .. n
						local copia = c:Clone()
						copia.Parent = m
						m:SetAttribute("tipo", info.tipo)
						m.Parent = pasta
					end
				end
			end
			workspace:SetAttribute("ArvoresVariantes", n)
		elseif info.separar then
			-- cada filho do pacote (um modelo inteiro ou uma peça solta) vira uma variação: uma rocha
			-- feita de várias peças continua inteira (separar peça por peça deixava rochas "cortadas").
			-- Peças finas demais (placas, decalques) ficam de fora.
			local raiz = res
			while true do
				local filhos = raiz:GetChildren()
				if #filhos == 1 and (filhos[1]:IsA("Model") or filhos[1]:IsA("Folder")) then raiz = filhos[1] else break end
			end
			local n = 0
			for _, c in ipairs(raiz:GetChildren()) do
				local partes = {}
				if c:IsA("BasePart") then partes = {c} else for _, d in ipairs(c:GetDescendants()) do if d:IsA("BasePart") then partes[#partes + 1] = d end end end
				local ok2 = #partes > 0
				for _, p in ipairs(partes) do
					local sz = p.Size
					if math.min(sz.X, sz.Y, sz.Z) < 0.12 * math.max(sz.X, sz.Y, sz.Z) then ok2 = false end
				end
				if ok2 then
					n = n + 1
					local m = Instance.new("Model")
					m.Name = info.tipo .. "_" .. info.id .. "_" .. n
					c:Clone().Parent = m
					m:SetAttribute("tipo", info.tipo)
					m.Parent = pasta
				end
			end
		else
			res.Name = info.tipo .. "_" .. info.id
			res:SetAttribute("tipo", info.tipo)
			res:SetAttribute("removidos", removidos)
			res.Parent = pasta
		end
	else
		erros[#erros + 1] = info.id .. ": " .. tostring(res)
	end
end
pasta.Parent = ReplicatedStorage
if #erros > 0 then workspace:SetAttribute("ModelosErro", table.concat(erros, " | ")) end
workspace:SetAttribute("ModelosProntos", true)

-- ---------------------------------------------------------------- salvamento automático
-- Guarda o caderno e a partida em andamento de cada jogador (DataStore do Roblox).
-- O cliente manda o estado de tempos em tempos; o servidor grava no máximo a cada 30 s,
-- e sempre que o jogador sai ou o servidor fecha.
local DataStoreService = game:GetService("DataStoreService")
local store = nil
pcall(function() store = DataStoreService:GetDataStore("KappaSave_v1") end)
local remotes = Instance.new("Folder")
remotes.Name = "KappaRemotes"
local rfLoad = Instance.new("RemoteFunction")
rfLoad.Name = "Carregar"
rfLoad.Parent = remotes
local reSave = Instance.new("RemoteEvent")
reSave.Name = "Salvar"
reSave.Parent = remotes
remotes.Parent = ReplicatedStorage

local cache, sujo, ultimaGravacao = {}, {}, {}
local function chave(plr) return "jogador_" .. plr.UserId end
local function gravar(plr)
	if not store or not sujo[plr] or cache[plr] == nil then return end
	sujo[plr] = false
	ultimaGravacao[plr] = os.clock()
	local dados = cache[plr]
	local ok, err = pcall(function() store:SetAsync(chave(plr), dados) end)
	if not ok then warn("Kappa: não foi possível salvar: " .. tostring(err)) sujo[plr] = true end
end
rfLoad.OnServerInvoke = function(plr)
	if cache[plr] ~= nil then return cache[plr] end
	if not store then return {semDataStore = true} end
	local ok, dados = pcall(function() return store:GetAsync(chave(plr)) end)
	if ok then
		cache[plr] = dados or {}
		return cache[plr]
	end
	return {erro = tostring(dados)}
end
-- validação simples: só aceitamos uma tabela pequena com os campos conhecidos
local function limpo(d)
	if type(d) ~= "table" then return nil end
	local out = {caderno = {}}
	if type(d.caderno) == "table" then
		for k, v in pairs(d.caderno) do
			if type(k) == "string" and #k < 20 and v == true then out.caderno[k] = true end
		end
	end
	if type(d.run) == "table" then
		local r = {}
		for _, campo in ipairs({"x", "y", "z", "yaw", "vida", "fome", "ar", "calor", "fase", "faseT", "poison", "hora", "cresc"}) do
			if type(d.run[campo]) == "number" then r[campo] = d.run[campo] end
		end
		out.run = r
	end
	-- Modo Saga: o capítulo alcançado e se a saga já foi concluída
	if type(d.saga) == "table" then
		local cap = tonumber(d.saga.cap)
		out.saga = {cap = cap and math.clamp(math.floor(cap), 1, 20) or 1, fim = d.saga.fim == true, v = tonumber(d.saga.v)}
	end
	return out
end
reSave.OnServerEvent:Connect(function(plr, d)
	local dados = limpo(d)
	if not dados then return end
	cache[plr] = dados
	sujo[plr] = true
	if os.clock() - (ultimaGravacao[plr] or 0) > 30 then task.spawn(gravar, plr) end
end)
Players.PlayerRemoving:Connect(function(plr)
	gravar(plr)
	cache[plr], sujo[plr], ultimaGravacao[plr] = nil, nil, nil
end)
game:BindToClose(function()
	for _, plr in ipairs(Players:GetPlayers()) do gravar(plr) end
end)
task.spawn(function()
	while true do
		task.wait(30)
		for plr, isDirty in pairs(sujo) do if isDirty then gravar(plr) end end
	end
end)

-- ---------------------------------------------------------------- corpo invisível do jogador
-- O Rafael é montado à parte, mas o Roblox só mostra o joystick padrão (e liga o WASD dele) quando o
-- jogador tem um personagem. Então cada jogador ganha um personagem invisível, parado e longe do mapa.
local Players = game:GetService("Players")
local function esconder(d)
	if d:IsA("BasePart") then
		d.Transparency, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = 1, false, false, false, false
	elseif d:IsA("Decal") or d:IsA("Texture") then
		d.Transparency = 1
	end
end
local function prepararCorpo(plr, char)
	for _, d in ipairs(char:GetDescendants()) do esconder(d) end
	char.DescendantAdded:Connect(esconder)
	local hum = char:WaitForChild("Humanoid", 10)
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	if hrp then
		pcall(function() char:PivotTo(CFrame.new(0, 600, 0)) end)
		hrp.Anchored = true
	end
	if hum then
		hum.UseJumpPower = true
		hum.JumpPower = 0          -- sem botão de pulo
		hum.WalkSpeed = 0
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.Died:Connect(function()
			task.wait(2)
			if plr.Parent then pcall(function() plr:LoadCharacter() end) end
		end)
	end
end
local function novoJogador(plr)
	plr.CharacterAdded:Connect(function(char) prepararCorpo(plr, char) end)
	task.wait(1)
	pcall(function() plr:LoadCharacter() end)
end
Players.PlayerAdded:Connect(novoJogador)
for _, plr in ipairs(Players:GetPlayers()) do task.spawn(novoJogador, plr) end
