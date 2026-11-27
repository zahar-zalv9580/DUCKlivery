class_name DeliveryLevelData
extends Resource

@export_group("Системи (Phase 6)")
@export var traffic_density := 0.0   ## 0 = без транспорту, 1 = звичайний рух, 2 = щільний

@export var chase_enabled := false       ## Level 5: погоня за втікачкою
@export_multiline var briefing := ""     ## підказка внизу екрана на початку рівня

@export var bread_group := ""            ## ключ у CityLayout.BREAD_SPOTS ("" = хліба немає)
@export var eye_street_rules := false    ## чи діє заборонена зона Eye Street

@export var traffic_polite := false          ## true: машини гальмують перед гравцем і качкою, не збивають, качка їх не боїться
@export var vehicle_headlights := false      ## фари у машин (дощ, сутінки)
@export var weather := "none"                ## "none" | "rain"
@export_range(0.0, 1.0) var rain_intensity := 0.7
@export var puddle_group := ""               ## ключ у CityLayout.PUDDLE_SPOTS ("" = калюж немає)

@export_group("Опис")
@export var level_id := "level_1"
@export var level_name := "JUST A DUCK"
@export_multiline var description := ""

@export_group("Маршрут")
@export var destination_id := "FEATHERS_12A"            ## ID адреси з AddressRegistry
@export var player_spawn_id := "Spawn_Factory_Player"   ## Marker3D у City/SpawnPoints
@export var duck_spawn_id := "Spawn_Factory_Duck"
@export var factory_id := "Factory"

@export_group("Правила")
@export var time_limit := 0.0                  ## секунд; 0 = без ліміту
@export var enabled_blockers: Array[String] = []   ## групи RouteBlocker, які вмикає рівень
@export var active_triggers: Array[String] = []    ## імена TriggerZone, які вмикає рівень
@export var environment: Environment               ## порожньо = лишити поточне

@export_group("Рейтинг")
@export var time_for_2_points := 120.0
@export var time_for_1_point := 240.0
@export var quality_for_2_points := 90.0
@export var quality_for_1_point := 70.0
