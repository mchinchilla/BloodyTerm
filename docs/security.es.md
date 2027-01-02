[← Volver al README](../README.es.md) · [English](security.md) · **Español**

# Seguridad y tus datos

## Seguridad

- **Un script es un programa**: puede hacer en este equipo todo lo que puede tu usuario, igual que en SecureCRT. Leelo antes de correrlo. BloodyTerm sólo corre los de su carpeta, y solos únicamente los que elegiste en "Script al conectar" de una sesión. No le envía nada a una sesión SSH que todavía no entró; en telnet y serie eso no se puede distinguir.
- **Telnet no cifra nada**, ni la contraseña: usalo sólo en una red de confianza. Por eso BloodyTerm no guarda contraseñas de telnet.
- En telnet y serie el usuario y la contraseña se piden adentro, y BloodyTerm no puede distinguirlo de una sesión abierta: un botón puede caer en ese pedido. ⇧⌘I no los suma al grupo; se suman a mano.
- **FTP sin cifrado manda la contraseña y los archivos a la vista**. Una sesión nueva viene con TLS, y si el servidor no lo ofrece no se conecta: nunca baja sola a FTP común.
- En FTPS, si no se puede comprobar el certificado se muestra su huella y se pregunta, antes de mandar el usuario y la contraseña. La huella aceptada queda en la sesión; si después cambia, avisa y no entra. Para compararla, en el servidor (o pedísela a quien lo administra):

      openssl x509 -in certificado.pem -noout -pubkey | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64

- FTPS usa la `libcurl` del sistema (en Windows, una que viene con BloodyTerm y usa el cifrado de Windows), con TLS 1.2: con 1.3 no puede reutilizar la sesión, y muchos servidores lo exigen. Sólo usa 1.3 si el servidor no acepta otra cosa.
- El cifrado y la autenticación de SSH los hace el **OpenSSH del sistema**, no Blood: la criptografía de Blood todavía no está auditada. Valen tu agente, tus claves, `known_hosts` y `~/.ssh/config`.
- Las contraseñas guardadas van al Llavero de macOS o al Administrador de credenciales de Windows (en Linux, a Secret Service con `secret-tool`), nunca a `hosts.json` ni a los argumentos de un proceso. ssh las recibe por `SSH_ASKPASS`, y sólo si las pide ese usuario en ese equipo: ni un equipo de salto, ni un código de un solo uso, ni la huella de un equipo nuevo se contestan solos. Se prueba una vez por conexión; si está mal, te la pregunta a vos. El cuadro que la pide se abre sólo cuando ssh se la pide a BloodyTerm, nunca por un texto que mandó el servidor; lo que escribís va a ssh por la terminal, y a ningún archivo.
- Otro programa que corra con tu usuario podría pedirle esa contraseña al Llavero, al Administrador de credenciales o al llavero de Linux. En Windows y Linux nada te avisa cuando pasa. Una clave SSH con frase sigue siendo más segura.
- Sin contraseña guardada, SSH la pide, y la vista de archivos usa esa conexión ya iniciada mediante un socket en `~/.ssh/bt-*` que dura un minuto después de cerrar la última sesión.
- Si no la guardaste, abrí primero su terminal y después los archivos.

## Actualizaciones

- Una vez por día BloodyTerm le pide a GitHub la lista de archivos de la última versión, y baja el de tu equipo si es más nueva. No se envía nada sobre vos ni sobre tus sesiones; GitHub ve tu dirección de red y que pregunta BloodyTerm, como con cualquier página. Se apaga en Configuración > Acerca de.
- La lista está firmada con una clave que no está en GitHub, y dice el tamaño y el SHA-256 de cada archivo. Sin una firma válida, con un archivo que no coincide o con una versión que no es más nueva, no se instala nada. En macOS, además, la app tiene que estar firmada por el mismo desarrollador. No se puede hacer pasar una versión vieja por una actualización.
- La firma (Ed25519) se comprueba con la criptografía de Blood, que no está auditada. Se suma a HTTPS, que lo hace la `libcurl` del sistema; no lo reemplaza.
- Si GitHub te ocultara una versión nueva, BloodyTerm no podría saberlo.

## Tus datos

Las grabaciones quedan en la carpeta `logs` de los datos, salvo que elijas otra; no se borran solas.

Las sesiones están en `hosts.json`, lo que se deja afuera al sincronizar en `sync.json`, los botones en `buttons.json` (sin cifrar: no guardes contraseñas en ellos) y la configuración en `settings.json`, dentro de `~/Library/Application Support/BloodyTerm` (macOS), `~/.local/share/bloodyterm` (Linux) o `%LOCALAPPDATA%\BloodyTerm` (Windows).

Una actualización ya bajada espera en `updates`, y `update.json` guarda cuándo buscó por última vez.

`BLOODYTERM_DATA` cambia esa carpeta. No hay telemetría.
