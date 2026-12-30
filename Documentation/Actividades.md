# Medir el coste de una tarea

Una actividad compara lo que ocurre en el Mac durante un intervalo elegido por ti. La etiqueta sirve para organizar las mediciones. La aplicación no identifica qué conversación, pestaña o agente causó los cambios.

## Primera medición

1. En **Medir tarea**, elige Navegación, Agentes, Complementos y MCP o Trabajo mixto. Mantén las dos opciones marcadas para reducir los inventarios durante la prueba.
2. Pulsa **Iniciar medición**. Espera a que termine el inventario inicial antes de empezar tu trabajo. Puedes seguir usando otras vistas. El enlace **Tarea en curso** del pie te devuelve al seguimiento.
3. Trabaja como de costumbre. **Medir ahora** dentro de la tarea añade una lectura ligera de memoria, swap y espacio libre. El botón de la barra superior y ⌘R realizan un inventario completo. **Procesos → Medir solo procesos** actúa exclusivamente sobre la tabla de procesos.
4. Pulsa **Finalizar y analizar**. El segundo inventario permite comparar las categorías de almacenamiento. Despliega **Cambios de almacenamiento** para ver las diferencias. **Ver ahora** muestra el contenido del inventario actual, que puede haber cambiado desde la medición.
5. Usa **Guardar resumen local** si deseas conservarlo. Puedes revisar hasta diez resúmenes, compararlos y quitar uno. Al llenar el historial, la aplicación pide confirmación antes de reemplazar el más antiguo. La siguiente actividad puede reemplazar un resultado temporal. Al salir se pierden la actividad en curso y el resultado temporal.

Los dos inventarios se incorporan al historial general de la aplicación como cualquier otra medición. Descartar la tarea o retirar un resumen conserva ese historial y todos los archivos de Codex. Las lecturas ligeras y el gráfico en directo no se guardan. Se conservan fechas, etiqueta predefinida, recuentos, extremos y totales de los inventarios en los resúmenes guardados. No se incluyen nombres de proyectos o sitios, rutas, PID ni títulos libres.

## Frecuencia y coste

Con la opción automática, se intenta añadir una lectura cada minuto durante la primera hora, mientras la app permanece abierta. El monitor omite lecturas si está ocupado o acaba de hacer un inventario. Tras una suspensión del Mac puede haber huecos. La pausa opcional de inventarios programados también se limita a una hora. Al finalizar o descartar la tarea vuelve a aplicarse la programación habitual. Durante la pausa, los avisos del inventario general conservan su última lectura completa.

En **Diagnóstico → Coste de Codex Monitor** compara los dos tipos de medición. La duración incluye esperas. La CPU es el tiempo de usuario y sistema consumido por el proceso de la app durante ese intervalo, incluida la interfaz. No incluye el coste de los procesos externos. El RSS propio se consulta en la lista de procesos y puede incluir memoria compartida. La lectura ligera evita recorrer las carpetas y consultar el índice de proyectos.

## Leer el resultado

| Señal | Interpretación y siguiente paso |
| --- | --- |
| Pico de renderizado y vuelta cerca del inicio | Comprueba si coincidió con una acción puntual. Repite la misma acción antes de cambiar ajustes. |
| Aumento del renderizado al finalizar | Abre Procesos, compara el número de procesos y ordénalos por aumento. Observa si baja al terminar el trabajo. |
| Crece el swap con menos espacio libre | El swap es de todo macOS. Revisa la presión de memoria en Monitor de Actividad. Sumar el swap al disco ocupado puede duplicar el cambio. |
| Aumenta una categoría | Revisa el desglose. El cambio neto no representa espacio recuperable. |
| Aumenta el perfil web | Abre Sitios web para comprobar la parte identificable. Mantén los datos que puedan contener sesiones o borradores. |
| Hay guiones o incidencias | Falta información o no hay dos inventarios comparables. Los extremos se calculan con los puntos observados. |

El gráfico conserva hasta 120 puntos recientes en memoria. Los extremos abarcan toda la actividad, con la salvedad de que puede haber picos entre lecturas. El RSS del grupo ya incluye el de renderizado. El mínimo libre se omite si cambia o falta la capacidad del volumen durante la serie.

Si el disco ocupado crece al menos 256 MiB, el cambio absoluto de los datos de Codex no supera el 25 % de esa cifra y el aumento de swap queda a un margen del 25 % del crecimiento del disco, se señala una coincidencia temporal. El monitor no asigna ese intercambio a Codex.

La interpretación marca cambios de al menos 256 MiB en renderizado, swap y ocupación sin atribuir. También destaca la categoría que más creció si alcanzó 64 MiB. Son criterios orientativos. Un ejemplo ficticio sería una subida de 800 MiB en el renderizado que termina solo 30 MiB sobre el inicio. El diagnóstico separa el pico del saldo final.

## Comparar sin cerrar trabajo

Guarda un primer resumen, repite una tarea de duración parecida con una sola condición distinta y pulsa **Comparar** junto al primer resumen o selecciónalo en **Comparar con**. Por ejemplo, compara una carga de páginas en serie con la misma carga en paralelo. La diferencia resta el valor elegido al que ves en pantalla. No necesitas cerrar sesiones, borrar cachés ni cambiar permisos para realizar la comparación.
