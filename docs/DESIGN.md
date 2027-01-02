# Chronos Design System (`DESIGN.md`)

Derived from Google Stitch Canvas (`projects/1082318028163802814`) for **Chronos v2.0** (Samsung Galaxy Tab S10 Ultra 1280×800 & Samsung Galaxy S26 Ultra 390×844).

## Visual Philosophy
- **Living Diorama + Velvety Bento Grid**: every module opens with an elastic `SliverAppBar` panoramic Living Diorama (bespoke dark-AMOLED artwork + 60fps interactive `<CustomPainter>` overlay + real time-of-day lighting) smoothly dissolving into a velvety midnight-indigo Bento Grid.
- **Dark-first AMOLED**: rich midnight-indigo tonal surfaces (`#090D21` → `#0E1226` → `#161A2F` → `#1A1E33` → `#25293E` → `#30334A`) rather than harsh pure black or loud neon.
- **Zero OS Emojis**: crisp thin vector icons everywhere.
- **100% Italian copy**: calm, natural, concise sentence-case Italian.

## Color Tokens
- `bgLowest`: `#090D21`
- `bg`: `#0E1226`
- `surfaceLow`: `#161A2F`
- `surface`: `#1A1E33`
- `surfaceHigh`: `#25293E`
- `surfaceHighest`: `#30334A`
- `onSurface`: `#DEE1FE`
- `onSurfaceMuted`: `#C6C5D6`
- `outlineMuted`: `#908F9F`
- `primary` (Astral Indigo): `#7C83FF` / `#BFC2FF`
- `secondary` (Celestial Gold): `#EEC063` / `#E6B85C`
- `tertiary` (Bioluminescent Teal): `#3CDDC7` / `#2DD4BF`
- `error` (Soft Rose): `#FFB4AB`

## Typography & Hierarchy
- **Display / Editorial Titles:** Serif (`Georgia` / `serif`), 28–34sp on Tablet, 24–28sp on Mobile, `-0.3` letter spacing.
- **UI Labels & Body:** Clean humanist sans (`Roboto` / system sans), 12–16sp.
- **Metrics, Times, Biometrics, Euro:** Monospace with `FontFeature.tabularFigures()`.

## Shapes & Motion
- Outer Bento cards: `20dp` radius, `1px` ghost border (`#C6C5D6` at 9–14% opacity).
- Inner interactive tiles & controls: `14–16dp` radius.
- Pills & Profile Avatar: `999dp` (full capsule/circle).
- Motion: `120ms easeOut` state changes; `320ms Curves.easeOutCubic` surface reveals; 60fps spring/particles on diorama overlays.
