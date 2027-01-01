[← Volver al README](../README.es.md) · [English](connections.md) · **Español**

# Conexiones

## Sesiones

Guardadas por carpeta en la barra lateral, con equipo, usuario, puerto, clave, equipo de salto y túneles (`L8080:localhost:80`, `R…`, `D1080`).

También toma los alias de `~/.ssh/config` y direcciones escritas a mano (`usuario@equipo:puerto`).

## SSH

Cada sesión es una pestaña. Si se corta, vuelve a conectar sola, con esperas de 1 a 30 segundos y hasta 30 intentos; Enter prueba ya y Esc lo detiene.

No lo hace si saliste vos, si la sesión nunca llegó a abrirse ni si rechazan la contraseña. Si se cortan varios paneles del mismo equipo, entra uno primero y los demás esperan; en macOS y Linux después usan su conexión y en Windows cada uno abre la suya. Se apaga en Configuración.

En Windows, una sesión que ya tiene un `LocalCommand` en `~/.ssh/config` no se reconecta sola: BloodyTerm necesita esa opción para saber cuándo entró ssh, y deja la tuya.

Dividir un panel remoto abre otro en el mismo equipo.

## Telnet y puerto serie

Se eligen al crear la sesión, o se escriben en ⌘N: `telnet equipo 2001`, `/dev/cu.usbserial-10 115200`, que en Windows es `COM3 115200` y en Linux `/dev/ttyUSB0 115200` (tu usuario tiene que estar en el grupo `dialout`, o `uucp` en algunos sistemas). En serie se ajustan velocidad, formato (`8N1`) y control de flujo, y un puerto no se abre dos veces. Hay Break en la paleta.

Si se corta la red o se desenchufa el cable, vuelve a conectar solo; si cierra el otro lado, espera un Enter. No transfieren archivos.

## Contraseñas guardadas

Opcionales, en el Llavero de macOS, el Administrador de credenciales de Windows o el llavero de Linux. Con una guardada, la terminal y los archivos se conectan con un clic.

Cuando una sesión SSH guardada pide su contraseña, un cuadro te deja escribirla y elegir **Guardar contraseña**. Se guarda recién cuando con ella lograste entrar. Cancelar deja la pregunta en la terminal. También podés escribirla en la sesión misma, que en FTP es la única forma. Si la sesión no tiene usuario, o el servidor la pide de una manera poco común, la pregunta queda en la terminal.

En Linux necesita `secret-tool` (paquete `libsecret-tools`, o `libsecret` en algunos sistemas) y un llavero como GNOME Keyring o KWallet.

## Importar de SecureCRT

Desde la paleta de comandos. Trae nombre, carpeta, equipo, usuario y puerto de las sesiones SSH2, y no repite las que ya están. Sólo lee la carpeta de SecureCRT.
