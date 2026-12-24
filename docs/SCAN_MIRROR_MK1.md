# Scan mirror Mk I

A steering mirror in front of the lens builds each picture from several slightly shifted exposures. It adds pixels a still probe can use; it does not add light.

| Upgrade | Made from | Cost | Still picture | While driving |
|---|---|---|---|---|
| Lens alone | cast blank | see OPTICAL_LENS_MK1.md | lens px | lens px |
| `scan-mirror` | 1 kg of proven hard rock | 3500 J, 120 s | 3 x lens px | half of that |
| `fine-scan` | 1 kg of rock proven hard, insulating and at least 75% clear | 5000 J, 150 s | up to 1920 px | 960 px |

- Both are fabricator recipes and saved in `opening_upgrades`. The mirror needs an installed lens; the fine stage needs the mirror. Forged saves without that evidence are refused.
- `optical_feed.gd` sizes the feed from `get_optical_lens()`. With three filters and the mirror the picture keeps its colour while driving.
- Real limits kept: motion spoils stitching, and detail is capped by the display.
- Values are game balance, not a real instrument.
