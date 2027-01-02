# Notificaciones Telegram y consumo periódico — RouterOS 6.x

Complemento opcional de [monitoreo-consumo.rsc](monitoreo-consumo.rsc) y [monitoreo-failover.rsc](monitoreo-failover.rsc). No es un export ni modifica rutas, NAT, firewall, colas o los scripts de Netwatch.

## Funciones

| Evento | Comportamiento |
|---|---|
| WAN caída | Consulta Netwatch cada 30 segundos; avisa solo al entrar en estado down. Usa las sondas WAN ya configuradas (20 s en el ejemplo). |
| Velocidad elevada | Más de 100 Mbps combinados en cada una de cinco muestras de un minuto, una alerta por episodio. |
| Resumen de consumo | Muestra cada minuto; informe después de cuatro horas desde la primera muestra y cada cuatro horas posteriormente. Incluye nombre/MAC de cola y total de subida + bajada por cliente, más total general en MB decimales. |

No se bloquea a los clientes. Si todos los enlaces caen, la alerta espera hasta que alguna sonda vuelva a estar activa. Un fallo de sonda no siempre implica caída real del ISP; no se notifica recuperación.

## 1. Preparar el bot

1. En Telegram, abrir [@BotFather](https://t.me/BotFather), enviar /newbot y elegir nombre de usuario terminado en bot.
2. Guardar el token en un gestor de contraseñas. Abrir el bot y enviar /start desde el chat privado receptor.
3. Obtener el chat ID únicamente de una sesión local de confianza. En PowerShell, este ejemplo no escribe el token literalmente en el historial:

~~~powershell
$secure = Read-Host "Token del bot" -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
    $token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    $updates = Invoke-RestMethod -Uri ("https://api.telegram.org/bot{0}/getUpdates" -f $token)
    $updates.result | ForEach-Object { $_.message.chat.id } | Where-Object { $_ } | Select-Object -Unique
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
    Remove-Variable token,secure,updates -ErrorAction SilentlyContinue
}
~~~

Si no hay resultados, enviar otro mensaje al bot; getUpdates no funciona con un webhook activo.

## 2. Preparar RouterOS

- Respaldar la configuración de modo privado, revisar versión, fecha/hora, DNS y conectividad HTTPS. Usar una sesión de administración de confianza.
- Validar HTTPS con /tool fetch url="https://api.telegram.org/robots.txt" check-certificate=yes keep-result=no. En RouterOS 6 puede ser necesario importar la CA pública raíz correcta, obtenida de su emisor oficial y verificada por huella. No desactivar la verificación TLS.
- Elegir **LAB** para instalación genérica nueva, o **HOME** si el monitor existente y los comentarios de colas/Netwatch usan ese prefijo. No mezclar los prefijos.
- Crear localmente el archivo de configuración privado LAB-TELEGRAM-PRIVATE.txt (o HOME-TELEGRAM-PRIVATE.txt), en ASCII, una sola línea, sin BOM ni salto final: TOKEN_REAL|CHAT_ID_REAL. Sustituir ambos valores; no incluir comillas. Subirlo al router mediante Files en WinBox y eliminar la copia temporal en texto claro de la PC. Evitar rutas de almacenamiento volátil si el dispositivo requiere una ubicación persistente; en ese caso adaptar exclusivamente la referencia al archivo en los scripts.
- Solo administradores de confianza deben acceder al router, al archivo y a los respaldos. El archivo no está cifrado en el router. Nunca publicarlo, subir un export real ni habilitar logging de URL con token. Si se expone el token, revocarlo en BotFather.

## 3. Instalación y activación

Requisitos: debe existir el monitor de clientes y sus colas, y sondas Netwatch activas con comentarios LAB-WATCH-* (o HOME-WATCH-*). No importar sobre un módulo Telegram previo; revisar la migración manual antes. Las tareas nuevas quedan deshabilitadas.

~~~routeros
/import file-name=notificaciones-telegram-lab.rsc
~~~

Para HOME, utilizar [notificaciones-telegram-home.rsc](notificaciones-telegram-home.rsc) y reemplazar LAB por HOME en todos los comandos siguientes.

En un monitor anterior, pausar el scheduler de tráfico, esperar que termine su ejecución, actualizar permisos y reactivarlo cuando corresponda. La política adicional policy y test permite conservar variables globales entre ejecuciones programadas. No habilitar dont-require-permissions.

~~~routeros
/system scheduler disable [find where name="LAB-TRAFFIC-MONITOR"]
/system script set [find where name="LAB-TRAFFIC-ALERT"] policy=read,write,policy,test
/system scheduler set [find where name="LAB-TRAFFIC-MONITOR"] policy=read,write,policy,test
~~~

Prueba sin provocar corte ni modificar el contador real: 

~~~routeros
:global LABAlertText "PRUEBA TRAFICO"; /system script run LAB-TELEGRAM
:global LABWanTest true; /system script run LAB-WAN-ALERT
/system script run LAB-USAGE-REPORT
:global LABUsageTest true; /system script run LAB-USAGE-REPORT
~~~

Confirmar los tres mensajes en el chat privado. Verificar el resumen después de generar tráfico real y otra muestra (la primera establece la línea base). Después habilitar:

~~~routeros
/system scheduler enable [find where name="LAB-TRAFFIC-MONITOR"]
/system scheduler enable [find where name="LAB-WAN-MONITOR"]
/system scheduler enable [find where name="LAB-USAGE-MONITOR"]
/system scheduler print detail
/log print where message~"LAB-WAN-ALERT|LAB-USAGE-REPORT|LAB-TELEGRAM"
~~~

Revisar aumento de Run Count y evolución de LABUsageTotals sin imprimir la credencial. Para una prueba completa del scheduler, activar el flag de prueba desde una tarea temporal con iguales permisos y retirarla después. Validar con tráfico de prueba y en una ventana de mantenimiento si se realiza un corte físico.

## 4. Operación y límites

- Los datos se calculan por diferencia de contadores de las Simple Queues etiquetadas. Se incluyen los dispositivos registrados aunque estén desconectados; los nuevos clientes entran al detectarse. No se contabiliza tráfico que no atraviesa las colas, ni necesariamente solo tráfico de Internet.
- Los contadores de período y avisos pendientes residen en RAM. Un reinicio pierde el período parcial y los avisos pendientes. Un reset o eliminación de cola entre muestras puede perder tráfico; la MAC privada puede separar una misma persona en varios dispositivos.
- El resumen comienza en la activación (no a horas fijas). Tras una entrega correcta, el acumulado vuelve a cero sin reiniciar las colas. Si falla el envío se conserva el acumulado y se vuelve a intentar; el período puede prolongarse, y los mensajes multipágina podrían duplicarse tras un fallo parcial. No se garantiza entrega durante indisponibilidad total.
- Telegram recibe nombres/MAC y métricas: usar exclusivamente un chat autorizado. No transmite contenido de navegación. El nombre anunciado por DHCP es informativo.
- El envío usa HTTPS con codificación de los caracteres del mensaje y sin token literal en el script. Los nombres no ASCII quedan normalizados.
- Los scripts se derivan de una prueba en RouterOS 6.49.24: verificación TLS, envío manual y desde scheduler, y acumulación real. Las variantes genéricas LAB/HOME empaquetadas requieren prueba propia; no se validó un corte físico ni se esperó un período completo de cuatro horas.

## 5. Reversión

Deshabilitar y, solo si se desea retirar el módulo, eliminar los schedulers LAB-WAN-MONITOR y LAB-USAGE-MONITOR y los scripts LAB-WAN-ALERT, LAB-USAGE-REPORT y LAB-TELEGRAM (o correspondientes HOME). El monitor de tráfico puede seguir registrando alertas locales con sus permisos correctos. Eliminar el archivo privado únicamente si ya no se usa. No retirar sondas, rutas ni colas para desinstalar las notificaciones.

## Referencias

- [Telegram Bot API](https://core.telegram.org/bots/api)
- [BotFather](https://core.telegram.org/bots/features)
- [RouterOS scripting](https://help.mikrotik.com/docs/spaces/ROS/pages/47579229/Scripting)
- [Persistencia de variables globales en tareas programadas](https://forum.mikrotik.com/t/scheduler-does-not-persist-global-variables-environment-between-runs/268971)
