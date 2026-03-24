# Documentación Técnica - Servicios y Endpoints

Este documento detalla la arquitectura de servicios, endpoints y lógica de negocio del proyecto **Nearest Warehouse Odoo Flutter**.

## 1. Arquitectura de Comunicación
El proyecto utiliza una arquitectura híbrida para comunicarse con el backend Odoo 18:
- **Odoo JSON-RPC 2.0:** Utilizado para operaciones CRUD estándar y reportes financieros.
- **GF Logistics API:** Un API especializado para la gestión de rutas de última milla y logística.
- **Protocolos:** Principalmente `POST` con cuerpos JSON y autenticación mediante `Api-Key` o `X-GF-Employee-Token`.

---

## 2. Catálogo de Servicios Principales

### A. VisitPlanService (`lib/HR/vanSales/Visit/service/VisitPlans.dart`)
Es el motor de la logística. Maneja la transición entre el sistema Legacy y el nuevo sistema GF.
- **`fetchPlanStops`**: Recupera la hoja de ruta del día. Calcula distancias y genera URLs optimizadas para Google Maps.
- **`startStopCheckin`**: Endpoint `/stop/checkin`. Registra el inicio de la visita con validación GPS.
- **`uploadStopImage`**: Permite subir evidencias fotográficas directamente a la parada de la ruta en formato Base64.
- **Gestión de Incidencias**: Permite reportar problemas en ruta (ej. cliente cerrado) mediante el catálogo de `gf.route.incident`.

### B. OdooApiService (`lib/HR/api/OdooApiService.dart`)
Gestiona consultas genéricas y salud financiera.
- **`getRecordsSum`**: Realiza sumatorias dinámicas en el servidor (ej. "Total vendido hoy").
- **`getAccountMoveLineSums2`**: Consulta el balance de caja en tiempo real. Crucial para que el vendedor sepa cuánto dinero debe liquidar.

### C. SalesOrderService & ProductService
Gestión del ciclo de ventas e inventario.
- **Ventas**: Creación de `sale.order` con lógica de validación de precios y descuentos.
- **Inventario de Van**: Consulta existencias específicas en la ubicación (Stock Location) asignada al vehículo del vendedor.

---

## 3. Seguridad y Variables Globales
La configuración se centraliza en `lib/Constants.dart`:
- **`AppGlobals`**: Almacena las URLs base dinámicas (`baseUrl`, `baseUrlGetRecords18`).
- **`GlobalUser`**: Singleton que mantiene la sesión activa, el ID del empleado y los permisos (ej. `allow_offdate_visits`).

---

## 4. Guía de Generación de Build (APK)

### Comandos de Preparación
```bash
flutter clean
flutter pub get
```

### Generación de APK para Producción
- **APK Única (Fat APK):**
  ```bash
  flutter build apk --release
  ```
- **APKs Divididas (Más ligeras):**
  ```bash
  flutter build apk --split-per-abi
  ```

### Instalación Directa
```bash
flutter run --release
# O mediante ADB si ya tienes el archivo
adb install build/app/outputs/flutter-apk/app-release.apk
```

---

## 5. Lógica de Negocio Crítica
- **Validación KYC:** La app bloquea el inicio de visitas si el cliente no tiene el proceso de "Know Your Customer" completo.
- **Geofencing:** Las visitas se ordenan automáticamente por proximidad utilizando el GPS del dispositivo.
- **Soporte Offline:** Aunque depende de Odoo, el sistema de mapeo de paradas (`_mapLegacyVisitStop`) permite mantener la estructura de datos para futuras implementaciones de persistencia local.
