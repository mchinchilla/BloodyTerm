# Pruebas en Windows ARM64 con Parallels

Lista de lo que hay que probar en la Mac mini, en la máquina virtual de Windows 11 ARM64. Sirve para lo que las máquinas de GitHub no cubren: un Windows de uso diario, contra servidores reales, con una persona o un agente mirando la pantalla.

## Qué está comprobado y qué falta

| Qué | x64 (GitHub) | ARM64 (GitHub) |
| --- | --- | --- |
| Compilar y armar el instalador | Sí | Sí |
| Instalar, abrir, escribir en la terminal, desinstalar | Sí | Sí |
| Subir, bajar, reemplazar, renombrar, borrar, carpetas, seguir una copia cortada (`src/windows_copy_tests.blood`) | Sí, contra el `sftp-server` de Git | No corre ahí |
| Conectarse por SSH desde BloodyTerm y ver los archivos | Sí, con clave y contra el OpenSSH de Windows | Sí, igual que en x64 |
| SSH y archivos con contraseña guardada, y qué pasa si está mal | Sí, contra el OpenSSH de Windows | Sí, igual que en x64 |
| SSH y archivos contra un servidor Linux | **Falta** | No corre ahí. Hecho a mano con la 0.1.18, contra Debian en un contenedor |

Los scripts necesitan Python 3.9 o más nuevo instalado. `scripts/scripts-test.ps1`, que corre dentro de `setup-test.ps1`, los prueba contra un servidor telnet de esta misma máquina.

## Antes de empezar

1. **Instantánea de la máquina virtual**, para poder volver atrás. En la Mac mini:

   ```sh
   prlctl list -a
   prlctl snapshot "NOMBRE DE LA VM" -n antes-de-bloodyterm
   ```

2. **Acceso**, si las pruebas se manejan desde otra computadora: activar Ajustes del Sistema > General > Compartir > Sesión remota en la Mac mini, y copiarle la clave con `ssh-copy-id usuario@equipo`. Estas dos órdenes manejan Windows desde macOS; `exec` puede no estar en todas las ediciones de Parallels:

   ```sh
   prlctl exec "NOMBRE DE LA VM" --current-user cmd /c ver
   prlctl capture "NOMBRE DE LA VM" --file pantalla.png
   ```

3. **El instalador de `main`**, de la última corrida en verde. Se baja con `gh` en la Mac mini y se pasa a Windows por la carpeta compartida:

   ```sh
   gh run list -R mchinchilla/BloodyTerm --workflow windows.yml --branch main --status success --limit 1
   gh run download NÚMERO -R mchinchilla/BloodyTerm -n setup-arm64
   ```

   Anotar el número de la corrida y el commit. El número de versión sólo cambia al publicar: puede ser el mismo aunque traiga cambios posteriores.

4. **Un servidor Linux de prueba** con una cuenta que entre con clave y otra que entre con contraseña. Usar una carpeta nueva y vacía para las copias; nunca una con datos que importen.

> **`scripts/setup-test.ps1` es para máquinas descartables.** Reemplaza la configuración y las claves del servidor OpenSSH de Windows, agrega un equipo a `~/.ssh/config`, crea y borra una cuenta de Windows (`bt-saved`), cierra procesos y al final desinstala BloodyTerm. En esta máquina virtual sólo se corre con la instantánea hecha, y volviendo a ella al terminar.

## Pruebas

De cada una: anotar si pasó, y si no, qué se esperaba, qué pasó y una captura. En las capturas no tienen que verse direcciones, usuarios ni nombres de servidores reales si van a subirse al repositorio, que es público.

### 1. Instalar y actualizar

- [ ] Instalar la última versión publicada, abrirla y cambiar el tamaño de letra de la terminal a 17.
- [ ] Instalar encima el instalador nuevo. Tiene que conservar la configuración y el tamaño 17, y la letra tiene que pasar de Maple Mono a JetBrainsMono Nerd Font.
- [ ] El programa es ARM64 y no emulado: en el Administrador de tareas > Detalles, columna Arquitectura.
- [ ] No pide permisos de administrador.

### 2. Terminal

- [ ] Abre PowerShell y responde al teclado; probar también `cmd` y, si hay una distribución instalada, WSL.
- [ ] Letras con tilde, `ñ`, `@`, `\`, `{` y `}` con el teclado que se use a diario.
- [ ] Copiar y pegar, incluido un texto de varias líneas, que tiene que pedir confirmación.
- [ ] Dividir paneles, cambiar el tamaño de la ventana y maximizar: el texto se reacomoda y nada queda cortado.
- [ ] Un programa de pantalla completa, por ejemplo `vim` o `htop` por SSH, se dibuja bien y al salir deja la terminal como estaba.
- [ ] Con la pantalla a 100 % y a 200 %, los botones de la ventana y las pestañas quedan alineados.

### 3. Letra y temas

- [ ] En una instalación limpia, la letra es JetBrainsMono Nerd Font a 14.
- [ ] Un prompt con íconos (oh-my-posh o starship) se ve sin cuadros ni signos de pregunta. En cursiva los íconos todavía no salen: es sabido.
- [ ] En Configuración > Terminal no aparece el interruptor de ligaduras: en Windows están siempre activas.
- [ ] Crear un tema, ponerle nombre, cambiar un color, pasar a otro tema y volver: el cambio sigue. Cerrar y abrir el programa: también.
- [ ] Borrar el tema: vuelve a Vein.

### 4. SSH, contra el servidor Linux

- [ ] Conectar con clave, desde "Connect to…" y desde una sesión guardada.
- [ ] Un equipo definido en `~/.ssh/config` aparece en la lista y conecta.
- [ ] Un servidor nuevo muestra su huella y pregunta antes de seguir.
- [ ] Conectar con contraseña: la pide en la terminal y no la muestra.
- [ ] Una contraseña equivocada da un error claro y no cierra el programa.
- [ ] Guardar la contraseña en la sesión: conecta sin preguntar, y también después de cerrar y abrir el programa. En el Administrador de credenciales, Credenciales de Windows, aparece como `BloodyTerm:usuario@equipo:puerto`.
- [ ] Guardar una equivocada: se prueba una sola vez y después pregunta en la terminal.
- [ ] Con la contraseña guardada y un servidor nuevo, la huella se pregunta igual en la terminal.
- [ ] "Olvidar contraseña" y borrar la sesión la quitan del Administrador de credenciales.
- [ ] Una sesión con túnel: el puerto local responde.
- [ ] A través de un equipo de salto.
- [ ] Cortar la red de la máquina virtual con la sesión abierta: avisa que terminó y Enter vuelve a conectar.
- [ ] Al abrir la sesión o los archivos no parpadea ninguna ventana negra.

### 5. Archivos, contra el servidor Linux

- [ ] En una sesión con clave, la vista de archivos muestra los dos lados.
- [ ] En una sesión con contraseña guardada, también. Con una equivocada lo dice y no se queda esperando.
- [ ] En una sesión con contraseña escrita a mano **no** puede entrar, porque en Windows OpenSSH no comparte la conexión. Tiene que decirlo con un mensaje que se entienda, sin quedarse esperando.
- [ ] Subir y bajar: un archivo vacío, uno chico y uno de más de 100 MB. Comparar las sumas:

  ```powershell
  Get-FileHash archivo -Algorithm SHA256
  ```

  ```sh
  sha256sum archivo
  ```

- [ ] Subir y bajar una carpeta con subcarpetas, una vacía, y nombres con espacios, tildes y `ñ`.
- [ ] Copiar sobre un archivo que ya existe: pregunta. Responder que no lo deja igual; responder que sí lo reemplaza.
- [ ] Bajar sobre un archivo abierto en otro programa, por ejemplo Excel: avisa y no deja el original dañado.
- [ ] Cortar la red a mitad de un archivo grande, reconectar y seguir: continúa desde donde quedó y la suma coincide.
- [ ] Nombres que Windows no admite: uno como `a:b` no se lista, y la vista avisa que hay nombres ocultos. Con uno reservado, como `con.txt`, el programa no hace nada especial: anotar qué pasa al bajarlo.
- [ ] Renombrar, crear una carpeta y borrar, de los dos lados.
- [ ] Sincronizar una carpeta; repetirlo no tiene que copiar nada.

### 6. Uso largo

- [ ] Dejar una sesión abierta una hora, con la máquina virtual en pausa un rato, y volver.
- [ ] Mostrar mucho texto de golpe, por ejemplo un registro de 100 MB con `cat`: sigue respondiendo.

### 7. Desinstalar

- [ ] Desaparece el programa. Las sesiones y la configuración quedan en `%LOCALAPPDATA%\BloodyTerm`.

### 8. La prueba automática, opcional

Con la instantánea hecha y PowerShell 7 como administrador, en una copia del repositorio:

```powershell
./scripts/setup-test.ps1 -Setup RUTA\AL\INSTALADOR.exe -Shots capturas
```

Mientras corre no hay que tocar el teclado ni el mouse. Mirar las capturas `ssh.png` y `files.png` aunque termine bien. La de `fonts.png` supone la pantalla de las máquinas de GitHub, así que puede no mostrar la lista. Después, volver a la instantánea:

```sh
prlctl snapshot-list "NOMBRE DE LA VM"
prlctl snapshot-switch "NOMBRE DE LA VM" --id "{IDENTIFICADOR}"
```

## Resultados

Una fila por vuelta.

| Fecha | Commit | Windows | Pasaron | Fallaron | Notas |
| --- | --- | --- | --- | --- | --- |
| 2027-01-01 | `fd45c79`, instaladores 0.1.15 a 0.1.17 | 11 Pro 26200 ARM64 | Velocidad (sin placa de video), doble clic en la barra | No abre con el video de Parallels | Incompleta: [informe](resultados-windows-parallels-2027-01-01.md) |
| 2027-01-02 | `df1167a`, instalador 0.1.18 | 11 Pro 26200 ARM64 | Secciones 1 a 7 salvo lo anotado; la 8 en varias corridas | Mover a la Papelera | Sin probar: WSL, teclado físico, oh-my-posh o starship. [Informe](resultados-windows-parallels-2027-01-01.md#segunda-vuelta-2027-01-02-versión-0118-df1167a) |

## Correr el CI en esta máquina

No conviene registrarla como máquina propia de GitHub Actions: el repositorio es público y el flujo `windows` también corre con pull requests, así que código de cualquiera podría ejecutarse en ella. Es más seguro bajar el instalador y probarlo con esta lista.
