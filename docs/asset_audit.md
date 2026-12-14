# Аудит ассетов и сцены «Вычерпай озеро» (Godot 4.3)

Дата прогона: сессия аудита `uta_dc25d8c7-ffe8-4645-bf6c-e936797f96bb`.
Движок: `Godot_v4.3-stable_win64_console.exe` (`4.3.stable.official.77dcf97d8`), запуск `--headless`.

## Краткое резюме

- **Внешних 3D-моделей и растровых текстур в проекте нет вообще.** В репозитории 0 файлов `.glb/.gltf/.obj/.fbx/.blend/.png/.jpg/.jpeg/.webp/.exr/.hdr`, 0 файлов `.tres/.res/.material`. Единственный графический файл — `icon.svg` (808 байт, импортирован: `icon.svg.import` → `.godot/imported/icon.svg-218a8f2b3041327d8a5756f3a245f83b.ctex`, uid `uid://be3nm1kn0iqxo`).
- **Весь 3D-визуал процедурный**: `ArrayMesh`/`SurfaceTool` + примитивы `BoxMesh`, `CylinderMesh`, `SphereMesh`, `PrismMesh`, `TorusMesh`; материалы — только `StandardMaterial3D` и 2 `ShaderMaterial`, все текстуры — `NoiseTexture2D` из `FastNoiseLite` в рантайме. Ни одного `.tres`-материала нет.
- Единственная сцена — `scenes/main.tscn` (42 строки, 8 `ext_resource`, все — скрипты). Все 8 путей существуют и загружаются; потерянных ссылок нет.
- 28 скриптов `.gd` — 28/28 загружаются без ошибок. 2 шейдера `.gdshader` загружаются; все uniform-параметры, которые выставляет код (`water.gdshader`: `fill`, `wave_height`, `alpha_shallow`, `absorption_density`, `capillary_strength`, `reflection_strength`, `foam_crest_threshold`, `normal_texture`, `normal_scale`, `normal_strength`, `planar_reflection_*`; `caustics.gdshader`: `opacity`), присутствуют в шейдерах.
- `godot --headless --import` — без ошибок; `godot --headless --quit` — код возврата 0.
- Инстанцирование `main.tscn` в рантайме: **420 `MeshInstance3D`, 0 с пустым mesh, 0 с нулём surface, 0 без материала**.
- **Битых ассетов и потерянных `ext_resource` не найдено.** Но на момент прогона `scripts/game.gd` не компилируется (см. «Исправления» и «Риски»): рантайм-часть `Main._ready` не выполняется, поэтому в интеграционном прогоне отсутствуют `Terrain`, `LakeWall`, `AutomationDisplay`, UI, деревья и `WorldEnvironment`. `TerrainBuilder`, `AutomationDisplay` и `ShopKeeper` проверены изолированными прогонами (см. таблицу).

## Таблица: модель/группа → где используется → статус → коллайдер/масштаб/примечание

| Модель / группа | Где используется | Статус | Коллайдер / масштаб / примечание |
|---|---|---|---|
| `icon.svg` | `project.godot` `config/icon` | OK | Не 3D. Импорт `texture` → `CompressedTexture2D`, `.ctex` на месте |
| `scenes/main.tscn` (8 `ext_resource`) | `run/main_scene` | OK | Все 8 скриптов существуют: `game.gd`, `lake.gd`, `player.gd`, `shop_building.gd`, `water_pipe.gd`, `beach_decor.gd`, `city_pipeline.gd`, `event_system.gd` |
| `shaders/water.gdshader` (20104 симв.) | `lake.gd::_build_water` → `WaterSurface` | OK | `ShaderMaterial`; `planar_reflection_texture` подаётся из `PlanarReflection` (`SubViewport` 1 шт., `Camera3D` 2 шт. в сцене) |
| `shaders/caustics.gdshader` (1087 симв.) | `lake.gd::_build_caustics` → `Caustics` | OK | `CylinderMesh` 0.02 м над дном `FLOOR_Y + 0.035` |
| **Lake** (`lake.gd` + `lake_shape.gd`) | `Main/Lake` (узел сцены) | OK | 23 mesh, **0 коллайдеров** (по замыслу — коллизия у Terrain и LakeWall). AABB `(-23.17,-6.00,-27.07)-(27.06,0.74,23.31)`. Кромка `RIM_RADIUS=21.5`, дно `-6.0`, 96 сегментов × 20 колец чаши + вода 96×10; `Basin`, `ShoreWetApron`, `SandBeach`, `WetSand`, `WaterSurface`, `Caustics`, `ScoopBucket` (скрыт), 18 камней, капли. Материалы: `MaterialLibrary.silt/sand/wet_sand/rock` (NoiseTexture2D, без файлов) |
| **Player** | `Main/Player` (узел сцены), спавн `(6, 0.1, 26)` | OK | `CharacterBody3D` + `CapsuleShape3D r=0.38 h=1.75`, `CollisionShape3D` на `y=0.875`; камера `y=1.62`, FOV 70. Высота рельефа в точке спавна `0.020` (68 мм над землёй). Собственных мешей нет |
| **ShopBuilding** + **ShopKeeper** | `Main/ShopBuilding`, позиция сцены `(13, 0, 29)` | OK | 83 mesh (+ 23 mesh торговца). `StaticBody3D/ShopCollision` `BoxShape3D 7.4×4.2×5.4` на `y=2.1`; `Area3D/ShopInteraction` `4×3×2.6` на `z=-4`. AABB `(8.14,0,24.11)-(17.81,6.16,33.31)` — здание ~7.6×5.6 м, высота 6.16 м, дверь 2.5 м; торговец 2.10 м. 2 `OmniLight3D`, `Label3D` «МАГАЗИН». `look_at(Vector3.ZERO)` разворачивает фасад к озеру |
| **WaterPipe** | `Main/WaterPipe`, позиция сцены `(0, 0, 22.5)` | OK | 34 mesh. `StaticBody3D/PipeCollision` `1.5×2.2×1.5` на `y=1.1`; `Area3D/PipeInteraction` `3.6×2.5×3.2` на `z=1.3`. AABB `(-1.65,-0.03,20.17)-(1.65,2.51,24.15)`; основание 3.2×3.2 м, насос до 2.51 м. `Label3D` «НАСОС» |
| **BeachDecor** | `Main/BeachDecor` | OK | 160 mesh: 90 камешков, 14 кластеров камыша (3–5 стеблей), 3 коряги, 10 ракушек. **0 коллайдеров** (декор). AABB `(-22.99,-0.09,-26.68)-(25.20,1.50,22.92)`; сажается по `rim_radius + 0.05…3.0` на `y=0.02…0.1`. Исключения: труба `(0,0,23.5)` r=2.2, магазин `(13,0,29)` r=6.0 |
| **CityPipeline** | `Main/CityPipeline` | OK (геометрия) / **без коллайдеров** | 120 mesh. **0 `StaticBody3D`, 0 `Area3D`.** AABB `(-22,0,23)-(22,10.6,77)`: 5 сегментов трубы (r=0.28, шаг 6 м, `y=0.9`), 13 зданий (3.0–6.5 × 4.0–11.0 × 3.0–6.0 м), водонапорная башня 7.75 м, дороги до `z=77`, 14 сфер потока, 13 `OmniLight3D`, `Label3D` «ГОРОД» |
| **TerrainBuilder** (процедурный) | Создаётся в `game.gd::_build_ground()` → `Main/Terrain` (`TerrainSurface` + `TerrainBody/TerrainShape`) | OK (изолированный прогон) / **не построен в интеграции** | `ArrayMesh`: 6880 вершин, 13 440 треугольников, 1 surface; `StaticBody3D` + `ConcavePolygonShape3D` из тех же 13 440 треугольников (`backface_collision=false`). AABB 160×160×7.1 м (`OUTER_RADIUS=80`), сборка 44 мс. Материал `StandardMaterial3D`: albedo/normal/roughness = `NoiseTexture2D`, трипланарные UV, vertex color — внешних текстур нет. `ground_height`: спавн 0.020, магазин 0.000, труба 0.000, центр чаши −6.000, (60,0) 5.707 |
| **LakeWall** (процедурный барьер) | `game.gd::_build_ground()` → `Main/LakeWall` | **Не проверено в рантайме** | По коду: `StaticBody3D` + 36 `BoxShape3D 1.2×4.0×4.2` по `rim_radius(angle)+0.5`, `y=2.0`. Не создан в прогоне, т.к. `game.gd` не скомпилировался |
| **AutomationDisplay** (процедурный) | `game.gd::_ready()` → `add_child(AutomationDisplay.new())`; в `main.tscn` не сохранён | OK (изолированный прогон) / **не построен в интеграции** | 110 узлов, 99 mesh, **0 коллайдеров**. AABB `(12.1,0,20.8)-(26.6,2.8,22.8)`. `level=0`: 0 видимых; `level=8`: 99 видимых. Звенья: `AutomationBucket` 13 mesh (3.1×2.3×1.1), `AutomationChute` 13 (4.4×1.4×1.0), `AutomationWheel` 30 (3.1×2.8×1.3), `AutomationPump` 13 (4.4×1.9×1.4), `AutomationComplex` 15 (3.2×1.8×2.1), `AutomationFlow` 15 (14.0×0.1×0.4). Позиции 13.2…25.0 по X, `z=21.6` — на песчаной полке |
| **Деревья** (процедурные, `game.gd::_build_trees`) | `Main/*` (22 дерева: ствол `CylinderMesh` 0.22/0.34×2.4 + крона 1.7×4.2) | Не проверено в рантайме (входит в нерабочий `_ready`) | Без коллайдеров; y считается через `TerrainBuilder.ground_height` |
| **WorldEnvironment / WorldLighting** | `game.gd::_configure_world()` (в `main.tscn` узла нет, создаётся в `_ready`) + `Main/Sun` | Не проверено в интеграции | `Environment` + `ProceduralSkyMaterial` процедурные, внешних sky/текстур нет. `Sun` (`DirectionalLight3D`) присутствует в сцене с `shadow_enabled=true` |
| `data/balance.json`, `levels.json`, `events.json`, `rpg_config.json`, `rpg_tree.json` | `game.gd`, `event_system.gd`, `rpg_system.gd` | OK | Читаются игрой (`res://data/...`); `rpg_*.json` появились в процессе аудита (параллельная интеграция RPG) |
| `data/economy_proposal.json` (27 КБ), `tools/economy_report.json` (588 КБ), `tools/economy_sim.py` | Нигде в `scripts/` не загружаются | **Не подключены** | Девелоперские артефакты баланса; игра их не читает |
| `.tres`, `.tscn` (кроме `main.tscn`), `.glb/.gltf/.obj/.fbx/.blend/.png/.jpg` | — | Отсутствуют | Внешних моделей и текстур нет; все `StandardMaterial3D` создаются в коде |

## Исправления

**В части ассетов, сцены, материалов и шейдеров исправлять нечего:** битых путей, потерянных `ext_resource`, отсутствующих материалов, шейдеров или несопоставленных uniform-параметров нет; `--import` и загрузка всех скриптов/шейдеров проходят чисто.

Что реально требует внимания (вне зоны ассетов, зафиксировано для интегратора):

1. `scripts/game.gd` на момент аудита не компилируется: `Parse Error: Identifier "_on_rpg_buy" not declared`, `"_on_rpg_respec"`, `"_close_rpg"` (строки 106–108) и `Function "_open_rpg()" not found`. Из-за этого `Main._ready()` не выполняется и в сцене не появляются `Terrain`, `LakeWall`, `AutomationDisplay`, `WorldEnvironment`, UI и деревья. Это незавершённая параллельная интеграция RPG (`rpg_system.gd`, `rpg_panel.gd`, `data/rpg_*.json` появились во время аудита), а не дефект ассетов.
2. `CityPipeline` не создаёт ни одного коллайдера — 13 зданий, труба и водонапорная башня проходимы насквозь.
3. `beach_decor.gd`: `PIPE_POSITION = Vector3(0, 0, 23.5)`, тогда как узел `WaterPipe` в `main.tscn` стоит на `z = 22.5` — зона очистки декора от трубы смещена на 1 м.

## Риски

1. **Высокий: `game.gd` не парсится** → игра в текущем состоянии не собирает рантайм-мир (нет рельефа и его коллизии, невидимого барьера озера, автоматизации, UI, окружения). Пока ошибка не устранена, запуск/сборка exe дадут сцену без земли под ногами игрока.
2. **Средний: CityPipeline без физики** — при движении игрока в город (плоская площадка apron до `x=±26`, дорога до `z=77`) он проходит сквозь здания и трубу; также 13 `OmniLight3D` без дальности/теней — нагрузка на рендер.
3. **Средний: LakeWall** — невидимый барьер 4 м высотой по всей кромке (`rim_radius+0.5`). В рантайме не проверено, отключается ли он по мере осушения; если нет — к обнажившемуся дну подойти нельзя. (По коду `game.gd` `LakeWall` создаётся один раз и не удаляется.)
4. **Средний: производительность.** 420 `MeshInstance3D` только в статической части сцены + до 99 mesh автоматизации + 13 440 треугольников рельефа + 15 `OmniLight3D`; `PlanarReflection` при `fill > 0.01` держит `SubViewport` в режиме `UPDATE_ALWAYS` (второй проход камеры каждый кадр); ~35–40 `NoiseTexture2D` 256×256 генерируются в рантайме при создании материалов (`MaterialLibrary` кэширует, но первый кадр может подвиснуть).
5. **Низкий: BeachDecor без коллайдеров** — камешки, камыш и коряги проходимы; позиция по `y=0.02…0.1` при утопленной на 0.12 м кромке рельефа может давать «парящие» объекты у воды.
6. **Низкий: масштаб и стиль.** Всё собрано из примитивов в едином масштабе 1 ед. = 1 м (дверь 2.5 м, игрок 1.75 м, торговец 2.10 м, магазин 6.16 м) — «моделей» как файлов нет; если по ТЗ ожидались `.glb`/текстуры, их в проекте не существует.
7. **Низкий: неподключённые данные** — `data/economy_proposal.json` и `tools/economy_report.json` не читаются игрой; при расчёте экономики на них полагаться нельзя, игра использует `data/balance.json`.
8. **Информационно: шум headless-рендера.** В консоли headless-прогонов многократно появляется `ERROR: Parameter "m" is null. at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)` — это особенность dummy-рендерера при `--headless`; в дереве сцены 0 `MeshInstance3D` с пустым mesh/без surface, к ассетам отношения не имеет.

## Что проверено

- Полная инвентаризация файлов проекта по расширениям (включая `.godot/` и `build/`): подтверждено отсутствие внешних 3D-моделей, растровых текстур, `.tres/.res`; наличие 1 `.tscn`, 1 `.svg`, 2 `.gdshader`, 28 `.gd`, 7 `.json`.
- `scenes/main.tscn`: все 8 `ext_resource` → существующие скрипты, загрузка через `ResourceLoader` в Godot 4.3 headless.
- `godot --headless --import` (без ошибок; изменения затронули только кэш `.godot/`) и `godot --headless --quit` (код 0).
- Загрузка 28/28 скриптов и 2/2 шейдеров; сверка uniform-параметров воды и каустики с вызовами `set_shader_parameter` в `lake.gd` и `planar_reflection.gd`.
- Инстанцирование `main.tscn` в headless-дереве: поузловая статистика по 8 верхнеуровневым узлам, 420 mesh (0 null / 0 без surface / 0 без материала), список физических тел и форм (`Player` — капсула 0.38×1.75; `ShopCollision` — бокс 7.4×4.2×5.4; `ShopInteraction`; `PipeCollision` 1.5×2.2×1.5; `PipeInteraction`), наличие `SubViewport` (отражение) и 2 камер, 3 `Label3D`, 15 `OmniLight3D`.
- Изолированные прогоны процедурных узлов с измерением: `TerrainBuilder.build` (6880 вершин / 13 440 треугольников / 13 440 коллизионных граней / AABB 160×160×7.1 / материал и `ground_height`), `AutomationDisplay` (110 узлов, 99 mesh, видимость по уровням 0→8, габариты звеньев), `ShopKeeper` (23 mesh, рост 2.10 м), `Lake` в составе сцены (23 mesh, AABB до дна −6.0).
- Импорт `icon.svg` (`.import` + `.ctex` в `.godot/imported`).

## Что не удалось проверить

- **Полный интеграционный прогон `Main._ready`**: `game.gd` в момент аудита не компилируется (3 необъявленных идентификатора), поэтому `Terrain`, `LakeWall`, `AutomationDisplay`, UI, деревья и `WorldEnvironment` в составе `main.tscn` не построены и не проверены в связке; `LakeWall` (36 боксов) и деревья проверены только по коду. После исправления `game.gd` прогон нужно повторить.
- **Реальный рендер**: прогон шёл в `--headless` (dummy-рендерер) — визуальное качество воды/отражений/каустики, отсутствие z-fighting и корректность `PlanarReflection` в кадре не проверялись; проверены только загрузка шейдеров, наличие `SubViewport`+камеры и совпадение uniform-имён.
- **Запуск собранного `build/VycherpayOzero.exe`** (85 МБ) и соответствие его содержимого текущим исходникам не проверялись.
- **Динамика**: поведение `PlanarReflection`, капель, анимаций `AutomationDisplay`/торговца/фонарей в реальном времени, а также фактические коллизии `LakeWall` относительно игрока не проверялись.
- **Поведение при `fill→0`**: геометрия осушения (сжатие воды/каустики, видимость `WaterSurface`) проверена по коду `lake.gd::set_fill`, без рендер-прогона.

## Актуализация после интеграции RPG

- `scripts/game.gd` исправлен: добавлены обработчики `_open_rpg`, `_close_rpg`, `_on_rpg_buy`, `_on_rpg_respec`; импорт и headless-запуск снова проходят с кодом 0.
- `CityPipeline`: добавлены статические коллайдеры 13 зданий и водонапорной башни; труба остаётся проходимой декоративной геометрией.
- `beach_decor.gd`: `PIPE_POSITION` выровнен с `WaterPipe` (`z = 22.5`).
- Внешних моделей и текстур по-прежнему нет; RPG использует только JSON-данные и процедурный UI.
