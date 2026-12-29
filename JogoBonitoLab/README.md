# JogoBonitoLab

Laboratorio aislado en Godot 4.8 (renderer `gl_compatibility`, táctil, horizontal) para construir un
jugador estilo Jogo Bonito / FC 27 que después se exportará a otro proyecto.

## Estructura
```
project.godot
scenes/LabArena.tscn          escena principal (suelo 30x30, luces nocturnas, balón, cámara)
scenes/lab_camera.gd          cámara orbital de seguimiento + presets de inspección
scenes/materials/*.gdshader   césped/cuadrícula y balón PBR procedurales
player/Player.tscn            CharacterBody3D + HUD (debug, joystick)
player/player.gd              carga e inspección del .glb + locomoción
player/virtual_joystick.gd    joystick virtual provisional
player/assets/player.glb      ← coloca aquí tu modelo
```

## Uso
1. Copia el modelo a `player/assets/player.glb` y abre el proyecto en el editor una vez (o ejecuta
   `godot --headless --path . --import`) para que se importe.
2. Ejecuta. El informe (animaciones, huesos con marcas ◆CABELLO / ◆ROPA, meshes/materiales) sale
   en consola y en el panel DEBUG (arriba a la izquierda, con scroll).
3. Sin `player.glb` aparece un maniquí amarillo y un aviso, así la escena sigue funcionando.

## Controles
| Acción | Táctil | Escritorio |
|---|---|---|
| Moverse | joystick (abajo a la izquierda): anillo interior = caminar, medio = trotar, borde = correr | WASD (trotar), +Shift correr, +Ctrl caminar |
| Orbitar la cámara | arrastrar con 1 dedo fuera del HUD | arrastrar con clic izquierdo |
| Zoom | pellizcar | rueda |
| Subir/bajar el foco (pies ↔ cabello) | arrastrar en vertical con 2 dedos | Shift + rueda |
| Presets | botones Cuerpo / Camiseta / Cabello / Pies / Frente ⇄ Espalda | igual |

## Ajustes útiles (Inspector del nodo Player)
- `model_yaw_offset_deg`: pon 180 si el modelo mira hacia atrás.
- `anim_idle/walk/jog/run`: fuerza nombres de animación si la autodetección falla.
- `walk_speed / jog_speed / run_speed`, `jog_threshold / run_threshold`.
