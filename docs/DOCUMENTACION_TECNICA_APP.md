# Documentacion Tecnica Completa - xVan FieldOpt

## 1) Resumen del sistema

Aplicacion Flutter multiplaforma para operacion de fuerza de ventas en campo, con foco en:

- Login multiempresa contra Odoo.
- Operacion diaria de visitas, ventas, cobros, inventario de camion y clientes.
- Modulos de autoservicio de empleado (permisos, aprobaciones, prestamos).
- Modulo petrol/mantenimiento para escenarios de flota/estaciones.
- Integracion intensiva con backend Odoo por JSON-RPC y endpoints REST personalizados.

## 2) Alcance del codigo analizado

- Codigo fuente principal en `lib/` con 135 archivos Dart y ~38,845 lineas.
- Distribucion por dominios:
  - `HR`: 99 archivos (~32,948 lineas)
  - `SelfServices`: 14 archivos (~2,511 lineas)
  - `Petrol`: 8 archivos (~1,432 lineas)
  - `CompanyNearstBranches`: 8 archivos (~987 lineas)
- Assets: 12 archivos (logos, fuentes, traducciones).
- Traducciones: `ar-AR`, `en-US`, `es-MX` con ~900 claves por idioma.

## 3) Stack tecnico

- Framework: Flutter (Dart 3.7.x).
- Estado/UI: StatefulWidgets + logica local; Provider solo en `CompanyNearstBranches`.
- Localizacion: `easy_localization`.
- Red: `http` (principal), `dio` (sesion/cookies Odoo).
- Mapa/GPS: `geolocator`, `geocoding`, `google_maps_flutter`, `flutter_map`, `latlong2`.
- Documentos/PDF: `pdf`, `printing`, `open_filex`, `share_plus`.
- Seguridad local: `flutter_secure_storage` (Api-Key).
- Persistencia ligera: `shared_preferences`.

## 4) Arquitectura funcional

Patron predominante: UI densa por pantalla + llamadas directas a servicios remotos.

Capas observadas:

1. Presentacion (pantallas por modulo).
2. Servicios API (archivos en `lib/HR/api`, `lib/HR/ImageFileServices`, servicios por feature).
3. Estado global de sesion/empresa:
   - `AppGlobals` (urls, credenciales, api key, branding).
   - `GlobalUser` (identidad del empleado, permisos, warehouse, limites, flags de negocio).
4. Integracion backend:
   - `get_records` para lectura.
   - `api/create_update` para create/update/function/delete.
   - Endpoints dedicados (ej: `api/sale/pay`, `api/nearest_partners`, `salesperson_visit/*`, etc.).

No existe una capa unica de repositorio ni un cliente HTTP unificado para toda la app.

## 5) Flujo principal de arranque y autenticacion

1. `main.dart` inicia `EasyLocalization` y `GpsTrackingService.startTracking()`.
2. Pantalla inicial: `CompanyEntryScreen`.
3. Seleccion/ingreso de compania:
   - Puede usar lista predefinida (`CompanyEntryScreenHelper.companyLogins`) o consultar API externa de credenciales.
4. Obtencion de Api-Key:
   - `OsApiClient.signInAndGetApiKey()` (`/api/sign-in`) y guardado en Secure Storage.
5. Login de empleado:
   - `HrLoginService.loginHrUser()` via `/api/employee-sign-in`.
   - Carga `hr.employee` y puebla `GlobalUser` con permisos/capacidades.
6. Navega a `HR/HomeScreen` con tarjetas por funcionalidad.

## 6) Modulos de negocio

### 6.1 HR (core)

- **Home** (`HR/HomeScreen.dart`):
  - Hub de navegacion dinamico segun permisos (`is_supervisor`, `allow_*`).
  - Muestra limites de stock/efectivo y acciones de refresh de datos.

- **Visitas** (`HR/vanSales/Visit/*`):
  - Planificacion diaria (`PlannedVisits`), inicio/cierre de visita, notas, razones de fallo.
  - Georrestricciones, control de distancia y soporte de URL de mapa.
  - Adjuntos/fotos por visita (`VisitImagesScreen`, subida y consulta).
  - Reportes de visitas y lineas.

- **Clientes** (`HR/customers/*`):
  - Listado paginado y busqueda server-side (`CustomerList`).
  - Ficha completa editable (`CustomerDetailScreen`) con KYC y adjuntos.
  - Alta de cliente (`NewCustomerScreen`) con geolocalizacion y documentos.
  - Historial de cambios (`CustomerChangesScreen`) sobre `mail.message` + `mail.tracking.value`.
  - Estados de cuenta con impresion/compartir (`CustomerStatementScreen` + PDF).
  - Clientes cercanos (`NearestPartnersScreen` + endpoint dedicado).
  - Inventario por cliente (`CustInv*`).

- **Sales Orders / Cobros / Devoluciones** (`HR/vanSales/SO/*`, `Payments/*`):
  - Creacion de pedido con lotes, descuento, terminos de pago y opciones de flujo (cotizacion, entrega, invoice directa).
  - Confirmacion, facturacion, posteo de factura, pago directo (`api/sale/pay`) o flujo `account.payment`.
  - Listados/detalles de pedidos y devoluciones.

- **Inventario Van** (`HR/vanSales/Inventory/*`):
  - Solicitudes de refill/unload con workflow por estado:
    - `draft` -> `approved_by_supervisor` -> `approved_by_inventory` -> `received_by_salesperson`
  - Vistas por rol: vendedor, supervisor, inventario admin.
  - Transferencias internas usando `web/dataset/call_kw`.

- **Check-in/Attendance** (`HR/CheckInScreen.dart`):
  - Check-in/check-out con restriccion por zona GPS.
  - Consulta de ultima asistencia abierta.

- **Supervisor** (`HR/vanSales/supervisor/*`):
  - Equipo, planes de visita y detalle de cumplimiento.

### 6.2 SelfServices

- Menu de autoservicios (`SelfServicesScreen`).
- Aprobaciones (`approval.request`): listado, detalle, creacion con adjuntos.
- Vacaciones (`hr.leave`): lista y alta.
- Prestamos (`employee.loan`): lista, detalle, alta.
- Algunos modulos adicionales estan como placeholders/legacy.

### 6.3 Petrol / Maintenance

- Transacciones de combustible (`FuelTransactionsScreen`) con generacion PDF.
- Mantenimiento de equipos/requests:
  - listado, filtros, detalle, cambio de etapa, creacion con GPS.
- Parte de este modulo usa endpoints/hosts distintos al flujo principal.

### 6.4 CompanyNearstBranches

- Modulo independiente para sucursales cercanas con mapa/lista/detalle.
- Usa Provider (`BranchProvider`) y Google Maps.
- Tiene hardcode de URL y api_key propios (no toma la sesion activa estandar).

## 7) Contratos de integracion backend

### 7.1 Endpoints base

- `AppGlobals.baseUrlGetRecords18` -> `.../get_records`
- `AppGlobals.apiUrlCreateUpdate` -> `.../api/create_update`
- JSON-RPC directo Odoo -> `.../jsonrpc`
- Call-KW Odoo -> `.../web/dataset/call_kw/...`

### 7.2 Endpoints especializados detectados

- `/api/sign-in`
- `/api/employee-sign-in`
- `/api/sale/pay`
- `/api/nearest_partners`
- `/api/stock_quant_with_customer_price`
- `/api/get_all_products_regardless_of_the_qty`
- `/api/get_all_products_with_customer_price`
- `/api/getAccountMoveLineSums2`
- `/api/journal_balance`
- `/public_api/sale_order/validate_deliveries`
- `/salesperson_visit/get_images`
- `/salesperson_visit/upload_image`
- `/api/customer/attachments`
- `/api/picking/attachments`
- `/gps/log`

### 7.3 Modelos Odoo mas usados

- `hr.employee`, `res.partner`, `res.partner.group`
- `salesperson.visit.plan`, `salesperson.visit.line`
- `sale.order`, `account.move`, `account.payment`, `account.payment.term`
- `product.product`, `stock.picking`, `stock.location`, `stock.picking.type`
- `van.refill.request`, `van.unload.request`
- `hr.leave`, `approval.request`, `employee.loan`
- `maintenance.request`, `maintenance.equipment`, `maintenance.stage`

## 8) Modelo de sesion y configuracion global

- **`AppGlobals`**:
  - Parametros de empresa/servidor: baseUrl, db, usuario/password tecnico, Api-Key, branding.
  - Flags globales de comportamiento (ej. `includeExtraFields`, `useSoPayController`).

- **`GlobalUser`**:
  - Identidad y metadata del empleado (IDs, warehouse, company).
  - Limites financieros/logisticos (stock, caja, creditos).
  - Matriz de permisos funcionales (`allow_*`, `is_supervisor`, etc.).

Este enfoque simplifica acceso global, pero incrementa acoplamiento y riesgo de estado compartido inconsistente.

## 9) Persistencia local y seguridad

- `SharedPreferences`:
  - compania, barcode/pin, remember flags, ultima ruta.
- `flutter_secure_storage`:
  - Api-Key (`os_api_key`).
- Sesion Odoo con cookie `session_id` en `OdooService` (Dio + CookieJar o `http`).

Observaciones:

- Existen pantallas legacy con patrones de credenciales hardcodeadas.
- Hay uso mixto de headers (`api_key`, `Api-Key`, `X-API-KEY`, `apikey`, `x-api-key`), dependiente del endpoint.

## 10) Permisos y capacidades del dispositivo

- GPS/ubicacion en foreground para:
  - tracking periodico cada 10 min.
  - visitas, check-in, mantenimiento.
- Camara/galeria para adjuntos e imagenes.
- Compartir/abrir archivos PDF.
- Telefonia/URL launcher (llamadas, mapas, links).

## 11) Internacionalizacion

- Idiomas soportados: `en_US`, `ar_AR`, `es_MX`.
- `EasyLocalization` activo en `main.dart`.
- En varios requests se envia `lang` derivado de locale.
- Fuente custom arabe (`Amiri`) incluida.

## 12) Calidad tecnica actual

### 12.1 Analisis estatico

Ejecucion: `dart analyze`

- Resultado: **0 errores, 67 warnings, 593 info** (660 issues).
- Hallazgos recurrentes:
  - codigo no usado/legacy.
  - deprecaciones Flutter.
  - nomenclatura no estandar.
  - `use_build_context_synchronously`.
  - uso de `print` en produccion.

### 12.2 Pruebas

Ejecucion: `flutter test`

- Falla el unico test existente (`test/widget_test.dart`).
- Causa: test de contador por defecto no corresponde a la app real y no envuelve `EasyLocalization`, provocando null-check exception en `context.supportedLocales`.
- Cobertura funcional automatizada actual: **practicamente nula**.

## 13) Riesgos tecnicos principales

1. **Acoplamiento alto a estado global mutable** (`AppGlobals`/`GlobalUser`).
2. **Mezcla de codigo legacy y activo** (pantallas duplicadas, flujos alternos).
3. **Seguridad operativa**:
   - credenciales/urls hardcodeadas en ciertos puntos.
   - endpoints internos/IP local en modulo Petrol.
4. **Arquitectura de red no unificada**:
   - multiples estilos de autenticacion/header.
   - manejo de errores inconsistente.
5. **Pantallas monoliticas** (archivos >1000 lineas) con logica de negocio embebida.
6. **Baja testabilidad** por dependencia directa de estado global y UI.

## 14) Recomendaciones de evolucion (priorizadas)

1. Centralizar cliente API (interceptores, auth/header unico, errores tipados).
2. Sustituir `AppGlobals`/`GlobalUser` por estado inyectado (Provider/Riverpod/BLoC).
3. Separar casos de uso por dominio (Visit, SalesOrder, Inventory, Customer).
4. Limpiar codigo legacy/duplicado y mover experimentos fuera de `lib/`.
5. Endurecer seguridad:
   - eliminar secretos hardcodeados.
   - mover configuracion sensible a backend seguro.
6. Implementar suite minima:
   - tests de servicios (mock HTTP).
   - smoke tests de login y home.
7. Estandarizar convenciones de nombres/archivos y modernizar APIs deprecadas.

## 15) Archivos clave de referencia

- Entrada y rutas: `lib/main.dart`
- Config global: `lib/Constants.dart`
- Login empresa/empleado:
  - `lib/HR/loginSteps/CompanyEntryScreen.dart`
  - `lib/HR/loginSteps/hr_login_service.dart`
  - `lib/HR/api/os_api_client.dart`
- Home y navegacion principal: `lib/HR/HomeScreen.dart`
- Servicios API base:
  - `lib/HR/api/OdooApiService.dart`
  - `lib/HR/api/ApiHelper_callModelFunction.dart`
  - `lib/HR/ImageFileServices/Odoo_service.dart`
- Modulos core:
  - Visitas: `lib/HR/vanSales/Visit/*`
  - Ventas: `lib/HR/vanSales/SO/*`
  - Inventario van: `lib/HR/vanSales/Inventory/*`
  - Clientes: `lib/HR/customers/*`
  - SelfServices: `lib/SelfServices/*`
  - Petrol: `lib/Petrol/*`

