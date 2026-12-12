# Kappa — O Mundo das Tartarugas · A Saga de Rafael (jogo)

Jogo single-player baseado no universo de biologia especulativa **Kappa: O Mundo das Tartarugas**.
Você é **Rafael**, um Ossipteroth (*Comprimens archon*) na Bacia do Merbos: sobreviva ao ciclo do rio
e fotografe as espécies para preencher o **caderno de campo**.

O mesmo protótipo existe em duas versões, para comparar qual segue adiante:

| Pasta | Plataforma | Como jogar |
|---|---|---|
| `web/` | Navegador (Three.js) | abrir `web/index.html`, ou o link do artifact: https://claude.ai/artifact/2btdhmqr918feL4ZcrAydY |
| `roblox/` | Roblox | experiência "Local de HeitorTorresP" |

## O que tem no protótipo (v0.2)

- **Rafael**: nada em 3D, sobe e desce, morde; em terra só se arrasta pela lama.
- **Medidores**: vida, fome (metabolismo acelerado pelo calor), fôlego (respira ar) e calor (aquecer-se em terra).
- **O ciclo do rio**: rio aberto → calmaria → floração podre (tapete de Lírio-Lança fecha a superfície, presas envenenadas, campo de carcaças) → furacão (rasga os tapetes).
- **Espécies**: Thrells, Broadthrell, Cúpula-do-lodo, Gulmar (com buracos de respiração e filhotes), Grande Tambor-mordedor (bandos em terra), Asa-de-Espada, Chulnogroth (abre clareiras no tapete), Soberana do Pântano, Lírio-Lança.
- **Modo foto** e **caderno de campo** com os textos do dossiê.

## Roblox: gerar e publicar

```bash
cd roblox
python3 tools/build.py            # só gera dist/Kappa.rbxlx
python3 tools/testar.py           # roda o jogo num Roblox simulado (precisa do `luau`)
UNIVERSE_ID=6773986178 PLACE_ID=111394104461480 ROBLOX_API_KEY=<chave> tools/publicar.sh
```

O terreno é gerado pelo servidor (`src/server/Terreno.server.lua`); todo o resto roda no cliente
(`src/client/Kappa.client.lua`), com módulos em `src/client/Kappa/`: `Criaturas.lua` (modelos
esculpidos, animações e colisões), `Provisorios.lua` (corpos simples até os modelos chegarem) e
`Textos.lua` (o caderno de campo). O `build.py` põe cada pasta `src/client/<Nome>/` como ModuleScripts
dentro do LocalScript `<Nome>`. A chave de API nunca vai para o repositório.

**Teste antes de publicar.** `tools/testar.py` roda o cliente no interpretador `luau`
([luau-lang/luau](https://github.com/luau-lang/luau/releases)), sobre um Roblox simulado
(`tools/simulador/roblox.luau`: Vector3, CFrame, instâncias, serviços, eventos e tarefas). Ele cria
modelos falsos das criaturas com as mesmas peças que o jogo espera, aperta "Jogar" e passa pelas quatro
fases do rio. Qualquer erro de Lua, ou o painel vermelho de erro do jogo, faz o teste falhar.
O `publicar.sh` roda esse teste e não publica se ele falhar.

## Modelos da Creator Store (Roblox)

O servidor carrega modelos de cenário pelo ID (`MODELOS` em `roblox/src/server/Terreno.server.lua`).
O dono do jogo precisa ter "obtido" cada modelo na loja. Por segurança, **tudo o que não é visual
(scripts, sons etc.) é apagado** antes de o modelo entrar no jogo. Se algum falhar, o jogo usa as
plantas feitas por código e mostra um aviso na tela.

| ID | Modelo | Uso |
|---|---|---|
| 13261235137 | Cattail | taboas lenhosas |
| 108910389501197 | Cattail (vinha com 2 scripts e 1 áudio, removidos) | taboas lenhosas |
| 2579936254 | Reeds (pesado: 7.236 triângulos) | touceiras de juncos, em menor número |
| 13503798787 | Lily pad | vitórias-régias junto às margens |
| 16879341926 | Mossy rock pack (17 rochas) | cada rocha vira uma variação; margens e leito |
| 9812053720 | Realistic Mossy Rock | rochas |
| 5044238410 | Lily pad (leve, 252 triângulos) | folhas do tapete da floração |

## Salvamento

- **Roblox:** o caderno e a partida em andamento ficam num DataStore (`KappaSave_v1`), salvos a cada 10 s
  enquanto se joga, ao voltar para a tela inicial, ao sair e quando o servidor fecha.
- **Web:** o mesmo, guardado no navegador (`localStorage`).
- Na tela inicial aparece **Continuar** quando há uma partida salva. Morrer apaga a partida, não o caderno.
- O caderno tem o botão **Apagar caderno** (pede um segundo toque para confirmar).

## Modelos 3D próprios (`modelos/`)

As criaturas são **esculpidas por código** (`modelos/escultor.py`): formas simples fundidas com uniões
suaves (campos de distância), superfície extraída com marching cubes, pintura por vértice seguindo as
lâminas do Dossiê de Kappa e exportação em `.glb`, em peças separadas para animar
(cabeça, mandíbula, nadadeiras, cauda).

```bash
python modelos/gerar_rafael.py                 # gera modelos/saida/rafael.glb
modelos/enviar.sh modelos/saida/rafael.glb "Kappa - Rafael (Ossipteroth)"   # envia à conta (precisa de asset:write)
```

Requer `trimesh`, `scikit-image`, `scipy`, `numpy` e `fast-simplification`.

| Modelo | ID no Roblox | Triângulos |
|---|---|---|
| Rafael (Ossipteroth) | 132329658813849 | ~74 mil |
| Grande Tambor-mordedor (pernas em coxa + canela) | 136181930550215 | ~77 mil |
| Gulmar (pescoço e cabeça articulados; filhotes usam o mesmo modelo a 35%) | 91389887040236 | ~53 mil |
| Chulnogroth (quatro segmentos de pescoço que esticam até a superfície, bico em gancho com o bico inferior encaixado, patas com joelho; afunda a cabeça quando as Mariposas-lança atacam) | 99914574822932 | ~147 mil |
| Thrells (quatro espécies na mesma escultura: cobre, ferroso, patinado e esmeralda; remos, patas e abdômen animados) | 79052198141408 | ~12 mil cada |
| Broadthrell (escudo com três olhos, três pares de remos em onda, franjas, abdômen e cauda bifurcada) | 111340987548839 | ~29 mil |
| Urfa (pelagens cinza e bege; espinhos dos ombros só nos adultos; pernas com joelho, pescoço, cabeça, mandíbula e cauda em dois segmentos) | 96601893167552 | ~55 mil por pelagem |
| Asa-de-Espada (asas em espada articuladas na base, abdômen, antenas com clava) | 119377688034246 | ~30 mil |
| Cúpula-do-lodo (domo, antenas em chicote, oito patas de cada lado que remam em onda, cauda com cercos; anda, pasta e se fecha) | 112289694610841 | ~28 mil |
| Soberana do Pântano (procedural: raízes em labirinto, caule com arcos, folhas em pares, buquês de florzinhas, flor-coroa, vagens, folhas flutuantes) | 83606086239502 | ~48 mil |
| Nohu (macho com jardim e cortina procedurais, pescoço, cabeça de olhos saltados, nadadeiras serrilhadas; fêmea de pescoço de cobra) | 78741637891778 | ~95 mil (os dois) |
| Jacinto-Palácio (procedural: torre de 64 folhas, espiga de 110 flores, hastes laterais, bocas de ninho, boias, raízes plumosas; 3,15 m acima da água) | 89371863232933 | ~28 mil |
| Mariposa-lança (corpo esculpido, pernas articuladas, asas abertas que se dobram ao pousar) | 121795574959430 | ~4,5 mil |
| Blundrith (14 segmentos que seguem a trilha da cabeça, pernas em onda, cauda que se ergue e sifão; cores mais escuras) | 108916333070025 | ~36 mil |
| Glorm (bico em gancho e bico inferior que abre por baixo dele, patas curtas de hipopótamo com joelho, cauda) | 110220222925331 | ~90 mil |
| Taboa lenhosa (tronco com raízes-escora, folhas em fita, espigas; `gerar_lenhosos.py`) | 79106958660802 | ~6 mil |
| Junco lenhoso (tronco, folhas, coroa de hastes com plumas de sementes; `gerar_lenhosos.py`) | 115824692733149 | ~7 mil |

No Roblox, o jogo mede as peças importadas e corrige escala e orientação sozinho. Na web, o mesmo
`.glb` vai embutido em `web/rafael_glb.js` (base64), porque a hospedagem de páginas não serve `.glb`.

Cores no Roblox: o Roblox mostra a cor de vértice como está, sem converter de linear para sRGB.
Por isso os geradores gravam também um `*_roblox.glb` com as cores em sRGB (`exportar(..., roblox=True)`);
o `.glb` normal, com cores lineares como manda o glTF, é o da versão web.
