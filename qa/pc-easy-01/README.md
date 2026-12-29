# PC-EASY-01A — Candidato aislado, 29/12/2026

Estado: NO PUBLICADO, NO CERTIFICADO. El prototipo HTML es una simulación explícita. El SQL es un candidato sin ejecutar. No se han emitido enlaces, correos ni mensajes a compradores.

## Hallazgos sobre código real
- Portal: portal-v2/index.html; login usa signInWithOtp y redirect fijo al portal; el canje manual invoca pasalochevere-access action activate.
- Admin: admin-licencias/index.html redirige a v2-qr.html. El QR existente usa ?code=; el portal inspeccionado no procesa ese parámetro de compra.
- Edge pasalochevere-access v41: finishActivation lee y actualiza en operaciones distintas; registerDevice cuenta y luego inserta. Una carrera entre dos activaciones o dispositivos debe resolverse en todos los caminos, no solo el nuevo.
- La base comercial tiene 56 licencias Mercado Libre available sin propietario asociado y sin dispositivos. No se presupone que todas correspondan a ventas pagadas o contactos permitidos.

## Flujo objetivo
1. Admin autenticado comprueba venta, producto, titularidad si disponible y estado; emite token aleatorio de 256 bits, guarda solo SHA-256 y fecha de expiración; nunca publica datos reales. QR y mensaje generado localmente con enlace fragmento #claim=...; no query, logs, terceros o analítica. Los enlaces impresos de larga vida requieren política de reemisión o token específico revisado; no imprimir los temporales de 7 días.
2. Página dedicada captura fragmento antes de scripts de terceros, lo borra de URL y ofrece verificar email. Preferir OTP en la misma página solo si la plantilla real lo admite; alternativamente magic link con continuidad segura y opción de reabrir enlace. No enviar el token al proveedor de correo ni persistir en localStorage. No canjear automáticamente una sesión de otra cuenta: mostrar email verificado y pedir confirmación.
3. Edge valida JWT con auth.getUser, correo confirmado, no anónimo, limita intentos, calcula hash y usa RPC service-only. La operación atómica comprueba estado, titular, vigencia y dispositivo; preserva inicio de vigencia; devuelve solo datos autorizados. Un enlace no identifica al comprador original cuando no existe email previo: es credencial de posesión, debe entregarse únicamente por canal de venta autorizado y puede revocarse.
4. Mostrar acciones desde catálogo/entitlements reales: jugar online y/o descargar PDF autorizado. Reusar backend y biblioteca; no exponer archivos privados, no forzar SKU de demo. Código manual sigue operativo.
5. Incorporar admin: emitir/reemitir, copiar enlace, copiar mensaje, QR y registro de seguimiento sin exponer secretos. Verificar política de Mercado Libre por venta antes de contactar. CAPI monitoreo sin envío automático.

## Gates de salida
- QA aislado con datos ficticios; no nueva infraestructura paga; no despliegue de esta rama sin certificación.
- Revisar SQL, RLS, grants y constraints; implementar Edge/admin y migración versionada. Alinear manual, activate_owned, registro y liberación con bloqueo por licencia; verificar que no hay otro camino de escritura que eluda bloqueo. No sustituir la función v41 en vivo sin respaldo y rollback.
- Pruebas: token inválido/caducado/revocado, replay misma cuenta/otra cuenta, correo incorrecto/no confirmado, dos canjes concurrentes, dos dispositivos y rechazo del tercero, reintentos, licencia histórica, cancelada y archivada, master/bundle, contenido privado, expiración sin reinicio, caída de red, email abierto en navegador externo, iOS/Android, accesibilidad, QR nuevo y antiguo, regresión de biblioteca, descargas y portal.
- Revisar seguridad y medir tiempo real excluyendo/incluyendo entrega de correo. Meta 15 s orientativa, no garantía.
- Piloto con licencia de prueba; luego 22 digitales y 34 físicos+digitales, validar y aprobar cada contacto. No enviar masivamente. 

## Archivos
- index.html: UX navegable de prueba, sin backend.
- transactional-claim.candidate.sql: esquema y RPC propuestos, no aplicado. Revisión y pruebas SQL pendientes.
