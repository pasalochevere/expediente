# PC-EASY-01G.3 · Instalación comercial cerrada

31/12/2026. GAS autorizó la primera venta y luego indicó esperar a la próxima venta verificada. No se asignó ninguna venta histórica ni se ejecutó autorizar.sql.

- Se verificó la coincidencia de los cinco archivos originales y las seis definiciones SQL con sus permisos. Las ocho comprobaciones previas pasaron.
- Se instaló la migración pc_easy_g3_cumbia_single_sale_closed. Las cuatro funciones de control son ejecutables por el servidor y están denegadas a anon y authenticated.
- El commit cafb37027906259bc467a29263151280c1f9f57b contiene únicamente los tres archivos comerciales de interfaz. Los cinco archivos publicados, incluidos acceso v44 y entrega v16, coincidieron con el paquete G.3. Se mantuvo la configuración JWT de cada servidor. Se conservaron las llamadas especiales de Tutti Party y Bingo Kids.
- Chrome autenticado cargó el historial del administrador. Otra sesión interna mostró el acceso activo en Mi biblioteca y ambos PDF protegidos en Descargas. No se volvió a activar la licencia ni se repitieron las descargas. Los diez accesos Cumbia activos conservaron titular verificado, dispositivo autorizado para entrega y ningún exceso de cupo.
- Estado final con 0 de 36 SKU abiertos, 0 reservas, 0 enlaces ML y 8 licencias Cumbia pendientes sin correo. No se contactó a compradores.
- Próxima operación elegible: confirmar pago, cuenta vendedora, ausencia de devolución, referencia de 16 dígitos, correo acreditado y canal autorizado. Buscar o generar una sola licencia comercial disponible de BINGO-CACH-30. Con esos datos aplicar la reserva en sesión privada y recargar el historial antes de emitir. No enviar automáticamente. El script de reserva corrige la barra inicial duplicada del comando de psql. No se ejecutó sobre datos de ventas.
- Ante incidente, detener.sql antes de restaurar archivos. Preservar titulares, dispositivos, fechas y registros. Los documentos del PR son seguimiento técnico. No se requiere fusionar los archivos de QA para que el despliegue existente funcione.
