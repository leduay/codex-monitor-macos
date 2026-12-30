# Hoja de ruta de Codex Monitor

**Objetivo del producto** · Ayudar a cualquier persona que usa Codex en macOS a optimizar su equipo y conservar su trabajo. El recorrido principal debe responder a tres preguntas en lenguaje cotidiano. ¿Qué puedo mejorar? ¿Qué cambiará si acepto? ¿Cómo compruebo el resultado o vuelvo atrás?

Esta es la referencia de desarrollo. Las ideas nuevas entran en la lista de pendientes. Cambiar el orden o el alcance de un hito requiere una decisión explícita del responsable del producto y una explicación en el historial. Las correcciones de seguridad tienen prioridad. Los números de versión indican objetivos, no fechas ni versiones ya publicadas. Consulta [el historial](CHANGELOG.md) y [las versiones publicadas](https://github.com/leduay/codex-monitor-macos/releases).

## Principios que se mantienen en cada entrega

- La app funciona por sí sola. Para asistencia conversacional se aprovecha el Codex que el usuario ya utiliza, mediante MCP local y una Skill. Quedan fuera del plan las claves API adicionales, los proveedores de IA integrados y la instalación de modelos locales.
- Interfaz clásica con Claro, Oscuro y Sistema. La explicación sencilla y la acción van primero. El diagnóstico técnico queda disponible.
- Una sola política de optimización para la app y el agente. Acciones acotadas, consentimiento, comprobación de identidad y estado, verificación de resultados y recuperación cuando proceda. Ante incertidumbre se conserva el archivo.
- Conservar conversaciones, credenciales, cookies, perfiles, pestañas y tareas en curso. Nunca cerrar aplicaciones automáticamente. Informar de los casos en los que no hay acciones seguras.
- Detectar capacidades, rutas y formatos en cada equipo. Los ejemplos públicos y las pruebas de escritura utilizan datos ficticios. No incorporar rutas personales, informes, mediciones ni capturas reales a Git.
- Medir el coste del propio monitor. Distinguir estimaciones, bytes efectivamente transformados, bloques en disco, espacio libre del sistema y memoria.

## 0.6 · Optimización comprobable y primeras herramientas MCP

Entregar **Optimizar ahora** en Resumen, con una primera operación real sobre registros antiguos, simulación local, exclusiones, confirmación del lote, progreso, historial, comprobación por archivo y posibilidad de deshacer. Identificar qué queda excluido. El tamaño de una carpeta de caché por sí solo no permite decidir que se pueda vaciar.

El MCP podrá consultar métricas, recomendaciones y la simulación del mismo plan sin capacidad de escritura. Probar la ejecución, las negativas, los cambios de identidad y la restauración con datos ficticios. Criterio de entrega para un usuario sin formación técnica: saber qué cambió, cuánto ocupaba antes y después y cómo recuperarlo.

## 0.7 · Usar Codex como asistente

Conectar, comprobar y desconectar el MCP desde la app. Entregar una Skill y permisos configurables. Preparar una consulta para una conversación de Codex. Verificar qué apertura directa permite el cliente instalado y ofrecer una instrucción para copiar si hace falta. Permitir propuestas desde el agente con revisión local y comprobación posterior. Nunca aceptar rutas arbitrarias ni conceder acceso a cookies o conversaciones mediante el MCP.

## 0.8 · Navegador, memoria, procesos y almacenamiento externo

Investigar qué recursos se pueden atribuir y gestionar de forma verificable. Diferenciar presión de memoria y espacio en disco, procesos compartidos y datos de sitios. Probar conservación en otra unidad, desconexión, falta de espacio y recuperación aislada. Exponer solo acciones compatibles con la continuidad del trabajo.

## 0.9 · Automatización y prevención

Umbrales y políticas de conservación elegidos por el usuario, comprobaciones programadas opcionales, pausa inmediata, avisos útiles, consumo propio limitado y registro de resultados. Automatizar únicamente operaciones autorizadas de forma explícita.

## 1.0 · Distribución pública

Instalación y actualizaciones, firma y notarización, revisión de seguridad, idiomas, VoiceOver, pruebas de compatibilidad con diversas versiones de macOS y Codex, guía de instalación y distribución de la integración. Publicar la matriz de compatibilidad probada y los límites conocidos.

## Base y pendientes

La base 0.2–0.5 incluye inventario, comparación, actividad, navegador, sesiones y copias cifradas. Se mantienen pendientes un modo de demostración con proyectos ficticios y mediciones de inventarios incrementales. Ninguno desplaza las prioridades anteriores.
