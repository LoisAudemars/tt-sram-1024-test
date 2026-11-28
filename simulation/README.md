# Simulation RTL AetherForge

Prérequis. Python 3 et Icarus Verilog (`iverilog` et `vvp`) dans le `PATH`. Le serveur utilise la bibliothèque standard de Python.

Depuis la racine du dépôt, lancez

```sh
python3 simulation/app.py
```

Ouvrez ensuite <http://127.0.0.1:8000>. Modifiez le code assembleur ou choisissez un exemple. Le panneau **Machine code** affiche les octets en binaire. **Run simulation** transmet ces mêmes octets au testbench.

Le testbench les charge par le récepteur UART du projet à 115 200 bauds, vérifie l'image en SRAM et démarre le CPU. Le résultat affiche PC, ACC, IR, les drapeaux, les niveaux et directions GPIO, un chronogramme des broches et un champ pour inspecter une adresse SRAM. Les tracés GPIO en pointillés correspondent aux entrées. Le nombre de cycles affiché commence après le chargement UART. Le programme de clignotement s'arrête à la limite de cycles choisie. Le programme de calcul finit sur `HLT` et écrit `0x2A` à l'adresse `0x080`.

Le simulateur utilise le RTL de `src/` et le modèle comportemental SRAM de `test/models/`. Les registres et les huit bits SRAM sont lus dans le testbench. Sur la puce, le bus parallèle expose sept bits et `uo[7]` transmet le poème.

Pour lancer un fichier `.bin` exporté depuis l'IDE et générer une trace VCD pour GTKWave

```sh
python3 simulation/app.py program.bin --cycles 256 --vcd simulation/wave.vcd
```

La commande affiche le résultat en JSON. Le fichier VCD commence au démarrage du CPU.
