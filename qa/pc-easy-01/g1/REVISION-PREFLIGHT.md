# PC-EASY-01G.1 — Revisión previa al despliegue (31/12/2026)
Continuación de G.1, commit 44bc0be. No se repiten las pruebas certificadas por Gas ni las rondas locales anteriores. No se despliega ni se habilita ninguna venta.

## Evidencia nueva, consultas reales de solo lectura
- Comprobado el ajuste de los seis bloques de servidores.patch a access v43, digital-delivery v15 y descargas/index.html de main: 6/6 coinciden exactamente con las líneas base. Esto comprueba aplicabilidad, no ejecución del parche desplegado. Repetir comprobación si cambia alguna fuente.
- Cumbia: 18 registros, 10 activos vigentes; 0 con discrepancia de titular/confirmación en la consulta, 0 sin dispositivo registrado de su titular, 0 por encima de su límite. Ocho pendientes de Mercado Libre sin email asociado. Las cifras incluyen la prueba F.1 cuando coincide el filtro; no equivalen a ventas.
- Dos PDF V4.1: BN 960248 bytes, color 1300076 bytes. Ambos objetos existen en bucket privado y sus tamaños de metadatos coinciden exactamente con el catálogo. No se descargaron de nuevo. Se conservan las pruebas previas de renderizado y de Gas.
- El frontend activar/ usa pc_device_id en localStorage; el parche de descargas usa la misma clave. No acredita funcionamiento entre navegadores.
- G.1 propone una reserva única de venta, correo previamente verificado y todos los demás SKU cerrados. No solicitar email por un canal que no lo permita. No elegir una venta pendiente sin acreditar titular y condiciones del canal.
- El candidato de liberación exige que el dispositivo solicitante ya esté registrado. Documentar y probar el caso de pérdida de ambos dispositivos: recuperación supervisada sin reducir seguridad ni bloquear soporte. No cambiarlo sin validar UX y riesgos.
- Cuota efectiva de correo del proveedor todavía no verificada. La cuota local candidata de dos por hora no sustituye esa revisión.

## Paso siguiente
Con autorización de Gas, preparar instalación cerrada de G.1, previa revisión de la versión vigente y permisos/rollback, sin abrir el control comercial. Certificar la entrega y activación con la cuenta interna sobre versión desplegada. Solo tras evidencia y aprobación específica reservar una venta elegible de BINGO-CACH-30 y habilitar exclusivamente esa referencia. No abrir los otros 35 SKU, no enviar mensajes automáticamente. No reconstruir ni repetir el piloto E o el canje F.1.
