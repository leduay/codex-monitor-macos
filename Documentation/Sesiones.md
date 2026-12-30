# Revisar sesiones y comprobar copias

**Sesiones** permite averiguar qué ocupa el historial, aislar proyectos sin cambios recientes y ensayar una compresión. Ninguna acción de esta vista elimina, mueve o sustituye una conversación de Codex.

## Empezar por una pregunta

1. Elige **30 días o más** para revisar archivos antiguos. La edad cuenta períodos completos de 24 horas desde la última modificación hasta el inventario. Una conversión de formato puede cambiar esa fecha. Archivada indica la ubicación del archivo.
2. Activa **Todo el proyecto** para exigir esa edad también a la sesión más reciente de la carpeta según el índice disponible. Un proyecto con sesiones de 80 y 2 días aparece con una sola fila en el primer caso y desaparece en el segundo. El monitor desconoce los cambios en el código y la actividad fuera de esas sesiones. Repite las mediciones parciales antes de decidir.
3. Mira el desglose. JSONL guarda eventos como líneas de texto. ZST indica un JSONL ya comprimido con Zstandard. Si la mayor parte de los bytes está en ZST, comprimir el resto solo afecta a la fracción JSONL. Consulta también [Navegador](Guia.md#medir-el-navegador-sin-cerrar-una-sesión) si el problema aparece con muchas webs abiertas.
4. **Mostrar nombres** permite buscar una carpeta o el sufijo de un ID, leer una sesión o copiarla individualmente. **Ocultar nombres** borra la búsqueda. Los números de proyecto y sesión de esta vista son temporales y pueden cambiar al medir. No compartas capturas con datos reales, incluso con los nombres ocultos.

## Proteger antes de seleccionar

La chincheta excluye una sesión del lote. El menú de la fila y **Proyectos** permiten proteger una carpeta completa. La protección se recuerda en este Mac y retira de inmediato las filas afectadas de la selección. Al quitarla, hay que volver a seleccionarlas manualmente. El lector y la copia individual siguen disponibles. Estas reglas solo afectan a Codex Monitor.

- La protección de una sesión sigue el nombre base sin las extensiones JSONL y ZST. Dos nombres base iguales comparten protección. Renombrar el archivo o cambiar la ruta de un proyecto puede invalidar la regla correspondiente.
- La selección vive en memoria. El lote excluye sesiones de menos de siete días, archivos sin proyecto asignado, vacíos, de más de 16 GiB, con varios enlaces físicos o de otro propietario. El índice puede estar desactualizado. Una sesión sin asignar sigue visible.
- La casilla de cabecera marca las disponibles del filtro. Si quedan filas seleccionadas fuera del filtro, **Ver selección** las reúne antes de continuar. **Vaciar selección** solo desmarca filas. Una nueva medición retira archivos ausentes, cambiados o excluidos.
- Al iniciar una operación se comprueban la ruta, el propietario, los enlaces y la identidad de los archivos. El monitor no bloquea otros procesos. Si un archivo cambia, vuelve a medir y revisa la selección.

## Leer la proyección

| Cifra | Qué significa |
| --- | --- |
| En disco | Bloques asignados que informa el sistema. APFS puede compartirlos. |
| Contenido | Suma de longitudes de los archivos en su formato actual. |
| Copias cifradas | Bytes de los archivos CMVAULT1, incluidas cabeceras, marca de formato y autenticación por bloque. El sistema puede asignar más espacio. |
| Espacio liberado | Siempre 0 B. Guardar en el mismo volumen consume espacio adicional. |
| Simular Zstandard | Tamaño hipotético de los JSONL comprimidos a nivel 3 más los ZST existentes. El cambio se compara con el contenido. Puede ser positivo. |

Abrir **Simular y copiar…** calcula la proyección con metadatos. Al pulsar **Simular Zstandard**, la app procesa los JSONL por bloques y descarta la salida. Se puede detener. La simulación no escribe archivos ni cambia lo que se guarda en la copia.

## Crear y recuperar un lote

1. Elige una contraseña única de al menos doce caracteres y consérvala en un gestor de contraseñas. Su pérdida impide la recuperación. Las copias pueden contener mensajes y secretos incluidos en la conversación.
2. Elige una carpeta privada, preferiblemente en otro volumen y fuera de cualquier repositorio o sincronización. Al confirmar, el monitor exige capacidad conocida con margen de 64 MiB más 64 KiB por sesión. Esta comprobación inicial no reserva el espacio.
3. En una carpeta nueva con nombre aleatorio se crea un archivo numerado por sesión en el orden de la lista. Cada copia se vuelve a leer y se contrasta con los bytes originales. El lote comparte contraseña. Cada archivo tiene su propia sal y cabecera. Si los nombres están visibles, la pantalla final asocia los números a los sufijos de sesión mientras siga abierta. No se escribe un índice con esa relación.
4. **Parar tras este archivo** deja terminar la copia actual. Un error detiene el lote. Conserva los originales. El contador confirma solo las copias ya verificadas. Tras una interrupción, comprueba cada archivo completo antes de usarlo. Un archivo temporal parcial no es una copia válida.
5. En **Copias → Elegir copia…**, selecciona un archivo y pulsa **Verificar integridad** para comprobar la contraseña y los bloques sin extraerlos. La verificación no comprueba que el JSONL sea interpretable ni que el original siga idéntico hoy. **Abrir en memoria** muestra una vista limitada. **Extraer archivo…** escribe un archivo nuevo sin cifrado adicional y comprueba los bytes recuperados.

La recuperación es por archivo. No reconstruye el índice, adjuntos externos, pestañas, cookies ni accesos. Una prueba correcta de extracción no autoriza a retirar la conversación original.

[Guía general](Guia.md) · [Privacidad](../SECURITY.md) · [Pruebas reproducibles](Verificacion.md)
