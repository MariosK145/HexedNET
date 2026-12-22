# Hit registration and network investigation

Historical evidence collected from the shot-timing, UDP/performance and
related hit-registration sessions. These are results from different commits,
fixtures and dates, **not one controlled experiment**.

Selected 2026-12-22 evidence and experimental tools are retained in
NewFreon's `Research/HexedNET-2026-12-22` directory, outside this submodule.

## Summary

- Short-range scripted Shock and Lightning tests generally passed, including
  66 pose/movement cases across 24, 68 and 110 ms simulated RTT. These do not
  establish correctness for human-controlled pawns.
- Two server firing-timing defects were reproduced in a specific asymmetric
  latency fixture and fixed on the timing branch. Later long-range misses also
  involved a fixture that moved targets while reporting zero velocity.
  Correcting that fixture improved results, but the production cause remains
  unproven.
- A later 16,000-unit moving-Shock retest failed at both GameSpeed 1.0 and
  1.1. A separate 1.1 timing-limit assertion also failed on an unchanged
  committed baseline. Neither finding establishes that 1.1 caused misses.
- Server reconciliation was the largest cost in the synthetic CPU baseline;
  network queueing tests showed lower echo latency with fq_codel and CAKE
  than FIFO under one artificial saturated load. Neither measures production
  match performance.
- Experimental shadow-bone diagnostics are **observational**, uncalibrated
  and on a separate local branch; they do not determine actual damage.
- A 2026-12-21 loopback A/B test compared upstream HexedNET `e818c93` with
  fork `8e41c23`. Concurrent rocket salvos mixed client-side flocks for all
  eight upstream observers and none of eight fork observers. These are short
  synthetic trials, not estimates of live-match hit or miss rates.
- A 2026-12-22 held-Shock test found no clear difference between forced
  start-fire on and off in short synthetic moving-target trials, including
  20 ms RTT and a two-client asymmetric-jitter retry with measured 100 Hz
  server and 250 FPS client targets.

## Contents

- [Headshot test comparison](headshot-comparison-2026-12-22.md): rewound
  cylinder approximations, surrogate comparisons and opt-in runtime checks.
- [Hit registration and timing](hit-registration.md): test results, visual
  geometry, warnings and limitations.
- [Upstream versus fork A/B](hexednet-ab-2026-12-21.md): every recorded
  stationary, moving-target, rocket and simultaneous-flock trial.
- [Forced start-fire on/off](forced-start-fire-2026-12-22.md): held Shock fire
  against moving and stationary targets on the current packaged build.
- [CPU and network](performance-network.md): synthetic profiles, shadow cost,
  qdisc and socket experiments.
- [Branches and evidence](sources.md): exact local branch pointers, session
  descriptions and evidence limitations.

Historical branch pointers can differ from the current checkout.
