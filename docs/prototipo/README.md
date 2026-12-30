# Prototipo: La granja de Saint-Martin

## Concepto

Shooter en primera persona, lineal y centrado en una escuadra, ambientado en un sector ficticio del frente occidental en 1918. El objetivo del prototipo es una misión jugable de 15 a 20 minutos que pruebe el ritmo, el combate y la atmósfera antes de ampliar el juego.

El nombre de la granja y los acontecimientos concretos son ficticios. La ambientación histórica se documentará al desarrollar escenarios, uniformes, armas y vehículos.

## Premisa

Tras un bombardeo al amanecer, una sección de infantería recibe la orden de llegar a la granja de Saint-Martin y restablecer el contacto con una unidad que ha dejado de responder. Al entrar, descubre que los supervivientes estaban protegiendo a varios heridos y se habían quedado sin comunicación.

## Recorrido de la misión

| Tiempo aproximado | Secuencia | Juego y propósito |
| --- | --- | --- |
| 0–3 min | Trinchera propia | Presentación de dos compañeros, objetivo y controles básicos; el bombardeo inicia el avance. |
| 3–7 min | Tierra de nadie | Avance entre humo y cráteres. Una ametralladora fija a la escuadra; el jugador busca un flanco mientras sus compañeros la mantienen ocupada. |
| 7–12 min | Trinchera enemiga | Combate a corta distancia con fusil de cerrojo y granadas. Un tramo ofrece dos entradas para dar una pequeña elección táctica. Detrás, una batería: hay que volar el cañón para abrir el camino a la granja. |
| 12–16 min | Camino a la granja | Un tanque aliado apoya el avance y queda inmovilizado. La sección termina el asalto a pie. |
| 16–20 min | Granja de Saint-Martin | Se encuentra a los supervivientes, se transmiten sus coordenadas y se resiste un contraataque breve hasta la llegada del relevo. Plano en [granja.md](granja.md). |

Las duraciones son objetivos de diseño, pendientes de ajustar con pruebas de juego.

## Sistemas que debe validar el prototipo

- Movimiento y disparos que se sientan bien con un fusil de cerrojo.
- Compañeros que indiquen el camino, reaccionen al fuego y contribuyan al combate.
- Enemigos capaces de defender una posición y responder al avance del jugador.
- Secuencias de artillería, humo y tanque al servicio de la misión.
- Objetivos claros, puntos de control y un final reconocible.

## Dirección técnica inicial

- **Motor:** Godot 4.8 (sustituye a la propuesta inicial de Unreal Engine).
- **Lenguaje:** GDScript; armas y enemigos definidos como datos.
- **Estilo:** low-poly sobrio con niebla y humo, asumible por una sola persona.
- **Primer hito:** un tramo jugable de 3 a 5 minutos con movimiento, fusil, un compañero y la posición de ametralladora. Ampliarlo hasta la misión completa después de comprobar que ese tramo funciona.

Conviene confirmar el motor cuando haya un minuto de juego con acabado final.
