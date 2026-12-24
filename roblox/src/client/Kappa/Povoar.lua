-- Kappa — povoa a terra firme: a planície em volta do rio era quase vazia. Espalha capim (tufos próprios, leves), taboas e
-- caniços (da semeadura), pedras, cogumelos (fungos vieram na semeadura), almofadas de musgo, palha seca e
-- poças, mais densos perto da água e rareando para longe. Tudo vai para a pasta de plantas, que já é
-- desenhada só perto da câmera (blocos de 32 m), então o celular só carrega o que está à vista.
-- Módulo do cliente: recebe utilidades (K) e preenche a tabela rig.
return function(K, rig)
	local V, S, W, R, TAU, H, chao, cxAt, hwAt = K.V, K.S, K.W, K.R, K.TAU, K.H, K.chao, K.cxAt, K.hwAt
	local plantFolder = K.plantFolder

	local function parte(forma, tam, cor, cf, mat, transp)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		if forma == "bola" then p.Shape = Enum.PartType.Ball elseif forma == "cil" then p.Shape = Enum.PartType.Cylinder end
		p.Size = tam * S
		p.Color = cor
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Transparency = transp or 0
		p.CFrame = cf
		return p
	end
	-- um lugar em terra: perto do rio com mais frequência (a distância da margem cai como exponencial), um terço em qualquer lugar
	local function lugar(perto)
		local L = rig.LIM
		for _ = 1, 12 do
			local z = R(L.z0 + 12, math.min(L.z1, rig.Z_MAR) - 12)
			local d = hwAt(z) + 1.5 - math.log(1 - math.random() * 0.995) * (perto or 30)
			if math.random() < 0.35 then d = hwAt(z) + 1.5 + R(0, 250) end   -- um terço espalhado por toda a planície
			local x = cxAt(z) + ((math.random() < 0.5) and -1 or 1) * d
			if x > L.x0 + 8 and x < L.x1 - 8 and H(x, z) > 0.15 then return x, z end
		end
		return nil
	end

	local function cogumelos(x, z)
		local m = Instance.new("Model")
		m.Name = "Cogumelos"
		local g = chao(x, z)
		local cor = ({Color3.fromRGB(196, 170, 130), Color3.fromRGB(150, 92, 60), Color3.fromRGB(220, 210, 190)})[math.random(1, 3)]
		for _ = 1, math.random(2, 5) do
			local px, pz = x + R(-0.35, 0.35), z + R(-0.35, 0.35)
			local h = R(0.06, 0.22)
			local base = chao(px, pz)
			parte("cil", V(h, 0.03, 0.03), Color3.fromRGB(226, 220, 200), CFrame.new(W(V(px, base + h / 2, pz))) * CFrame.Angles(0, 0, math.rad(90))).Parent = m
			local r = R(0.07, 0.16)
			parte("bola", V(r, r * 0.45, r), cor, CFrame.new(W(V(px, base + h, pz)))).Parent = m
		end
		m:PivotTo(CFrame.new(W(V(x, g, z))))
		return m
	end
	local function musgo(x, z)
		local g = chao(x, z)
		local r = R(0.4, 1.4)
		local cor = Color3.fromRGB(math.random(48, 70), math.random(78, 104), math.random(30, 44))
		return parte("bola", V(r * 2, r * 0.55, r * 1.6), cor, CFrame.new(W(V(x, g - r * 0.08, z))) * CFrame.Angles(0, R(0, TAU), 0), Enum.Material.Grass)
	end
	local function palha(x, z)
		local m = Instance.new("Model")
		m.Name = "PalhaSeca"
		local g = chao(x, z)
		for _ = 1, math.random(3, 6) do
			local L = R(0.8, 2.2)
			local a = R(0, TAU)
			local cor = Color3.fromRGB(math.random(120, 150), math.random(104, 124), math.random(66, 80))
			parte("cil", V(L, 0.04, 0.04), cor, CFrame.new(W(V(x + R(-0.5, 0.5), g + 0.03, z + R(-0.5, 0.5)))) * CFrame.Angles(0, a, R(-0.08, 0.08))).Parent = m
		end
		return m
	end
	local function poca(x, z)
		local g = chao(x, z)
		local r = R(0.8, 2.4)
		return parte("cil", V(0.04, r * 2, r * 1.5), Color3.fromRGB(46, 58, 44), CFrame.new(W(V(x, g + 0.03, z))) * CFrame.Angles(0, R(0, TAU), math.rad(90)),
			Enum.Material.Glass, 0.25)
	end
	local function pedra(tpl, x, z)
		local m = tpl:Clone()
		local _, sz = m:GetBoundingBox()
		local alt = R(0.25, 1.3)
		if sz.Y > 0.01 then m:ScaleTo(m:GetScale() * (alt * S) / sz.Y) end
		m:PivotTo(CFrame.new(x * S, 0, z * S) * CFrame.Angles(R(-0.15, 0.15), R(0, TAU), R(-0.15, 0.15)))
		local cf, s2 = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() + Vector3.new(0, (chao(x, z) - alt * 0.25) * S - (cf.Position.Y - s2.Y / 2), 0))
		return m
	end

	function rig.povoarTerra(pasta)
		local por = {}
		for _, t in ipairs(pasta:GetChildren()) do
			local tp = t:GetAttribute("tipo")
			if tp then por[tp] = por[tp] or {} table.insert(por[tp], t) end
		end
		local function um(lista) return lista and lista[math.random(1, #lista)] end
		local n = 0
		local function passo() n = n + 1 if n % 12 == 0 then task.wait() end end
		-- capim: tufos próprios, uma peça só cada (leves), com o tamanho definido aqui (o capim da loja tinha
		-- tamanho incerto e pesava)
		local capins = {}
		for _, tpl in ipairs(por.capim or {}) do
			for _, d in ipairs(tpl:GetDescendants()) do if d:IsA("BasePart") then capins[#capins + 1] = d end end
		end
		if #capins > 0 then
			for _ = 1, 700 do
				local x, z = lugar(24)
				if x then
					local molde = capins[math.random(1, #capins)]
					local p = molde:Clone()
					local h = R(0.35, 0.9)
					p.Size = molde.Size * (h * S / math.max(molde.Size.Y, 0.01))
					p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
					p.CFrame = CFrame.new(W(V(x, chao(x, z) + h / 2 - 0.03, z))) * CFrame.Angles(0, R(0, TAU), 0) * molde.CFrame.Rotation
					p.Parent = plantFolder
				end
				passo()
			end
		end
		-- taboas e caniços em touceiras nas baixadas úmidas (taboa e caniço vieram na semeadura)
		for _ = 1, 14 do
			local x, z = lugar(18)
			if x then
				for _ = 1, math.random(3, 7) do
					local px, pz = x + R(-2.5, 2.5), z + R(-2.5, 2.5)
					local tpl = um(por.taboa)
					if tpl and H(px, pz) > 0.1 then pcall(rig.plantarModelo, tpl, px, chao(px, pz) - 0.05, pz, R(1.6, 2.6), R(0, TAU), R(-0.08, 0.08)) end
				end
			end
			passo()
		end
		-- pedras (as rochas esculpidas), meio enterradas
		for _ = 1, 70 do
			local x, z = lugar(60)
			local tpl = um(por.rocha)
			if x and tpl then pcall(function() pedra(tpl, x, z).Parent = plantFolder end) end
			passo()
		end
		-- feitos de peças simples (leves): cogumelos, almofadas de musgo, palha seca, poças
		for _ = 1, 70 do local x, z = lugar(40) if x then pcall(function() cogumelos(x, z).Parent = plantFolder end) end passo() end
		for _ = 1, 140 do local x, z = lugar(70) if x then pcall(function() musgo(x, z).Parent = plantFolder end) end passo() end
		for _ = 1, 60 do local x, z = lugar(35) if x then pcall(function() palha(x, z).Parent = plantFolder end) end passo() end
		for _ = 1, 30 do
			local x, z = lugar(50)
			if x and H(x, z) < 0.9 then pcall(function() poca(x, z).Parent = plantFolder end) end
			passo()
		end
		workspace:SetAttribute("TerraPovoada", true)
	end
end
