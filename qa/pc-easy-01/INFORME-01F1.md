# PC-EASY-01F.1 · Piloto cerrado a clientes · 31/12/2026

## Publicación y alcance

PR 18 integrado en fb91203f44842f281234781b5dcf7d7f16e9e65e. Confirmación del administrador ajustada en e6e5618c76b80117f41ee714090d07534f96e5cf. Se desplegaron solo activar/index.html, admin-licencias/pc-easy-01f.js y la referencia al script desde v2.html. Sin cambios del portal habitual, QR, productos o contenidos. El código de soporte permanece en esta rama de QA.

El servidor pc-easy01f recibe la solicitud inicial sin sesión para permitir el primer ingreso. Antes de pedir correo exige token de compra vigente y la coincidencia del correo asignado en la licencia interna y de su huella en la lista privada. La emisión y el canje validan la sesión en Supabase Auth. La función SQL solo admite service_role. Los 36 productos están en estado cerrado. Solo se añadió una excepción por referencia y destinatario para una licencia de prueba. El alta de cuentas está limitada por ese mismo filtro en este flujo.

## Evidencias

1. Alias interno inexistente antes de la solicitud. Se creó una licencia directa de prueba de BINGO-CACH-30 desde el administrador real. El botón de emisión se mostró en el historial. Chrome bloqueó la confirmación nativa y no hubo emisión. Se cambió a confirmación en página. Se emitió el enlace mediante la función privada de emisión, tras verificar referencia y destinatario. El clic final de emisión desde la interfaz corregida sigue pendiente de certificación.
2. Navegador independiente sin cuenta previa. Solicitud en activar/, recepción en Gmail en Recibidos con asunto «Confirm your email address». Correo en inglés. Supabase creó la cuenta inicialmente sin confirmar. El enlace de alta devolvió al portal. La pestaña inicial reconoció la nueva sesión y permitió confirmar sin copiar códigos ni usar ChatGPT.
3. Tras pulsar Activar mi compra se visualizó la vigencia hasta 31/12/2027. Ir a Mi biblioteca mostró el único acceso activo. La vista Mi biblioteca indicó BINGO MUSICAL · Cachengue · 30 cartones activo y su vencimiento. No se ingresó código manual. Se consultó PostgreSQL para verificar el orden solicitud, creación, confirmación y activación, identidad del titular, 365 días, un dispositivo registrado de dos y token consumido.
4. Ningún enlace de Mercado Libre emitido. El acceso posterior es por el portal con el correo del piloto. No guardar tokens en el repo. Los correos de confirmación son de un solo uso.
5. No se repitieron las pruebas de juego, PDF ni dispositivos ya certificadas. El piloto comercial corresponde a la ficha vigente del catálogo, sin sustituirla por el juego separado de 01E.

## Preparación y reversión

La matriz 36.csv compara registros con el tamaño del objeto de Storage. Los seis SKU sin activos registrados requieren comprobar entrega alternativa o completar catálogo. Las diferencias en PC-BMF27-PACK, PC-MV27-PACK y PC-TP-PREMIUM son de los HTML, no de los PDF. No implican por sí solas falla de funcionamiento. No modificar contenidos en esta fase.

La consulta f/recovery-01f.sql mantiene la cohorte original separada de incorporaciones. Hay 56 referencias originales sin email. Siete Cumbia con más de una semana son la primera prioridad de revisión, 46 de otros productos también superan siete días y tres son más recientes. Excluir PSQ-MAGIA-20 hasta resolver la ruta de entrega. Revisar pago, cancelación, cuenta, mensajes previos, permisos del canal y estado actual antes de generar enlaces. No se autorizó contacto.

Antes de ampliar, validar emisión desde el botón corregido, plantilla de correo, protección contra abuso, compatibilidad entre canje rápido y rutas antiguas, comprobación de titularidad para ventas sin correo y controles de archivos por SKU. Mantener apagado el acceso general hasta aprobación GAS. Para suspender, ejecutar f/close.sql en el proyecto correspondiente, retirar la ruta y el script de administración mediante una actualización puntual y conservar registros de licencias y sesiones anteriores. No revertir la rama comercial completa.
