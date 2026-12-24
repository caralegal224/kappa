"""Teste de fumaça do cliente do Roblox, fora do Roblox.

Roda src/client/Kappa.client.lua (com os módulos) no interpretador `luau`, sobre o Roblox simulado
de tools/simulador/roblox.luau. Cria modelos falsos da loja e das criaturas (com as mesmas peças e
medidas que o jogo espera), aperta "Jogar" e passa pelas quatro fases do rio. Falha se aparecer
qualquer erro de Lua ou se o painel vermelho de diagnóstico do jogo aparecer.

Uso:  python3 tools/testar.py            (procura o luau no PATH ou na variável LUAU)
      python3 tools/testar.py --rapido   (só o começo do jogo)
O luau: https://github.com/luau-lang/luau/releases (luau-ubuntu.zip).
"""
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLIENTE = os.path.join(ROOT, "src/client/Kappa.client.lua")
MODULOS = sorted(glob.glob(os.path.join(ROOT, "src/client/Kappa/*.lua")))
SIMULADO = os.path.join(ROOT, "tools/simulador/roblox.luau")

# modelos da loja: só importam o tipo e ter peças
LOJA = ["taboa", "junco", "lenhosa", "cipo", "carcaca", "folha", "rocha", "arvore", "lirio_loja", "grama", "grama_alta", "caule", 
        "vitoria", "raiz", "gavinha", "folha_leve", "capim"]
# criaturas: tipo -> tabelas de medidas no código (nome -> centro em metros)
CRIATURAS = {"rafael": ["RAFAEL_CENTROS"], "tambor": ["TAMBOR_CENTROS"], "gulmar": ["GULMAR_CENTROS"],
             "chul": ["CHUL_CENTROS"], "threll": ["THRELL_C"], "broad": ["BROAD_C"], "urfa": ["URFA_C"],
             "asa": ["ASA_C"], "cupula": ["CUPULA_C"], "nohu": ["NOHU_M", "NOHU_F"], "mariposa": ["MARIPOSA_C"],
             "glorm": ["GLORM_C"], "lagarta": ["LAGARTA_C"], "monarca": ["MONARCA_C"]}


def longa(s):
    n = 1
    while ("]" + "=" * n + "]") in s:
        n += 1
    return "[" + "=" * n + "[" + s + "]" + "=" * n + "]"


def tabelas(fonte):
    """Lê as tabelas rig.X = { Nome = V(x, y, z), ... } do código."""
    out = {}
    for m in re.finditer(r"rig\.([A-Z_]+)\s*=\s*\{([^{}]*)\}", fonte):
        pares = re.findall(r"(\w+)\s*=\s*V\(\s*([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)", m.group(2))
        if pares:
            out[m.group(1)] = [(n, float(x), float(y), float(z)) for n, x, y, z in pares]
    return out


def lua_modelo(tipo, pecas):
    linhas = [f'do local m = SIM.Instance.new("Model") m.Name = "{tipo}" m:SetAttribute("tipo", "{tipo}")']
    for n, x, y, z in pecas:
        linhas.append(f'local p = SIM.Instance.new("MeshPart") p.Name = "{n}" p.Size = SIM.Vector3.new(1.2, 0.8, 1.5) '
                      f'p.CFrame = SIM.CFrame.new({x * 3}, {y * 3}, {z * 3}) p.Parent = m')
    linhas.append("m.Parent = pasta end")
    return "\n".join(linhas)


def main():
    luau = os.environ.get("LUAU") or shutil.which("luau")
    if not luau:
        sys.exit("não achei o luau: instale (veja o topo deste arquivo) ou defina LUAU=/caminho/luau")
    rapido = "--rapido" in sys.argv
    fonte = open(CLIENTE, encoding="utf-8").read()
    todos = fonte + "".join(open(p, encoding="utf-8").read() for p in MODULOS)
    tab = tabelas(todos)
    modelos = []
    for t in LOJA:
        modelos.append(lua_modelo(t, [("Folha", 0, 0.3, 0), ("Haste", 0.4, 0.6, 0.1), ("Ponta", -0.5, 0.8, 0)]))
    for t, nomes in CRIATURAS.items():
        pecas = [p for n in nomes for p in tab.get(n, [])]
        # arquivos com variantes: o nome de cada peça leva o sufixo da pelagem ou da espécie
        sufixos = {"urfa": ("bege", "cinza"), "threll": ("cobre", "ferroso", "patinado", "esmeralda")}.get(t)
        if sufixos:
            pecas = [(n + "_" + sf, x, y, z) for sf in sufixos for n, x, y, z in pecas]
        if not pecas:
            sys.exit(f"tabela de medidas de {t} não encontrada no código: {nomes}")
        modelos.append(lua_modelo(t, pecas))
    blu = [("Cabeca", 0, 0.404, 2.778), ("Cauda", 0, 0.548, -2.84), ("Sifao", 0, 0.49, -3.47)]
    for i in range(1, 15):
        blu += [(f"Seg{i:02d}", 0, 0.436, 2.2 - (i - 1) * 0.36), (f"Pernas{i:02d}", 0, 0.23, 2.2 - (i - 1) * 0.36)]
    modelos.append(lua_modelo("blundrith", blu))
    bor = [(f"{p}_{e}", x, 0.02, z) for e in ("jade", "cobalto", "cobre") for p, x, z in (("Corpo", 0, 0), ("AsaE", -0.19, -0.02), ("AsaD", 0.19, -0.02))]
    modelos.append(lua_modelo("borboleta", bor))
    # a Cúpula: as patas são montadas num laço no código
    cup = [p for p in modelos if '"cupula"' in p]
    pat = [(f"Pata{l}{k}", sx * 0.81, 0.054, 0.6033 - (k - 1) * 0.17) for k in range(1, 9) for l, sx in (("E", -1), ("D", 1))]
    modelos[modelos.index(cup[0])] = lua_modelo("cupula", tab["CUPULA_C"] + pat)

    mods = ",\n".join("{%s, %s}" % (longa(os.path.basename(p)[:-4]), longa(open(p, encoding="utf-8").read())) for p in MODULOS)
    duracao = 40 if rapido else 470
    pacote = f"""
local SIM = (function() {open(SIMULADO, encoding="utf-8").read()} end)()
-- o que o servidor faria: terreno pronto, remotos do salvamento, modelos na ReplicatedStorage
local rem = SIM.Instance.new("Folder") rem.Name = "KappaRemotes"
local c = SIM.Instance.new("RemoteFunction") c.Name = "Carregar" c.Parent = rem
local s = SIM.Instance.new("RemoteEvent") s.Name = "Salvar" s.Parent = rem
rem.Parent = SIM.ReplicatedStorage
local pasta = SIM.Instance.new("Folder") pasta.Name = "ModelosKappa"
{chr(10).join(modelos)}
pasta.Parent = SIM.ReplicatedStorage
SIM.workspace:SetAttribute("TerrenoPronto", true)
SIM.workspace:SetAttribute("KappaTeste", true)
SIM.workspace:SetAttribute("ModelosProntos", true)
SIM.workspace:SetAttribute("ArvoresVariantes", 1)
local t0 = os.clock()
SIM.script("LocalScript", "Kappa", {longa(fonte)}, {{ {mods} }}, SIM.pscripts)
local function relatorio(etapa)
	local diag = SIM.textosVisiveis("KappaDiagnostico")
	if #SIM.erros > 0 or #diag > 0 then
		print("FALHOU em: " .. etapa)
		for _, e in ipairs(SIM.erros) do print(e) end
		for _, d in ipairs(diag) do print("painel de erro do jogo: " .. d) end
		error("FALHOU", 0)
	end
	print(string.format("ok: %s (relógio %.0f s, %.1f s de CPU)", etapa, SIM.clock, os.clock() - t0))
end
SIM.rodar(3) relatorio("carregar e montar o mundo")
assert(SIM.clicar("Jogar"), "não achei o botão Jogar")
SIM.rodar(20, 1 / 20) relatorio("primeiros 20 s de jogo")
do   -- Rafael crescendo: refeições com a barriga cheia o levam ao tamanho de colosso
	local K = SIM.shared.Kappa
	K.pl.fome = 90
	for _ = 1, 45 do K.rig.crescer(42) end
	SIM.rodar(2, 1 / 20)
	assert(K.rig.tam() > 1.29 and K.rig.estagio(K.pl.cresc) == #K.rig.ESTAGIOS, "Rafael não cresceu: tamanho " .. K.rig.tam())
	relatorio("Rafael cresceu até colosso")
end
SIM.rodar({duracao}, 1 / 10) relatorio("o ciclo do rio ({duracao} s: rio aberto, calmaria, floração, furacão)")
-- Modo Saga: cada capítulo começa; os que dependem da simulação são cumpridos de verdade
do
	local K = SIM.shared.Kappa
	assert(K and K.rig.saga, "a saga não carregou")
	local saga = K.rig.saga
	for i = 1, #saga.caps do
		SIM.clicar("Tela inicial") SIM.rodar(0.5)
		saga.iniciar(i) SIM.rodar(0.5)
		assert(SIM.clicar("Começar"), "cartão do capítulo " .. i .. " sem botão Começar")
		SIM.rodar(3, 1 / 20) relatorio("saga: capítulo " .. i .. " (" .. saga.caps[i].t .. ")")
		assert(saga.ativa and saga.cap == i, "o capítulo " .. i .. " não ficou ativo")
	end
	-- capítulo 6: o Rafael fica preso até a Chulnogroth chegar e o soltar
	SIM.clicar("Tela inicial") SIM.rodar(0.5)
	local function capDe(t) for i, c in ipairs(saga.caps) do if c.t == t then return i end end error("capítulo " .. t .. " não existe") end
	saga.iniciar(capDe("Preso")) SIM.rodar(0.5) SIM.clicar("Começar")
	K.pl.ar = 100
	local solto = false
	for _ = 1, 120 do
		SIM.rodar(0.5, 1 / 20)
		K.pl.ar = 100
		if not saga.preso then solto = true break end
	end
	assert(solto, "capítulo 6: a Chulnogroth não chegou até o Rafael em 60 s")
	relatorio("saga: a Chulnogroth solta o Rafael")
	SIM.rodar(2) assert(SIM.clicar("Próximo capítulo"), "capítulo 6 terminou sem o cartão de fim")
	SIM.rodar(0.5) SIM.clicar("Começar") SIM.rodar(2, 1 / 20) relatorio("saga: o capítulo seguinte ao Preso")
	-- capítulo 7 até o fim: o Rafael chega às águas abertas
	K.pl.pos = SIM.Vector3.new(K.pl.pos.X, -1, saga.fimZ + 2)
	SIM.rodar(1, 1 / 20)
	assert(SIM.clicar("Fim da saga"), "capítulo 7 não terminou nas águas abertas")
	SIM.rodar(1) relatorio("saga: fim")
	assert(saga.fim and not saga.ativa, "a saga não ficou concluída")
	-- capítulo 2: respirar na abertura da Gulmar conclui
	saga.iniciar(capDe("Quase afogado")) SIM.rodar(0.5) SIM.clicar("Começar") SIM.rodar(1, 1 / 20)
	K.pl.pos = SIM.Vector3.new(saga.ninho.X, -0.4, saga.ninho.Z)
	SIM.rodar(1, 1 / 20)
	assert(SIM.clicar("Próximo capítulo"), "capítulo 2 não terminou ao respirar na abertura")
	SIM.rodar(0.5) relatorio("saga: Quase afogado concluído")
	-- Episódio II: cercado em terra, o Rafael volta para a água funda
	saga.iniciar(capDe("Cercado")) SIM.rodar(0.5) SIM.clicar("Começar") SIM.rodar(2, 1 / 20)
	local agua = saga.alvo
	K.pl.pos = SIM.Vector3.new(agua.X, -2.5, agua.Z)
	SIM.rodar(1, 1 / 20)
	assert(SIM.clicar("Próximo capítulo"), "Cercado não terminou ao voltar para a água funda")
	SIM.rodar(0.5) relatorio("saga: Cercado concluído")
	-- Episódio III: seguir a fêmea de Nohu e chegar ao macho
	saga.iniciar(capDe("A ilha viva")) SIM.rodar(0.5) SIM.clicar("Começar")
	local fim3 = false
	for _ = 1, 80 do
		SIM.rodar(0.25, 1 / 20)
		local alvo = (saga.etapa == 1) and saga.femea.pos or saga.macho.pos
		K.pl.pos = SIM.Vector3.new(alvo.X + 4, -1.5, alvo.Z - 4)
		if SIM.clicar("Próximo capítulo") then fim3 = true break end
	end
	assert(fim3, "A ilha viva não terminou ao seguir a fêmea e chegar ao macho")
	relatorio("saga: A ilha viva concluída")
	-- Episódio I: a tartaruga ancestral é pequena; na margem, a Grande Revoada e a Explosão Verde
	saga.iniciar(capDe("A explosão")) SIM.rodar(0.5) SIM.clicar("Começar") SIM.rodar(2, 1 / 20)
	assert(K.rig.tam() < 0.4 and #K.rig.epI.ancestrais > 0, "Episódio I: sem a tartaruga pequena ou sem as ancestrais")
	assert(K.rig.semeadura and K.rig.eraChave == 1, "Episódio I: o mundo não voltou à semeadura")
	local vis = 0
	for _, e in ipairs(K.ents) do if e.m and e.m.model and e.m.model.Parent ~= nil and e.sp ~= "threll" and e.sp ~= "lirio" then vis = vis + 1 print("visivel na semeadura:", e.sp, e.m.visible) end end
	assert(vis == 0, "Episódio I: " .. vis .. " criaturas posteriores ainda visíveis")
	relatorio("saga: A explosão (ancestrais nadando)")
	saga.iniciar(capDe("A Grande Revoada")) SIM.rodar(0.5) SIM.clicar("Começar") SIM.rodar(1, 1 / 20)
	local fimR = false
	for _ = 1, 70 do
		K.pl.pos = SIM.Vector3.new(saga.origem.X - 3, saga.origem.Y + 0.3, saga.origem.Z)
		SIM.rodar(0.5, 1 / 20)
		if SIM.clicar("Próximo capítulo") then fimR = true break end
	end
	assert(fimR, "A Grande Revoada não terminou com o Rafael na margem")
	relatorio("saga: A Grande Revoada concluída")
	SIM.rodar(0.5) SIM.clicar("Começar") SIM.rodar(1, 1 / 20)
	assert(K.rig.tam() == 1 and #K.rig.epI.ancestrais == 0, "o Episódio II não voltou ao Rafael juvenil")
	SIM.rodar(0.5, 1 / 20)
	assert(not K.rig.semeadura, "o Episódio II continuou na semeadura")
	SIM.clicar("Tela inicial") SIM.rodar(0.5)
end
if SIM.clicar("Modo observador") then SIM.rodar(10, 1 / 20) relatorio("modo observador") SIM.clicar("Voltar a ser Rafael") SIM.rodar(3, 1 / 20) relatorio("de volta ao Rafael") end
print("TUDO OK")
"""
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as f:
        f.write(pacote)
        caminho = f.name
    try:
        r = subprocess.run([luau, caminho], capture_output=True, text=True, timeout=1800)
    finally:
        os.unlink(caminho)
    print(r.stdout + r.stderr)
    sys.exit(0 if "TUDO OK" in r.stdout else 1)


if __name__ == "__main__":
    main()
