# Verificación antes de una entrega

## Control local

1. Ejecutar las pruebas descritas en [Contribuir](../CONTRIBUTING.md). Los casos de almacenamiento y recuperación usan archivos ficticios en directorios temporales.
2. Verificar las vistas en Claro, Oscuro y Sistema. Probar un inventario completo y otro parcial, con el índice de proyectos disponible y ausente. Confirmar que los avisos de espacio no ocultan controles.
3. Iniciar una tarea y comparar la hora de una lectura ligera con la del inventario. Navegar a otra vista y volver. Verificar el muestreo automático, el final, la cancelación y el manejo de resúmenes. Probar la comparación de dos intervalos con duraciones distintas.
4. Revisar Sitios web sin revelar nombres reales. Probar el agrupamiento, los formatos desconocidos y la ausencia de nombres en los informes mediante el conjunto de datos ficticios.
5. Revisar CPU, duración y memoria propia en Diagnóstico. Comparar los mismos tipos de carga. Evitar extrapolar una medición aislada a otros equipos.

## Sesiones y recuperación

Ejecutar `./comprobar.sh`. En `Tests/SessionChecks.swift` se crean archivos JSONL y ZST ficticios. Se comprueba la edad límite, el alcance por proyecto, la selección oculta, la persistencia de la clave al cambiar de formato, las sustituciones, la falta de margen calculada y los enlaces. Se comparan el tamaño proyectado con el escrito y los bytes extraídos con cada original. También se detiene un lote tras un archivo, se verifica el primero y se rechazan una contraseña distinta y un archivo truncado.

La prueba de rendimiento contrasta 30 consultas a una clasificación de 2.000 proyectos ficticios con 30 ordenaciones repetidas. Exige resultados equivalentes e imprime los tiempos locales. La preparación inicial queda fuera de ambos tiempos. No es una prueba del inventario completo ni se fija un umbral dependiente del equipo.

En la interfaz, comprobar la lista vacía y con filas, los tres aspectos, el aviso al ocultar una fila marcada y el retorno a la selección completa. Abrir la proyección y cerrarla sin contraseña ni escrituras. Probar las operaciones de escritura únicamente con datos ficticios. Quedan pendientes pruebas físicas de desconexión y pérdida de alimentación.

## Optimización de registros

`Tests/OptimizerChecks.swift` usa registros ficticios en un directorio temporal. Comprueba las exclusiones y la protección de categoría, clientes activos, estado desconocido, medición parcial, ausencia de ahorro, interrupción, cambios de identidad, rechazo de colisiones y restauración byte por byte. Verifica la correspondencia de la estimación de la interfaz y el MCP, y la invalidación al excluir un registro. La prueba de integración comprueba las cuatro consultas de solo lectura.

En Resumen, comprobar que la estimación no modifique registros, que las acciones de escritura queden bloqueadas con clientes abiertos y que una simulación no cree una entrada de compresión. Probar la recuperación solo con registros ficticios.

## Asistente y conexión MCP

Las pruebas habituales incluyen permisos en vivo, revocación, rechazo de rutas, caducidad, colisiones de propuestas, revisión local y recuperación verificada. La prueba de integración compara la Skill distribuida con el código fuente y comprueba las respuestas permitidas y denegadas sin crear propuestas en el perfil real.

Si la CLI de Codex está instalada, ejecuta `MONITOR_TEST_CODEX="$(command -v codex)" ./comprobar.sh` para añadir alta, comprobación y baja contra la CLI real. La prueba utiliza un perfil temporal, una entrada ajena simulada, una Skill modificada y un servidor de prueba sin acceso a las conversaciones del usuario. Las pruebas sin CLI siguen cubriendo el protocolo y las decisiones del motor.

En una cuenta de prueba, comprobar los tres grupos de permisos, el botón de pausa, la apertura manual del chat, la revisión de un lote ficticio, la caducidad, la restauración y la retirada del registro y de la Skill. No enviar mensajes para verificar el portapapeles.

## Revisión pública

- Revisar el diff y los archivos preparados, los metadatos de autores, las etiquetas y los nombres de las ramas. Ejecutar el detector sobre el historial completo antes de subirlo.
- Comprobar que las ramas parten de la historia pública y que las propuestas pendientes se integran una sola vez. Mantener el registro de pruebas sin adjuntos de equipos personales.
- Confirmar que GitHub Actions ejecutó las pruebas de macOS sobre el código a integrar. Una ejecución en cola queda pendiente.
- Al etiquetar una beta, identificar el commit, comprobar el ZIP de código fuente, publicar las limitaciones y verificar el canal privado de seguridad. No adjuntar binarios de desarrollo.
