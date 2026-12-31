# PC-EASY-01G.1 · Una venta de BINGO-CACH-30

Estado al 31/12/2026. Candidato en revisión. Sin despliegue, sin emisión comercial y sin permisos para contactar compradores.

## Evidencia real

- La sesión original de F.1 en Chrome muestra Mi biblioteca, Imprimibles, BINGO MUSICAL · Cachengue · 30 cartones, ACTIVO y VER DESCARGAS. La captura se entrega en privado. La consulta de Auth, licencia y canje confirmó el mismo titular, 8760 horas, un dispositivo de dos y vencimiento visible el 31/12/2027.
- Los dos objetos privados habilitados son application/pdf. BN V4_1 mide 960248 bytes y COLOR V4_1 mide 1300076 bytes. Los tamaños y ETag coinciden con las copias locales del piloto. Poppler renderizó todas las páginas de ambas copias, 25 por archivo. No se descargaron de nuevo ni se repitieron las pruebas de Gas.
- El mensaje de confirmación de F.1 llegó a Gmail. La cuota efectiva del proyecto requiere sesión de administración. El candidato permite dos solicitudes de correo por hora móvil en PC-EASY y exige 60 segundos entre intentos del mismo enlace. Es una decisión conservadora independiente del proveedor. El enlace dura siete días y exige una sesión confirmada posterior a la solicitud, dentro de 30 minutos.
- Ningún producto habilitado en el control comercial rápido. No hay canjes emitidos para Mercado Libre. Las licencias pendientes de este SKU requieren verificar el correo fuera del enlace antes de asignarlo.

## Integración y pruebas

La base corresponde a las seis funciones de F.1 cotejadas contra el servidor. La activación manual por código o compra asignada y el registro de dispositivo usan el mismo motor que el canje. La liberación toma el mismo bloqueo de licencia. Si gana el código se revoca el enlace pendiente. Si gana el enlace, el mismo titular puede reutilizar su dispositivo sin renovar la vigencia. Los otros SKU conservan su ruta. Las llamadas a pc_bmk05_activate, pc_bmk05_register_device y pc_tp_register_device coinciden línea por línea con v43.

Desde esta carpeta ejecutar bash tests/rung.sh en una máquina aislada con pgserver y psycopg2. Solo tests/install.sql reproduce la base F.1 para pruebas. Nunca ejecutarlo en la base compartida. Pruebas de integración en PostgreSQL local con datos de ensayo y esquema mínimo de Auth. Sin llamadas de correo y sin operaciones sobre clientes. En resultados.txt cada fila indica ronda, resultados de enlace y vía tradicional, y cantidad de altas aceptadas entre cuatro solicitudes al segundo cupo. Doce rondas correctas. Se verificaron denegación a otro titular, vencimiento, archivo, revocación, reintento, cuota, permisos, liberación, cierre y exclusión de otros SKU. No certifica una venta externa.

## Secuencia condicionada a GAS

1. Verificar cuota y remitente, pago, cuenta vendedora, estado, ausencia de devolución, canal y correo del comprador. No abrir con correo desconocido. No registrar datos de ventas en GitHub.
2. Comparar los originales con bases.sha256. Aplicar servidores.patch sobre las exportaciones de acceso v43 y entrega v15 y descargas/index.html. El parche fue reaplicado y los tres archivos resultantes cotejados byte a byte. TypeScript procesado con esbuild y admin.js comprobado con node --check.
3. Instalar integracion.sql una sola vez con el acceso comercial cerrado. Publicar el cliente de descargas con identificador de dispositivo, los servidores actualizados con la configuración de autenticación vigente y admin.js como admin-licencias/pc-easy-01f.js con versión de caché nueva. Verificar la propagación antes de abrir. Revalidar el flujo real del administrador y la entrega protegida de la versión desplegada con cuenta interna antes de autorizar el envío. No abrir si falla.
4. Solo para una referencia verificada, ejecutar autorizar.sql en sesión privada con variables de psql venta y correo. La tabla admite una sola licencia. El administrador deberá recargar el historial, revisar el destinatario, generar y confirmar. Copiar no envía el mensaje. No compartir sin permiso específico. Cada reemisión invalida el enlace pendiente anterior.
5. Ante error, ejecutar detener.sql. Conserva la reserva, la titularidad y los accesos activos. Evitar revertir servidores mientras haya canjes en curso. Si hay que retirar el cambio, restaurar solo los archivos versionados afectados, conservando datos y controles de entrega de licencias canjeadas.
