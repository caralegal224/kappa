-- Kappa — corpos provisórios das criaturas (peças simples do Roblox), usados até os modelos
-- esculpidos chegarem do servidor. Módulo do cliente: recebe as utilidades (K) e a tabela rig.
return function(K, rig)
	local V, OFF, R, TAU, newModel, addPart, animPart = K.V, K.OFF, K.R, K.TAU, K.newModel, K.addPart, K.animPart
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
end
