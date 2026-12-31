<img src="brand/bloodyterm-icon-256.png" width="128" alt="">

[English](README.md) · **Español**

# BloodyTerm

Terminal nativa con sesiones SSH y transferencia de archivos por SFTP y FTP, escrita en [Blood](https://blood-lang.org). La idea es cubrir lo que hacen SecureCRT y SecureFX; **esta es la primera etapa** y abajo está lo que falta.

Parte de [Vein](https://github.com/DevModee/Vein), de DevModee (MIT), de donde salen la ventana, las pestañas, los paneles y los temas. Lo nuevo son las sesiones, la integración con SSH, el cliente SFTP y la vista de archivos.

**Descargar:** [última versión](https://github.com/mchinchilla/BloodyTerm/releases/latest).

- **macOS 15 o posterior**: `macos-arm64.dmg` para Apple Silicon, o `macos-universal.dmg`, que también corre en Intel. Firmadas y notarizadas por Apple.
- **Windows 10 u 11**: `windows-x64-setup.exe`, o `windows-arm64-setup.exe` para procesadores ARM. Se instalan para tu usuario, sin permisos de administrador. Todavía no están firmados, así que Windows puede mostrar "Windows protegió su PC": "Más información" y después "Ejecutar de todas formas". Windows es nuevo y hace menos: no hay Telnet, puerto serie, FTP, scripts ni reconexión automática.

![Dos paneles de una sesión SSH, con las sesiones guardadas a la izquierda y los botones abajo](docs/screenshots/terminal-es.png)

![Transferir archivos: este equipo a la izquierda y el servidor a la derecha](docs/screenshots/files-es.png)

## Qué funciona

- **Terminal**: pestañas, paneles divididos, búsqueda, paleta de comandos, 11 temas y los que armes vos, JetBrains Mono con los íconos de Nerd Fonts para los prompts (o cualquier letra instalada, del tamaño que quieras), restaurar la sesión. La interfaz viene en inglés; en Configuración se puede elegir español, portugués de Brasil, francés o alemán.
- **Sesiones**: guardadas por carpeta en la barra lateral, con equipo, usuario, puerto, clave, equipo de salto y túneles (`L8080:localhost:80`, `R…`, `D1080`). También toma los alias de `~/.ssh/config` y direcciones escritas a mano (`usuario@equipo:puerto`).
- **SSH**: cada sesión es una pestaña. Si se corta, vuelve a conectar sola, con esperas de 1 a 30 segundos y hasta 30 intentos; Enter prueba ya y Esc lo detiene. No lo hace si saliste vos, si la sesión nunca llegó a abrirse ni si rechazan la contraseña. Si se cortan varios paneles del mismo equipo, entra uno y los demás usan su conexión. Se apaga en Configuración. Dividir un panel remoto abre otro en el mismo equipo.
- **Telnet y puerto serie**: se eligen al crear la sesión, o se escriben en ⌘N: `telnet equipo 2001`, `/dev/cu.usbserial-10 115200`. En serie se ajustan velocidad, formato (`8N1`) y control de flujo, y un puerto no se abre dos veces. Hay Break en la paleta. Si se corta la red o se desenchufa el cable, vuelve a conectar solo; si cierra el otro lado, espera un Enter. No funcionan en Windows ni transfieren archivos.
- **Importar de SecureCRT**: desde la paleta de comandos. Trae nombre, carpeta, equipo, usuario y puerto de las sesiones SSH2, y no repite las que ya están. Sólo lee la carpeta de SecureCRT.
- **Registro de sesión**: ⇧⌘L graba el panel como texto en un archivo que sólo puede leer tu usuario; un punto rojo lo señala. En Configuración se puede grabar toda sesión SSH y elegir la carpeta. Guarda lo que aparece en pantalla, no las teclas. De un programa de pantalla completa (`vim`, `less`, `man`, `tmux`) queda sólo un aviso. Si la sesión se corta y vuelve, sigue en el mismo archivo.
- **Historial y registro de cada sesión**: en la página "Terminal" del formulario de una sesión SSH, telnet o serie se elige cuántas líneas recuerda (de 100 a 200000; vacío es lo que dice Configuración) y si se graba al conectar, en qué archivo y si va con sus colores. El nombre acepta los reemplazos de SecureCRT, por ejemplo `~/registros/%F/%S %Y-%M-%D.log`; vacío es un archivo nuevo cada vez. Si el archivo ya existe, agrega al final: nunca lo borra. También puede poner la hora en cada línea (no si va con colores) y empezar un archivo nuevo a medianoche: si el nombre no lleva la fecha, se la agrega. Dos paneles de la misma sesión no se mezclan: el segundo graba en `nombre (2).log`. Si el nombre no sirve en este equipo, como `C:\...` en una Mac, graba en la carpeta de siempre y lo avisa. El historial nuevo vale desde la próxima pestaña que abras. Empieza a grabar al abrir la conexión, así que incluye el pedido de contraseña. En SSH lo que escribís ahí no aparece en pantalla y no queda grabado; en telnet y serie depende de si el otro equipo lo muestra.
- **Escribir en varias sesiones**: ⇧⌘I manda lo que escribas o pegues a todas las sesiones SSH abiertas, y ⌃⌘I a los paneles de la pestaña. Una franja roja dice a cuántas va; ahí se quita un panel o se detiene. Una sesión nueva no entra sola al grupo, y una que todavía pide la contraseña ni recibe ni reparte lo que escribas. Nunca queda encendido al reabrir.
- **Botones**: comandos guardados en una barra debajo de los paneles. Un clic envía el comando a la sesión, o a todo el grupo si estás escribiendo en varias; clic derecho o el lápiz lo editan. Admiten varios renglones, dejar el comando sin Enter y preguntar antes de enviar. Cada uno aparece en la paleta y puede tener su atajo en Configuración. No se envían a una sesión cerrada ni a una que todavía no entró. Un botón también puede correr un script; en ese caso, solo en el panel que estás usando.
- **Scripts**: archivos de Python con el objeto `crt` de SecureCRT, así que pueden servir los que ya tengas si son de Python 3. Van en la carpeta que abre "Abrir la carpeta de scripts" en la paleta; cada uno aparece ahí y puede tener su atajo. Corren en la sesión donde empezaron aunque mires otra pestaña, de a uno; un cartel lo avisa y permite detenerlo. Hay `Screen` (`Send`, `WaitForString`, `WaitForStrings`, `ReadString`, `WaitForCursor`, `Get`, `Get2`, `MatchIndex`, `Synchronous`, `IgnoreEscape`, `IgnoreCase`, fila, columna y tamaño), `Session` (`Connected`, `RemoteAddress`, `RemotePort`, `Path`, `SetStatusText`, `Connect`, `ConnectInTab`, `Disconnect`), cada pestaña (`Screen`, `Session`, `Caption`, `Index`, `Activate`, `Clone`, `Close`), `Dialog` (`MessageBox`, `Prompt`), `Sleep`, `GetScriptTab`, `GetTab`, `GetTabCount`, `GetActiveTab`, `GetLastErrorMessage` y `ScriptFullName`. Si un script usa otra cosa, se detiene y dice cuál. Necesitan Python 3 (probado con 3.9); no funcionan en Windows.
- **Sesiones desde un script**: `crt.Session.ConnectInTab("/S \"Carpeta/Nombre\"")` abre una sesión guardada en otra pestaña, y también vale `/SSH2 /L usuario /P puerto equipo`, `/TELNET equipo puerto` o `/SERIAL puerto /BAUD velocidad`. Espera a que entre; si no puede, da error con el motivo. Las contraseñas no van en el script: se usa la guardada en la sesión o la pide la terminal. Una huella nueva siempre la confirmás vos, aunque el script diga `/ACCEPTHOSTKEYS`. `Connect` desde una terminal de este equipo abre la sesión en otra pestaña y el script sigue en ella. Si estás en una pestaña que el script no usa, las suyas se abren sin sacarte de ahí. No puede cerrar su propia pestaña ni una tuya que esté conectada o con algo corriendo; desconectar una sesión tuya sí puede, si el script lo pide. En SSH, `Connected` es verdadero recién cuando la sesión entró: mientras pide la contraseña, el script no puede escribir ahí. En telnet y puerto serie alcanza con que haya conexión, así que el script espera `login:` y contesta él. También podés correr un script en una sesión que terminó, y `Connect` la vuelve a abrir ahí mismo. En las sesiones que abre un script no corre su "Script al conectar". Las constantes de los cuadros (`BUTTON_YESNO`, `IDYES`, `ICON_QUESTION`…) ya vienen definidas.
- **Teclas y portapapeles desde un script**: `crt.Screen.SendKeys("^c")` aprieta teclas como en SecureCRT: `+` es Mayúsculas, `^` Ctrl, `%` Alt, `~` Enter, y entre llaves van los nombres (`{F5}`, `{UP}`, `{PGDN}`, `{NUM_ENTER}`…) con repetición (`{DOWN 3}`, `^{f 50}`). Van al programa de esa pestaña: no disparan los atajos de BloodyTerm. Si una tecla no existe da error y no manda ninguna; `{CAPSLOCK}`, `{NUMLOCK}`, `{SCROLLLOCK}`, `{PRTSC}`, `{HELP}` y `{BREAK}` no están. `crt.Clipboard.Text` lee y escribe el portapapeles, con `\r\n` entre renglones, y `Format` acepta `CF_TEXT`, `CF_UNICODETEXT` y `VDS_TEXT`, que pasa las comillas y rayas de imprenta a las del teclado. Un programa remoto sigue sin poder leer tu portapapeles.
- **Registro y archivos desde un script**: `crt.Session.LogFileName = "~/registros/%S %Y-%M-%D.log"` y `crt.Session.Log(True)` graban la sesión en ese archivo; `Log(True, True)` agrega en vez de pisarlo, el tercer aviso lo guarda en crudo, con sus colores, y `Log(False)` termina. Valen los reemplazos de SecureCRT: `%S` sesión, `%F` su carpeta, `%H` equipo, `%P` puerto, `%Y %y %M %D` fecha, `%h %m %s %t` hora, `%%` y `%VARIABLE%`. Un nombre sin carpeta va a la de los registros, y sin nombre se crea uno nuevo ahí, en lugar de preguntar. Un archivo que ya existía conserva sus permisos. `LogUsingSessionOptions()` usa el archivo elegido en la sesión, y no hace nada si ya se está grabando así. El registro sigue aunque el script termine. `crt.Dialog.FileOpenDialog(...)` abre la ventana del sistema para elegir un archivo que ya existe, y devuelve vacío si cancelás; muestra juntos todos los tipos del filtro, y del archivo propuesto usa solo la carpeta. Mientras esa ventana está abierta, BloodyTerm queda en pausa.
- **Subir y bajar archivos desde un script**: `crt.GetScriptTab().ConnectSftp()` abre una pestaña con el prompt `sftp> ` sobre la sesión SSH que ya está abierta, sin volver a pedir la contraseña, y el script le escribe `get`, `put`, `cd`, `lcd` o `ls` y lee lo que contesta. Empieza en tu carpeta personal: usá `lcd` para elegir dónde guardar. `get` pisa sin preguntar un archivo que se llame igual. Si se corta no reconecta sola, y no se vuelve a abrir la próxima vez que abras BloodyTerm. Usa el programa `sftp` del sistema. `crt.Screen.Send(texto, True)` muestra el texto en la pantalla sin mandarlo a la sesión.
- **Leer y cambiar sesiones guardadas desde un script**: `crt.OpenSessionConfiguration("Carpeta/Nombre")` y `crt.Session.Config`, con `GetOption`, `SetOption` y `Save`; `Save("Carpeta/Otra")` crea una copia. Tienen efecto `Protocol Name` (`SSH2`, `Telnet` o `Serial`), `Hostname`, `Username`, `[SSH2] Port`, `Port`, `Identity Filename V2`, las del puerto serie, `Script Filename V2` con `Use Script File`, `Scrollback`, `Start Log Upon Connect`, `Log Filename V2`, `Raw Log`, `Custom Log Message Each Line` y `New Log File At Midnight`. Las demás (`Description`, `Emulation`, `Log Mode`…) se guardan y se pueden leer, pero no cambian nada, y un cartel lo avisa. Ninguna opción lee ni escribe contraseñas, y si el script cambia el equipo, el usuario o el puerto hay que volver a escribirla. `Default` es la plantilla de las sesiones que crean los scripts. `${VDS_CONFIG_PATH}` lleva a una copia de la lista, sin contraseñas, en la carpeta de datos de BloodyTerm: nunca a la de SecureCRT. Para los importadores también están `crt.Version`, `ConnectInTab("/LOCALSHELL")` y, de `SendSpecial`, `MENU_TAB_CLOSE` y `MENU_SCRIPT_CANCEL`.
- **Ventana de comandos**: ⇧⌘E abre una franja abajo para escribir un comando con calma y mandarlo con Enter a la sesión que estás mirando o a todas; se elige con el botón de la izquierda, que en rojo dice a cuántas va. "Todas" son todas las terminales abiertas en la ventana, también las de este equipo; las cerradas y las que todavía piden la contraseña no reciben nada. ⇧Enter o ⌃Enter agregan un renglón, las flechas arriba y abajo traen lo ya mandado, y Esc vuelve a la terminal. Varios renglones van juntos, como un pegado. Lo escrito y lo ya mandado no se guardan en el disco, y "todas" se apaga al cerrar BloodyTerm.
- **Ventana de comandos desde un script**: `crt.CommandWindow` con `Text`, `Visible`, `SendToAllSessions` y `Send()`. `Send` agrega el Enter y vacía el texto. Sin `SendToAllSessions` va a la pestaña activa del script, no a la que estés mirando. Si el script termina dejando prendido "todas", un cartel lo avisa; si falla o lo detenés, vuelve a como estaba. No le saca el teclado a la terminal, ni se esconde mientras escribís en ella. `Screen.SendSpecial("MENU_TAB_CLOSE")` en su propia pestaña termina el script y la cierra, si ya no está conectada.
- **Grabar un script**: "Grabar un script, o terminar y guardarlo" en la paleta guarda como script lo que escribís en una sesión, con la espera de cada prompt. Lo que se escribió sin que se viera entero en la pantalla, como una contraseña, no se guarda: el script lo pide al correr. Lo que sí se vio queda sin cifrar, también una contraseña escrita dentro de un comando. No se graba lo que se escribe en programas de pantalla completa. Si al correrlo no aparece el prompt esperado (por ejemplo, porque estás en otra carpeta), se detiene y lo dice; se puede editar.
- **Script al conectar**: cada sesión SSH, telnet o serie puede tener uno, que se elige al editarla. Corre solo cada vez que la sesión entra: al abrirla, al dividir el panel, al restaurar las pestañas y al reconectar. En telnet y serie arranca al abrirse la conexión, antes de iniciar sesión, así que puede contestar el usuario. Si entran varias sesiones a la vez, los scripts corren de a uno. No corre si ya estabas escribiendo en esa sesión, ni se repite en una reconexión automática si la conexión se había cortado con el script a medias o antes de 30 segundos.
- **Archivos**: dos paneles, este equipo y el remoto. Navegar, subir y bajar archivos y carpetas enteras, crear, renombrar y borrar, ver el progreso y detener. La casilla marca; el nombre de una carpeta la abre. Nunca reemplaza un archivo sin preguntar, y una copia cortada nunca deja un archivo a medias con el nombre bueno. En este equipo borrar es mover a la Papelera; en el servidor es definitivo.
- **FTP y FTPS**: se eligen al crear la sesión, o se escriben en ⌘N: `ftp://usuario@equipo`, `ftps://equipo:990`. No tienen terminal: abrir la sesión muestra sus archivos, con lo mismo que por SFTP. El cifrado puede empezar después de saludar (lo normal, puerto 21) o desde el principio (puerto 990). Sin usuario entra como anónimo; con usuario hay que guardar la contraseña en la sesión. No funcionan en Windows.
- **Seguir copias cortadas**: si se corta la conexión, vuelve a entrar y sigue desde donde quedó. También después de cerrar la app, si se copia otra vez el mismo archivo. Lo ya copiado se guarda como `nombre.….bloodyterm-part` y sólo se sigue si el original no cambió; si cambió, empieza de nuevo. Detener borra ese resto; descartar una copia cortada, o que el original cambie, lo deja en la carpeta y hay que borrarlo a mano. Los archivos de menos de 1 MB se copian enteros otra vez.
- **Sincronizar carpetas**: en un solo sentido, de este equipo al servidor o al revés. Primero compara por tamaño y fecha y muestra qué va a copiar, reemplazar y dejar como está. Borrar lo que sobra es aparte y viene apagado; no se ofrece si el origen está vacío o tiene nombres ilegibles, ni si el destino es una carpeta personal, y no se hace si falló alguna copia. Los nombres que sólo cambian en mayúsculas o en cómo está escrita la tilde se dejan como están.
- **Dejar afuera al sincronizar**: patrones separados por comas, como `.git/, node_modules/, *.log`. Lo que coincide no se copia ni se borra de ningún lado, y la carpeta que lo tenga adentro no se borra entera. Un nombre vale a cualquier altura; con `/` adelante o en el medio, desde la carpeta que se sincroniza; con `/` al final, sólo para carpetas. `*` es cualquier cosa y `?` una letra. No hay `**` ni `!`, y si los escribís avisa. Se puede pegar un `.gitignore` entero. Cada sesión guardada recuerda los suyos.
- **Permisos**: se ven en la lista y se cambian con casillas o con el número, en los dos lados y en varios archivos a la vez. Con archivos distintos, lo que no tocás queda como estaba en cada uno. No sigue enlaces, y conserva setuid, setgid y sticky; si el servidor los saca, avisa. En una carpeta podés elegir si cambia sólo ella o también todo lo de adentro, y ahí si va a todo, sólo a las carpetas o sólo a los archivos. Aplicado a todo, a un archivo sólo se le da ejecutar si alguien ya podía, como la `X` de `chmod`. Si lo detenés a la mitad, avisa que una parte ya cambió.
- **Navegar mientras copia**: podés entrar en otras carpetas del servidor y agregar copias sin esperar. Usa una segunda conexión, que se abre sólo si navegás durante una copia y se cierra al terminar. Si el servidor no acepta otra, avisa y la carpeta se abre cuando termina la copia en curso; no vuelve a intentarlo hasta reconectar. Crear carpetas, renombrar, borrar y cambiar permisos en el servidor esperan su turno en la cola.
- Las copias conservan la fecha del original. Al copiar otra vez una carpeta se saltan los archivos con igual tamaño y fecha, y sólo se pregunta por los distintos. Si un servidor no deja poner la fecha, BloodyTerm anota con cuál quedó cada archivo que subió, en la carpeta `dates` de los datos, y sólo lo vuelve a copiar si cambió de algún lado. Si el servidor ni siquiera dice la fecha, copia todo cada vez.
- **Contraseñas guardadas**: opcionales, en el Llavero de macOS o el Administrador de credenciales de Windows. Con una guardada, la terminal y los archivos se conectan con un clic.

## Qué falta

- Cambiar el dueño; varias copias a la vez.
- Rlogin; Zmodem y similares; usuario y contraseña automáticos en telnet; pausas entre renglones al pegar en un puerto serie.
- En los scripts: `Screen.Print`, casi todas las opciones generales de `crt.Config`, y los de VBScript o JScript.
- Varias barras de botones; pausas entre comandos; importar los botones de SecureCRT; en el registro, pisar el archivo anterior al conectar.
- En Windows, una sesión que pide contraseña no se distingue de una abierta: no escribas en varias a la vez ni uses botones mientras alguna la pide.
- Sincronizar en los dos sentidos a la vez.
- De SecureCRT no se importan las contraseñas, las claves, los firewalls ni los túneles, ni las sesiones que no son SSH2, ni su historial y registro.
- La reconexión automática no existe en Windows.
- En FTP: modo activo, proxy, certificados de cliente, y elegir otra codificación para servidores que no usan UTF-8. Algunos servidores no dicen qué archivos son enlaces, no dicen la fecha, no dejan cambiar permisos o no muestran los archivos ocultos.

## Seguridad

- **Un script es un programa**: puede hacer en este equipo todo lo que puede tu usuario, igual que en SecureCRT. Leelo antes de correrlo. BloodyTerm sólo corre los de su carpeta, y solos únicamente los que elegiste en "Script al conectar" de una sesión. No le envía nada a una sesión SSH que todavía no entró; en telnet y serie eso no se puede distinguir.
- **Telnet no cifra nada**, ni la contraseña: usalo sólo en una red de confianza. Por eso BloodyTerm no guarda contraseñas de telnet.
- En telnet y serie el usuario y la contraseña se piden adentro, y BloodyTerm no puede distinguirlo de una sesión abierta: un botón puede caer en ese pedido. ⇧⌘I no los suma al grupo; se suman a mano.
- **FTP sin cifrado manda la contraseña y los archivos a la vista**. Una sesión nueva viene con TLS, y si el servidor no lo ofrece no se conecta: nunca baja sola a FTP común.
- En FTPS, si no se puede comprobar el certificado se muestra su huella y se pregunta, antes de mandar el usuario y la contraseña. La huella aceptada queda en la sesión; si después cambia, avisa y no entra. Para compararla, en el servidor (o pedísela a quien lo administra):

      openssl x509 -in certificado.pem -noout -pubkey | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64

- FTPS usa la `libcurl` del sistema, con TLS 1.2: con 1.3 no puede reutilizar la sesión, y muchos servidores lo exigen. Sólo usa 1.3 si el servidor no acepta otra cosa.
- El cifrado y la autenticación de SSH los hace el **OpenSSH del sistema**, no Blood: la criptografía de Blood todavía no está auditada. Valen tu agente, tus claves, `known_hosts` y `~/.ssh/config`.
- Las contraseñas guardadas van al Llavero de macOS o al Administrador de credenciales de Windows (en Linux, a Secret Service con `secret-tool`, sin probar), nunca a `hosts.json` ni a los argumentos de un proceso. ssh las recibe por `SSH_ASKPASS`, y sólo si las pide ese usuario en ese equipo: ni un equipo de salto, ni un código de un solo uso, ni la huella de un equipo nuevo se contestan solos. Se prueba una vez por conexión; si está mal, se pregunta en la terminal.
- Otro programa que corra con tu usuario podría pedirle esa contraseña al Llavero o al Administrador de credenciales. En Windows nada te avisa cuando pasa. Una clave SSH con frase sigue siendo más segura.
- Sin contraseña guardada, SSH la pide en la terminal, y la vista de archivos usa esa conexión ya iniciada mediante un socket en `~/.ssh/bt-*` que dura un minuto después de cerrar la última sesión.
- Si no la guardaste, abrí primero su terminal y después los archivos.

## Atajos

| Acción | macOS | Windows y Linux |
|---|---|---|
| Conectar a… | ⌘N | Ctrl+Shift+N |
| Nueva sesión guardada | ⇧⌘N | por la paleta |
| Transferir archivos | ⌘U | Ctrl+Shift+U |
| Nueva pestaña | ⌘T | Ctrl+Shift+T |
| Cerrar panel | ⌘W | Ctrl+Shift+W |
| Cerrar pestaña | ⌃⌘W | por la paleta |
| Dividir a la derecha, abajo | ⌘D, ⇧⌘D | Alt+Shift++, Alt+Shift+- |
| Paleta de comandos | ⇧⌘P | Ctrl+Shift+P |
| Grabar la sesión | ⇧⌘L | por la paleta |
| Escribir en todas las sesiones SSH | ⇧⌘I | por la paleta |
| Escribir en los paneles de la pestaña | ⌃⌘I | por la paleta |
| Nuevo botón | ⇧⌘B | por la paleta |
| Mostrar u ocultar los botones | ⌃⌘B | por la paleta |
| Buscar | ⌘F | Ctrl+Shift+F |
| Configuración | ⌘, | Ctrl+, |

## Compilar

Necesita Blood 0.0.27 y OpenSSH (`ssh` en el PATH). En Linux, también los archivos de desarrollo de `libcurl`.

    blood pkg fetch
    blood build bloodyterm.main -o build/bloodyterm
    ./build/bloodyterm

`scripts/install.sh` compila e instala para tu usuario en macOS o Linux; con `--uninstall` lo quita.

Antes de mandar un cambio:

    blood check
    blood lint
    blood test

Las pruebas de copiar, seguir y sincronizar también pueden correr contra un servidor FTP; está explicado en `src/sftp_tests.blood`.

El uso diario fue sólo en macOS con Apple Silicon; la mitad para Intel sólo se probó con Rosetta. En Windows, x64 y ARM64, cada cambio se compila, instala, abre, recibe teclas y se conecta por SSH, con clave y con contraseña guardada, a un servidor de la misma máquina, en forma automática; la copia de archivos se prueba en x64. Nadie lo usó todavía ahí con servidores reales; ahí OpenSSH no comparte conexiones, así que los archivos no pueden usar una contraseña ya escrita en la terminal: guardala en la sesión. Hace falta OpenSSH 8.4 o posterior; un Windows 10 sin actualizar trae uno más viejo. En Linux debería andar, pero nadie lo probó.

## Agregar un idioma

El inglés es la clave de cada texto, así que no necesita tabla. Para agregar otro:

1. Copiá `src/lang_es.blood` como `src/lang_XX.blood`, cambiale el nombre a su constante y traducí el segundo texto de cada par. Conservá todos los `{}`.
2. En `src/i18n.blood`, agregá un renglón en `LANGS` y otro en `lookup`.
3. En `src/i18n_tests.blood`, agregá su `check_words`. `blood test` falla si falta un texto o un `{}`.

Después aparece solo en Configuración.

## Tus datos

Las grabaciones quedan en la carpeta `logs` de los datos, salvo que elijas otra; no se borran solas. Las sesiones están en `hosts.json`, lo que se deja afuera al sincronizar en `sync.json`, los botones en `buttons.json` (sin cifrar: no guardes contraseñas en ellos) y la configuración en `settings.json`, dentro de `~/Library/Application Support/BloodyTerm` (macOS), `~/.local/share/bloodyterm` (Linux) o `%LOCALAPPDATA%\BloodyTerm` (Windows). `BLOODYTERM_DATA` cambia esa carpeta. No hay telemetría.

## Publicar

`sh scripts/notarize.sh` compila para los dos tipos de Mac, firma, manda todo a notarizar y deja dos imágenes de disco en `build/release` que se abren sin avisos ni `xattr`. Antes, una sola vez, hacen falta un certificado "Developer ID Application" y `xcrun notarytool store-credentials bloodyterm`, que guarda el acceso en el Llavero. Sin eso, `scripts/app.sh` arma la app con una firma que sólo sirve en la misma Mac.

Los instaladores de Windows salen del workflow `windows` de GitHub, como archivos de cada corrida. En una máquina con Windows, `scripts/setup.ps1` arma uno con Inno Setup 6.

## Licencias

[MIT](LICENSE), con el copyright de DevModee por el código de Vein. Las letras [JetBrains Mono](https://github.com/JetBrains/JetBrainsMono), con los íconos de [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts), y Vein Sans (basada en Google Sans Flex) son OFL 1.1; sus licencias están en `assets/fonts`. El ícono es propio: está en `brand` y lo dibuja `scripts/icon.sh`.
