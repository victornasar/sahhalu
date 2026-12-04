# Creative direction: Sahhalu
Status: agreed 2026-12-03

## 1. Context
- Product: A quiet macOS dua reminder app with menu bar presence, passive notifications, and Apple Widgets — [client]
- Audience: Personal workday use on macOS — [client]
- The app must: Make remembering and making dua during the workday effortless, with zero guilt on missed days — [client]
- Values: Quiet, warm, unhurried, personal, guilt-free — [client]

## 2. Selected direction: Ink on paper, at dawn
Built around the reed-cut سـ (D mark). Feels like a beautifully kept notebook rather than a productivity tracker.
- The one memorable thing: Paper ground, Midād ink, and Fajr pre-dawn blue reserved strictly for meaningful moments (dua made, dua saved, active reading/focus).

## 3. Design system
### Colour
| Role | Name | Light | Dark |
| --- | --- | --- | --- |
| Background | Paper | `#F6F3EC` | `#141416` |
| Text and mark | Midād | `#1A1918` | `#EFEAE0` |
| Secondary | Graphite | `#6E6A63` | `#9A958C` |
| Accent | Fajr | `#3E5A7A` | `#8FA9C8` |

### Typography
- Interface: SF Pro / SF Arabic (system, supports Dynamic Type).
- Dua Arabic text: Noto Naskh Arabic (SIL OFL, bundled in app and widget; licence in `App/Resources/NotoNaskhArabicOFL.txt`), 34pt on Today, about 1.9em line pitch, right-aligned, no tracking.
- Wordmark: skipped for now; use the D mark alone.

### Motion & Voice
- Motion: 300–450ms gentle ease-in-out. No bounce, no loud celebrations. Quiet ink-settle state when dua is made.
- Voice: Warm, brief, never guilt-tripping. "Welcome back" after missed days. No streaks, no missed-day counts.

## 4. Constraints (pass/fail)
- C1 No green, no gold, no gradients anywhere in the app or widget.
- C2 Fajr appears only at meaningful moments (dua made today, dua saved, primary action).
- C3 Generous margins and one thing on screen at a time on Today.
- C4 Starter duas are clearly marked as starters and easy to edit or delete.
- C5 Widget defaults to showing a dua with an interactive "Made dua" button, and switches to a quiet private prompt with one toggle.

## 5. Avoid
- Streaks, counters, or guilt-inducing copy.
- Generic boxed card stacks or default system blue accents.
- Bouncy spring animations or confetti.
