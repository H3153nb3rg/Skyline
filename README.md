# Skyline

A Processing sketch that generates skylines of invented cities for high-resolution art prints. The look leans on Bauhaus: geometric shapes and clear colors, combined with staggered layers, haze and a subtle linen texture.

![Twelve generated skylines](docs/contact-sheet.jpg)

Every image is defined by a JSON config and a seed. Each export comes with a JSON sidecar from which the same image can be generated again.

## Getting started

1. Install [Processing 4](https://processing.org/download).
2. Open `Skyline/Skyline.pde` and run it. No additional libraries are needed.

Print files need more memory than previews. If the sketch reports too little memory, raise the maximum memory in the Processing preferences to 2048 MB. Exporting a video requires [ffmpeg](https://ffmpeg.org) on the system path. Without it, the sketch saves the individual frames.

## Settings window

A second window next to the sketch holds all settings. Changes show in the preview right away.

![Preview and settings window](docs/settings.jpg)

- **Save as startup** writes the current settings to `Skyline/data/config.json`, which loads on the next start. The previous file is kept as `config.previous.json`.
- **Load startup** goes back to those settings, **Defaults** goes back to the built-in ones.
- While a print file or film is being saved, the settings are locked. A film can be canceled.

Press G to hide or show the window.

## Keys

| Key | Action |
| --- | --- |
| Space | random new seed |
| Left / Right | seed −1 / +1, or page through the contact sheet |
| K | contact sheet with twelve seeds, click an image to pick it |
| M | save the current image as a favorite |
| V | show saved favorites, click an image to pick it |
| P | next palette |
| B | label on or off |
| W | play the growing skyline |
| S | save a preview (PNG) |
| D | save the print file at full resolution (TIFF and PNG) |
| A | save an actual-size crop for a test print |
| F | save the growing skyline as a film |
| R | reload the config after editing it |
| O | open another config or a sidecar |
| G | show or hide the settings window |

Exports go to `Skyline/output/`, favorites to `Skyline/output/favorites/`. Existing files are never overwritten.

## Config

The settings window covers every parameter. They can also be edited by hand in `Skyline/data/config.json`. Omitted values fall back to defaults. With `auto`, the seed decides. Sidecars always store the choice that was made instead of `auto`.

| Parameter | Values |
| --- | --- |
| `seed` | any integer |
| `print.width_mm`, `height_mm`, `dpi` | format, by default A2 portrait at 360 dpi |
| `print.formats` | `["tiff", "png"]` or just one of them |
| `print.proof_mm` | size of the test print crop, `[width, height]`, by default fits A4 with margins |
| `composition.horizon`, `axis` | position of the horizon and the main axis as a fraction of the format |
| `composition.profile` | `auto`, `peak`, `valley`, `rising`, `flat` |
| `composition.disc` | disc in the sky: `auto`, `none`, `on` |
| `city.layers`, `density` | number of layers (1 to 8), density (0 to 1) |
| `city.width_range`, `height_range` | building width and height as a fraction of the format, `[min, max]` |
| `hero.type` | hero building: `auto`, `none`, `tv_tower`, `ring_tower`, `setback_tower` |
| `hero.height` | height of the hero building as a fraction of the image height |
| `scene.bridge` | `auto`, `none`, `suspension`, `cable_stayed`, `arch`, `viaduct` |
| `scene.ferris_wheel`, `ship` | Ferris wheel and ocean liner: `auto`, `none`, `on` |
| `scene.sky` | `auto`, `none`, `airplane`, `airship`, `balloon` |
| `scene.clouds` | `auto`, `none`, `on` |
| `scene.chance` | how likely each extra set to `auto` is, from 0 to 1 (default 0.12) |
| `look.palette` | `auto`, `dessau`, `petrol`, `terracotta`, `night`, `signal_red`, `sage`, `north_sea`, `ochre`, `sorbet`, `sunset`, `forest_night` |
| `look.light` | light direction: `auto`, `left`, `right` |
| `look.haze`, `vignette` | strength of the haze and of the edge tint (0 to 1) |
| `texture.type`, `grain_mm`, `strength` | `linen`, `paper` or `none`, grain size in mm, strength (0 to 0.5) |
| `label.show`, `text` | label on (`true`) or off, custom text or `auto` for an invented city name |
| `animation.seconds`, `hold_seconds` | duration of the growth and of the still image at the end |
| `animation.fps`, `height_px` | frame rate and height of the film in pixels |

With `auto`, each extra appears only now and then: at the default `scene.chance`, about half of the images have none. A ship set to `auto` never appears together with a bridge. Set both explicitly to combine them.

![Bridges, Ferris wheel and ocean liner](docs/landmarks.jpg)

![Airplane, airship, balloon and clouds](docs/sky.jpg)

![Six of the eleven palettes, each on the same three cities](docs/palettes.jpg)

## Printing

The files are RGB with an embedded sRGB profile. Print at 100 % scale, otherwise the size will be off. When printing with an ICC profile for the paper, turn off color correction in the printer driver.

The texture looks fainter in the preview than in print, because its grain is smaller than a pixel there.

## Animation

The disc appears first, then the layers grow from back to front, and the hero building comes last. Bridges extend across the water, the ship sails in and the Ferris wheel turns. Clouds drift in, and the airplane, airship or balloon arrives late in the film. The final frame shows the same motif as the print.

![Two skylines growing](docs/growth.jpg)

## Font

The label uses [Jost](https://github.com/indestructible-type/Jost), licensed under the SIL Open Font License. See `Skyline/data/Jost-OFL.txt`.
