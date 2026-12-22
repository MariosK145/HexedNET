# Held Shock fire: forced start-fire on versus off

## Result

This small synthetic test shows no clear hit-registration benefit from
either setting. It does not establish that either setting is better in
matches, or that a missing damage event was an unregistered visual hit.
The packaged default remains enabled; no production setting was changed.

| Target | Injected RTT | On hits/shots | Off hits/shots |
|---|---:|---:|---:|
| Moving | 60 ms | 38/40 | 39/40 |
| Moving | 120 ms | 39/40 | 39/40 |
| Stationary | 60 ms | 10/10 | 10/10 |
| Stationary | 120 ms | 10/10 | 10/10 |

## Method

Tested 2026-12-22 using HexedNET source
`8e41c2327c486f6b1df52bb3e396e52024bb8c18` and a packaged
`HexedNET.u` with SHA-256
`7ebdfd4bf850033bcc9e937885ed111533ec75ba17febc694843b7d209375f22`.
The test runner and fixture used fresh isolated homes, an unmodified packaged
binary, a loopback dedicated server, one client, symmetric delay, and no
injected loss or jitter.
Only `bForceStartFireRPCs` was overridden in the server config. All 14
recorded effective settings matched across trials except that boolean:

`PingFrequency LagCompensationLimit ProjectileCompensationLimit MaxCollisionCheckRate
bForceStartFireRPCs ForceStartFireThreshold BASLocationTolerance BASAngleTolerance
BASTemporalTolerance bClientSideCollisions CSCSpatialTolerance CSCTemporalTolerance
bRubberbandingFix bLinkMeshes`
= `2.00 300 125 90 {True|False} 0.10 36 -0.50 50 True 3.00 50 False True`.

The client held Shock primary for 6.5 game-seconds, aiming at the replicated
center of a 25-unit-radius target, 600 units away. Moving targets oscillated
laterally by 80 units at 4 radians/game-second. The shooter was stationary.
The reported ping is the client's average, not the proxy's target RTT.
Three on/off repetitions per RTT ran sequentially. A fourth pair per RTT
added one client log line to confirm `WantsStopFire`: with Shock's 0.70-second
fire interval it returned `True` on and `False` off. Stationary controls ran
once per setting and RTT.

Hits count authoritative damage events. Shots are the difference between
client initial and server final ammo, not an independent count of client
visual shots. Across all trials, 520 periodic client aim samples had ray
offsets of 0.01-0.07 units; those samples were not synchronized to every
shot and cannot prove that the visual shot intersected the rewound server
hitbox. Different movement phases, short runs, and the scripted target
limit comparison. Client predicate checks do not count actual RPCs.

## Individual trials

Each cell is `hits/shots, damage, reported ping ms`. `V` indicates the
additional client-predicate verification pair.

| Target | RTT ms | Trial | On | Off |
|---|---:|---|---|---|
| Moving | 60 | 1 | 9/10, 405, 60.30 | 10/10, 450, 61.18 |
| Moving | 60 | 2 | 9/10, 405, 60.80 | 9/10, 405, 62.75 |
| Moving | 60 | 3 | 10/10, 450, 63.77 | 10/10, 450, 61.61 |
| Moving | 60 | V | 10/10, 450, 65.75 | 10/10, 450, 60.90 |
| Moving | 120 | 1 | 10/10, 450, 124.16 | 10/10, 450, 121.93 |
| Moving | 120 | 2 | 9/10, 405, 121.99 | 10/10, 450, 118.24 |
| Moving | 120 | 3 | 10/10, 450, 121.01 | 10/10, 450, 122.31 |
| Moving | 120 | V | 10/10, 450, 121.72 | 9/10, 405, 123.34 |
| Stationary | 60 | 1 | 10/10, 450, 62.13 | 10/10, 450, 60.90 |
| Stationary | 120 | 1 | 10/10, 450, 120.46 | 10/10, 450, 122.13 |

Raw per-trial results are not included in this repository.

## Follow-up: 20 ms, tuned rates and tolerances

Only the moving-target case was run. Four sequential on/off pairs each held
Shock primary for 6.5 game-seconds, with the same package and target motion
as above. Injected RTT was 20 ms. Separate isolated configurations used
`CSCTemporalTolerance=45` (the current name for `PingSpikeTolerance`) and
`MaxCollisionCheckRate=250`; the recorded HexedNET settings otherwise
matched between on and off.

| Trial | On hits/shots | On ping ms | On ticks/s | On frames/s | Off hits/shots | Off ping ms | Off ticks/s | Off frames/s |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 10/10 | 21.11 | 99.83 | 249.41 | 10/10 | 20.33 | 99.83 | 250.08 |
| 2 | 10/10 | 20.93 | 99.83 | 249.75 | 10/10 | 21.34 | 99.83 | 249.41 |
| 3 | 10/10 | 20.09 | 99.83 | 250.08 | 10/10 | 21.62 | 99.83 | 250.08 |
| 4 | 10/10 | 20.07 | 99.83 | 249.41 | 10/10 | 20.98 | 99.83 | 249.24 |
| **Total** | **40/40** | | | | **40/40** | | | |

Dedicated-server actor tick counts and client `PostRender` callbacks were
measured during firing, using game time divided by `TimeDilation=1.1`.
Logged elapsed time is rounded to 0.01 seconds; rates are estimates, not
network packet rates or displayed-pixel measurements. The client
`WantsStopFire` predicate matched the requested setting in all eight trials.
All 208 periodic client ray samples had offsets of 0.03-0.07 units;
these were not per-shot intersection tests.

`MaxCollisionCheckRate` is a server-side limit for projectile
forward-simulation steps, not a guarantee of 250 client collision checks per
second. Its step also cannot be shorter than the averaged server tick delta.
The settings UI advertises a maximum of 200; the 250 value was supplied
directly through the isolated INI and verified in the server's effective
settings. It is not evidence that projectile behavior was tested here.

An earlier rate-validation pilot used default collision settings (90 and
50), so it is excluded from the table.
These short synthetic trials show no difference between settings at 20 ms;
they do not rule out differences in live matches.

## Follow-up: corrected asymmetric moving-input control

Four sequential on/off pairs exercised the current short-range moving-input
fixture under the earlier asymmetric conditions. Two clients moved diagonally
while each aimed at its own scripted moving target, initially 200 units away
on DM-Rankin. They did not shoot at each other. Each held Shock primary for
roughly 1.5 game-seconds, producing three server-accounted shots per client.
Client 0 had 10 ms uplink and 90 ms downlink; client 1 had 90 ms uplink and
10 ms downlink. Both directions used ordered ±8 ms jitter.

The current packaged binary was used with historical defaults where
available: `bForceStartFireRPCs` on/off, `CSCTemporalTolerance=48`
(formerly `PingSpikeTolerance`), `MaxCollisionCheckRate=120`, and
`ProjectileCompensationLimit=75`. Other recorded settings matched between
conditions; current-version settings include `ForceStartFireThreshold=0.1`.
GameSpeed was 1.0 (`TimeDilation=1.1`). Original test tickrate and FPS were
not retained, so this retry used 100 Hz and 250 FPS targets rather than
claiming to reproduce unknown original rates. Diagnostics were enabled.

Each cell is `hits/shots, measured ping ms, client FPS`; server actor ticks
measured 100.00 Hz in each firing window. Counts use the difference between
client initial and server final ammo; hits are server damage events. FPS
estimates count `PostRender` callbacks, not displayed pixels.

| Trial | Setting | Client 0: 10/90 ms | Client 1: 90/10 ms |
|---:|---|---|---|
| 1 | On | 3/3, 99.93, 249.26 | 3/3, 99.66, 250.00 |
| 1 | Off | 3/3, 101.96, 248.53 | 3/3, 104.35, 248.53 |
| 2 | On | 3/3, 100.51, 245.59 | 3/3, 100.43, 247.06 |
| 2 | Off | 3/3, 99.37, 249.26 | 3/3, 99.15, 244.85 |
| 3 | On | 3/3, 101.15, 245.59 | 3/3, 101.47, 248.53 |
| 3 | Off | 3/3, 103.85, 249.26 | 3/3, 99.58, 250.00 |
| 4 | On | 3/3, 99.85, 249.26 | 3/3, 100.27, 248.53 |
| 4 | Off | 3/3, 103.05, 247.79 | 3/3, 100.48, 249.26 |

Both settings registered 24/24 shots across eight shooter runs. Client
`WantsStopFire(0.7)` matched the requested setting in all runs. The clients
were configured for 320×240 under Xvfb with GPU-backed Mesa Zink, but their
final `SetRes` logs reported 640×480. All observed rates were within 5% of
target. Three earlier software-rendering pilots
registered 6/6 shots each but missed the FPS target, and are excluded from
the table. This small, scripted sample does
not establish live-match equivalence or isolate the two historical fixes.

## Follow-up: original asymmetric movement

The original fixture used sinusoidal strafe and moved its scripted target
without updating target velocity. Four further on/off pairs restored those
behaviors using `--legacy-moving-input`; all other settings, rate targets,
delay profiles and the current packaged binary match the preceding control.
Their final client `SetRes` logs also reported 640×480.
This intentionally inconsistent target is not a realistic player-movement
model. Current netcode and rate instrumentation still differ from the
original investigation, so this is not an exact historical replay.

Each cell is `hits/shots, measured ping ms, client FPS`; server actor ticks
measured 100.00 Hz in each firing window.

| Trial | Setting | Client 0: 10/90 ms | Client 1: 90/10 ms |
|---:|---|---|---|
| 1 | On | 3/3, 99.62, 247.79 | 3/3, 100.49, 242.34 |
| 1 | Off | 3/3, 100.85, 245.26 | 3/3, 103.78, 247.79 |
| 2 | On | 3/3, 102.87, 247.79 | 3/3, 103.50, 246.32 |
| 2 | Off | 3/3, 100.38, 249.26 | 3/3, 102.07, 250.00 |
| 3 | On | 3/3, 103.64, 247.79 | 3/3, 99.23, 239.71 |
| 3 | Off | 3/3, 100.84, 247.79 | 3/3, 98.78, 245.59 |
| 4 | On | 3/3, 101.39, 246.32 | 3/3, 102.68, 248.53 |
| 4 | Off | 3/3, 101.54, 247.79 | 3/3, 99.55, 245.59 |

Both settings registered 24/24 shots; all measured rates met the 5%
tolerance and client stop-fire predicates matched. The result remains a
small synthetic sample.

## Follow-up: 1,200-unit moving fixture

A single moving-player smoke test started with the target 1,200.00 units from
the shooter. All nine shots caused 45 damage each; player and target movement
checks passed. Separation changed during movement. This was not an on/off
comparison.

The test used the packaged HexedNET binary identified above, Shock Rifle,
ONS-Torlan, GameSpeed 1.1, and 2.5 ms delay each way (measured ping 4.83 ms).
Effective CSC tolerance was 50 ms, collision limit 90, projectile limit 125 ms,
and forced start-fire was on. Server tick and client FPS targets were 100 and
250, but were not measured. The client was configured for 320×240 but its
final `SetRes` log reported 640×480. The elevated fixture disables fog and forces target
relevancy, so this does not establish live-match results.

## Follow-up: 1280×720 validation

The moving-player 1,200-unit smoke test was repeated at the new 1280×720
viewport and Xvfb screen, using the same game speed, delay and package as the
preceding test. The client `SetRes` log reported 1280×720 with GPU-backed Zink;
all nine shots hit. Actor ticks measured 100.00 Hz and client `PostRender`
callbacks measured 247.98 FPS against 100/250 targets. These are callback
rates, not displayed-pixel measurements.

Two additional single-client A/B-fixture moving-target smoke tests used a
stationary shooter and a target initially 600 units away, with 20 ms injected
RTT and forced start-fire on. Both client logs reported 1280×720 and each run
registered 10/10 shots. The software-rendered run had no rate targets and
measured 19.80 Hz and 46.71 FPS. The separate Zink run targeted 100/250,
measured 99.83 Hz and 249.58 FPS, and used collision limit 250 and CSC
tolerance 45 ms. These are smoke tests, not an on/off or renderer comparison.

## Follow-up: supplied HexedNET settings

Two moving-player Shock tests used the following profile and verified every
listed effective server setting, including disabled reconciliation logging:

```ini
[HexedNET.MutHexedNET]
PingFrequency=4.0
LagCompensationLimit=200
ProjectileCompensationLimit=75
MaxCollisionCheckRate=250
BASLocationTolerance=36
BASAngleTolerance=-0.5
BASTemporalTolerance=40
bClientSideCollisions=True
CSCSpatialTolerance=3.0
CSCTemporalTolerance=24
bLinkMeshes=True
bRubberbandingFix=False
bLogReconciliation=False
```

The target started 1,200 units away. Forced start-fire was unspecified in the
profile: one run used the enabled package default, the other explicitly
disabled it. Both registered 9/9 shots.

The test used 10 ms delay in each direction (reported ping 20.72 ms),
GameSpeed 1.1 and a 1280×720 Zink viewport. Measured server ticks were
100.00 Hz and client `PostRender` callbacks were 250.00 FPS with forced fire
on. With forced fire off, ping was 20.23 ms and rates were 100.00 Hz and
249.80 FPS. Between runs, the fixture's reconciliation-setting log changed
to a dynamic property lookup for upstream compatibility. Two synthetic runs
cannot establish a live-match hit rate or a reliable on/off difference.

## Follow-up: reordered packets at asymmetric 10/20 ms

Sixteen runs compared forced start-fire on/off with ordered/reordered
packets. Each condition ran four times, with two clients per run. Client 0
used 10 ms uplink and 20 ms downlink; client 1 used 20 ms uplink and 10 ms
downlink. The loopback proxy added independently sampled deterministic
±8 ms jitter to each datagram, either preserving order or allowing reordering.
Nominal RTT was 30 ms; measured client averages ranged from 27.86 to 33.06 ms.

| Packet order | Forced start-fire | Damage hits / server-accounted shots | Out-of-order uplink datagrams | Out-of-order downlink datagrams |
|---|---|---:|---:|---:|
| Ordered | On | 72/72 | 0/14,379 | 0/6,136 |
| Reordered | On | 72/72 | 2,226/15,706 | 2,838/8,543 |
| Ordered | Off | 72/72 | 0/14,428 | 0/6,173 |
| Reordered | Off | 72/72 | 2,221/15,953 | 2,843/8,574 |

Each client caused 405 damage for nine server-accounted shots in every run.
Proxy counts cover the entire connection, including startup; an out-of-order
datagram is one forwarded after a later-received datagram in the same
direction. These counts do not measure Unreal packet loss or prove that
reordering occurred during a firing window. Counts use proxy arrival order,
not decoded Unreal packet sequence numbers.

The test used the packaged binary identified above, the supplied profile,
GameSpeed 1.1, and moving shooters and scripted targets initially 1,200 units
apart. The clients did not shoot at each other. Server actor ticks measured
100.00 Hz and client PostRender rates ranged from 248.59 to 250.00 FPS;
each client reported 1280×720. Hits are authoritative damage divided by 45;
shots use the difference between initial client and final server ammo, not an
independent count of visible client shots. The proxy uses a fixed random seed,
but timing and packet streams vary between runs. This small synthetic sample
does not establish equivalence under live packet loss or human movement.

Raw logs are not included in this repository.

## Follow-up: predicted client firing cadence

An instrumented source build logged locally predicted Shock primary effects.
Each condition below had two successful single-client trials, with nine effects
and eight intervals per trial. Intervals are in game-time milliseconds.

| Network condition | Forced start-fire | Mean interval | Individual interval range |
|---|---|---:|---:|
| Ordered jitter | On | 702.00 | 701.82–703.57 |
| Ordered jitter | Off | 700.09 | 696.99–702.28 |
| Reordered jitter | On | 701.92 | 701.82–702.92 |
| Reordered jitter | Off | 700.43 | 696.99–703.58 |
| Reordered jitter, 5% datagram loss | On | 701.93 | 701.82–703.07 |
| Reordered jitter, 5% datagram loss | Off | 700.12 | 696.99–702.95 |

Stock Shock primary has a 700 ms game-time `FireRate`. The largest observed
individual deviation from that nominal interval was 0.52%; the largest
on/off difference between condition means was 0.28%. Both are below the
requested 1% tolerance. Forced start-fire repeatedly resets the engine's next
fire time when it restarts firing, accounting for an accumulating
frame-quantization difference; without forced restarts, the engine advances
the existing schedule. No production cadence change was made.

Trials used 10 ms uplink, 20 ms downlink, ±8 ms jitter, the supplied profile,
GameSpeed 1.1, a moving shooter and target initially 1,200 units apart, and
1280×720. Server actor ticks measured 100 Hz and client PostRender rates
249.8–250 FPS. The experimental proxy independently dropped 5% of datagrams
in each direction in the loss condition; its counters cover entire connections,
not firing RPCs specifically. All 12 successful trials recorded nine
server-accounted shots and nine damage hits.

One loss/off attempt failed before firing because target/controller setup
failed; its successful retry is included above. Two separate lag-compensation
opt-out attempts fired nine shots but failed the moving-target damage check
(seven hits each) and measured only 229 FPS. They provide exploratory
`ModeDoFire` timings, not a valid same-FPS baseline or predicted-effect
comparison. Forced-off trials are a same-FPS control for forced restarts, not
a direct vanilla-server benchmark. These short Shock-only trials do not
establish cadence under every weapon, mutator, frame rate or network condition.

Raw trial logs and experimental instrumentation are not included here.
