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
