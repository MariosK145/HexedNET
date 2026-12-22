# HexedNET A/B: hit registration and rockets

## Setup

- Tested 2026-12-21: upstream source `e818c93`; fork source `8e41c23`
  and a separately packaged fork binary.
- Isolated dedicated server and client(s), default common HexedNET settings,
  symmetric loopback delay, no injected loss or jitter. Upstream HexedSRC
  GUI fonts were patched only to permit Linux compilation.
- Fixtures centered the client's weapon (`SetHand(2)`) consistently in both
  versions. Short stationary tests used DM-Rankin; the remaining cases used
  an artificial open Torlan lane.
- Injected RTT is a proxy target, not measured game ping. Reported RTT is
  the client's `GetAveragePing()` value at result time.
- Hits are authoritative server damage events; rocket damage can be
  splash. Samples are small and individual motion phases differ.

Effective common settings, in order:
`PingFrequency LagCompensationLimit ProjectileCompensationLimit
MaxCollisionCheckRate bForceStartFireRPCs ForceStartFireThreshold
BASLocationTolerance BASAngleTolerance BASTemporalTolerance
bClientSideCollisions CSCSpatialTolerance CSCTemporalTolerance
bRubberbandingFix bLinkMeshes` =
`2.00 300 125 90 True 0.10 36 -0.50 50 True 3.00 50 False True`.

## Aggregate damage events

Counts sum four independent short trials per version. Rocket counts include
splash; different target-motion phases prevent a controlled causal ranking.

| Case | Upstream hits/shots | Fork hits/shots |
|---|---:|---:|
| near-hit | 16/16 | 16/16 |
| near-miss | 0/16 | 0/16 |
| long-range | 16/16 | 16/16 |
| shock-moving | 39/40 | 38/40 |
| rocket-direct | 32/32 | 32/32 |
| rocket-miss | 0/32 | 0/32 |
| rocket-moving | 4/32 | 5/32 |
| rocket-flock | 7/12 | 5/12 |

## Stationary targets: Shock Rifle

Each cell is `hits/shots (reported RTT ms)`. Short distance: 200 units;
target radius: 25. Measured near-hit ray offsets: 21.86–21.88 units;
near-miss offsets: 27.72–27.76. Long-range: 16,000 units in an artificial
open Torlan lane.

| Injected RTT ms | Version | Near-hit | Near-miss | Long-range |
|---:|---|---:|---:|---:|
| 10 | upstream | 4/4 (12.79) | 0/4 (10.60) | 4/4 (11.57) |
| 10 | fork | 4/4 (12.13) | 0/4 (13.20) | 4/4 (13.32) |
| 30 | upstream | 4/4 (28.53) | 0/4 (28.23) | 4/4 (31.60) |
| 30 | fork | 4/4 (40.85) | 0/4 (35.73) | 4/4 (29.61) |
| 60 | upstream | 4/4 (56.22) | 0/4 (60.66) | 4/4 (61.00) |
| 60 | fork | 4/4 (62.39) | 0/4 (63.57) | 4/4 (67.34) |
| 120 | upstream | 4/4 (132.65) | 0/4 (126.63) | 4/4 (131.13) |
| 120 | fork | 4/4 (120.44) | 0/4 (117.57) | 4/4 (122.10) |

## Moving targets and rockets

Moving targets oscillate laterally by 80 units at 4 radians/game-second
(maximum speed 320 units/game-second); the stationary shooter aims at
the current replicated target center without projectile leading. Short
cases use a 600-unit lane. Rocket miss aims 600 units laterally away;
the sampled ray stays beyond the 220-unit splash radius plus 25-unit
target radius. Single-flock fires one three-rocket tight-spread salvo at
3,000 units. Other cases hold fire for 6.5 game-seconds.

`Motion` is maximum authoritative displacement (units). `Ray` is the
range of sampled client aim-ray offsets, not a per-shot hit test.
`Flock` gives observed complete/invalid flock and rocket-index bitmask;
`-` means flock formation was not checked.

| Injected RTT ms | Version | Case | Hits/shots | Damage | Reported RTT ms | Motion | Ray | Flock |
|---:|---|---|---:|---:|---:|---:|---:|---|
| 10 | upstream | shock-moving | 9/10 | 405 | 10.55 | 80.00 | 0.03–0.06 | - |
| 10 | fork | shock-moving | 10/10 | 450 | 13.55 | 80.00 | 0.03–0.07 | - |
| 10 | upstream | rocket-direct | 8/8 | 672 | 12.31 | 0.00 | 0.03–0.03 | - |
| 10 | fork | rocket-direct | 8/8 | 705 | 12.37 | 0.00 | 0.03–0.03 | - |
| 10 | upstream | rocket-miss | 0/8 | 0 | 9.88 | 0.00 | 424.47–424.47 | - |
| 10 | fork | rocket-miss | 0/8 | 0 | 11.69 | 0.00 | 424.24–424.24 | - |
| 10 | upstream | rocket-moving | 1/8 | 88 | 9.94 | 80.00 | 0.03–0.06 | - |
| 10 | fork | rocket-moving | 1/8 | 89 | 12.52 | 80.00 | 0.03–0.07 | - |
| 10 | upstream | rocket-flock | 1/3 | 88 | 10.45 | 0.00 | 0.22–0.22 | yes/no/7 |
| 10 | fork | rocket-flock | 1/3 | 89 | 12.56 | 0.00 | 0.22–0.22 | yes/no/7 |
| 30 | upstream | shock-moving | 10/10 | 450 | 31.28 | 80.00 | 0.03–0.07 | - |
| 30 | fork | shock-moving | 9/10 | 405 | 31.92 | 80.00 | 0.03–0.07 | - |
| 30 | upstream | rocket-direct | 8/8 | 704 | 31.53 | 0.00 | 0.01–0.01 | - |
| 30 | fork | rocket-direct | 8/8 | 704 | 31.58 | 0.00 | 0.03–0.03 | - |
| 30 | upstream | rocket-miss | 0/8 | 0 | 30.10 | 0.00 | 424.24–424.24 | - |
| 30 | fork | rocket-miss | 0/8 | 0 | 30.51 | 0.00 | 424.24–424.24 | - |
| 30 | upstream | rocket-moving | 1/8 | 89 | 30.56 | 80.00 | 0.03–0.07 | - |
| 30 | fork | rocket-moving | 2/8 | 175 | 32.59 | 80.00 | 0.03–0.07 | - |
| 30 | upstream | rocket-flock | 2/3 | 169 | 32.35 | 0.00 | 0.26–0.26 | yes/no/7 |
| 30 | fork | rocket-flock | 2/3 | 170 | 30.15 | 0.00 | 0.28–0.28 | yes/no/7 |
| 60 | upstream | shock-moving | 10/10 | 450 | 62.50 | 80.00 | 0.03–0.06 | - |
| 60 | fork | shock-moving | 10/10 | 450 | 68.01 | 80.00 | 0.03–0.07 | - |
| 60 | upstream | rocket-direct | 8/8 | 672 | 60.16 | 0.00 | 0.03–0.03 | - |
| 60 | fork | rocket-direct | 8/8 | 672 | 58.62 | 0.00 | 0.02–0.02 | - |
| 60 | upstream | rocket-miss | 0/8 | 0 | 64.83 | 0.00 | 424.24–424.24 | - |
| 60 | fork | rocket-miss | 0/8 | 0 | 60.04 | 0.00 | 424.24–424.24 | - |
| 60 | upstream | rocket-moving | 1/8 | 89 | 62.98 | 80.00 | 0.03–0.07 | - |
| 60 | fork | rocket-moving | 1/8 | 88 | 63.32 | 80.00 | 0.03–0.07 | - |
| 60 | upstream | rocket-flock | 2/3 | 171 | 59.47 | 0.00 | 0.03–0.03 | yes/no/7 |
| 60 | fork | rocket-flock | 1/3 | 89 | 61.01 | 0.00 | 0.04–0.04 | yes/no/7 |
| 120 | upstream | shock-moving | 10/10 | 450 | 124.10 | 80.00 | 0.03–0.07 | - |
| 120 | fork | shock-moving | 9/10 | 405 | 118.56 | 80.00 | 0.03–0.07 | - |
| 120 | upstream | rocket-direct | 8/8 | 704 | 121.00 | 0.00 | 0.03–0.03 | - |
| 120 | fork | rocket-direct | 8/8 | 672 | 119.77 | 0.00 | 0.03–0.03 | - |
| 120 | upstream | rocket-miss | 0/8 | 0 | 118.83 | 0.00 | 424.48–424.48 | - |
| 120 | fork | rocket-miss | 0/8 | 0 | 121.31 | 0.00 | 424.48–424.48 | - |
| 120 | upstream | rocket-moving | 1/8 | 89 | 120.69 | 80.00 | 0.03–0.07 | - |
| 120 | fork | rocket-moving | 1/8 | 88 | 120.73 | 80.00 | 0.03–0.06 | - |
| 120 | upstream | rocket-flock | 2/3 | 171 | 122.97 | 0.00 | 0.03–0.03 | yes/no/7 |
| 120 | fork | rocket-flock | 1/3 | 89 | 125.82 | 0.00 | 0.04–0.04 | yes/no/7 |

## Concurrent rocket flocks

Two players fire overlapping three-rocket tight-spread salvos toward
separate stationary targets 3,000 units away. Each observer checks that
flock members have the same instigator. `Mixed` indicates rockets from
different launchers appeared in one client-side flock. `Invalid` indicates
a fully populated observed flock had invalid or duplicate references or
indices. `Warnings` counts client `Accessed array`/`Accessed None` logs.
`Owners seen` counts distinct projectile instigators observed by that
client; launch gap is measured on the server in game-seconds.

| Injected RTT ms | Version | Player | Hits/rockets | Damage | Reported RTT ms | Gap s | Owners seen | Complete | Mixed | Invalid | Warnings |
|---:|---|---|---:|---:|---:|---:|---:|---|---|---|---:|
| 10 | upstream | ABTest0 | 1/3 | 88 | 13.04 | 0.05 | 2 | yes | yes | yes | 2 |
| 10 | upstream | ABTest1 | 2/3 | 169 | 9.97 | 0.05 | 2 | yes | yes | yes | 2 |
| 10 | fork | ABTest0 | 2/3 | 169 | 17.39 | 0.06 | 2 | yes | no | no | 0 |
| 10 | fork | ABTest1 | 2/3 | 169 | 15.50 | 0.06 | 2 | yes | no | no | 0 |
| 30 | upstream | ABTest0 | 1/3 | 88 | 31.19 | 0.05 | 2 | yes | yes | yes | 2 |
| 30 | upstream | ABTest1 | 2/3 | 170 | 34.96 | 0.05 | 2 | yes | yes | yes | 2 |
| 30 | fork | ABTest0 | 2/3 | 168 | 33.16 | 0.05 | 2 | yes | no | no | 0 |
| 30 | fork | ABTest1 | 2/3 | 170 | 32.48 | 0.05 | 2 | yes | no | no | 0 |
| 60 | upstream | ABTest0 | 2/3 | 170 | 61.01 | 0.06 | 2 | yes | yes | yes | 4 |
| 60 | upstream | ABTest1 | 2/3 | 170 | 63.40 | 0.06 | 2 | yes | yes | yes | 4 |
| 60 | fork | ABTest0 | 2/3 | 171 | 59.13 | 0.00 | 2 | yes | no | no | 0 |
| 60 | fork | ABTest1 | 2/3 | 171 | 61.28 | 0.00 | 2 | yes | no | no | 0 |
| 120 | upstream | ABTest0 | 2/3 | 170 | 119.82 | 0.05 | 2 | yes | yes | yes | 2 |
| 120 | upstream | ABTest1 | 2/3 | 169 | 121.43 | 0.05 | 2 | yes | yes | yes | 2 |
| 120 | fork | ABTest0 | 1/3 | 88 | 125.00 | 0.11 | 2 | yes | no | no | 0 |
| 120 | fork | ABTest1 | 2/3 | 170 | 123.86 | 0.11 | 2 | yes | no | no | 0 |

## Limits

These are short synthetic trials, not estimates of live-match unregistration
or ghost-hit rates. Moving-shot phases and observed pings are not identical
between runs. Rockets aimed at moving targets are not led; misses are not
by themselves unregistrations. Long-range relevance and visibility are
forced, and CPU/performance was not measured.

An initial randomly placed long-range lane failed to spawn a target; both
variants were rerun with a fixed lane. An initial two-client run had a
display startup race and was retried with staggered client startup. Earlier
2.5-second firing pilots were replaced by the 6.5-second moving/rocket
trials. These setup and pilot runs are not in the result tables.

Raw data and fixture snapshots are not included in this repository.
