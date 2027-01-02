# Pruebas en Windows 11 ARM64 con Parallels, 1 de enero de 2027

Sigue la lista de [pruebas-windows-parallels.md](pruebas-windows-parallels.md). Se probaron los instaladores publicados `windows-arm64` de 0.1.15, 0.1.16 y 0.1.17, con las sumas SHA-256 iguales a las de la publicación, y los scripts del commit `fd45c79`.

**No está completa: la prueba automática se cortó y la lista manual no se hizo.**

## 1. Resumen

| Parte | Estado |
| --- | --- |
| Abrir BloodyTerm con el video de Parallels | **Falló** en las tres versiones. Ver la falla 1 |
| A. Velocidad | Hecha, dibujando con el procesador. Con la placa de video no se pudo |
| B. Prueba automática (sección 8) | **No terminada**, por el entorno. Hay que repetirla |
| Doble clic en la barra de título, Windows | Pasó en 0.1.17 |
| Doble clic en la barra de título, macOS | No existía; se agregó y pasó. Ver la sección 5 |
| C. Lista manual (secciones 1 a 7) | **No probado** |
| D. Lo que nunca se probó en Windows | **No probado** |

Como BloodyTerm no abre en esta máquina virtual, todo lo que sí se probó en Windows fue con `BLOOD_UI_FORCE_WARP=1`, que dibuja con el procesador.

## 2. Velocidad

`scripts/bench.ps1`, desde PowerShell 7.7.1 como administrador, en la sesión gráfica y con Python 3.13.9.

Máquina virtual: 4 procesadores (Apple M4 Pro), 8 GB de memoria, Windows 11 Pro 10.0.26200 ARM64, pantalla de 2560×1372 a 100 %. Windows ve "Parallels Display Adapter (WDDM)" 20.18.2641.57516, pero **no se usó**: dibujó el procesador.

Cinco rondas limpias por versión: mediana (mínimo – máximo).

| Medida | 0.1.15 | 0.1.16 | 0.1.17 | ¿Se puede concluir? |
| --- | --- | --- | --- | --- |
| ascii (s) | 0,585 (0,503 – 0,863) | 0,526 (0,372 – 1,003) | 0,239 (0,204 – 0,287) | **Sí**: 0.1.17 más rápida |
| color (s) | 0,823 (0,625 – 1,171) | 0,624 (0,583 – 1,431) | 0,444 (0,333 – 0,880) | No: los rangos se pisan |
| unicode (s) | 0,937 (0,781 – 1,220) | 0,833 (0,704 – 1,456) | 0,441 (0,409 – 0,879) | No: los rangos se pisan |
| latencia, mediana (ms) | 68,2 (48,8 – 82,1) | 49,5 (44,8 – 67,7) | 44,2 (38,2 – 49,4) | No: los rangos se pisan |
| CPU titilando (%) | 197 (144 – 220) | 143 (129 – 218) | 112 (108 – 160) | No: los rangos se pisan |
| CPU a los 15 s (%) | 194 (145 – 241) | 1,2 (0,8 – 1,6) | 0,3 (0,0 – 0,3) | **Sí**: 0.1.15 nunca descansa; 0.1.17, la menor |
| memoria (MB) | 131 (123 – 142) | 138 (130 – 150) | 141 (140 – 146) | No: los rangos se pisan |

100 % es un procesador entero. El consumo mientras titila es alto en las tres porque dibuja el procesador; no representa a una PC con placa de video.

La 0.1.16 perdió 1 aviso de 60 en una ronda (más de 5 s sin responder). La 0.1.15 y la 0.1.17, ninguno.

Se hicieron seis rondas. La primera se descartó en las tres versiones y se reemplazó por la extra: en la 0.1.16 el script escribió el comando dos veces y midió encima de la segunda corrida, mientras se consultaba la máquina virtual.

## 3. Prueba automática: no terminada

`scripts/setup-test.ps1` con el instalador 0.1.17. Llegó a instalar, comprobar los archivos, agregar el servidor OpenSSH de Windows y entrar en él con clave. Se cortó en la línea 57, "Could not save the password of the trial", **antes de abrir BloodyTerm**, así que no dejó capturas.

No es una falla de BloodyTerm. Se corrió desde una tarea programada con permisos altos, y ahí Windows rechaza guardar credenciales permanentes (`CredWriteW`, error 1312). Con el usuario normal la misma operación funciona. Hay que repetirla desde un PowerShell 7 abierto a mano como administrador, volviendo antes a la instantánea.

## 4. Fallas

### Falla 1. BloodyTerm no abre con el controlador de video de Parallels

- **Pasos:** instalar 0.1.15, 0.1.16 o 0.1.17 y abrirla. Las tres se probaron como administrador; sin esos permisos, solo la 0.1.17, con el mismo resultado.
- **Se esperaba:** la ventana con una terminal.
- **Pasó:** se cierra en unos 0,1 s con código 1, sin ventana ni mensaje. Por la salida de errores repite 16 veces `ui d3d12: CreateGraphicsPipelineState failed (0x80004005)`.
- **Causa probable:** el controlador acepta crear el dispositivo Direct3D 12 (nivel 11_1) pero rechaza los shaders. La biblioteca `ui` de Blood 0.0.27 solo pasa a dibujar con el procesador si falla el dispositivo, no si fallan los shaders (`pkg/ui/win/d3d12_win.c`, `shared_create_new`).
- **Alternativa:** con `BLOOD_UI_FORCE_WARP=1` abre y funciona.
- **Después:** desde la 0.1.18, si la placa falla dibuja el procesador sin pedirlo. Falta confirmarlo en esta máquina virtual.
- **Captura:** no hay, porque no llega a mostrar nada.

## 5. Doble clic en la barra de título

**Windows, 0.1.17 publicada.** Con clics simulados: en la parte libre agranda, otro doble clic restaura, y sobre una pestaña o la terminal no hace nada. Lo resuelve el sistema.

**macOS, cambio nuevo.** No hacía nada, porque la vista ocupa también la barra y macOS no lo atendía. Con clics simulados dentro de la app compilada:

| Caso | Resultado |
| --- | --- |
| Un solo clic en la parte libre | No cambia |
| Doble clic en la parte libre, y otra vez | Agranda y restaura |
| Doble clic en una pestaña o en la terminal | No cambia |
| Primer clic en una pestaña y el segundo en la parte libre | No cambia |
| Interfaz a 130 %, en la parte libre y en una pestaña | Agranda; no cambia |
| "Minimizar" elegido en Ajustes del Sistema | Minimiza |

No se probó con un mouse real, ni con la opción de no hacer nada, ni con la configuración o los archivos abiertos. `blood check` y las 279 pruebas pasan en macOS, pero ninguna cubre este cambio.

## 6. No probado

- **Lista manual:** instalar encima conservando la configuración, terminal, letra y temas, SSH, archivos, uso largo y desinstalar. Hay un servidor Linux de prueba preparado en un contenedor, sin usar todavía desde BloodyTerm.
- **Parte D:** cortar la red con una sesión SSH abierta, copiar al seleccionar y pegar con el botón derecho, Ctrl+C, `crt.Dialog.FileOpenDialog`, arrastrar del servidor al escritorio, la primera tecla y la salida de un programa después de 15 segundos quieto, y `exit`.
- **La placa de video:** ninguna medida la usa.

## 7. Para la próxima vuelta

- `prlctl exec --current-user` abre una ventana de terminal en la sesión y puede quitarle el foco a BloodyTerm. Mientras corre una prueba, consultar sin esa opción.
- `prlctl capture` a veces devuelve la imagen negra o cortada. Las capturas tomadas desde Windows salen bien.
- El Escritorio, Documentos y Descargas de Windows pueden ser los de la Mac: la instantánea no los protege.
- La instantánea es anterior a PowerShell 7 y Python: al volver hay que instalarlos otra vez.
- `setup-test.ps1` usa posiciones fijas del mouse, pensadas para 1024×768.
