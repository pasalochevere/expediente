# PC-EASY-01B — Informe de integración y certificación parcial
Fecha: 29/12/2026. Estado: candidato, NO desplegado, NO certificado de punta a punta.

## Cambios reales en la rama
- portal-v2/index.html: captura temprana del fragmento #claim= (no query), sin alterar fragmentos Auth; elimina token de URL, preserva manual.
- portal-v2/easy-access.candidate.js: usa Auth real del portal, exige confirmación de cuenta, invoca Edge candidata con dispositivo actual y recarga la biblioteca protegida. Retención temporal por pestaña (30 min); si la confirmación abre otra pestaña, reabrir el enlace original. No apertura automática de un juego no autorizado.
- admin-licencias/v2.html: agrega botón en la venta actual y modal histórico, restringido en UI a comerciales ML pendientes; operador verifica venta antes de generar/copy. No envío automático.
- qa/pc-easy-01/edge/index.ts: candidata con verificación de usuario/email, autorización admin por variable de entorno, token aleatorio y hash SHA-256, RPC service-only. Desactivada por defecto (PC_EASY_ENABLED). No se configuró ni desplegó.
- transactional-claim.candidate.sql: original de A conservado.

## Evidencia ejecutada, no simulación de PostgreSQL
Consulta SQL por conector a expediente-dev. Transacción BEGIN/ROLLBACK: tablas TEMP con LIKE public.exp_licenses/pc_license_devices INCLUDING ALL, claims y funciones reescritas para pg_temp. Solo fixtures QA-ONLY-1/2 y UUID ficticios, nunca registros comerciales. La prueba ejecutó emisión, reemisión/revocación previa, rechazo enlace revocado, canje, duración 365 días, repetición idempotente, otra cuenta, segundo dispositivo, rechazo tercero, email preasociado incorrecto, vencimiento y ausencia de cambio de estado en fixture rechazado.
Resultado exacto del conector: PASS: 10 checks on temporary fixtures, rollback requested.
Consulta separada posterior: persistent_claims=false; commercial_pending=56; qa_rows_in_commercial=0.
Verificación independiente posterior: ML active=62, available=56, revoked=3.
Verificación de repositorio: SHA de portal main 8fdb18ab6414dd5261c428d7c0715f9459fd061e, sin cambio; admin/portal candidatos presentes; script cliente parseado con new Function, PASS.
No se verificaron grants/RLS en el test temporal, concurrencia de sesiones, autenticación por correo ni reproducción/descarga real.

## Bloqueos de publicación
- Único proyecto comercial existente expediente-dev. No crear ramas Supabase pagas ni usar LunchPack.
- Las rutas legacy de activación, registro, liberación y operaciones administrativas requieren auditoría y coordinación del bloqueo; la RPC nueva no las serializa por sí sola.
- Implementar limitación durable de intentos, auditoría y revocación/expiración de enlaces. El enlace es un secreto de posesión si no hay email previo; no prueba identidad de comprador ML. Revisar política de mensajería por venta.
- Revisar seguridad SQL (grants, RLS, roles, FK reales), pruebas concurrentes con dos conexiones independientes y rollback de despliegue.
- No se ha verificado plantilla OTP real; conservar magic link actual y evitar modificar plantillas globales. Validar retorno desde app de correo, navegador externo y sesión existente.
- Revisar manejo de token ante XSS/terceros, expiración 7 días de enlaces y alternativa duradera para QR físico; no imprimir temporales.
- Preview protegido con Edge y datos de QA aislados; no usar clientes comerciales en pruebas. Certificar correo real, dispositivos, juego/PDF, regresiones y una licencia de prueba antes de abrir producción.
- Estado de QR: existente no modificado, integración duradera pendiente.
- La interfaz de comprador aún lleva a la tarjeta de biblioteca; no autoejecuta un juego.
No se han emitido enlaces reales, enviado correos ni mensajes, desplegado o modificado datos de producción.