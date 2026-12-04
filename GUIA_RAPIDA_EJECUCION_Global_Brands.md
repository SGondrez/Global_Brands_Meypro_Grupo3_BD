# Global Brands Meypro — Guía rápida de ejecución SQL

**Proyecto:** SC-503 · Grupo 3  
**Herramienta:** Oracle SQL Developer · Oracle XE / PDB `XEPDB1`  
**Objetivo:** instalar y comprobar el proyecto desde cero siguiendo las carpetas del repositorio.

> **Importante:** esta guía supone una **PDB limpia de objetos del proyecto**, no una instancia Oracle vacía. **No ejecutes `DROP USER` ni scripts de creación sobre la instalación que ya funciona.** Haz un respaldo antes de modificar o cifrar datos. Abre cada archivo con la conexión indicada y ejecútalo con **F5 (Run Script)**. Si aparece un error `ORA-` o `PLS-`, detente; no repitas todo el archivo.

## 1. Conexiones necesarias

| Conexión | Usuario / rol | Uso |
|---|---|---|
| Administración | `SYSTEM` en `XEPDB1` | Esquema, perfiles, usuarios, roles, auditorías y comprobaciones DBA |
| Privilegios especiales | `SYS` con rol `SYSDBA`, en `XEPDB1` | Autorizar `DBMS_CRYPTO` y permisos especiales cuando corresponda |
| Proyecto | `GLOBAL_BRANDS_PROYECTO` en `XEPDB1` | Tablas, carga, cifrado, vistas materializadas, gestión y monitoreo |
| Departamentos | `GB_SERVICIO`, `GB_RRHH`, `GB_OPERACIONES`, etc. | Pruebas de acceso y auditoría |

En la instalación probada se utilizó **localhost**, puerto **15211** y servicio **XEPDB1**; ajusta host y puerto si el servidor es otro. Las credenciales de prueba se definen en los SQL de creación; **no publiques contraseñas ni claves reales**.

Comprobación al cambiar de conexión:

```sql
SHOW USER;
SHOW CON_NAME;
```

El contenedor debe ser `XEPDB1`, **no** `CDB$ROOT`.

## 2. Instalación original — ejecutar en este orden

| Orden | Archivo del repositorio | Conexión | Comprobación rápida |
|---:|---|---|---|
| 1 | `SQL/Config/01_esquema.sql` | SYSTEM | Existe `GLOBAL_BRANDS_PROYECTO`; cuota en `USERS` |
| 2 | `SQL/Seguridad/02_perfiles.sql` | SYSTEM | 3 perfiles |
| 3 | `SQL/Seguridad/03_usuarios.sql` | SYSTEM | 7 usuarios departamentales `OPEN` |
| 4 | `SQL/Seguridad/04_roles.sql` | SYSTEM | 7 roles `ROL_GB_*` |
| 5 | `SQL/Seguridad/05_asign_roles.sql` | SYSTEM | Roles y `CREATE SESSION` asignados |
| 6 | `SQL/Estructuras/06_GLOBAL_BRANDS_PROYECTO.sql` | PROYECTO | 15 tablas, relaciones e índices |
| 7 | `SQL/Seguridad/07_permisos_tabla.sql` | PROYECTO | `GRANT` correctos a roles |
| 8 | `SQL/Consultas/08_verificacion_previa.sql` | PROYECTO | 15 tablas vacías |
| 9 | `SQL/Datos/09_Carga_Datos_Global_Brands.sql` | PROYECTO | 50 registros por tabla: **750** en total |
| 10 | `SQL/Consultas/10_Verificacion_Global_Brands.sql` | PROYECTO | 11 comprobaciones con `ERRORES = 0` |
| 11 | `SQL/Seguridad/11_auditoria_usuarios.sql` | SYSTEM | 3 políticas `GB_AUD_*` habilitadas |
| 12 | `SQL/Consultas/12_pruebas_usuarios_auditoria.sql` | SYSTEM | Usuarios, roles, privilegios y registros de auditoría |

**Pruebas departamentales:** `GB_SERVICIO` debe consultar `CLIENTE` y recibir `ORA-00942` al intentar consultar `PAGO_SALARIO`; `GB_RRHH` debe poder consultar `PAGO_SALARIO`. Después, vuelve a consultar la auditoría desde SYSTEM.

## 3. Seguridad — correcciones B y C integradas

**Antes del cifrado:** guarda una copia recuperable de los datos de empleados. Estos scripts son de **instalación inicial** y no se deben repetir sobre una base ya cifrada.

| Orden | Archivo | Conexión | Acción |
|---:|---|---|---|
| 13 | `SQL/Config/00_Permiso_DBMS_CRYPTO.sql` **(nuevo)** | **SYS AS SYSDBA** | Concede `EXECUTE ON SYS.DBMS_CRYPTO` al esquema |
| 14 | `SQL/Seguridad/02_Seguridad_1_Auditoria_Global_Brands.sql` **(corregido)** | SYSTEM | Crea `POL_GB_*` y dos políticas FGA; **ya no intenta hacer el GRANT de SYS** |
| 15 | `SQL/Seguridad/02_Seguridad_2_Encriptacion_Global_Brands.sql` | PROYECTO | Cifra 50 empleados, crea vista, triggers y bitácora; **ejecutar una sola vez** |
| 16 | `SQL/Seguridad/02_Seguridad_3_Revision_Global_Brands.sql` **(corregido)** | SYSTEM | Solo consultas; separa eventos comerciales, cambios, FGA y sesiones |

Resultados esperados del paso 15: **7 objetos de seguridad `VALID`**, `SIN_CIFRAR = 0`, bitácora de prueba con **2 registros** y sin empleado/pago ficticio 999. Para comprobar permisos, `GB_RRHH` puede acceder a `V_EMPLEADO_RRHH`, mientras `GB_OPERACIONES` debe recibir `ORA-00942` al intentar leerla.

**Auditoría FGA:** si su consulta en `UNIFIED_AUDIT_TRAIL` devuelve 0 filas, comprueba `DBA_FGA_AUDIT_TRAIL` mediante el archivo de revisión. En la instalación probada, esta última vista sí mostró eventos FGA. El archivo corregido ya distingue consultas comerciales de lecturas salariales y operaciones exitosas de fallidas.

## 4. Gestión administrativa

### Vistas materializadas y desnormalización

1. Desde SYSTEM (solo si falta el privilegio), ejecutar:

   ```sql
   GRANT CREATE MATERIALIZED VIEW TO GLOBAL_BRANDS_PROYECTO;
   ```

2. Desde **PROYECTO**, ejecutar **una sola vez** `SQL/Gestion/Vistas_Materializadas_Global.sql`. Verificar `MV_GB_VISITAS_FACTURA` y `MV_GB_VISITAS_SUCURSAL` en `USER_MVIEWS`.
3. Desde **PROYECTO**, ejecutar **por bloques** `SQL/Gestion/Desnormalizacion_Global.sql`. Crear `GB_FACTURA_DESNORMALIZADA` una sola vez; debe contener 50 filas y `DIFERENCIAS = 0` frente a la consulta original. El bloque de refresco final solo se usa cuando cambien los datos.

### Respaldo (Data Pump)

4. Comprobar que existe `DATA_PUMP_DIR` y que el esquema tiene permisos `READ` y `WRITE`. Si faltan, concederlos desde la cuenta administradora autorizada.
5. Como **PROYECTO**, ejecutar `SQL/Gestion/Respaldo_Global_Brands.sql` **por bloques**: inventario → `DBMS_DATAPUMP` → verificación de archivos → lectura de log. **No repetir** el mismo trabajo ni reutilizar nombres de dump; cambiar el sufijo para respaldos futuros.
6. Confirmar que existen `gb_respaldo_02.dmp` y `gb_exp_02.log` y que el log contiene **`successfully completed`** sin errores. El dump está en el **servidor de Oracle**, no en SQL Developer. Guardar además una copia privada externa; no subir el dump a GitHub.

### Recuperación de prueba

7. Verificar el dump y su log; crear un usuario **vacío** `GB_RECUPERACION` con cuota en `USERS` y privilegios necesarios. Para importar entre esquemas se necesitan permisos administrativos adecuados (p. ej., `DATAPUMP_IMP_FULL_DATABASE` en la cuenta que importa). Otorgar `EXECUTE ON SYS.DBMS_CRYPTO` al destino si es necesario, desde SYS.
8. Con la **cuenta administradora autorizada**, ejecutar **solo el bloque de importación completa** de `SQL/Gestion/Recuperacion_Global_Brands.sql`: usa `REMAP_SCHEMA` hacia `GB_RECUPERACION`.
9. Leer `gb_imp_completo_02.log`; verificar **`successfully completed`**, recuentos y objetos `VALID`. **No ejecutar el PASO 5 opcional de recuperación de tabla individual** durante la prueba. No usar el esquema principal como destino.

En la prueba realizada, la exportación y la importación finalizaron correctamente; el dump contenía **19 objetos con datos** (15 tablas originales, 2 tablas adicionales y 2 vistas materializadas).

## 5. Monitoreo y optimización

| Archivo | Conexión | Qué comprobar |
|---|---|---|
| `SQL/Monitoreo/04_01_Monitoreo.sql` | PROYECTO | Apartados M1–M6: disponibilidad, 15 × 50 filas, 0 objetos inválidos, estadísticas, espacio y cuota |
| `SQL/Monitoreo/04_02_Optimizacion.sql` **(versión corregida sin binds)** | PROYECTO | Equivalencia de facturas y visitas (`SOLO_ANTES = 0`, `SOLO_DESPUES = 0`), planes `EXPLAIN PLAN` y tiempos |

Ejecutar con **F5**. Asegúrate de que el archivo de optimización sea la **versión corregida sin `:gb_fecha_v` ni `:gb_sucursal`**, para que SQL Developer no abra *Enter Binds*. Con 50 registros por tabla, no afirmar que una consulta es más rápida sin mediciones representativas.

## 6. Validación y evidencias finales

- Ejecutar nuevamente `SQL/Consultas/10_Verificacion_Global_Brands.sql` como **PROYECTO**: las **11 verificaciones** deben mostrar `ERRORES = 0`.
- Verificar 7 usuarios, roles y perfiles; auditorías `GB_AUD_*` y `POL_GB_*`; 7 objetos de seguridad `VALID`; 2 vistas materializadas; respaldo y recuperación con logs satisfactorios.
- Guardar capturas de los resultados (U: usuarios/auditoría; S: seguridad; G: gestión; M: monitoreo; O: optimización). Los permisos rechazados intencionalmente pueden mostrar `ORA-00942`.

### Si ya instalaste el proyecto

**No vuelvas a ejecutar los pasos de creación, carga, auditorías, cifrado, vistas o importación.** Para aplicar las correcciones **B y C**, reemplaza solo los dos SQL de `Seguridad` indicados arriba y añade `SQL/Config/00_Permiso_DBMS_CRYPTO.sql`. En la base existente basta con volver a ejecutar **`02_Seguridad_3_Revision_Global_Brands.sql`** para comprobar sus consultas; el permiso de `DBMS_CRYPTO` ya fue concedido durante la instalación.

---

**Nota de seguridad:** las contraseñas y la clave AES incluidas en los scripts son datos de demostración académica; no deben reutilizarse como credenciales de producción. El respaldo lógico Data Pump tampoco sustituye, por sí solo, un plan de recuperación completa de la instancia.
