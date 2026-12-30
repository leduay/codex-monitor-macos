# Desarrollo

La rama principal es main. Trabaja en ramas breves y abre una solicitud de cambios con el problema que resuelves, decisiones de privacidad y pruebas. Usa versiones semánticas con sufijo beta mientras la aplicación esté en evaluación.

| Directorio | Responsabilidad |
| --- | --- |
| Sources/Core | Inventario, diagnóstico local, lectura, copias, mantenimiento y transporte MCP |
| Sources/App | Ciclo de vida, preferencias y ventanas |
| Sources/Views y Sources/Design | Vistas de SwiftUI y componentes compartidos |
| Sources/CZstd | Interfaz C de compresión, derivación de claves y cifrado de flujos |
| Tests | Archivos ficticios creados en una carpeta temporal y prueba de integración |
| Scripts y Resources | Configuración de compilación, icono y avisos de terceros |

## Preparar una contribución

Haz un fork, crea una rama desde main y usa datos ficticios. Antes de crear commits revisa el nombre y correo configurados para Git. Puedes usar [el correo privado de GitHub](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/setting-your-commit-email-address). La identidad de los commits ya publicados forma parte del historial.

Ejecuta las pruebas antes de proponer cambios. La compilación de pruebas omite la comprobación de procesos únicamente para la carpeta de pruebas dentro de /private/tmp. El binario distribuido no contiene esa excepción.

```sh
python3 Tests/privacy.py
python3 Scripts/check_privacy.py
./comprobar.sh
./build.sh
python3 Tests/smoke.py
git diff --check
```

La prueba de integración mide el equipo donde se ejecuta, sin imprimir nombres ni contenidos. El flujo de GitHub Actions se ejecuta en solicitudes de cambio, al actualizar main y bajo demanda. No sube binarios ni informes.

En las pruebas manuales, comprueba la navegación con miles de sesiones, los estados vacíos, los permisos denegados, el modo claro y oscuro, la comparación con una referencia y los controles de mantenimiento bloqueados. Usa exclusivamente archivos ficticios para pruebas de escritura. No introduzcas capturas de datos privados ni artefactos del directorio de trabajo en Git.

Para crear una versión, prueba en un árbol limpio, revisa los archivos registrados y las licencias, actualiza el historial y etiqueta el commit. La beta se distribuye como código fuente. No adjuntes compilaciones locales.

## Antes de subir cambios

Revisa el diff preparado con `git diff --cached`. El control de privacidad comprueba el índice de Git. Con `python3 Scripts/check_privacy.py --history` revisa además las revisiones disponibles, mensajes, etiquetas e identidades. Si detecta algo, devuelve el identificador abreviado del objeto y el tipo de hallazgo. Investígalo en local. No pegues el objeto en un informe público.

Es un filtro heurístico. Las capturas, los mensajes y los archivos nuevos requieren revisión manual. GitHub Actions se ejecuta después de subir el código. Evita que los datos sensibles lleguen a la plataforma.
