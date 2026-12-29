# PC-EASY-01C — Certificación parcial y puerta de salida
29/12/2026. PR #18 permanece draft. No piloto comercial habilitado.

## Cambios en rama
- Portal: captura QR histórico ?code= y QR duradero #code=; conserva retorno Auth y pago. Confirma email y requiere click explícito; QR utiliza canje manual existente. Enlace temporal #claim= conserva canje nuevo. Credencial se limpia de URL visible; el query histórico pudo llegar al servidor antes de limpiarlo. QR nuevo contiene la credencial impresa, no prueba identidad del comprador; no compartir.
- Admin QR: nuevo formato fragmento, instrucciones simplificadas, código impreso de respaldo. No se imprimieron ni escanearon QR físicos.
- Edge: RPC separada de cuota de intentos, con fallo cerrado; 5 emisiones y 10 canjes por cuenta por minuto. Requiere limpieza periódica, controles distribuidos y revisión antes de producción.
- Test QR reproducible: node qa/pc-easy-01/test-qr.cjs.

## Evidencia
- PostgreSQL real mediante conector: cuota por usuario/acción, límites, separación de usuarios, reinicio de ventana, rechazo de inputs inválidos: PASS. Tablas temporales, rollback.
- Node real: 7/7 pruebas de captura de URL, QR anterior, QR nuevo, enlace temporal, retorno Auth, retorno pago, preservación de pago, formato inválido: PASS. Entorno DOM/History/Storage simulado; no prueba de navegador.
- Chromium 144: intento de navegación de prueba bloqueado por ERR_BLOCKED_BY_ADMINISTRATOR. No se certificó UI, móvil ni correo.
- Consultas separadas: live_claims=false; live_attempts=false; pending=56; qa_rows=0.
- No ramas Supabase existentes. No se creó una nueva ni se contrató infraestructura.
- Auditoría de 9 Edge Functions: access v42 aún actualiza licencia y registra dispositivo mediante operaciones separadas (y contiene ruta RPC TP); admin v28 crea/revoca/reactiva/elimina; maintenance archiva; expediente-license/expediente-p2-license expiran; webhook y payment-status insertan. Digital-delivery y checkout sin escritura directa detectada en las dos tablas (inspección estática, no exhaustiva). RLS habilitado, grants de tabla presentes, sin policies reportadas en exp_licenses y pc_license_devices. No se modificó nada en producción.

## Bloqueo obligatorio
No certificar concurrencia de sesiones, autenticación, RLS/grants del candidato, ni acceso PDF/juego hasta disponer de QA aislado y navegador real. El código nuevo no serializa las rutas legacy. Reconciliar versión 42 y admin 28 con rama, revisar otros escritores, implementar exclusión mutua consistente y pruebas simultáneas con dos conexiones. No habilitar PC_EASY_ENABLED ni fusionar PR hasta superar regresión, seguridad, recuperación y prueba de Gas. No usar licencias comerciales o secretos en repositorio público.

## Próximo paso ejecutable en Work
Continuar PR #18, no reconstruir. Usar entorno de prueba aislado existente si está disponible, o PostgreSQL/Supabase local gratuito con navegador real; no crear rama paga. Certificar concurrencia entre canje manual y rápido, titularidad y tercer dispositivo; preservar datos vigentes. Probar correo real con cuenta de prueba autorizada, QR antiguo/nuevo, Android/iPhone/PC, juego protegido y PDF. Entregar URL de preview protegido y licencia de QA real, evidencia y rollback. Solo después de aprobación de Gas, preparar contactos individuales permitidos de 22 digitales; no enviar mensajes sin revisión. No confundir datos ficticios con piloto real.
