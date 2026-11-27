class_name DeliveryData
extends Resource

@export var level_title := "JUST A DUCK"
@export var address := "FEATHERS ST. 12A"

@export_group("Rating thresholds")
@export var time_for_2_points := 120.0     ## швидше за це (сек): +2
@export var time_for_1_point := 240.0      ## швидше за це: +1
@export var quality_for_2_points := 90.0   ## від цього (%): +2
@export var quality_for_1_point := 70.0    ## від цього: +1
