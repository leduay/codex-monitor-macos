# Consultas desde un agente

El ejecutable tiene dos modos sin interfaz. El primero emite un informe y termina. El segundo espera peticiones mientras el cliente mantenga la conexión abierta.

```sh
"dist/Codex Monitor.app/Contents/MacOS/CodexMonitor" --report
"dist/Codex Monitor.app/Contents/MacOS/CodexMonitor" --mcp
```

Para conectar un cliente MCP compatible, selecciona transporte stdio, la ruta absoluta al ejecutable de tu compilación y un único argumento `--mcp`. No es necesario instalar servicios, configurar claves ni habilitar acceso por red.

La herramienta `codex_resource_summary` acepta un objeto vacío. El servidor negocia la revisión 2025-06-18 de [MCP](https://modelcontextprotocol.io/specification/2025-06-18/basic/lifecycle) y utiliza [mensajes JSON-RPC delimitados por líneas](https://modelcontextprotocol.io/specification/2025-06-18/basic/transports). La respuesta se conserva hasta 30 segundos por proceso. Las solicitudes se limitan a 64 KiB.

El resultado incluye contadores, fecha, espacio libre, capacidad, tamaños por categoría, RSS agregado y swap si están disponibles. Los campos opcionales pueden faltar cuando el entorno restringe el acceso. La herramienta no acepta rutas, no permite leer conversaciones ni puede ejecutar acciones de mantenimiento. El agente que la invoca recibe el informe agregado y sus propias reglas de tratamiento de datos se aplican a ese informe.

El campo `renderRSS` suma los procesos del grupo cuyo nombre contiene Renderer. La serie local **Renderizado de Codex** aplica un filtro más estricto. El servidor omite este desglose y los identificadores de procesos. Trata incluso los totales como información privada. No pegues el informe en una incidencia.

Se ha verificado el intercambio por stdio con el cliente de prueba del repositorio. El monitor no modifica la configuración de Codex.
