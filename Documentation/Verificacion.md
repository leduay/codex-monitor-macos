# Verificación antes de una entrega

## Control local

1. Ejecutar las pruebas descritas en [Contribuir](../CONTRIBUTING.md). Los casos de almacenamiento y recuperación usan archivos ficticios en directorios temporales.
2. Verificar las vistas en Claro, Oscuro y Sistema. Probar un inventario completo y otro parcial, con el índice de proyectos disponible y ausente. Confirmar que los avisos de espacio no ocultan controles.
3. Iniciar una tarea y comparar la hora de una lectura ligera con la del inventario. Navegar a otra vista y volver. Verificar el muestreo automático, el final, la cancelación y el manejo de resúmenes. Probar la comparación de dos intervalos con duraciones distintas.
4. Revisar Sitios web sin revelar nombres reales. Probar el agrupamiento, los formatos desconocidos y la ausencia de nombres en los informes mediante el conjunto de datos ficticios.
5. Revisar CPU, duración y memoria propia en Diagnóstico. Comparar los mismos tipos de carga. Evitar extrapolar una medición aislada a otros equipos.

## Revisión pública

- Revisar el diff y los archivos preparados, los metadatos de autores, las etiquetas y los nombres de las ramas. Ejecutar el detector sobre el historial completo antes de subirlo.
- Comprobar que las ramas parten de la historia pública y que las propuestas pendientes se integran una sola vez. Mantener el registro de pruebas sin adjuntos de equipos personales.
- Confirmar que GitHub Actions ejecutó las pruebas de macOS sobre el código a integrar. Una ejecución en cola queda pendiente.
- Al etiquetar una beta, identificar el commit, comprobar el ZIP de código fuente, publicar las limitaciones y verificar el canal privado de seguridad. No adjuntar binarios de desarrollo.
