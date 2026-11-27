# DUCKlivery™ — аудіо

Усі звуки в цій теці — **плейсхолдери**, згенеровані скриптом `tools/generate_audio.py`.
Щоб замінити їх справжніми записами, **покладіть файли з тими самими іменами** (код міняти не треба).

## Конвенція імен
* Варіанти нумеруються: `duck_idle_01.wav`, `duck_idle_02.wav`, … (до 12). Гра вибирає випадковий і не повторює попередній.
* Один файл без номера теж підходить: `player_jump.wav`.
* Формат: **WAV** для коротких ефектів і петель, **OGG** для музики. (Також приймається mp3.)
* Петлі (`*_loop`) зациклюються автоматично; робіть їх безшовними.
* Музика: `music/menu/music_menu.ogg`, `music/level_1/music_level.ogg` (загальна тема рівнів),
  `music/level_5/music_chase.ogg`, `music_delivery.ogg`, `music/ending/music_ending.ogg`, `music_credits.ogg`.
  Окрема тема для рівня N: `music/level_N/music_level_N.ogg`.

## Де що лежить
| Тека | Вміст | Шина |
|---|---|---|
| `sfx/player/` | кроки (asphalt, sidewalk, grass, puddle), стрибок, приземлення | Player |
| `sfx/interactions/` | підняття/кидок качки й хліба, кнопка переходу, камери, хліб їдять | Player / Duck / Environment |
| `sfx/duck/` | idle, follow, distracted, flee, chase, carried, thrown, delivery, hurt, кроки, крила | Duck |
| `sfx/traffic/` | двигун (петля), гудки, удари, гальма | Environment |
| `sfx/environment/` | вітер, місто, напруга, дощ, пташки, плескіт у калюжі | Environment |
| `sfx/ui/`, `sfx/transitions/` | інтерфейс, зірки, переходи | UI |

Повний перелік id, їхніх шин, гучностей і лімітів частоти: `scripts/audio/audio_library.gd` (`DEFS`).

## Шини
Master ← Music, SFX ← (Player, Duck, Environment), UI → Master. Гучність кожної групи регулюється
в налаштуваннях (Audio; Player / Environment / UI — у «Додаткових налаштуваннях»).

## Ліцензії та титри
Для кожного справжнього звуку перевірте ліцензію й **додайте автора в `AudioLibrary.CREDITS`**
(`scripts/audio/audio_library.gd`): вони автоматично з'являться в титрах у блоці «Sound & music».
