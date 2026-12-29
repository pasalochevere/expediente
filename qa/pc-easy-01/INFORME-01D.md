# PC-EASY-01D · 29/12/2026

**Certificación parcial. Piloto bloqueado.** Continuación de [01C](INFORME-01C.md) en el PR 18, base 06c894d. Ningún cambio en producción. Sin envíos ni licencias comerciales. No habilitar el flag ni fusionar.

## Cambios y alcance

El candidato SQL toma el bloqueo de la licencia antes del enlace. Revalida prueba, producto, titular, vigencia y cupo dentro de la transacción. Usa el reloj después de esperar. Un reintento válido preserva fechas y código. El adaptador de access v42 genera fuera del repositorio la variante que usa esta misma operación para activate, activate_owned y register_device. Se aplicó contra el export verificado y se transpiló con esbuild. No se desplegó ni se invocó por HTTP. Para revisión local ejecutar python qa/pc-easy-01/adapt-access-v42.py export-v42.ts salida-nueva.ts. Solo acepta el hash del original.

En el portal la carga tardía de V5 desplazaba el acceso rápido. Se priorizó el panel y se conectó al formulario de correo existente.

## Evidencias reproducibles

[Registro](results-01D.txt) · [Celular, ancho 390](qr-antiguo-390.png) · [Escritorio, ancho 1366](qr-nuevo-1366.png)

- PostgreSQL 16.2 efímero en loopback, columnas según metadatos sin filas comerciales, restricciones relevantes y catálogo mínimo. Datos QA generados, conexiones independientes y rol local service_role. Desde la raíz en Linux con pgserver 0.1.4 y psycopg2-binary, ejecutar bash qa/pc-easy-01/run.sh. Usar un entorno desechable. El script deja el directorio temporal de la base apagada.
- 25 disputas manual contra enlace con cuentas distintas, un titular por licencia. 25 disputas por el último lugar, un ingreso y un rechazo. Reintento del dispositivo original sin renovar los 365 días. Vencimiento durante espera confirmado con bloqueo observado. Falla forzada al insertar dispositivo revierte toda la operación. Rechazo de revocadas, archivadas, vencidas, prueba incorrecta, enlace reemplazado, Tutti deshabilitado y ejecución directa de anon/authenticated.
- Regresión SQL de ocho SKU listados en el registro. Cada uno recibió una licencia QA nueva. Se probaron titularidad, segundo dispositivo, rechazo del tercero y vencimiento. No se ejecutó el contenido de los productos.
- Chromium 158 local. Con Playwright, qrcode, Pillow, zxing-cpp y @supabase/supabase-js v2 instalado en node_modules, ejecutar python qa/pc-easy-01/test-browser.py. CHROMIUM puede indicar el ejecutable. Los índices 0, 1 y 2 son ?code=, #code= y #claim=. Se codificaron y decodificaron imágenes QR digitales. Se comprobó limpieza de URL, persistencia al recargar, primera pantalla, apertura del formulario y cancelación. Dos tamaños de ventana de escritorio. SDK servido localmente, conexiones externas bloqueadas, sin reemplazar servicios por respuestas ficticias. Las imágenes externas pueden faltar. No se probó cámara física.

## Condiciones pendientes

No hay rama QA de Supabase disponible. El retorno Auth apunta al sitio comercial. Falta una instancia aislada con Auth, correo real, Edge, Storage privado, catálogo y retorno HTTPS propio. Antes de probar, configurar los orígenes y URLs del portal y de ambas funciones en QA. Validar las demás rutas de escritura, liberación de dispositivos, acciones administrativas, emisión de paquetes MASTER y controles de abuso. No instalar encima de una firma anterior de seis argumentos. Revisar permisos, RLS y el camino TP contra los servicios integrados. Faltan recepción, canje con sesión verificada, prueba en dispositivos reales, acceso a juegos, PDF protegido, denegación sin autorización, URL de piloto y licencia para Gas. No se emitió un código local como sustituto. Para descartar el candidato basta revertir este commit en la rama de trabajo.
