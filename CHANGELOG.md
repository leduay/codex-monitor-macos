# Historial

## 0.7.0 · En evaluación

- [Asistente](Documentation/Asistente.md) permite conectar, comprobar, pausar y desconectar el servidor local y la Skill de Codex. Incluye tres consultas listas para copiar y una opción para abrir la aplicación de escritorio.
- Los permisos separan estadísticas, recomendaciones y propuestas. Los cambios se comprueban en cada llamada.
- El agente puede proponer un lote de registros antiguos y comprobar el resultado. La ejecución sigue requiriendo confirmación local. Se distinguen el ahorro verificado y las restauraciones posteriores.

## 0.6.0 · En evaluación

- Resumen incorpora **Optimizar ahora** para estimar el ahorro de registros antiguos, excluir archivos, confirmar un lote, detenerlo entre registros y consultar los resultados. La compresión exige una reducción de los bloques ocupados y una copia comprobada.
- **Historial y deshacer** recupera las copias coincidentes de hasta 20 lotes. Mantenimiento conserva la recuperación individual.
- Tres consultas MCP nuevas para memoria, recomendaciones y simulación. El informe de la CLI y la consulta original conservan su formato.
- [Hoja de ruta](ROADMAP.md) acordada hasta la distribución 1.0. El asistente previsto utiliza Codex mediante MCP local y Skill.

## 0.5.0 · En evaluación

- Sesiones permite revisar la antigüedad por archivo o proyecto, ocultar nombres, proteger elementos y seleccionar por filtros. Las filas ocultas requieren revisión antes de continuar.
- La simulación Zstandard cuenta bytes en memoria. Se separan tamaño lógico, bloques ocupados, tamaño de copias y espacio liberado.
- Copias por lotes con comprobación de capacidad, progreso, parada entre archivos y recuperación individual. Se puede verificar una copia sin extraerla.
- La lista de proyectos y los órdenes por tamaño y antigüedad se preparan en segundo plano. CLI y MCP mantienen la misma salida agregada.

## 0.4.0 · En evaluación

- Medir tarea compara los inventarios de inicio y cierre, mide picos de memoria, swap y disco, y permite guardar y comparar hasta diez resúmenes locales.
- Sitios web agrupa el almacenamiento identificable de IndexedDB sin leer las bases. Los nombres se ocultan inicialmente y se excluyen de los informes.
- Diagnóstico compara el coste de un inventario con una lectura ligera. Durante una tarea se pueden pausar los inventarios programados hasta una hora.
- Cambios, Diagnóstico y los resúmenes destacan si el aumento del swap se parece al crecimiento del disco mientras los datos medidos de Codex cambian poco.
- Procesos incorpora una medición rápida independiente del inventario y un orden por aumento de RSS. Distingue procesos nuevos, persistentes y ausentes. La tendencia individual se calcula en memoria.
- Navegador distingue aumentos sostenidos de memoria de renderizado de los picos aislados. El detalle muestra las cuatro mediciones recientes junto al número de procesos y el swap del sistema.
- Diagnóstico enlaza al detalle cuando se cumplen los criterios. El análisis de tendencias reutiliza el historial local. Los informes CLI y MCP mantienen su formato.

## 0.3.1-beta.1

- Navegador separa memoria RSS, perfil y caché en disco. Incluye una comparación con referencia, una serie histórica y acceso a los procesos de renderizado de Codex.
- Los registros anteriores siguen siendo legibles. La serie nueva indica las mediciones sin datos. El desglose queda en la aplicación local.
- Primera publicación del código fuente con guía de contribución, plantillas de GitHub y controles de privacidad.

## 0.3.0-beta.1

- Nueva vista Cambios con comparación por categoría, cambios del disco, swap y memoria, acceso al desglose y al plan de revisión.
- La comparación incluye categorías nuevas y desaparecidas. Los huecos y las mediciones con errores de inventario se indican en pantalla.
- Frecuencia automática ajustable, modo manual y duración del último inventario. Historial acotado para comparar hasta una semana de actividad.

## 0.2.1-beta.1

- El diseño clásico incluye un selector de aspecto en la barra superior. Claro es el valor inicial, Oscuro usa la paleta oscura y Sistema sigue a macOS.
- El aspecto elegido se conserva entre aperturas y se aplica también al lector de sesiones y a los diálogos de copias.

## 0.2.0-beta.1

- Nuevo resumen, navegación por tareas, tendencias y diagnóstico basado en mediciones locales.
- Inspector de JSONL y Zstandard por bloques con límites de lectura.
- Copias de sesiones cifradas, verificación y extracción independiente.
- Protección de categorías, simulación y mantenimiento reversible de registros antiguos.
- Guía del navegador, perfiles MCP y complementos.
- API local de consulta por stdio, pruebas de integración y flujo de validación en macOS.
- Identificador de aplicación independiente. La beta conserva su propio historial, separado del prototipo.

## 0.1.0

- Primer monitor de solo lectura con inventario de disco, proyectos, memoria y cambios por categoría.
