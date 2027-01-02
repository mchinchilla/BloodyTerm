[← Volver al README](../README.es.md) · [English](development.md) · **Español**

# Desarrollo

## Compilar

Necesita Blood 0.0.27 y OpenSSH (`ssh` en el PATH). En Ubuntu 24.04 o Debian 13, `sh scripts/linux-deps.sh` instala lo demás; después se compila con `BLOOD_CC=clang-19`.

En Windows también necesita `libcurl`: `scripts\curl.ps1 -Arch x64` (o `arm64`) la baja y la compila, sólo con FTP y con el cifrado de Windows. Corrélo en la misma consola de Visual Studio donde vayas a compilar BloodyTerm.

    blood pkg fetch
    blood build bloodyterm.main -o build/bloodyterm
    ./build/bloodyterm

`scripts/install.sh` compila e instala para tu usuario en macOS o Linux; con `--uninstall` lo quita.

## Antes de mandar un cambio

    blood check
    blood lint
    blood test

Las pruebas de copiar, seguir y sincronizar también pueden correr contra un servidor FTP; está explicado en `src/sftp_tests.blood`.

## Qué se probó

El uso diario fue sólo en macOS con Apple Silicon; la mitad para Intel sólo se probó con Rosetta.

En Windows, x64 y ARM64, cada cambio se compila, instala, abre, recibe teclas y se conecta por SSH, con clave y con contraseña guardada, a un servidor de la misma máquina, también después de un corte, en forma automática; la copia de archivos se prueba en x64. Arrastrar entre los paneles, y desde y hacia el Explorador de archivos, se prueba en las dos, igual que renombrar y llevar y traer una carpeta por FTPS. Copiar y seguir copias por FTP se prueba en x64.

Telnet se prueba ahí en las dos, contra un servidor de la misma máquina: escribir, Break, cambiar el tamaño, un corte y un cierre. El puerto serie se probó a mano en x64 con dos puertos virtuales conectados entre sí (com0com), y en ARM64 sólo con un puerto que no existe; nunca con un adaptador de verdad.

Los scripts se prueban ahí en los dos, contra ese servidor telnet y por SSH: leer el texto exacto, teclas, portapapeles, pestañas, registro de sesión, cuadros, grabar, detener y correr al conectar. Elegir un archivo desde un script no se probó en Windows.

Nadie lo usó todavía ahí con servidores reales; ahí OpenSSH no comparte conexiones, así que los archivos no pueden usar una contraseña ya escrita en la terminal: guardala en la sesión.

Hace falta OpenSSH 8.4 o posterior; un Windows 10 sin actualizar trae uno más viejo.

En Linux, x64 y ARM64, cada cambio se compila y se prueba en Ubuntu 24.04, también copiando por FTP. El `.deb` y el AppImage, hechos en Ubuntu 22.04, se instalan y se abren en 22.04 y 24.04, en una pantalla virtual (X11): escribir con acentos, seleccionar y pegar, SSH con clave, con contraseña guardada y con una escrita en el cuadro, la reconexión, un puerto serie que no es de verdad, Telnet, los scripts, elegir un archivo, importar de SecureCRT, mover archivos a la Papelera, llevar y traer una carpeta por FTPS, y arrastrar archivos en los dos sentidos con Thunar. Los de ARM64 se probaron también a mano en Debian 13 y Fedora 43, y arrastrar con un administrador de archivos hecho con Qt (PCManFM-Qt).

Nadie lo usó todavía en un escritorio Linux real, ni con una placa de video real, y arrastrar no se probó con programas de Wayland. Importar de SecureCRT se probó con sesiones inventadas. Elegir archivos se prueba con `zenity` y con el cuadro propio de KDE (`kdialog` con Plasma 5, y a mano con Plasma 6), pero no dentro de un escritorio KDE completo. Se abre por X11 o XWayland, y por Wayland sólo si no hay X11 o con `BLOODYTERM_WAYLAND=1`: ahí GNOME no le pone barra de título y no se arrastran archivos con otros programas. En Linux no hay soporte para lectores de pantalla.

La velocidad se midió a mano para la 0.1.16, en una Mac con Apple Silicon y en Linux ARM64 sin placa de video: mostrar 58 MB de texto en la Mac pasó de 105 segundos a 0,4. En Windows se midió para la 0.1.17 en las máquinas de GitHub, que no tienen placa de video: suele ser más rápida que la 0.1.16 con mucho texto, pero varía mucho entre mediciones. No se midió en una computadora real con Windows, y las pruebas automáticas no la controlan.

Actualizarse se prueba en Windows x64 y ARM64, y en Linux con el AppImage: un programa de antes encuentra esta versión en un servidor de la misma máquina, la baja, se cierra, la instala y la vuelve a abrir; en Windows, también una que no se puede instalar. En macOS se probó a mano para la 0.1.18, junto con archivos cortados, cambiados o firmados por otro. En Windows, una placa de video que rechaza los sombreadores se imita con una biblioteca (`scripts/broken-card.c`).

Para comparar versiones en Windows, x64 y ARM64: `gh workflow run bench.yml -f versions="0.1.16 0.1.17"`; con `-f run=NÚMERO` también mide los instaladores de esa corrida de `windows.yml`. Los números quedan en el registro de la corrida y solo sirven para comparar versiones entre sí.

## Agregar un idioma

El inglés es la clave de cada texto, así que no necesita tabla. Para agregar otro:

1. Copiá `src/lang_es.blood` como `src/lang_XX.blood`, cambiale el nombre a su constante y traducí el segundo texto de cada par. Conservá todos los `{}`.
2. En `src/i18n.blood`, agregá un renglón en `LANGS` y otro en `lookup`.
3. En `src/i18n_tests.blood`, agregá su `check_words`. `blood test` falla si falta un texto o un `{}`.

Después aparece solo en Configuración.

## Publicar

La versión va en `package.blood` y en `src/about.blood`, que es la que muestra la app; `blood test` falla si no coinciden.

`sh scripts/notarize.sh` compila para los dos tipos de Mac, firma, manda todo a notarizar y deja dos imágenes de disco en `build/release` que se abren sin avisos ni `xattr`. Antes, una sola vez, hacen falta un certificado "Developer ID Application" y `xcrun notarytool store-credentials bloodyterm`, que guarda el acceso en el Llavero. Sin eso, `scripts/app.sh` arma la app con una firma que sólo sirve en la misma Mac.

Los instaladores de Windows salen del workflow `windows` de GitHub, como archivos de cada corrida. En una máquina con Windows, `scripts/setup.ps1` arma uno con Inno Setup 6.

Los paquetes de Linux salen del flujo `linux`. `sh scripts/linux-package.sh` los hace para el equipo donde corre.

`sh scripts/publish.sh VERSIÓN COMMIT CARPETA NOTAS` toma los 8 archivos de una carpeta, firma la lista que leen las actualizaciones (`BloodyTerm-update.txt`), publica la versión y comprueba lo que baja cualquiera. La clave está en `~/.bloodyterm-release/update.pem`, con una de repuesto en `spare.pem`: el programa acepta las dos (`KEYS` en `src/update.blood`). **No están en el repositorio, y sin ninguna de las dos las copias instaladas ya no se pueden actualizar solas**: guardá una copia en otro lado.
