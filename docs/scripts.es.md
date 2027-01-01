[← Volver al README](../README.es.md) · [English](scripts.md) · **Español**

# Scripts

Archivos de Python con el objeto `crt` de SecureCRT, así que pueden servir los que ya tengas si son de Python 3. Van en la carpeta que abre "Abrir la carpeta de scripts" en la paleta; cada uno aparece ahí y puede tener su atajo.

Corren en la sesión donde empezaron aunque mires otra pestaña, de a uno; un cartel lo avisa y permite detenerlo.

| Objeto | Qué tiene |
|---|---|
| `crt.Screen` | `Send`, `WaitForString`, `WaitForStrings`, `ReadString`, `WaitForCursor`, `Get`, `Get2`, `MatchIndex`, `Synchronous`, `IgnoreEscape`, `IgnoreCase`, fila, columna y tamaño |
| `crt.Session` | `Connected`, `RemoteAddress`, `RemotePort`, `Path`, `SetStatusText`, `Connect`, `ConnectInTab`, `Disconnect` |
| Cada pestaña | `Screen`, `Session`, `Caption`, `Index`, `Activate`, `Clone`, `Close` |
| `crt.Dialog` | `MessageBox`, `Prompt` |
| `crt` | `Sleep`, `GetScriptTab`, `GetTab`, `GetTabCount`, `GetActiveTab`, `GetLastErrorMessage`, `ScriptFullName` |

Si un script usa otra cosa, se detiene y dice cuál. Necesitan Python 3.9 o más nuevo.

En Windows, instalalo desde [python.org](https://www.python.org/downloads/) o desde la tienda de Microsoft; no hace falta que esté en el `PATH`. BloodyTerm usa primero el que esté en el `PATH`, y si no el más nuevo que haya instalado. En Linux usa el `python3` del `PATH`, y elegir archivos desde un script necesita `zenity` o `kdialog`.

## Grabar un script

"Grabar un script, o terminar y guardarlo" en la paleta guarda como script lo que escribís en una sesión, con la espera de cada prompt.

Lo que se escribió sin que se viera entero en la pantalla, como una contraseña, no se guarda: el script lo pide al correr. Lo que sí se vio queda sin cifrar, también una contraseña escrita dentro de un comando.

No se graba lo que se escribe en programas de pantalla completa. Si al correrlo no aparece el prompt esperado (por ejemplo, porque estás en otra carpeta), se detiene y lo dice; se puede editar.

## Script al conectar

Cada sesión SSH, telnet o serie puede tener uno, que se elige al editarla. Corre solo cada vez que la sesión entra: al abrirla, al dividir el panel, al restaurar las pestañas y al reconectar.

En telnet y serie arranca al abrirse la conexión, antes de iniciar sesión, así que puede contestar el usuario. Si entran varias sesiones a la vez, los scripts corren de a uno.

No corre si ya estabas escribiendo en esa sesión, ni se repite en una reconexión automática si la conexión se había cortado con el script a medias o antes de 30 segundos.

## Sesiones desde un script

`crt.Session.ConnectInTab("/S \"Carpeta/Nombre\"")` abre una sesión guardada en otra pestaña, y también vale `/SSH2 /L usuario /P puerto equipo`, `/TELNET equipo puerto` o `/SERIAL puerto /BAUD velocidad`.

Espera a que entre; si no puede, da error con el motivo. Las contraseñas no van en el script: se usa la guardada en la sesión o la pide la terminal.

Una huella nueva siempre la confirmás vos, aunque el script diga `/ACCEPTHOSTKEYS`. `Connect` desde una terminal de este equipo abre la sesión en otra pestaña y el script sigue en ella.

Si estás en una pestaña que el script no usa, las suyas se abren sin sacarte de ahí. No puede cerrar su propia pestaña ni una tuya que esté conectada o con algo corriendo; desconectar una sesión tuya sí puede, si el script lo pide.

En SSH, `Connected` es verdadero recién cuando la sesión entró: mientras pide la contraseña, el script no puede escribir ahí. En telnet y puerto serie alcanza con que haya conexión, así que el script espera `login:` y contesta él.

También podés correr un script en una sesión que terminó, y `Connect` la vuelve a abrir ahí mismo. En las sesiones que abre un script no corre su "Script al conectar".

Las constantes de los cuadros (`BUTTON_YESNO`, `IDYES`, `ICON_QUESTION`…) ya vienen definidas.

## Teclas y portapapeles desde un script

`crt.Screen.SendKeys("^c")` aprieta teclas como en SecureCRT: `+` es Mayúsculas, `^` Ctrl, `%` Alt, `~` Enter, y entre llaves van los nombres (`{F5}`, `{UP}`, `{PGDN}`, `{NUM_ENTER}`…) con repetición (`{DOWN 3}`, `^{f 50}`).

Van al programa de esa pestaña: no disparan los atajos de BloodyTerm. Si una tecla no existe da error y no manda ninguna; `{CAPSLOCK}`, `{NUMLOCK}`, `{SCROLLLOCK}`, `{PRTSC}`, `{HELP}` y `{BREAK}` no están.

`crt.Clipboard.Text` lee y escribe el portapapeles, con `\r\n` entre renglones, y `Format` acepta `CF_TEXT`, `CF_UNICODETEXT` y `VDS_TEXT`, que pasa las comillas y rayas de imprenta a las del teclado.

Un programa remoto sigue sin poder leer tu portapapeles.

## Registro y archivos desde un script

`crt.Session.LogFileName = "~/registros/%S %Y-%M-%D.log"` y `crt.Session.Log(True)` graban la sesión en ese archivo; `Log(True, True)` agrega en vez de pisarlo, el tercer aviso lo guarda en crudo, con sus colores, y `Log(False)` termina.

Valen los reemplazos de SecureCRT: `%S` sesión, `%F` su carpeta, `%H` equipo, `%P` puerto, `%Y %y %M %D` fecha, `%h %m %s %t` hora, `%%` y `%VARIABLE%`.

Un nombre sin carpeta va a la de los registros, y sin nombre se crea uno nuevo ahí, en lugar de preguntar. Un archivo que ya existía conserva sus permisos.

`LogUsingSessionOptions()` usa el archivo elegido en la sesión, y no hace nada si ya se está grabando así. El registro sigue aunque el script termine.

`crt.Dialog.FileOpenDialog(...)` abre la ventana del sistema para elegir un archivo que ya existe, y devuelve vacío si cancelás; muestra juntos todos los tipos del filtro, y del archivo propuesto usa solo la carpeta.

Mientras esa ventana está abierta, BloodyTerm queda en pausa.

## Subir y bajar archivos desde un script

`crt.GetScriptTab().ConnectSftp()` abre una pestaña con el prompt `sftp> ` sobre la sesión SSH que ya está abierta, sin volver a pedir la contraseña, y el script le escribe `get`, `put`, `cd`, `lcd` o `ls` y lee lo que contesta.

Empieza en tu carpeta personal: usá `lcd` para elegir dónde guardar. `get` pisa sin preguntar un archivo que se llame igual. Si se corta no reconecta sola, y no se vuelve a abrir la próxima vez que abras BloodyTerm.

Usa el programa `sftp` del sistema. `crt.Screen.Send(texto, True)` muestra el texto en la pantalla sin mandarlo a la sesión.

## Leer y cambiar sesiones guardadas desde un script

`crt.OpenSessionConfiguration("Carpeta/Nombre")` y `crt.Session.Config`, con `GetOption`, `SetOption` y `Save`; `Save("Carpeta/Otra")` crea una copia.

Tienen efecto `Protocol Name` (`SSH2`, `Telnet` o `Serial`), `Hostname`, `Username`, `[SSH2] Port`, `Port`, `Identity Filename V2`, las del puerto serie, `Script Filename V2` con `Use Script File`, `Scrollback`, `Start Log Upon Connect`, `Log Filename V2`, `Raw Log`, `Custom Log Message Each Line` y `New Log File At Midnight`.

Las demás (`Description`, `Emulation`, `Log Mode`…) se guardan y se pueden leer, pero no cambian nada, y un cartel lo avisa.

Ninguna opción lee ni escribe contraseñas, y si el script cambia el equipo, el usuario o el puerto hay que volver a escribirla. `Default` es la plantilla de las sesiones que crean los scripts.

`${VDS_CONFIG_PATH}` lleva a una copia de la lista, sin contraseñas, en la carpeta de datos de BloodyTerm: nunca a la de SecureCRT.

Para los importadores también están `crt.Version`, `ConnectInTab("/LOCALSHELL")` y, de `SendSpecial`, `MENU_TAB_CLOSE` y `MENU_SCRIPT_CANCEL`.

## Ventana de comandos desde un script

`crt.CommandWindow` con `Text`, `Visible`, `SendToAllSessions` y `Send()`. `Send` agrega el Enter y vacía el texto. Sin `SendToAllSessions` va a la pestaña activa del script, no a la que estés mirando.

Si el script termina dejando prendido "todas", un cartel lo avisa; si falla o lo detenés, vuelve a como estaba. No le saca el teclado a la terminal, ni se esconde mientras escribís en ella.

`Screen.SendSpecial("MENU_TAB_CLOSE")` en su propia pestaña termina el script y la cierra, si ya no está conectada.
