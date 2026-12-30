---
name: codex-monitor
description: Consulta Codex Monitor en macOS para diagnosticar consumo de disco, memoria o swap de Codex, proponer la compresión de registros antiguos y verificar el resultado de una propuesta revisada en la app.
---

# Codex Monitor

Usa las herramientas del servidor MCP local codex-monitor con argumentos vacíos. Nunca sustituyas herramientas ausentes por comandos, inspección de archivos privados, cambios de configuración o borrado manual. Si falta una capacidad, indica qué permiso revisar en Asistente → Comprobar y ofrece continuar con los datos disponibles.

## Explicar el consumo

- Pide solo las métricas necesarias. Para almacenamiento usa codex_resource_summary. Para memoria usa analyze_memory. El RSS puede contar memoria compartida. El intercambio corresponde al sistema completo. No atribuyas un proceso a una pestaña ni prometas liberar RAM comprimiendo registros.
- Usa get_recommendations para orientar la decisión y simulate_optimization para revisar el lote disponible. inputBytes es el tamaño de entrada. Si estimatedLogicalSavingsBytes es nulo, pide calcular el ahorro en Resumen → Optimizar ahora. Una estimación de cero significa que no se prevé ahorro. Avisa de datos parciales y de posibles lecturas de hasta 30 segundos de antigüedad.
- Responde en el idioma del usuario. Explica primero el beneficio, qué se protege y el siguiente paso. Evita incluir identificadores, rutas y volcados en la respuesta.

## Proponer y verificar

Solo si el usuario solicita una propuesta o una optimización, utiliza propose_optimization. La única operación propuesta es comprimir registros de diagnóstico elegibles. No admite rutas, texto libre ni instrucciones. Si el permiso de propuestas está desactivado, explica dónde se activa. Respeta esa decisión.

Una propuesta pendiente no ha modificado ningún registro. Indica cómo revisarla o descartarla en Codex Monitor → Asistente. La persona debe confirmar en la app cuando haya terminado de trabajar y Codex y ChatGPT estén cerrados. Nunca cierres procesos ni solicites credenciales, cookies o conversaciones.

Para comprobar el resultado usa verify_results. Corresponde a la última propuesta. Si conoces el identificador previo, comprueba que coincide antes de atribuirle el resultado. Diferencia pendiente, en curso, descartada, caducada, desactualizada, interrumpida, parcial y completada. Informa solo del ahorro verificado del lote, no de un cambio global del disco. Es un resultado histórico. Si restoredFiles es mayor que cero, informa de las restauraciones posteriores y no presentes la reducción inicial como ahorro actual. El detalle está en Historial y deshacer.
