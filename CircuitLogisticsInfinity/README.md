# Circuit Logistics Infinity

Mod pour Factorio 2.1. Un coffre infini relié à un réseau de circuits lit les signaux d'objets et maintient automatiquement les quantités demandées : **la valeur du signal devient le stock cible du coffre**. Plus besoin de régler les filtres à la main.

- **Version** : 0.1.0 (en développement)
- **Compatibilité** : Factorio 2.1 (≥ 2.1.7), avec ou sans Space Age et le mod Quality
- **Mods compagnons** : [Infinity Chest Start](https://mods.factorio.com/mod/InfinityChestStart), [Blueprint Sandboxes](https://mods.factorio.com/mod/blueprint-sandboxes) (facultatifs, non modifiés)

## Exemple

Un combinateur constant relié au coffre envoie :

| Objet | Signal | Le coffre maintient |
|---|---:|---:|
| Plaque de fer | 500 | 500 |
| Plaque de cuivre | 200 | 200 |
| Circuit électronique | 1000 | 1000 |

Si le coffre contient déjà 300 plaques de fer, le jeu n'en ajoute que 200. À mesure que des objets sortent (inserteurs, robots), le coffre complète jusqu'à la cible, jamais au-delà.

## Fonctionnement

- Le mod **ne crée jamais d'objet lui-même** : il écrit seulement les filtres du coffre infini, et c'est le jeu qui maintient le stock. Il ne peut donc pas y avoir de doublon ni de génération continue de sa part.
- Chaque couple objet/qualité est une cible distincte (normal 100, peu commun 50, rare 20…). Les qualités ne sont jamais fusionnées.
- Signal positif : quantité cible. Signal nul : aucun besoin. Signal négatif : ignoré par défaut. Signal supprimé : filtre retiré. Signal modifié : filtre mis à jour.
- Un coffre piloté **ne publie plus son contenu** sur le réseau de circuits. Sans cela, il lirait son propre stock en plus de la demande, et la cible grimperait sans fin.
- Un coffre jamais relié garde ses propres filtres. Quand on débranche le fil ou qu'on change de mode, le coffre retrouve ses filtres et ses réglages d'origine.

## Mode par coffre

Le mode se choisit dans la fenêtre du coffre :

| Mode | Effet |
|---|---|
| **Auto** (défaut) | Suit le circuit si le coffre est relié par fil, sinon ne fait rien |
| **Circuit** | Suit toujours les signaux d'objets du réseau |
| **Logistique** | Suivra les demandes réelles du réseau logistique, mais n'est **pas encore disponible** |
| **Désactivé** | Le mod ignore ce coffre |

Le mode est conservé dans les plans et lors d'un copier-coller des réglages.

## Réglages (Paramètres → Mods → Carte)

| Réglage | Défaut | Rôle |
|---|---|---|
| Activer le mod | Oui | Interrupteur global ; désactivé, tous les coffres retrouvent leurs filtres d'origine |
| Mode Circuit | Oui | Autorise le suivi des signaux |
| Mode Logistique | Oui | Autorise le suivi des demandes logistiques (pas encore disponible) |
| Fils lus | Rouge + vert | Rouge et vert additionnés, rouge seul ou vert seul |
| Intervalle de mise à jour | 30 ticks | Chaque coffre est réévalué au moins tous les N ticks |
| Nombre maximum de filtres | 100 | Limite par coffre |
| Gestion des qualités | Séparées | Ou « Normale seule » |
| Signaux négatifs | Ignorer | Ou « Purger » : le coffre détruit cet objet |
| Mode de filtre | Exactement | « Exactement » suit la cible à la hausse et à la baisse ; « Au moins » ne fait que compléter |

Commande : `/cli-rescan` resynchronise tous les coffres infinis de toutes les surfaces (utile après l'ajout du mod à une partie existante).

## Installation

1. Copier `circuit-logistics-infinity_<version>.zip` dans `%APPDATA%\Factorio\mods`, sans le décompresser. Depuis le dépôt, `.\build-mod.ps1 -Mod CircuitLogisticsInfinity` le fait automatiquement.
2. Activer **Circuit Logistics Infinity** dans le menu Mods et relancer Factorio.
3. Poser un coffre infini, le relier par un fil rouge ou vert à un combinateur constant, puis régler les signaux d'objets.

## Limites connues

- Un coffre a 48 emplacements. Si les cibles demandent plus de piles que ça, elles sont réduites et la fenêtre du coffre affiche un avertissement.
- Ne pas mettre un coffre piloté en **fournisseur actif** : les robots le videraient sans fin vers les coffres de stockage. Le mod affiche une alerte dans ce cas.
- Les fils de circuit ne passent pas d'une surface à l'autre : un coffre dans un labo Blueprint Sandboxes ne lit que les réseaux de ce labo.
- Le multijoueur est prévu (tout l'état est dans la sauvegarde) mais n'a pas encore été testé.
- Un plan copié depuis un coffre piloté emporte les filtres calculés. Un coffre posé depuis ce plan et jamais relié les garde comme s'ils étaient des filtres manuels.
- Si on modifie à la main les filtres d'un coffre piloté, la modification reste jusqu'au prochain changement de signal.
## Développement

- Faits vérifiés sur l'API et les mods : [docs/AUDIT.md](docs/AUDIT.md)
- Architecture : [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- Tests automatiques : `pwsh tests/run-tests.ps1 [-NoQuality] [-Keep]`. Le script lance Factorio en arrière-plan avec un dossier de données séparé, donc sans toucher à la partie en cours. Il enchaîne un benchmark de 25 scénarios, un serveur sans affichage pour créer une vraie sauvegarde, puis un benchmark qui la recharge.
- L'interface distante `circuit-logistics-infinity` sert uniquement à ces tests.
- Historique : [changelog.txt](changelog.txt)

## Licence

GPL-3.0, voir [LICENSE](LICENSE).
