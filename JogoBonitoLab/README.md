# JogoBonitoLab

Laboratorio aislado en Godot 4.8 (renderer `gl_compatibility`, táctil, horizontal) para construir un
jugador estilo Jogo Bonito / FC 27 que después se exportará a otro proyecto.

## Estructura
```
project.godot
scenes/LabArena.tscn                escena principal (suelo 30x30, luces nocturnas, balón, cámara)
scenes/lab_camera.gd                cámara orbital de seguimiento + presets de inspección
scenes/materials/*.gdshader         césped/cuadrícula y balón PBR procedurales
player/Player.tscn                  CharacterBody3D + HUD (debug, joystick, TouchControls)
player/player.gd                    inspección, carga de animaciones Neymar (recorte T-Pose), locomoción y física de balón
player/TouchControls.tscn           botones táctiles de regates (5 Neymar + Chutar + Chilena + Traer Balón)
player/virtual_joystick.gd          joystick virtual provisional
player/assets/player.glb            modelo base retargeteado con SkeletonProfileHumanoid
player/assets/player_bonemap.tres   BoneMap del jugador
player/assets/anims/                neymar_skill_01..05.fbx (AnimationLibrary retargeteadas, Hips X/Z bloqueado)
```

## Uso
1. Abre el proyecto en Godot 4.8 (o ejecuta `godot --headless --path . --import` si añades nuevos assets).
2. Ejecuta. El informe (animaciones, skills de Neymar con recorte de T-Pose, huesos y materiales) sale
   en consola y en el panel DEBUG (arriba a la izquierda, con scroll).

## Controles
| Acción | Táctil | Escritorio |
|---|---|---|
| Moverse | joystick (abajo a la izquierda): anillo interior = caminar, medio = trotar, borde = correr | WASD (trotar), +Shift correr, +Ctrl caminar |
| Regates y remates | botones abajo a la derecha (Sombrero, Elástica, Stepover, Regate, Hocus Pocus, Chutar, Chilena) | teclas `1`–`7` |
| Traer balón al frente | botón `R · Traer Balón` | tecla `R` |
| Orbitar la cámara | arrastrar con 1 dedo fuera del HUD | arrastrar con clic izquierdo |
| Zoom | pellizcar | rueda |
| Subir/bajar el foco (pies ↔ cabello) | arrastrar en vertical con 2 dedos | Shift + rueda |
| Presets | botones Cuerpo / Camiseta / Cabello / Pies / Frente ⇄ Espalda | igual |

## Ajustes útiles (Inspector del nodo Player)
- **Integración portátil (`res://player/` 100% autocontenida):**
  - `ball_path` (`NodePath`): apunta al `RigidBody3D` del balón en el juego destino (opcional; si queda vacío busca grupo `"ball"` o hermano `"Ball"`).
  - `camera_path` (`NodePath`): apunta a la `Camera3D` activa (opcional; si queda vacío usa la cámara del Viewport).
  - `enable_builtin_touch_ui` (`bool`): pon `false` al integrar en un proyecto con su propio HUD y controla al jugador por código con `set_external_move_input(Vector2)`, `trigger_skill(StringName)` y `get_available_skills()`.
- `model_yaw_offset_deg`: 180° por defecto (alineado con `-Z` de Godot).
- `anim_idle/walk/jog/run`: fuerza nombres de animación si la autodetección falla.
- `walk_speed / jog_speed / run_speed`, `jog_threshold / run_threshold`.
