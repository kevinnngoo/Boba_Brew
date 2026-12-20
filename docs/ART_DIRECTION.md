# Art Direction

**Feel:** a cozy pastel tea town at golden hour. Rounded shapes, warm creams, soft contrast. It should be
readable at phone size for players aged 9–12, and look good in a screenshot without looking neon or washed out.

## Palette (`src/shared/Config/Palette.luau`, mirrored in Figma variables "Boba Palette")

| Token | Hex | Use |
|---|---|---|
| Cream | #F7E6CC | Panels, cards |
| CreamLight | #FFF8EE | Panel backgrounds, light text on dark |
| BrownSugar | #835F49 | Secondary text, accents |
| Ink | #5A4034 | Primary text (brown, softer than black) |
| InkSoft | #786256 | Captions |
| Strawberry | #F4B8C8 | Warm accent, warnings that aren't errors |
| Matcha | #B8CBA3 | Primary buttons ("go") |
| Taro | #C5B4E3 | Secrets, discovery |
| Gold | #F2C14E | Rewards, the "now" step, the daily special |
| Good / Warn | #7FB069 / #E9A23B | Done / extra-ingredient states (always paired with ✓ / ✕ text) |

The spec suggests Milk Tea Cream #FFF1DD, Brown Sugar #A66A45, Strawberry #F3A6B8, Matcha #A8C69F,
Taro #B6A1D8 and Chocolate #503A32. Ours are the same family, adjusted for contrast against the cream
panels. Measured contrast on Cream #F7E6CC: Ink 7.7:1, BrownSugar 4.6:1, InkSoft 4.7:1, so every text token passes
WCAG AA (4.5:1) at any size. In 0.5.0, BrownSugar (was #89634D, 4.3:1) and InkSoft (was #8C7364, 3.6:1) were
darkened slightly because captions are 13–15 px. The Figma variables still hold the old values and need the same change.

## Type
Headings: Fredoka One. Body: Montserrat / Gotham (Roblox built-ins). Sizes are in design px, scaled by
`HUD.scale = clamp(min(W/1000, H/380), 0.8, 1.25)`.

## Rules
- **Never rely on color alone.** Every ingredient has an icon *and* a name, and every state has a glyph (✓ ✕ ⭐ 🔒).
- **Progressive disclosure.** A brand-new player sees one thing at a time: order, coach, next station.
  Menus appear after the first serve.
- **Keep clear of system UI.** Roblox chat, the thumbstick and the jump button are reserved zones (`HUD.zones`),
  enforced by `tests/smoke/run_layout.luau` on 9 device sizes.
- **Motion is short** (≤ 0.6 s), and Reduced motion turns off confetti, flying coins and bobbing.

## World and lighting (`WorldService.buildLighting`)
Toned down after the owner's 0.4.1 playtest ("saturation EXTREMELY bright"): Brightness 1.6, exposure
−0.25, light atmosphere haze, ColorCorrection saturation −0.12 / contrast +0.1, mild Bloom.
Shop walls and awnings are warm creams, not white. Day/night and rain are planned (SPEC_STATUS §5).

## Assets
All geometry is procedural Roblox parts. There are no free models, external meshes or decals.
See [AUDIO_ASSETS.md](AUDIO_ASSETS.md).

## Figma
File: https://www.figma.com/design/0sindhJyxZGN6L9DJGLYhp. Pages: First Minute (current vs proposed),
Components, Notes & Specs.
