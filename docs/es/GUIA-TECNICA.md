# Guía técnica y operativa — MikroTik Home

## Alcance
Plantillas genéricas para RouterOS 6.x: tres enlaces WAN y una LAN con DHCP central. No son un export de una red concreta. Revisar la compatibilidad, capacidad y topología antes de importar. RouterOS 7 requiere adaptación.

## Arquitectura
Los tres proveedores se conectan al router. La LAN distribuye acceso mediante switches y puntos de acceso. La clasificación de conexiones por pares de direcciones distribuye sesiones; cada tabla marcada tiene una ruta preferente y dos alternativas. NAT, DNS, DHCP, firewall y tabla principal deben existir previamente. El failover combina sondas ICMP externas fijadas a cada enlace, rutas de seguridad y Netwatch.

## Instalación
1. Consultar el [manual principal](../../README.md).
2. Registrar versión, interfaces, subredes y gateways reales de manera privada; respaldar la configuración.
3. Adaptar los ejemplos y revisar conflictos con reglas existentes. Usar una sesión local y Safe Mode.
4. Verificar rutas y sondas antes de habilitar balanceo. Probar navegación y recuperación en una ventana controlada.
5. Instalar solo los módulos requeridos. Si ya existe el monitor, seguir la [guía de migración](IDENTIFICACION-CLIENTES.md), no duplicar colas ni scripts.

## Componentes
| Componente | Archivo | Verificación |
|---|---|---|
| Balanceo por conexiones | [balanceo-tres-wan.rsc](../../balanceo-tres-wan.rsc) | Rutas marcadas y contadores |
| Failover | [monitoreo-failover.rsc](../../monitoreo-failover.rsc) | Sondas por WAN y recuperación |
| Inventario | [inventario-clientes.rsc](../../inventario-clientes.rsc) | Concesiones DHCP y tabla bridge |
| Historial DHCP | [historial-dhcp.rsc](../../historial-dhcp.rsc) | Eventos en memoria |
| Consumo | [monitoreo-consumo.rsc](../../monitoreo-consumo.rsc) | Colas con hostname/MAC, bytes y alertas |
| Actualización | [Guía de identificación](IDENTIFICACION-CLIENTES.md) | Migración de HOME o LAB |
| Telegram | [Guía de instalación](../../TELEGRAM.md), [LAB](../../notificaciones-telegram-lab.rsc) / [HOME](../../notificaciones-telegram-home.rsc) | Pruebas de caída, velocidad y resumen |

## Operación: WinBox
- IP > DHCP Server > Leases: dirección, hostname y concesión.
- Bridge > Hosts: MAC aprendidas y puerto.
- Queues > Simple Queues: nombre del dispositivo, Target, Rate, Bytes y Packets. Ver estadísticas de subida y bajada.
- Tools > Netwatch: estado de cada sonda.
- System > Scheduler y System > Scripts: intervalo, Run Count y errores.
- Log: eventos DHCP, disponibilidad y alertas de tráfico.

La alerta se dispara por cinco muestras consecutivas de 60 segundos con más de 100 Mbps combinados, no por volumen total ni cuota mensual. El historial DHCP guarda 1500 eventos rotativos en RAM; no persiste después del reinicio. Para gráficos históricos utilizar un colector protegido y definir una retención. Telegram es opcional y necesita un bot y chat autorizados.

## Alertas de caída e informes cada 4 horas

El complemento Telegram lee el estado de las sondas Netwatch cada 30 segundos, notifica solo DOWN y espera conectividad si caen todos los enlaces. El informe toma muestras cada minuto de las colas identificadas por comentario estable y suma subida + bajada durante cuatro horas desde su línea base. Identifica cada dispositivo por nombre/MAC y muestra el total general en MB decimales.

Para instalar, configurar un archivo privado local con token y chat ID, validar TLS, elegir el instalador LAB o HOME que corresponda al prefijo del monitor existente, probar los tres envíos y habilitar las tareas siguiendo la [guía completa](../../TELEGRAM.md). Los scripts/schedulers que mantienen estado requieren `read,write,policy,test`. No se cambian rutas, Netwatch, NAT ni colas. El período parcial y avisos pendientes se pierden si se reinicia el router; un fallo de envío prolonga el período hasta la entrega. La versión genérica requiere validación propia.

## Diagnóstico
| Síntoma | Revisar |
|---|---|
| Sin Internet | Rutas principales, gateways, NAT y mangle |
| Failover incorrecto | Sondas, rutas /32, blackhole y comentarios |
| Clientes sin nombre | Hostname anunciado por DHCP y coincidencia de MAC |
| Contadores en cero | FastTrack, colas superpuestas y trayectoria del tráfico |
| Alertas ausentes | Scheduler cada minuto, permisos, logs, umbral e intervalos válidos |
| Telegram no entrega | DNS, reloj, TLS, token local y chat autorizado |

## Criterios de aceptación
- Navegación normal y administración local accesible.
- Conmutación y recuperación verificadas en mantenimiento controlado.
- Colas identificadas, contadores coherentes y alerta validada.
- Sin incremento inaceptable de CPU o latencia.
- Sin tokens, exports ni identificadores reales publicados.

## Reversión
Seguir el [manual principal](../../README.md) y la [guía de migración](IDENTIFICACION-CLIENTES.md). Deshabilitar exclusivamente los componentes propios del ejemplo. Verificar tabla principal y vías de administración antes de retirar rutas marcadas. Restaurar el respaldo si corresponde.

## Limitaciones
El balanceo no agrega capacidades para una única descarga. Las sesiones NAT pueden interrumpirse al conmutar. Un destino ICMP caído no demuestra por sí solo una caída del ISP. Una concesión bound no confirma presencia física. Las plantillas actualizadas fueron revisadas estáticamente; requieren validación en RouterOS antes de producción.

## Referencias
- [Documentación oficial RouterOS](https://manual.mikrotik.com/)
- [Telegram Bot API](https://core.telegram.org/bots/api)
