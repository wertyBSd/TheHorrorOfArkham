# Промты для графики

Игра уже умеет подхватывать часть картинок автоматически. Если файла нет —
интерфейс работает без него, ничего не ломается.

## Куда класть файлы

```
the-horror-of-arkham/assets/art/
  ui/menu_bg.png                 ← фон главного меню
  portraits/<id>.png             ← портреты сыщиков в боковой панели
  ancients/<id>.png              ← Древние в финальной битве
  monsters/<id>.png              ← монстры в окне боя
  worlds/<id>.png                ← Иные миры (задел на будущее)
  locations/<id>.png             ← локации (задел на будущее)
```

ID брать из списков ниже. Формат — **PNG**, sRGB, без текста, подписей,
водяных знаков и рамок. Если генератор не делает прозрачность — не страшно,
везде предполагается тёмный фон.

PNG можно просто положить в папку и перезапустить игру: редактор Godot не
обязателен, картинки читаются напрямую. Если файла нет, интерфейс работает
без него. Если генератор отдаёт JPG — переименуйте/сконвертируйте в PNG
с тем же именем (например, `menu_bg.jpg` → `menu_bg.png`).

## Общий стиль

Добавляйте к каждому промту этот стиль (или его русский аналог):

> 1920s Lovecraftian board-game illustration, painterly oil on canvas,
> muted sepia, teal and desaturated gold palette, dramatic chiaroscuro,
> candlelit fog, fine canvas grain, occult detective atmosphere,
> highly detailed, cinematic lighting, centered composition, dark neutral background

**Negative prompt:**

> text, letters, typography, watermark, signature, logo, frame, border,
> modern clothing, neon colors, anime, cartoon, 3D render, plastic skin,
> low detail, blurry, deformed hands, extra fingers, extra limbs,
> duplicate face, cluttered background

## Технические требования

| Категория | Размер | Композиция |
|---|---|---|
| `ui/menu_bg.png` | 1920×1080 | тёмный центр/левая часть под панель меню, сюжет по краям |
| `portraits/*.png` | 768×1024 (3:4) | поясной портрет, лицо в верхней трети, взгляд в камеру |
| `ancients/*.png` | 1024×1024 | существо целиком или крупный фрагмент, центр |
| `monsters/*.png` | 1024×1024 | существо целиком, центр, тёмный фон |
| `worlds/*.png` | 1024×1024 | пейзаж/сцена Иного мира, без людей |
| `locations/*.png` | 1024×576 (16:9) | здание/место, атмосфера, без текста |

Портреты в игре показываются маленькими (52×64), поэтому не бойтесь крупного
лица и простого фона. Монстры и Древние показываются в окне примерно 210×220 —
важны силуэт и читаемость, а не мелкие детали.

---

# P0 — минимум для первого захода

## Фон меню

**Файл:** `assets/art/ui/menu_bg.png`

> Arkham, Massachusetts, 1926, rain-soaked cobblestone street at night, Gothic
> brick buildings, gas lamps with warm halos, a distant violet gate glowing
> between rooftops, three investigators in long coats and fedoras walking away
> from camera, thick fog, wet reflections, 1920s Lovecraftian oil painting,
> sepia and teal palette, dramatic chiaroscuro, cinematic wide composition,
> dark empty center for UI panel, highly detailed, no text.

## Сыщики

### `portraits/amanda.png` — Аманда Шарп, студентка

> 1920s young female student, early 20s, short dark bob haircut, round brass
> glasses, tweed coat over a blouse, holding a cracked antiquarian book,
> curious and determined expression, Miskatonic University library stacks
> behind her, warm lamp light, sepia-teal Lovecraftian oil painting, upper-body
> portrait, centered, dark background, no text.

### `portraits/harvey.png` — Харви Уолтерс, профессор

> 1920s elderly professor, 60s, neat white beard, wire spectacles, brown tweed
> suit and vest, holding an old leather tome and a brass lantern, stern kindly
> face, cluttered university office with fossils and maps behind him, sepia-teal
> Lovecraftian oil painting, upper-body portrait, centered, dark background.

### `portraits/joe.png` — Джо Даймонд, частный детектив

> 1920s private detective, man in his 30s, gray fedora, long trench coat,
> loosened tie, revolver in shoulder holster, confident tired smirk, rainy
> Arkham street with gas lamps behind him, film-noir lighting, sepia-teal
> Lovecraftian oil painting, upper-body portrait, centered, dark background.

### `portraits/pete.png` — Пит «Мусорщик», бродяга

> 1920s vagrant, man in his 40s, patched long coat, fingerless gloves, worn
> flat cap, holding a bent iron pipe, sly knowing grin, dark alley with
> trash-can fire behind him, sepia-teal Lovecraftian oil painting, upper-body
> portrait, centered, dark background.

### `portraits/monterey.png` — Монтерей Джек, археолог

> 1920s rugged archaeologist, man in his 40s, safari jacket, dusty fedora,
> leather satchel, holding an ancient carved stone fragment, weathered
> adventurous face, desert ruins and strange monoliths behind him,
> sepia-teal Lovecraftian oil painting, upper-body portrait, centered.

### `portraits/mary.png` — Сестра Мэри, медсестра

> 1920s nun-nurse, woman in her 30s, dark habit with white apron, silver
> rosary, calm compassionate face, holding a small oil lamp, Arkham hospital
> corridor with arched windows behind her, sepia-teal Lovecraftian oil
> painting, upper-body portrait, centered, dark background.

## Древние

### `ancients/azathoth.png` — Азатот

> Azathoth, the blind idiot god, amorphous nuclear chaos at the center of the
> universe, bubbling protoplasmic mass, crawling pipes and tendrils, dim
> impossible geometry, no face, surrounded by swirling nebulae and mad
> flute-players in silhouette, cosmic horror oil painting, sepia-teal and
> sickly gold palette, monumental scale, centered, no text.

### `ancients/cthulhu.png` — Ктулху

> Cthulhu, colossal green squid-dragon entity, folded membranous wings,
> tentacled face, sleeping in the drowned city of R'lyeh, ancient cyclopean
> stone architecture, underwater gloom and bioluminescence, cosmic horror oil
> painting, sepia-teal palette, monumental scale, centered, no text.

### `ancients/yig.png` — Йиг

> Yig, the serpent father, gigantic ancient serpent with iridescent scales,
> raised cobra hood, fangs and hypnotic eyes, coiled around a crumbling
> Mesoamerican temple, jungle mist, cosmic horror oil painting, sepia-teal and
> emerald palette, centered, no text.

### `ancients/shub.png` — Шуб-Ниггурат

> Shub-Niggurath, the black goat of the woods with a thousand young, vast
> shadowy goat-headed mass, countless eyes and tentacles, small monstrous
> offspring crawling from her body, dark primeval forest, ritual stones,
> cosmic horror oil painting, sepia-teal and black palette, centered, no text.

### `ancients/nyarlathotep.png` — Ньярлатотеп

> Nyarlathotep, the crawling chaos, tall slender figure in a black coat,
> faceless pale mask with a wide grin, Egyptian crown, many floating masks
> around him, shifting impossible shadows, 1920s street dissolving into a
> cosmic void, cosmic horror oil painting, sepia-teal and violet palette,
> centered, no text.

## Монстры

### `monsters/ghoul.png` — Гуль

> Ghoul, rubbery hunched humanoid with a dog-like face, gray-green skin, long
> claws, ragged grave clothes, crouching in a foggy Victorian graveyard,
> sepia-teal Lovecraftian oil painting, full body, centered, dark background.

### `monsters/cultist.png` — Культист

> Hooded cultist in a dark ritual robe, face hidden in shadow, holding a curved
> dagger and a candle, occult symbols on the floor, stone cellar, sepia-teal
> Lovecraftian oil painting, full body, centered, dark background.

### `monsters/dark_young.png` — Тёмная молодь

> Dark Young of Shub-Niggurath, massive tree-like horror, bark and tentacles,
> hoofed legs, many eyes and mouths, towering in a misty forest, sepia-teal
> Lovecraftian oil painting, full body, centered, dark background.

### `monsters/byakhee.png` — Байт

> Byakhee, winged insect-bat horror, furry segmented body, ragged wings, sharp
> talons, alien rider harness, flying through a starry void, sepia-teal
> Lovecraftian oil painting, full body, centered, dark background.

### `monsters/shoggoth.png` — Шоггот

> Shoggoth, iridescent black protoplasmic mass, countless eyes and mouths
> forming and dissolving, bubbling pseudopods, ancient stone tunnel, sepia-teal
> Lovecraftian oil painting, full body, centered, dark background.

### `monsters/hound.png` — Пёс Тиндалоса

> Hound of Tindalos, lean angular canine horror made of sharp geometric planes,
> blue-green otherworldly glow, long tongue, emerging from a corner of mist,
> sepia-teal Lovecraftian oil painting, full body, centered, dark background.

### `monsters/migo.png` — Ми-го

> Mi-Go, pink crab-fungus alien with membranous wings, multiple jointed limbs,
> exposed brain-like head, holding a metal brain cylinder, cosmic void
> background, sepia-teal Lovecraftian oil painting, full body, centered.

### `monsters/nightgaunt.png` — Ночной призрак

> Nightgaunt, slender faceless black humanoid, smooth featureless head, curved
> horns, bat wings, long tail, claws, gliding through a moonlit graveyard,
> sepia-teal Lovecraftian oil painting, full body, centered, dark background.

### `monsters/dhole.png` — Дхоул

> Dhole, gigantic pale worm-like burrower, circular mouth full of teeth, blind
> segmented body, emerging from a collapsing tunnel, dust and darkness,
> sepia-teal Lovecraftian oil painting, full body, centered, dark background.

### `monsters/vampire.png` — Вампир

> 1920s vampire, gaunt aristocratic undead man in a black Victorian suit and
> cape, pale face, red eyes, long fangs, mist and candlelight, sepia-teal
> Lovecraftian oil painting, full body, centered, dark background.

### `monsters/deep_one.png` — Глубинный

> Deep One, fish-human hybrid, glistening scales, gills, bulging eyes, webbed
> claws, holding a rusted trident, standing on a stormy coastal shore,
> sepia-teal Lovecraftian oil painting, full body, centered, dark background.

### `monsters/spawn.png` — Старшее порождение

> Elder Thing spawn, barrel-shaped alien with five starfish arms, feathery
> wings, tentacles, eyeless star-shaped head, ancient ice cavern, sepia-teal
> Lovecraftian oil painting, full body, centered, dark background.

### `monsters/ghost.png` — Призрак

> Ghost, translucent spectral figure in 1920s clothes, pale floating form,
> hollow eyes, wisps of ectoplasm, old mansion corridor, sepia-teal
> Lovecraftian oil painting, full body, centered, dark background.

### `monsters/crawler.png` — Слепой ползун

> Blind crawler, pale hairless humanoid, no eyes, long claws, crouched low,
> twitching head, dark basement and scattered bones, sepia-teal Lovecraftian
> oil painting, full body, centered, dark background.

---

# P1 — локации (необязательно, задел на будущее)

**Файл:** `assets/art/locations/<id>.png`, 1024×576.

| id | Промт (добавьте общий стиль) |
|---|---|
| `train_station` | 1920s Arkham railway station at night, steam locomotive, iron arches, fog, lone suitcase |
| `newspaper` | 1920s newspaper office, cluttered desks, typewriters, printing press, green shaded lamps |
| `curiosite` | dusty antiquarian shop, shelves of occult books and strange relics, warm lamp |
| `ma_boarding` | modest 1920s boarding house parlor, lace curtains, old armchairs, tea set |
| `hospital` | St. Mary's hospital ward, iron beds, arched windows, nun's silhouette, cold light |
| `administration` | Miskatonic University administration hall, dark wood, portraits, marble stairs |
| `library` | vast university library, towering bookshelves, brass ladders, green reading lamps |
| `science` | 1920s science laboratory, glassware, strange specimen jars, electrical apparatus |
| `asylum` | Arkham asylum corridor, barred windows, tiled walls, restrained shadows |
| `independence` | Independence Square at dusk, statue, pigeons, gas lamps, distant gate glow |
| `police` | 1920s police station, front desk, filing cabinets, wanted posters, tired detective |
| `silver_lodge` | Silver Twilight Lodge, occult meeting room, velvet curtains, ritual circle, candles |
| `general_store` | 1920s general store, shelves of goods, counter, hanging lamps |
| `ye_olde` | Ye Olde Magick Shoppe, cramped occult store, talismans, skulls, dust |
| `unvisited_isle` | foggy island in the Miskatonic River, ruins, dead trees, rowboat |
| `graveyard` | old Arkham graveyard, crooked headstones, iron fence, mist, full moon |
| `black_cave` | black cave entrance in a riverbank cliff, wet stone, torches, darkness |
| `hibbs` | Hibbs Roadhouse, rustic tavern interior, wooden tables, smoky lamps, patrons |
| `woods` | deep New England woods, twisted trees, faint path, foxfire glow |
| `old_mansion` | decaying Victorian mansion on a hill, broken windows, overgrown garden |
| `historical` | Historical Society museum, glass cases, old maps, dusty archives |
| `south_church` | South Church, gothic nave, stained glass, candles, empty pews |
| `velmas` | Velma's diner, chrome counter, stools, coffee pots, rainy window |

---

# P1 — Иные миры (необязательно)

**Файл:** `assets/art/worlds/<id>.png`, 1024×1024.

| id | Промт |
|---|---|
| `dreamlands` | Dreamlands coast, impossible sunset, black ships, dreamlike ruins, vast sky |
| `great_race` | City of the Great Race, cone-shaped bodies, ancient machines, time tunnels |
| `yuggoth` | Yuggoth, dark alien planet, fungal forests, black towers, distant sun |
| `rlyeh` | R'lyeh, drowned cyclopean city, green stone geometry, tentacles, underwater gloom |
| `abyss` | Abyss, endless stone stairs descending into a void, hooded shadows, violet mist |
| `leng` | Plateau of Leng, frozen wasteland, monastery, high priests, cold stars |
| `elder_things` | Elder Things city, geometric halls, laboratories, Antarctic ice and machinery |
| `kadath` | Kadath, vast dream-city on a mountain, strange domes, gods in shadow |

---

# P2 — мелочи (совсем необязательно)

- `assets/art/items/<id>.png` — иконки снаряжения: `dictionary`, `lamp`, `pistol`,
  `badge`, `pipe`, `medkit`, `map`, `charm`, `boots`, `cloak`.
  Формат 512×512, предмет по центру, тёмный фон.
- `assets/art/ui/parchment.png` — бесшовная текстура старой бумаги для поля.
- `assets/art/ui/card_frame.png` — рамка карты 800×1100 без текста.

---

# Что уже подключено в игре

- `ui/menu_bg.png` — фон главного меню.
- `portraits/<id>.png` — портрет в панели сыщика.
- `ancients/<id>.png` — иллюстрация в окне пробуждения и финальной битвы.
- `monsters/<id>.png` — иллюстрация в окне боя.
- `locations/<id>.png` — картинка контакта в локации.
- `worlds/<id>.png` — картинка врат/контакта в Ином мире.

Предметы пока не выводятся: для них оставлены пути и загрузчик.
