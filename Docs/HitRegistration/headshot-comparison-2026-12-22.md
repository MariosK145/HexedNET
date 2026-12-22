# Headshot test comparison, 2026-12-22

These are scripted dedicated-server tests against stock `IsHeadShot`, not
live-match headshot rates. A match means agreement with stock classification,
not necessarily that the shot was a headshot.

The cylinder-relative implementation was an uncommitted NewFreon working-tree
change when tested; it is not necessarily present in this branch. The
head-center surrogate was an isolated experiment, not production code.
Logs and experimental fixtures were retained in NewFreon's
`Research/HexedNET-2026-12-22` archive, outside this repository.

## Rewound collision approximations

| Fixture | Method | Stable matches | Crouch-transition matches | Transition false positives / negatives |
|---|---|---:|---:|---:|
| Lightning, four facings | Previous translated ray | 64/64 | 34/64 | 8 / 22 |
| Lightning, four facings | Cylinder-relative ray | 64/64 | 52/64 | 0 / 12 |
| Lightning, reconciliation off | Cylinder-relative ray | 16/16 | 14/16 | 0 / 2 |
| Lightning, reconciliation on | Cylinder-relative ray | 16/16 | 14/16 | 0 / 2 |
| Classic Sniper, reconciliation off | Cylinder-relative ray | 16/16 | 14/16 | 0 / 2 |
| Classic Sniper, reconciliation on | Cylinder-relative ray | 16/16 | 14/16 | 0 / 2 |

The four-facing runs used the same case design but were separate runs. The
cylinder-relative approximation improved transition agreement from 34/64 to
52/64; 12 transition headshots still became body shots. It maps the historical
cylinder-relative ray to the current cylinder and invokes stock
`IsHeadShot`; it does not restore historical skeletal pose.

## Alternative cylinder geometry

| Candidate | Stable matches | Transition matches | Total |
|---|---:|---:|---:|
| Sphere centered at cylinder top | 8/16 | 8/16 | 16/32 |
| Sphere inside cylinder, touching top | 14/16 | 14/16 | 28/32 |
| Cylinder-relative ray | 16/16 | 14/16 | 30/32 |

These are separate isolated candidate runs. The inside-touching sphere
regressed two stable controls, so neither sphere model was adopted.

## Historical head-center prototype

This Lightning fixture compared all candidates on the **same 104 valid
cases**. Another 24 attempted traces hit scene geometry rather than the
target cylinder and were excluded.

| Candidate | Stable matches | Transition matches | Total matches | False positives / negatives |
|---|---:|---:|---:|---:|
| Exact reference head center, geometry control | 52/52 | 52/52 | 104/104 | 0 / 0 |
| Stock-pose surrogate head center | 52/52 | 52/52 | 104/104 | 0 / 0 |
| Cylinder-relative ray | 44/52 | 36/52 | 80/104 | 0 / 24 |

The surrogate used a separate pawn to reproduce stock's server pose before
sampling its head center. Its mean center error was 0.58 units; maximum was
1.17 units. It is an exact-shot-time experiment, not an implemented history
buffer or production replacement. The 104-case result is not directly
comparable to the separate 128-case four-facing totals above.

In an earlier historical run, unprepared raw-bone snapshots agreed with
stock in 68/104 cases. That approach was removed from the active fixture.
Its aggregate result is retained for comparison, not as a recommended method.

## Performance and limits

The modeled surrogate microbenchmark recorded 0.20 seconds CPU baseline and
0.26 seconds capture for 16,000 iterations: approximately 3.75 microseconds
per modeled capture. It did not measure production history management or
the cylinder-relative ray method, so it cannot establish a relative speedup
or end-to-end server cost.

The experiments do not establish equivalence for custom pawn headshot
overrides, arbitrary meshes and animations, changing collision dimensions,
teleports, packet loss or human-controlled games.
