# Hit registration and timing results

See [sources](sources.md) for session and log provenance. RTT below means
round-trip delay; symmetric RTT is split equally between directions. Unless
otherwise noted, targets and aim were scripted, clients ran under Xvfb, and
results are not production player measurements.

## Input to predicted effect and PostRender

Original 3SPN bridge, 100 Hz server, approximately 250 FPS client, ten shots
per case. Means below are milliseconds from UnrealScript input handling to
entry into predicted firing code / first subsequent PostRender, respectively.
They do not measure physical click latency, server confirmation or displayed
pixels. Clock quantization was about 4 ms; zero does not mean instantaneous.

| GameSpeed | RTT ms | Shock fire / render | Flak fire / render | Rocket fire / render |
| ---: | ---: | ---: | ---: | ---: |
| 1.0 | 25 | 0.4 / 1.2 | 0 / 0.4 | 0 / 1.2 |
| 1.0 | 50 | 0 / 0.8 | 0 / 0 | 0.4 / 0.8 |
| 1.0 | 100 | 0 / 0 | 23.6 / 24 | 24 / 25.2 |
| 1.1 | 25 | 0 / 0 | 0.4 / 1.2 | 0 / 1.2 |
| 1.1 | 50 | 0 / 0 | 0 / 1.2 | 0 / 1.2 |
| 1.1 | 100 | 0 / 0.4 | 30.8 / 31.2 | 28.4 / 29.6 |

All 18 cases eventually passed; four initially encountered intermittent
weapon-initialization warnings and passed on retry. The projectile difference
at 100 ms is observed in this small sample, not a proven GameSpeed effect.
The timing sample export included pilots, original failures, retries and raw
printed samples; repeated sample numbers in failed logs can be duplicated
output rather than independent shots. The export is not included here.

At GameSpeed 1.1, Goose and Remedy, Shock and Lightning each ran at 0, 5 and
25 ms RTT. Twelve input/effect cases eventually passed; measured effect means
were 0-0.8 ms within the same coarse clock resolution. The server recorded ten
shots per case in its statistics, but that test did **not** check damage.
Zero-delay cases were historical measurements, not later positive-ping tests.

## Damage and firing

| Scenario | Observed result and qualification |
| --- | --- |
| Moving shooter and target, 200 units, Goose/Remedy, 5/25 ms RTT, 1.1 | 28/28 shots caused expected damage: 12 Shock, 16 Lightning; one case passed on retry. |
| Freon pose matrix, 200 units, 1.1, 24/68/110 ms RTT | At each RTT, 20 static-position hit/miss cases plus two moving-input cases passed: both weapons, standing, crouching, running, jumping and dodging poses. |
| Earlier broad short-range matrix | 103/104 initial cases passed; an Assault Rifle timeout passed separately. Test setup and branch differ from later pose matrix. |
| Two-client asymmetric Shock, 10/90 ms uplink and 90/10 ms downlink, ±8 ms ordered jitter | Before firing fixes, repeated tests produced 45-90 instead of 135 damage for three shots. After fixes, 13/13 runs passed; eight instrumented runs reported 48/48 server traces hitting and no rejected BAS. |
| Reordering enabled | Misses remained when late packets were dropped or shot data arrived beyond compensation; reordering is not equivalent to ordered jitter. Actual production packet loss or its role was not established. |
| Other weapons | Link, Rocket, Flak, Bio and Assault primary/alternate firing passed in that historical suite; Link and Flak alternate fire also passed under asymmetric delay. Lightning alternate fire is zoom, so an ammo-consumption assertion is invalid. |
| Timing regression | Synthetic invalid/out-of-order RTT, compensation bounds and standing/crouched history at level times 0 and 65,536 s passed in the historical fixture. This does not simulate hours of live operation. |

Pose fixtures use a scripted, non-gravitating xPawn; running, jumping and
dodging are looping animations, not player-controlled movement or transitions.
Moving-input cases add scripted shooter axes and target movement. Expected
misses aim above the collision cylinder; they are not mesh or headshot tests.

The firing investigation observed stale-aim automatic server refire after a
delayed stop, and insufficient rewind for a postponed BAS shot. The timing
branch adds server-side forced stop and includes the server wait in rewind.
Those are demonstrated fixture mechanisms, not proof that all production
misses have the same cause.

## BAS receive-time adjustment, 2026-12-22

An isolated source build of HexedNET `8e41c23` instrumented BAS receipt,
fire synchronization and the fire effect. In a moving Shock fixture, a
test-only change forced the server's first primary start 120 ms into the
future; the resulting cadence delay persisted for later shots. The
counterfactual build differed only in replacing the wait adjustment with
the upstream-style cadence adjustment. No production source, package or
configuration was changed.

| Network / collision | Wait adjustment | Damage hits / server-accounted shots |
|---|---|---:|
| 10/10 ms, CSC on | Enabled | 36/36 |
| 10/10 ms, CSC on | Disabled | 13/36 |
| 10/10 ms, CSC off | Enabled | 27/27 |
| 10/10 ms, CSC off | Disabled | 10/36 |
| 10/20 ms, ±8 ms jitter with reordering, CSC on | Enabled | 36/36 |
| 10/20 ms, ±8 ms jitter with reordering, CSC on | Disabled | 14/36 |

Each run used one moving shooter and a scripted moving target initially
1,200 units away, with nine server-accounted Shock shots. Each group used
four runs except CSC-off enabled, which used three; two further CSC-off
attempts failed target/shooter placement before firing and are excluded.
Without the forced delay, one enabled run and four disabled runs all hit
9/9. Hits are authoritative damage divided by 45; shots use initial client
and final server ammunition, not independent visible-shot counts.

With the forced delay, logs confirm `ApplyBAS` precedes the later delayed
`SynchronizeFireTime`: the enabled build added the measured wait and used
the result at the fire effect. In the 10/10 ms CSC-on group, measured waits
were 100–121 ms and enabled compensation was 133–145 ms, versus 20–30 ms
when disabled. In no-delay controls, synchronization occurred before BAS
receipt, so this wait branch did not run. These figures are real-time
equivalents; Unreal logs game time at `TimeDilation=1.21`.

The reordered group used 10 ms uplink and 20 ms downlink, not two opposing
clients. Across whole connections the enabled proxy forwarded
1,109/7,880 uplink and 1,312/3,430 downlink datagrams out of arrival order;
the disabled proxy recorded 1,027/7,653 and 1,183/3,252 respectively.
These counts include startup and do not measure Unreal packet loss or prove
reordering during firing.

Both groups used the [supplied profile](forced-start-fire-2026-12-22.md#follow-up-supplied-hexednet-settings),
except the explicit CSC-off diagnostic. Forced start-fire was on, GameSpeed
1.1, the server measured 100 Hz, and client PostRender measured at least
249.60 FPS at 1280×720. The deliberate delay and small scripted sample show
the adjustment helps this fixture, not how often it helps real matches or
whether it always improves accuracy.

An analogous isolated Rocket Launcher primary test confirmed projectile
forwarding uses the wait adjustment: two measured runs per setting each
fired two rockets. Enabled forwarding reached the configured 75 ms cap;
disabled forwarding was approximately 16–25 ms. Server ticks measured
100 Hz and client PostRender 243.55–245.16 FPS. Two additional runs per
setting also passed firing checks but did not measure rates. This was not a
projectile hit or damage comparison.

Source snapshots and trial logs are not included here. Targeted logging was
used rather than unrestricted UTrace.

## Upstream versus fork A/B, 2026-12-21

The [complete comparison](hexednet-ab-2026-12-21.md) used the same common
HexedNET defaults and 10, 30, 60 and 120 ms symmetric injected RTT. Each
variant registered 16/16 stationary near-hits, 0/16 near-misses and 16/16
stationary long-range Shock shots. Moving-target Shock registered 39/40
upstream and 38/40 on the fork; different motion phases and small samples do
not support a causal ranking.

Single rockets against stationary targets caused damage in 32/32 shots per
variant; shots deliberately outside splash range caused 0/32 damage events
per variant. Rockets aimed directly at moving targets without leading caused
4/32 upstream and 5/32 fork damage events. Projectile travel and the lack of
leading make these misses unsuitable as unregistration estimates.

For four simultaneous two-launcher trials per variant, both upstream
observers saw mixed-owner client-side rocket flocks at every RTT: 8/8
observers, with 20 client array-access warnings. Fork observers saw no mixed
flocks or such warnings (0/8). Both clients observed rockets from both
launchers. This reproduces the upstream flock-index collision in that
controlled fixture; it does not establish a production miss rate.

## Long range and GameSpeed

Shock and Lightning stock trace range was 17,000 units; test environments
disabled distance fog and forced target relevancy. Lane-placement failures
and map-load failures are setup failures, not misses.

- A historical moving Lightning run at 16,900 units recorded 1/4 hits for one
  client. Investigation found the scripted target moved sinusoidally while
  reporting zero velocity, creating client-prediction mismatch. Replicating
  matching velocity made that LG case, moving Shock at 16,000 and short-range
  controls pass in that run. Production failure was not reproduced.
- On the upstream-merge evaluation branch, moving long-range asymmetric
  jitter missed shots; the unchanged timing baseline also missed. This does
  not isolate a merge regression.
- A later moving-Shock comparison at 16,000 units failed 3/3 runs at 1.1 and
  2/2 at 1.0, according to the session record; two detailed retained logs
  exist for each speed. These are small, separate runs with scripted targets,
  not a comparative estimate of miss probability.
- An earlier 1.1 timing/compensation check passed. A later current-runner
  live-limit check reported 0.27/0.07 seconds instead of configured
  0.30/0.075, and reproduced against the unchanged committed baseline.
  That assertion remains unresolved; do not combine it with the earlier
  pass or assume its cause.

GameSpeed 1.0 and 1.1 correspond to TimeDilation 1.10 and 1.21 in these
fixtures. RTT smoothing changes with dilation; the code difference alone does
not prove a cause of missed hits.

## Render, collision and shadow observations

Gorge's default collision cylinder is radius 25, standing half-height 44,
crouching half-height 29 Unreal units. An uncentered Shock trace starts 8
units sideways and 24 forward; Lightning starts at the eye. Beam thickness
and animated mesh are not the collision ray or cylinder.

An idealized moving-target model predicted maximum client-view/server-position
gaps of 9.29, 26.21 and 42.09 units at 24, 68 and 110 ms RTT. It assumed
one-way delayed views and ideal rewind; it did not measure native rendering.
For Gorge, 12 bone origins sampled at 16 phases per pose extended outside
the cylinder by up to 4.19 units below when standing, 4.18 below crouching,
19.66 sideways running, 8.59 sideways jumping and 13.77 sideways dodging.
These are bone origins, not rendered mesh surfaces.

Experimental shadow tests covered geometry, history, missing data, blockers,
BSP, nearest targets, and two real clients plus 20 scripted moving pawns.
One live-session log summarized 152 comparisons: 36 actual-pawn/shadow-none,
4 actual-world-or-other/shadow-pawn, 40 pawn in both, and 2 incomplete
histories overall. Remaining comparisons were world/other versus no shadow
pawn. Logs cannot prove that the two pawn identities matched. Uncalibrated
capsules are not ground truth and did not change damage.

## Later warning regressions

The reported Link Gun `FireMode` warning was reproduced using a synthetic
late mutator override; the production trigger was not established. Tests
also covered rocket salvo/flock isolation and missing third-person attachment
handling. See [branches](sources.md) for the corresponding local commits.
