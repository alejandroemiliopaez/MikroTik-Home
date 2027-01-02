# Actualización de clientes — 2027-01-01

- Nombres visibles basados en hostname DHCP y MAC; normalización y longitud limitada.
- Clave estable de alertas basada en el comentario de la cola, no en su nombre.
- Nueva base de medición cuando cambia la IP, se deshabilita la cola o se reinician los contadores.
- Conservación del umbral de más de 100 Mbps combinados durante cinco intervalos de un minuto.
- Instalador genérico LAB actualizado. Migraciones separadas para instalaciones HOME y LAB.
- Manual principal, guía técnica en español y guía detallada de identificación.
- Manuales completos en francés e inglés (instalación, operación, migración, Telegram y diagnóstico).
- La integración Telegram continúa siendo opcional; no contiene tokens, chat ID ni información privada.

La migración requiere pausar el scheduler existente, importar el archivo correspondiente y verificar colas, contadores y conectividad. No cambia rutas, NAT ni firewall. Revisión estática; prueba en RouterOS y publicación deben verificarse por separado.

## 2027-01-02 — Notificaciones y resumen periódico

- Añadidos módulos genéricos LAB y HOME para Telegram, con archivo privado separado y HTTPS verificado.
- Alerta de caída por WAN (solo DOWN) y entrega pendiente si no queda conectividad.
- Muestreo de bytes por cliente cada minuto, suma de subida/bajada y resumen cada 4 horas; reintento sin borrar acumulado si falla.
- Corrección de permisos mínimos de scripts y scheduler para conservar variables globales, incluyendo alerta de velocidad de 100 Mbps durante 5 minutos.
- Guías de instalación, pruebas, seguridad, limitaciones y reversión en español, inglés y francés. Pruebas de envío y acumulación en RouterOS 6.49.24; variantes genéricas requieren validación propia. Sin datos ni credenciales privadas.
