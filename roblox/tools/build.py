"""Gera dist/Kappa.rbxlx (arquivo de place do Roblox, formato XML).

Os scripts vêm de src/:
  src/server/*.server.lua  -> ServerScriptService (Script)
  src/client/*.client.lua  -> StarterPlayer.StarterPlayerScripts (LocalScript)
  src/client/<Nome>/*.lua  -> ModuleScripts dentro do LocalScript <Nome> (require(script.X))

O terreno é montado pelo script do servidor e o resto pelo cliente, por isso o
arquivo só precisa dos serviços, dos scripts e de algumas configurações.

Rode:  python3 tools/build.py
"""
import glob
import itertools
import os
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SAIDA = os.path.join(ROOT, "dist", "Kappa.rbxlx")
_ref = itertools.count()


def item(classe, nome, filhos="", extra=""):
    ref = f"RBX{next(_ref):08X}"
    return (f'<Item class="{classe}" referent="{ref}"><Properties>'
            f'<string name="Name">{escape(nome)}</string>{extra}</Properties>{filhos}</Item>')


def script(classe, caminho):
    nome = os.path.basename(caminho).split(".")[0]
    codigo = open(caminho, encoding="utf-8").read()
    assert "]]>" not in codigo, f"{caminho} contém ']]>', que quebra o CDATA"
    # módulos: a pasta com o mesmo nome do script, ao lado dele, vira ModuleScripts filhos
    pasta = os.path.join(os.path.dirname(caminho), nome)
    filhos = "".join(script("ModuleScript", p) for p in sorted(glob.glob(os.path.join(pasta, "*.lua")))) if os.path.isdir(pasta) else ""
    return item(classe, nome, filhos, extra=f'<ProtectedString name="Source"><![CDATA[{codigo}]]></ProtectedString>')


def main():
    servidor = "".join(script("Script", p) for p in sorted(glob.glob(os.path.join(ROOT, "src/server/*.server.lua"))))
    cliente = "".join(script("LocalScript", p) for p in sorted(glob.glob(os.path.join(ROOT, "src/client/*.client.lua"))))

    xml = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
        + item("Workspace", "Workspace", extra='<float name="Gravity">196.2</float>')
        + item("Lighting", "Lighting")
        + item("ServerScriptService", "ServerScriptService", servidor)
        + item("StarterPlayer", "StarterPlayer", item("StarterPlayerScripts", "StarterPlayerScripts", cliente),
               extra='<token name="DevTouchMovementMode">6</token><token name="DevComputerMovementMode">1</token><bool name="EnableMouseLockOption">false</bool>')
        + item("Players", "Players", extra='<bool name="CharacterAutoLoads">false</bool>')
        + "</roblox>"
    )
    os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
    with open(SAIDA, "w", encoding="utf-8") as f:
        f.write(xml)
    print("OK ->", os.path.relpath(SAIDA, ROOT), f"({len(xml)} bytes)")


if __name__ == "__main__":
    main()
