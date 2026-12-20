-- Kappa — Rafael crescendo (jogo livre). O dossiê o apresenta com "mais de 4 m e quase 1 t, ainda não
-- adulto", e o papel dos gigantes de Kappa é "crescer até nada poder feri-lo". Cada refeição, com a
-- barriga cheia, o faz crescer um pouco: o modelo, o alcance da mordida, o fôlego e a resistência
-- aumentam; a fome também. Na saga, Rafael fica sempre com o tamanho do episódio (juvenil).
-- Módulo do cliente: recebe utilidades e estado (K) e preenche a tabela rig.
return function(K, rig)
	local pl, V, toast, label, frame, corner = K.pl, K.V, K.toast, K.label, K.frame, K.corner
	local ESCALA_MAX = 0.3                       -- adulto pleno: 1,3 vezes o juvenil (uns 5,6 m)
	rig.ESTAGIOS = {
		{0, "Juvenil", "mais de 4 m, quase 1 t"},
		{0.25, "Subadulto", "4,6 m"},
		{0.5, "Jovem adulto", "4,9 m"},
		{0.75, "Adulto", "5,3 m"},
		{1, "Colosso do Merbos", "5,6 m, umas 2 t"},
	}
	local MSG = {
		"Rafael cresceu: agora é um subadulto. A mordida alcança mais longe.",
		"Jovem adulto. Os Tambores-mordedores já pensam duas vezes antes de um bote.",
		"Adulto. O bico de ferro parte quase tudo o que nada no Merbos.",
		"Colosso do Merbos. Cresceu até quase nada poder feri-lo.",
	}
	pl.cresc = pl.cresc or 0

	local function emSaga() return rig.saga and rig.saga.ativa end
	-- fator de tamanho atual (1 = juvenil)
	function rig.tam()
		if emSaga() then return rig.saga.escala or 1 end   -- na saga: o tamanho do episódio
		return 1 + ESCALA_MAX * math.clamp(pl.cresc or 0, 0, 1)
	end
	function rig.estagio(c)
		local e = 1
		for i, s in ipairs(rig.ESTAGIOS) do if c >= s[1] - 1e-6 then e = i end end
		return e
	end
	-- uma refeição: cresce mais com a barriga cheia (a comida vira corpo, não só sobrevivência)
	function rig.crescer(food)
		if emSaga() or (pl.cresc or 0) >= 1 then return end
		local antes = rig.estagio(pl.cresc)
		local ganho = food * 0.0011 * ((pl.fome > 50) and 1 or 0.5)
		pl.cresc = math.min(1, (pl.cresc or 0) + ganho)
		local depois = rig.estagio(pl.cresc)
		if depois > antes then toast(MSG[depois - 1] or "Rafael cresceu.", 6) end
	end
	-- dano recebido: quanto maior, menos dói ("crescer até nada poder feri-lo")
	function rig.defesa()
		if emSaga() and rig.saga.semPredadores then return 0 end   -- Episódio I: um mundo sem predadores
		return 1 / (rig.tam() ^ 1.6)
	end

	-- escala um modelo montado (peças, posições de repouso, pivôs das animações) por um fator f
	local function escalarCF(cf, f) return CFrame.new(cf.Position * f) * cf.Rotation end
	function rig.escalarModelo(m, f)
		for i, p in ipairs(m.parts) do
			p.Size = p.Size * f
			m.base[i] = escalarCF(m.base[i], f)
			m.offs[i] = escalarCF(m.offs[i], f)
			local a = m.anim[i]
			if a then a.pivot, a.loc = escalarCF(a.pivot, f), escalarCF(a.loc, f) end
		end
		if typeof(m.head) == "CFrame" then m.head = escalarCF(m.head, f) end
	end
	-- a cada quadro: ajusta o modelo do Rafael (inclusive um modelo novo, que chega no tamanho 1)
	function rig.aplicarTamanho(rafael)
		local g = rig.tam()
		local atual = rafael.esc or 1
		if math.abs(g - atual) > 0.003 then
			rig.escalarModelo(rafael, g / atual)
			rafael.esc = g
			if rig.ajustarCamera and math.abs(g - (rig.camEsc or 1)) > 0.04 then rig.camEsc = g rig.ajustarCamera() end
		end
	end

	-- medidor no painel: estágio e comprimento, com a barra até o próximo estágio
	local meters, status = K.meters, K.status
	meters.Size = UDim2.fromOffset(190, 126)
	status.Position = UDim2.fromOffset(12, 138)
	local nomeL = label(meters, "Juvenil", UDim2.fromOffset(176, 18), UDim2.fromOffset(8, 86), Enum.Font.SourceSansBold, 14)
	nomeL.TextXAlignment = Enum.TextXAlignment.Left
	local bg = corner(frame(meters, UDim2.fromOffset(174, 5), UDim2.fromOffset(8, 108), Color3.new(1, 1, 1), 0.85), 3)
	local fill = corner(frame(bg, UDim2.fromScale(0, 1), UDim2.new(), Color3.fromRGB(150, 196, 110), 0), 3)
	local ultimo = ""
	function rig.hudTamanho()
		local c = math.clamp(pl.cresc or 0, 0, 1)
		local e = rig.estagio(c)
		local txt
		if emSaga() then
			txt = rig.saga.escala and "Tartaruga-aligátor (saga)" or "Juvenil (saga)"
			fill.Size = UDim2.fromScale(0, 1)
		else
			txt = string.format("%s · %.1f m", rig.ESTAGIOS[e][2], 4.3 * rig.tam())
			local a, b = rig.ESTAGIOS[e][1], (rig.ESTAGIOS[e + 1] or rig.ESTAGIOS[e])[1]
			fill.Size = UDim2.fromScale((b > a) and (c - a) / (b - a) or 1, 1)
		end
		if txt ~= ultimo then ultimo = txt nomeL.Text = txt end
	end
end
