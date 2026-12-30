# Guía de uso y recuperación

Para medir una tarea concreta consulta [Actividades](Actividades.md). Para identificar almacenamiento por origen y entender los límites de la atribución de memoria consulta [Sitios web](Sitios.md).

## Interpretar Cambios

En Resumen pulsa **Ver cambios**. Al elegir un período, el resumen, el diagnóstico y el almacenamiento usan esa misma referencia mientras trabajas. Puedes volver a **Anterior** o **Fijada**. Para elegir una fecha concreta, pulsa **Fijar** en Evolución. Solo la referencia fija persiste entre aperturas. Proyectos sigue comparando los tamaños de las sesiones desde que abriste la ventana.

- **Disco ocupado** muestra cuánto bajó el espacio libre. Un valor negativo indica que se recuperó espacio. Si falta la capacidad o cambia entre las dos mediciones, se muestra un guion.
- **Datos de Codex** suma los cambios de las categorías medidas. Una categoría que aparece o deja de figurar se compara con cero en la medición donde está ausente. Abre una fila para ver su explicación y sus opciones. El desglose corresponde a la medición actual. El historial no guarda nombres de archivos.
- **Sin atribuir** es el cambio de disco menos el cambio de Codex. Puede reflejar otras apps, archivos de intercambio y bloques compartidos. El cambio de swap es del sistema completo. La RAM no forma parte de la suma. Una coincidencia temporal no identifica al responsable.

El historial conserva las 576 muestras recientes. De las anteriores guarda como máximo una medición completa por hora de los últimos ocho días, hasta 192 adicionales. No rellena huecos. Para los períodos de 1 hora, 24 horas y 7 días busca la medición completa más cercana al momento objetivo, con tolerancias de 10 minutos, 1 hora y 1 hora respectivamente. Comprueba las dos fechas en pantalla. Si hay errores de inventario o falta una medición compatible, el comparador avisa. La ausencia del índice puede limitar la asignación por proyecto aunque los tamaños por categoría estén disponibles.

## Medir el navegador sin cerrar una sesión

1. Abre **Navegador** y pulsa **Fijar referencia**. Si ya tienes una referencia fija que quieras conservar, anota la hora y usa **Ver evolución** para localizar la medición.
2. Trabaja como de costumbre. Pulsa **Volver a medir** y compara el RSS, el número de procesos y el proceso más grande. **Ver procesos** abre la tabla filtrada y ordenada por RSS. Desactiva el filtro para ver el grupo completo.
3. En **Evolución**, contrasta **Renderizado de Codex** con **RSS** del grupo, **Swap** del sistema y **Libre**. El renderizado ya está incluido en el grupo. Sumarlos duplicaría memoria.
4. Si solo aumenta el RSS, borrar cachés del disco podría no ayudar. Revisa la presión de memoria en Monitor de Actividad y compara de nuevo cuando termine la tarea. Si el disco sigue bajando, abre **Cambios** y revisa qué categorías crecieron.

El filtro reconoce los ejecutables `Codex (Aperitif Renderer)` y `Codex Helper (Renderer)` dentro de los paquetes de ChatGPT o Codex. Los nombres pueden cambiar entre versiones. Un cero indica que el monitor consultó los procesos sin encontrar coincidencias. Un guion indica que falta la medición, que la versión anterior carecía de este desglose o que no se puede calcular la variación.

El RSS representa memoria residente. Varias páginas pueden utilizar un mismo proceso y una página puede requerir varios. También se puede renderizar la interfaz. El monitor no inspecciona URLs, cookies ni el contenido de las páginas. No permite atribuir memoria a una web concreta ni restaurar inicios de sesión.

### Comparar procesos sin volver a recorrer el disco

En **Navegador → Ver procesos**, pulsa **Medir solo procesos**. La hora junto al botón corresponde a la tabla. La hora del pie corresponde al último inventario completo. La lectura rápida evita recorrer carpetas, consultar conversaciones o actualizar el historial de disco. Usa ⌘R para actualizar también el resto de las vistas.

Elige **Mayor RSS** para ordenar por memoria actual o **Mayor aumento** para ver primero las variaciones más altas desde la lectura anterior de procesos. En este segundo orden, los procesos nuevos quedan al final porque carecen de una cifra anterior.

| Indicador | Cómo leerlo |
| --- | --- |
| Mismos procesos | Cambio de RSS de quienes aparecen en ambas lecturas. |
| Nuevos | RSS de procesos que aparecen ahora y estaban ausentes en la lectura anterior. |
| Ausentes | Se resta el último RSS de los procesos que dejaron de aparecer. El valor no mide memoria liberada. |
| Tendencia | El contador muestra cuántas lecturas espaciadas hay. Con cuatro se muestra «Sostenido» o «Sin aviso» según la regla de la sección siguiente, aplicada a ese proceso. |

Por ejemplo, si los mismos procesos crecen 90 MiB, aparecen otros con 120 MiB y desaparece uno que sumaba 50 MiB, la diferencia del grupo es de +160 MiB. La suma puede diferir ligeramente de las cifras redondeadas en pantalla.

La app distingue procesos por identificador, hora de inicio con precisión de segundos y nombre del ejecutable. Es una aproximación. Los datos individuales se conservan en memoria hasta 64 lecturas por renderizador activo. Se descartan cuando deja de aparecer, al salir de la app, si falla la consulta o si hay más de 75 minutos entre lecturas. El historial agregado del navegador es independiente y puede abarcar varias aperturas. Las mediciones rápidas se usan solo en **Procesos**.

### Cuándo aparece «Aumento sostenido»

En **Navegador**, despliega la tendencia para ver la hora, el RSS, el número de procesos y el swap del Mac en cada medición. La variación de la parte superior usa la referencia que elegiste. La tendencia usa su propia ventana reciente y sigue funcionando aunque tengas una referencia fija.

El monitor parte de la medición más reciente y busca hacia atrás cuatro muestras separadas entre 4 y 75 minutos. Con el intervalo de 5 minutos suelen hacer falta unos 15 minutos desde la primera muestra. Pulsar varias veces seguidas actualiza el extremo de la serie. Una muestra sin renderizadores, un dato de procesos ausente, un salto de reloj hacia atrás o un intervalo demasiado largo interrumpen la serie.

La beta muestra el aviso cuando se cumplen las tres condiciones siguientes.

- El RSS aumenta al menos 32 MiB en cada uno de los tres pasos.
- El crecimiento total alcanza al menos 256 MiB y el 15 % del valor inicial.
- No hay una caída de 32 MiB o más entre dos lecturas sucesivas del intervalo, incluidas las lecturas intermedias.

Por ejemplo, con cinco minutos entre muestras, 1.024 → 1.120 → 1.216 → 1.344 MiB activa el aviso. Una serie de 1.024 → 1.024 → 1.024 → 1.344 MiB termina en el mismo valor y solo indica un salto reciente.

Los umbrales son orientativos. Más tareas pueden explicar la subida. Si aparece el aviso en **Diagnóstico**, abre el detalle y comprueba si también creció el número de procesos. Revisa la presión de memoria en Monitor de Actividad y vuelve a medir tras terminar el trabajo. El swap pertenece a todo el sistema. El aviso desaparece cuando la ventana reciente deja de cumplir el criterio. No ejecuta ninguna acción.

## Cuando el disco se llena

Fija una referencia en Resumen. Deja que el monitor mida mientras trabajas y compara las curvas en Evolución. En la barra lateral puedes elegir Solo manual o medir cada 5, 15, 30 o 60 minutos. La app también mide al abrir y al pulsar ⌘R. El pie muestra los segundos que duró el inventario, incluidos los tiempos de espera. Para detener el muestreo automático selecciona Solo manual o sal con ⌘Q. El aviso de espacio libre aparece dentro de la ventana. Se ajusta en Diagnóstico.

| Señal | Qué comprobar |
| --- | --- |
| Baja el espacio libre y los datos locales se mantienen estables | Revisa el swap de macOS, la presión de memoria y la actividad de otras apps. |
| Crece el actualizador | Espera a que termine la actualización y vuelve a medir. |
| Aumentan las sesiones | Ordena proyectos por cambio desde la apertura. Revisa si el crecimiento corresponde al trabajo que quieres conservar. |
| Crece la caché del navegador | Distingue recursos descargados del perfil. Si vas a trabajar sin conexión, conserva ambos. |
| Hay muchas tareas de renderizado | Examina su evolución. Un proceso no equivale a una pestaña y el RSS suma memoria que podría estar compartida. |

Se miden seis rutas del volumen de inicio del usuario. Los enlaces simbólicos, montajes ajenos y enlaces físicos repetidos se excluyen. APFS puede compartir bloques. El muestreo no constituye una instantánea atómica. No se suman el código de los proyectos, las descargas generales, la propia app ni las copias del monitor.

- `~/.codex`
- `~/.cache/codex-runtimes`
- `~/Library/Application Support/Codex`
- `~/Library/Caches/Codex`
- `~/Library/Caches/com.openai.codex`
- `~/Library/Logs/com.openai.codex`

## Formatos y riesgos

| Recurso | Función y decisión |
| --- | --- |
| JSONL | Registra eventos de una conversación. No se debe retirar un archivo porque sea antiguo. |
| JSONL.ZST | Los mismos registros comprimidos con Zstandard. Comprimido y archivado son propiedades independientes. |
| SQLite, WAL y SHM | Base de datos y archivos auxiliares. Los cambios recientes pueden estar en WAL. No separar los archivos ni intervenir en caliente. |
| IndexedDB, cookies, almacenamiento local y Service Workers | Pueden mantener credenciales de sesión, borradores o datos sin sincronizar. Están excluidos del mantenimiento. |
| Caché y Code Cache | Recursos de carga y código compilado. Considera el coste de descarga, el acceso sin conexión y los controles oficiales del navegador. |
| Registros .log | Útiles para diagnosticar fallos. Pueden contener datos privados. Conserva los que necesites para soporte. |

El monitor lee únicamente rollout_path y cwd del archivo principal del índice de estado para asociar sesiones a carpetas. Descarta la asociación si detecta que el archivo cambió. Las escrituras aún no consolidadas pueden aparecer sin asignar. Los formatos internos de Codex pueden cambiar.

**Leer** procesa bloques de 64 KiB. Solo se muestran hasta 40 mensajes etiquetados como usuario o asistente con un máximo de 1.200 caracteres por mensaje. Las líneas superiores a 1 MiB se omiten. El límite de inspección es 128 MiB de entrada o salida y la ventana máxima de Zstandard es 32 MiB. Las cifras de una lectura parcial no son totales completos. La copia preserva los bytes originales independientemente de la vista previa.

## Revisar varias sesiones

Consulta [Sesiones y copias por lotes](Sesiones.md) para revisar la última modificación por proyecto, excluir conversaciones importantes, medir el resultado hipotético de comprimir JSONL y recuperar un archivo verificado.

## Copias de una sesión

1. En Proyectos usa el menú de una sesión y elige **Crear copia cifrada**. Guarda una contraseña única de al menos 12 caracteres en tu gestor personal. El monitor no la conserva.
2. Elige un nombre nuevo con extensión .cmvault y un destino con espacio suficiente. El archivo se cifra por bloques y se vuelve a abrir para comprobar su contenido. La sesión de origen se conserva. Las copias admiten archivos de hasta 16 GiB.
3. En **Copias** elige el archivo y ábrelo en memoria. También puedes extraer el original a una carpeta segura. Al extraer obtendrás un archivo sin cifrado adicional y con nombre nuevo. La app comprueba su contenido y no reemplaza archivos existentes.
4. Guarda el respaldo y su contraseña por separado. Si una verificación falla, conserva el original y repite con un destino nuevo. Una interrupción podría dejar un archivo parcial.

La copia corresponde a un solo archivo, no incluye una copia separada de adjuntos, del índice ni del navegador. Extraerla no restaura automáticamente un hilo en Codex. No retires el original basándote en este archivo. El perfil del navegador permanece donde lo administra la aplicación. No se garantiza la continuidad futura de una sesión web.

## Mantenimiento de registros

Para revisar un lote, calcular el ahorro y deshacer cambios sigue [Optimizar ahora](Optimizar.md). Para recuperar un único registro utiliza **Mantenimiento**.

Se aceptan registros propios con nombre codex-desktop-*.log en una ruta de fecha, sin enlaces, con más de siete días desde su última modificación y de 128 KiB a 16 MiB. El monitor comprueba la identidad del archivo, solicita bloqueo, comprime con LZFSE y verifica el resultado. Si el ahorro lógico no supera 64 KiB, conserva el original.

La copia comprimida está en `~/Library/Application Support/CodexMonitor/Logs`. Es privada a nivel de permisos locales y no incorpora cifrado. Tras verificarla se retira el archivo de origen. **Restaurar** recupera los bytes en su ubicación original y retira la copia comprimida. Se conserva la fecha de modificación. No se garantiza la preservación de atributos extendidos ni permisos originales. No elimines la carpeta de soporte si contiene registros que necesitas.

El monitor comprueba los procesos antes y durante la operación y exige confirmación individual o por lote. No programes operaciones mientras otro cliente pueda abrirse o escribir. Si hay colisión o una interrupción, conserva ambas copias y revisa su integridad. No se ofrece borrado masivo.
