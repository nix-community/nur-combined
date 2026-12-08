# GT4Recomp vehicle selection GPU profiling

Notes from profiling sessions on December 9, 2026. These record the logs and settings pasted during investigation; they are not a controlled benchmark.

## Setup

- Framework 13 with Intel Arc B390 integrated graphics (Panther Lake).
- GT4Recomp 1.3.1, package source pinned to December 6, 2026.
- CoreGS 2.0, `GT4_HW_SCALE=3`, Wayland, 2880×1740 window.
- The sessions were reported as vehicle selection/showroom. `hw_effect_targets=1` was enabled, placing effect targets at 1x while the main render scale remained 3.
- A later run also set `GT4_CORE2_ROP_BLEND=1` and captured a GPU profile at vblank 1150.

## What the logs show

The recurring slow frames are primarily GPU-bound. In the first profile at vblank 1150, the largest category was three indexed, blended, depth-tested draws at 1920×672: 7.930 ms total isolated GPU time (2.64 ms each on average). The profile reported `rop=0` for those draws.

With ROP blending enabled, the profile at vblank 1150 captured 503 commands and 19.94 ms total isolated GPU time. Its largest category was two draws with the same 1920×672 indexed, blended, depth-tested shape: 4.718 ms total (2.36 ms each on average), again with `rop=0`. Other draws added further GPU work.

The aggregate vblank-1200 reports varied between runs:

| Run | Wall time per vblank | GPU wait | GPU busy |
| --- | ---: | ---: | ---: |
| Initial profile run | 20.36 ms | 7.22 ms | 14.14 ms |
| ROP blend, earlier capture | 20.27 ms | 7.97 ms | 14.87 ms |
| ROP blend, later capture | 22.15 ms | 8.41 ms | 16.98 ms |

The runs were not controlled for identical game state or workload, so these numbers do not establish that ROP blending helped or hurt. One earlier ROP run ended before its requested profile vblank, and another profile at vblank 950 captured only fill and compose work; neither is useful for comparing the showroom draws.

The supplied logs show occasional readbacks, but most recurring slow-frame samples have no readbacks. Readback cost therefore does not explain the steady run of late frames in these samples. The later ROP-enabled session reported 22.71 ms wall time per vblank at vblank 1800, with 11.66 ms GPU wait and 21.19 ms GPU busy.

## ROP blend finding

The pinned CoreGS source only routes draws to its fixed-function ROP blend path when their state is eligible. The large profile entries require a depth test (`z=test`), while the ROP eligibility check rejects depth tests other than hardware `ALWAYS`. As a result, those large draws remain `rop=0` even with `GT4_CORE2_ROP_BLEND=1`; the flag does not accelerate the main measured cost.

The profile command inserts synchronization to measure isolated GPU work. Its total is not frame time, and profiles from different runs can contain different numbers of draws. Compare per-draw categories only as clues, not as a performance win or regression without a repeatable same-scene benchmark.

## Follow-up ideas

- Investigate whether a depth-tested blend path can preserve the GS depth and framebuffer semantics while avoiding the current expensive shader/pixel-interlock work. The logs identify a candidate workload; they do not prove a safe implementation.
- If trying the visual-effects toggles (`GT4_CORE2_PERF_FLARES=1`, `GT4_CORE2_PERF_ROAD_SHEEN=1`, or `GT4_CORE2_PERFORMANCE=1`), keep scale at 3 and compare the same vehicle, camera, and menu state. No supplied run measured their effect on this scene.
- For a useful comparison, capture the same vehicle-selection state for the same duration, with and without one change at a time. Record vblank wall time, GPU wait/busy, late-frame counts, and the same GPU profile window.

No conclusion here establishes that a particular code change will improve performance. The strongest current finding is that the costly showroom draws are depth-tested and remain outside the ROP blend path.
