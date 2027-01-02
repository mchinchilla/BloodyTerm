<div align="center">

<img src="brand/bloodyterm-icon-256.png" width="128" alt="">

# BloodyTerm

Terminal nativa con sesiones SSH y transferencia de archivos por SFTP y FTP, escrita en [Blood](https://blood-lang.org).

[English](README.md) · **Español**

[**Descargar**](https://github.com/mchinchilla/BloodyTerm/releases/latest) · [Documentación](#documentación) · [Atajos](#atajos) · [Qué falta](#qué-falta)

</div>

![Dos paneles de una sesión SSH, con las sesiones guardadas a la izquierda y los botones abajo](docs/screenshots/terminal-es.png)

La idea es cubrir lo que hacen SecureCRT y SecureFX. **Esta es la primera etapa**, y abajo está [lo que falta](#qué-falta).

## Descargar

Bajala de la [última versión](https://github.com/mchinchilla/BloodyTerm/releases/latest).

| Tu equipo | Archivo |
|---|---|
| Mac con Apple Silicon, macOS 15 o posterior | `macos-arm64.dmg` |
| Mac con Intel, macOS 15 o posterior | `macos-universal.dmg` |
| Windows 10 (1809 o posterior) u 11 | `windows-x64-setup.exe` |
| Windows 11 en ARM | `windows-arm64-setup.exe` |
| Ubuntu 22.04, Debian 12 o posteriores | `linux-x64.deb` o `linux-arm64.deb` |
| Otro Linux con escritorio, de 2022 o posterior | `linux-x64.AppImage` o `linux-arm64.AppImage` |

- **macOS**: firmada y notarizada por Apple.
- **Windows**: se instala para tu usuario, sin permisos de administrador. Los instaladores todavía no están firmados, así que Windows puede mostrar "Windows protegió su PC": "Más información" y después "Ejecutar de todas formas".
- **Linux**: `sudo apt install ./BloodyTerm-*.deb`. El AppImage no se instala: `chmod +x` y se abre. Guardar contraseñas necesita `secret-tool` (`libsecret-tools` o `libsecret`) y un llavero como GNOME Keyring o KWallet; elegir archivos, `zenity` o `kdialog`.

Desde la 0.1.18 se actualiza sola: una vez por día busca si hay una versión nueva, la baja y espera a que elijas "Reiniciar para actualizar". [Cómo funciona](docs/terminal.es.md#actualizaciones).

## Funciones

**Terminal** · [detalles](docs/terminal.es.md)

- Pestañas, paneles divididos, búsqueda, paleta de comandos y restaurar la sesión.
- 11 temas y los que armes vos, y JetBrains Mono con los íconos de Nerd Fonts, o cualquier letra instalada.
- Botones con comandos guardados, y escribir en varias sesiones a la vez.
- Seleccionar copia, salvo que lo apagues.
- Registro de la sesión en un archivo.
- En macOS, mantené una letra para elegir su acento: se reemplaza, no se duplica.
- En inglés, español, portugués de Brasil, francés y alemán.

**Conexiones** · [detalles](docs/connections.es.md)

- SSH, Telnet y puerto serie, con sesiones guardadas por carpeta.
- Claves, equipos de salto, túneles y tu `~/.ssh/config`.
- Reconexión automática.
- Contraseñas guardadas, en el Llavero de macOS, el Administrador de credenciales de Windows o el llavero de Linux.
- Importar las sesiones SSH2 de SecureCRT.

**Archivos** · [detalles](docs/files.es.md)

- Dos paneles por SFTP, FTP y FTPS, con carpetas enteras.
- Arrastrar y soltar entre los paneles, y con el Finder, el Explorador de archivos o el administrador de archivos de Linux, en los dos sentidos.
- Las copias cortadas siguen desde donde quedaron.
- Sincronizar carpetas en un sentido, con exclusiones.
- Permisos, en los dos lados y en varios archivos a la vez.

**Scripts** · [detalles](docs/scripts.es.md)

- Python 3 con el objeto `crt` de SecureCRT.
- Se graban de lo que escribís, y corren desde un botón o al conectar.

![Transferir archivos: este equipo a la izquierda y el servidor a la derecha](docs/screenshots/files-es.png)

### Según el sistema

| | macOS | Windows | Linux |
|---|:---:|:---:|:---:|
| Terminal, SSH y SFTP | ✓ | ✓ | ✓ |
| Contraseñas guardadas | ✓ | ✓ | ✓ |
| Arrastrar entre los paneles | ✓ | ✓ | ✓ |
| Arrastrar y soltar con el administrador de archivos del sistema | ✓ | ✓ | ✓ |
| Reconexión automática | ✓ | ✓ | ✓ |
| Telnet y puerto serie | ✓ | ✓ | ✓ |
| FTP y FTPS | ✓ | ✓ | ✓ |
| Scripts | ✓ | ✓ | ✓ |

El uso diario fue sólo en macOS con Apple Silicon. Windows es nuevo: cada cambio se prueba ahí en forma automática, pero nadie lo usó todavía con servidores reales. Linux es más nuevo todavía: cada cambio se prueba ahí en forma automática, en una pantalla virtual, pero nadie lo usó en un escritorio real. [Qué se probó](docs/development.es.md#qué-se-probó).

## Documentación

| Página | De qué trata |
|---|---|
| [Terminal](docs/terminal.es.md) | Acentos, botones, ventana de comandos, registro, escribir en varias sesiones |
| [Conexiones](docs/connections.es.md) | Sesiones guardadas, SSH, Telnet, puerto serie, contraseñas, importar de SecureCRT |
| [Archivos](docs/files.es.md) | SFTP, FTP, arrastrar y soltar, seguir copias, sincronizar, permisos |
| [Scripts](docs/scripts.es.md) | El objeto `crt`, grabar scripts, scripts al conectar |
| [Seguridad y tus datos](docs/security.es.md) | Qué se cifra, dónde quedan las contraseñas y la configuración |
| [Desarrollo](docs/development.es.md) | Compilar, probar, agregar un idioma, publicar |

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

## Qué falta

- Cambiar el dueño; varias copias a la vez.
- Rlogin; Zmodem y similares; usuario y contraseña automáticos en telnet; pausas entre renglones al pegar en un puerto serie.
- En los scripts: `Screen.Print`, casi todas las opciones generales de `crt.Config`, y los de VBScript o JScript.
- Varias barras de botones; pausas entre comandos; importar los botones de SecureCRT; en el registro, pisar el archivo anterior al conectar.
- En Windows, una sesión con su propio `LocalCommand` en `~/.ssh/config` no se reconecta sola, y mientras pide una contraseña no se distingue de una abierta: ahí no escribas en varias a la vez ni uses botones.
- Sincronizar en los dos sentidos a la vez.
- De SecureCRT no se importan las contraseñas, las claves, los firewalls ni los túneles, ni las sesiones que no son SSH2, ni su historial y registro.
- En FTP: modo activo, proxy, certificados de cliente, y elegir otra codificación para servidores que no usan UTF-8. Algunos servidores no dicen qué archivos son enlaces, no dicen la fecha, no dejan cambiar permisos o no muestran los archivos ocultos.

## Seguridad

- **Un script es un programa**: puede hacer en este equipo todo lo que puede tu usuario. Leelo antes de correrlo.
- **Telnet no cifra nada**, ni la contraseña. **FTP sin cifrado** manda la contraseña y los archivos a la vista.
- El cifrado y la autenticación de SSH los hace el **OpenSSH del sistema**, no Blood.
- Las contraseñas guardadas van al Llavero de macOS, al Administrador de credenciales de Windows o al llavero de Linux, nunca a un archivo de BloodyTerm.
- No hay telemetría. Una vez por día le pregunta a GitHub cuál es la última versión, y eso se puede apagar.

Más en [Seguridad y tus datos](docs/security.es.md).

## Compilar

Necesita Blood 0.0.27 y OpenSSH.

```sh
blood pkg fetch
blood build bloodyterm.main -o build/bloodyterm
./build/bloodyterm
```

Instalar, probar y publicar está en [Desarrollo](docs/development.es.md).

## Créditos y licencias

BloodyTerm parte de [Vein](https://github.com/DevModee/Vein), de DevModee (MIT), de donde salen la ventana, las pestañas, los paneles y los temas. Lo nuevo son las sesiones, la integración con SSH, el cliente SFTP y la vista de archivos.

[MIT](LICENSE), con el copyright de DevModee por el código de Vein. Las letras [JetBrains Mono](https://github.com/JetBrains/JetBrainsMono), con los íconos de [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts), y Vein Sans (basada en Google Sans Flex) son OFL 1.1; sus licencias están en `assets/fonts`. En Windows incluye [curl](https://curl.se), con su propia licencia. El ícono es propio: está en `brand` y lo dibuja `scripts/icon.sh`.
