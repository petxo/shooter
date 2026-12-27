#pragma once

#include "CoreMinimal.h"
#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"

// Colorea una forma básica del motor; sirve para distinguir objetos mientras no haya modelos.
inline void ApplyPrototypeColor(UStaticMeshComponent* Mesh, const FLinearColor& Color)
{
    if (!Mesh)
    {
        return;
    }

    static UMaterialInterface* Base = LoadObject<UMaterialInterface>(nullptr,
        TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
    if (!Base)
    {
        return;
    }

    if (UMaterialInstanceDynamic* Material = Mesh->CreateDynamicMaterialInstance(0, Base))
    {
        Material->SetVectorParameterValue(TEXT("Color"), Color);
    }
}
