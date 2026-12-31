# PC-EASY-01G — Habilitación comercial controlada
## Estado y alcance
Continuación de PR #18 fusionado. El flujo nuevo por email tiene un canje restringido real validado en base, y el piloto anterior de juego/descarga fue aprobado por Gas. No repetir esa prueba. La condición de aparición en biblioteca se verifica por titular y correo en base y en el código de la acción me; falta evidencia de la vista autenticada del comprador.
El preflight.sql solo consulta metadatos y conteos agregados. No incluir resultados privados de ventas, identidades, tokens, códigos, referencias ni credenciales en este repositorio público.

## Orden de habilitación propuesto
1. BINGO-CACH-30: único candidato para primer ensayo comercial, tras puertas de salida. Validar su propia modalidad comercial (download) y ambos PDF existentes; no confundir el juego creado para piloto anterior con el contenido comercial.
2. BINGO-HIT-30, BINGO-ROCK-30, BINGO-2000-30, BINGO-URB-30: validar sus dos archivos y licencias. No abrir lote por pertenecer a una familia.
3. Resto de descargas/mixed: comprobar el manifiesto protegido y el flujo de entrega. Seis descargas carecen de assets habilitados en el catálogo inspeccionado; investigar rutas existentes antes de migrar o crear archivos. Las apps requieren comprobar juego, titularidad y dispositivos; no se evalúan por número de PDFs. Excluir Quimera mientras esté en rediseño y productos cuyo lanzamiento no fue autorizado. Tutti y Kids conservan sus rutas especiales.
4. Recuperación de pendientes: ejecutar preflight en privado, comprobar pago, cuenta vendedora, conversación, entrega, reclamos/devoluciones y autorización del canal; priorizar digital y una venta individual. El nuevo enlace vence a siete días; no imprimirlo como QR permanente. No generar enlaces en lote ni enviar mensajes sin aprobación.

## Puertas de salida bloqueantes
- Capturar pantalla real de Mi biblioteca de la cuenta de prueba F.1 y acceso autorizado al producto, sin registrar un cliente real. Confirmar denegación sin titularidad.
- Revisar el código desplegado, NO usar el export v42 como si fuera v43. El v43 conserva rutas tradicionales de lectura/actualización/registro separadas para Cumbia y otros SKU. La RPC easy01f.pc_easy_redeem_candidate desplegada explícitamente rechaza modos no claim. Abrir el mismo SKU para canje rápido y tradicional sin una solución común puede provocar carreras. Reutilizar el motor transaccional D y adaptar al v43/vigente preservando RPC especiales pc_bmk05_activate, pc_bmk05_register_device y pc_tp_register_device. Validar registro/liberación y escrituras administrativas. Ejecutar regresión aislada de rutas tocadas y carreras entre métodos.
- Revisar límite global de solicitudes de correo, reintentos y recuperación del enlace; el piloto no acredita capacidad comercial ni el transporte a otros navegadores. Comprobar permisos y denegación.
- Mantener todos los flags comerciales en false hasta superar puertas y recibir aprobación GAS. No activar productos por simple coincidencia de catálogo.
- Preparar un enlace de prueba nuevo exclusivamente para una cuenta autorizada, sin reutilizar token consumido, si se necesita verificar una operación que no quedó acreditada. No publicar enlaces privados en este repo.

## Operación controlada tras aprobación
Activar solamente un SKU revisado y una venta elegible, comprobar estado antes de emitir, enviar exclusivamente por canal autorizado y verificar resultado. Detener ante error de correo, titularidad, duplicación, límite o entrega. Mantener código tradicional como contingencia. No extender automáticamente a otros productos.
Para detener, deshabilitar el SKU, revocar únicamente tokens pendientes de ese SKU conforme al procedimiento revisado; conservar licencias activas, fechas, titulares y dispositivos. No restaurar tablas compartidas ni afectar otros desarrollos.
