# Qué puede atribuirse a un sitio

## Memoria

La lista de procesos de macOS proporciona identificadores, ejecutables y memoria residente. No incluye un mapa fiable de pestañas y orígenes. Chromium puede compartir procesos entre pestañas y distribuir contenido entre renderizadores. [Arquitectura de Chromium](https://www.chromium.org/developers/design-documents/multi-process-architecture/).

La API de procesos de las extensiones de Chrome requiere un permiso específico y su documentación indica el canal de desarrollo. Su existencia no demuestra que el navegador integrado ofrezca esa interfaz. [Referencia de Chrome](https://developer.chrome.com/docs/extensions/reference/api/processes). El monitor no instala extensiones, activa la depuración ni se conecta al contenido del navegador. Por ello no reparte la RAM de un proceso entre los sitios.

Para observar un cambio temporal usa [Medir tarea](Actividades.md). El resultado incluye la actividad simultánea del resto del equipo.

## Disco

**Sitios web** reutiliza el recorrido de metadatos del inventario. Busca directorios de IndexedDB del perfil del navegador integrado que sigan las convenciones de almacenamiento de Chromium. Algunas rutas incluyen un origen y otras se identifican por un contenedor opaco. Las convenciones pueden cambiar. [Implementación de Chromium para IndexedDB](https://chromium.googlesource.com/chromium/src/%2B/refs/tags/132.0.6834.73/content/browser/indexed_db/file_path_util.cc).

- Se reconocen nombres de carpeta HTTP y HTTPS con host ASCII y puerto válido, terminados en `.indexeddb.leveldb` o `.indexeddb.blob`. Se agrupan los archivos de ambas carpetas del mismo origen. El protocolo y los puertos distintos del predeterminado se mantienen separados.
- Se cuentan bloques asignados por archivo. Se excluyen enlaces simbólicos, enlaces físicos repetidos, otros volúmenes, las cachés y los perfiles MCP. Un origen puede ser un subdominio. La presencia de un directorio no demuestra que la pestaña siga abierta.
- **Sin atribuir** indica la diferencia entre el perfil medido y la suma identificable. Incluye formatos desconocidos y datos compartidos. La caché del navegador se mide aparte. Estas cifras ya forman parte del inventario general.
- La variación usa el primer inventario completo de esta apertura o el seleccionado con **Usar inventario actual como inicio**. Este botón es independiente de la referencia global. Si un origen deja de aparecer, su variación puede ser negativa. Se omiten las variaciones durante un inventario parcial.

## Privacidad

La vista sustituye los nombres por números que pueden cambiar. **Mostrar nombres** revela únicamente el origen inferido de la carpeta. Oculta los nombres antes de compartir pantalla. Al salir de la vista o cambiar de aplicación se ocultan y se vacía el filtro. La referencia y los nombres solo se conservan en memoria. No se incluyen en el historial, CLI, MCP ni resúmenes.

El monitor no abre bases de IndexedDB ni lee valores de cookies, páginas o formularios para obtener estos datos. La vista no ofrece borrado. La información local puede ser imprescindible para continuar un trabajo sin sincronizar.
