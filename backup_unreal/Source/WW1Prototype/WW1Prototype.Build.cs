using UnrealBuildTool;

public class WW1Prototype : ModuleRules
{
    public WW1Prototype(ReadOnlyTargetRules Target) : base(Target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
        PublicDependencyModuleNames.AddRange(new[] { "Core", "CoreUObject", "Engine", "InputCore", "AudioExtensions" });
    }
}
