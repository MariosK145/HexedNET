class HxNTUnstableConnectionMessage extends LocalMessage;

var localized string UnstableConnectionText;

static function string GetString(optional int Switch,
                                 optional PlayerReplicationInfo RelatedPRI_1,
                                 optional PlayerReplicationInfo RelatedPRI_2,
                                 optional Object OptionalObject)
{
    return default.UnstableConnectionText;
}

defaultproperties
{
    UnstableConnectionText="Unstable connection detected"
    bIsSpecial=true
    bIsUnique=true
    bIsConsoleMessage=false
    bFadeMessage=true
    Lifetime=3
    DrawColor=(R=255,G=160,B=0,A=255)
    DrawPivot=DP_LowerRight
    StackMode=SM_None
    PosX=0.98
    PosY=0.82
    FontSize=-1
}
