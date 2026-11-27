class_name LevelSystem
extends Node

## База для систем, які вмикаються рівнями (транспорт, погода, хліб, Eye Street, погоня...).
## LevelManager викликає clear_level() перед кожним завантаженням,
## а configure_level() після того, як гравця й качку поставлено на старт.

func _enter_tree() -> void:
	add_to_group("level_systems")


## Налаштувати систему під рівень (увімкнути чи вимкнути себе за даними рівня)
func configure_level(_data: DeliveryLevelData) -> void:
	pass


## Прибрати все тимчасове: створені об'єкти, ефекти, таймери, стани
func clear_level() -> void:
	pass
