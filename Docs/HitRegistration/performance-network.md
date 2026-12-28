# CPU and network results

See [sources](sources.md). These experiments
measured different workloads; values must not be added or treated as a
production capacity forecast.

## Synthetic CPU baseline

GameSpeed 1.1, 16 tracked synthetic pawns, initially 19 history samples each,
500 operations per phase. Tested process pinned to CPU 0; helpers used other
allowed cores, but CPU 0 was not reserved from unrelated host work. UProfile
adds overhead; reported function times are inclusive and overlap.

| Server operation | Mean per call |
| --- | ---: |
| Rewind all tracked pawns | 42.0 us |
| Undo rewind | 8.1 us |
| Rewound trace | 2.73 us |
| Forced-mismatch reconciliation | 333.1 us |
| History binary lookup | 0.53 us |

The forced mismatch intentionally performed six rewinds and five traces per
operation. Three unprofiled runs used 0.03-0.04 s process CPU per roughly
0.5 s rewind phase, 0.03-0.04 s for rewind plus trace, and 0.17-0.18 s for
forced mismatch. Short process-CPU measurements are coarse.

Separate 500-operation client phases: weapon lookup 0.31 us, randomness
synchronization 0.89 us, compensation lookup 0.10 us, and native-trace batch
approximately 0.94 us/operation including loop overhead. Two short
100-operation projectile-matching captures per case gave predicted-first
1.02-1.08 us, oldest-of-eight 1.51-1.59 us, authoritative-first matching
0.87-0.89 us and subsequent add 2.58-3.63 us including actor destruction.
Client startup and software-rendering CPU is not HexedNET CPU.

Repeated server rewinds and collision updates were the leading measured
optimization candidate in this fixture. A possible stale projectile/UID
parallel-array mismatch was a code-review finding, not a reproduced match
failure or measured bottleneck. Front-removal of history entries and repeated
projectile rewinds were candidates, not independently established bottlenecks.

## Experimental shadow diagnostics

| Measurement | Result | Scope |
| --- | --- | --- |
| Original capture on/off | +6.06 us/pawn sample; extrapolated 9.7 ms CPU/s for 16 pawns at 100 samples/s | Synthetic; excludes native animation update. |
| Cold off-axis miss, before/after optimization | 18.71 -> 3.88 us/pawn | Synthetic query; hit 20.71 -> 23.75 us/pawn, capture 5.92 -> 6.12 us/sample. |
| Optimized tracker on/off | 6.61 vs 0.58 us/pawn update | Script-level synthetic microbenchmark. |
| Live ticks, 16 animated pawns on/off | 112.6 vs 97.1 ms CPU/s | No clients or shots; separate test from 100 vs 113 ms CPU/s pilot. |
| Live ticks, 24 animated pawns on/off | 118.9 vs 99.7 ms CPU/s | About 100 ticks/s; 2,700 reported tick intervals per condition, none over 15 ms. Longest on interval 10.47 ms. |
| 24-pawn repeated shot query before/after reuse | approximately 61 -> 55 us/shot | Synthetic, including logging; not match load. |

The 10 ms interval at 100 Hz is a target, not a maximum. Tests did not prove
what caused the 10.47 ms interval and did not profile production conditions.
Shadow diagnostics are disabled by default and do not alter gameplay damage.

## Network and qdisc tests

One complete loopback Freon moving-Shock session at 1.1 and 25 ms delay each
way lasted 38.489 s: client-to-server 80,670 UDP payload bytes / 4,479
datagrams (2.10 kB/s); server-to-client 51,964 bytes / 420 datagrams
(1.35 kB/s). Including 28-byte IPv4/UDP headers gives approximately
56.1 kbit/s combined, excluding link-layer overhead. It includes startup,
movement, fixture traffic and teardown, not isolated HexedNET overhead.

Separate isolated namespaces used a 2 Mbit/s link with competing UDP upload;
two short loaded runs per qdisc. Echo was a **separate flow**, excluded the
game's injected 50 ms RTT, and did not measure game loss or hit registration.

| Queue | Echo p95 | Echo replies |
| --- | ---: | ---: |
| FIFO | 469 ms | 97-98 / 104 |
| fq_codel | 4.9-5.1 ms | 95 / 95 per run |
| CAKE | 4.7-4.8 ms | 95 / 95 per run |

One unloaded fq_codel Shock-firing client used approximately 22.3 kbit/s
upstream and 5.7 kbit/s downstream, including IPv4/UDP headers. This is a
different fixture from the session totals above. Drop counters include
competing traffic. The collected qdisc telemetry also included exploratory and
idle runs, which were not validated replicates.

The inspected production host had `mq` with fq_codel leaves, txqueuelen 64,
four hardware queues and a 1 Gbit/s NIC; no settings changed. For the user's
stated maximum player counts and traffic, outgoing game traffic was estimated
at 16.3 Mbit/s before additional wire overhead. Internet uplink capacity and
peak-match behavior were not measured. Separate physical cores and monitoring
qdisc, socket drops and tick-time percentiles were recommended, not proven to
guarantee isolation.

## Installed UDP driver

In the inspected installation, `TcpNetDriver` uses UDP; each server process
has a gameplay socket shared by its players. `IpDrv.so` requested 128 KiB
receive and send buffers; isolated runtime inspection showed 256 KiB effective
each with Linux accounting. The receive call accepted at most 576 UDP payload
bytes per datagram; larger datagrams were truncated. These are properties of
the inspected binary, not a measurement of every deployed server.

Shared buffers can couple players under bursts, but one socket does not by
itself prove drops or slower updates. Client FPS does not guarantee movement
packet frequency. Check `ss -u -a -n -m -p`, UDP buffer-error counters and
server tick times during real peak load; system-wide counters cannot identify
which player lost packets.
