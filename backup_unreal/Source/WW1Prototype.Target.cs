using UnrealBuildTool;
using System.Collections.Generic;

public class WW1PrototypeTarget : TargetRules
{
    public WW1PrototypeTarget(TargetInfo Target) : base(Target)
    {
        Type = TargetType.Game;
        DefaultBuildSettings = BuildSettingsVersion.Latest;
        IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
        ExtraModuleNames.Add("WW1Prototype");
    }
}
