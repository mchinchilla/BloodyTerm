# Pruebas en Windows 11 ARM64 con Parallels, 1 y 2 de enero de 2027

Sigue la lista de [pruebas-windows-parallels.md](pruebas-windows-parallels.md). Se probaron los instaladores publicados `windows-arm64` de 0.1.15, 0.1.16 y 0.1.17, con las sumas SHA-256 iguales a las de la publicación, y los scripts del commit `fd45c79`.

**Son dos vueltas.** Las secciones 1 a 7 son la primera, hasta la 0.1.17, y quedan como estaban. El resultado vigente es el de la 0.1.18, en [Segunda vuelta](#segunda-vuelta-2027-01-02-versión-0118-df1167a).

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
- **Después:** desde la 0.1.18, si la placa falla dibuja el procesador sin pedirlo. Confirmado en esta máquina virtual en la segunda vuelta.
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

## Segunda vuelta, 2027-01-02: versión 0.1.18 (`df1167a`)

Se pasó de la 0.1.17 a la 0.1.18, publicada mientras se probaba, porque corrige la falla que impedía abrir el programa acá.

### Abrir con el video de Parallels: pasó

Sin forzar nada abrió 3 de 3 veces, con la ventana lista en 0,2 a 0,3 s. La placa sigue rechazando los gráficos (16 veces `CreateGraphicsPipelineState failed (0x80004005)`), pero ahora dibuja el procesador y "Acerca de" lo dice.

### Parte B, prueba automática: pasó, en varias corridas

No hubo una sola corrida completa con el script sin cambios. Pantalla en 1024×768.

| Corrida | Cambio respecto del script | Resultado |
| --- | --- | --- |
| 1 | Ninguno | Se cortó en el arrastre entre paneles: Parallels volvió la pantalla a 2560×1372 y el script usa posiciones fijas |
| 2 | Se sostuvo la resolución | Pasó ese arrastre. Se cortó al arrastrar desde el Explorador: BloodyTerm corría como administrador y el Explorador no |
| 3 | BloodyTerm abierto con permisos normales | Pasó del Explorador a BloodyTerm. Se cortó al revés, con el mouse simulado desde un proceso administrador |
| Aparte | Todo con permisos normales | Del servidor al Explorador: una carpeta, 4 de 4 (contenido comparado en la última); varios marcados, 1 de 1, idénticos |
| 4 | Sin los pasos del Explorador | Pasó hasta el final, incluida la desinstalación |

Pasaron: instalar, escribir, SSH con clave y con contraseña guardada, contraseña equivocada, ventana que pide la contraseña y la guarda, reconexión tras un corte, tras parar el servidor y con un programa de pantalla completa, archivos por SFTP y FTPS, renombrar, Telnet, puerto serie inexistente, Configuración, copiar la versión, scripts, grabar un script y desinstalar. Son servidores de la misma máquina, no uno Linux.

### Observaciones

- Abierto como administrador, BloodyTerm no recibe arrastres desde el Explorador. Es coherente con la protección de Windows entre programas con distintos permisos; con permisos normales anda.
- Después de recuperarse de un corte, un corte nuevo mostró "Trying again in 16 s (attempt 5)" en lugar de empezar en 1 s. Puede ser a propósito.
- En Windows, un script grabado guarda las teclas como códigos (`\U0000001b[70;33;102;1;0;1_`) y no como texto: funciona al repetirlo, pero cuesta editarlo.

### Parte C, lista manual

Teclado y mouse simulados, contra un servidor Linux de prueba (Debian en un contenedor). Dibuja el procesador.

| Sección | Resultado |
| --- | --- |
| 1. Instalar y actualizar | **Pasó.** De 0.1.15 a 0.1.18 quedan el tamaño 17 y toda la configuración (archivo idéntico). Programa ARM64. Sin permisos de administrador. El cambio desde Maple Mono ya no corresponde |
| 2. Terminal | **Pasó:** PowerShell 7 y `cmd`, tildes y `ñ`, pegar varias líneas con confirmación, paneles, cambio de tamaño, `vi` y `htop` por SSH, escala a 100 % y 200 %. **No probado:** WSL (no está instalado) y un teclado físico |
| 3. Letra y temas | **Pasó:** letra y tamaño iniciales, sin interruptor de ligaduras, tema nuevo que sobrevive a cambiar de tema y a reiniciar, borrarlo vuelve a Vein. Los íconos se ven sin cuadros, pero imprimiéndolos: **no se probó** oh-my-posh ni starship |
| 4. SSH | **Pasó:** clave, equipo de `~/.ssh/config`, huella, contraseña escrita, errónea y guardada (un solo intento si está mal), olvidar y borrar la sesión quitan la credencial, túnel, equipo de salto, corte de red. Ninguna ventana de consola en 2085 miradas durante unos 35 s |
| 5. Archivos | **Pasó todo salvo mover a la Papelera** (falla 2). Sumas idénticas de ida y vuelta. Con la red cortada, 500 MB siguieron solos desde 53 MB y la suma coincide. `con.txt` se baja normal |
| 6. Uso largo | 100 MB con `cat`: sigue respondiendo, la pausa más larga entre dibujos fue de 97 ms, la paleta salió en 181 ms y Ctrl+C cortó en menos de 0,5 s (2 veces). Una hora abierta con 10 minutos de pausa: **pasó.** La pausa cortó la conexión y volvió sola en unos 2 s; lo que corriera en esa sesión se pierde. Después siguió 43 minutos sin cortarse y responde, con 0 % de CPU quieta |
| 7. Desinstalar | **Pasó.** No quedan el programa, su entrada en la lista ni accesos directos. Los 12 archivos de sesiones y configuración siguen idénticos |

### Parte D, lo que nunca se había probado en Windows

| Prueba | Resultado |
| --- | --- |
| Cortar la red con SSH abierto | **Pasó.** Avisa "The connection was lost", reintenta cada vez más espaciado y vuelve sola, sin pedir la contraseña guardada. Con 20 s de corte, volvió en el reintento de 16 s |
| Seleccionar copia, botón derecho pega, Ctrl+C interrumpe | **Pasó** |
| `crt.Dialog.FileOpenDialog` | **Pasó.** Abre la ventana de Windows, devuelve una ruta con `ñ` y vacío al cancelar |
| Arrastrar del servidor al escritorio | **Pasó**, 1 de 1, con el contenido correcto |
| Primera tecla tras 20 s quieto | **Pasó:** 85 y 107 ms, contra 73 a 112 ms en uso |
| Salida de un programa tras más de 15 s quieto | **Pasó:** aparece enseguida (2 de 2) y `ping -t` sigue cada segundo |
| `exit` | **Pasó:** cierra la pestaña en cerca de 0,9 s, con un margen de unos 0,2 s |

### Falla 2. En Windows no se puede mover un archivo a la Papelera

- **Pasos:** en la vista de archivos, marcar un archivo de este equipo, "Move to Trash" y confirmar.
- **Se esperaba:** que vaya a la Papelera de reciclaje.
- **Pasó:** aviso breve "Could not move it to the Trash"; el archivo sigue en su lugar. No se pierde nada.
- **Causa probable:** `trash` en `src/sync.blood` usa `gio` fuera de macOS, y Windows no lo tiene. Sincronizar borrando lo que sobra de este lado usa la misma función: no se probó.
- **Corregida después de la 0.1.18.** Con el instalador corregido, en esta misma máquina: archivos sueltos, varios marcados, una carpeta y lo que sobra al sincronizar llegan a la Papelera. Un archivo que no entra en ella queda en su lugar, con el aviso. También queda lo que está en una carpeta compartida con la Mac, como el Escritorio en esta máquina: eso se comprobó con la función por separado.
- **Captura:** [papelera.png](screenshots/windows-trash.png)

### Detalles menores

- **El nombre de un tema se pierde** si se escribe y se hace clic en otro lado sin apretar Enter. [Captura](screenshots/windows-theme-name.png).
- "Delete theme" borra sin preguntar.
- Con una contraseña guardada pero equivocada, la vista de archivos dice "Save the password in the session to sign in", aunque ya está guardada. Arriba sí muestra "Permission denied".
- Después de `clear` queda marcado un bloque vacío, y el primer Ctrl+C se gasta ahí en vez de interrumpir.
- Los campos de texto no tienen Ctrl+A ni flechas: solo se escribe y borra al final.
- Con `ping` corriendo, una línea por segundo, usó entre 207 y 239 % de CPU (de 400 %), dibujando con el procesador.
