# Seasons for Omarchy

Wallpapers that follow the real season. A theme brings photos for winter, spring, summer and
autumn; the plugin shows the ones for now, with a new photo every morning.

![The panel, with the winter photos of a Dolomites theme](preview.png)

- A bar icon for the season: click for the panel, right click for the next photo.
- Pick a photo, or stay on one season for as long as you like.
- Works with any theme, and hides on themes without seasons.
- Seasons are swapped south of the equator, from your time zone.
- No network access, no systemd units, nothing to set up.

## Install

```bash
omarchy plugin add https://github.com/alessandroros/omarchy-seasons-plugin
omarchy plugin enable enrosadira.seasons --section right
```

## Try it with a ready-made theme

[Enrosadira](https://github.com/alessandroros/omarchy-enrosadira-theme) has more than 70 photos of the Dolomites,
sorted by season. The panel's preview above shows its winter:

```bash
omarchy theme install https://github.com/alessandroros/omarchy-enrosadira-theme
```

The plugin shows nothing in the bar until the current theme has seasons.

## Add seasons to a theme

Put photos in a `seasons` folder, in the theme itself or, for a theme that isn't yours, in
`~/.config/omarchy/backgrounds/<theme>/seasons`:

```
seasons/
├── winter/01-first-snow.jpg
├── spring/01-crocus.jpg
├── summer/01-high-pasture.jpg
├── autumn/01-golden-larches.jpg
└── seasons.json          (optional)
```

Titles come from the file names. `seasons.json` can set them, and move the borders between
seasons (months as in the northern hemisphere):

```json
{
  "months": { "winter": [12, 1, 2, 3], "spring": [4, 5, 6], "summer": [7, 8, 9], "autumn": [10, 11] },
  "titles": { "winter/01-first-snow.jpg": "First snow" }
}
```

Keep a few images in the theme's own `backgrounds` folder for people without the plugin.

A title can also be given by language. The panel follows the language picked in Omarchy, and falls
back to English:

```json
{ "titles": { "winter/01-first-snow.jpg": { "en": "First snow", "it": "Prima neve" } } }
```

## What it changes

While a theme with seasons is active, its season's photos are copied next to its other backgrounds in
Omarchy's working copy (`~/.local/state/omarchy/current`), and one of them is shown. The plugin records
the copies it makes, and only ever removes those: the theme's own backgrounds, files from other tools and
the theme's folder are left alone. Choices are kept in `~/.local/state/omarchy-seasons`.

## Remove

```bash
omarchy plugin remove enrosadira.seasons
omarchy theme set "$(omarchy theme current)"
rm -r ~/.local/state/omarchy-seasons
```

The second line applies the theme afresh, without the copied photos, and the third forgets your choices.

## Dependencies

None to install: it uses `bash`, `jq`, `awk` and `flock`, which Omarchy already has.

## Key binding

`omarchy-shell enrosadira.seasons toggle` opens the panel, and `next` goes to the next photo.

## Development

`tests/run.sh` tests the engine in a throwaway home. Made with Claude Code; tested on Omarchy
4.6.3, with the Shibumi bar.

MIT license. The photos in the preview are from Unsplash, by Daniel Seßler, Cristina Gottardi,
Marek Piwnicki and Thomas Röggla; the plugin itself ships none.
