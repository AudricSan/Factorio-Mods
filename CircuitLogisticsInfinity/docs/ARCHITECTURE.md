# Circuit Logistics Infinity — Architecture (phase 2)

Base : [AUDIT.md](AUDIT.md). Factorio 2.1 (≥ 2.1.7 pour `override_logistic_mode`). Nom interne : `circuit-logistics-infinity`, préfixe `cli-`.

## 1. Principe

Le mod **n'insère jamais d'objet**. Il calcule pour chaque coffre une liste de filtres `InfinityInventoryFilter`, et le moteur maintient le stock (constat 3 de l'audit). La quantité manquante `max(0, cible − stock)` est donc calculée par le jeu, sans doublon possible.

## 2. Modes par coffre

| Mode | Source des cibles | Effets posés par le mod | Restauré à la sortie du mode |
|---|---|---|---|
| `auto` (défaut) | Comme `circuit` si le coffre est relié par fil et si le mode Circuit est actif dans les réglages ; sinon `off` | — | — |
| `circuit` | Signaux d'objets du réseau | Filtres, `read_contents = false` | Filtres manuels d'origine, `read_contents` d'origine |
| `logistics` | Demandes réelles du réseau logistique qui couvre le coffre | Filtres, `override_logistic_mode = passive_provider` | Filtres d'origine, mode logistique d'origine |
| `off` | Rien | Rien | — |

**Prise en charge (« managed »)** : à l'entrée dans `circuit` ou `logistics`, le mod sauvegarde les filtres du coffre, son `read_contents` et son `override_logistic_mode`. À la sortie, il les remet. La sortie a lieu quand le fil est débranché en mode `auto`, quand on change de mode, quand le mod est désactivé globalement ou quand le mode concerné est désactivé. Un coffre jamais pris en charge n'est jamais modifié.

En mode `circuit`, si le coffre est en `active_provider`, le mod le signale une fois (alerte et texte dans la fenêtre), car ce mode crée un flux sans fin vers les coffres de stockage. Il ne change pas le réglage du joueur.

## 3. Réglages (`settings.lua`, runtime-global)

| Nom | Type | Défaut | Rôle |
|---|---|---|---|
| `cli-enabled` | bool | true | Activation globale (false = tout relâcher) |
| `cli-circuit-enabled` | bool | true | Mode Circuit |
| `cli-logistics-enabled` | bool | true | Mode Logistique |
| `cli-wires` | string `red-green` / `red` / `green` | `red-green` | Lecture : somme rouge + vert, ou une seule couleur |
| `cli-update-interval` | int 1–600 | 30 | Chaque coffre est réévalué au moins tous les N ticks |
| `cli-max-filters` | int 1–1000 | 100 | Nombre maximum de filtres par coffre |
| `cli-quality` | string `separate` / `normal-only` | `separate` | Gestion des qualités |
| `cli-negative` | string `ignore` / `purge` | `ignore` | `purge` : signal négatif → filtre `exactly 0` (le coffre détruit cet objet) |
| `cli-filter-mode` | string `exactly` / `at-least` | `exactly` | `exactly` retire l'excédent quand la cible baisse |

Le mode par coffre se règle dans la fenêtre du coffre (§ 7).

## 4. Données (`storage`)

```lua
storage.chests[unit_number] = {
  entity = LuaEntity, mode = "auto"|"circuit"|"logistics"|"off",
  managed = nil | "circuit" | "logistics",
  saved = { filters = {...}, read_contents = bool|nil, logistic_mode = defines|nil },
  last_key = string,        -- signature des derniers filtres écrits
  warning = nil | "capacity" | "active-provider",
}
storage.queue = { unit_number, ... }   -- ordre de parcours
storage.cursor = 1
storage.player_gui[player_index] = { unit_number = n }   -- fenêtre ouverte
```

Tout l'état est dans `storage`, rien n'est local au client : condition du déterminisme en multijoueur. `on_load` ne modifie rien.

## 5. Modules

| Fichier | Responsabilité |
|---|---|
| `control.lua` | Branche les événements, rien d'autre |
| `scripts/registry.lua` | Ajout et retrait des coffres (`register_on_object_destroyed`), file de parcours, resynchronisation (`/cli-rescan`, `on_init`, `on_configuration_changed`) |
| `scripts/settings_cache.lua` | Lecture des réglages, rafraîchie sur `on_runtime_mod_setting_changed` |
| `scripts/circuit_reader.lua` | `get_signals` selon `cli-wires` ; normalisation : `type == nil` ou `"item"` ⇒ objet, `quality nil` ⇒ `normal`, rejet de `quality-unknown` et des noms absents de `prototypes.item` ; cache par `(tick, réseau rouge, réseau vert, couleur)` |
| `scripts/logistics_reader.lua` | Mode Logistique (§ 6) |
| `scripts/filter_manager.lua` | Cibles → filtres triés (nom puis qualité), plafond `cli-max-filters`, écrêtage à la capacité (`#get_inventory(defines.inventory.chest)` piles), signature, écriture seulement si la signature change |
| `scripts/chest_manager.lua` | Machine à états par coffre : choix du mode effectif, prise en charge, relâche, mise à jour |
| `scripts/compatibility.lua` | `script.active_mods["blueprint-sandboxes"]`, test de surface `bpsb-lab-`, liste des qualités valides |
| `scripts/gui.lua` | Fenêtre par coffre |
| `scripts/blueprint.lua` | Tag `cli_mode` dans les plans (`on_player_setup_blueprint`) et relecture via `event.tags` ; copie avec `on_entity_settings_pasted` |

## 6. Mode Logistique (lecture directe des demandes)

Pour le réseau `N = entity.logistic_network` du coffre (en fournisseur passif) :

```
pour chaque point p de N.requester_points (p.enabled, mode requester ou buffer) :
  pour chaque filtre f de p.filters avec f.name et f.count > 0 (objets uniquement) :
    q = f.quality ou "normal"            -- « toute qualité » compté en normal (limite documentée)
    présent  = p.owner.get_item_count({name, quality = q})
    en_route = quantité (name, q) dans p.targeted_items_deliver
    besoin[name,q] += max(0, f.count − présent − en_route)
disponible_ailleurs = supply_counts(storage + passive + active [+ buffer]) − stock du coffre lui-même
cible[name,q] = max(0, besoin − disponible_ailleurs)
```

- Le stock du coffre est retiré une seule fois : pas de double comptage entre le coffre et le réseau.
- Plusieurs coffres en mode Logistique sur le même réseau : le besoin est calculé une fois par réseau et par tick (cache par `network_id`), puis réparti. Le premier coffre de la file prend la totalité, les autres n'ont pas de cible. Cela évite de multiplier la production par le nombre de coffres.
- Les points dont le propriétaire est le coffre lui-même sont ignorés.
- Les personnages et les Spidertrons ne sont annoncés comme pris en charge qu'après un test qui les voit dans `requester_points`.

## 7. Interface par coffre

`on_gui_opened` avec une entité de type `infinity-container` → cadre dans `player.gui.relative` ancré sur `container_gui` avec `names = {nom de l'entité}`. Si l'ancrage ne s'affiche pas en jeu, on se rabat sur un cadre dans `player.gui.screen`, fermé avec `on_gui_closed`. Contenu : liste déroulante du mode (Auto / Circuit / Logistique / Désactivé), état courant (piloté ou non, nombre de filtres, avertissement de capacité ou de fournisseur actif). Le changement passe par `on_gui_selection_state_changed`.

## 8. Cadence et performance

- `on_tick` : `n = ceil(#queue / cli-update-interval)` coffres traités par tick, par tourniquet. Coût constant par tick, et chaque coffre est vu au moins tous les N ticks.
- Aucun `find_entities_filtered` en régime normal : on n'en fait qu'au `rescan`.
- Signaux mis en cache par réseau et par tick ; filtres réécrits seulement si la signature change.
- Pas de tables temporaires inutiles dans la boucle chaude (signature construite en chaîne).

## 9. Tests automatisés (`tests/`)

Banc de test : `tests/run-tests.ps1`.
1. Il copie le mod et le mod de test `cli-tests` dans un dossier de mods temporaire.
2. Il crée une carte avec `--create`.
3. Il lance `--benchmark` avec une configuration `-c` dont le `write-data` est séparé. La partie d'Audric peut rester ouverte.
4. Il lit `factorio-current.log` et rend le code de sortie 0 seulement si tous les tests affichent `PASS` et qu'aucun `FAIL` ni erreur Lua n'apparaît.

Variantes : avec `quality` désactivé (`mod-list.json`), puis avec `blueprint-sandboxes` (phase 6).

Scénarios : chaque test s'exécute sur sa propre portion de carte et vérifie après quelques ticks :
- le contenu du coffre (`get_item_count`) ;
- les filtres ;
- l'absence de croissance au fil du temps.

Le test de non-génération infinie est aussi automatique : il retire des objets à chaque tick pendant 300 ticks, et vérifie que le stock reste à la cible et que les filtres ne changent pas.
