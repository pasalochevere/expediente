# PC-EASY-01E · 29/12/2026

## Piloto privado operativo

Continuación del commit 49bcfa8. Se conservaron las pruebas 01D sin repetirlas. El piloto usa el código BINGO-CACH-30, el catálogo existente y dos archivos privados V4.1. El sitio y la licencia son exclusivos de QA. El producto comercial sigue registrado como descargable.

- Acceso restringido al titular de Sites. El servidor comprueba la identidad autenticada de Sites, el correo autorizado, el secreto privado de integración y la cuenta confirmada en Supabase Auth mediante getUserById. El navegador no recibe secretos del servidor ni rutas de Storage. Esta federación de identidad no certifica el enlace mágico de Supabase para compradores.
- Esquema easy01e con tablas independientes, RLS y permisos de la función de entrada exclusivos del servidor. Función pc-easy01e-pilot v1. Sin cambios sobre funciones ni filas comerciales. El código del sitio queda en su repositorio privado. No copiar credenciales o contenido comercial al repositorio del portal.
- Chrome de escritorio activó una licencia QA. La base confirmó titularidad, 365 días exactos, vencimiento 29/12/2027 y un dispositivo. En una transacción de QA se admitió temporalmente el segundo registro, se rechazó el tercero y se revirtió la prueba. La operación candidata de liberar un dispositivo pasó de dos a uno dentro de otra transacción revertida. Falta la validación física del celular.
- Recepción en Gmail de un correo privado enviado a la misma cuenta. Chrome recibió los dos PDF, con control de tamaño y cabecera PDF del lado servidor. No se comprobó la carpeta de descargas. Coincidencia de los tamaños y ETag de origen con las copias de la edición aprobada, 1.300.076 y 960.248 bytes.
- Sorteo nuevo de 48 títulos, 30 cartones y 480 casillas extraídas de la edición imprimible. Primera extracción 34 y persistencia comprobada al reingresar. La playlist se abre aparte. No se probó la reproducción.
- Revisión de administrador v28, acceso v42 y entrega v15 en lectura. No referencian las tablas de QA. El adaptador candidato incorpora bloqueo para liberar dispositivos y excluye registros archivados o de otro titular. Generado y transpilado contra el export exacto. No se certificaron acciones de escritura del administrador comercial.
- 126 registros históricos con estado active sin archivar. 43 vencidos por fecha. De 83 vigentes, 82 pasan la preselección por cuenta confirmada, fecha de inicio, código y correspondencia del primer titular. Un registro de prueba requiere revisión. No modificar referencias históricas ni renovar vencimientos.

## Preparación comercial

Ejecutar pilot/recovery.sql en lectura privada antes de cada lote. A la fecha hay 56 referencias únicas sin activar y sin correo. Siete Cumbia con más de 7 días, otros 45 productos con más de 7 días, dos por revisar entre 24 horas y 7 días y dos recientes en espera. Los totales son licencias, no clientes únicos. No considerar falta de activación como falta de entrega.

1. Verificar la cuenta vendedora y venta original, pago, entrega previa, devoluciones, reclamos, canal habilitado y conversaciones. Excluir contactos previos resueltos. Separar físicos con complemento digital de descargables. Volver a consultar la licencia antes del contacto.
2. Solo después de certificación y aprobación expresa, empezar con una venta elegible del grupo de siete. Registrar resultado por cuenta y venta. Detener ante titularidad errónea, rechazo del canal o duplicados. No enviar el enlace privado de prueba.
3. Mensaje propuesto para revisión individual. «¡Hola! ¿Pudiste abrir tu Bingo Musical Cumbia & Cachengue? Si necesitás ayuda para activar el acceso o descargar los cartones, escribinos por acá y te acompañamos. Si ya lo tenés, no hace falta responder. ¡Gracias por elegir PasaloChévere!»

## Publicación y reversión

Mantener el PR en borrador. Antes de habilitar ventas con este flujo, validar retorno real de Auth del comprador, altas, revocación y reactivación desde administrador sobre datos aislados, rutas de entrega, límites por cuenta, emisión especial MASTER y regresión de acceso histórico. No promover el esquema QA, el sitio ni la identidad fija. Con aprobación posterior guardar versiones de portal, access, administrador y entrega vigentes, aplicar solo las migraciones comerciales revisadas, validar permisos y conectar las rutas tradicionales antes de habilitar la emisión rápida para un SKU. Verificar una venta controlada y detener ante cualquier acceso indebido o divergencia.

Para suspender QA ejecutar en privado UPDATE easy01e.pilot SET enabled=false WHERE singleton. Confirmar rechazo de nuevas solicitudes. Retirar el acceso al sitio y rotar el secreto si corresponde. Conservar evidencias. Para revertir un futuro despliegue comercial, detener emisiones y canjes rápidos, desactivar PC_EASY_ENABLED, restaurar las versiones previas verificadas del portal y funciones de forma coordinada. Mantener licencias ya activadas, titulares, dispositivos y vencimientos. Reconciliar las operaciones del intervalo antes de reabrir. No borrar ni restaurar tablas compartidas en bloque.
