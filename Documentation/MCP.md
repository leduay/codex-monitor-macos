# Consultas desde un agente

Para el flujo guiado consulta [Asistente](Asistente.md). El ejecutable tiene dos modos sin interfaz. El primero emite un informe y termina. El segundo espera peticiones mientras el cliente mantenga la conexión abierta.

```sh
"dist/Codex Monitor.app/Contents/MacOS/CodexMonitor" --report
"dist/Codex Monitor.app/Contents/MacOS/CodexMonitor" --mcp
```

Para conectar un cliente MCP compatible, selecciona transporte stdio, la ruta absoluta al ejecutable de tu compilación y un único argumento `--mcp`. No es necesario instalar servicios, configurar claves ni habilitar acceso por red.

## Consultas disponibles

Se ofrecen cuatro consultas de solo lectura inicialmente y dos herramientas opcionales para propuestas. Todas reciben un objeto vacío. Los permisos se comprueban al enumerarlas y en cada llamada. El servidor negocia la revisión 2025-06-18 de [MCP](https://modelcontextprotocol.io/specification/2025-06-18/basic/lifecycle) y utiliza [mensajes JSON-RPC delimitados por líneas](https://modelcontextprotocol.io/specification/2025-06-18/basic/transports). Reutiliza las respuestas agregadas hasta 30 segundos por proceso. Las solicitudes se limitan a 64 KiB.

| Herramienta | Qué devuelve |
| --- | --- |
| `codex_resource_summary` | El informe original con fecha, almacenamiento, capacidad, procesos, RSS y swap disponibles. |
| `analyze_memory` | RSS del grupo, RSS y número de renderizadores reconocidos de Codex e intercambio del sistema en bytes. |
| `get_recommendations` | Indicaciones locales según el inventario, las protecciones y la disponibilidad de una simulación. |
| `simulate_optimization` | Cantidad de registros candidatos, bytes de entrada, restricciones y ahorro lógico estimado si existe una simulación coincidente. Nunca aplica el plan. |
| `propose_optimization` | Opcional. Crea una propuesta local de compresión a partir de un inventario nuevo. Es la única herramienta que escribe estado. No ejecuta mantenimiento. |
| `verify_results` | Opcional. Devuelve el estado de la propuesta actual, el número de archivos verificados, la reducción inicial en bloques y las restauraciones posteriores. |

## Registro gestionado

La app detecta el cliente de escritorio y busca la CLI incluida o una instalación estándar. Utiliza el perfil de la variable `CODEX_HOME` de la app si contiene una ruta absoluta. En otro caso usa `~/.codex`. Un valor configurado solo en la terminal puede no llegar a una app abierta desde Finder. Usa el mismo perfil en los dos procesos.

El monitor llama a `codex mcp get codex-monitor --json`, `codex mcp add` y `codex mcp remove` con argumentos independientes. Guarda la identidad de la instalación, el perfil, la ruta del ejecutable y una huella de la Skill en el directorio privado de soporte de la app. La entrada apunta al ejecutable del paquete con `--mcp` y un identificador de registro. Si falta el registro local o cambia el identificador, ese proceso deja de ofrecer herramientas. El identificador asocia la instalación y no es una credencial.

La Skill se distribuye en [Resources/Skills/codex-monitor](../Resources/Skills/codex-monitor/SKILL.md) y se instala en `skills/codex-monitor` dentro del perfil. **Comprobar** verifica la identidad, la versión del servidor y los nombres de herramientas autorizados mediante `initialize` y `tools/list`. La configuración manual sin identificador sigue sujeta a los permisos comunes. No combines un registro manual y uno gestionado con el mismo nombre.

## Propuestas sin ejecución remota

`propose_optimization` no recibe rutas, órdenes, identificadores ni texto del agente. Si no hay lote disponible devuelve `unavailable`. Si lo hay, la app guarda una huella de la selección y un identificador aleatorio. La revisión local requiere que coincidan la propuesta, el inventario, el alcance y los permisos. Solo la app puede autorizar y ejecutar la operación.

`verify_results` devuelve `none` si no hay propuesta. Los estados posibles son `pending`, `rejected`, `expired`, `outdated`, `running`, `completed`, `partial`, `interrupted` y `noSavings`. Compara `proposalID` antes de atribuir el resultado a una solicitud. `verifiedBlockSavingsBytes` refleja la ocupación inicial reducida en los archivos verificados. `restoredFiles` cuenta las recuperaciones posteriores registradas por el monitor. No se comunica el contenido de los archivos ni sus huellas.

## Consultar el plan desde Codex

Una vez configurado el servidor, prueba con una pregunta como esta.

> Consulta Codex Monitor. Dime cuánto espacio podría recuperar, si puedo seguir trabajando y qué queda protegido. Si falta una estimación, explícame cómo obtenerla. No hagas cambios.

Si `estimatedLogicalSavingsBytes` es `null`, pulsa **Resumen → Optimizar ahora → Calcular ahorro** en la app, espera al resultado y vuelve a preguntar. Para reconocer la estimación se necesitan la misma cuenta local de macOS, acceso a las mismas preferencias y una lista coincidente de archivos. Cuando cambian las exclusiones o la protección, el servidor vuelve a evaluar el plan. Una cifra de cero indica que no se prevé ahorro lógico. **Nunca presentes** `inputBytes` como espacio recuperable. La reducción en bloques solo puede comprobarse al aplicar la compresión desde [la interfaz local](Optimizar.md).

Los campos de memoria opcionales pueden faltar si el entorno restringe el acceso. El campo histórico `renderRSS` de la consulta general agrupa procesos cuyo nombre contiene Renderer. La consulta específica utiliza el filtro más estricto de la vista Navegador. Puede haber memoria compartida. Ninguna cifra identifica pestañas individuales.

El servidor no acepta rutas ni órdenes del sistema. No expone el contenido de registros, conversaciones, cookies, nombres de proyectos, huellas de identidad ni identificadores de procesos. El agente recibe información agregada y sus propias reglas de tratamiento de datos se aplican a esas respuestas. Trata los totales como información privada.

Consulta [las pruebas aisladas](Verificacion.md) para reproducir la conexión sin tocar la configuración de trabajo.
