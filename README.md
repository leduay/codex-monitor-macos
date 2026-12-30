# Codex Monitor

[![Pruebas en macOS](https://github.com/leduay/codex-monitor-macos/actions/workflows/macOS.yml/badge.svg?branch=main)](https://github.com/leduay/codex-monitor-macos/actions/workflows/macOS.yml)

**Beta para macOS** · [Versiones publicadas](https://github.com/leduay/codex-monitor-macos/releases) · SwiftUI · Interfaz en español · [English overview](Documentation/English.md)

Una ventana para investigar por qué cambia el espacio libre mientras trabajas con Codex. Separa los datos locales, la memoria de los procesos y el intercambio de macOS. Puedes explorar sesiones comprimidas, preservar una conversación y evaluar acciones sin cerrar tu trabajo.

Proyecto independiente sin afiliación con OpenAI. [Compilar desde el código fuente](#compilar-y-probar) · [Guía](Documentation/Guia.md) · [Seguridad](SECURITY.md) · [Colaborar](CONTRIBUTING.md)

## Optimizar ahora

En **Resumen** puedes [calcular el ahorro, comprimir y recuperar registros de diagnóstico antiguos](Documentation/Optimizar.md). La simulación funciona mientras trabajas. Para aplicar o deshacer una operación, el monitor requiere que Codex y ChatGPT estén cerrados. Antes de confirmar puedes excluir archivos. Los resultados indican cuánto cambió la ocupación en disco.

## Consultar desde Codex

La app funciona por sí sola. En [Asistente](Documentation/Asistente.md) puedes conectar el servidor MCP local y la Skill sin claves API adicionales. Elige los permisos, comprueba la conexión y copia una consulta a tu conversación habitual. Las propuestas son opcionales. Cada cambio necesita revisión y confirmación en esta Mac. [Hoja de ruta](ROADMAP.md).

## ¿Qué está creciendo?

| Pregunta | Dónde mirar | Cómo interpretarlo |
| --- | --- | --- |
| ¿Qué cambia durante una tarea? | Medir tarea | [Compara dos actividades](Documentation/Actividades.md) y separa los picos de los cambios que persisten. |
| ¿Qué sitios guardan más datos? | Sitios web | [Revisa el espacio atribuible](Documentation/Sitios.md) con los nombres ocultos inicialmente. |
| ¿Cuánto cuesta medir? | Diagnóstico | Compara tiempo, CPU y RSS del monitor para un inventario y una lectura ligera. |
| ¿Cuánta memoria usa el renderizado? | Navegador → Ver procesos | RSS de los procesos identificados. Pueden incluir la interfaz y compartir memoria. |
| ¿Qué proceso creció más? | Navegador → Ver procesos → Mayor aumento | Pulsa **Medir solo procesos** para [comparar dos lecturas](Documentation/Guia.md#comparar-procesos-sin-volver-a-recorrer-el-disco) sin volver a recorrer el disco. |
| ¿Es un pico o sigue subiendo? | Navegador → Tendencia | [Consulta las cuatro mediciones](Documentation/Guia.md#cuándo-aparece-aumento-sostenido) y comprueba si también hay más procesos. |
| ¿La RAM está afectando al disco? | Evolución → Swap | Compara el intercambio de todo el Mac con el espacio libre y el RSS. La coincidencia temporal es una pista. |
| ¿Qué ocupa el navegador en disco? | Navegador → Perfil y caché | Los datos persistentes y los recursos temporales se miden por separado. |
| ¿Qué proyectos llevan meses sin cambios en sus sesiones? | Sesiones → Todo el proyecto | [Filtra por antigüedad](Documentation/Sesiones.md), protege lo importante y compara JSONL con ZST. |
| ¿Cuánto costaría guardar una copia? | Sesiones → Simular y copiar… | Calcula el tamaño de destino. Los originales se conservan. Verifica cada archivo desde Copias. |
| ¿Qué son los archivos .jsonl.zst? | Proyectos → Leer | Son registros comprimidos con Zstandard. Puedes inspeccionar una vista limitada en memoria. |
| ¿Qué puedo revisar sin perder trabajo? | Mi plan | Simula una selección y protege categorías. No ejecuta una limpieza. |

> **Antes de compartir un problema** usa datos ficticios. Una captura, una ruta o un informe agregado pueden revelar información personal.

## Para empezar

Abre la aplicación en `dist/Codex Monitor.app` después de compilarla. No instala servicios, extensiones ni elementos de inicio.

En la barra superior puedes elegir **Claro**, **Oscuro** o **Sistema**. La primera vez se abre en Claro. El monitor recuerda la selección al volver a abrirlo.

1. En **Resumen**, fija una referencia antes de iniciar una tanda de tareas. Pulsa ⌘R para volver a medir. Elige el modo manual o un intervalo de 5, 15, 30 o 60 minutos en la barra lateral.
2. En **Cambios**, compara con la medición anterior, una referencia fija o la muestra más próxima a una hora, un día o una semana atrás. Despliega una categoría para entenderla, ver el desglose o incluirla en el plan si es elegible.
3. En **Diagnóstico**, identifica cambios que justifican una revisión. Las recomendaciones se calculan localmente. La app no abre chats para generarlas.
4. En **Proyectos**, filtra por carpeta y formato. **Leer** abre una vista limitada en memoria de la sesión elegida. El menú de la fila permite crear una copia cifrada.
5. En **Mi plan**, simula una selección o protege categorías. La suma de la selección no garantiza el espacio recuperable.
6. **Mantenimiento** permite gestionar registros individuales y acceder al mismo optimizador por lotes. Requiere que ChatGPT y Codex ya estén cerrados.

La app no borra cachés, no mata procesos, no abre cookies ni escribe en las bases de Codex. El acceso a cada sitio sigue dependiendo de sus propias políticas de expiración. Consulta [la guía de uso y recuperación](Documentation/Guia.md) antes de intervenir.

## Compilar y probar

Se necesitan macOS, las herramientas de desarrollo de Apple, Homebrew y Python 3 para la prueba de integración. La compilación apunta a la versión principal y la arquitectura del equipo de compilación.

```sh
git clone https://github.com/leduay/codex-monitor-macos.git
cd codex-monitor-macos
brew install zstd libsodium
python3 Tests/privacy.py
python3 Scripts/check_privacy.py
./comprobar.sh
./build.sh
python3 Tests/smoke.py
open "dist/Codex Monitor.app"
```

Las bibliotecas se enlazan estáticamente. Es posible indicar las rutas con ZSTD_ROOT y SODIUM_ROOT. Sus licencias se incluyen en Resources y en el paquete. La firma es local ad hoc. No hay una distribución pública notarizada.

## Integración opcional

```sh
"dist/Codex Monitor.app/Contents/MacOS/CodexMonitor" --report
```

El informe JSON usa bytes y excluye nombres de proyectos, rutas, mensajes y argumentos de procesos. El modo `--mcp` ofrece cuatro consultas iniciales y dos herramientas opcionales de propuesta y verificación mediante entrada y salida estándar. La conexión guiada requiere confirmación. [Integración y límites de privacidad](Documentation/MCP.md).

## Desarrollo

La rama `main` contiene cambios revisados y puede adelantarse a la última versión publicada. Para reproducir una entrega concreta, usa la etiqueta correspondiente en [Releases](https://github.com/leduay/codex-monitor-macos/releases). Las entregas en evaluación se identifican como *pre-release*.

- [Historial de versiones](CHANGELOG.md)
- [Próximos hitos](ROADMAP.md)
- [Privacidad y seguridad](SECURITY.md)
- [Arquitectura y colaboración](CONTRIBUTING.md)

## Licencia

El código propio y su documentación se distribuyen bajo la [licencia MIT](LICENSE). Puedes usarlos, modificarlos y redistribuirlos conservando el aviso de autoría y la licencia.

Los avisos de [Zstandard](Resources/Zstandard-LICENSE.txt) y [libsodium](Resources/libsodium-LICENSE.txt) se conservan por separado.
