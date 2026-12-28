# Headshot test comparison, 2026-12-22

These are scripted dedicated-server tests against stock `IsHeadShot`, not
live-match headshot rates. A match means agreement with stock classification,
not necessarily that the shot was a headshot.

The early cylinder-relative and surrogate measurements used experimental
fixtures. Later functional tests exercised an opt-in implementation.
[Logs, fixtures, settings and reproduction instructions](https://github.com/MariosK145/NewFreon/tree/MergeHexedUT/Research/HexedNET-2026-12-22/player-ping)
are retained in NewFreon's research archive.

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
1.17 units. This was an exact-shot-time experiment, not a history-buffer
test. The 104-case result is not directly comparable to the separate
128-case four-facing totals above.

In an earlier historical run, unprepared raw-bone snapshots agreed with
stock in 68/104 cases. That approach was removed from the active fixture.
Its aggregate result is retained for comparison, not as a recommended method.

## Two clients at different pings

These are paired classifications on pawn traces from scripted local clients.
The reference was an interpolated stock-prepared **server** head center,
not independent client-visible ground truth. Reference sampling can alter
the server pawn's pose cache.

| Grounded case | Measured shooter / target RTT ms | Pawn / primary traces | Surrogate matches | Cylinder-relative matches |
|---|---:|---:|---:|---:|
| Clear lane | 30.53 / 89.85 | 22 / 30 | 22/22 | 21/22 |
| Clear lane | 90.44 / 30.47 | 30 / 30 | 30/30 | 26/30 |
| Archive rerun | 90.57 / 30.95 | 30 / 30 | 30/30 | 26/30 |

Eight primary traces hit geometry instead of a pawn and were excluded.
These small correlated runs do not establish live-match error rates.

## Opt-in implementation: functional tests

The implementation samples a separate surrogate each server tick and
interpolates head history for compensated Lightning and Classic Sniper
shots. It is disabled by default; enable `bHistoricalHeadshots` in the
server's `[HexedNET.MutHexedNET]` configuration. It applies to `xPawn` and
subclasses, with fallback when history is unavailable. Historical decisions
replace subclass `IsHeadShot` overrides when history is used.

Two scripted clients used Lightning fire, a moving grounded target, GameSpeed
1.1 and TimeDilation 1.21. Server rates were approximately 100 ticks/s and
client rates approximately 250 FPS. The table counts use of history, not
accuracy against an independent reference.

| Target | Measured shooter / target RTT ms | Historical decisions / pawn traces |
|---|---:|---:|
| Stock xPawn | 32.89 / 91.25 | 30/30 |
| Stock xPawn | 90.12 / 30.96 | 30/30 |
| MiAFreon_Pawn | 31.26 / 89.61 | 17/17 |
| 3SPN Freon_Pawn | 30.47 / 90.17 | 17/17 |

The stock runs preceded the final collision guard. These runs used the
earlier exact-class checks; the current implementation uses an inheritance
check, which also passed a subclass regression. A longer MiAFreon run
recorded 24 historical decisions but timed out before completion; its cause
was not established. An initial 3SPN run used fallback for all 17 pawn traces
because its exact class was not yet included; the subsequent run above used
history for all 17.

## Performance and limits

The modeled surrogate microbenchmark recorded 0.20 seconds CPU baseline and
0.26 seconds capture for 16,000 iterations: approximately 3.75 microseconds
per modeled capture. It did not measure production history management or
the cylinder-relative ray method, so it cannot establish a relative speedup
or end-to-end server cost.

The experiments do not establish equivalence for custom pawn headshot
overrides, arbitrary meshes and animations, changing collision dimensions,
teleports, packet loss or human-controlled games.
