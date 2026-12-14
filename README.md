# Factorio Mods by AudricSan

Dépôt des mods Factorio que j'ai conçus ou que je maintiens.

## Contenu du Projet

### [Electrified Railways](ElectrifiedRailways/README.md)
Trains électriques : locomotive à batteries, poteaux de caténaire et transformateurs qui alimentent les rails. Fusion des idées d'ElectricTrainFix et de James-Train-Mod.

- **Version actuelle** : 0.3.26
- **Compatibilité** : Factorio 2.1, Space Age et Elevated Rails facultatifs
- [Récapitulatif puissances, consommation et recettes](ElectrifiedRailways/RECAP-ElectrifiedRailways.md)
- [Documentation complète](ElectrifiedRailways/README.md)

### [Circuit Logistics Infinity](CircuitLogisticsInfinity/README.md)
Coffres infinis pilotés par circuit : un coffre infini relié à un réseau de circuits maintient automatiquement les quantités demandées par les signaux d'objets (par qualité). Un mode Logistique, qui lira les demandes réelles du réseau logistique, est en préparation.

- **Version actuelle** : 0.1.0 (en développement, mode Circuit seulement)
- **Compatibilité** : Factorio 2.1 (≥ 2.1.7) ; Infinity Chest Start et Blueprint Sandboxes facultatifs
- [Audit technique](CircuitLogisticsInfinity/docs/AUDIT.md) · [Architecture](CircuitLogisticsInfinity/docs/ARCHITECTURE.md)
- [Documentation complète](CircuitLogisticsInfinity/README.md)

### [No Crafting Time](NoCraftingTime/README.md)
Un mod qui supprime les temps de fabrication dans Factorio. Toutes les actions sont effectuées instantanément en utilisant une petite quantité d'énergie électrique.

- **Version actuelle** : 2.1.0
- **Compatibilité** : Factorio 2.1
- **Dépendances** : Base >= 2.0.0
- [Documentation complète](NoCraftingTime/README.md)

## Installation
1. Clonez ce dépôt ou téléchargez-le en archive ZIP.
2. Copiez dans le dossier `mods` de Factorio uniquement le dossier du mod voulu (`ElectrifiedRailways` ou `NoCraftingTime`). Pour Circuit Logistics Infinity, dont le nom interne (`circuit-logistics-infinity`) diffère du dossier, installez l'archive produite par `build-mod.ps1`.
3. Pour Electrified Railways, n'installez pas en plus ElectricTrainFix ni James-Train-Mod : le mod les remplace.

Le script `build-mod.ps1` produit les archives installables dans `dist/` (`.\build-mod.ps1 -Mod <Dossier>` pour un seul mod, `-All` pour tous) et les copie dans le dossier `mods` de Factorio, sauf avec `-NoInstall`.

## Contribuer
Les contributions sont les bienvenues ! Si vous souhaitez signaler un problème ou proposer une amélioration, veuillez ouvrir une issue ou soumettre une pull request sur [GitHub](https://github.com/AudricSan/Factorio-Mods).

## Licence
Les licences sont indiquées dans les dossiers de chaque mod, notamment [Electrified Railways](ElectrifiedRailways/LICENSE), [Circuit Logistics Infinity](CircuitLogisticsInfinity/LICENSE) et [No Crafting Time](NoCraftingTime/LICENSE).

## Dossiers
- `ElectrifiedRailways/`, `CircuitLogisticsInfinity/`, `NoCraftingTime/` : les mods
- `CircuitLogisticsInfinity/tests/` : tests automatiques lancés dans Factorio en arrière-plan (`pwsh tests/run-tests.ps1`)
- `dist/` : archives générées (non suivies par Git)
- `design/` : sources graphiques et scripts de génération
