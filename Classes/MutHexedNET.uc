class MutHexedNET extends Mutator
    config(HexedNET);

struct HxNTClassOverride
{
    var class<Weapon> TargetClass;
    var class<Weapon> NETClass;
};

struct HxNTReconTraceOutput
{
    var Vector HitLocation;
    var Vector HitNormal;
    var Vector PastLocation;
    var Actor Hit;
};

const WARMUP_COUNT = 10;
const DELTA_TIME_ALPHA = 0.008;
const MIN_RECON_TIME_STEP = 0.005;
const MAX_RECON_TIME_STEP = 0.015;

var config float PingFrequency;
var config int LagCompensationLimit;
var config int ProjectileCompensationLimit;
var config int MaxCollisionCheckRate;
var config bool bForceStartFireRPCs;
var config float ForceStartFireThreshold;
var config int BASLocationTolerance;
var config float BASAngleTolerance;
var config int BASTemporalTolerance;
var config bool bClientSideCollisions;
var config float CSCSpatialTolerance;
var config int CSCTemporalTolerance;
var config bool bRubberbandingFix;
var config bool bLinkMeshes;
var config bool bLogReconciliation;
var config bool bCylinderRelativeHeadshots;
var config bool bHistoricalHeadshots;
var config bool bNotifyRejectedHits;
var config float RejectedHitNoticeInterval;
var array<string> DisabledWeapons;
var config string DisabledWeaponsList;

var const array<HxNTClassOverride> ClassOverrides;
var private array<HxNTPawnTracker> PawnTrackers;
var private HxNTPawnTracker PCC;
var private array<HxNTProjectileTracker> ProjectileTrackers;
var private float AvgDT;
var private float FwdTimeStep;
var private int TickCount;

static function FillPlayInfo(PlayInfo PI)
{
    Super.FillPlayInfo(PI);
    PI.AddSetting("HexedNET", "PingFrequency", "Ping frequency", 0, 1, "Text", "8;0.5:20.0");
    PI.AddSetting("HexedNET", "LagCompensationLimit", "Lag compensation limit", 0, 2, "Text", "3;50:500");
    PI.AddSetting("HexedNET", "ProjectileCompensationLimit", "Projectile compensation limit", 0, 3, "Text", "3;50:500");
    PI.AddSetting("HexedNET", "MaxCollisionCheckRate", "Maximum collision check rate", 0, 4, "Text", "3;25:200");
    PI.AddSetting("HexedNET", "bForceStartFireRPCs", "Force start fire RPCs", 0, 5, "Check");
    PI.AddSetting("HexedNET", "ForceStartFireThreshold", "Force start fire threshold", 0, 6, "Text", "8;0.0:1.0");
    PI.AddSetting("HexedNET", "BASLocationTolerance", "BAS location tolerance", 0, 7, "Text", "3;0:50");
    PI.AddSetting("HexedNET", "BASAngleTolerance", "BAS angle tolerance", 0, 8, "Text", "8;-1.0:1.0");
    PI.AddSetting("HexedNET", "BASTemporalTolerance", "BAS temporal tolerance", 0, 9, "Text", "3;0:250");
    PI.AddSetting("HexedNET", "bClientSideCollisions", "Client-side collisions", 0, 10, "Check");
    PI.AddSetting("HexedNET", "CSCSpatialTolerance", "CSC spatial tolerance", 0, 11, "Text", "8;0.0:50.0");
    PI.AddSetting("HexedNET", "CSCTemporalTolerance", "CSC temporal tolerance", 0, 12, "Text", "3;0:500");
    PI.AddSetting("HexedNET", "bRubberbandingFix", "Rubberbanding fix", 0, 13, "Check");
    PI.AddSetting("HexedNET", "bLinkMeshes", "Link meshes", 0, 14, "Check");
    PI.AddSetting("HexedNET", "DisabledWeaponsList", "Disabled weapons", 0, 15, "Text", "512");
    PI.AddSetting("HexedNET", "bNotifyRejectedHits", "Notify rejected hits", 0, 16, "Check");
}

static event string GetDescriptionText(string PropName)
{
    switch (PropName)
    {
        case "PingFrequency": return "Ping updates per second.";
        case "LagCompensationLimit": return "Maximum hitscan compensation in milliseconds.";
        case "ProjectileCompensationLimit": return "Maximum projectile compensation in milliseconds.";
        case "MaxCollisionCheckRate": return "Maximum collision checks per second.";
        case "bForceStartFireRPCs": return "Force remote start-fire calls.";
        case "ForceStartFireThreshold": return "Minimum fire interval for forced start-fire RPCs, in seconds.";
        case "BASLocationTolerance": return "Maximum firing location error in Unreal units.";
        case "BASAngleTolerance": return "Minimum firing direction dot product.";
        case "BASTemporalTolerance": return "BAS validation time window in milliseconds.";
        case "bClientSideCollisions": return "Enable client-side collision prediction.";
        case "CSCSpatialTolerance": return "Client-side collision spatial tolerance in Unreal units.";
        case "CSCTemporalTolerance": return "Client-side collision time window in milliseconds.";
        case "bRubberbandingFix": return "Use the rubberbanding fix with the stock player controller.";
        case "bLinkMeshes": return "Link collision meshes.";
        case "DisabledWeaponsList": return "Comma-separated stock weapon class names; restart the server to apply.";
        case "bNotifyRejectedHits": return "Show an unstable connection notice when a player's shot cannot be lag-compensated.";
    }
    return Super.GetDescriptionText(PropName);
}

event PostBeginPlay()
{
    local int i;

    Super.PostBeginPlay();
    if (!bDeleteMe && !bPendingDelete)
    {
        DisabledWeapons.Length = 0;
        Split(DisabledWeaponsList, ",", DisabledWeapons);
        for (i = DisabledWeapons.Length - 1; i >= 0; --i)
        {
            while (Left(DisabledWeapons[i], 1) == " ")
                DisabledWeapons[i] = Mid(DisabledWeapons[i], 1);
            while (Right(DisabledWeapons[i], 1) == " ")
                DisabledWeapons[i] = Left(DisabledWeapons[i], Len(DisabledWeapons[i]) - 1);
            if (DisabledWeapons[i] == "")
                DisabledWeapons.Remove(i, 1);
        }
        ValidateDisabledWeapons();
        ApplyClassOverridesToMutators();
        if (bRubberbandingFix)
        {
            if (Level.Game.PlayerControllerClassName ~= string(class'xPlayer'))
                Level.Game.PlayerControllerClassName = string(class'HxNTPlayer');
            else
                Log("HexedNET: rubberbanding fix skipped for custom player controller "
                    $ Level.Game.PlayerControllerClassName);
        }
    }
}

function ValidateDisabledWeapons()
{
    local int i, j;
    local bool bFound;

    for (i = 0; i < DisabledWeapons.Length; ++i)
    {
        bFound = false;
        for (j = 0; j < ClassOverrides.Length; ++j)
            if (DisabledWeapons[i] ~= string(ClassOverrides[j].TargetClass))
            {
                bFound = true;
                break;
            }
        if (!bFound)
            Warn("HexedNET: unknown disabled weapon " $ DisabledWeapons[i]);
    }
}

function HxNTClient GetClientReplicationInfo(PlayerController PC)
{
    local HxNTClient Client;

    if (PC == None)
        return None;
    foreach DynamicActors(class'HxNTClient', Client)
        if (Client.Owner == PC)
            return Client;
    return None;
}

function bool IsWeaponEnabled(class<Weapon> WeaponClass)
{
    local int i;

    for (i = 0; i < DisabledWeapons.Length; ++i)
        if (DisabledWeapons[i] ~= string(WeaponClass))
            return false;
    return true;
}

function NotifyLogout(Controller Exiting)
{
    local HxNTClient Client;

    Client = GetClientReplicationInfo(PlayerController(Exiting));
    if (Client != None)
        Client.Destroy();
    Super.NotifyLogout(Exiting);
}

function Tick(float DeltaTime)
{
    Super.Tick(DeltaTime);
    if (TickCount < WARMUP_COUNT)
    {
        ++TickCount;
        AvgDT = AvgDT + (DeltaTime - AvgDT) / TickCount;
    }
    else
    {
        AvgDT = AvgDT + (DeltaTime - AvgDT) * DELTA_TIME_ALPHA;
    }
    FwdTimeStep = FMax(1.0 / MaxCollisionCheckRate * Level.TimeDilation, AvgDT);
}

function bool MutatorIsAllowed()
{
    return Super.MutatorIsAllowed() && Level.NetMode != NM_Standalone;
}

function AddMutator(Mutator M)
{
    Super.AddMutator(M);
    if (M.DefaultWeaponName != "")
    {
        ApplyClassOverridesToMutator(M);
    }
}

function DriverEnteredVehicle(Vehicle V, Pawn P)
{
    local HxNTPawnTracker Tracker;

    Tracker = FindPawnTracker(P);
    if (Tracker != None && V != None)
    {
        Tracker.SetTracked(V);
    }
    Super.DriverEnteredVehicle(V, P);
}

function DriverLeftVehicle(Vehicle V, Pawn P)
{
    local HxNTPawnTracker Tracker;

    Tracker = FindPawnTracker(V);
    if (Tracker != None && P != None)
    {
        Tracker.SetTracked(P);
    }
    Super.DriverLeftVehicle(V, P);
}

function bool CheckReplacement(Actor Other, out byte bSuperRelevant)
{
    local HxNTClient Client;

    if (PlayerController(Other) != None && !Other.IsA('MessagingSpectator'))
    {
        Client = GetClientReplicationInfo(PlayerController(Other));
        if (Client == None)
        {
            Client = Spawn(class'HxNTClient', Other);
            if (Client != None)
                Client.SetupServer(Self, PlayerController(Other));
            else
                Warn("HexedNET could not create client replication info for " $ Other);
        }
    }
    else if (xPawn(Other) != None)
    {
        SpawnPawnTracker(xPawn(Other));
    }
    else if (xWeaponBase(Other) != None)
    {
        ApplyClassOverridesToWeaponBase(xWeaponBase(Other));
    }
    else if (WeaponPickup(Other) != None)
    {
        ApplyClassOverridesToWeaponPickup(WeaponPickup(Other));
    }
    else if (WeaponLocker(Other) != None)
    {
        ApplyClassOverridesToWeaponLocker(WeaponLocker(Other));
    }
    return Super.CheckReplacement(Other, bSuperRelevant);
}

function string GetInventoryClassOverride(string InventoryClassName)
{
    local int i;

    InventoryClassName = Super.GetInventoryClassOverride(InventoryClassName);
    for (i = 0; i < ClassOverrides.Length; ++i)
    {
        if (InventoryClassName ~= string(ClassOverrides[i].TargetClass))
        {
            if (ClassOverrides[i].NETClass != None && IsWeaponEnabled(ClassOverrides[i].TargetClass))
            {
                return string(ClassOverrides[i].NETClass);
            }
            break;
        }
    }
    return InventoryClassName;
}

function Rewind(float CompensationTime)
{
    local int i;

    for (i = PawnTrackers.Length - 1; i >= 0; --i)
    {
        if (PawnTrackers[i].Tracked == None)
        {
            PawnTrackers[i].Destroy();
            PawnTrackers.Remove(i, 1);
        }
        else
        {
            PawnTrackers[i].Rewind(CompensationTime);
        }
    }
    for (i = ProjectileTrackers.Length - 1; i >= 0; --i)
    {
        if (ProjectileTrackers[i] == None)
        {
            ProjectileTrackers.Remove(i, 1);
        }
        else
        {
            ProjectileTrackers[i].Rewind(CompensationTime);
        }
    }
}

function UndoRewind()
{
    local int i;

    for (i = PawnTrackers.Length - 1; i >= 0; --i)
    {
        if (PawnTrackers[i].Tracked == None)
        {
            PawnTrackers[i].Destroy();
            PawnTrackers.Remove(i, 1);
        }
        else
        {
            PawnTrackers[i].UndoRewind();
        }
    }
    for (i = ProjectileTrackers.Length - 1; i >= 0; --i)
    {
        if (ProjectileTrackers[i] == None)
        {
            ProjectileTrackers.Remove(i, 1);
        }
        else
        {
            ProjectileTrackers[i].UndoRewind();
        }
    }
}

function SpawnPawnTracker(Pawn P)
{
    local int i;

    i = PawnTrackers.Length;
    PawnTrackers[i] = Spawn(class'HxNTPawnTracker', Self);
    PawnTrackers[i].SetTracked(P);
    PrunePawnTrackers();
}

function HxNTPawnTracker FindPawnTracker(Pawn P)
{
    local int i;

    for (i = 0; i < PawnTrackers.Length; ++i)
    {
        if (P == PawnTrackers[i].Tracked)
        {
            return PawnTrackers[i];
        }
    }
    return None;
}

final function HxNTActorTracker FindTracker(Actor T)
{
    local Pawn P;
    local Projectile Proj;
    local int i;
    local Vector HitLocation;

    if (T != None)
    {
        P = Pawn(T);
        if (P != None)
            return FindPawnTracker(P);
        Proj = Projectile(T);
        if (Proj != None)
        {
            for (i = 0; i < ProjectileTrackers.Length; ++i)
            {
                if (ProjectileTrackers[i].GetTracked(HitLocation) == Proj)
                    return ProjectileTrackers[i];
            }
        }
    }
    return None;
}

function bool IsRewoundHeadShot(Pawn P, Vector HitLocation, Vector Direction)
{
    local HxNTPawnTracker Tracker;
    local int HistoricalResult;

    if (bHistoricalHeadshots || bCylinderRelativeHeadshots)
    {
        Tracker = FindPawnTracker(P);
        if (Tracker != None && bHistoricalHeadshots)
        {
            HistoricalResult = Tracker.HistoricalHeadShot(HitLocation, Direction);
            if (bLogReconciliation)
                Log("HexedNET Headshot: pawn=" $ P $ " historical=" $ (HistoricalResult >= 0)
                    $ " result=" $ HistoricalResult);
            if (HistoricalResult >= 0)
                return HistoricalResult == 1;
        }
        if (Tracker != None && bCylinderRelativeHeadshots)
            Tracker.AdjustHeadshotTrace(HitLocation, Direction);
    }
    return P.IsHeadShot(HitLocation, Direction, 1.0);
}

function PrunePawnTrackers()
{
    local int i;

    for (i = PawnTrackers.Length - 1; i >= 0; --i)
    {
        if (PawnTrackers[i].Tracked == None)
        {
            PawnTrackers[i].Destroy();
            PawnTrackers.Remove(i, 1);
        }
    }
}

function RegisterShockProjectile(HxNet_ShockProjectile P)
{
    local HxNTProjectileTracker Tracker;

    if (P != None)
    {
        Tracker = Spawn(class'HxNTProjectileTracker', Self);
        P.SetTracker(Tracker);
        ProjectileTrackers[ProjectileTrackers.Length] = Tracker;
    }
}

function RemoveProjectileTracker(HxNTProjectileTracker Tracker)
{
    local int i;

    for (i = 0; i < ProjectileTrackers.Length; ++i)
    {
        if (ProjectileTrackers[i] == Tracker)
        {
            ProjectileTrackers.Remove(i, 1);
            break;
        }
    }
}

function Actor RewoundTrace(Weapon Weapon,
                            out Vector HitLocation,
                            out Vector HitNormal,
                            Vector End,
                            Vector Start,
                            optional Vector Extent,
                            optional bool bHitInstigator,
                            optional out Vector PastLocation)
{
    local Actor Hit;
    local Actor Tracked;
    local HxNTActorTracker Tracker;

    foreach TraceActors(class'Actor', Hit, HitLocation, HitNormal, End, Start, Extent)
    {
        Tracker = HxNTActorTracker(Hit);
        if (Tracker != None)
        {
            PastLocation = HitLocation;
            Tracked = Tracker.GetTracked(HitLocation);
            if (Tracked != None && (bHitInstigator || Tracked != Weapon.Instigator))
            {
                Hit = Tracked;
                break;
            }
        }
        else if ((Hit.bBlockActors || Hit.bProjTarget || Hit.bWorldGeometry) && !IsTracked(Hit))
        {
            PastLocation = HitLocation;
            break;
        }
    }
    return Hit;
}

function Actor RewoundTraceMatch(Weapon Weapon,
                                 out Vector HitLocation,
                                 out Vector HitNormal,
                                 Vector End,
                                 Vector Start,
                                 Actor Expected,
                                 optional out Vector PastLocation)
{
    local Actor Hit;
    local Actor Tracked;
    local HxNTActorTracker Tracker;

    foreach TraceActors(class'Actor', Hit, HitLocation, HitNormal, End, Start)
    {
        Tracker = HxNTActorTracker(Hit);
        if (Tracker != None)
        {
            PastLocation = HitLocation;
            Tracked = Tracker.GetTracked(HitLocation);
            if (Tracked != None && Tracked != Weapon.Instigator
                && (Expected == Tracked
                    || !CanBypassHit(Tracker, End, Start, CSCSpatialTolerance)))
            {
                Hit = Tracked;
                break;
            }
        }
        else if ((Hit.bBlockActors || Hit.bProjTarget || Hit.bWorldGeometry) && !IsTracked(Hit))
        {
            PastLocation = HitLocation;
            break;
        }
    }
    return Hit;
}

function Actor ReconTrace(Weapon Weapon,
                          out Vector HitLocation,
                          out Vector HitNormal,
                          Vector End,
                          Vector Start,
                          float CompensationTime,
                          Actor Expected,
                          optional out Vector PastLocation)
{
    local HxNTActorTracker NewerTracker;
    local HxNTActorTracker OlderTracker;
    local HxNTReconTraceOutput Output;
    local Actor Hit;
    local float OlderTime;
    local float NewerTime;
    local float NewerLimit;
    local float OlderLimit;
    local float TimeStep;
    local bool bWantsHit;
    local bool bMatch;
    local bool bSearchNewer;
    local bool bSearchOlder;

    Rewind(CompensationTime);
    Hit = RewoundTraceMatch(Weapon, HitLocation, HitNormal, End, Start, Expected, PastLocation);
    if (Hit != Expected && CSCTemporalTolerance > 0.0)
    {
        if (Expected != None && IsTracked(Expected))
        {
            bWantsHit = true;
            NewerTracker = FindTracker(Expected);
        }
        else if (Hit != None && IsTracked(Hit))
        {
            NewerTracker = FindTracker(Hit);
        }
        if (NewerTracker != None)
        {
            if (Hit != None && !IsTracked(Hit))
            {
                End = HitLocation + Normal(End - Start);
            }
            OlderTracker = NewerTracker;
            OlderLimit = CSCTemporalTolerance * Level.TimeDilation * 0.001;
            TimeStep = FClamp(
                AvgDT * 0.5,
                FMin(MIN_RECON_TIME_STEP * Level.TimeDilation, OlderLimit),
                MAX_RECON_TIME_STEP * Level.TimeDilation);
            NewerLimit = FMax(CompensationTime - OlderLimit, 0.0);
            OlderLimit = FMin(CompensationTime + OlderLimit, GetCompensationLimit());
            OlderTime = CompensationTime;
            NewerTime = CompensationTime;
            bSearchNewer = NewerTime > NewerLimit;
            bSearchOlder = OlderTime < OlderLimit;
            while (bSearchNewer || bSearchOlder)
            {
                if (bSearchNewer)
                {
                    NewerTime = FMax(NewerTime - TimeStep, NewerLimit);
                    bMatch = ReconTraceStep(
                        Weapon, End, Start, NewerTime, Expected, bWantsHit, NewerTracker, Output);
                    bSearchNewer = NewerTime > NewerLimit && NewerTracker != None;
                }
                if (!bMatch && bSearchOlder)
                {
                    OlderTime = FMin(OlderTime + TimeStep, OlderLimit);
                    bMatch = ReconTraceStep(
                        Weapon, End, Start, OlderTime, Expected, bWantsHit, OlderTracker, Output);
                    bSearchOlder = OlderTime < OlderLimit && OlderTracker != None;
                }
                if (bMatch)
                {
                    HitLocation = Output.HitLocation;
                    HitNormal = Output.HitNormal;
                    PastLocation = Output.PastLocation;
                    return Output.Hit;
                }
            }
            Rewind(CompensationTime);
        }
    }
    if (Expected != None && IsTracked(Expected) && Hit != Expected)
        NotifyRejectedHit(Weapon.Instigator);
    if (bLogReconciliation && Expected != None && IsTracked(Expected) && Hit != Expected)
        Log("HexedNET ReconMismatch: shooter=" $ Weapon.Instigator
            $ " shooterID=" $ GetDiagnosticPlayerID(Weapon.Instigator)
            $ " targetID=" $ GetDiagnosticPlayerID(Pawn(Expected))
            $ " shooterPingMs=" $ GetDiagnosticPing(Weapon.Instigator)
            $ " targetPingMs=" $ GetDiagnosticPing(Pawn(Expected))
            $ " expected=" $ Expected $ " actual=" $ Hit
            $ " rewindMs=" $ (CompensationTime * 1000)
            $ " toleranceMs=" $ (CSCTemporalTolerance * Level.TimeDilation)
            $ " targetNow=" $ Expected.Location $ " levelTime=" $ Level.TimeSeconds);
    return Hit;
}

final function bool ReconTraceStep(Weapon W,
                                   Vector End,
                                   Vector Start,
                                   float CompensationTime,
                                   Actor Expected,
                                   bool bWantsHit,
                                   out HxNTActorTracker Tracker,
                                   out HxNTReconTraceOutput Output)
{
    local bool bHit;

    bHit = Tracker.CanHit(
        CompensationTime, Output.HitLocation, Output.HitNormal, End, Start);
    if (bHit == bWantsHit || (!bWantsHit && CanBypassHit(Tracker, End, Start, CSCSpatialTolerance)))
    {
        Rewind(CompensationTime);
        Output.Hit = RewoundTraceMatch(
            W, Output.HitLocation, Output.HitNormal, End, Start, Expected, Output.PastLocation);
        if (Output.Hit == Expected)
        {
            return true;
        }
        if (!bWantsHit)
        {
            if (Output.Hit == None || !IsTracked(Output.Hit))
            {
                return true;
            }
            Tracker = FindTracker(Output.Hit);
        }
    }
    return false;
}

// TODO: handle bSwitchToZeroCollision
function ForwardLinearProjectile(Weapon W, Projectile P, float CompensationTime)
{
    local Vector Extent;
    local Vector Start;
    local Vector HitLocation;
    local Vector HitNormal;
    local Actor Hit;
    local float RemainingTime;
    local float TimeStep;
    local float Counter;

    DisableCollision(P);
    Extent = P.GetCollisionExtent();
    RemainingTime = CompensationTime;
    while (RemainingTime > 0.0)
    {
        TimeStep = FMin(FwdTimeStep, RemainingTime);
        RemainingTime -= TimeStep;
        Counter += TimeStep;
        Start = P.Location;
        P.AutonomousPhysics(TimeStep);
        Rewind(RemainingTime);
        Hit = RewoundTrace(W, HitLocation, HitNormal, P.Location, Start, Extent);
        if (Hit != None)
        {
            P.SetLocation(HitLocation);
            break;
        }
        if (ForwardProjectileTimer(P, TimeStep, Counter))
        {
            Extent = P.GetCollisionExtent();
        }
    }
    UndoRewind();
    if (P != None)
    {
        ForwardProjectileLifeSpan(P, CompensationTime, Counter);
        RestoreCollision(P);
    }
}

function ForwardLinearProjectiles(Weapon W, array<Projectile> Projectiles, float CompensationTime)
{
    local Vector Extent;
    local Vector Start;
    local Vector HitLocation;
    local Vector HitNormal;
    local Actor Hit;
    local float RemainingTime;
    local float TimeStep;
    local array<float> Counters;
    local array<byte> Done;
    local int i;

    Done.Length = Projectiles.Length;
    Counters.Length = Projectiles.Length;
    for (i = 0; i < Projectiles.Length; ++i)
    {
        if (Projectiles[i] != None)
        {
            DisableCollision(Projectiles[i]);
        }
    }
    RemainingTime = CompensationTime;
    while (RemainingTime > 0.0)
    {
        TimeStep = FMin(FwdTimeStep, RemainingTime);
        RemainingTime -= TimeStep;
        for (i = 0; i < Projectiles.Length; ++i)
        {
            if (Done[i] == 1 || Projectiles[i] == None)
            {
                continue;
            }
            Extent = Projectiles[i].GetCollisionExtent();
            Start = Projectiles[i].Location;
            Projectiles[i].AutonomousPhysics(TimeStep);
            Rewind(RemainingTime);
            Hit = RewoundTrace(W, HitLocation, HitNormal, Projectiles[i].Location, Start, Extent);
            if (Hit != None)
            {
                if (Projectiles[i].IsA('RocketProj'))
                {
                    class'HxNet_RocketProj'.static.RemoveFromFlock(RocketProj(Projectiles[i]));
                }
                Projectiles[i].SetLocation(HitLocation);
                Done[i] = 1;
            }
        }
        for (i = 0; i < Projectiles.Length; ++i)
        {
            if (Done[i] == 0)
            {
                ForwardProjectileTimer(Projectiles[i], TimeStep, Counters[i]);
            }
        }
    }
    UndoRewind();
    for (i = 0; i < Projectiles.Length; ++i)
    {
        if (Projectiles[i] != None)
        {
            ForwardProjectileLifeSpan(Projectiles[i], CompensationTime, Counters[i]);
            RestoreCollision(Projectiles[i]);
        }
    }
}

// TODO: find a clean way to fix sliding on walls if hit is right outside the extrapolation range.
// Stupid native code uses the remaining movement delta to calculate a sliding movement instead of
// checking the Velocity vector (which would be zeroed out by HitWall).
function ForwardFallingProjectile(Weapon W,
                                  Projectile P,
                                  float CompensationTime,
                                  optional bool bSticky)
{
    local Vector Extent;
    local Vector Start;
    local Actor Hit;
    local Vector HitLocation;
    local Vector HitNormal;
    local float RemainingTime;
    local float TimeStep;
    local float Counter;

    DisableCollision(P);
    Extent = P.GetCollisionExtent();
    RemainingTime = CompensationTime;
    while (RemainingTime > 0.0)
    {
        TimeStep = FMin(FwdTimeStep, RemainingTime);
        RemainingTime -= TimeStep;
        Start = P.Location;
        P.AutonomousPhysics(TimeStep);
        Rewind(RemainingTime);
        Hit = RewoundTrace(W, HitLocation, HitNormal, P.Location, Start, Extent);
        if (Hit != None && P.bSwitchToZeroCollision
            && SwitchToZeroCollision(W, Hit, Start, HitLocation))
        {
            Extent = Vect(0, 0, 0);
            P.bSwitchToZeroCollision = false;
            P.ZeroCollider = Hit;
            Hit = RewoundTrace(W, HitLocation, HitNormal, P.Location, Start);
        }
        if (Hit != None)
        {
            P.SetLocation(HitLocation);
            break;
        }
        if (ForwardProjectileTimer(P, TimeStep, Counter))
        {
            Extent = P.GetCollisionExtent();
        }
    }
    UndoRewind();
    if (P != None)
    {
        ForwardProjectileLifeSpan(P, CompensationTime, Counter);
        RestoreCollision(P);
        if (P != None && bSticky && Hit != None && !Hit.IsA('Pawn') && !Hit.IsA('Projectile'))
        {
            P.HitWall(HitNormal, Hit);
        }
    }
}

function ForwardBouncingProjectile(Weapon W, Projectile P, float CompensationTime)
{
    local Vector Extent;
    local Vector Start;
    local Vector PreviousVelocity;
    local Actor Hit;
    local Vector HitLocation;
    local Vector HitNormal;
    local float RemainingTime;
    local float TimeStep;
    local float Counter;
    local bool bHitInstigator;

    DisableCollision(P);
    Extent = P.GetCollisionExtent();
    RemainingTime = CompensationTime;
    while (RemainingTime > 0.0)
    {
        TimeStep = FMin(FwdTimeStep, RemainingTime);
        RemainingTime -= TimeStep;
        Start = P.Location;
        PreviousVelocity = P.Velocity;
        P.AutonomousPhysics(TimeStep);
        Rewind(RemainingTime);
        Hit = RewoundTrace(W, HitLocation, HitNormal, P.Location, Start, Extent, bHitInstigator);
        if (Hit != None)
        {
            if (!Hit.IsA('Pawn'))
            {
                UndoRewind();
                P.SetLocation(Start);
                RestoreCollision(P);
                if (P != None)
                {
                    P.Velocity = PreviousVelocity;
                    P.AutonomousPhysics(TimeStep);
                }
                if (P == None || P.bDeleteMe)
                {
                    break;
                }
                DisableCollision(P);
            }
            else
            {
                P.SetLocation(HitLocation);
                break;
            }
            bHitInstigator = true;
        }
        if (ForwardProjectileTimer(P, TimeStep, Counter))
        {
            Extent = P.GetCollisionExtent();
        }
    }
    UndoRewind();
    if (P != None)
    {
        ForwardProjectileLifeSpan(P, CompensationTime, Counter);
        RestoreCollision(P);
    }
}

function ApplyClassOverridesToMutators()
{
    local Mutator M;

    for (M = Level.Game.BaseMutator; M != None; M = M.NextMutator)
    {
        if (M.DefaultWeaponName != "")
        {
            ApplyClassOverridesToMutator(M);
        }
    }
}

function ApplyClassOverridesToMutator(Mutator M)
{
    local int i;

    for (i = 0; i < ClassOverrides.Length; ++i)
    {
        if (M.DefaultWeaponName ~= string(ClassOverrides[i].TargetClass))
        {
            if (ClassOverrides[i].NETClass != None && IsWeaponEnabled(ClassOverrides[i].TargetClass))
            {
                M.DefaultWeaponName = string(ClassOverrides[i].NETClass);
                if (M.DefaultWeapon != None)
                {
                    M.DefaultWeapon = class<Weapon>(
                        DynamicLoadObject(M.DefaultWeaponName, class'Class'));
                }
                if (MutInstaGib(M) != None)
                {
                    MutInstaGib(M).WeaponName = ClassOverrides[i].NETClass.Name;
                    MutInstaGib(M).WeaponString = M.DefaultWeaponName;
                }
            }
            break;
        }
    }
}

function ApplyClassOverridesToWeaponBase(xWeaponBase B)
{
    local int i;

    for (i = 0; i < ClassOverrides.Length; ++i)
    {
        if (B.WeaponType == ClassOverrides[i].TargetClass)
        {
            if (ClassOverrides[i].NETClass != None && IsWeaponEnabled(ClassOverrides[i].TargetClass))
            {
                B.WeaponType = ClassOverrides[i].NETClass;
            }
            break;
        }
    }
}

function ApplyClassOverridesToWeaponPickup(WeaponPickup P)
{
    local int i;

    for (i = 0; i < ClassOverrides.Length; ++i)
    {
        if (P.InventoryType == ClassOverrides[i].TargetClass)
        {
            if (ClassOverrides[i].NETClass != None && IsWeaponEnabled(ClassOverrides[i].TargetClass))
            {
                P.InventoryType = ClassOverrides[i].NETClass;
            }
            break;
        }
    }
}

function ApplyClassOverridesToWeaponLocker(WeaponLocker L)
{
    local int i;
    local int j;

    for (i = 0; i < L.Weapons.Length; ++i)
    {
        for (j = 0; j < ClassOverrides.Length; ++j)
        {
            if (L.Weapons[i].WeaponClass == ClassOverrides[j].TargetClass)
            {
                if (ClassOverrides[j].NETClass != None && IsWeaponEnabled(ClassOverrides[j].TargetClass))
                {
                    L.Weapons[i].WeaponClass = ClassOverrides[j].NETClass;
                }
                break;
            }
        }
    }
}

final function float GetAverageDeltaTime()
{
    return AvgDT;
}

final function float GetCompensationLimit()
{
    return LagCompensationLimit * Level.TimeDilation * 0.001;
}

final function bool WantsStopFire(float FireInterval)
{
    return bForceStartFireRPCs && FireInterval >= ForceStartFireThreshold;
}

final function bool IsReasonableBAS(Pawn Instigator,
                                    Vector BASStart,
                                    Rotator BASAim,
                                    Vector CurrentStart,
                                    Rotator CurrentAim)
{
    local HxNTPawnTracker Tracker;
    local Vector Diff;
    local Vector BASDir;
    local float SpaceToleranceSq;
    local float TimeTolerance;
    local bool bAimOk;

    Diff = BASStart - CurrentStart;
    SpaceToleranceSq = BASLocationTolerance * BASLocationTolerance;
    BASDir = Vector(BASAim);
    bAimOk = BASDir dot Vector(CurrentAim) >= BASAngleTolerance;
    if  (bAimOk && Diff dot Diff <= SpaceToleranceSq)
    {
        return true;
    }
    if (Instigator != None)
    {
        TimeTolerance =
            FMin(BASTemporalTolerance, LagCompensationLimit * 0.5) * Level.TimeDilation * 0.001;
        if (bAimOk && IsReasonableFutureLocation(Instigator, Diff, SpaceToleranceSq, TimeTolerance))
        {
            return true;
        }
        Tracker = FindPawnTracker(Instigator);
        if (Tracker != None)
        {
            return Tracker.IsReasonableBAS(
                Diff + Instigator.Location,
                BASDir,
                SpaceToleranceSq,
                BASAngleTolerance,
                TimeTolerance);
        }
    }
    return false;
}

function NotifyRejectedHit(Pawn Shooter)
{
    local HxNTClient Client;

    if (bNotifyRejectedHits && Shooter != None)
        Client = GetClientReplicationInfo(PlayerController(Shooter.Controller));
    if (Client != None)
        Client.NotifyRejectedHit(RejectedHitNoticeInterval * Level.TimeDilation);
}

function LogBAS(Pawn Shooter, bool bAccepted, Vector StartError, Rotator Aim,
                Rotator CurrentAim, float TimestampAge)
{
    if (bLogReconciliation)
        Log("HexedNET BAS: shooter=" $ Shooter $ " accepted=" $ bAccepted
            $ " shooterID=" $ GetDiagnosticPlayerID(Shooter)
            $ " startError=" $ StartError
            $ " shooterPingMs=" $ GetDiagnosticPing(Shooter)
            $ " aimDot=" $ (Vector(Aim) dot Vector(CurrentAim))
            $ " timestampAgeMs=" $ (TimestampAge * 1000)
            $ " limitMs=" $ (GetCompensationLimit() * 1000)
            $ " levelTime=" $ Level.TimeSeconds);
}

function LogShot(Pawn Shooter, bool bUsedBAS, Vector Start, Rotator Aim, float CompensationTime)
{
    local Vector Dir;
    local Vector Offset;
    local float Along;
    local int i;

    if (!bLogReconciliation)
        return;
    Dir = Vector(Aim);
    Rewind(CompensationTime);
    for (i = 0; i < PawnTrackers.Length; ++i)
    {
        if (PawnTrackers[i].Tracked == None || PawnTrackers[i].Tracked == Shooter)
            continue;
        Offset = PawnTrackers[i].Location - Start;
        Along = Offset dot Dir;
        Offset -= Dir * Along;
        Log("HexedNET Shot: shooter=" $ Shooter
            $ " shooterID=" $ GetDiagnosticPlayerID(Shooter)
            $ " bas=" $ bUsedBAS $ " start=" $ Start $ " shooterNow=" $ Shooter.Location
            $ " aim=" $ Aim $ " rewindMs=" $ (CompensationTime * 1000)
            $ " target=" $ PawnTrackers[i].Tracked
            $ " rewound=" $ PawnTrackers[i].Location
            $ " targetNow=" $ PawnTrackers[i].Tracked.Location
            $ " rayOffset=" $ Offset $ " along=" $ Along
            $ " radius=" $ PawnTrackers[i].CollisionRadius
            $ " height=" $ PawnTrackers[i].CollisionHeight
            $ " levelTime=" $ Level.TimeSeconds);
    }
    UndoRewind();
}

function LogTraceResult(Pawn Shooter, Actor Hit, Vector HitLocation, bool bRecon, Actor ClientHit)
{
    if (bLogReconciliation)
        Log("HexedNET Trace: shooter=" $ Shooter
            $ " shooterID=" $ GetDiagnosticPlayerID(Shooter)
            $ " hit=" $ Hit $ " hitLocation=" $ HitLocation
            $ " recon=" $ bRecon $ " clientHit=" $ ClientHit
            $ " levelTime=" $ Level.TimeSeconds);
}

function int GetDiagnosticPlayerID(Pawn P)
{
    if (P != None && P.PlayerReplicationInfo != None)
        return P.PlayerReplicationInfo.PlayerID;
    return -1;
}

function string GetDiagnosticPing(Pawn P)
{
    local HxNTClient Client;

    if (P != None)
    {
        Client = GetClientReplicationInfo(PlayerController(P.Controller));
        if (Client != None)
            return string(Client.GetAveragePing() * 1000);
    }
    return "unavailable";
}

static final function bool IsReasonableFutureLocation(Pawn Instigator,
                                                      Vector Diff,
                                                      float SpaceToleranceSq,
                                                      float TimeTolerance)
{
    local Vector Delta;
    local Vector Accel;
    local float DeltaSizeSq;

    Accel = Instigator.Acceleration;
    if (Instigator.Physics == PHYS_Falling && Instigator.PhysicsVolume != None)
    {
        Accel += Instigator.PhysicsVolume.Gravity;
    }
    Delta = (Instigator.Velocity * TimeTolerance) + (0.5 * Accel * TimeTolerance * TimeTolerance);
    DeltaSizeSq = Delta dot Delta;
    if (DeltaSizeSq > 0)
    {
        Diff -= Delta * FClamp((Diff dot Delta) / DeltaSizeSq, 0.0, 1.0);
        return Diff dot Diff <= SpaceToleranceSq;
    }
    return false;
}

static final function bool IsTracked(Actor A)
{
    return A.IsA('xPawn') || (A.IsA('Vehicle') && Vehicle(A).Driver != None)
        || A.IsA('HxNet_ShockProjectile');
}

static final function DisableCollision(Actor A)
{
    A.bCollideWorld = false;
    A.SetCollision(false, false);
}

static final function RestoreCollision(Actor A)
{
    if (A != None)
    {
        A.bCollideWorld = A.default.bCollideWorld;
        A.SetCollision(A.default.bCollideActors, A.default.bBlockActors);
    }
}

static final function ForwardProjectileLifeSpan(Projectile P, float CompensationTime, float Counter)
{
    // TODO: This right here is one of the arguments for forwarding only half ping.
    // We subtract half ping from the life-span instead of full ping because the server did a full
    // ping forward + the natural delay of half ping for the projectile to reach the client.
    // So we're effectively forwarding space by full ping and time by half ping.
    CompensationTime = CompensationTime / 2.0;
    if (P.LifeSpan > 0.0)
    {
        P.LifeSpan = FMax(FMin(0.05, P.LifeSpan), P.LifeSpan - CompensationTime);
    }
    if (P.TimerRate > 0.0 && !P.bTimerLoop)
    {
        P.SetTimer(P.TimerRate - Counter, false);
    }
}

static final function bool ForwardProjectileTimer(Projectile P, float TimeStep, out float Counter)
{
    if (P.TimerRate > 0.0)
    {
        Counter += TimeStep;
        if (Counter >= P.TimerRate)
        {
            P.Timer();
            Counter = 0.0;
            if (!P.bTimerLoop || P.TimerRate == 0.0)
            {
                P.SetTimer(0.0, false);
            }
            return true;
        }
    }
    return false;
}

static final function bool SwitchToZeroCollision(Weapon W, Actor Hit, Vector Start, Vector End)
{
    local Actor OtherHit;
    local Vector HitLocation;
    local Vector HitNormal;
    local Vector Range;

    if (Hit.bBlockZeroExtentTraces
        && (Hit.StaticMesh == None
            || (StaticMeshActor(Hit) != None && !StaticMeshActor(Hit).bExactProjectileCollision)))
    {
        return false;
    }
    Range = Normal(Start - End) * 100.0;
    OtherHit = W.Trace(HitLocation, HitNormal, Start + Range, End, true);
    if (OtherHit == None)
    {
        OtherHit = W.Trace(HitLocation, HitNormal, End, Start + Range, true);
    }
    else
    {
        OtherHit = W.Trace(HitLocation, HitNormal, End, HitLocation, true);
    }
    return OtherHit == None;
}

static final function bool CanBypassHit(Actor Hit, Vector End, Vector Start, float Tolerance)
{
    local Vector ActorDir;
    local Vector Dir;
    local float ShrunkRadius;
    local float ShrunkHeight;
    local float ClosestAlpha;
    local float MinAlpha;
    local float MaxAlpha;
    local float BottomAlpha;
    local float TopAlpha;
    local float InvZ;
    local float SizeSq;

    if (!Hit.bUseCylinderCollision || Tolerance <= 0.0)
    {
        return false;
    }
    ShrunkRadius = Hit.CollisionRadius - Tolerance;
    ShrunkHeight = Hit.CollisionHeight - Tolerance;
    if (ShrunkRadius <= 0.0 || ShrunkHeight <= 0.0)
    {
        return true;
    }
    ActorDir = Hit.Location - Start;
    Dir = End - Start;
    MinAlpha = 0.0;
    MaxAlpha = 1.0;
    if (Dir.Z ~= 0.0)
    {
        if (Abs(ActorDir.Z) >= ShrunkHeight)
        {
            return true;
        }
    }
    else
    {
        InvZ = 1.0 / Dir.Z;
        BottomAlpha = (ActorDir.Z - ShrunkHeight) * InvZ;
        TopAlpha = (ActorDir.Z + ShrunkHeight) * InvZ;
        if (BottomAlpha > TopAlpha)
        {
            MinAlpha = FMax(MinAlpha, TopAlpha);
            MaxAlpha = FMin(MaxAlpha, BottomAlpha);
        }
        else
        {
            MinAlpha = FMax(MinAlpha, BottomAlpha);
            MaxAlpha = FMin(MaxAlpha, TopAlpha);
        }
        if (MinAlpha >= MaxAlpha)
        {
            return true;
        }
    }
    SizeSq = Dir.X * Dir.X + Dir.Y * Dir.Y;
    if (!(SizeSq ~= 0.0))
    {
        ClosestAlpha = FClamp(
            (ActorDir.X * Dir.X + ActorDir.Y * Dir.Y) / SizeSq, MinAlpha, MaxAlpha);
        ActorDir.X -= Dir.X * ClosestAlpha;
        ActorDir.Y -= Dir.Y * ClosestAlpha;
    }
    return ActorDir.X * ActorDir.X + ActorDir.Y * ActorDir.Y >= ShrunkRadius * ShrunkRadius;
}

static final function Vector GetClearance(Vector HitNormal,
                                          Vector Direction,
                                          float Clearance,
                                          float Limit)
{
    local float Ratio;

    Ratio = Abs(Direction Dot HitNormal);
    Limit = 1 / Limit;
    if (Ratio < Limit)
    {
        return Direction * Limit;
    }
    return Direction * (Clearance / Ratio);
}

defaultproperties
{
    FriendlyName="HexedNET"
    Description="Provides lag compensation for official weapons."
    bAddToServerPackages=true
    GroupName="NewNet"
    ClassOverrides(0)=(TargetClass=class'AssaultRifle',NETClass=class'HxNet_AssaultRifle')
    ClassOverrides(1)=(TargetClass=class'BioRifle',NETClass=class'HxNet_BioRifle')
    ClassOverrides(2)=(TargetClass=class'ShockRifle',NETClass=class'HxNet_ShockRifle')
    ClassOverrides(3)=(TargetClass=class'LinkGun',NETClass=class'HxNet_LinkGun')
    ClassOverrides(4)=(TargetClass=class'MiniGun',NETClass=class'HxNet_MiniGun')
    ClassOverrides(5)=(TargetClass=class'FlakCannon',NETClass=class'HxNet_FlakCannon')
    ClassOverrides(6)=(TargetClass=class'RocketLauncher',NETClass=class'HxNet_RocketLauncher')
    ClassOverrides(7)=(TargetClass=class'SniperRifle',NETClass=class'HxNet_SniperRifle')
    ClassOverrides(8)=(TargetClass=class'ClassicSniperRifle',NETClass=class'HxNet_ClassicSniperRifle')
    ClassOverrides(9)=(TargetClass=class'SuperShockRifle',NETClass=class'HxNet_SuperShockRifle')
    ClassOverrides(10)=(TargetClass=class'ZoomSuperShockRifle',NETClass=class'HxNet_ZoomSuperShockRifle')
    PingFrequency=2.0
    LagCompensationLimit=300
    ProjectileCompensationLimit=125
    MaxCollisionCheckRate=90
    bForceStartFireRPCs=true
    ForceStartFireThreshold=0.1
    BASLocationTolerance=36.0
    BASAngleTolerance=-0.5
    BASTemporalTolerance=50
    bClientSideCollisions=true
    CSCSpatialTolerance=3.0
    CSCTemporalTolerance=50
    bRubberbandingFix=false
    bLinkMeshes=true
    bCylinderRelativeHeadshots=true
    bHistoricalHeadshots=false
    bNotifyRejectedHits=true
    RejectedHitNoticeInterval=3.0
}
