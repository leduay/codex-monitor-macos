# Seguridad y privacidad

El monitor no instala agentes de inicio, no incluye telemetría y no requiere una cuenta. El botón de documentación abre una página externa si se pulsa. El servidor MCP solo se activa con el argumento correspondiente.

## Fronteras de acceso

- El escáner consulta metadatos, nombres de ejecutables y dos campos de rutas del índice de estado. El índice se abre solo para lectura y sin integrar WAL. El resultado sirve para orientar al usuario.
- Para distinguir procesos, la interfaz consulta también la hora de inicio. Los identificadores, nombres de ejecutables y horas de inicio de los renderizadores se usan en memoria. Las preferencias y los informes CLI y MCP omiten las identidades y las series individuales. La medición rápida actualiza solo la vista Procesos.
- La interfaz reconoce algunos orígenes por el nombre de la carpeta de IndexedDB y los conserva en memoria. Los nombres se ocultan inicialmente. Evita compartir pantalla si los revelas. El inventario no abre esas bases de datos ni exporta los orígenes.
- Los resúmenes de tareas se guardan solo a petición, hasta diez en preferencias. Incluyen tiempos, etiquetas predefinidas y métricas agregadas. Las lecturas ligeras quedan en memoria. Los inventarios completos siguen formando parte del historial general aunque se descarte la tarea.
- Las rutas y los nombres de proyectos pueden aparecer en pantalla. Las preferencias guardan totales, fechas, contadores, referencia y opciones. No compartas capturas reales de tus proyectos.
- La vista Sesiones oculta inicialmente los nombres e identificadores. Las fechas y los tamaños siguen visibles. La selección es temporal. Las protecciones explícitas guardan en preferencias resúmenes SHA-256 del nombre base o de la carpeta con prefijos separados. Los nombres previsibles podrían identificarse por comparación. No se exportan esos valores en CLI o MCP.
- Leer, simular compresión o crear copias requiere una acción explícita sobre un archivo o una selección. El lote crea archivos numerados, sin un manifiesto con nombres. Los tamaños, las fechas y la cantidad de archivos son visibles en destino. Las conversaciones pueden contener información confidencial. El contenido se representa como texto.
- Las copias CMVAULT1 utilizan sal aleatoria de 16 bytes, PBKDF2-HMAC-SHA256 con 600.000 iteraciones y secretstream de libsodium. Tras la cabecera se procesan bloques autenticados de hasta 64 KiB de contenido y se exige un bloque final. El primer byte del contenido indica si el archivo está comprimido. La contraseña no se escribe en preferencias. El formato es experimental y no ha pasado una auditoría externa.
- La extracción crea una copia sin cifrar. Las rutas estándar de Codex, Library y el interior de paquetes de aplicaciones se excluyen. No uses destinos sincronizados ni compartidos.
- El único mantenimiento que retira archivos transforma registros de diagnóstico tras comprobar la copia, de forma individual o por lote confirmado. El historial de los últimos 20 lotes, las exclusiones y la estimación usan preferencias locales. Incluyen fechas, cantidades, estados y huellas SHA-256 de identidad para reconocer archivos. No guardan nombres o contenidos de registros. La copia comprimida local sí contiene el registro, sin cifrado adicional. Consulta [los límites y la recuperación](Documentation/Optimizar.md).
- El MCP solo ofrece consultas agregadas. La simulación MCP puede devolver una cifra calculada previamente en la app si siguen coincidiendo los archivos. No abre el contenido de los registros, no comparte las huellas y no ejecuta acciones. El cliente que reciba las respuestas puede enviarlas a su proveedor.
- El sondeo de procesos es orientativo. No proporciona exclusión mutua con aplicaciones externas. Evita otros clientes durante una intervención.

## Comunicar un problema

Usa [Report a vulnerability](https://github.com/leduay/codex-monitor-macos/security/advisories/new) en la sección Security de GitHub. Si la opción no aparece, pide que se habilite mediante una incidencia sin detalles técnicos. Indica versión, plataforma, síntoma y pasos con datos inventados. Omite mensajes, rutas personales, archivos de sesión, cookies, credenciales y respaldos.

La revisión se centra en la beta más reciente. Comprueba si el problema sigue presente sin experimentar con archivos reales. Las versiones anteriores son experimentales y no reciben parches por separado.
