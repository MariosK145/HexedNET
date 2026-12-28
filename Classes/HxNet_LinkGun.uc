class HxNet_LinkGun extends LinkGun
    config(HexedCache)
    DependsOn(HxNTWeapon)
    HideDropDown
    CacheExempt;

var private HxNTClient Client;
var private bool bWarnedPlasmaFireModeMismatch;

replication
{
    reliable if (Role < Role_Authority)
        ServerStartFireBAS;
}

simulated event ClientStartFire(int Mode)
{
    local HxNTWeapon.EHxNTFireType FireType;
    local HxNTWeapon.HxBAS BAS;

    if (!Pawn(Owner).Controller.IsInState('GameEnded')
        && !Pawn(Owner).Controller.IsInState('RoundEnded')
        && StartFire(Mode) && Role < ROLE_Authority)
    {
        if (HxNet_LinkAltFire(FireMode[Mode]) != None)
        {
            FireType = HxNet_LinkAltFire(FireMode[Mode]).PrepareStartFire(BAS);
        }
        else
        {
            FireType = HX_NT_StartFire;
        }
        switch (FireType)
        {
            case HX_NT_StartFire:
                ServerStartFire(Mode);
                break;
            case HX_NT_StartFireBAS:
                ServerStartFireBAS(Mode, BAS);
                break;
            default:
                Warn(Class$":"@FireMode[Mode].Class@"requested an unsupported StartFire RPC!");
                ServerStartFire(Mode);
                break;
        }
    }
}

function ServerStartFireBAS(byte Mode, HxNTWeapon.HxBAS BAS)
{
    local HxNet_LinkAltFire Fire;

    if (Mode >= ArrayCount(FireMode) || FireMode[Mode] == None)
        return;
    Fire = HxNet_LinkAltFire(FireMode[Mode]);
    if (Fire == None)
    {
        if (Mode == 0)
        {
            if (!bWarnedPlasmaFireModeMismatch)
            {
                Warn("HexedNET: Link Gun plasma fire mode mismatch; using server fire mode "
                    $ FireMode[Mode].Class);
                bWarnedPlasmaFireModeMismatch = true;
            }
            ServerStartFire(Mode);
        }
        return;
    }
    ServerStartFire(Mode);
    Fire.ApplyBAS(BAS);
}

simulated function bool WantsLagCompensation()
{
    return class'HxNTWeapon'.static.ValidateClient(Level, Instigator, Client)
        && Client.WantsLagCompensation();
}

simulated function bool StartFire(int Mode)
{
    local float MaxDelay;

    if (Role < ROLE_Authority)
    {
        return class'HxNTWeapon'.static.FixExclusiveModeSwitch(Self, Mode, Super.StartFire(Mode));
    }
    MaxDelay = Level.TimeSeconds - FireMode[Mode].NextFireTime;
    if (Super.StartFire(Mode))
    {
        if (HxNet_LinkAltFire(FireMode[Mode]) != None)
        {
            HxNet_LinkAltFire(FireMode[Mode]).SynchronizeFireTime(MaxDelay);
        }
        return true;
    }
    return false;
}

defaultproperties
{
    FireModeClass(0)=class'HxNet_LinkAltFire'
    FireModeClass(1)=class'HxNet_LinkFire'
}
