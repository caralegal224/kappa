-- Kappa — criaturas esculpidas: montagem dos modelos enviados à conta (medidas de cada peça),
-- animações, colisões, e os modelos da loja que vão no chão (grama, caules).
-- Módulo do cliente: recebe as utilidades e o estado compartilhado (K) e preenche a tabela rig.
return function(K, rig)
	local V, S, W, OFF, animPart, setAnim, lerp, clamp, R, TAU, chao = K.V, K.S, K.W, K.OFF, K.animPart, K.setAnim, K.lerp, K.clamp, K.R, K.TAU, K.chao
	local world, plantFolder, chul, cxAt = K.world, K.plantFolder, K.chul, K.cxAt
	-- Rafael esculpido (modelo próprio enviado à conta). Medidas originais de cada peça, em metros,
	-- usadas para corrigir escala e orientação que o Roblox possa ter mudado na importação.
	rig.RAFAEL_CENTROS = {
		Corpo = V(0.000, 0.284, 0.130), Cabeca = V(0.004, 0.339, 2.530), Mandibula = V(0.001, -0.048, 2.693),
		NadadeiraFE = V(-1.743, -0.035, 0.907), NadadeiraFD = V(1.749, -0.038, 0.914),
		NadadeiraTE = V(-1.512, -0.029, -1.003), NadadeiraTD = V(1.513, -0.030, -1.010), Cauda = V(0.002, 0.075, -2.225),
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
	rig.CUPULA_C = {Domo = V(0.0008, 0.5630, -0.0694), Cauda = V(0.0011, 0.3931, -1.2798), AntenasE = V(-0.7556, 0.6474, 1.3246),
		AntenasD = V(0.7601, 0.6480, 1.3279)}
	for k = 1, 8 do   -- oito patas de cada lado, cada uma com o pivô na base
		local z = 0.6033 - (k - 1) * 0.17
		rig.CUPULA_C["PataE" .. k] = V(-0.8110, 0.0543, z)
		rig.CUPULA_C["PataD" .. k] = V(0.8120, 0.0536, z)
	end
	function rig.makeCupulaMesh(tpl)
		local m, idx = buildRig(tpl, rig.CUPULA_C, "Domo", "Cauda", "CupulaDoLodo")
		m.antenas = {{idx.AntenasE, -1}, {idx.AntenasD, 1}}
		m.patas = {}
		for k = 1, 8 do
			for _, l in ipairs({{"E", -1}, {"D", 1}}) do
				local i = idx["Pata" .. l[1] .. k]
				animPart(m, i, OFF(l[2] * 0.74, 0.07, 0.62 - (k - 1) * 0.17))
				m.patas[#m.patas + 1] = {i, l[2], k}
			end
		end
		for _, a in ipairs(m.antenas) do animPart(m, a[1], OFF(a[2] * 0.3, 0.2, 0.9)) end
		m.cauda = idx.Cauda
		animPart(m, m.cauda, OFF(0, 0.18, -0.98))
		m.parts[idx.Domo].Reflectance = 0.08
		return m
	end
	-- anda (as patas remam em onda, da frente para trás, como nos Triops), pasta (tritura o lodo, antenas
	-- tateando) e se fecha (domo rente ao chão, patas recolhidas, antenas dobradas para trás).
	-- Devolve quanto o domo desce.
	function rig.animarCupula(m, t, c, dt)
		c.fecha = lerp(c.fecha or 0, (c.estado == "fecha") and 1 or 0, math.min(1, dt * 4))
		local f = c.fecha
		c.andaAmt = lerp(c.andaAmt or 0, (c.estado == "anda") and 1 or 0, math.min(1, dt * 3))
		local anda = c.andaAmt
		c.passo = (c.passo or 0) + dt * (5 * anda + 0.8)
		for _, p in ipairs(m.patas) do
			local sx, k = p[2], p[3]
			local fase = c.passo - k * 0.7 + ((sx > 0) and math.pi or 0)
			local rema = math.sin(fase) * (0.12 + 0.45 * anda)                   -- vai e volta (no plano)
			local ergue = math.max(0, math.cos(fase)) * (0.08 + 0.3 * anda)     -- sobe na volta
			setAnim(m, p[1], CFrame.Angles(0, sx * rema, sx * (ergue - 0.9 * f)))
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
		Pescoco = V(-0.0008, -0.7334, 4.6395), Cabeca = V(0.0002, -0.9663, 6.7743), Mandibula = V(0.0026, -1.2891, 6.8985),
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
		Corpo = V(0.0032, 1.5300, 0.2578), Cabeca = V(-0.0002, 1.6136, 3.2670), Mandibula = V(-0.0003, 1.0803, 3.2407),
		CoxaFE = V(-1.1813, 0.9629, 1.3324), CanelaFE = V(-1.3242, 0.4793, 1.4654), CoxaFD = V(1.1796, 0.9360, 1.3311), CanelaFD = V(1.3236, 0.4783, 1.4651),
		CoxaTE = V(-1.1414, 0.9310, -1.6051), CanelaTE = V(-1.2837, 0.4694, -1.5672), CoxaTD = V(1.1394, 0.9310, -1.6031), CanelaTD = V(1.2858, 0.4701, -1.5651),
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
	-- ---------------------------------------------------------------- andar orgânico e patas no chão
	-- rumar: o bicho anda sempre para a frente (para onde está virado) e vira aos poucos em direção ao alvo,
	-- com um desvio que oscila devagar (o caminho faz curvas, não é uma linha reta); freia nas curvas
	-- fechadas e ao chegar. Devolve o deslocamento do quadro (em metros, no plano).
	function rig.rumar(e, alvo, vmax, dt, giro, chegada, vagueio)
		local d = V(alvo.X - e.pos.X, 0, alvo.Z - e.pos.Z)
		local dist = d.Magnitude
		e.vag = (e.vag or (math.random() * 100)) + dt
		local desvio = (math.sin(e.vag * 0.37) * 0.55 + math.sin(e.vag * 0.91 + 1.3) * 0.3) * (vagueio or 1) * clamp(dist / 8, 0, 1)
		local quer = (dist > 0.05) and (math.atan2(d.X, d.Z) + desvio) or e.yaw
		local diff = (quer - e.yaw + math.pi) % TAU - math.pi
		e.yaw = e.yaw + clamp(diff, -giro * dt, giro * dt)
		local alinhado = clamp(1 - math.abs(diff) / 1.7, 0.2, 1)
		local freia = clamp(dist / (chegada or 2.5), 0, 1)
		local ritmo = 0.85 + 0.15 * math.sin(e.vag * 0.53)
		e.vNow = lerp(e.vNow or 0, vmax * alinhado * freia * ritmo, math.min(1, dt * 2.5))
		return V(math.sin(e.yaw), 0, math.cos(e.yaw)) * (e.vNow * dt)
	end
	-- um novo destino para quem passeia: de preferência adiante (mudanças suaves de rumo), sem sair de
	-- perto de casa (raio). aceita(x, z) diz se o lugar serve (em terra, na água...).
	function rig.destinoAdiante(e, casa, raio, aceita)
		for _ = 1, 12 do
			local a = e.yaw + (math.random() - 0.5) * 2.4
			local r = 4 + math.random() * 9
			local q = e.pos + V(math.sin(a) * r, 0, math.cos(a) * r)
			if (V(q.X, 0, q.Z) - V(casa.X, 0, casa.Z)).Magnitude > raio then   -- longe demais: volta para perto de casa
				q = casa + V(R(-raio, raio), 0, R(-raio, raio)) * 0.5
			end
			if not aceita or aceita(q.X, q.Z) then return V(q.X, e.pos.Y, q.Z) end
		end
		return nil
	end
	-- o chão sob as quatro patas: altura do corpo e inclinação (frente/trás e lados). O corpo acompanha só
	-- parte da inclinação; o resto, as pernas compensam (rig.pernasNoChao).
	function rig.terrenoPatas(x, z, yaw, hx, hz, quanto)
		local c, s = math.cos(yaw), math.sin(yaw)
		local function h(qx, qz) return chao(x + qx * c + qz * s, z - qx * s + qz * c) end
		local fd, fe, td, te = h(hx, hz), h(-hx, hz), h(hx, -hz), h(-hx, -hz)
		local k = quanto or 0.55
		local pitch = -math.atan(((fd + fe) - (td + te)) / (4 * hz)) * k
		local roll = math.atan(((fd + td) - (fe + te)) / (4 * hx)) * k
		local media = (fd + fe + td + te) / 4
		local maior = math.max(fd, fe, td, te)
		return (media + maior) / 2, clamp(pitch, -0.45, 0.45), clamp(roll, -0.35, 0.35)
	end
	-- cada perna (coxa e canela) dobra o joelho ou estica para o pé alcançar o chão de verdade: numa
	-- encosta, as patas de cima dobram e as de baixo esticam. Chamar depois da animação e antes do pose.
	-- sinal: para que lado o joelho dobra (+1 Tambor e Urfa, -1 Glorm).
	function rig.pernasNoChao(m, cf, sinal)
		for _, pn in ipairs(m.pernas or {}) do
			local hip = pn.S.Position
			local L = hip.Y / S / 2
			if L > 0.05 then
				local pe = cf * Vector3.new(hip.X, 0, hip.Z)
				local dh = (chao(pe.X / S, pe.Z / S) * S - pe.Y) / S
				dh = clamp(dh, -0.3 * L, 0.9 * L)
				local d0 = 1.9 * L
				local d = clamp(d0 - dh, 0.6 * L, 1.999 * L)
				local beta = 2 * math.acos(d / (2 * L)) - 2 * math.acos(d0 / (2 * L))
				pn.beta = lerp(pn.beta or beta, beta, 0.35)
				local b = pn.beta * (sinal or 1)
				local giroQuadril = pn.S * CFrame.Angles(-b / 2, 0, 0) * pn.S:Inverse()
				local coxa = giroQuadril * m.offs[pn.coxa]
				local joelho = coxa * m.anim[pn.coxa].loc:Inverse() * (pn.S:Inverse() * pn.K)
				m.offs[pn.canela] = joelho * CFrame.Angles(b, 0, 0) * joelho:Inverse() * (giroQuadril * m.offs[pn.canela])
				m.offs[pn.coxa] = coxa
			end
		end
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

	-- ---------------------------------------------------------------- borboletas da loja (646309370)
	-- As asas são achadas pelo nome (wing/asa); se não tiver, pelas peças visíveis afastadas do meio do
	-- corpo (uma peça invisível grande, como uma caixa de colisão, não entra na medida); se o modelo for
	-- uma malha com ossos, pelos ossos dos lados. Sem nada disso, o corpo inteiro tremula.
	function rig.prepararBorboleta(m, tamanho)
		local _, sz = m:GetBoundingBox()
		local maior = math.max(sz.X, sz.Y, sz.Z)
		if maior > 0.01 then m:ScaleTo(m:GetScale() * ((tamanho or 1.0) * S) / maior) end
		local vis, ossos = {}, {}
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
				if d.Transparency < 0.9 then vis[#vis + 1] = d end
			elseif d:IsA("Bone") then
				ossos[#ossos + 1] = d
			end
		end
		if #vis == 0 then vis = {m:FindFirstChildWhichIsA("BasePart", true)} end
		local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, p in ipairs(vis) do
			mn, mx = mn:Min(p.Position - p.Size / 2), mx:Max(p.Position + p.Size / 2)
		end
		local centro, tam = (mn + mx) / 2, mx - mn
		local cf0 = CFrame.new(centro)
		local eixoX = tam.X >= tam.Z
		local meia = (eixoX and tam.X or tam.Z) / 2
		local function lado(pos)
			local loc = pos - centro
			return eixoX and loc.X or loc.Z
		end
		local b = {m = m, cf0 = cf0, rel = cf0:ToObjectSpace(m:GetPivot()), asas = {}, ossos = {}, eixoX = eixoX}
		for _, p in ipairs(vis) do
			local nome = string.lower(p.Name)
			if string.find(nome, "wing") or string.find(nome, "asa") then
				local l = lado(p.Position)
				b.asas[#b.asas + 1] = {p, (l >= 0) and 1 or -1, cf0:ToObjectSpace(p.CFrame)}
			end
		end
		if #b.asas == 0 then
			for _, p in ipairs(vis) do
				local l = lado(p.Position)
				if math.abs(l) > meia * 0.15 then b.asas[#b.asas + 1] = {p, (l > 0) and 1 or -1, cf0:ToObjectSpace(p.CFrame)} end
			end
		end
		for _, o in ipairs(ossos) do
			local l = lado(o.WorldPosition)
			if math.abs(l) > meia * 0.1 then b.ossos[#b.ossos + 1] = {o, (l > 0) and 1 or -1} end
		end
		b.tremer = #b.asas == 0 and #b.ossos == 0
		return b
	end
	-- voo de borboleta: vai de um ponto a outro sobre o rio, em zigue-zague, subindo e descendo
	function rig.voarBorboleta(b, tt0)
		local dt = math.min(0.1, tt0 - (b.ultimo or tt0))
		b.ultimo = tt0
		if not b.pos then
			b.pos = V(cxAt(b.zc), b.h, b.zc)
			b.vel = V(0, 0, 0)
		end
		-- pousada no jardim do casco de um Nohu: plana até o ponto, batendo as asas cada vez mais devagar,
		-- ergue as asas juntas ao tocar o casco e então fica abrindo e fechando as asas devagar
		if b.pouso then
			b.pousoT = b.pousoT - dt
			b.pousoA = (b.pousoA or 0) + dt
			local n = b.pouso
			if n.cf and b.pousoT > 0 then
				local alvo = n.cf * CFrame.new(b.pousoRel) * CFrame.Angles(0, b.ph, 0)
				local k = math.min(1, b.pousoA / 1.4)
				local cf, ang = alvo, nil
				local repouso = 0.55 + 0.5 * math.sin(tt0 * 1.4 + b.ph)
				if k < 1 then
					local e = 1 - (1 - k) ^ 3                                  -- chega devagar
					local de = b.pousoDe or alvo
					cf = de:Lerp(alvo, e) + Vector3.new(0, math.sin(k * math.pi) * 0.5 * S, 0)
					local bate = 0.15 + 0.75 * (1 - k) * math.sin(tt0 * (11 - 6 * k) + b.ph * 5)
					ang = bate + (0.95 - bate) * (k * k)                     -- asas sobem e param juntas
				else
					local j = math.min(1, (b.pousoA - 1.4) / 1.2)              -- depois, volta ao ritmo de pousada
					ang = 0.95 + (repouso - 0.95) * j
				end
				b.m:PivotTo(cf * b.rel)
				for _, w in ipairs(b.asas) do
					local rot = b.eixoX and CFrame.Angles(0, 0, w[2] * ang) or CFrame.Angles(-w[2] * ang, 0, 0)
					w[1].CFrame = cf * rot * w[3]
				end
				return
			end
			-- decola: sobe do casco batendo as asas, sem saltar de lugar
			b.pouso = nil
			if n.cf then b.pos = (n.cf * CFrame.new(b.pousoRel)).Position / S end
			b.vel = V(R(-0.6, 0.6), 2.4, R(-0.6, 0.6))
			b.alvo = b.pos + V(R(-6, 6), R(3, 6), R(-6, 6))
		end
		if not b.alvo or (b.alvo - b.pos).Magnitude < 2 then
			if b.indoPousar then
				b.pouso, b.pousoT, b.indoPousar = b.indoPousar, R(8, 18), nil
				b.pousoRel = V(R(-1.6, 1.6), 1.05, R(-2, 2)) * S
				b.pousoA = 0
				b.pousoDe = CFrame.new(W(b.pos)) * CFrame.Angles(0, math.atan2(b.vel.X, b.vel.Z) + math.pi, 0)
				return
			end
			local nohus = rig.nohus or {}
			local n = nohus[math.random(1, math.max(1, #nohus))]
			if n and n.macho and n.cf and math.random() < 0.35 and (n.pos - b.pos).Magnitude < 120 then
				b.alvo = n.pos + V(0, 2.2, 0)
				b.indoPousar = n
			else
				local z = clamp(b.zc + R(-60, 60), -420, 420)
				b.alvo = V(cxAt(z) + R(-22, 22), R(3, 12), z)
			end
		end
		if b.indoPousar and b.indoPousar.pos then b.alvo = b.indoPousar.pos + V(0, 2.2, 0) end
		local d = b.alvo - b.pos
		local zig = V(math.sin(tt0 * 1.7 + b.ph) * 0.8, math.sin(tt0 * 2.3 + b.ph * 3) * 0.6, math.cos(tt0 * 1.3 + b.ph) * 0.8)
		local vAlvo = 2.6
		if b.indoPousar then vAlvo = 2.6 * clamp(d.Magnitude / 5, 0.4, 1) zig = zig * 0.5 end   -- chega devagar para pousar
		b.vel = b.vel:Lerp(d.Unit * vAlvo + zig, math.min(1, dt * 1.5))
		b.pos = b.pos + b.vel * dt
		local yaw = math.atan2(b.vel.X, b.vel.Z)
		local ang = 0.15 + 0.75 * math.sin(tt0 * 11 + b.ph * 5)
		local cf = CFrame.new(W(b.pos)) * CFrame.Angles(0, yaw + math.pi, 0)   -- o modelo chega virado da importação
		if b.tremer then cf = cf * CFrame.Angles(0, 0, math.sin(tt0 * 11 + b.ph) * 0.3) end
		b.m:PivotTo(cf * b.rel)
		for _, w in ipairs(b.asas) do
			local rot = b.eixoX and CFrame.Angles(0, 0, w[2] * ang) or CFrame.Angles(-w[2] * ang, 0, 0)
			w[1].CFrame = cf * rot * w[3]
		end
		for _, o in ipairs(b.ossos) do
			o[1].Transform = b.eixoX and CFrame.Angles(0, 0, o[2] * ang) or CFrame.Angles(-o[2] * ang, 0, 0)
		end
	end

	-- ---------------------------------------------------------------- monarcas da Grande Revoada (Episódio I)
	-- seis cores no mesmo modelo (modelos/gerar_monarcas.py): Corpo_k, AsaE_k e AsaD_k; cada borboleta usa uma
	
	function rig.makeMonarca(tpl, k)
		local C = {}
		for _, n in ipairs({"Corpo_", "AsaE_", "AsaD_"}) do C[n .. k] = rig.MONARCA_C[n .. k] end
		local m, idx = buildRig(tpl, C, "Corpo_" .. k, "AsaD_" .. k, "Monarca")
		m.asaE, m.asaD = idx["AsaE_" .. k], idx["AsaD_" .. k]
		animPart(m, m.asaE, OFF(0, 0.006, -0.02))   -- as asas giram na raiz, junto ao corpo
		animPart(m, m.asaD, OFF(0, 0.006, -0.02))
		return m
	end

	-- ---------------------------------------------------------------- monarcas da Grande Revoada (Episódio I)
	-- seis cores no mesmo modelo (modelos/gerar_monarcas.py): Corpo_k, AsaE_k e AsaD_k; cada borboleta usa uma
	rig.MONARCA_C = {Corpo_1 = V(-0.0005, 0.0114, 0.0296), AsaE_1 = V(-0.1000, 0.0060, -0.0439), AsaD_1 = V(0.1000, 0.0060, -0.0439), Corpo_2 = V(-0.0005, 0.0114, 0.0296), AsaE_2 = V(-0.1000, 0.0060, -0.0439), AsaD_2 = V(0.1000, 0.0060, -0.0439), Corpo_3 = V(-0.0005, 0.0114, 0.0296), AsaE_3 = V(-0.1000, 0.0060, -0.0439), AsaD_3 = V(0.1000, 0.0060, -0.0439), Corpo_4 = V(-0.0005, 0.0114, 0.0296), AsaE_4 = V(-0.1000, 0.0060, -0.0439), AsaD_4 = V(0.1000, 0.0060, -0.0439), Corpo_5 = V(-0.0005, 0.0114, 0.0296), AsaE_5 = V(-0.1000, 0.0060, -0.0439), AsaD_5 = V(0.1000, 0.0060, -0.0439), Corpo_6 = V(-0.0005, 0.0114, 0.0296), AsaE_6 = V(-0.1000, 0.0060, -0.0439), AsaD_6 = V(0.1000, 0.0060, -0.0439)}
	function rig.makeMonarca(tpl, k)
		local C = {}
		for _, n in ipairs({"Corpo_", "AsaE_", "AsaD_"}) do C[n .. k] = rig.MONARCA_C[n .. k] end
		local m, idx = buildRig(tpl, C, "Corpo_" .. k, "AsaD_" .. k, "Monarca")
		m.asaE, m.asaD = idx["AsaE_" .. k], idx["AsaD_" .. k]
		animPart(m, m.asaE, OFF(0, 0.006, -0.02))   -- as asas giram na raiz, junto ao corpo
		animPart(m, m.asaD, OFF(0, 0.006, -0.02))
		return m
	end

	-- ---------------------------------------------------------------- Lagarta-Larva-de-Bolha e o sino de mergulho
	rig.LAGARTA_C = {Sino = V(-0.0005, 0.1555, 0.0001), Seda = V(-0.0039, 0.1351, -0.0174), Lagarta = V(0.0024, 0.0057, -0.0253)}
	function rig.makeLagartaMesh(tpl)
		local m, idx = buildRig(tpl, rig.LAGARTA_C, "Sino", "Lagarta", "SinoDeMergulho")
		m.lagarta = idx.Lagarta
		m.parts[idx.Sino].Transparency = 0.25       -- a bolha de ar: translúcida e brilhante
		m.parts[idx.Sino].Reflectance = 0.35
		m.parts[idx.Sino].Material = Enum.Material.SmoothPlastic   -- o vidro some debaixo d'água
		m.locL = m.base[m.lagarta]
		return m
	end
	-- a lagarta fora do sino: nada ondulando o corpo, com o ar preso na penugem do abdômen
	function rig.poseLagarta(m, rel, t, ph)
		if not m.mesh then return end
		local onda = math.sin(t * 9 + ph) * 0.35
		m.offs[m.lagarta] = rel * CFrame.Angles(0, onda, 0) * CFrame.new(-m.locL.Position) * m.locL
	end
end
