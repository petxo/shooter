# Guía para agentes de código

Shooter en primera persona ambientado en 1918: el primer tramo de la misión «La granja de Saint-Martin» (diseño en `docs/prototipo/README.md`). Se desarrolla en **Godot 4.8** con **GDScript**, en `godot/`. La documentación, los comentarios, los nombres y los textos de la interfaz están en español; mantén ese idioma.

`backup_unreal/` es la versión anterior en Unreal 5.8. No la modifiques ni la uses como código vivo; el usuario la eliminará en un futuro.

Lo hace una sola persona con ayuda de IA, sin artistas: prioriza estilo low-poly, piezas reutilizables y pocos assets.

## Comandos

El usuario juega con `jugar.cmd` y abre el editor con `editor.cmd`. En este equipo no existen los comandos `godot` ni `godot_console` (winget no pudo crear los alias): en los ejemplos, `godot_console` es `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_v*_win64_console.exe`. Desde `godot/`:

```bash
# Tras crear scripts con class_name o añadir assets (también en un clon nuevo)
godot_console --headless --path . --import

# Prueba automática, unos 10 s: importa y lanza sus partes a la vez. Ejecutar tras cada cambio.
python ../herramientas/probar.py

# Igual, con ventana: prueba también el ratón y guarda imágenes en capturas/
python ../herramientas/probar.py --capturas
```

La prueba carga primero el nivel como lo hace el juego (`_cargar_como_el_juego`). Un script de prueba no equivale a una partida: si algo falla solo al jugar, arranca el juego real (`godot_console --path .`) sobre una copia con trazas.

Las sensaciones de juego (peso del fusil, ritmo, tensión) solo las puede validar el usuario jugando.

## Arquitectura

- `escenas/nivel.tscn`: escena principal. Bajo `Escenario` (`NavigationRegion3D`) están el terreno y los obstáculos, generados por código con scripts `@tool`: se ven y se mueven en el editor. La malla de navegación la calcula `nivel.gd` en `_ready` con las caras del terreno y las cajas de los obstáculos; si se hace más tarde, sale vacía y nadie se mueve. Las referencias entre nodos se asignan con `@export`; los bandos se buscan por grupo (`aliados`, `enemigos`, `coberturas`).
- `scripts/terreno.gd`: relieve, cráteres y colisión, con semilla fija. `Terreno.suelo(nodo, punto)` da el punto del suelo: no supongas nunca altura 0. Los nodos del grupo `apoyados` se colocan solos sobre él (`altura_base` si su origen no está en los pies). `Terreno` va antes que los obstáculos en el árbol. En el editor, tras mover un cráter, marcar `Regenerar`.
- `scripts/trinchera.gd`: `Path3D` hijo de `Terreno`. Su curva es el eje de la trinchera (tramos en ángulo recto, puntos en múltiplos de 0,5 más 0,25); `Terreno` la excava y ella genera tablas, sacos y entarimado. `rampas` son las salidas; con longitud negativa suben hacia +Z. Con `con_coberturas` crea sitios donde cubrirse en las esquinas. Hay dos: `Trinchera`, donde empieza el jugador fuera del alcance de la ametralladora, y `TrincheraEnemiga`, con dos rampas de entrada y dos de salida por detrás, hacia la batería. Las paredes son terreno: solo se entra y se sale por las rampas (o saltando dentro).
- `scripts/cajon.gd`: cajas y, con `escalon`, el banco de tiro al que se sube andando. Con `con_coberturas`, los soldados esperan al pie del banco y suben a disparar. `scripts/figurante.gd` + `escenas/figurante.tscn`: soldados de ambiente, sin bando ni IA; se encogen con las explosiones y hacen fuego de apoyo solo visual.
- `scripts/crater.gd`: cráter a mano, hijo de `Terreno`. Es cobertura solo agachado; con más de 1 m de profundidad no se ve fuera ni de pie.
- `scripts/obstaculo.gd`: base de `muro_sacos.gd`, `muro_ladrillo.gd`, `tocon.gd` y `alambrada.gd`. Se genera a partir de `tamano` y `semilla`, choca como una caja y crea sus puntos de cobertura. Un tipo nuevo solo concreta `_construir()`. La alambrada está en la capa 5: corta el paso, no las balas ni la vista.
- `scripts/formas.gd`: mallas y materiales compartidos; las copias se dibujan por lotes (`MultiMesh`). `scripts/decorado.gd`: piedras, tablones y tocones lejanos sin colisión.
- `scripts/nivel.gd`: estado del objetivo y reinicio.
- `scripts/bateria.gd` (nodo `Bateria` de `nivel.tscn`): final de la misión. El cañón dispara a lo lejos, sin hacer daño, mientras sus `servidores` están `en_espera`; pasan a defenderlo al caer la trinchera, si el jugador se acerca o si hieren a alguno. Junto al cañón se mantiene F para colocar la carga (`escenas/carga.tscn`, una `Granada` inmóvil con más mecha y radio). La misión se cumple cuando lo destroza y el jugador sigue vivo, aunque queden enemigos.
- `scripts/canon.gd`: pieza de artillería, un `Obstaculo` con la boca hacia +Z y dos modelos. `destrozado` la vuelca y le quita la rueda derecha. Hay dos: `Canon`, el objetivo, y `CanonDestrozado`, de decorado.
- `scripts/punto_control.gd`: guarda la partida (en memoria, no en disco) al caer sus `exigidos` y la repone al reiniciar con Intro; Mayús+Intro empieza de cero. Hay dos, `PuntoControl` y `PuntoTrinchera`; vale el alcanzado de mayor `orden`. Cada nodo marca dónde se reaparece: si se mueven muros o enemigos, comprobar que nadie en pie lo ve. Los datos son `static`: las pruebas los borran en `_cargar()`.
- `scripts/jugador.gd`: movimiento, cámara y disparo por rayo.
- `scripts/fusil.gd` + `escenas/fusil.tscn`: fusil en pantalla. Munición, cerrojo, recarga, apuntado y su animación por código. El origen del nodo es la línea de mira. Sus materiales usan `z_clip_scale` para no atravesar paredes.
- `modelos/berthier/`: modelo del fusil en pantalla (cuerpo y cerrojo). Es ajeno, con licencia CC BY 4.0 (`LICENCIA.md`): hay que citar al autor dentro del juego, y lo hace `CREDITOS` en `hud.gd` (al terminar y al soltar el ratón); no quitarlo mientras se use el modelo. Lo prepara `herramientas/preparar_berthier.py` a partir de la descarga.
- `scripts/manos.gd` + `scripts/mano.gd`: manos del jugador, solo visuales; se crean al jugar, no se ven en el editor. `manos.gd` lleva la secuencia de cada mano (momento, sitio de la muñeca y postura) según `Fusil.estado` y `_progreso`: si cambian los tiempos de `fusil.gd`, hay que ajustarla. `mano.gd` hace la malla; sus posturas son *blend shapes*. La derecha empuña, mueve el cerrojo y mete el peine; la izquierda sujeta la caña y lanza la granada. Al apuntar, nada debe tapar la mira.
- `scripts/tubos.gd`: generador de formas redondeadas que usan el fusil y las manos.
- `modelos/gewehr/`: fusil de los enemigos, también ajeno (CC BY 4.0) y citado en `CREDITOS`. Lo prepara `herramientas/preparar_gewehr.py`; lleva sus propias texturas y material (`gewehr.tres`). Boca y agarres de los fusiles de los soldados, en `Figura.FUSILES`.
- `modelos/mg08/`: ametralladora del nido, ajena (CC BY 4.0) y citada en `CREDITOS`. La prepara `herramientas/preparar_mg08.py`, con color por vértice y el material de los soldados; las patas, la cinta y la caja son nuestras (`PiezasSoldado.ametralladora()`).
- `modelos/granadas/`: granadas ajenas (CC BY 4.0) y citadas en `CREDITOS`: `palanca`, la del jugador (`granada.tscn`), y `palo`, la enemiga (`granada_palo.tscn`, que hereda de la otra). Las prepara `herramientas/preparar_granadas.py`. `Figura` enseña la de palo en la mano mientras arma el brazo.
- `modelos/artilleria/`: cañones ajenos (CC BY 4.0) y citados en `CREDITOS`. Los prepara `herramientas/preparar_artilleria.py`, que separa la rueda derecha y el tubo; las medidas están en `Canon.MEDIDAS`.
- `scripts/pieza_fusil.gd`: lo que no trae el modelo del fusil: alza, peine y cartuchos, generados por código; se ven en el editor. Nada fijo debe asomar por encima de la muesca del alza (y = -0,006) o tapará la mira. El fusil de los soldados es otro, en `piezas_soldado.gd`.
- `scripts/granada.gd` + `escenas/granada.tscn`: cuerpo rígido con mecha; hiere a ambos bandos, no a través del escenario. Se lanza con G (`jugador.lanzar_granada()`), con el fusil en `Estado.APARTADO`. Alcance, cantidad y arco se ajustan en `jugador.gd`; daño, radio y mecha, en la escena. Los soldados descartan las coberturas que `Granada.amenaza()` da por peligrosas y se van a otra. `hud.gd` avisa al jugador con una flecha: de las enemigas, desde que salen de la mano.
- `scripts/arma.gd` + `datos/*.tres`: cada arma es una ficha de datos (`Resource`). Un arma nueva es un `.tres`, no código.
- `scripts/salud.gd`: componente reutilizable. Todo cuerpo con un nodo hijo `Salud` puede recibir daño; emite `herido` y `agotada`.
- `scripts/ametralladora.gd`: dispara al aliado visible más cercano. Quien le dispara retiene su atención 2 s aunque se esconda.
- `scripts/soldado.gd` + `escenas/soldado.tscn`: base común de los soldados. Máquina de estados (sin cobertura, ir a cobertura, cubierto, asomado) con `NavigationAgent3D`; elige rival y cobertura cada 0,25 s. Los bandos heredan la escena y concretan los métodos del final del script:
  - `scripts/companero.gd`: al empezar espera al jugador en `Reunion`, al pie de la rampa; después sigue al jugador y atrae el fuego. No hiere (`punteria = 0`) ni puede morir (`Salud.minima = 1`).
  - `scripts/soldado_enemigo.gd`: defiende un radio alrededor de donde se coloca en `nivel.tscn`, bajo `Soldados`, sin cambiar de altura: quien empieza en una trinchera no sale de ella, salvo que lo mande `Flanqueo`; entonces pasa a defender el sitio al que llega. Con `granadas` > 0 lanza por encima de las paredes al jugador que lleva un rato cerca sin que lo vea; una sola a la vez, con pausa para todo el bando y más mecha que las del jugador. Si cae mientras echa el brazo atrás, no hay granada.
- `scripts/flanqueo.gd` (nodo `Flanqueo` de `nivel.tscn`): si el jugador pasa `segundos_quieto` sin alejarse `radio_quieto`, manda a un enemigo, solo uno a la vez, a un `PuntoCobertura` desde el que se le vea de costado, por un camino que no pase pegado a él, y avisa con un subtítulo. No actúa mientras el jugador siga en su trinchera. Al mover coberturas, comprobar que los escondites habituales siguen teniendo flanco.
- `scripts/figura.gd`: cuerpo visible de soldados, figurantes y tirador, sin esqueleto: coloca piezas rígidas según `movimientos.gd`; el fusil y los brazos que lo sujetan van por código, y el pie que apoya se fija al suelo. Al caer se gira hacia donde cabe tendido (`_hueco_para_caer`). Es solo visual: quien la lleva le escribe `velocidad`, `postura` y `apuntado`, y llama a `disparar()`, `encajar_golpe()` y `caer()`. Colisión, puntería y visión siguen en `soldado.gd` y `ametralladora.gd`; si cambian las alturas de uno, revisar el otro: agachado, el casco debe quedar cerca de 1,1 m (`BAJAR_AGACHADO`). Uniforme, casco y modelo de fusil (`fusil`) se eligen en la escena de cada bando.
- `scripts/movimientos.gd`: movimientos capturados que usa `Figura` (marcha, agachado, golpes, caídas y lanzamiento). No hay esqueleto ni `AnimationPlayer`: `animaciones/soldado.json` guarda las articulaciones por fotograma, ya a nuestra escala, y lo genera `herramientas/extraer_movimientos.py` a partir de las bibliotecas CC0 de Quaternius (`animaciones/LICENCIA.md`).
- `scripts/piezas_soldado.gd`: mallas del cuerpo, cascos y armas, hechas apilando anillos. `_berthier()` es la versión ligera del fusil del jugador, para los franceses, con las medidas de `modelos/berthier`.
- Todo combatiente (soldados, ametralladora, jugador) está en el grupo de su bando, tiene la propiedad `salud` y ofrece `punto_apuntado()`, `posicion_boca()` y `llamar_atencion()`. Un tipo nuevo de combatiente debe cumplirlo.
- `scripts/punto_cobertura.gd`: sitio donde esconderse, válido para ambos bandos. Los crean obstáculos y cráteres. Con `baja`, los soldados se agachan y se levantan para disparar.
- `scripts/vision.gd`: líneas de tiro contra el escenario.
- `scripts/hud.gd`: interfaz dibujada en `_draw`. Los `Control` deben llevar `mouse_filter = 2` o se tragan los clics del juego.
- `scripts/efectos.gd`: funciones estáticas de partículas, luces y trazadoras que se borran solas. Lo que quema usa `_emisivo(color, brillo)` y resplandece porque supera `glow_hdr_threshold` del entorno; el resto de la escena debe quedar por debajo (por eso `Sol` lleva `light_specular` bajo). `scripts/humo.gd` + `escenas/humo.tscn`: humo continuo, solo visual (los enemigos ven a través de él).
- `scripts/ofensiva.gd`: comienzo de la misión en tres fases (bombardeo, silencio, ataque). Da la orden al compañero, a los figurantes y a la artillería, y pone los subtítulos. Se adelanta si el jugador sube la rampa y es corta al reintentar (`ya_vista`). En las pruebas, `_cargar()` se la salta; `_cargar(true)` no.
- `scripts/artilleria.gd`: fogonazos en el horizonte y proyectiles que caen fuera del mapa y sacuden la cámara. No hace daño.
- `scripts/sonidos.gd`: catálogo de `sonidos/*.wav` y su reproducción. Los genera `python herramientas/generar_sonidos.py` (sin dependencias); para usar una grabación, sustituir el `.wav` por otro del mismo nombre y no volver a lanzar el generador.
- `texturas/`: materiales PBR de Poly Haven (CC0; origen en `texturas/LICENCIA.md`): color, normales (formato OpenGL), `arm` (oclusión, rugosidad y metal) y altura del barro. Los sombreadores dividen el color por su media, anotada junto a cada textura, para usar solo el detalle: si se cambia una textura hay que recalcular su media en luz lineal. Al añadir una, importarla comprimida para VRAM, con mipmaps y, si es de normales, marcada como tal.
- `materiales/`: sombreadores que mezclan esas texturas con ruido procedural, solo visuales. `barro.gdshader` (suelo: `humedad` y `charcos` se ajustan en el material `tierra` de `nivel.tscn`) lee del color de vértice datos que escribe `terreno.gd`. `sucio.gdshader` (muros, sacos, madera, piedras) usa el color y la altura sobre el suelo que escribe `Formas.lote`; se ajusta en `sucio.tres`. En `Formas.lote` se elige `Formas.Relieve` (piedra, madera, tela), que decide las texturas y el límite de brillo; la veta sigue el lado más largo de cada pieza. `arma.gdshader` es el del alza y el peine: usa la UV en metros y el desgaste en el color de vértice que escribe `pieza_fusil.gd`. En todos, `fuerza_color` y `fuerza_relieve` regulan cuánto se notan las texturas. `triplanar.gdshaderinc` las proyecta sin UV. `relieve.tres` y `rugosidad.tres` son los mapas procedurales, con el mismo ruido, que siguen usando los soldados. Sin ventana no se compilan: tras tocarlos, probar con `--capturas`.
- `scripts/reflejo.gd` + `materiales/reflejo.gdshaderinc`: reflejo plano de los charcos y del agua de los cráteres (`agua.gdshader`). Es un `SubViewport` con una cámara simétrica a la del jugador; el nodo `Reflejo` de `nivel.tscn` ajusta `resolucion` y `alcance`. Usa las capas de dibujo 17 (trinchera), 18 (solo el jugador: suelo), 19 (solo el espejo: copia del suelo sin reflejos) y 20 (fusil en pantalla: ni se refleja ni lo iluminan los fogonazos); una cámara nueva debe quitar la 19 de su `cull_mask`. Lo que se añada dentro de la trinchera va en su lista `en_trinchera`. También lleva las ondas del agua (`ondulacion`; `Reflejo.salpicar()` abre anillos, 8 a la vez) y su reloj. `Terreno.nivel_agua()` dice si un punto está en el agua: repite la cuenta de `barro.gdshader`, así que hay que cambiar ambas a la vez.
- La niebla, el cielo y el barro están en `nivel.tscn`. La densidad de la niebla debe dejar ver a los enemigos hasta su alcance de tiro (22 m). Son dos sumadas: la normal (`fog_density`) y la volumétrica del entorno, con bancos bajos en el nodo `NieblaBaja` (`niebla_baja.gdshader`). La cámara espejo solo usa la normal, con su propia densidad (`Reflejo.densidad_niebla`).

## Convenciones

- Medidas en metros. **-Z** es el avance hacia el enemigo, +X la derecha, +Y arriba.
- Capas de física: 1 escenario, 2 jugador, 3 enemigos, 4 aliados, 5 límites del mapa (máscaras 1, 2, 4, 8 y 16).
- Las cadencias se cuentan con `delta` en `_physics_process`, no con el reloj del sistema, para que las pruebas puedan ir aceleradas.
- Acciones de entrada en `project.godot`.
- Prefiere composición (nodos y componentes) a jerarquías de clases, y tipado estático en GDScript.
- Los ficheros `.uid` que genera Godot se versionan; `.godot/` no.
