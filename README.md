# HexedNET

HexedNET started as a fork of [WSUTComp](https://github.com/zenakuten/WSUTComp) to extracts the lag compensation from the rest of features inside UTComp.
Now it became its own implementation of lag compensation, with most of the code base entirely rewritten, although the underlying compensation techniques are the same.
Releases are bundled together with HexedUT (see [HexedUT2k4](https://github.com/hexengraf/HexedUT2k4)), with detailed configuration instructions [here](https://github.com/hexengraf/HexedUT2k4/blob/master/CONFIGURATION.md).

## Investigation reports

See [hit registration and network investigation](Docs/HitRegistration/README.md)
for historical test results and limitations.

## Standalone configuration migration

Rename `LocationErrorTolerance` to `BASLocationTolerance`,
`AngleErrorTolerance` to `BASAngleTolerance`, and `PingSpikeTolerance` to
`CSCTemporalTolerance` in `[HexedNET.MutHexedNET]`. These old names are no
longer read. New settings include `BASTemporalTolerance`, `CSCSpatialTolerance`
and `ForceStartFireThreshold`. Default projectile compensation and collision
check rate are now 125 ms and 90 Hz. Existing explicitly configured values
remain in effect. Restart after changing settings.

The BAS RPC wire format changed; rebuild the server package, dependent
packages and client package together. Do not mix builds.

## Reconciliation diagnostics

Set `bLogReconciliation=True` in `[HexedNET.MutHexedNET]` in the server's
`HexedNET.ini` to log boosted shot validation and unresolved client/server
target mismatches. Logs include shooter/target RTTs where available, timestamp
age, firing-origin error, and rewind/search times. This is an INI-only debug
setting and can produce substantial output; disable it after collecting a
sample. These logs do not measure client mesh smoothing or game-type damage
reduction.

Compensation remains bounded after RTT/fire-delay adjustments, including the
projectile-specific limit. Out-of-order ping replies cannot replace a newer
reference, invalid timing statistics are rejected with warnings, and exact
history lookups update the cached crouch posture before interpolation resumes.

Upstream's forced start-fire implementation delays stopping each eligible fire
mode until its shot executes. When the server postpones a boosted shot until
its fire timer allows it, the wait is added to that shot's rewind instead of
replacing the client's RTT deviation.

`bLogReconciliation` also enables per-shot logs: `HexedNET Shot` records each
tracked pawn's rewound position and ray offset, and `HexedNET Trace` records
what the authoritative trace hit. Lost or reordered packets can delay reliable
fire RPCs beyond the compensation limit or leave a client's view of a target
older than the RTT-based rewind; these logs make such cases visible.

## Unstable connection notice

When the server rejects a player's boosted firing origin/aim, or cannot match
the target that player's client-side collision reported, that player sees
"Unstable connection detected" at the bottom right of the HUD. The notice is
sent to the shooter only, at most once per `RejectedHitNoticeInterval` seconds
(default 3). Disable it with `bNotifyRejectedHits=False` in
`[HexedNET.MutHexedNET]`.

## Headshot history and approximation

Historical headshots are experimental and disabled by default. Set
`bHistoricalHeadshots=True` in `[HexedNET.MutHexedNET]` to enable them on a
dedicated server. For compensated Lightning Gun and Classic Sniper shots,
the tracker samples a separate pawn's estimate of the stock head pose each
server tick and interpolates its head center and radius at the selected
rewind time. It does not sample the real pawn's bones or change its pose
while recording history.

History applies to `xPawn` and its subclasses, including MiAFreon and 3SPN
pawns. Historical classification replaces any subclass `IsHeadShot` override
when history is available; fallback still calls the existing check.
Missing or incompatible samples, absent head meshes and unsupported server
modes also fall back to the existing check. Mesh or head-bone changes are
not interpolated across. With `bLogReconciliation=True`, a
`HexedNET Headshot` line records whether history was used.

The surrogate approximates the dedicated server's stock animation choice;
it does not recover the pose displayed on a client. It adds a hidden,
nonreplicated surrogate pawn per supported tracked pawn and captures every
tracker tick. Cost and accuracy across player models, custom animations,
teleports and full matches are not established; evaluate before enabling it
on a production server.

For compensated Lightning Gun and Classic Sniper shots, the headshot ray is
otherwise scaled between the rewound and current pawn cylinders before the
stock headshot check. Damage and effects always use the original hit
location and direction. This fallback approximates cylinder differences,
especially crouch transitions; it does not rewind the animated head pose.
The tracker records crouch state, not arbitrary changes to collision
dimensions. Vehicles keep their stock checks. Set
`bCylinderRelativeHeadshots=False` in `[HexedNET.MutHexedNET]` to use the
previous translated-ray fallback.
