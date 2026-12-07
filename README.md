# Kappa — O Mundo das Tartarugas · A Saga de Rafael (jogo)

Jogo single-player baseado no universo de biologia especulativa **Kappa: O Mundo das Tartarugas**.
Você é **Rafael**, um Ossipteroth (*Comprimens archon*) na Bacia do Mybos: sobreviva ao ciclo do rio
e fotografe as espécies para preencher o **caderno de campo**.

O mesmo protótipo existe em duas versões, para comparar qual segue adiante:

| Pasta | Plataforma | Como jogar |
|---|---|---|
| `web/` | Navegador (Three.js) | abrir `web/index.html`, ou o link do artifact: https://claude.ai/artifact/2btdhmqr918feL4ZcrAydY |
| `roblox/` | Roblox | experiência "Local de HeitorTorresP" |

## O que tem no protótipo v0.1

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
