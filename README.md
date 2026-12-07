# Kappa — O Mundo das Tartarugas · A Saga de Rafael (jogo)

Jogo single-player baseado no universo de biologia especulativa **Kappa: O Mundo das Tartarugas**.
Você é **Rafael**, um Ossipteroth (*Comprimens archon*) na Bacia do Mybos: sobreviva ao ciclo do rio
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
python3 tools/build.py
UNIVERSE_ID=6773986178 PLACE_ID=111394104461480 ROBLOX_API_KEY=<chave> tools/publicar.sh
```

O terreno é gerado pelo servidor (`src/server/Terreno.server.lua`); todo o resto roda no cliente
(`src/client/Kappa.client.lua`). A chave de API nunca vai para o repositório.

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

## Salvamento

- **Roblox:** o caderno e a partida em andamento ficam num DataStore (`KappaSave_v1`), salvos a cada 10 s
  enquanto se joga, ao voltar para a tela inicial, ao sair e quando o servidor fecha.
- **Web:** o mesmo, guardado no navegador (`localStorage`).
- Na tela inicial aparece **Continuar** quando há uma partida salva. Morrer apaga a partida, não o caderno.
- O caderno tem o botão **Apagar caderno** (pede um segundo toque para confirmar).
