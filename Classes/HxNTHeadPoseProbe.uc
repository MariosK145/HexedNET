class HxNTHeadPoseProbe extends Pawn;

function bool Capture(Pawn P, out Vector HeadLocation)
{
    local Coords C;
    local name Seq;
    local float Frame, Rate;
    local int Look;

    if (P == None || P.Mesh == None || P.HeadBone == '')
        return false;
    if (Mesh != P.Mesh)
        LinkMesh(P.Mesh);
    if (!SetLocation(P.Location) || !SetRotation(P.Rotation))
        return false;
    SetDrawScale(P.DrawScale);
    SetDrawScale3D(P.DrawScale3D);
    PrePivot = P.PrePivot;
    SpineBone1 = P.SpineBone1;
    SpineBone2 = P.SpineBone2;
    bDoTorsoTwist = P.bDoTorsoTwist;
    SetBoneScale(4, P.HeadScale, 'head');
    if (P.Physics == PHYS_Falling)
        PlayAnim(P.AirAnims[0], 1.0, 0.0);
    else if (P.Physics == PHYS_Walking)
    {
        if (P.bIsCrouched)
            PlayAnim(P.IdleCrouchAnim, 1.0, 0.0);
        else
            PlayAnim(P.IdleWeaponAnim, 1.0, 0.0);
        if (P.bDoTorsoTwist)
        {
            SmoothViewYaw = P.Rotation.Yaw;
            SmoothViewPitch = P.ViewPitch;
            Look = (256 * P.ViewPitch) & 65535;
            if (Look > 32768)
                Look -= 65536;
            SetTwistLook(0, Look);
        }
    }
    else if (P.Physics == PHYS_Swimming)
        PlayAnim(P.SwimAnims[0], 1.0, 0.0);
    else
    {
        P.GetAnimParams(0, Seq, Frame, Rate);
        if (Seq == '')
            return false;
        PlayAnim(Seq, Rate, 0.0);
    }
    SetAnimFrame(0.5);
    C = GetBoneCoords(P.HeadBone);
    HeadLocation = C.Origin + P.HeadHeight * P.HeadScale * C.XAxis;
    return true;
}

defaultproperties
{
    RemoteRole=ROLE_None
    DrawType=DT_Mesh
    Physics=PHYS_None
    bHidden=true
    bCollideActors=false
    bCollideWorld=false
    bBlockActors=false
    bBlockPlayers=false
    bProjTarget=false
    bCanBeDamaged=false
    bDontPossess=true
    Health=0
}
