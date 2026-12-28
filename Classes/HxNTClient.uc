class HxNTClient extends ReplicationInfo
    config(User);

struct HxWeaponGroup
{
    var array<HxNTWeaponInfo> Weapons;
};

// BallLauncher's InventoryGroup is 15
const WEAPON_GROUP_COUNT = 16;
const WARMUP_COUNT = 10;
const PING_INTERVAL_VARIANCE = 0.1;
const RTT_TIME_CONSTANT = 10.0;
const DELTA_TIME_ALPHA = 0.008;

var bool bLagCompensation;
var config bool bEnableLagCompensation;
var float LastRejectedHitNotice;
var int RejectedHitNotices;
var private PlayerController PlayerOwner;
var private MutHexedNET MutatorOwner;
var private bool bWaitingForPlayer;
var private float ConfigPingFrequency;
var private int ConfigLagLimit;
var private int ConfigProjectileLimit;

var private HxWeaponGroup Groups[WEAPON_GROUP_COUNT];
var private bool bForceStartFireRPCs;
var private float ForceStartFireThreshold;
var private bool bClientSideCollisions;
var private bool bClientUpdated;
var private bool bReceivedPing;
var private bool bHasPingReference;
var private int Seed;
var private int PingCount;
var private int TickCount;
var private float PendingTimestamp;
var private float ReferenceTimestamp;
var private float PingArrivalTime;
var private float AvgRTT;
var private float RTTAlpha;
var private float ClientAvgDT;
var private float ServerAvgDT;
var private float PingInterval;
var private float LagCompensationLimit;
var private float ProjectileCompensationLimit;

replication
{
    reliable if (Role == ROLE_Authority && bNetInitial)
        Seed, PlayerOwner, ConfigPingFrequency, ConfigLagLimit, ConfigProjectileLimit,
        bForceStartFireRPCs, ForceStartFireThreshold, bClientSideCollisions;

    unreliable if (Role == ROLE_Authority)
        ClientPing;

    reliable if (Role == ROLE_Authority)
        ClientSetAllowMultiHit, ClientRejectedHit;

    unreliable if (Role < ROLE_Authority)
        ServerPing;

    reliable if (Role < ROLE_Authority)
        ServerSetLagCompensation,
        ServerUpdateStats;
}

event PostBeginPlay()
{
    Seed = class'HxRandomGeneratorAlt'.static.Mix(Rand(MaxInt));
}

simulated function InitializeCompensation()
{
    bLagCompensation = default.bEnableLagCompensation && Level.NetMode != NM_ListenServer;
    if (bLagCompensation)
    {
        UpdatePingInterval();
    }
    ServerSetLagCompensation(bLagCompensation);
}

function SetupServer(MutHexedNET Mutator, PlayerController PC)
{
    MutatorOwner = Mutator;
    PlayerOwner = PC;
    ConfigPingFrequency = Mutator.PingFrequency;
    ConfigLagLimit = Mutator.LagCompensationLimit;
    ConfigProjectileLimit = Mutator.ProjectileCompensationLimit;
    bForceStartFireRPCs = Mutator.bForceStartFireRPCs;
    ForceStartFireThreshold = Mutator.ForceStartFireThreshold;
    bClientSideCollisions = Mutator.bClientSideCollisions;
    SetLagCompensationLimit(ConfigLagLimit);
    SetProjectileCompensationLimit(ConfigProjectileLimit);
}

simulated event PostNetReceive()
{
    if (PlayerOwner != None && ConfigPingFrequency > 0)
    {
        SetOwner(PlayerOwner);
        bWaitingForPlayer = true;
        bNetNotify = false;
    }
}

simulated function Tick(float DeltaTime)
{
    local float NewRTT;

    if (bWaitingForPlayer && PlayerOwner.Player != None)
    {
        bWaitingForPlayer = false;
        SetLagCompensationLimit(ConfigLagLimit);
        SetProjectileCompensationLimit(ConfigProjectileLimit);
        InitializeCompensation();
    }
    if (Level.NetMode == NM_Client)
    {
        if (PlayerOwner != None)
        {
            FixWeaponInstigator(PlayerOwner);
        }
        if (bReceivedPing)
        {
            bReceivedPing = false;
            if (TickCount < WARMUP_COUNT)
            {
                ++TickCount;
                ClientAvgDT = ClientAvgDT + (DeltaTime - ClientAvgDT) / TickCount;
            }
            else
            {
                ClientAvgDT = ClientAvgDT + (DeltaTime - ClientAvgDT) * DELTA_TIME_ALPHA;
            }
            NewRTT = FMax(0.0,
                Level.TimeSeconds - PendingTimestamp - (ClientAvgDT + ServerAvgDT) * 0.5);
            if (PingCount < WARMUP_COUNT)
            {
                ++PingCount;
                AvgRTT = AvgRTT + (NewRTT - AvgRTT) / PingCount;
            }
            else
            {
                AvgRTT = AvgRTT + (NewRTT - AvgRTT) * RTTAlpha;
            }
            ServerUpdateStats(AvgRTT, ClientAvgDT);
        }
    }
    else if (Level.NetMode == NM_DedicatedServer && !bClientUpdated)
    {
        ClientSetAllowMultiHit(class'ZoomSuperShockBeamFire'.default.bAllowMultiHit);
        bClientUpdated = true;
    }
}

simulated event Timer()
{
    if (bLagCompensation)
    {
        ServerPing(Level.TimeSeconds);
    }
    else
    {
        SetTimer(0.0, false);
    }
}

function ServerPing(float Timestamp)
{
    ServerAvgDT = MutatorOwner.GetAverageDeltaTime();
    ClientPing(Timestamp, ServerAvgDT, Level.TimeSeconds);
}

simulated function ClientPing(float Timestamp, float NewServerAvgDT, float ServerTimestamp)
{
    if (!(Timestamp >= 0.0 && Timestamp < float(MaxInt)
        && ServerTimestamp >= 0.0 && ServerTimestamp < float(MaxInt)
        && NewServerAvgDT > 0.0 && NewServerAvgDT <= Level.TimeDilation))
    {
        Warn("HexedNET: ignored invalid ping reply");
        return;
    }
    if (bHasPingReference && Timestamp <= PendingTimestamp)
    {
        Warn("HexedNET: ignored out-of-order ping reply");
        return;
    }
    PendingTimestamp = Timestamp;
    ServerAvgDT = NewServerAvgDT;
    ReferenceTimestamp = ServerTimestamp;
    PingArrivalTime = Level.TimeSeconds;
    bReceivedPing = true;
    bHasPingReference = true;
}

function ServerUpdateStats(float NewAvgRTT, float NewClientAvgDT)
{
    if (!(NewAvgRTT >= 0.0 && NewAvgRTT <= 60.0 * Level.TimeDilation
        && NewClientAvgDT > 0.0 && NewClientAvgDT <= 1.0 * Level.TimeDilation))
    {
        Warn("HexedNET: ignored invalid timing statistics: RTT=" $ NewAvgRTT
            $ " frame=" $ NewClientAvgDT);
        return;
    }
    AvgRTT = NewAvgRTT;
    ClientAvgDT = NewClientAvgDT;
}

simulated function UpdatePingInterval()
{
    PingInterval = Level.TimeDilation / ConfigPingFrequency;
    PingInterval = PingInterval + PingInterval * PING_INTERVAL_VARIANCE * (FRand() - 0.5);
    RTTAlpha = FClamp(PingInterval / RTT_TIME_CONSTANT, 0.005, 0.5);
    SetTimer(PingInterval, true);
}

simulated function SetLagCompensationLimit(coerce float Value)
{
    LagCompensationLimit = (Value * Level.TimeDilation) * 0.001;
    ProjectileCompensationLimit = FMin(ProjectileCompensationLimit, LagCompensationLimit);
}

simulated function SetProjectileCompensationLimit(coerce float Value)
{
    ProjectileCompensationLimit = FMin((Value * Level.TimeDilation) * 0.001, LagCompensationLimit);
}

function ServerSetLagCompensation(bool bEnable)
{
    bLagCompensation = bEnable;
}

function NotifyRejectedHit(float Interval)
{
    if (LastRejectedHitNotice > 0.0 && Level.TimeSeconds - LastRejectedHitNotice < Interval)
        return;
    LastRejectedHitNotice = Level.TimeSeconds;
    ClientRejectedHit();
}

simulated function ClientRejectedHit()
{
    ++RejectedHitNotices;
    if (PlayerOwner != None)
        PlayerOwner.ReceiveLocalizedMessage(class'HxNTUnstableConnectionMessage');
}

simulated function ClientSetAllowMultiHit(bool bEnable)
{
    class'HxNet_ZoomSuperShockBeamFire'.default.bServerAllowMultiHit = bEnable;
}

simulated final function float GetAveragePing()
{
    return (FMax(0.0, AvgRTT) / Level.TimeDilation);
}

simulated final function float GetCompensationTime(optional float Adjustment)
{
    return FClamp(FClamp(AvgRTT, 0.0, LagCompensationLimit) + Adjustment,
        0.0, LagCompensationLimit);
}

final function float GetRTTDeviation(float RTT)
{
    // Apply the limit to the adjusted time, not to an offset from an uncapped RTT.
    return FClamp((RTT + FMax(0.0, AvgRTT)) * 0.5, 0.0, LagCompensationLimit)
        - GetCompensationTime();
}

simulated final function float GetReferenceTimestamp()
{
    return ReferenceTimestamp + (Level.TimeSeconds - PingArrivalTime);
}

simulated final function float GetProjectileCompensationTime(bool bEarlyFireEffect,
                                                            optional float Adjustment)
{
    local float CompensationTime;

    if (bEarlyFireEffect)
    {
        CompensationTime = AvgRTT;
    }
    else
    {
        CompensationTime = AvgRTT - ClientAvgDT;
    }
    return FClamp(FClamp(CompensationTime, 0.0, ProjectileCompensationLimit) + Adjustment,
        0.0, ProjectileCompensationLimit);
}

simulated final function float GetProjectileDelay()
{
    return AvgRTT - ClientAvgDT - ProjectileCompensationLimit;
}

simulated final function bool WantsLagCompensation()
{
    return bLagCompensation;
}

simulated final function bool WantsStopFire(float FireInterval)
{
    return bForceStartFireRPCs && FireInterval >= ForceStartFireThreshold;
}

simulated final function bool WantsClientSideCollision()
{
    return bClientSideCollisions;
}

simulated final function HxNTWeaponInfo GetWeaponInfo(class<Weapon> WeaponClass)
{
    local int GroupIndex;
    local int i;

    GroupIndex = WeaponClass.default.InventoryGroup;
    for (i = 0; i < Groups[GroupIndex].Weapons.Length; ++i)
    {
        if (Groups[GroupIndex].Weapons[i].WeaponClass == WeaponClass)
        {
            return Groups[GroupIndex].Weapons[i];
        }
    }
    Groups[GroupIndex].Weapons.Insert(i, 1);
    Groups[GroupIndex].Weapons[i] = HxNTWeaponInfo(
        Level.ObjectPool.AllocateObject(class'HxNTWeaponInfo'));
    Groups[GroupIndex].Weapons[i].WeaponClass = WeaponClass;
    Groups[GroupIndex].Weapons[i].AllocateRandomGenerator(Level);
    return Groups[GroupIndex].Weapons[i];
}

simulated function HxNTWeaponInfo SynchronizeRandomness(class<Weapon> WeaponClass, float Timestamp)
{
    local HxNTWeaponInfo WeaponInfo;

    WeaponInfo = GetWeaponInfo(WeaponClass);
    WeaponInfo.Synchronize(Seed, Timestamp);
    return WeaponInfo;
}

simulated event Destroyed()
{
    local int i;
    local int j;

    for (i = 0; i < WEAPON_GROUP_COUNT; ++i)
    {
        for (j = 0; j < Groups[i].Weapons.Length; ++j)
        {
            if (Groups[i].Weapons[j] != None)
            {
                Groups[i].Weapons[j].DeallocateRandomGenerator(Level);
                Level.ObjectPool.FreeObject(Groups[i].Weapons[j]);
            }
        }
        Groups[i].Weapons.Remove(0, Groups[i].Weapons.Length);
    }
    Super.Destroyed();
}

// TODO: do we really need this?
static function FixWeaponInstigator(PlayerController PC)
{
    // fix annoying bug where sometimes weapon instigator gets set to none
    // due to race condition in replication
    if (PC.Pawn != None && PC.Pawn.Weapon != None && PC.Pawn.Weapon.Instigator != PC.Pawn)
    {
        PC.Pawn.Weapon.Instigator = PC.Pawn;
    }
}

defaultproperties
{
    bEnableLagCompensation=true
    RemoteRole=ROLE_SimulatedProxy
    bOnlyRelevantToOwner=true
    bAlwaysRelevant=false
    bOnlyDirtyReplication=true
    bNetNotify=true
    NetUpdateFrequency=100
    NetPriority=3
}
