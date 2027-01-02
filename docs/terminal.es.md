[← Volver al README](../README.es.md) · [English](terminal.md) · **Español**

# Terminal

Pestañas, paneles divididos, búsqueda, paleta de comandos, 11 temas y los que armes vos, JetBrains Mono con los íconos de Nerd Fonts para los prompts (o cualquier letra instalada, del tamaño que quieras), restaurar la sesión.

La interfaz viene en inglés; en Configuración se puede elegir español, portugués de Brasil, francés o alemán.

Configuración > Acerca de muestra la versión, con un botón para copiarla al avisar de un problema. También se abre desde la paleta y, en macOS, desde el menú BloodyTerm.

Los atajos de esta página son los de macOS. En Windows y Linux, abrí la paleta de comandos con Ctrl+Shift+P y buscá la acción; le podés poner un atajo en Configuración > Atajos.

## Actualizaciones

Una vez por día, y a los 20 segundos de abrir si ya toca, BloodyTerm busca en GitHub si hay una versión nueva. Si la hay la baja, y aparece "Reiniciar para actualizar" al final de la barra lateral y en Configuración > Acerca de. No se instala nada hasta que lo elijas: ahí se cierra, preguntando antes si hay algo corriendo, se instala y se vuelve a abrir con tus pestañas. Lo que estaba corriendo en ellas termina, igual que al salir.

- Con otras ventanas de BloodyTerm abiertas te pide que las cierres primero.
- Si no se puede instalar, se vuelve a abrir la versión que tenías y te avisa. Si se repite, instalá la nueva encima a mano.
- Con el `.deb`, o si BloodyTerm está en una carpeta donde no podés escribir, sólo te avisa y abre la página para bajarla.
- "Buscar actualizaciones", en la paleta o en Acerca de, busca en el momento. En Acerca de se apaga la búsqueda diaria.

Cómo se comprueba cada descarga está en [Seguridad y tus datos](security.es.md#actualizaciones).

## Si falla la placa de video

En Windows, si la placa de video se niega a dibujar la ventana, como pasa con algunos controladores de máquinas virtuales, la dibuja el procesador. Acerca de lo dice. Es más lento con mucho texto; actualizar el controlador de la placa puede arreglarlo.

## Copiar y pegar

Seleccionar un texto lo copia, y el clic derecho pega. Para copiar sólo cuando vos quieras, apagá Configuración > Comportamiento > Copiar al seleccionar: entonces el clic derecho copia si hay algo seleccionado, y si no, pega. Si preferís que el clic derecho no haga nada, apagá "El clic derecho copia o pega", en el mismo lugar.

En Windows y Linux, Ctrl+C copia si hay algo seleccionado y quita la selección; si no, interrumpe el programa, como siempre. Por eso, con algo seleccionado en pantalla, hace falta un segundo Ctrl+C para interrumpir. Ctrl+Shift+C siempre copia, y Ctrl+V o Ctrl+Shift+V pegan. En macOS son ⌘C y ⌘V, y ⌃C siempre interrumpe.

## Velocidad y uso del procesador

Mientras no pasa nada la ventana duerme hasta que se aprieta una tecla o un programa escribe algo. Lo que usa el procesador entonces es el cursor que titila, porque cada paso vuelve a dibujar la ventana: se detiene, encendido, a los 10 segundos sin actividad. Para gastar lo mínimo, apagá "Cursor que titila" en Configuración.

En un equipo o una máquina virtual sin placa de video, todo lo dibuja el procesador, así que ahí se nota al apagarlo.

## Acentos en macOS

Mantené una letra apretada y elegí con su número, las flechas o el mouse, como en cualquier otra app: la letra se reemplaza, no se duplica.

Funciona en la terminal, también en programas que esconden el cursor, y en todos los campos. Las letras sin acentos se repiten, y en Configuración > Comportamiento se puede hacer que se repitan todas.

La letra se reemplaza mandando un Borrar y después la acentuada. Un programa que use Borrar para otra cosa podría comportarse distinto.

<img src="screenshots/accents.png" width="440" alt="El menú de acentos sobre una terminal">

## Botones

Comandos guardados en una barra debajo de los paneles. Un clic envía el comando a la sesión, o a todo el grupo si estás escribiendo en varias; clic derecho o el lápiz lo editan.

Admiten varios renglones, dejar el comando sin Enter y preguntar antes de enviar. Cada uno aparece en la paleta y puede tener su atajo en Configuración. No se envían a una sesión cerrada ni a una que todavía no entró.

Un botón también puede correr un script; en ese caso, solo en el panel que estás usando.

## Escribir en varias sesiones

⇧⌘I manda lo que escribas o pegues a todas las sesiones SSH abiertas, y ⌃⌘I a los paneles de la pestaña. Una franja roja dice a cuántas va; ahí se quita un panel o se detiene.

Una sesión nueva no entra sola al grupo, y una que todavía pide la contraseña ni recibe ni reparte lo que escribas. Nunca queda encendido al reabrir.

## Ventana de comandos

⇧⌘E abre una franja abajo para escribir un comando con calma y mandarlo con Enter a la sesión que estás mirando o a todas; se elige con el botón de la izquierda, que en rojo dice a cuántas va.

"Todas" son todas las terminales abiertas en la ventana, también las de este equipo; las cerradas y las que todavía piden la contraseña no reciben nada.

⇧Enter o ⌃Enter agregan un renglón, las flechas arriba y abajo traen lo ya mandado, y Esc vuelve a la terminal. Varios renglones van juntos, como un pegado.

Lo escrito y lo ya mandado no se guardan en el disco, y "todas" se apaga al cerrar BloodyTerm.

## Registro de sesión

⇧⌘L graba el panel como texto en un archivo que sólo puede leer tu usuario; un punto rojo lo señala. En Configuración se puede grabar toda sesión SSH y elegir la carpeta. Guarda lo que aparece en pantalla, no las teclas.

De un programa de pantalla completa (`vim`, `less`, `man`, `tmux`) queda sólo un aviso. Si la sesión se corta y vuelve, sigue en el mismo archivo.

## Historial y registro de cada sesión

En la página "Terminal" del formulario de una sesión SSH, telnet o serie se elige cuántas líneas recuerda (de 100 a 200000; vacío es lo que dice Configuración) y si se graba al conectar, en qué archivo y si va con sus colores.

El nombre acepta los reemplazos de SecureCRT, por ejemplo `~/registros/%F/%S %Y-%M-%D.log`; vacío es un archivo nuevo cada vez. Si el archivo ya existe, agrega al final: nunca lo borra.

También puede poner la hora en cada línea (no si va con colores) y empezar un archivo nuevo a medianoche: si el nombre no lleva la fecha, se la agrega.

Dos paneles de la misma sesión no se mezclan: el segundo graba en `nombre (2).log`. Si el nombre no sirve en este equipo, como `C:\...` en una Mac, graba en la carpeta de siempre y lo avisa.

El historial nuevo vale desde la próxima pestaña que abras. Empieza a grabar al abrir la conexión, así que incluye el pedido de contraseña.

En SSH lo que escribís ahí no aparece en pantalla y no queda grabado; en telnet y serie depende de si el otro equipo lo muestra.
