# Registro de Cambios (CHANGELOG) - Turismo Seguro Cusco

Este proyecto sigue el estándar de **Versionado Semántico (SemVer)** bajo el formato `MAYOR.MENOR.PARCHE+BUILD` definido en `pubspec.yaml`:

- **MAYOR (`X.0.0`):** Cambios incompatibles o lanzamientos principales hacia producción.
- **MENOR (`0.X.0`):** Incorporación de nuevas funcionalidades compatibles (ej. nuevos módulos de ruteo o sensores).
- **PARCHE (`0.0.X`):** Corrección de errores, parches de seguridad y mejoras de rendimiento.
- **BUILD (`+N`):** Número entero autoincremental obligatorio (`versionCode` en Android / `CFBundleVersion` en iOS) para cada artefacto enviado a Google Play Console o App Store Connect.

---

## [1.0.0+1] - 2026-11-21
### Agregado
- Integración de autenticación federada con Google Sign-In y Firebase Authentication (`AuthService`).
- Módulo de monitoreo de aforo en tiempo real para atractivos turísticos del centro histórico de Cusco (`AforoScreen`).
- Cálculo de rutas alternas de desvío peatonal mediante servicio OSRM (`OsrmRoutingService`).
- Declaración explícita de permisos de geolocalización y conectividad en `AndroidManifest.xml`.
- Preparación de identidad de paquete (`com.turismoseguro.turismo_inteligente_cusco_app`) y configuración base para empaquetado de producción.