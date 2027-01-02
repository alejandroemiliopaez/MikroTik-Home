# Identificación automática de clientes DHCP y seguimiento de consumo

## Objetivo
Mostrar en WinBox **hostname - MAC** para cada dispositivo con una concesión IPv4 DHCP bound y mantener las alertas ligadas al comentario estable, no al nombre visible ni a la IP. El nombre es informativo, no autentica al dispositivo.

## Qué cambia
- Cada cola usa un hostname, de hasta 48 caracteres ASCII seguros; los demás caracteres se sustituyen por guion bajo. Si no hay hostname se usa DESCONOCIDO, siempre acompañado de la MAC.
- La clave permanente es el comentario `HOME-TRAFFIC-<MAC>` o `LAB-TRAFFIC-<MAC>`, según la instalación.
- Reutiliza las colas gestionadas, solo modifica nombre y target si cambian, y conserva el máximo existente. Las nuevas colas se crean con techo de 1 Gbps por sentido.
- Deshabilita las colas cuando no hay concesión bound para su MAC. No equivale a detectar desconexión Wi-Fi en tiempo real.
- Calcula subida + bajada con diferencias de bytes. Cinco intervalos consecutivos de 60 segundos por encima de 750.000.000 bytes disparan una advertencia local; equivale a más de 100 Mbps combinados. Si cambia el target, se deshabilita la cola, falta una muestra válida o cae el contador, se inicia una nueva ventana.
- Si existe el script Telegram opcional del prefijo correspondiente, se lo invoca al generar una alerta. No se incluye un bot ni se envían mensajes por defecto. El módulo opcional de [Telegram](../../TELEGRAM.md) incorpora alertas WAN y un resumen por cliente cada cuatro horas.

## Elegir el archivo
| Situación | Archivo |
|---|---|
| Instalación nueva, sin monitor previo | [monitoreo-consumo.rsc](../../monitoreo-consumo.rsc) (LAB) |
| Monitor instalado con prefijo HOME | [actualizacion-clientes.rsc](../../actualizacion-clientes.rsc) |
| Monitor instalado con prefijo LAB | [actualizacion-clientes-lab.rsc](../../actualizacion-clientes-lab.rsc) |

No instalar LAB y HOME simultáneamente sobre los mismos clientes. Los scripts de migración requieren los dos scripts existentes y no crean ni modifican schedulers.

## Migración en sitio (HOME)
1. Conectarse localmente con WinBox, confirmar RouterOS 6.x, exportar los scripts y hacer un backup privado. No publicar backups ni exports reales.
2. Confirmar scheduler y sus dependencias:
   ```routeros
   /system scheduler print detail where name="HOME-TRAFFIC-MONITOR"
   /system script print detail where name~"^HOME-TRAFFIC-"
   /queue simple print stats where comment~"^HOME-TRAFFIC-"
   ```
3. Verificar que el scheduler ejecuta SYNC y ALERT cada minuto. Pausarlo y comprobar que no hay tareas de estos scripts en ejecución:
   ```routeros
   /system scheduler disable [find where name="HOME-TRAFFIC-MONITOR"]
   /system script job print
   ```
4. En Safe Mode, cargar el archivo de migración en Files e importar:
   ```routeros
   /import file-name=actualizacion-clientes.rsc
   /system script run HOME-TRAFFIC-SYNC
   /queue simple print stats where comment~"^HOME-TRAFFIC-"
   ```
5. Verificar nombre, MAC, IP, límites, navegación y contadores. Si todo es correcto, preparar la primera muestra y reactivar el scheduler:
   ```routeros
   /system script run HOME-TRAFFIC-ALERT
   /system scheduler enable [find where name="HOME-TRAFFIC-MONITOR"]
   ```
6. Confirmar Run Count, estado de scheduler y ausencia de errores de script. No ejecutar manualmente ALERT con el scheduler activo; las muestras dejarían de corresponder a 60 segundos. Salir de Safe Mode una vez validada la conectividad.

Para migrar LAB, sustituir HOME por LAB en los comandos y utilizar el archivo `actualizacion-clientes-lab.rsc`. Si el scheduler tiene otro nombre, pausar la tarea real antes de importar.

## Validación y reversión
La primera muestra establece una base; se requieren cinco intervalos posteriores válidos para una alerta de exceso sostenido. Probar con tráfico controlado, no saturar deliberadamente un enlace en producción. Comprobar que el conteo vuelve a cero al caer por debajo del umbral y que una nueva ráfaga de cinco intervalos alerta otra vez. Si el contador se reinicia, no debe interpretarse como consumo. Comprobar la ventana de detección nuevamente tras migrar.

Ante cualquier error, mantener el scheduler detenido, restaurar las fuentes previas de SYNC y ALERT desde el respaldo privado y verificar el estado. Reactivar solo la tarea correcta y comprobar navegación. La migración no elimina colas ni reinicia intencionalmente los contadores, pero la versión y los cambios de target pueden producir reinicios de estadísticas. No se garantiza conservar contadores al modificar colas.

## Limitaciones
Una MAC privada puede cambiar y crear una nueva identidad. Un dispositivo puede tener varias IP o usar una IP manual; el monitor asume una concesión IPv4 bound por MAC. Las colas cuentan tráfico que cruza el router; FastTrack, IPv6 y tráfico local puenteado pueden no estar representados. Los contadores de RAM no constituyen históricos diarios o mensuales. RouterOS 6.x requiere prueba en el modelo/versión objetivo. No publicar datos reales de clientes, credenciales ni tokens.

## Permisos y resumen periódico
La alerta y el scheduler de tráfico necesitan `read,write,policy,test` para conservar variables globales entre muestras; las plantillas actualizadas aplican esa política. El módulo opcional de Telegram usa el mismo prefijo y conserva el volumen de cada período en RAM. Consultar la [guía de instalación y pruebas](../../TELEGRAM.md) antes de habilitarlo.
