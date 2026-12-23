-- Kappa — cenas do Episódio I (Bem-Vindo(a) a Kappa: O Mundo das Tartarugas), para o Modo Saga:
-- as tartarugas-aligátor ancestrais (a explosão da população) e a Grande Revoada das monarcas.
-- Módulo do cliente: recebe utilidades (K) e preenche a tabela rig.
return function(K, rig)
	local V, S, W, R, TAU, clamp, H, chao = K.V, K.S, K.W, K.R, K.TAU, K.clamp, K.H, K.chao
	local pose, setAnim, world = K.pose, K.setAnim, K.world
	local ESC_ANCESTRAL = 0.3        -- a tartaruga-aligátor: ~1,3 m com o mesmo molde do Rafael

	local ep = {ancestrais = {}, revoada = nil}
	rig.epI = ep

	-- ------------------------------------------------------------ tartarugas-aligátor
	local function moldeRafael()
		local pasta = game:GetService("ReplicatedStorage"):FindFirstChild("ModelosKappa")
		if pasta then
			for _, tpl in ipairs(pasta:GetChildren()) do
				if tpl:GetAttribute("tipo") == "rafael" then
					local ok, m = pcall(rig.makeRafaelMesh, tpl)
					if ok and m then return m end
				end
			end
		end
		return rig.makeRafael()
	end
	-- n tartarugas nadando em volta de um ponto (a população que explodiu)
	function rig.criarAncestrais(n, centro)
		rig.limparAncestrais()
		for i = 1, n do
			local ok, m = pcall(moldeRafael)
			if ok and m then
				rig.escalarModelo(m, ESC_ANCESTRAL)
				local a = R(0, TAU)
				local p = centro + V(math.cos(a) * R(4, 18), 0, math.sin(a) * R(4, 18))
				local g = H(p.X, p.Z)
				ep.ancestrais[#ep.ancestrais + 1] = {m = m, pos = V(p.X, clamp(R(g + 0.4, -0.4), g + 0.4, -0.3), p.Z),
					yaw = R(0, TAU), ph = R(0, TAU), centro = centro, vag = i * 7.3, anim = R(0, 10)}
			end
		end
	end
	function rig.limparAncestrais()
		for _, e in ipairs(ep.ancestrais) do pcall(function() e.m.model:Destroy() end) end
		ep.ancestrais = {}
	end

	-- ------------------------------------------------------------ a Grande Revoada
	-- bilhões de monarcas eclodem do subsolo e sobem em nuvens; várias espécies juntas, de cores diferentes
	local CORES = {Color3.fromRGB(235, 130, 40), Color3.fromRGB(232, 120, 170), Color3.fromRGB(80, 130, 230),
		Color3.fromRGB(90, 190, 110), Color3.fromRGB(150, 90, 200), Color3.fromRGB(245, 170, 60)}
	local function asa(cor, pasta)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size = Vector3.new(0.22 * S, 0.02 * S, 0.18 * S)
		p.Color = cor
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = pasta
		return p
	end
	local function moldeMonarca()
		local pasta = game:GetService("ReplicatedStorage"):FindFirstChild("ModelosKappa")
		if not pasta then return nil end
		for _, tpl in ipairs(pasta:GetChildren()) do
			if tpl:GetAttribute("tipo") == "monarca" then return tpl end
		end
	end
	function rig.iniciarRevoada(origem, n)
		rig.limparRevoada()
		local pasta = Instance.new("Folder")
		pasta.Name = "GrandeRevoada"
		pasta.Parent = world
		local tpl = moldeMonarca()
		local bs = {}
		for i = 1, n or 90 do
			local b = {a = R(0, TAU), r0 = R(0.3, 4), atraso = R(0, 6), sobe = R(1.2, 2.6), abre = R(0.6, 2.2), ph = R(0, TAU),
				x = R(-5, 5), z = R(-5, 5), esc = R(0.8, 1.2)}
			-- a monarca esculpida (corpo, asas com nervuras e pontos); sem o modelo, duas placas coloridas
			local ok, m = false, nil
			if tpl then ok, m = pcall(rig.makeMonarca, tpl, (i % 6) + 1) end
			if ok and m then
				if b.esc ~= 1 then rig.escalarModelo(m, b.esc) end
				m.model.Parent = pasta
				b.m = m
			else
				local cor = CORES[(i % #CORES) + 1]
				b.e, b.d = asa(cor, pasta), asa(cor, pasta)
			end
			bs[i] = b
		end
		ep.revoada = {pasta = pasta, bs = bs, origem = origem, t = 0}
	end
	function rig.limparRevoada()
		if ep.revoada then
			for _, b in ipairs(ep.revoada.bs) do if b.m then pcall(function() b.m.model:Destroy() end) end end
			pcall(function() ep.revoada.pasta:Destroy() end)
		end
		ep.revoada = nil
	end

	-- ------------------------------------------------------------ a cada quadro
	function rig.atualizarEpI(dt, t)
		for _, e in ipairs(ep.ancestrais) do
			-- passeiam em volta do centro, virando aos poucos (como os outros bichos)
			e.vag = e.vag + dt
			local alvo = e.centro + V(math.cos(e.vag * 0.11 + e.ph) * 14, 0, math.sin(e.vag * 0.09 + e.ph) * 14)
			local passo = rig.rumar(e, alvo, 2.2, dt, 1.2, 3, 1)
			local nx, nz = e.pos.X + passo.X, e.pos.Z + passo.Z
			local g = H(nx, nz)
			if g < -0.9 then
				local y = clamp(e.pos.Y + math.sin(e.vag * 0.7 + e.ph) * dt * 0.4, g + 0.4, -0.3)
				e.pos = V(nx, y, nz)
			else
				e.yaw = e.yaw + dt * 1.5   -- a margem barra: vira
			end
			e.anim = e.anim + dt * 4
			local m = e.m
			for i, fin in ipairs(m.fins or {}) do
				local fase = (i <= 2) and 0 or math.pi
				setAnim(m, fin.idx, CFrame.Angles(0, fin.sx * math.cos(e.anim + fase) * 0.3, fin.sx * math.sin(e.anim + fase) * 0.45))
			end
			if m.tail then setAnim(m, m.tail, CFrame.Angles(0, math.sin(e.anim) * 0.2, 0)) end
			pose(m, CFrame.new(W(e.pos)) * CFrame.Angles(0, e.yaw, 0))
		end
		local rv = ep.revoada
		if rv then
			rv.t = rv.t + dt
			for _, b in ipairs(rv.bs) do
				local tt = math.max(0, rv.t - b.atraso)
				-- saem do chão, sobem em espiral e a nuvem se abre no alto
				local h = tt * b.sobe
				local raio = b.r0 + tt * b.abre
				local ang = b.a + tt * 0.6
				local p = rv.origem + V(b.x + math.cos(ang) * raio, h - (tt <= 0 and 0.5 or 0), b.z + math.sin(ang) * raio)
				local bate = math.sin(t * 16 + b.ph) * 0.9
				local cf = CFrame.new(W(p)) * CFrame.Angles(0, ang + math.pi / 2, 0) * CFrame.Angles(-0.35, 0, 0)   -- sobem de cabeça erguida
				local some = (tt <= 0) and 1 or clamp((h - 30) / 15, 0, 1)   -- somem bem no alto
				if b.m then
					setAnim(b.m, b.m.asaE, CFrame.Angles(0, 0, -bate))
					setAnim(b.m, b.m.asaD, CFrame.Angles(0, 0, bate))
					if b.some ~= some then
						b.some = some
						for _, pt in ipairs(b.m.parts) do pt.Transparency = some end
					end
					pose(b.m, cf)
				else
					b.e.CFrame = cf * CFrame.Angles(0, 0, bate) * CFrame.new(-0.11 * S, 0, 0)
					b.d.CFrame = cf * CFrame.Angles(0, 0, -bate) * CFrame.new(0.11 * S, 0, 0)
					b.e.Transparency, b.d.Transparency = some, some
				end
			end
			if rv.t > 40 then rig.limparRevoada() end
		end
	end
	return ep
end
