# Branches, sources and data provenance

Branch pointers below were observed locally when this report was assembled.
They are not assertions about current remote state, deployed packages or
which binaries were used in every historical run.

| Repository | Local branch or ref | Observed commit | Purpose |
| --- | --- | --- | --- |
| HexedNET | `hit-registration-timing` | `340eafe` | Historical checkout; includes `fa75ca4` rocket-flock and `340eafe` unavailable-fire-state fixes. |
| HexedNET | `optimize-hexednet`, `unstable-connection-notice` | `97f5a43` | Timing fixes plus rejected-hit notice. |
| HexedNET | `shadow-bone-hitreg` | `66f5cc4` | Optional shadow diagnostics; preceding consolidated timing commit `c12500c`. |
| HexedNET | `evaluate-upstream-merge` | `6ba290a` | Upstream protocol, BAS and RPC evaluation; shadow work not included. |
| HexedNET | local `origin/master`, `upstream/master` refs | `04e2ce7`, `e818c93` | Historical comparison points; local refs may have since advanced. |

Important historical commits: HexedNET `82c7a1c` bounds timing, `c2b399a`
crouch snapshots, `619fd6c` diagnostics, `9cb7d0f` forced-fire stop and
`0b997e5` postponed-fire rewind.

## Session sources

1. Shot registration timing inconsistencies:
   pose, geometry, shadow diagnostics and live-play comparison.
2. Lag compensation and performance evaluation:
   input/render, CPU, qdisc and driver findings.
3. UDP socket limitations and performance issues:
   short socket findings; underlying experiments are in source 2.
4. Original and long-range hit registration:
   asymmetric firing, fixture correction and timing branch history.
5. Upstream merge evaluation:
   merge choices and comparative test results.

Session transcripts are not included. Selected 2026-12-22 evidence is
retained in NewFreon's `Research/HexedNET-2026-12-22` directory; other older
data may not be retained.

A separate unretained first 1.1 long-range failure is documented in the later
session summary; only two detailed 1.1 repeat logs were retained.

## Upstream versus fork A/B, 2026-12-21

The [comparison](hexednet-ab-2026-12-21.md) compiled upstream HexedNET
`e818c93` from an isolated archive against HexedSRC from HexedUT2k4 `c12e4ac`,
with only the isolated HexedSRC GUI-font compatibility patch applied. The
fork used HexedNET `8e41c23` and a separately packaged `HexedNET.u`.

The later moving/rocket and concurrent-flock tests used a fixture and one-off
runner that depended on prepared source/game trees and a UDP proxy. Earlier
stationary cases used a predecessor fixture with shorter firing holds.

## Data exports and gaps

- Input timing export: every printed benchmark sample found in retained
  input/render logs, with filename and whether the log
  contains a final pass. An original failed run and its retry are separate
  files; repeated rows in failure output may be duplicated log output.
- Pawn-state export: per-case results from the six retained 24/68/110 ms
  static and moving matrix logs.
- Qdisc export: numeric proxy samples, traffic/probe arrays and qdisc statistics from retained result
  JSONs, including exploratory runs. Embedded server logs were excluded.
- Measurement excerpts: retained benchmark/profile, Gorge and relevant
  test-result markers, grouped by source
  filename and logical session label. This is an extract, not a full transcript
  or a copy of game logs.

These exports are not included here. They preserve available measurements,
not every original process log or temporary server/client state. Some passed
integration runs deleted their temporary logs; certain results therefore
survive only in session summaries. No historical experiment was rerun for
this report.
