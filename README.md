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
- **Rafael crescendo** (jogo livre): começa juvenil ("mais de 4 m, quase 1 t", como no dossiê) e cada refeição,
  com a barriga cheia, o faz crescer: Juvenil → Subadulto → Jovem adulto → Adulto → Colosso do Merbos (~5,6 m).
  Maior, ele morde mais longe, nada um pouco mais rápido, aguenta mais tempo sem respirar e sofre menos dano
  ("crescer até nada poder feri-lo"), mas sente fome mais depressa. O tamanho fica salvo na partida; na saga,
  Rafael é sempre juvenil. Código: `roblox/src/client/Kappa/Crescimento.lua` (e o mesmo na web).
- **O ciclo do rio**: rio aberto → calmaria → floração podre (tapete de Lírio-Lança fecha a superfície, presas envenenadas, campo de carcaças) → furacão (rasga os tapetes).
- **Espécies**: Thrells, Broadthrell, Cúpula-do-lodo, Gulmar (com buracos de respiração e filhotes), Grande Tambor-mordedor (bandos em terra), Asa-de-Espada, Chulnogroth (abre clareiras no tapete), Soberana do Pântano, Lírio-Lança.
- **Modo foto** e **caderno de campo** com os textos do dossiê.
- **Andar mais natural:** Tambores, Urfas e Glorms andam para a frente e viram aos poucos, com curvas no
  caminho, param para farejar e escolhem o próximo destino adiante; cardumes e Broadthrells serpenteiam.
  Em terreno inclinado o corpo acompanha parte da inclinação e cada perna dobra ou estica para a pata
  alcançar o chão (`rig.rumar`, `rig.terrenoPatas` e `rig.pernasNoChao` em `Criaturas.lua`).
- **Borboletas** planam até o casco do Nohu, erguem as asas ao pousar e decolam batendo as asas.
- **O mapa** vai além do trecho do rio: planícies dos dois lados até paredões de pedra; rio acima, a garganta
  por onde o Merbos chega; rio abaixo, o estuário com praia e o mar raso, cuja água salgada fere as
  tartarugas (elas ainda não toleram o mar). A terra firme tem tufos de capim próprios e leves
  (`gerar_capim.py`), touceiras de taboas e caniços, pedras, cogumelos, almofadas de musgo, palha seca e poças
  (`Kappa/Povoar.lua`), desenhados só perto da câmera.
- **Botões com ícones** próprios (mordida, subir, descer, foto, caderno, pausa; `icones/gerar_icones.py`);
  se uma imagem não carregar, o botão fica com o texto.

## Modo Saga (Episódios I, II, III, VI e VII)

Na tela inicial, **Modo Saga** conta, em dezesseis capítulos curtos, o Episódio I e depois a Saga de Rafael.
Cada capítulo tem um cartão (o que o dossiê conta) e um objetivo; uma coluna de luz e a distância no topo da
tela mostram aonde ir. Morrer recomeça o capítulo, e o capítulo alcançado fica salvo (salvamentos antigos
são ajustados para a numeração nova).

Episódio I, Bem-Vindo(a) a Kappa: um panorama, não a história do Rafael. Você é uma **tartaruga-aligátor
ancestral** (~1,3 m: o mesmo molde do Rafael, bem menor) num mundo sem predadores: nada a fere e as
Tambor-mordedoras a ignoram. No mundo só aparece o que veio na semeadura (Triops, taboas, caniços, aguapés e
ninfeias); as espécies posteriores (Tambores, Urfas, Glorms, Gulmares, Nohus, Chulnogroth, Soberanas,
Jacintos, taboas lenhosas...) somem, e os Triops blindados (Cúpula, Broadthrell) só aparecem a partir do
capítulo 3. Na Grande Revoada sobem monarcas de verdade, em seis cores (`gerar_monarcas.py`).
Cada capítulo é um salto no tempo (`Kappa/EpisodioI.lua`):
1. **A chegada**: a semeadura; os Triops nem sabem fugir. Comer 3 Triops.
2. **A explosão**: a população explodiu (outras tartarugas-aligátor nadam em volta) e a comida acabou.
   Subir o rio até um cardume e comer 2 Triops. O fim conta a primeira radiação.
3. **A explosão dos Triops**: os Triops se blindam; quebrar uma Cúpula-do-lodo.
4. **A Grande Revoada**: sair na margem no fim da tarde. Do chão sobem monarcas de várias cores, e então
   vem a Explosão Verde (o tapete florido fecha o rio). O fim traz a frase de fechamento do episódio.

Episódio II, Bico & Garras:
5. **A curva do rio**: o Rafael na sua curva; caçar uma presa blindada (Cúpula-do-lodo).
6. **Em terra**: subir à margem para se aquecer, até as Tambor-mordedoras chegarem.
7. **Cercado**: ferido e cercado pelo bando, arrastar-se de volta à água funda.

Episódio III, As Tartarugas-Ilha:
8. **Três dias depois**: no trecho largo e lento, perseguir um cardume de Thrells (por curiosidade).
9. **A ilha viva**: seguir o caçador de pescoço de cobra (a fêmea do Nohu) e chegar ao macho.

Episódio VI, Rastro de Morte:
10. **Faminto**: quase duas semanas sem comer; a presa fácil é uma armadilha de flores.
11. **Quase afogado**: o tapete fechou a superfície; achar uma abertura e respirar.
12. **O ataque**: romper o tapete por baixo e agarrar a Gulmar no alto da vegetação.

Episódio VII, A Maior Tartaruga:
13. **O labirinto de raízes**: preso nas raízes da Soberana, o Rafael só rasteja pelo fundo.
14. **Perto demais**: o Glorm se esconde sob as cortinas de raízes.
15. **Preso**: enroscado nas gavinhas junto a uma pedra lisa, sem ar; a Chulnogroth chega e o solta.
16. **Engenheiros do ecossistema**: seguir a Chulnogroth e os Urfa rio abaixo, até as águas abertas.

O capítulo passa assim que o objetivo é cumprido, mesmo longe do ponto marcado (respirar em qualquer
abertura, sair do labirinto por qualquer lado). O código fica em `roblox/src/client/Kappa/Saga.lua` (Roblox) e no bloco "Modo Saga" de `web/index.html`.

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

**Desempenho.** O cenário parado (plantas, pedras, modelos da loja) fica em blocos de 32 m, e o que está
a mais de ~130 m da câmera sai do mundo até ela se aproximar. Os modelos mais pesados (Chulnogroth,
Nohu, Glorm) são gerados com metade dos triângulos (`KAPPA_DETALHE=0.5 python modelos/gerar_X.py`).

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
| 5044238410 | Lily pad (leve, 252 triângulos) | folhas do tapete da floração |
| 3118703356, 14557012510 | Tall grass | capim alto na beira d'água |
| 102430142649143 | Vines (1 peça) | cipós pendendo sob o tapete e no labirinto de raízes da saga |
| 290276836 | Stem | caules saindo da água rasa |

## Sons

Os sons são do próprio jogo: sintetizados em `sons/gerar_sons.py` (ruído filtrado, osciladores e
envelopes), sem gravações de terceiros, e enviados à conta com `sons/enviar_som.sh` (IDs em
`sons/ids.txt`). O dossiê descreve Mybos como "quase silêncio: sem pássaros nem insetos cantando, só
chuva, folhas e vento", então o ambiente é chuva, vento nas folhas e o som abafado de debaixo d'água,
com o trovão junto do relâmpago; os bichos têm poucos sons: o gemido grave da Chulnogroth, o rosnado das
Tambor-mordedoras (e do Glorm, mais grave), o zumbido do enxame de Mariposas-lança, a mordida e o
respiro do Rafael. Na web, os mesmos sons vão em MP3 em `web/sons_mp3.js`.

Todos os sons têm **menos de 6 s** (os laços de ambiente têm 5,5 s e se repetem sem emenda): no Roblox,
áudio mais longo segue outras regras e os laços longos não tocavam. Se algum som não carregar, o jogo mostra
uma faixa amarela no pé da tela com os nomes dos que falharam.

**Reserva:** no Roblox, os sons próprios enviados pela API não carregaram no jogo. Cada um que falhar troca
sozinho por um som público parecido da biblioteca licenciada da própria Roblox (ProSoundEffects): chuva na
água, vento, ambiente submerso, trovão distante (cortado em 8 s), enxame de insetos, mordida, respiração,
bolhas, um canto de baleia mais grave no lugar do gemido da Chulnogroth e um rosnado grave
(`rig.SONS_RESERVA` em `Kappa.client.lua`).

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
| Rafael (Ossipteroth) | 98794674328284 | ~74 mil |
| Grande Tambor-mordedor (pernas em coxa + canela) | 136181930550215 | ~77 mil |
| Gulmar (pescoço e cabeça articulados; filhotes usam o mesmo modelo a 35%) | 91389887040236 | ~53 mil |
| Chulnogroth (quatro segmentos de pescoço que esticam até a superfície, bico em gancho com o bico inferior encaixado, patas com joelho; afunda a cabeça quando as Mariposas-lança atacam) | 75665298984427 | ~74 mil |
| Thrells (quatro espécies na mesma escultura: cobre, ferroso, patinado e esmeralda; remos, patas e abdômen animados) | 79052198141408 | ~12 mil cada |
| Broadthrell (escudo com três olhos, três pares de remos em onda, franjas, abdômen e cauda bifurcada) | 111340987548839 | ~29 mil |
| Urfa (pelagens cinza e bege; espinhos dos ombros só nos adultos; pernas com joelho, pescoço, cabeça, mandíbula e cauda em dois segmentos) | 96601893167552 | ~55 mil por pelagem |
| Asa-de-Espada (asas em espada articuladas na base, abdômen, antenas com clava) | 119377688034246 | ~30 mil |
| Cúpula-do-lodo (domo, antenas em chicote, oito patas de cada lado que remam em onda, cauda com cercos; anda, pasta e se fecha) | 112289694610841 | ~28 mil |
| Soberana do Pântano (procedural: raízes em labirinto, caule com arcos, folhas em pares, buquês de florzinhas, flor-coroa, vagens, folhas flutuantes) | 83606086239502 | ~48 mil |
| Nohu (macho com jardim e cortina procedurais, pescoço, cabeça de olhos saltados, nadadeiras serrilhadas; fêmea de pescoço de cobra) | 105306358637029 | ~62 mil (os dois) |
| Jacinto-Palácio (procedural: torre de 64 folhas, espiga de 110 flores, hastes laterais, bocas de ninho, boias, raízes plumosas; 3,15 m acima da água) | 89371863232933 | ~28 mil |
| Mariposa-lança (corpo esculpido, pernas articuladas, asas abertas que se dobram ao pousar) | 121795574959430 | ~4,5 mil |
| Blundrith (14 segmentos que seguem a trilha da cabeça, pernas em onda, cauda que se ergue e sifão; cores mais escuras) | 108916333070025 | ~36 mil |
| Glorm (bico em gancho e bico inferior que abre por baixo dele, patas curtas de hipopótamo com joelho, cauda) | 129559429487596 | ~45 mil |
| Taboa lenhosa (tronco com raízes-escora, folhas em fita, espigas; `gerar_lenhosos.py`) | 76653766252271 | ~6 mil |
| Junco lenhoso (tronco, folhas, coroa de hastes com plumas de sementes; `gerar_lenhosos.py`) | 89396921738693 | ~7 mil |
| Carcaças do túmulo verde (Cúpula virada, Triops desmontando, casco velho com costelas; `gerar_carcacas.py`) | 133758280010516 | ~27 mil |
| Lagarta-Larva-de-Bolha (sino de mergulho translúcido, trama de seda com pedrinhas; lagarta esguia quase negra, como na ilustração do dossiê, com a franja larga de cerdas amarelo-esbranquiçadas que prende o ar e os tufos da cauda; `gerar_lagarta.py`) | 138380309383460 | ~12 mil |
| Rochas do Merbos (cinco rochas lascadas, com musgo em cima e limo embaixo, fechadas por todos os lados; `gerar_rochas.py`) | 129510537494174 | ~4,5 mil |
| Borboletas Chelonoriptera (Jadelight, Cobalt Petalwisp e Burnished Skipper; corpo e asas que batem; `gerar_borboleta.py`) | 76112552450314 | ~11 mil |

No Roblox, o jogo mede as peças importadas e corrige escala e orientação sozinho. Na web, o mesmo
`.glb` vai embutido em `web/rafael_glb.js` (base64), porque a hospedagem de páginas não serve `.glb`.

Cores no Roblox: o Roblox mostra a cor de vértice como está, sem converter de linear para sRGB.
Por isso os geradores gravam também um `*_roblox.glb` com as cores em sRGB (`exportar(..., roblox=True)`);
o `.glb` normal, com cores lineares como manda o glTF, é o da versão web.
