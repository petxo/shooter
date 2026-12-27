using UnrealBuildTool;
using System.Collections.Generic;

public class WW1PrototypeEditorTarget : TargetRules
{
    public WW1PrototypeEditorTarget(TargetInfo Target) : base(Target)
    {
        Type = TargetType.Editor;
        DefaultBuildSettings = BuildSettingsVersion.Latest;
        IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
        ExtraModuleNames.Add("WW1Prototype");
    }
}
