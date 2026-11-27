# UI assets — DuckDelivery

## Existing generated pictograms

- `res://assets/generated/duck_throbber.png` — duck icon used by the loading indicator; 256×256 transparent PNG.
- `res://assets/generated/mini_compass_dial.png` — illustrated circular compass dial currently used in the HUD.
- `res://assets/generated/ui_icon_sheet.png` — eight 128×128 atlas cells (4 columns × 2 rows). Row 1: duck, map, compass, bread. Row 2: rain, puddle, traffic, security camera.

`res://scripts/ui/icon_library.gd` contains the lookup table and atlas-cell rectangles. New individual assets should be transparent PNGs in `res://assets/ui/icons/`, 64–256 px square, centered with about 10% transparent padding. Recommended names: `duck.png`, `map.png`, `compass.png`, `bread.png`, `rain.png`, `puddle.png`, `traffic.png`, `eye_street.png`, `delivery.png`.

## Credits

Edit bilingual credits content in `res://scripts/ui/game_locale.gd` (`design`, `duck_ai`, `quacks`, `no_ducks_harmed`, and related keys). `res://scripts/ui/end_screen.gd` controls the upward roll and skip behavior.
