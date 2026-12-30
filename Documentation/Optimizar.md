# Ganar espacio con Optimizar ahora

Los registros de diagnóstico ayudan a investigar fallos. Algunos conservan mucho texto repetido. El monitor puede comprimirlos en esta Mac y devolverlos a su carpeta original cuando vuelvas a necesitarlos.

## Si estás trabajando

En **Resumen → Optimizar ahora** pulsa **Calcular ahorro**. Puedes seguir usando Codex. Se prueban la compresión y la recuperación en memoria, de un archivo en uno. El monitor guarda la estimación local. En este paso se liberan **0 B**.

| Lo que ves | Qué significa |
| --- | --- |
| Tamaño actual | Suma de los tamaños de los registros incluidos. |
| Ahorro estimado | Diferencia de tamaño calculada al comprimir los archivos en memoria. El guion indica que falta una medición válida. |
| Sin ahorro | Se conservó el original. La compresión no superó el umbral o, al escribir, la copia no ocupó menos bloques. |
| Resultado verificado | Cambio en la ocupación de los archivos transformados, según los bloques registrados por macOS. El espacio libre del volumen puede variar por otros motivos, incluidos bloques compartidos o instantáneas. |

Las conversaciones, los archivos de proyectos, el índice, las cookies, los perfiles, las pestañas y las cachés se mantienen al margen. La operación no reduce la RAM ni el intercambio de macOS. Si buscas reducir consumo de memoria, usa [la guía del navegador](Guia.md#medir-el-navegador-sin-cerrar-una-sesión).

## Cuando quieras aplicar el cambio

1. Despliega **Revisar archivos y exclusiones**. Si necesitas conservar un registro en su carpeta para soporte, pulsa **Excluir**. La exclusión afecta a esa versión del archivo. Para dar prioridad a la conservación ante cualquier cambio, protege la categoría completa en **Mi plan**.
2. El lote contiene hasta 100 registros disponibles, empezando por los de mayor tamaño. Al excluir una fila puede entrar otra. Comprueba la lista final y vuelve a calcular el ahorro si cambia.
3. Cuando hayas terminado de trabajar, deja Codex y ChatGPT cerrados y pulsa **Volver a medir**. El monitor no los cierra por ti. Si la medición de procesos no está disponible, la escritura queda bloqueada.
4. Pulsa **Comprimir y verificar…** y confirma el lote. La copia comprimida queda en la carpeta privada del monitor. El original se retira solo después de comprobar el contenido. Cada paso es independiente. **Parar tras este archivo** deja terminar el que está en curso.
5. Consulta el resultado. Si se detecta un cambio inesperado, el lote se detiene. Una interrupción podría dejar dos representaciones o un temporal. Conserva los archivos si hay dudas y revisa **Mantenimiento** antes de repetir la operación.

## Deshacer

Abre **Resumen → Historial y deshacer**. La lista incluye los 20 lotes de compresión o restauración más recientes. Las simulaciones no cuentan como operaciones. **Deshacer** ofrece únicamente las copias que siguen coincidiendo con ese lote. Si hubo una restauración individual, la cifra puede ser menor.

La restauración necesita espacio adicional y requiere que Codex y ChatGPT estén cerrados. Recupera el contenido en su ruta original, sin sobrescribir archivos, y verifica los bytes antes de retirar la copia comprimida. Se mantiene la fecha de modificación. No se garantizan los permisos o atributos extendidos originales. Si existe una colisión, la copia sigue disponible.

Los archivos comprimidos siguen en **Mantenimiento** aunque su lote deje de figurar en el historial. El historial no es un respaldo. No borres la carpeta de soporte del monitor. Los registros pueden contener datos sensibles y no se cifran de forma adicional.

## Qué archivos se admiten

Solo registros propios con nombre y ruta de fecha reconocidos dentro de la carpeta de registros de Codex. Se exigen más de siete días sin modificaciones, un tamaño de 128 KiB a 16 MiB, un único enlace y comprobaciones de identidad, propietario y carpeta. El ahorro lógico debe superar 64 KiB y reducir los bloques asignados. Se comprueba un margen de escritura de 16 MiB además del tamaño de destino.

Solo se ofrece compresión automática tras confirmar el lote. El monitor no vacía carpetas desconocidas ni toma el tamaño de una caché como garantía de espacio recuperable. El [MCP](MCP.md) puede presentar una propuesta si lo autorizas. Solo puedes confirmar la compresión desde la interfaz local.
