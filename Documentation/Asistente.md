# Usar Codex como asistente

Codex Monitor puede compartir mediciones con una conversación de Codex. La aplicación sigue funcionando sin conectar nada. La conexión utiliza el cliente de Codex instalado en tu Mac y no te pide claves API, contraseñas ni un modelo local.

## Primera conexión

1. Deja la aplicación en la ubicación desde la que vayas a usarla. Si la mueves después, desconecta y vuelve a conectar desde la nueva ubicación.
2. Abre **Asistente**. Elige qué puede consultar Codex. Las propuestas están desactivadas inicialmente.
3. Pulsa **Conectar con Codex…** y confirma. El monitor registra el servidor local y añade una Skill llamada **codex-monitor**. La Skill explica al agente cómo interpretar las cifras y respetar tus decisiones.
4. Pulsa **Comprobar**. El monitor consulta el registro de Codex, comprueba los archivos de la Skill y prueba el intercambio de mensajes con el servidor. Verás cuántas herramientas están autorizadas. Esta comprobación local no envía mensajes ni acredita que una conversación abierta haya actualizado ya su lista de herramientas.
5. En **Consultar en Codex** selecciona **Diagnóstico**, **Propuesta** o **Resultado**. Pulsa **Copiar y abrir Codex**. Pega la consulta en el chat que elijas, revísala y envíala. Si la aplicación de escritorio no se detecta, usa **Copiar consulta**. Solo se copia la instrucción, sin datos de tu inventario. Se reemplazará el contenido actual del portapapeles.

Si el chat no reconoce la Skill o el servidor, abre una conversación nueva. Si necesitas reiniciar el cliente para que recargue la configuración, hazlo cuando hayas terminado de trabajar. El monitor no cierra tus aplicaciones.

## Elige los permisos

| Control | Qué habilita |
| --- | --- |
| Almacenamiento y memoria | Estadísticas agregadas de disco, procesos, RAM y memoria de intercambio. |
| Recomendaciones y simulación | Consejos locales, cantidad y tamaño de los registros antiguos, protecciones y estimación coincidente si ya se calculó. |
| Proponer y consultar resultados | Permite presentar un lote y consultar la última propuesta. Requiere el permiso anterior. |
| Pausar acceso | Bloquea las consultas siguientes y descarta la propuesta pendiente. No retira los datos que ya recibió una conversación ni cancela una operación que ya confirmaste. |

Los permisos se aplican al servidor del monitor en esta cuenta local y afectan a todos sus clientes MCP, no a una conversación concreta. El cliente puede compartir lo que recibe con su proveedor de IA. Los permisos del monitor tampoco restringen otras herramientas del cliente, como su terminal.

## Desde la conversación hasta el resultado

Pide un diagnóstico en lenguaje cotidiano. Por ejemplo, «Usa $codex-monitor para explicar qué consume espacio y qué puedo hacer sin cerrar mis tareas». No se crea una propuesta por pedir un diagnóstico.

Si te interesa optimizar, habilita las propuestas y pide al agente que prepare una. La única operación disponible en esta versión es comprimir registros de diagnóstico antiguos. Los chats, pestañas, inicios de sesión y cachés quedan fuera.

- Una propuesta aparece en **Asistente** y **Resumen**. Solo hay una propuesta actual. Una repetición para el mismo lote pendiente reutiliza su identificador. Una nueva propuesta con un lote distinto sustituye la anterior. Caduca a las 24 horas.
- **Descartar** deja los archivos intactos. **Revisar propuesta…** abre el optimizador. Puedes calcular el ahorro mientras trabajas. Si cambias las exclusiones, vuelve a medir y pide una propuesta nueva.
- Cuando ya hayas terminado de trabajar, cierra Codex y ChatGPT por tu cuenta. En el monitor pulsa **Volver a medir**, revisa la propuesta y confirma **Comprimir y verificar…**. La app comprueba otra vez el inventario, los permisos y la identidad de cada archivo. Abrir el panel por sí solo nunca confirma nada.
- Para que el agente pueda verificar ese lote, entra por **Revisar propuesta…**. Las operaciones independientes desde **Optimizar ahora** no se atribuyen a una propuesta.
- Al volver a Codex pide el **Resultado**. La cifra corresponde a los archivos verificados de la última propuesta. Si restauraste archivos después, consulta también el recuento de restauraciones y el [historial local](Optimizar.md). Una propuesta posterior puede reemplazar el resultado visible para el agente.

## Desconectar y resolver conflictos

**Desconectar…** pausa el acceso, desactiva las propuestas y solicita a la herramienta de Codex retirar únicamente la entrada gestionada por el monitor. También retira la Skill instalada si sigue intacta. Se conservan las conversaciones, el historial y las copias. Desconecta antes de desinstalar el monitor.

Si ya existe otra integración con el mismo nombre, no se sobrescribe. Si modificaste la Skill, sus archivos se conservan. Una configuración editada o un cambio de perfil pueden requerir revisión manual. Si el cliente deja de estar disponible, el monitor puede bloquear el acceso local aunque no consiga retirar el registro.

[Detalles del MCP y del perfil](MCP.md) · [Seguridad](../SECURITY.md) · [Verificación](Verificacion.md)
