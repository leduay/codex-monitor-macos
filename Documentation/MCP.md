# Consultas desde un agente

El ejecutable tiene dos modos sin interfaz. El primero emite un informe y termina. El segundo espera peticiones mientras el cliente mantenga la conexión abierta.

```sh
"dist/Codex Monitor.app/Contents/MacOS/CodexMonitor" --report
"dist/Codex Monitor.app/Contents/MacOS/CodexMonitor" --mcp
```

Para conectar un cliente MCP compatible, selecciona transporte stdio, la ruta absoluta al ejecutable de tu compilación y un único argumento `--mcp`. No es necesario instalar servicios, configurar claves ni habilitar acceso por red.

## Consultas disponibles

Las cuatro herramientas son de solo lectura y reciben un objeto vacío. El servidor negocia la revisión 2025-06-18 de [MCP](https://modelcontextprotocol.io/specification/2025-06-18/basic/lifecycle) y utiliza [mensajes JSON-RPC delimitados por líneas](https://modelcontextprotocol.io/specification/2025-06-18/basic/transports). Reutiliza las respuestas agregadas hasta 30 segundos por proceso. Las solicitudes se limitan a 64 KiB.

| Herramienta | Qué devuelve |
| --- | --- |
| `codex_resource_summary` | El informe original con fecha, almacenamiento, capacidad, procesos, RSS y swap disponibles. |
| `analyze_memory` | RSS del grupo, RSS y número de renderizadores reconocidos de Codex e intercambio del sistema en bytes. |
| `get_recommendations` | Indicaciones locales según el inventario, las protecciones y la disponibilidad de una simulación. |
| `simulate_optimization` | Cantidad de registros candidatos, bytes de entrada, restricciones y ahorro lógico estimado si existe una simulación coincidente. Nunca aplica el plan. |

## Consultar el plan desde Codex

Una vez configurado el servidor, prueba con una pregunta como esta.

> Consulta Codex Monitor. Dime cuánto espacio podría recuperar, si puedo seguir trabajando y qué queda protegido. Si falta una estimación, explícame cómo obtenerla. No hagas cambios.

Si `estimatedLogicalSavingsBytes` es `null`, pulsa **Resumen → Optimizar ahora → Calcular ahorro** en la app, espera al resultado y vuelve a preguntar. Para reconocer la estimación se necesitan la misma cuenta local de macOS, acceso a las mismas preferencias y una lista coincidente de archivos. Cuando cambian las exclusiones o la protección, el servidor vuelve a evaluar el plan. Una cifra de cero indica que no se prevé ahorro lógico. **Nunca presentes** `inputBytes` como espacio recuperable. La reducción en bloques solo puede comprobarse al aplicar la compresión desde [la interfaz local](Optimizar.md).

Los campos de memoria opcionales pueden faltar si el entorno restringe el acceso. El campo histórico `renderRSS` de la consulta general agrupa procesos cuyo nombre contiene Renderer. La consulta específica utiliza el filtro más estricto de la vista Navegador. Puede haber memoria compartida. Ninguna cifra identifica pestañas individuales.

El servidor no acepta rutas ni órdenes del sistema. No expone el contenido de registros, conversaciones, cookies, nombres de proyectos, huellas de identidad ni identificadores de procesos. El agente recibe información agregada y sus propias reglas de tratamiento de datos se aplican a esas respuestas. Trata los totales como información privada.

Se ha verificado el intercambio por stdio con el cliente de prueba del repositorio. La app no modifica la configuración de Codex. La conexión guiada y la Skill se desarrollarán en 0.7.
