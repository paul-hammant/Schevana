# Settings

The look of everything: seventeen styles, eighteen palettes, each style's own options, every color, and the sizes of the text. A change shows at once and is kept for the style it was made in.

The original is [schevana/apps/settings.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/apps/settings.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/LOOKS.md)).

![The styles, each in small as its own code draws it](settings.png)

*The styles, each in small as its own code draws it*

![A color of Genera's, by hue, saturation and lightness](settings_colors.png)

*A color of Genera's, by hue, saturation and lightness*

| | |
|---|---|
| Original | `schevana/apps/settings.sls` |
| Port | [`app_settings.ae`](app_settings.ae), by hand; the options are translated into [`sch_options`](../lib/sch_options/module.ae) |
| Stands on | `sch_preview`, `sch_options`, `sch_hues`, `sch_saved`, `sch_table` |
| Checked by | oracle `palettes`, `hues`, `controls`; unit `spec_saved`; desktop |

## In Scheme, and in Aether

What can be changed of a style is a list in the style itself. The translator evaluates that list and writes a line for each option, so the port's Settings asks the same questions.

Schevana's:

**`schevana/styles/genera.sls`**

```scheme
                (genera-border "Border" 1 4)
                (genera-margin "White margin" 0 8)
                (genera-label-font "Label font"
                 (("Italic" . ui-italic)
                  ("Upright" . genera-command-font)
                  ("Code" . mono))))
```

The port's:

**`lib/sch_options/module.ae`**

```aether
        "genera/genera-border" -> option("genera-border", "Border", "Own", 1.0, 4.0, "")
        "genera/genera-margin" -> option("genera-margin", "White margin", "Own", 0.0, 8.0, "")
        "genera/genera-label-font" -> option("genera-label-font", "Label font", "Own", 0.0, 0.0, "Italic|ui-italic|Upright|genera-command-font|Code|mono")
```

## Running it

```bash
./build.sh
```

```bash
build/schevana Settings
```

Building makes no checks, so this is the fast way too.

## How it is checked

The palettes, the controls and the color arithmetic are held to Schevana's. `spec_saved` keeps the look through a damaged file and a newer one. The desktop spec changes the style in use and takes it back. There are no typefaces to choose, no Overrides, no saving a style as a new one, and no Display or Paths tab.

## The pictures

```bash
./build.sh --driver
```

```bash
tools/shots.py settings
```
