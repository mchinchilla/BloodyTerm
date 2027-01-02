[← Volver al README](../README.es.md) · [English](files.md) · **Español**

# Archivos

## Archivos

Dos paneles, este equipo y el remoto. Navegar, subir y bajar archivos y carpetas enteras, crear, renombrar y borrar, ver el progreso y detener. La casilla marca; el nombre de una carpeta la abre.

Nunca reemplaza un archivo sin preguntar, y una copia cortada nunca deja un archivo a medias con el nombre bueno. En este equipo borrar es mover a la Papelera (en Linux, con `gio`); en el servidor es definitivo. Si algo no puede ir a la Papelera, por ejemplo porque no entra o está en una carpeta de red de Windows, avisa y no lo borra.

## Arrastrar y soltar

Arrastrá una fila al otro panel para subirla o bajarla. Si está marcada, va con todo lo marcado. El panel donde va a caer se ilumina, y Esc cancela.

![Dos archivos marcados, camino al servidor](screenshots/drag.png)

También podés arrastrar archivos y carpetas desde el Finder, desde el Explorador de archivos en Windows o desde el administrador de archivos en Linux, al panel del servidor: se suben a la carpeta que esté abierta ahí.

En macOS también anda al revés: arrastrá del panel del servidor hacia afuera de la ventana y soltá en una carpeta del Finder. La bajada empieza al soltar, y el avance se ve en BloodyTerm. Mientras dura, en la carpeta aparece un archivo terminado en `.bloodyterm-part`. Si el nombre ya existe, el Finder elige otro, como `index 2.html`.

Funciona igual que los botones Subir y Bajar: siempre copia, el original se queda, y pregunta antes de reemplazar un archivo.

En Windows, arrastrá del servidor a una carpeta del Explorador de archivos o al escritorio. Los archivos primero se bajan a una carpeta temporal, con el avance en BloodyTerm; después el Explorador los copia de ahí y la carpeta temporal se borra. Mientras tanto ocupan el doble. Dejá BloodyTerm abierto hasta que termine. Otros programas pueden no aceptarlos.

En Linux es igual: al soltar, los archivos primero se bajan a `~/.cache/bloodyterm`, y recién entonces se le avisa al otro programa, así que tarda un momento en reaccionar. Lo que quedó ahí se borra la próxima vez que arrastres, pasada una hora. Necesita X11 o XWayland, que trae casi cualquier escritorio.

## FTP y FTPS

Se eligen al crear la sesión, o se escriben en ⌘N: `ftp://usuario@equipo`, `ftps://equipo:990`. No tienen terminal: abrir la sesión muestra sus archivos, con lo mismo que por SFTP.

El cifrado puede empezar después de saludar (lo normal, puerto 21) o desde el principio (puerto 990). Sin usuario entra como anónimo; con usuario hay que guardar la contraseña en la sesión.

## Seguir copias cortadas

Si se corta la conexión, vuelve a entrar y sigue desde donde quedó. También después de cerrar la app, si se copia otra vez el mismo archivo.

Lo ya copiado se guarda como `nombre.….bloodyterm-part` y sólo se sigue si el original no cambió; si cambió, empieza de nuevo.

Detener borra ese resto; descartar una copia cortada, o que el original cambie, lo deja en la carpeta y hay que borrarlo a mano. Los archivos de menos de 1 MB se copian enteros otra vez.

## Fechas y copias repetidas

Las copias conservan la fecha del original. Al copiar otra vez una carpeta se saltan los archivos con igual tamaño y fecha, y sólo se pregunta por los distintos.

Si un servidor no deja poner la fecha, BloodyTerm anota con cuál quedó cada archivo que subió, en la carpeta `dates` de los datos, y sólo lo vuelve a copiar si cambió de algún lado.

Si el servidor ni siquiera dice la fecha, copia todo cada vez.

## Sincronizar carpetas

En un solo sentido, de este equipo al servidor o al revés. Primero compara por tamaño y fecha y muestra qué va a copiar, reemplazar y dejar como está.

Borrar lo que sobra es aparte y viene apagado; no se ofrece si el origen está vacío o tiene nombres ilegibles, ni si el destino es una carpeta personal, y no se hace si falló alguna copia.

Los nombres que sólo cambian en mayúsculas o en cómo está escrita la tilde se dejan como están.

## Dejar afuera al sincronizar

Patrones separados por comas, como `.git/, node_modules/, *.log`. Lo que coincide no se copia ni se borra de ningún lado, y la carpeta que lo tenga adentro no se borra entera.

Un nombre vale a cualquier altura; con `/` adelante o en el medio, desde la carpeta que se sincroniza; con `/` al final, sólo para carpetas. `*` es cualquier cosa y `?` una letra. No hay `**` ni `!`, y si los escribís avisa.

Se puede pegar un `.gitignore` entero. Cada sesión guardada recuerda los suyos.

## Permisos

Se ven en la lista y se cambian con casillas o con el número, en los dos lados y en varios archivos a la vez. Con archivos distintos, lo que no tocás queda como estaba en cada uno.

No sigue enlaces, y conserva setuid, setgid y sticky; si el servidor los saca, avisa. En una carpeta podés elegir si cambia sólo ella o también todo lo de adentro, y ahí si va a todo, sólo a las carpetas o sólo a los archivos.

Aplicado a todo, a un archivo sólo se le da ejecutar si alguien ya podía, como la `X` de `chmod`. Si lo detenés a la mitad, avisa que una parte ya cambió.

## Navegar mientras copia

Podés entrar en otras carpetas del servidor y agregar copias sin esperar. Usa una segunda conexión, que se abre sólo si navegás durante una copia y se cierra al terminar.

Si el servidor no acepta otra, avisa y la carpeta se abre cuando termina la copia en curso; no vuelve a intentarlo hasta reconectar. Crear carpetas, renombrar, borrar y cambiar permisos en el servidor esperan su turno en la cola.
