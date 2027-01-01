# Easy Universal · 31/12/2026

La publicación comercial d283e8b9223f468efc738b891d52deafe6aad009 conserva el flujo tradicional y agrega emisión Easy individual para Mercado Libre. La página de comprobación aislada admite un filtro de producto a partir de 96f5764. Acceso v46, entrega v18, administración v31 y Easy v2. Las migraciones qa.sql e install.sql ya se aplicaron. No ejecutarlas de nuevo.

## Operación

El catálogo digital configura la modalidad y la disponibilidad. La ficha de producto aporta la ruta, la vigencia y los dispositivos. La configuración privada de Easy registra las excepciones de entrega. Los permisos para vender en el checkout, publicar anuncios y vender Kids permanecen independientes. El alta en Easy no publica ni cobra.

El administrador comprueba la licencia sin modificarla antes de ofrecer la emisión. Solo el operador autenticado puede confirmar una referencia de venta exacta, con pago, vendedor y correo verificados externamente. La reserva, el vínculo con el correo y la creación del enlace se confirman en una misma transacción. No se permite cambiar el titular de una reserva. El vínculo dura siete días. El comprador necesita confirmar el correo en el mismo navegador. Se conservan las cuotas de correo. El administrador permite copiar el mensaje, sin enviarlo.

## Controles ejecutados

- 48 productos inventariados, 26 elegibles y 22 excepciones. Quedan fuera las credenciales maestras. No se cambiaron contenidos ni QR.
- Los cinco Bingos conservan sus resultados anteriores. La página interna activó 22 licencias DIRECT adicionales con sesión verificada. Chrome comprobó la respuesta de 15 rutas de aplicaciones, tres juegos protegidos y 26 archivos en memoria. Se registraron 26 recepciones en el servidor. La entrada al producto no equivale a una partida completa. El caso 002 se excluyó por el segundo registro de autorización de salas.
- En cada una de las 22 licencias nuevas se comprobó segundo dispositivo, rechazo del tercero, titular ajeno y vencimiento en transacción revertida. Son identificadores de dispositivo del servidor. No se emplearon tres equipos físicos.
- La consulta de permisos para licencias históricas vigentes con dispositivo devolvió 59 de 59 para aplicaciones, 31 de 31 para descargables y 4 de 4 para híbridos. Se preserva la ruta histórica de registros activos incompletos.
- Se comprobó la aparición de la opción de emisión en dos vistas previas sin modificar las ventas. Ninguna reserva ni entrega comercial real durante el cierre. La confirmación por correo se acredita con la evidencia previa. No se volvió a solicitar correo.
- Se verificó la suspensión por SKU en una transacción revertida. La cantidad elegible pasó de 26 a 25 y regresó a 26. No se revocaron enlaces comerciales reales.

## Incorporación por configuración

1. Configurar un SKU nuevo en pc_digital_catalog y pc_library_display. Para una aplicación incluir en pc_products la URL propia de la aplicación compatible. Para un descargable registrar PDF privados habilitados con nombre, ruta y tamaño correctos. Para un híbrido estándar usar la ruta de aplicación y los PDF. El contrato actual es 8760 horas y dos dispositivos. Un juego que requiera un protocolo de entrega nuevo exige un adaptador específico.
2. Ejecutar onboard.sql en psql con acceso administrativo y el operador de pruebas existente. Solo admite altas nuevas. No abre ventas.
3. Desde la cuenta interna abrir qa-easy-g3/universal.html?sku=CODIGO. Comprobar el resultado del producto y sus controles específicos. La página usa las licencias aisladas. No permite emitir ventas. Para un híbrido estándar comprobar también el inicio autorizado del juego.
4. Revisar la fila de easy01f.inventory. Ejecutar easy01f.certify con SKU, revisión exacta y dos booleanos que indican si se comprobó la ruta de aplicación y el juego del híbrido. Estos dos controles los acredita el operador según la evidencia del navegador. La función contrasta catálogo, revisión de prueba, titular, dispositivo, vigencia y eventos de entrega antes de habilitar. Si cambia el manifiesto de recursos se bloquean las nuevas emisiones hasta recertificar.
5. Para detener nuevas emisiones usar suspend.sql. Conserva titulares y licencias activas, revoca enlaces comerciales pendientes del SKU y retiene las reservas. El portal tradicional sigue disponible.
