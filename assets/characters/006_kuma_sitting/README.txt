Kotohogu sprite package: 006_kuma_sitting
Source: 006_kuma_sitting.png
Source size: 1254x1254
Output PNG: 288x288 pixels, transparent
Alignment: BottomCenter (Keep = original; Center = largest foreground component center; BottomCenter = component bottom boundary at y=264)
Alpha noise removal: 2 percent (0 = disabled)
Anchor mask: alpha > 5%, 8-connected, largest foreground component

walk_front_01..04: front walk
walk_back_01..04: back walk
walk_right_01..04: right walk
walk_left_01..04: horizontal flips of right walk
idle_front_01: idle
clap_front_01..02: clap
006_kuma_sitting_sheet_4x4.png: 4x4 sprite sheet
preview_*.gif: animation previews

IMPORTANT:
Equal-grid crop/resizing with optional translation and explicitly requested low-alpha cleanup.
Detached effects move with the character. This script does not reconstruct overlapping cells.
Inspect the preview before adding assets to the app.

sleep_front_01.png: extracted from the bottom-right tile of the original source PNG.
The sleep tile uses bilinear resizing and a 2% alpha cleanup, aligned to the largest component (bottom boundary y=264). Existing 15-tile reconstruction and GIFs are unchanged; regenerate with -IncludeSleep for a full 16-tile reconstruction.
