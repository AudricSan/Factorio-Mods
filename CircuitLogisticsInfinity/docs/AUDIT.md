# Circuit Logistics Infinity — Rapport d'audit technique (phase 1)

Date : 2026-12-14. Version de référence : **Factorio 2.1.25** (build 88022, Steam, Windows).

## 0. Méthode et sources

| Source | Usage |
|---|---|
| `Factorio/doc-html/runtime-api.json` (API 2.1.25, api_version 6) | Toutes les propriétés, méthodes et événements cités ont été lus dans ce fichier, pas supposés. |
| `Factorio/doc-html/prototype-api.json` | Prototypes `InfinityContainerPrototype`, `LogisticContainerPrototype`. |
| `Factorio/data/base/prototypes/entity/entities.lua` | Définition réelle du coffre `infinity-chest`. |
| `Factorio/data/changelog.txt` | Dates d'apparition des fonctions (2.1.x). |
| `blueprint-sandboxes_3.3.0.zip` (installé chez Audric) | Code source lu : isolation, forces, surfaces, construction. |
| `InfinityChestStart_1.0.2.zip` (installé) | Code source lu en entier. |
| **Sonde exécutée** : `tests/probe-audit/` | Mod jetable lancé en `--benchmark` avec un dossier de données séparé ; sortie dans `tests/probe-audit/resultat-2026-12-14.log`. |

Légende : **[vérifié en jeu]** = observé par la sonde ; **[doc]** = lu dans l'API officielle, pas encore exécuté ; **[à tester]** = hypothèse.

## 1. Le coffre infini vanilla

- Entité `infinity-chest`, type `infinity-container`, copie profonde du `storage-chest` (`entities.lua:10318`). Elle hérite donc des connecteurs de circuit. **[vérifié en jeu]** : un fil rouge s'y connecte.
- `logistic_mode = nil` dans le prototype (lu `none` au runtime), 48 emplacements **[vérifié en jeu]**, `gui_mode = "admins"` (Blueprint Sandboxes le passe à `"all"`).
- Depuis 2.1.7 : sélecteur de mode logistique sur les coffres infinis. `LuaEntity.override_logistic_mode` est accessible en lecture et en écriture. **[vérifié en jeu]** : passage en fournisseur passif accepté.
- Infinity Chest Start ne crée **aucune entité** : il insère l'objet vanilla `infinity-chest` à la création du joueur, ou ajoute une recette gratuite `infinity-chest-free`. Le mod ciblera donc le type `infinity-container`, pas un nom.

## 2. Propriétés et méthodes utilisables

| Élément | Rôle | Statut |
|---|---|---|
| `LuaEntity.infinity_container_filters` (L/É, tableau de `InfinityInventoryFilter`) | Poser tous les filtres d'un coup | [vérifié en jeu] |
| `InfinityInventoryFilter {name, quality?, count?, mode?, index}` | `mode` : `at-least` / `at-most` / `exactly` ; `quality` vaut `normal` par défaut | [vérifié en jeu] |
| `LuaEntity.get_infinity_container_filter(i)` / `set_infinity_container_filter(i, f)` | Accès filtre par filtre | [doc] |
| `LuaEntity.remove_unfiltered_items` (L/É) | Vider ce qui n'est pas filtré | [doc] |
| `LuaEntity.get_signals(red, green?)` | Signaux d'un fil, ou somme des deux si on passe les deux connecteurs | [vérifié en jeu] (rouge) |
| `LuaEntity.get_circuit_network(id)` → `LuaCircuitNetwork.network_id` | Savoir si un fil est branché ; identifiant pour le cache | [doc] |
| `LuaEntity.get_control_behavior()` → `LuaLogisticContainerControlBehavior` | `read_contents` (L/É), `set_requests`, `circuit_condition` | [vérifié en jeu] |
| `LuaEntity.override_logistic_mode` (L/É) | Passer le coffre en fournisseur | [vérifié en jeu] |
| `LuaControl.get_item_count(ItemFilter)` / `get_inventory(defines.inventory.chest)` | Stock physique, par qualité | [vérifié en jeu] |
| `LuaLogisticNetwork` : `requester_points`, `get_contents`, `get_item_count`, `get_supply_counts`, `can_satisfy_request`, `insert` | Mode Logistique | [doc] |
| `LuaLogisticPoint` : `filters` (`CompiledLogisticFilter`), `targeted_items_deliver`, `mode`, `owner`, `logistic_member_index`, `enabled`, `exact` | Demandes réelles et quantités en transit | [doc] |
| `defines.logistic_member_index.character_requester`, `spidertron_requester` | Points de demande des personnages et Spidertrons | [doc] ; leur présence dans `requester_points` reste [à tester] |
| `prototypes.quality` | Liste des qualités | [vérifié en jeu] : `normal, uncommon, rare, epic, legendary, quality-unknown` |

Absents (vérifié dans l'API) : `LuaEntity.get_requester_point` ; aucun `defines.relative_gui_type` propre au coffre infini (seulement `container_gui`, `linked_container_gui`, `proxy_container_gui`).

## 3. Événements utilisables

- Construction : `on_built_entity`, `on_robot_built_entity`, `on_space_platform_built_entity`, `script_raised_built`, `script_raised_revive`, `on_entity_cloned` (tous filtrables par type via `set_event_filter`).
- Destruction : `script.register_on_object_destroyed(entity)` puis `on_object_destroyed`. Couvre aussi `surface.clear()` et `game.delete_surface()`, utilisés par Blueprint Sandboxes [doc].
- Copier-coller des réglages : `on_entity_settings_pasted`. Plans : `on_player_setup_blueprint` + `LuaItemCommon/LuaRecord.set_blueprint_entity_tag`, puis `tags` à la construction.
- Interface : `on_gui_opened` (avec `entity`), `on_runtime_mod_setting_changed`.
- **Aucun événement n'existe pour la pose ou le retrait d'un fil de circuit.** Il faut donc interroger périodiquement les coffres suivis.

## 4. Constats décisifs de la sonde

1. **Boucle de rétroaction confirmée.** Par défaut, `read_contents = true` : le coffre publie son propre contenu sur le réseau qu'il lit. Avec un combinateur à 500 fer et 300 fer dans le coffre, `get_signals` renvoie **800**. Lire naïvement les signaux ferait monter la cible sans fin (500 → 800 → 1300…). C'est exactement la « génération infinie » à éviter. Le premier jet `CircuitInfinityChest/` y tombe.
   **Parade vérifiée** : `read_contents = false` est accepté, et le signal redevient 500. Le mod coupera cette lecture sur chaque coffre qu'il pilote, et la rétablira quand il le relâchera.
2. **En lecture, `signal.type` vaut `nil` pour un objet, et `quality` vaut `nil` pour la qualité normale.** Un filtre `type == "item"` ignore donc tous les signaux d'objets. C'est un second défaut bloquant du premier jet.
3. **Le moteur fait déjà le calcul `max(0, cible − stock)`.** Avec un filtre `at-least` à 300, le coffre contient exactement 300 objets, et il ne remplit que ce qui manque à mesure que les objets sortent. Le mod n'insère jamais d'objet lui-même : il **ne fait que poser des filtres**. Il ne peut donc pas y avoir de doublon ni de génération continue de son fait.
4. **Baisse de cible.** Après un passage de 300 à 100, `at-least` garde 300 objets, alors que `exactly` ramène le stock à 100. Le mode de filtre devient donc un réglage, avec `exactly` recommandé pour un coffre piloté.
5. **Qualités** : des filtres distincts `iron-plate/uncommon = 50` et `iron-plate/normal = 20` coexistent et sont respectés. Il faut ignorer la pseudo-qualité `quality-unknown`.
6. **Capacité** : 48 emplacements. Une cible totale supérieure (par exemple 50 piles) ne peut pas être stockée. Il faudra un écrêtage documenté et un avertissement.

## 5. Interactions surfaces, forces et réseaux

- Un réseau de circuits n'existe que sur une surface : les fils ne traversent pas les surfaces. Un coffre sur une surface Sandbox ne lit jamais un combinateur de la partie principale, et inversement. Aucun code n'est nécessaire pour cela, mais il faut le documenter.
- Un réseau logistique appartient à une force et à une surface. Le mode Logistique lira `entity.logistic_network` (le réseau qui couvre le coffre), jamais un réseau d'une autre surface.
- Le suivi des coffres se fera par `unit_number` (dans `storage`), sans dépendre de la force.

## 6. Blueprint Sandboxes 3.3.0 (code lu)

- Surfaces : `bpsb-lab-…` (une par force ou par joueur). Force dédiée en isolation **Full** : `bpsb-sb-f-<force>`. En isolation **None**, les entités appartiennent à la force principale.
- Changement d'isolation : `Lab.AssignEntitiesToForce` modifie `entity.force` **sans lever d'événement**. Ce n'est pas gênant si le suivi ne dépend pas de la force, mais c'est à confirmer en jeu.
- Construction en mode « god » : fantômes relevés par `silent_revive{raise_revive = true}` (ce qui lève `script_raised_revive`), éventuellement en file asynchrone ; d'autres créations utilisent `raise_built = true`. Le mod doit écouter ces deux événements.
- Réinitialisation d'un labo : `surface.clear()`. Suppression : `game.delete_surface()`. Les deux sont couverts par `on_object_destroyed`.
- Blueprint Sandboxes passe `gui_mode` du coffre à `"all"` : tout joueur peut alors ouvrir la fenêtre du coffre.
- Détection propre : `script.active_mods["blueprint-sandboxes"]` et le préfixe de surface `bpsb-lab-`. Aucune modification de leur code n'est nécessaire.

## 7. Mode Logistique avancé : faisabilité

| Option | Principe | Faisabilité | Risque |
|---|---|---|---|
| **A. Fournisseur natif** (recommandée) | Le coffre piloté par circuit passe en `passive_provider` (`override_logistic_mode`). Les robots servent eux-mêmes toutes les demandes du réseau : coffres demandeurs, tampons, et demandes personnelles des joueurs avec personnage. | Vérifiée (changement de mode accepté) | Faible. **Ne jamais utiliser `active_provider`** : les robots videraient le coffre en continu vers les coffres de stockage, ce qui revient à une génération infinie. |
| **B. Lecture des demandes** | Pour chaque objet et qualité : manque = Σ(demande − déjà présent − `targeted_items_deliver`) − stock fournisseur disponible (hors coffre) ; ce manque devient la cible du coffre. | API présente [doc] | Moyen : coût de parcours des `requester_points`, demandes « toute qualité » (`quality = nil`), double comptage entre le stock du coffre et celui du réseau. Personnages et Spidertrons : non prouvé tant que ce n'est pas testé. Un joueur en mode éditeur ou « god » n'a pas de personnage, donc pas de point de demande. |

Conclusion : l'option A couvre l'objectif du point 16 du cahier des charges. L'option B peut venir ensuite en mode expérimental, seulement si les tests en jeu prouvent qu'elle lit bien les demandes.

## 8. Limitations identifiées

1. Pas d'événement « fil branché ou débranché » : interrogation périodique des coffres suivis.
2. Pas d'ancrage de fenêtre relative propre au coffre infini : la fenêtre par coffre passera par `on_gui_opened` et un cadre maison [à tester].
3. Capacité de 48 emplacements par coffre.
4. Le coffre piloté ne publie plus son contenu sur le circuit (`read_contents = false`). C'est un compromis nécessaire.
5. Le multijoueur sera conçu de façon déterministe (tout l'état dans `storage`, aucun accès local dans la logique), mais **il ne peut pas être testé ici**.
6. Les demandes personnelles ne seront annoncées comme prises en charge qu'après preuve en jeu (option B).

## 9. Risques de compatibilité

- Blueprint Sandboxes : force changée sans événement (faible) ; construction asynchrone (couverte par `script_raised_revive`).
- Autres mods créant des coffres infinis sans lever d'événement : prévoir une resynchronisation par commande, sur une surface, au chargement ou sur demande.
- Wagon infini (`infinity-cargo-wagon`) : il accepte les mêmes filtres, mais il n'a pas de connecteur de circuit. Il est hors périmètre.
- Sans Space Age ni le mod `quality` : `prototypes.quality` se réduit à `normal`, et le code doit l'accepter [à tester sur une carte sans `quality`].

## 10. Architecture recommandée

```
CircuitLogisticsInfinity/
  info.json  settings.lua  control.lua  changelog.txt
  scripts/
    registry.lua        suivi des coffres (unit_number), événements de construction et de destruction
    circuit_reader.lua  lecture rouge/vert/somme, normalisation objet+qualité, cache par network_id
    filter_manager.lua  calcul des filtres voulus, comparaison, écriture seulement si différent
    logistics.lua       option A (mode fournisseur), puis option B expérimentale
    compatibility.lua   détection de Blueprint Sandboxes et de la qualité
    gui.lua             fenêtre par coffre (mode : Désactivé / Circuit / Logistique)
  locale/en, locale/fr
  tests/                scénarios exécutés en --benchmark (même méthode que la sonde)
```

- **Propriété des filtres** : un coffre n'est piloté que s'il est en mode Circuit (par défaut, coffre relié par fil, selon le réglage) ; le mod mémorise les filtres qu'il a posés et ne retire que ceux-là. Un coffre jamais relié garde ses filtres manuels.
- **Cadence** : traitement par tranches (round-robin), N coffres par tick, pour que le coût reste constant quel que soit le nombre de coffres ; cache des signaux par paire `(network_id rouge, network_id vert)` sur le même tick.
- **Stabilité** : écriture des filtres uniquement en cas de différence réelle ; option d'« hystérésis » (cible confirmée sur deux lectures) pour les signaux qui oscillent.
- **Tests** : la méthode de la sonde (benchmark isolé, dossier de données séparé) permet d'exécuter automatiquement les scénarios 1 à 14 et 16-17 sans toucher à la partie d'Audric.

## 11. État des tests du cahier des charges

| # | Test | État |
|---|---|---|
| 1 | Coffre relié au rouge | Exécuté (sonde) |
| 2-3 | Vert ; rouge + vert | Non exécuté |
| 4 | Signal positif | Exécuté (sonde) |
| 5-8 | Nul, supprimé, plusieurs objets, changement rapide | Non exécuté |
| 9 | Stock partiellement rempli | Exécuté (sonde : remplissage jusqu'à la cible, sans excédent) |
| 10 | Qualités | Exécuté (sonde) |
| 11-14 | Coffres multiples, réseaux, surfaces, sauvegarde | Non exécuté |
| 15 | Multijoueur | Non exécuté, et non exécutable ici |
| 16-17 | Blueprint Sandboxes Full / None | Non exécuté |

## 12. Premier jet `CircuitInfinityChest/` (non suivi par Git)

Inutilisable en l'état :
- `signal.type == "item"` ignore tous les objets (constat 2) ;
- aucune parade à la boucle `read_contents` (constat 1) ;
- `global` au lieu de `storage` ;
- scan de toutes les surfaces tous les 15 ticks ;
- écrasement des filtres manuels de tout coffre relié par fil ;
- auteur « OpenAI », jamais testé.

Recommandation : repartir de zéro dans `CircuitLogisticsInfinity/`.
