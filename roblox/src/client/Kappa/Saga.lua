-- Kappa — Modo Saga: o Episódio I (as tartarugas ancestrais) e a Saga de Rafael (Episódios II, III, VI e VII),
-- em capítulos curtos com objetivo.
-- Cada capítulo começa com um cartão (título, o que o dossiê conta) e coloca o Rafael num lugar e numa
-- fase do rio; um marcador de luz e a distância no topo da tela mostram aonde ir. Morrer recomeça o
-- capítulo. O progresso (capítulo alcançado e se a saga foi concluída) vai no salvamento.
-- Módulo do cliente: recebe o estado e as funções do jogo (K) e devolve a tabela da saga.
return function(K)
	local V, S, W, R, clamp, H, chao, cxAt, hwAt = K.V, K.S, K.W, K.R, K.clamp, K.H, K.chao, K.cxAt, K.hwAt
	local pl, chul, gulmars, glorms, soberanasPos = K.pl, K.chul, K.gulmars, K.glorms, K.soberanasPos
	local tambores, cupulas, schools, nohus = K.tambores, K.cupulas, K.schools, K.nohus
	local frame, label, button, corner = K.frame, K.label, K.button, K.corner
	local ZMAX = K.ZMAX

	local saga = {ativa = false, cap = 1, alcancado = 1, fim = false}

	-- ---------------------------------------------------------------- interface
	local cartao = K.overlay()
	local cBox = corner(frame(cartao, UDim2.fromOffset(440, 300), UDim2.new(0.5, -220, 0.5, -150), K.PANEL, 0.08), 16)
	local cEp = label(cBox, "", UDim2.new(1, -30, 0, 20), UDim2.fromOffset(15, 12), Enum.Font.SourceSansBold, 15, Color3.fromRGB(169, 184, 160))
	local cTit = label(cBox, "", UDim2.new(1, -30, 0, 36), UDim2.fromOffset(15, 32), Enum.Font.Merriweather, 26)
	local cTxt = label(cBox, "", UDim2.new(1, -30, 0, 150), UDim2.fromOffset(15, 74), Enum.Font.SourceSans, 17)
	cTxt.TextWrapped = true
	cTxt.TextYAlignment = Enum.TextYAlignment.Top
	local cGo = corner(button(cBox, "Começar", UDim2.new(0.5, -25, 0, 46), UDim2.new(0, 20, 1, -62), K.MOSS), 23)
	cGo.TextColor3 = Color3.fromRGB(16, 34, 26)
	local cSair = corner(button(cBox, "Tela inicial", UDim2.new(0.5, -25, 0, 46), UDim2.new(0.5, 5, 1, -62)), 23)
	local objetivo = corner(frame(K.hud, UDim2.fromOffset(300, 46), UDim2.new(0.5, -150, 0, 56), K.PANEL, 0.25), 10)
	local oTxt = label(objetivo, "", UDim2.new(1, -16, 1, -4), UDim2.fromOffset(8, 2), Enum.Font.SourceSansBold, 15)
	oTxt.TextWrapped = true
	objetivo.Visible = false
	saga.botao = corner(button(K.titleO, "Modo Saga", UDim2.fromOffset(220, 54), UDim2.new(0.05, 0, 0.12, 314), K.COPPER), 27)
	saga.botao.TextColor3 = Color3.fromRGB(30, 18, 8)
	saga.botao.TextSize = 20

	-- marcador: uma coluna de luz no objetivo
	local marca = Instance.new("Part")
	marca.Name = "MarcadorDaSaga"
	marca.Anchored, marca.CanCollide, marca.CanQuery, marca.CanTouch, marca.CastShadow = true, false, false, false, false
	marca.Material = Enum.Material.Neon
	marca.Color = Color3.fromRGB(255, 214, 120)
	marca.Transparency = 0.55
	marca.Shape = Enum.PartType.Cylinder
	marca.Size = Vector3.new(30 * S, 0.5 * S, 0.5 * S)
	marca.Parent = K.world
	local function marcar(p)
		saga.alvo = p
		if p then
			marca.CFrame = CFrame.new(W(V(p.X, (chao(p.X, p.Z) + 15), p.Z))) * CFrame.Angles(0, 0, math.rad(90))
			marca.Transparency = 0.55
		else
			marca.Transparency = 1
		end
	end
	marcar(nil)

	-- ---------------------------------------------------------------- utilidades dos capítulos
	local function ponto(z, frac, prof)   -- um lugar na água, no lado e na profundidade pedidos
		for _ = 1, 30 do
			local zz = clamp(z + R(-4, 4), -430, 430)
			local x = cxAt(zz) + frac * hwAt(zz) + R(-1.5, 1.5)
			if H(x, zz) < prof then return V(x, math.max(H(x, zz) + 1.2, -2.2), zz) end
			frac = frac * 0.8
		end
		return V(cxAt(z), -2, z)
	end
	local function colocar(p, yaw)
		pl.pos = p
		pl.yaw = yaw or 0
	end
	local function floracao(t)   -- a floração podre já fechada sobre o rio
		K.setFase(3)
		K.setFaseT(t or 80)
		K.setBloom(0.92)   -- o tapete já fechado, sem esperar ele crescer
	end
	local function rioAberto(t)   -- a correnteza arrasta as plantas e mantém a água aberta
		K.setFase(1)
		K.setFaseT(t or 30)
		K.setBloom(0)
	end
	local function plano(p) return V(p.X, 0, p.Z) end
	local function dist(a, b) return V(a.X - b.X, 0, a.Z - b.Z).Magnitude end
	local function soberanaFunda()
		local melhor, md = nil, -1
		for _, p in ipairs(soberanasPos) do
			local h = H(p.X, p.Z)
			if h < -2.5 and math.abs(p.Z) < 400 and -h > md then melhor, md = p, -h end
		end
		return melhor or V(cxAt(90), H(cxAt(90), 90), 90)
	end

	-- ---------------------------------------------------------------- os capítulos
	local caps = {}
	-- ---------------------------------------------------------------- Episódio I: O Mundo das Tartarugas
	-- Um panorama, não a história de Rafael: o jogador é uma tartaruga-aligátor ancestral (~1,3 m) e cada
	-- capítulo é um salto no tempo, da semeadura até a Explosão Verde. Sem predadores: nada fere a tartaruga.
	local EP1 = "Episódio I · Bem-Vindo(a) a Kappa"
	local function ancestral(fome)
		saga.escala, saga.semPredadores = 0.3, true
		pl.fome = fome or 70
	end
	local function cardumeEm(i, p)   -- leva um cardume de Triops (Thrells) até um ponto
		local sc = schools[i]
		if not sc then return nil end
		sc.c, sc.tgt = p, p + V(R(-3, 3), 0, R(-3, 3))
		for _, f in ipairs(sc.fish) do f.alive, f.respawn = true, 0 end
		return sc
	end
	caps[#caps + 1] = {ep = EP1, t = "A chegada",
		txt = "A Terra semeou Kappa com um único vertebrado: a tartaruga-aligátor. Junto vieram Triops, monarcas, mariposas e algumas plantas de pântano. Nenhum peixe, nenhuma ave, nenhum predador, nenhum rival, e comida em toda parte. Os Triops nem sabem fugir.",
		obj = "Você é uma tartaruga-aligátor recém-chegada. Coma 3 Triops.",
		comeca = function()
			rioAberto(10)
			ancestral(60)
			local p = ponto(-345, 0, -2.5)
			colocar(p, 0)
			saga.presasIngenuas = true
			saga.cardume = cardumeEm(1, ponto(-333, 0.1, -2.5))
			saga.comidos = 0
		end,
		atualizar = function()
			if saga.cardume then marcar(saga.cardume.c) end
		end,
		evento = function(tipo, e)
			if tipo == "come" and e.sp == "threll" then
				saga.comidos = (saga.comidos or 0) + 1
				saga.objTexto = "Coma 3 Triops (" .. saga.comidos .. " de 3)."
				if saga.comidos >= 3 then
					saga.nota = "Comida demais, ninguém para disputá-la. As tartarugas-aligátor se espalham pelos rios e pântanos de Kappa e se multiplicam sem freio."
					return true
				end
			end
		end}
	caps[#caps + 1] = {ep = EP1, t = "A explosão",
		txt = "Gerações depois, a população cresceu até explorar todo o alimento disponível. Há tartarugas-aligátor em cada curva de rio, e os Triops aprenderam a fugir. O alimento começa a acabar: é o esgotamento, e a fome vai forçar as tartarugas a evoluir.",
		obj = "Os Triops daqui acabaram. Suba o rio até achar um cardume.",
		comeca = function()
			rioAberto(30)
			ancestral(35)
			local p = ponto(-330, 0, -2.5)
			colocar(p, 0)
			saga.presasIngenuas = false
			K.rig.criarAncestrais(8, p + V(0, 0, 10))   -- poucas: cada uma é um modelo inteiro
			local q = ponto(-215, 0.2, -2.5)
			saga.cardume = cardumeEm(2, q)
			saga.comidos = 0
		end,
		atualizar = function()
			local sc = saga.cardume
			if sc then
				marcar(sc.c)
				if (saga.etapa or 0) == 0 and dist(sc.c, pl.pos) < 14 then
					saga.etapa = 1
					saga.objTexto = "Um cardume! Coma 2 Triops antes que ele escape."
				end
			end
		end,
		evento = function(tipo, e)
			if tipo == "come" and e.sp == "threll" then
				saga.comidos = (saga.comidos or 0) + 1
				if saga.comidos >= 2 then
					saga.nota = "A primeira radiação: o ancestral se desfaz em especialistas. Caçadores de Triops, rápidos e de casco liso; emboscadores anões e gigantes, que usam a isca da língua para atrair outras tartarugas; pastadores gigantes; andarilhos de pernas colunares; escavadores de garras enormes. Todos ainda em água doce."
					return true
				end
			end
		end}
	caps[#caps + 1] = {ep = EP1, t = "A explosão dos Triops",
		txt = "Os Triops evoluem ordens de grandeza mais rápido que as tartarugas: em poucos meses nasce a geração seguinte. Conquistam o mar vazio e lá viram gigantes. Na água doce, onde dividem espaço com as tartarugas, se blindam, se agrupam e se escondem. A presa começa a virar rival.",
		obj = "Um Triops que \"virou tartaruga\": quebre a carapaça de uma Cúpula-do-lodo.",
		comeca = function()
			rioAberto(20)
			ancestral(45)
			saga.triops = true   -- daqui em diante já existem os Triops blindados
			colocar(ponto(-300, 0, -3), 0)
			local c = cupulas[2] or cupulas[1]
			if c then
				local q = ponto(-286, 0.15, -3.5)
				c.alive, c.respawn, c.hp = true, 0, 3
				c.pos = V(q.X, H(q.X, q.Z), q.Z)
				saga.presa = c
			end
		end,
		atualizar = function()
			if saga.presa and saga.presa.alive then marcar(saga.presa.pos) end
		end,
		evento = function(tipo, e)
			if tipo == "come" and e.sp == "cupula" then
				saga.nota = "Blindados de fundo, debulhadores, cardumes, predadores e escavadores de toca: na água doce os Triops ficam no meio da cadeia. No mar, sem competição, viram filtradores de 2 m e ceifadores do tamanho de tubarões. Alguns até pisam em terra firme."
				return true
			end
		end}
	caps[#caps + 1] = {ep = EP1, t = "A Grande Revoada",
		txt = "Sem pássaros nem morcegos, as borboletas e mariposas são os soberanos do céu. O inimigo delas é o clima: as mariposas esperam a tempestade passar; as monarcas fogem. Todo ano, bilhões de monarcas eclodem de casulos subterrâneos ao mesmo tempo.",
		obj = "Saia da água na margem marcada e espere o fim da tarde.",
		comeca = function()
			rioAberto(40)
			ancestral(70)
			saga.triops = true
			K.rig.hora = 16.6
			local z = -250
			local lado = 1
			local x = cxAt(z) + lado * (hwAt(z) - 3)
			colocar(V(x, math.max(chao(x, z) + 0.4, -1.2), z), math.pi / 2)
			saga.origem = V(cxAt(z) + lado * (hwAt(z) + 9), 0, z)
			saga.origem = V(saga.origem.X, chao(saga.origem.X, saga.origem.Z), saga.origem.Z)
			marcar(saga.origem)
			saga.etapa, saga.relogio = 0, 0
		end,
		atualizar = function(dt)
			if saga.etapa == 0 then
				if pl.mode == "terra" and dist(saga.origem, pl.pos) < 14 then
					saga.etapa, saga.relogio = 1, 0
					marcar(nil)
					K.rig.iniciarRevoada(saga.origem, 90)
					K.toast("O chão se mexe. Das tocas sobem monarcas: laranja, rosa, azul, verde, roxo. Várias espécies migram juntas, e a cor serve para reconhecer a própria.", 8)
					saga.objTexto = "A Grande Revoada."
				end
			else
				saga.relogio = saga.relogio + dt
				if saga.etapa == 1 and saga.relogio > 12 then
					saga.etapa = 2
					K.setFase(3)
					K.setFaseT(20)
					K.toast("A Explosão Verde: com muito CO2 e chuva sem fim, as plantas cobrem o planeta. Tapetes floridos fecham a água, e as taboas viram as primeiras florestas.", 8)
					saga.objTexto = "A Explosão Verde."
				end
				if saga.etapa == 2 then K.setBloom(math.min(0.9, (saga.relogio - 12) / 10)) end
				if saga.relogio > 24 then
					saga.nota = "Fim do Episódio I. As tartarugas dominam a água doce; o mar pertence aos Triops, o céu aos lepidópteros e a terra firme, em biomassa, às lagartas. Por enquanto, Kappa é um vasto mundo úmido, coberto por pântanos fétidos e assolado por tempestades gigantescas. Milhões de anos depois, numa curva do rio Merbos, nasce Rafael."
					return true
				end
			end
		end}
	-- ---------------------------------------------------------------- Episódio II: Bico & Garras
	caps[#caps + 1] = {ep = "Episódio II · Bico & Garras", t = "A curva do rio",
		txt = "Rafael nasceu na curva do rio e passou ali toda a sua curta vida. É um Ossipteroth ainda não adulto: mais de 4 m, quase uma tonelada, com uma cabeça colossal e um bico como um par duplo de alicates. A correnteza arrasta as plantas e mantém a água aberta: escura, turva e viva.",
		obj = "Esta curva do rio é de Rafael. Cace uma presa blindada: uma Cúpula-do-lodo.",
		comeca = function()
			rioAberto(20)
			local p = ponto(-345, 0, -3)
			colocar(p, 0)
			-- uma Cúpula-do-lodo no leito, um pouco à frente
			local c = cupulas[1]
			if c then
				local q = ponto(-325, 0.2, -3.5)
				c.alive, c.respawn, c.hp = true, 0, 2
				c.pos = V(q.X, H(q.X, q.Z), q.Z)
				saga.presa = c
			end
		end,
		atualizar = function()
			if saga.presa and saga.presa.alive then marcar(saga.presa.pos) end
		end,
		evento = function(tipo, e)
			if tipo == "come" and e.sp == "cupula" then
				saga.nota = "Presa blindada esmagada. É para isso que serve o bico: conforme as presas blindadas cresciam, a linhagem do Ossipteroth cresceu junto. A mordida dele é mais forte que a do crocodilo-de-água-salgada."
				return true
			end
		end}
	caps[#caps + 1] = {ep = "Episódio II · Bico & Garras", t = "Em terra",
		txt = "O Ossipteroth passa a maior parte do tempo na água, mas sai à terra para se aquecer e digerir. Em terra, só consegue se arrastar pela lama. Na margem desta curva vive um bando de Grandes Tambores-mordedores, onívoros do tamanho de um urso-negro, com garras enormes.",
		obj = "Suba à margem e aqueça-se ao sol.",
		comeca = function()
			rioAberto(40)
			local tb = tambores[1]
			local z = tb and tb.home.Z or -380
			local lado = (tb and tb.home.X > cxAt(z)) and 1 or -1
			local x = cxAt(z) + lado * (hwAt(z) - 4)
			colocar(V(x, math.max(chao(x, z) + 0.75, -1.2), z), (lado > 0) and math.pi / 2 or -math.pi / 2)
			saga.emTerra = 0
			marcar(V(cxAt(z) + lado * (hwAt(z) + 4), 0, z))
		end,
		atualizar = function(dt)
			if pl.mode == "terra" then saga.emTerra = (saga.emTerra or 0) + dt end
			local perto = false
			for _, tb in ipairs(tambores) do if tb.alive and dist(tb.pos, pl.pos) < 7 then perto = true end end
			if (saga.emTerra or 0) > 9 or (perto and (saga.emTerra or 0) > 1) then
				saga.nota = "Em terra para se aquecer, Rafael é confrontado por uma Tambor-mordedora. Depois, por várias. Uma mãe sozinha raramente o enfrentaria; em bando, e em terra, elas levam vantagem."
				return true
			end
		end}
	caps[#caps + 1] = {ep = "Episódio II · Bico & Garras", t = "Cercado",
		txt = "Na água, Rafael as mataria com facilidade. Em terra, rápidas e agressivas, as Tambor-mordedoras levam vantagem. As mães formam bandos fluidos e oportunistas, que atacam em grupo, como gaivotas. Rafael está ferido e cercado.",
		obj = "Ferido e cercado: arraste-se de volta para a água funda.",
		comeca = function()
			rioAberto(50)
			local tb = tambores[1]
			local z = tb and tb.home.Z or -380
			local lado = (tb and tb.home.X > cxAt(z)) and 1 or -1
			local x = cxAt(z) + lado * (hwAt(z) + 3)
			colocar(V(x, chao(x, z) + 0.5, z), (lado > 0) and -math.pi / 2 or math.pi / 2)
			pl.vida = 62
			-- o bando em volta, já perto
			local k = 0
			for _, t2 in ipairs(tambores) do
				if t2.home == (tb and tb.home) then
					k = k + 1
					local a = k * 2.1 + 0.4
					local p = V(x + lado * (2.5 + math.cos(a) * 1.5), 0, z + math.sin(a) * 3.5)
					t2.pos = V(p.X, chao(p.X, p.Z), p.Z)
					t2.flee, t2.cool, t2.hp, t2.alive = 0, 0.8 + k * 0.4, 30, true
				end
			end
			marcar(V(cxAt(z) + lado * (hwAt(z) * 0.55), 0, z))
		end,
		atualizar = function()
			if pl.mode == "agua" and H(pl.pos.X, pl.pos.Z) < -2.2 then
				saga.nota = "Ferido, Rafael foge. O bando segue o rastro dele por quilômetros pela margem e o impede de voltar à terra. É hora de encontrar um novo lar.\n\nFim do Episódio II."
				return true
			end
		end}
	-- ---------------------------------------------------------------- Episódio III: As Tartarugas-Ilha
	caps[#caps + 1] = {ep = "Episódio III · As Tartarugas-Ilha", t = "Três dias depois",
		txt = "Três dias depois do exílio, os ferimentos foram leves e Rafael se recupera bem. Ele chega a um trecho largo e lento do rio, de água cheia de sedimento. Rafael é excepcionalmente curioso para uma tartaruga: seus ancestrais perseguiam presas ativamente.",
		obj = "Rafael está curioso. Persiga um cardume de Thrells.",
		comeca = function()
			rioAberto(60)
			local alvoN = nohus[2] or nohus[1]
			local z = alvoN and alvoN.pos.Z - 30 or -160
			colocar(ponto(z, 0, -3), 0)
			local sc = schools[1]
			if sc then
				local q = ponto(z + 18, 0.15, -3)
				sc.c = V(q.X, -1.8, q.Z)
				sc.tgt = V(q.X, -1.8, q.Z + 10)
				for _, f in ipairs(sc.fish) do f.alive = true f.respawn = 0 end
				saga.cardume = sc
			end
		end,
		atualizar = function()
			local sc = saga.cardume
			if sc then
				marcar(sc.c)
				for _, f in ipairs(sc.fish) do
					if f.alive and f.pos and (f.pos - pl.pos).Magnitude < 3.2 then
						saga.nota = "Os Thrells se espalham num clarão de cobre e ferro: o brilho vem de cristais microscópicos na carapaça, e confunde predadores como o reflexo dos peixes prateados. Rafael os ataca sem intenção predatória real. Talvez esteja brincando."
						return true
					end
				end
			end
		end,
		evento = function(tipo, e)
			if tipo == "come" and e.sp == "threll" then
				saga.nota = "Um Threll, pequeno demais para matar a fome de um Ossipteroth. Rafael os persegue sem intenção predatória real. Talvez esteja brincando."
				return true
			end
		end}
	caps[#caps + 1] = {ep = "Episódio III · As Tartarugas-Ilha", t = "A ilha viva",
		txt = "Entre os Thrells passa um estranho caçador de pescoço de cobra, ágil, atrás das presas pequenas e velozes. Rafael o segue. Logo à frente, algo do tamanho de um barco flutua quase submerso, com um jardim de orquídeas no casco.",
		obj = "Siga o caçador de pescoço de cobra.",
		comeca = function()
			rioAberto(70)
			local femea, macho = nil, nil
			for _, e in ipairs(nohus) do
				if not e.macho and e.par == (nohus[3] or nohus[1]) then femea, macho = e, e.par end
			end
			femea = femea or nohus[2]
			macho = macho or nohus[1]
			saga.femea, saga.macho, saga.seguiu, saga.etapa = femea, macho, 0, 1
			colocar(ponto(macho.pos.Z - 28, 0.2, -3), 0)
			femea.pos = V(pl.pos.X + 3, -1.6, pl.pos.Z + 8)
		end,
		atualizar = function(dt)
			local f, m = saga.femea, saga.macho
			if not (f and m) then return end
			if saga.etapa == 1 then
				marcar(f.pos)
				if (f.pos - pl.pos).Magnitude < 11 then saga.seguiu = saga.seguiu + dt end
				if saga.seguiu > 8 then
					saga.etapa = 2
					K.toast("O caçador é uma fêmea de Nohu: pequena e ágil, com até 2 m. E o parceiro dela está logo ali.", 6)
					saga.objTexto = "Aproxime-se do macho de Nohu: a ilha viva."
				end
			else
				marcar(m.pos)
				if dist(m.pos, pl.pos) < 15 then
					saga.nota = "Um macho de Nohu, até 5 toneladas: um ecossistema inteiro sobre e sob o corpo, com orquídeas no casco e Thrells na cortina de plantas. As fêmeas têm o tamanho ideal para serem presas de Rafael, mas, com os machos enormes por perto, ele não arrisca. As presas protegidas, ele não alcança; as desprotegidas são rápidas e pequenas demais. O lugar não serve: Rafael terá que procurar um novo lar.\n\nFim do Episódio III."
					return true
				end
			end
		end}
	caps[#caps + 1] = {ep = "Episódio VI · Rastro de Morte", t = "Faminto",
		txt = "Desde que foi expulso de casa, Rafael teve pouco sucesso na caça: quase duas semanas sem uma refeição de verdade. No calor de Kappa, o metabolismo acelerado cobra caro. O rio estreita, a correnteza para e a luz some: as plantas se fecham acima dele.",
		obj = "Rafael está faminto. Encontre uma presa e coma.",
		comeca = function()
			floracao(70)
			colocar(ponto(-285, -0.3, -2.5), 0)
			pl.fome = 18
		end,
		evento = function(tipo, e)
			if tipo == "come" then
				if e.sp == "broad" then
					saga.nota = "A presa nadava de forma errática: doente, e por isso fácil. Ao esmagá-la, Rafael sente o gosto de veneno. Caiu numa armadilha de flores, como no botulismo das aves: cada carcaça envenenada atrai a próxima vítima."
				else
					saga.nota = "Uma refeição, enfim. Mas o túmulo verde está só começando: a floração desta vez é de Lírios-Lança, Soberanas do Pântano e Miriofilos de Gavinhas."
				end
				return true
			end
		end}
	caps[#caps + 1] = {ep = "Episódio VI · Rastro de Morte", t = "Quase afogado",
		txt = "O mesmo metabolismo acelerado encurta o tempo que um réptil aguenta submerso. O tapete fechou a superfície e o fôlego está acabando. Algumas centenas de metros adiante há uma abertura quase perfeitamente circular. Não pode ser natural.",
		obj = "O fôlego está acabando. Ache uma abertura no tapete e respire.",
		comeca = function()
			floracao(90)
			local gm = gulmars[1]
			saga.ninho = gm.home
			colocar(ponto(gm.home.Z - 22, 0, -2.5), 0)
			pl.ar = 42
			marcar(V(gm.home.X, 0, gm.home.Z))
		end,
		atualizar = function()
			local n = saga.ninho
			if pl.pos.Y > -0.6 and H(pl.pos.X, pl.pos.Z) < -0.7 then   -- respirou: em qualquer abertura
				if n and V(pl.pos.X - n.X, 0, pl.pos.Z - n.Z).Magnitude > 9 then
					saga.nota = "Ar! Rafael abriu caminho até a superfície. Mais adiante, uma abertura quase perfeitamente circular: obra de uma Gulmar, que faz o ninho no topo dos tapetes mais altos e mantém os buracos de respiração. No túmulo verde, todo o ar precisa vir de cima."
					return true
				end
				saga.nota = saga.nota or "Ar! A abertura é obra de uma Gulmar, que faz o ninho no topo dos tapetes mais altos e mantém os buracos de respiração. No caminho, as Lagartas-Larva-de-Bolha mergulhavam para os sinos de seda: no túmulo verde, todo o ar precisa vir de cima."
				return true
			end
		end}
	caps[#caps + 1] = {ep = "Episódio VI · Rastro de Morte", t = "O ataque",
		txt = "As toxinas da água protegem as Gulmares dos predadores. Da maioria deles. Quando a Gulmar está no alto do tapete, fica vulnerável. Mas é uma atitude perigosa: ela acumula toxinas no fígado e no intestino. Basta morder o ponto errado.",
		obj = "Ataque a Gulmar no alto do tapete, rompendo-o por baixo.",
		comeca = function()
			floracao(90)
			local gm = gulmars[1]
			gm.state, gm.t = "topo", 60
			colocar(ponto(gm.home.Z - 10, 0, -2.5), 0)
			marcar(V(gm.home.X + 1.8, 0, gm.home.Z))
		end,
		evento = function(tipo, e)
			if tipo == "come" and e.sp == "gulmar" and not e.kid then
				saga.nota = "Rafael irrompe do tapete e agarra a Gulmar no topo da vegetação, como um urso-polar num buraco do gelo. \"Nas vias navegáveis do Rio Mybos, a complacência é mortal.\"\n\nFim do Episódio VI."
				return true
			end
		end}
	caps[#caps + 1] = {ep = "Episódio VII · A Maior Tartaruga", t = "O labirinto de raízes",
		txt = "Rafael atravessa um labirinto de raízes pretas e roxas das Soberanas do Pântano. As gavinhas o prendem e ele não consegue nadar. As nadadeiras ainda têm as garras curvas dos ancestrais: com elas, ele rasteja pelo fundo, como a tartaruga-aligátor.",
		obj = "Preso nas raízes, não dá para nadar: rasteje pelo fundo até sair do labirinto.",
		comeca = function()
			floracao(90)
			local sb = soberanaFunda()
			saga.labirinto = sb
			local lado = (sb.Z > 0) and -1 or 1
			colocar(V(sb.X, chao(sb.X, sb.Z + lado * 10) + 0.7, sb.Z + lado * 10), (lado > 0) and math.pi or 0)
			pl.ar = 100
			saga.saida = V(sb.X, 0, sb.Z - lado * 12)
			marcar(saga.saida)
			if K.enfeitarLabirinto then K.enfeitarLabirinto(sb) end
		end,
		atualizar = function()
			local sb = saga.labirinto
			local dentro = sb and V(pl.pos.X - sb.X, 0, pl.pos.Z - sb.Z).Magnitude < 13
			saga.rasteja = dentro
			saga.inicio = saga.inicio or pl.pos
			local s2 = saga.saida
			local andou = V(pl.pos.X - saga.inicio.X, 0, pl.pos.Z - saga.inicio.Z).Magnitude > 8
			if (s2 and V(pl.pos.X - s2.X, 0, pl.pos.Z - s2.Z).Magnitude < 3) or (not dentro and andou) then
				saga.inicio = nil
				saga.rasteja = false
				saga.nota = "Fora do labirinto. Paralelo real: a tartaruga-de-nariz-de-porco, que tem nadadeiras com garras. Mas alguma coisa grande se esconde sob as cortinas de raízes."
				return true
			end
		end}
	caps[#caps + 1] = {ep = "Episódio VII · A Maior Tartaruga", t = "Perto demais",
		txt = "O Glorm, o maior dos carniceiros, se esconde sob as cortinas de raízes. Quase do tamanho do Rafael, meia tonelada mais pesado, peito largo e patas de hipopótamo. Sempre curioso, Rafael chega perto demais.",
		obj = "Aproxime-se do Glorm e morda-o.",
		comeca = function()
			floracao(90)
			local sb = soberanaFunda()
			local g = glorms[1]
			local gp = ponto(sb.Z + 6, 0, -3)
			g.pos, g.home, g.alvo, g.estado, g.t, g.cool = V(gp.X, chao(gp.X, gp.Z), gp.Z), V(gp.X, 0, gp.Z), V(gp.X, 0, gp.Z), "esconde", 999, 3
			colocar(ponto(sb.Z - 10, 0, -2.5), (sb.Z + 6 > sb.Z - 10) and 0 or math.pi)
			saga.glorm = g
		end,
		atualizar = function()
			local g = saga.glorm
			if g then marcar(g.pos) end
		end,
		evento = function(tipo, e)
			if tipo == "mordeGlorm" then
				saga.nota = "A mordida de Rafael empurra o necrófago para a escuridão. Na confusão, ele se enrosca nas gavinhas mortais do Miriofilo, espremido entre o peso da vegetação e uma enorme pedra lisa."
				return true
			end
		end}
	caps[#caps + 1] = {ep = "Episódio VII · A Maior Tartaruga", t = "Preso",
		txt = "Quanto mais se debate, mais se enrosca. A luta esgotou o oxigênio e não há nenhuma abertura à vista. Rafael corre sério risco de se afogar. Algo enorme se aproxima pelo leito.",
		obj = "Preso nas gavinhas. Debater-se gasta fôlego: espere.",
		comeca = function()
			floracao(110)
			-- o lugar fica na trilha da Chulnogroth, à frente dela
			local z = clamp(chul.z + 45 * chul.dir, -400, 400)
			if math.abs(z) > 395 then chul.dir = -chul.dir z = clamp(chul.z + 45 * chul.dir, -400, 400) end
			local x = cxAt(z) + (chul.off or 0) + ((chul.lado or 1) > 0 and -4 or 4)
			colocar(V(x, chao(x, z) + 0.75, z), 0)
			pl.ar = 75
			saga.preso = true
			saga.chulAlvoZ = z
			if K.pedraLisa then K.pedraLisa(V(x + 2.6, 0, z + 0.5)) end
			marcar(nil)
		end,
		atualizar = function(dt)
			if saga.debatendo then pl.ar = math.max(0, pl.ar - dt * 4) end   -- debater-se gasta fôlego
			local hp = chul.headPos
			if hp and V(hp.X - pl.pos.X, 0, hp.Z - pl.pos.Z).Magnitude < 11 then
				K.clearAround(pl.pos.X, pl.pos.Z, 9, 60)
				saga.preso = false
				saga.chulAlvoZ = nil
				saga.nota = "A Chulnogroth pasta: arranca o tapete e as gavinhas em volta, sem nem perceber o Rafael. A luz entra, e com ela o ar. Ao longo destes episódios, Rafael foi salvo duas vezes sem que ninguém soubesse: pelos buracos da Gulmar e pela Chulnogroth."
				return true
			end
		end}
	caps[#caps + 1] = {ep = "Episódio VII · A Maior Tartaruga", t = "Engenheiros do ecossistema",
		txt = "Com comida suficiente, um grupo de Chulnogroths e Urfas limpa toda uma seção do rio, desfazendo o emaranhado de aguapé e dando uma chance a outras formas de vida. E, não menos importante, abre uma rota de fuga para um predador de topo errante.",
		obj = "Siga a Chulnogroth e os Urfa rio abaixo, até as águas abertas.",
		comeca = function()
			floracao(110)
			chul.dir = 1
			saga.fimZ = math.min(ZMAX - 45, chul.z + 110)   -- as águas abertas, uns 110 m rio abaixo
			saga.chulAlvoZ = saga.fimZ + 30
			local z = clamp(chul.z - 12, -430, 380)
			colocar(ponto(z, 0, -2.5), 0)
			marcar(V(cxAt(saga.fimZ), 0, saga.fimZ))
		end,
		atualizar = function(dt)
			local hp = chul.headPos
			saga.limpaT = (saga.limpaT or 0) - dt
			if hp and saga.limpaT <= 0 then saga.limpaT = 0.5 K.clearAround(hp.X, hp.Z, 8, 60) end   -- a titã e os Urfa abrem caminho
			if pl.pos.Z > (saga.fimZ or ZMAX - 45) then
				saga.chulAlvoZ = nil
				saga.fim = true
				saga.nota = "Águas abertas. Assim termina a Saga de Rafael: um predador de topo errante, que sobreviveu ao túmulo verde graças a quem nem sabia que ele estava lá."
				return true
			end
		end}
	saga.caps = caps

	-- ---------------------------------------------------------------- fluxo
	local function mostrarCartao(i, depois)
		local c = caps[i]
		cEp.Text = c.ep .. "  ·  Capítulo " .. i .. " de " .. #caps
		cTit.Text = c.t
		cTxt.Text = c.txt
		cGo.Text = "Começar"
		saga.aoOk = depois
		K.titleO.Visible = false
		cartao.Visible = true
		K.setState("cartaoSaga")
	end
	local function fimDeCapitulo(i)
		local c = caps[i]
		cEp.Text = c.ep .. "  ·  Capítulo " .. i .. " concluído"
		cTit.Text = c.t
		cTxt.Text = saga.nota or ""
		saga.nota = nil
		local ultimo = i >= #caps
		cGo.Text = ultimo and "Fim da saga" or "Próximo capítulo"
		saga.aoOk = function()
			if ultimo then
				saga.ativa = false
				saga.fim = true
				K.salvar()
				K.toTitle()
			else
				saga.iniciar(i + 1)
			end
		end
		cartao.Visible = true
		K.setState("cartaoSaga")
	end
	cGo.MouseButton1Click:Connect(function()
		cartao.Visible = false
		local f = saga.aoOk
		saga.aoOk = nil
		if f then f() end
	end)
	cSair.MouseButton1Click:Connect(function()
		cartao.Visible = false
		saga.sair()
		objetivo.Visible = false
		marcar(nil)
		K.toTitle()
	end)

	function saga.iniciar(i)
		i = clamp(i or 1, 1, #caps)
		saga.ativa, saga.cap = true, i
		saga.alcancado = math.max(saga.alcancado, i)
		saga.preso, saga.rasteja, saga.chulAlvoZ, saga.glorm, saga.nota, saga.inicio = false, false, nil, nil, nil, nil
		saga.presa, saga.cardume, saga.femea, saga.macho, saga.etapa, saga.emTerra, saga.objTexto = nil, nil, nil, nil, nil, nil, nil
		saga.escala, saga.semPredadores, saga.presasIngenuas, saga.comidos, saga.origem, saga.relogio = nil, nil, nil, nil, nil, nil
		saga.triops = nil
		if K.rig then K.rig.limparAncestrais() K.rig.limparRevoada() end
		marcar(nil)
		K.salvar()
		mostrarCartao(i, function()
			K.startGame(false)
			saga.ativa, saga.cap = true, i
			caps[i].comeca()
			oTxt.Text = caps[i].obj
			objetivo.Visible = true
			K.setState("jogo")
		end)
	end
	function saga.reiniciar() saga.iniciar(saga.cap) end
	function saga.sair()
		saga.ativa = false
		saga.escala, saga.semPredadores, saga.presasIngenuas, saga.triops = nil, nil, nil, nil
		if K.rig then K.rig.limparAncestrais() K.rig.limparRevoada() end
		saga.preso, saga.rasteja, saga.chulAlvoZ = false, false, nil
		objetivo.Visible = false
		marcar(nil)
	end
	-- chamado todo quadro durante o jogo
	function saga.atualizar(dt)
		if not saga.ativa or K.getState() ~= "jogo" then return end
		local c = caps[saga.cap]
		local txt = saga.objTexto or c.obj
		if saga.alvo then
			local d = V(saga.alvo.X - pl.pos.X, 0, saga.alvo.Z - pl.pos.Z).Magnitude
			txt = txt .. string.format("  (%d m)", math.floor(d + 0.5))
		end
		oTxt.Text = txt
		if c.atualizar and c.atualizar(dt) then
			objetivo.Visible = false
			marcar(nil)
			saga.alcancado = math.max(saga.alcancado, saga.cap + 1)
			fimDeCapitulo(saga.cap)
		end
	end
	function saga.evento(tipo, e)
		if not saga.ativa or K.getState() ~= "jogo" then return end
		local c = caps[saga.cap]
		if c.evento and c.evento(tipo, e) then
			objetivo.Visible = false
			marcar(nil)
			saga.alcancado = math.max(saga.alcancado, saga.cap + 1)
			-- o cartão espera um instante, para a cena acontecer
			task.delay(1.2, function() if saga.ativa then fimDeCapitulo(saga.cap) end end)
		end
	end
	-- movimento do Rafael durante a saga: preso (não sai do lugar) ou rastejando (lento, no fundo)
	function saga.movimento(x0, z0, nx, ny, nz, dt)
		if not saga.ativa then return nx, ny, nz end
		saga.debatendo = math.abs(nx - x0) + math.abs(nz - z0) > 1e-3
		if saga.preso then
			return x0 + (nx - x0) * 0.04, math.min(ny, chao(x0, z0) + 0.9), z0 + (nz - z0) * 0.04
		end
		if saga.rasteja then
			local x, z = x0 + (nx - x0) * 0.25, z0 + (nz - z0) * 0.25
			return x, chao(x, z) + 0.7, z
		end
		return nx, ny, nz
	end
	function saga.progresso() return {cap = saga.alcancado, fim = saga.fim, v = 3} end
	function saga.carregar(d)
		if type(d) ~= "table" then return end
		local cap = math.floor(tonumber(d.cap) or 1)
		if d.v == 2 then cap = cap + 4   -- salvamento de antes do Episódio I (4 capítulos no começo)
		elseif d.v ~= 3 and (cap > 1 or d.fim == true) then cap = cap + 9 end   -- de antes dos Episódios I, II e III
		saga.alcancado = clamp(cap, 1, #caps)
		saga.fim = d.fim == true
	end
	-- o botão da tela inicial: continua do capítulo alcançado (ou recomeça, depois do fim)
	saga.botao.MouseButton1Click:Connect(function()
		if not workspace:GetAttribute("TerrenoPronto") then return end
		if saga.fim and saga.alcancado >= #caps then saga.alcancado = 1 end
		saga.iniciar(saga.alcancado)
	end)
	function saga.textoBotao()
		if saga.alcancado > 1 and not (saga.fim and saga.alcancado >= #caps) then
			saga.botao.Text = "Saga: capítulo " .. saga.alcancado
		else
			saga.botao.Text = "Modo Saga"
		end
	end
	return saga
end
