# Handoff Tecnico Granular - Campos, APIs y Logicas

## 1. Objetivo y alcance

Este documento complementa `docs/DOCUMENTACION_TECNICA_APP.md` con detalle operativo para handoff:

- Contratos de datos (campos por entidad/modelo).
- Catalogo de APIs/endpoints con payloads, auth y respuestas esperadas.
- Logica de negocio por flujo y transiciones de estado.
- Riesgos de integracion y checklist para onboarding tecnico.

Base analizada: `lib/` (Flutter app) en este repo.

---

## 2. Contexto runtime y estado global

### 2.1 `AppGlobals` (configuracion global de sesion/empresa)
Referencia: `lib/Constants.dart:5`

Campos de infraestructura:

- `domain`, `odooDatabase`, `baseUrl`, `baseUrlGetRecords18`, `apiUrlCreateUpdate`
- `apiKey`, `userName`, `password`
- `companyName`, `original_company_name`

Flags de comportamiento:

- `useSoPayController`: decide si pagos SO usan `/api/sale/pay` o flujo legacy `account.payment`.
- `includeExtraFields`: habilita carga extendida de `hr.employee` al login.
- `includeApiKey`: gate para algunos requests `get_records`.

### 2.2 `GlobalUser` (perfil de empleado + permisos)
Referencia: `lib/HR/loginSteps/hr_login_service.dart:14`

Identidad/logistica:

- `employeeId`, `employeeName`, `company_id`, `company_name`
- `warehouse_id`, `warehouse_name`, `default_source_warehouse_id`
- `customer_ids`, `main_account_id`, `default_payment_journal_id`, `default_cash_account_id`

Limites:

- `stock_value_limit`, `stock_current_value`, `max_cash_limit`
- `total_customer_credit`, `total_customer_debit`
- `emp_journal_total_value_cashInHand`

Permisos funcionales:

- `allow_create_customer`, `allow_free_visits_mode`
- `can_change_terms_of_payment`, `allow_confirm_payment`
- `allow_sales_direct_invoice`, `allow_sales_direct_invoice_post`, `allow_sales_direct_delivery`
- `must_take_photos_to_end_visit`, `block_sale_if_unpaid_invoices`
- `can_request_delivery`, `can_request_merchandising`
- `allow_offdate_visits`, `allow_off_distance_visits`
- `is_supervisor`, `is_inventory_admin`, `allow_delivery_screen`

---

## 3. Autenticacion y convenciones de red

### 3.1 Flujo de autenticacion

1. Company bootstrap setea `baseUrl/db/user/password`:
   `lib/HR/loginSteps/CompanyEntryScreen.dart:152`
2. API key de servidor:
   `OsApiClient.signInAndGetApiKey()` contra `/api/sign-in`
   (`lib/HR/api/os_api_client.dart:36`)
3. Login empleado:
   `/api/employee-sign-in`
   (`lib/HR/loginSteps/hr_login_service.dart:97`)
4. Carga de `hr.employee` y poblado de `GlobalUser`
   (`lib/HR/loginSteps/hr_login_service.dart:181`)

### 3.2 Variantes de auth detectadas

No hay estandar unico en toda la app. Se usan:

- `Api-Key`
- `api_key`
- `apikey`
- `x-api-key`
- `X-API-KEY`
- `Authorization: Bearer <apiKey>`
- `Cookie: session_id=<...>` (rutas Odoo y adjuntos)

Impacto handoff: cada endpoint debe validarse con su header esperado del backend.

---

## 4. Catalogo de endpoints y contratos

### 4.1 Endpoints base

| Endpoint | Uso | Auth usual | Referencias |
|---|---|---|---|
| `{baseUrl}get_records` | lecturas por modelo/domain/fields/many | mixto (`Content-Type` + a veces API key) | `AppGlobals.baseUrlGetRecords18` |
| `{baseUrl}api/create_update` | create/update/delete/function | mixto (`api_key`, none, o cookie) | `AppGlobals.apiUrlCreateUpdate` |
| `{baseUrl}jsonrpc` | RPC Odoo `execute_kw` | credenciales db/uid/password o sesion | `OdooService.login_get_uid` y modulos SelfServices/statement |
| `{baseUrl}web/dataset/call_kw/...` | llamadas Odoo directas | `session_id` cookie | `ApprovalRequestScreen`, `Odoo_service` |

### 4.2 Login y bootstrap

### `POST /api/sign-in`

- Request:
  - `params.db`, `params.login`, `params.password`, `params.force_login`, `params.app`, `params.app_ver`
- Response esperada:
  - `result.api_key`
- Caller:
  - `lib/HR/api/os_api_client.dart:41`

### `POST /api/employee-sign-in`

- Request:
  - `params.barcode`, `params.pin`, `params.db`
- Response esperada:
  - `result.status`, `result.api_key`, `result.employee.id`
- Caller:
  - `lib/HR/loginSteps/hr_login_service.dart:101`

### `GET https://.../api/company/{companyName}`

- Uso: resolver `serverUrl/databaseName/user/password/apiKey` por nombre de compania
- Caller:
  - `lib/HR/loginSteps/CompanyEntryScreen.dart:133`

### 4.3 Empleado, caja y refresco de calculados

### `POST get_records` model `hr.employee`

- Fields solicitados:
  - base: `id`, `name`, `company_id`
  - extendidos (flag `includeExtraFields`):
    `warehouse_id`, `parent_id`, `warehouse_inventory_summary`,
    `company_vat_number`, `company_address`, `customer_ids`,
    `default_payment_journal_id`, `default_cash_account_id`,
    `stock_value_limit`, `stock_current_value`, `max_cash_limit`,
    `default_source_warehouse_id`, permisos `allow_*`, `is_supervisor`, `is_inventory_admin`, `allow_delivery_screen`
- Caller:
  - `lib/HR/loginSteps/hr_login_service.dart:185`

### `POST /api/getAccountMoveLineSums2`

- Request params:
  - `journal_id`, `employee_id` (opcional), `default_cash_account_id`
- Response:
  - `result.result` (numero)
- Caller:
  - `lib/HR/api/OdooApiService.dart:86`

### `POST /api/journal_balance`

- Request params:
  - `journal_id`
- Auth:
  - cookie `session_id`
- Caller:
  - `lib/HR/api/OdooApiService.dart:64`

### 4.4 Clientes

### Listado clientes (`res.partner`)

- Request:
  - model `res.partner`
  - fields: `id`, `name`, `group_id`, `email`, `mobile`, `approved_by_coach`, `write_date`
  - domain: empleado + busqueda
  - paginacion: `limit`, `offset`
- Caller:
  - `lib/HR/customers/mainCustomersScreens/CustomerList.dart:136`

### Detalle cliente (`res.partner`)

- Fields contract central: `kCustomerFields`
  (`lib/HR/customers/mainCustomersScreens/customer_fields.dart:3`)

Incluye:

- Identidad/contacto: `id`, `name`, `group_id`, `email`, `mobile`, `avatar_128`
- Ubicacion: `latitude`, `longitude`
- Direccion/compliance:
  `region_sa`, `national_address_additional_number`, `street`, `street2`, `zip`, `l10n_sa_edi_building_number`
- Comercial/owner:
  `commercial_name`, `owner_name`, `owner_mobile`, `vat`
- KYC:
  `kyc_missing_fields`, `kyc_missing_fields_ar`, `approved_by_coach`
- Adjuntos embebidos base64:
  `vat_attachment(_filename)`, `ct_attachment(_filename)`,
  `national_address_attachment(_filename)`,
  `municipal_license_attachment(_filename)`,
  `owner_id_document_attachment(_filename)`

Caller:

- `lib/HR/customers/mainCustomersScreens/CustomerDetailScreen.dart:222`

### Update cliente (`res.partner`, `write`)

Payload editado desde UI:

- Direccion y owner:
  `region_sa`, `national_address_additional_number`, `street`, `street2`, `zip`, `l10n_sa_edi_building_number`, `commercial_name`, `owner_name`, `owner_mobile`, `vat`
- Adjuntos:
  `*_attachment` (base64) y `*_attachment_filename`
- Avatar:
  `image_1920` (base64)

Caller:

- `lib/HR/customers/mainCustomersScreens/CustomerDetailScreen.dart:1063`
- via `OdooService.updateCustomer()` -> `web/dataset/call_kw/res.partner/write`
  (`lib/HR/ImageFileServices/Odoo_service.dart:413`)

### Adjuntos cliente

- `POST /api/customer/attachments` (`partner_id`)
- `POST ir.attachment/create` para subir binarios
- `POST /api/picking/attachments` para pickings

Referencias:

- `lib/HR/ImageFileServices/Odoo_service.dart:211`

### Clientes cercanos

- `POST /api/nearest_partners`
- Params:
  - `lat`, `lon`, `result_count_limit`, `detailed`
- Auth:
  - cookie `session_id`
- Caller:
  - `lib/HR/customers/Nearst/fetchNearestPartners.dart:21`

### 4.5 Visitas

### Plan de visita (`salesperson.visit.plan`)

- `get_records` fields:
  - `id`, `name`, `visit_date`, `employee_id`, `employee_id_actual`,
    `warehouse_id`, `warehouse_id_actual`, `salesperson_id`,
    `zone_id`, `zone_ids`, `state`, `weekday_name`,
    `expected_distance_km`, `summary`, `summary_ar`
- Domain:
  - por `visit_date` y `employee_id`
- Caller:
  - `lib/HR/vanSales/Visit/service/VisitPlans.dart:27`

### Lineas de visita (`salesperson.visit.line`)

Lectura principal (`PlannedVisits`):

- Fields:
  - `customer_approved_by_coach`, `customer_kyc_complete`,
    `id`, `visit_plan_id`, `actual_start_time`, `actual_end_time`,
    `summary_string`, `summary_string_ar`, `visit_date`, `is_achieved`,
    `customer_id`, `related_customer_serial_number`, `is_merchandising`,
    `planogram_attachment_ids`, `google_maps_url_combined`, `google_maps_url`,
    `visit_plan_state`, `warehouse_id`, `employee_id`, `state`, `is_closed`,
    `sale_order_count`, `payment_count`, `agent_notes`, `agent_failure_notes`
- Domain:
  - fecha + empleado
- many:
  - `payment_ids`
- Caller:
  - `lib/HR/vanSales/Visit/PlannedVisits.dart:203`

Acciones de workflow:

- method `function` con `action_start_visit` / `action_end_visit`
- Caller:
  - `PlannedVisits.updateVisit()`: `lib/HR/vanSales/Visit/PlannedVisits.dart:290`
  - `VisitDetailsScreen.updateVisit()`: `lib/HR/vanSales/Visit/VisitDetailsScreen.dart:1231`

Notas y cierre:

- method `update` dict:
  - `is_closed`, `agent_notes`, `agent_failure_notes`, `fail_reason_id` (opcional)
- Caller:
  - `lib/HR/vanSales/Visit/VisitDetailsScreen.dart:1288`

Catalogo de razones de fallo:

- model `visit.line.fail.reason`, fields `id`, `display_name`
- Caller:
  - `lib/HR/vanSales/Visit/VisitDetailsScreen.dart:1467`

### Imagenes de visita

- `POST /salesperson_visit/get_images` (params: `visit_line_id`)
- `POST /salesperson_visit/upload_image` (params: `visit_line_id`, `filename`, `image_base64`)
- `DELETE` logico via `api/create_update` model `salesperson.visit.image`, method `delete`

Referencias:

- `lib/HR/vanSales/Visit/VisitImagesScreen.dart:45`

### 4.6 Ventas (Sales Orders)

### Crear `sale.order`

Endpoint: `api/create_update`

Request:

- `model: sale.order`, `method: create`, `sudo: 1`
- `dict`:
  - cabecera:
    `partner_id`, `note`, `warehouse_id`, `company_id`,
    `payment_term_id` (opcional), `is_require_delivery`, `is_require_merchandising`,
    `visit_plan_id`/`visit_line_id` (si visita), `employee_id`
  - lineas `order_line` en formato Odoo commands:
    `[0,0,{product_id, product_uom_qty, discount, price_unit, lot_id, lot_name}]`

Referencia:

- `lib/HR/vanSales/SO/service/SalesOrderService.dart:204`

### Post-creacion de SO

Secuencia en `createSalesOrder_func()`:

1. create
2. `confirm_if_draft` (`sale.order`, method `function`)
3. opcional validate deliveries via `/public_api/sale_order/validate_deliveries`
4. opcional `confirm_and_create_invoice`
5. opcional `post_single_invoice` en `account.move`
6. si termino de pago contado (`min_days == 0`), pagar:
   - A) `/api/sale/pay` (nuevo), o
   - B) `account.payment` + acciones `action_post_and_validate_no_settle` y `action_post_and_smart_settle`

Referencia:

- `lib/HR/vanSales/SO/service/SalesOrderService.dart:76`

### Consulta de SO y lineas

- `sale.order` listados por `partner_id.id` o `salesman_id.id`
  (`SalesOrderListScreen`)
- `sale.order.line` en tabla de lineas:
  fields: `id`, `name`, `product_uom_qty`, `price_unit`, `price_subtotal`, `price_tax`, `product_uom`, `product_id`, `order_id`
  (`SalesOrderLinesOnlyScreen`)

### 4.7 Pagos

### Flujo legacy `account.payment`

1. resolver `account.payment.method.line`:
   domain `[payment_method_id=1, journal_id=<id>]`
2. create `account.payment` con dict:
   - `partner_id`, `amount`, `payment_type=inbound`, `partner_type=customer`,
     `journal_id`, `payment_method_id`, `payment_method_line_id`,
     `memo`, `date`, `employee_id`, `visit_id` y `visit_line_id` opcionales
3. si permiso `allow_confirm_payment`:
   - function `action_post_and_validate_no_settle`
   - function `action_post_and_smart_settle`

Referencia:

- `lib/HR/vanSales/Payments/payment_service.dart:48`

### Flujo nuevo `/api/sale/pay`

Payload observado:

- `sale_order_id`, `journal_id`, `amount`, `payment_date`, `communication`
- opcionales: `payment_method_line_id`, `visit_plan_id`, `visit_line_id`

Referencia:

- `lib/HR/vanSales/SO/service/SalesOrderService.dart:443`
- `lib/HR/vanSales/Payments/CustomerPaymentScreen.dart:148`

### 4.8 Inventario van (refill/unload)

### `van.refill.request` crear

Request:

- model: `van.refill.request`, method: `create`
- dict:
  - `employee_id`
  - `line_ids`: `[0,0,{product_id, product_uom_id, quantity}]`

Referencia:

- `lib/HR/vanSales/Inventory/refill/VanRefillRequestScreen.dart:536`

### `van.unload.request` crear

Request:

- model: `van.unload.request`, method: `create`
- dict:
  - `employee_id`
  - `destination_warehouse_id`, `source_warehouse_id`
  - `line_ids`: `[0,0,{product_id, product_uom_id, quantity}]`

Referencia:

- `lib/HR/vanSales/Inventory/unload/VanUnloadRequestScreen.dart:223`

### Edicion de lineas (ambos modelos)

`VanRefillEditScreen` arma comandos Odoo:

- borrar: `[3, line_id]`
- crear: `[0,0,{...}]`
- actualizar: `[1, line_id, {...}]`

Luego `update` con:

- `model` configurable (`van.refill.request` o `van.unload.request`)
- `domain: [["id","=",requestId]]`
- `dict: {employee_id, line_ids}`

Referencia:

- `lib/HR/vanSales/Inventory/refill/VanRefillEditScreen.dart:158`

### 4.9 Attendance / checkin

### Consultar ultimo `hr.attendance`

- model `hr.attendance`
- domain `[employee_id = GlobalUser.employeeId]`
- sort by id desc, limit 1
- regla open: `check_out == false`

Referencia:

- `lib/HR/CheckInScreen.dart:493`

### Check-in

- create `hr.attendance` con:
  - `employee_id`, `check_in`, `in_latitude`, `in_longitude`, `in_mode`, `in_location_name`

### Check-out

- update `hr.attendance` con:
  - `domain: [["id","=",latestCheckinId]]`
  - `dict: {"check_out": <datetime>}`

Referencia:

- `lib/HR/CheckInScreen.dart:528`

### 4.10 SelfServices

### Aprobaciones

- listado `approval.request` fields:
  - `id`, `name`, `request_status`, `amount`, `create_date`, `category_id`, `reason`
- categorias `approval.category` fields:
  - `id`, `name`, `has_amount`, `has_period`, `has_quantity`, `has_product`
- create via `web/dataset/call_kw/approval.request/create`:
  - `name`, `category_id`, `amount`, `reason`, `request_owner_id`

Referencias:

- `lib/SelfServices/ApprovalListScreen.dart`
- `lib/SelfServices/ApprovalRequestScreen.dart`

### Vacaciones

- `hr.leave.type` read para selector
- `hr.leave` create dict:
  - `employee_id`, `manager_id`, `holiday_status_id`, `date_from`, `date_to`, `notes`
- `hr.leave` listado por empleado

Referencias:

- `lib/SelfServices/leave/CreateLeaveRequestScreen.dart`
- `lib/SelfServices/leave/LeaveRequestListScreen.dart`

### Prestamos

- create `employee.loan` dict:
  - `loan_amount`, `term`, `loan_type_id`, `employee_id`, `manager_id`, `notes`
- listado `employee.loan` fields:
  - `name`, `loan_amount`, `term`, `state`, `start_date`
- detalle:
  - `employee.loan` fields `name`, `loan_amount`, `term`, `state`, `start_date`, `notes`, `installment_lines`
  - `installment.line` fields:
    `name`, `date`, `installment_amt`, `total_installment`, `interest`, `amount`, `is_paid`

Referencias:

- `lib/SelfServices/loans/*.dart`

### 4.11 Mantenimiento (Petrol)

### `maintenance.request` crear

- dict:
  - `name`, `description`, `equipment_id`, `gps_lat`, `gps_long`

Referencia:

- `lib/Petrol/Maintenance/MaintenanceCreateScreen.dart:106`

### `maintenance.request` actualizar

- method `update` por `ids`
- dict:
  - `stage_id`, `description`, `close_date`, `last_modified_by_employee_id`

Referencia:

- `lib/Petrol/Maintenance/MaintenanceRequestDetailScreen.dart:75`

### Lecturas auxiliares

- `maintenance.equipment` listado
- `maintenance.stage` listado
- endpoint custom `.../api/maintenance/requests/by_employee`
  (en codigo esta concatenado a `baseUrlGetRecords18`)

Referencias:

- `lib/Petrol/Maintenance/MaintenanceRequestList.dart`
- `lib/Petrol/Maintenance/MaintenanceService/requests_by_employee.dart`

---

## 5. Diccionario de campos por entidad (resumen operativo)

### 5.1 `res.partner` (customer core)

Fuentes:

- `kCustomerFields`: `lib/HR/customers/mainCustomersScreens/customer_fields.dart`
- detalle comercial/riesgo: `CustomerService.getCustomerDetails()`
  (`lib/HR/api/Customer_service.dart:12`)
- parser typed: `CustomerDetails.fromJson()`
  (`lib/HR/vanSales/models/CustomerDetails.dart:73`)

Campos de decision comercial en visitas/ventas:

- credito:
  - `credit_limit`, `total_debit`, `total_paid_posted`, `total_paid_draft`, `remainingCreditLimit` (derivado)
- riesgo factura:
  - `max_unpaid_invoice_count`, `unpaid_invoice_count`,
    `due_unpaid_invoice_count`, `non_due_unpaid_invoice_count`,
    `allow_skip_limit_once`
- operacion:
  - `allow_change_gps_location`, `allowedDistance`,
    `property_payment_term_id`, `property_product_pricelist`,
    `group_id`, `approved_by_coach`

### 5.2 `salesperson.visit.line`

Campos clave:

- estado/tiempo: `state`, `visit_plan_state`, `actual_start_time`, `actual_end_time`, `is_closed`
- relacion: `visit_plan_id`, `customer_id`, `employee_id`, `warehouse_id`
- resultado: `sale_order_count`, `payment_count`, `is_achieved`
- evidencias/notas: `image_count` (en refresh), `agent_notes`, `agent_failure_notes`, `fail_reason_id`
- geo: `google_maps_url`, `google_maps_url_combined`

### 5.3 `sale.order` y `sale.order.line`

Campos de lectura usados en modelos UI:

- `sale.order`: `id`, `name`, `state`, `date_order`, `amount_total`,
  `amount_untaxed`, `amount_tax`, `amount_to_invoice`, `amount_invoiced`,
  `amount_paid`, `vs_amount_unpaid`, `partner_id`, `payment_term_id`,
  `warehouse_id`, `order_line`
- `sale.order.line`: `id`, `name`, `product_id`, `product_uom`, `product_uom_qty`,
  `price_unit`, `price_subtotal`, `price_total`, `price_tax`, `discount`,
  `qty_delivered`, `qty_to_deliver`, `qty_invoiced`, `invoice_status`

Referencia:

- `lib/HR/vanSales/SO/show/SalesModels.dart`

### 5.4 `account.payment`

Campos escritos:

- `partner_id`, `amount`, `payment_type`, `partner_type`, `journal_id`,
  `payment_method_id`, `payment_method_line_id`, `memo`, `date`,
  `employee_id`, `visit_id`, `visit_line_id`

Campos de lectura para imprimir:

- `amount`, `journal_id`, `payment_method_id`, `memo`, `date`

### 5.5 `van.refill.request` y `van.unload.request`

Header:

- `id`, `name`, `source_warehouse_id`, `destination_warehouse_id`,
  `responsible_inv_employee_id`, `supervisor_id`, `state`,
  `approved_date`, `create_date`, `request_date`

Lineas:

- `product_id`, `product_uom_id`, `quantity`

Estados (ambos):

- `draft`
- `approved_by_supervisor`
- `approved_by_inventory`
- `received_by_salesperson`

### 5.6 `hr.attendance`

- `id`, `employee_id`, `check_in`, `check_out`
- custom geo fields usados al crear:
  - `in_latitude`, `in_longitude`, `in_mode`, `in_location_name`

### 5.7 `os.customer.inventory`

Campos leidos:

- `id`, `customer_id`, `product_id`, `quantity_1`, `quantity_2`,
  `latest_expiration_date_1`, `latest_expiration_date_2`,
  `branch_name`, `notes_1`, `notes_2`

Campos editables:

- `quantity_1`, `quantity_2`, `latest_expiration_date_1`, `latest_expiration_date_2`,
  `branch_name`, `notes_1`, `notes_2`

Referencia:

- `lib/HR/customers/CustomerInventory/CustInvModel.dart`

---

## 6. Logicas de negocio (flujo y reglas)

### 6.1 Login y sesion

```mermaid
flowchart TD
  A["Company Entry"] --> B["Resolver baseUrl/db/user/pass"]
  B --> C["POST /api/sign-in"]
  C --> D["Guardar api_key (secure storage)"]
  D --> E["POST /api/employee-sign-in"]
  E --> F["GET hr.employee fields + permisos"]
  F --> G["Popular GlobalUser + HomeScreen"]
```

Reglas:

- Login falla si `api_key` vacio.
- Si `includeExtraFields` y no hay `warehouse_id` o VAT/address, el login se bloquea con mensaje.
- Tras login exitoso se ejecuta `action_update_customer_sales_data` para refrescar calculados de empleado.

### 6.2 Visitas

```mermaid
stateDiagram-v2
  [*] --> pending
  pending --> in_progress: action_start_visit
  in_progress --> done: action_end_visit
```

Reglas clave:

- No permite iniciar otra visita si existe una `in_progress` distinta (`PlannedVisits._isAnotherVisitInProgress`).
- Cierre puede requerir fotos si `GlobalUser.must_take_photos_to_end_visit == true` y `image_count == 0`.
- Si `sale_order_count == 0`, obliga seleccionar `fail_reason_id`.
- Antes de crear venta se valida riesgo cliente:
  - bloquea con `due_unpaid_invoice_count > 0`
  - bloquea si `unpaid_invoice_count > max_unpaid_invoice_count`
  - excepcion one-shot: `allow_skip_limit_once`.

### 6.3 Ventas y cobro

```mermaid
flowchart TD
  A["Crear SO"] --> B["confirm_if_draft"]
  B --> C{"create_delivery?"}
  C -->|si| D["validate_deliveries"]
  C -->|no| E
  D --> E{"isDirectInvoice?"}
  E -->|si| F["confirm_and_create_invoice"]
  F --> G{"allow_sales_direct_invoice_post?"}
  G -->|si| H["post_single_invoice"]
  E -->|no| I
  H --> I{"payment term contado?"}
  I -->|si| J["/api/sale/pay o account.payment legacy"]
  I -->|no| K["Fin"]
  J --> K
```

Notas:

- Calculo de total usa `defaultPrice` + `discount` (`_lineNet`).
- En pago contado, el switch es `AppGlobals.useSoPayController`.

### 6.4 Refill/Unload

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> approved_by_supervisor: action_supervisor_approve
  approved_by_supervisor --> approved_by_inventory: action_inventadmin_approve
  approved_by_inventory --> received_by_salesperson: action_salesperson_receive
```

Roles y acciones:

- `salesperson`: crea en `draft`, puede borrar/editar en draft, puede marcar received cuando inventory aprobo.
- `supervisor`: aprueba `draft`.
- `inventadmin`: aprueba `approved_by_supervisor`.

Regla de negocio refill:

- Bloquea submit si `totalRequestValue > stock_value_limit - stock_current_value`.

### 6.5 Attendance

Reglas:

- Check-in requiere estar dentro de zona permitida (`_inAllowedZone`) y GPS disponible.
- Check-out solo si existe attendance abierto (`_latestCheckinId > 0`).
- La pantalla recalcula estatus desde ultimo `hr.attendance`.

### 6.6 Mantenimiento

Reglas:

- Alta de request valida equipo + titulo + (opcional) gps capturado.
- Detalle permite cambiar stage y descripcion; setea `close_date` y `last_modified_by_employee_id`.

---

## 7. Riesgos de integracion para handoff

1. Auth inconsistente por endpoint.
2. Mezcla de transporte:
   - `http` plain
   - `jsonrpc` execute_kw
   - `web/dataset/call_kw`
   - endpoints custom `/api/...`
3. Campos condicionados por compania/flags (`includeExtraFields`, `isEmdadCompany`).
4. Rutas legacy/hardcoded:
   - `BranchProvider` usa host y api key hardcodeados.
   - `FuelTransactionsScreen` usa IP local `192.168.51.21`.
5. Algunas llamadas omiten API key donde otros endpoints la requieren.
6. `ApprovalListScreen` filtra por domain fijo `["id","=",13246]` (riesgo de listado incompleto en produccion).
7. Pantalla combinada refill/unload aplica funciones de aprobacion usando `model: van.refill.request` para cualquier item combinado.

---

## 8. Checklist rapido para nuevo ingeniero

1. Validar compatibilidad de headers en backend por endpoint (`Api-Key` vs `api_key` vs cookie).
2. Confirmar contrato exacto de `/api/sale/pay`:
   - en algunas pantallas se envia payload dentro de `params`.
   - en otras se envia payload plano.
3. Verificar endpoint de mantenimiento por empleado:
   - hoy concatena `baseUrlGetRecords18 + /api/maintenance/requests/by_employee`.
4. Definir y aplicar un cliente HTTP unico con estrategia de auth centralizada.
5. Congelar diccionario de campos por modelo (este doc) y crear tests de contrato para:
   - login (`api_key`, employee fields)
   - visitas start/end
   - create SO + pago contado
   - refill/unload transitions
   - checkin/checkout

---

## 9. Referencias de codigo clave

- Login y user hydration:
  - `lib/HR/loginSteps/hr_login_service.dart`
  - `lib/HR/api/os_api_client.dart`
- Core API helpers:
  - `lib/HR/api/OdooApiService.dart`
  - `lib/HR/api/ApiHelper_callModelFunction.dart`
- Clientes:
  - `lib/HR/customers/mainCustomersScreens/customer_fields.dart`
  - `lib/HR/customers/mainCustomersScreens/CustomerDetailScreen.dart`
  - `lib/HR/api/Customer_service.dart`
- Visitas:
  - `lib/HR/vanSales/Visit/PlannedVisits.dart`
  - `lib/HR/vanSales/Visit/VisitDetailsScreen.dart`
  - `lib/HR/vanSales/Visit/VisitImagesScreen.dart`
- Ventas/pagos:
  - `lib/HR/vanSales/SO/service/SalesOrderService.dart`
  - `lib/HR/vanSales/Payments/payment_service.dart`
  - `lib/HR/vanSales/Payments/CustomerPaymentScreen.dart`
- Inventario van:
  - `lib/HR/vanSales/Inventory/refill/*`
  - `lib/HR/vanSales/Inventory/unload/*`
- SelfServices:
  - `lib/SelfServices/Approval*`
  - `lib/SelfServices/leave/*`
  - `lib/SelfServices/loans/*`
- Petrol mantenimiento:
  - `lib/Petrol/Maintenance/*`
