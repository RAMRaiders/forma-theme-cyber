# Cyber for Forma's Godot UI

The same look as the web theme, as a Forma theme add-on (a Godot pack) for the Godot UI:

- **Categories**: one card per kind of system, Cyber's neon picture for it on its own circuit
  board, its systems' logos along the bottom.
- **A system**: its logo, its life (launches, last made), its hardware, its photo, what it was,
  its best sellers and a fact.
- **Its games**: a rail of names beside the selected game's stage: its fan art, logo, screenshot
  (its video, once it rests there), its box in 3D with its spine and cartridge, who made it and
  what it is (games.gd).

Everything is drawn once and kept; nothing moves unless the pad moves it, so it costs nothing
while idle (measured on a Pi 5: 0% GPU on the cards and on a system page).

## Building

```sh
npm run godot:art              # the category pictures and boards (godot/art), from src/ui
npm run godot:pack -- <out>    # <out>/cyber/theme.pck and addon.json (default dist-godot)
```

The pack holds `res://themes/cyber/`: this folder, and from `public/systems/` each system's
`info.json`, `logo.webp`, `logo-small.webp`, `photo.webp` and best sellers' boxes. Install it as
an add-on (`<forma>/addons/cyber/`), then choose it in Start → Theme.

The fonts are DejaVu (see fonts/LICENSE).
