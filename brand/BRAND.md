# Chaos Ladder brand guide

![Brand board](brand-board.png)

## The idea
**Every rung was a sword once.** The line is already whispered in the game. The ladder stands for the
climb, the rung that breaks loose for the chaos, the sword for you.

## The logo
| File in `logo/` (SVG) and `png/` | Use |
|---|---|
| `stacked` | First choice: title screen, store pictures, posters |
| `wide` | Headers and narrow strips |
| `mark` | When the name is already nearby |
| `wordmark` | Under about 60 pixels high, or next to the mark. SVG only |
| `lettering` | The name on two lines, where the ladder itself is already in the picture, as on the title screen |
| `app-icon` | Program and store icon. `app-icon-square` where the shop rounds the corners itself |

Versions: `color` on dark, `on-light` on light, `white` and `ink` for one color.

- Leave space around it as wide as one rung is long.
- The sword leans 24 degrees, tip up and to the right. The H in the name leans the same way.
- On busy pictures, darken the area behind the logo first.
- Do not turn it, outline it, recolor the sword, or straighten the rung.

## Color
| Name | Hex | Use |
|---|---|---|
| Ladder Gold | `#FFDB8C` | Logo, titles |
| Blade | `#E8383B` | The sword, the one main button, danger |
| Stone | `#15141F` | Backgrounds |
| Parchment | `#F0E3C9` | Reading text, light backgrounds |
| Bronze | `#B38A4D` | Thin frames |
| Ink | `#09080D` | Outlines, text on gold, red or parchment |

The eight region colors belong to pictures of the tower, one region at a time:
Blossom `#FFB9CB`, Coral `#41C9BF`, Ember `#F25C1F`, Crystal `#9A6BF2`, Bazaar `#1F6FD6`,
Moonlit `#47579F`, Cloud `#BDD6F7`, Neon `#D41CA8`.

## Type
**Cinzel**, bold, for titles and names. **Alegreya Sans** for everything you read.
Both are free under the SIL Open Font License.

## Pictures
Real pictures from the game: flat color, ink outlines, looking up, one region per picture.

## Voice
Short, dry, a little ominous. The tower talks as if it knows you.
"You have been here before. You turned left."

## Making it again
`python source/logo.py` draws the SVG files, `python source/board.py` the board and the PNG files.
The door icons on the board are from game-icons.net (CC BY 3.0, see CREDITS.md): credit them
wherever the board is published. The logo itself is original.
