# PC-EASY-01F · 30 de diciembre de 2026

## Alcance de la rama

El piloto 01E sigue intacto. Gas confirmó el celular y el servidor registra dos dispositivos. La nueva ruta activar/ usa el correo del comprador y Supabase Auth. El administrador reconoce licencias elegibles al crear una venta o abrir el mensaje del historial. La emisión requiere confirmación, reemplaza el enlace anterior y no envía mensajes. El enlace se retira de la barra de direcciones y se conserva por pestaña durante 30 minutos. El token de entrega vence a los siete días, independientemente de la vigencia del producto.

El correo de confirmación vuelve al portal habitual. Para concluir, volver a la primera pestaña del mismo navegador y confirmar la cuenta. El canje requiere una sesión creada tras la solicitud para el mismo correo, verificada en el servidor. El código tradicional permanece disponible. El flujo no usa la identificación de ChatGPT. Si el correo abre otro navegador, reiniciar desde el enlace de compra en el navegador elegido.

Se conservaron los cambios del administrador y del portal posteriores a 01E, incluidos los accesos de Tutti Party. Los QR y códigos anteriores se mantienen por la vía tradicional. Esta rama no autoriza publicar todos los cambios en main.

## Pruebas y condiciones de salida

La instalación de f/install.sql se verificó en PostgreSQL en una transacción revertida. La consulta f/preview-check.sql encontró 36 SKU preparados, 57 pendientes con coincidencia de catálogo, cero autorizadas para enlace y cero emisiones. Los roles anon y authenticated no tienen permiso de ejecución directa sobre las funciones nuevas. Sin cambios comerciales durante esta verificación. Los controles de 01E no se repitieron. No atribuir al correo nuevo las pruebas de Gmail y ChatGPT de 01E.

Antes del piloto, instalar la migración revisada, crear la función pc-easy01f con autenticación interna y validar el origen. Registrar solo el UUID verificado del operador en easy01f.operators. Mantener todos los productos con enabled=false. Para el ensayo restringido, asociar exclusivamente la referencia directa de prueba y el UUID confirmado al SKU piloto en easy01f.products. La creación de usuarios nuevos queda apagada. No habilitar altas, emisión comercial, envíos a clientes o mezcla con datos de QA sin revisión y aprobación. Comprobar correo recibido, sesión nueva, canje, asignación y aparición de la licencia de prueba en Mi biblioteca antes de certificar.

Para el despliegue posterior, resolver todas las rutas de escritura tradicionales antes de abrir cupos comerciales, aplicar límites de correo globales, verificar transporte y retorno entre navegadores y probar usuarios sin cuenta. Reconciliar cada SKU con el catálogo vigente. Mantener en pausa productos deshabilitados. Usar el adaptador v42 solo si coincide la fuente. No subir credenciales ni archivos privados. El contenido comercial no forma parte de esta publicación.

## Recuperación

Ejecutar f/recovery-01f.sql en privado antes de cada lote. El corte de 01E conserva 56 licencias originales, todas sin correo y con 365 días y dos dispositivos. Siete de Cumbia superan una semana, 46 de otros productos superan una semana y tres requieren revisar entrega reciente. Una licencia posterior de MP-001 queda separada. Estas cuentas son licencias y no equivalen a personas. Validar vendedor, venta pagada, entrega, conversación, reclamos, devoluciones y permiso del canal. Omitir casos resueltos y comprobar de nuevo el estado al enviar. No generar enlaces en lote.

## Reversión

Cerrar primero la autorización del SKU y quitar las referencias piloto y operadores. Revocar los enlaces pendientes sin afectar licencias canjeadas. Restaurar exclusivamente los archivos del cambio desde la versión previa revisada, preservando otros despliegues. Mantener la activación tradicional. No restaurar la base completa ni borrar licencias. Auditar titulares, dispositivos y fechas creados durante el intervalo.
