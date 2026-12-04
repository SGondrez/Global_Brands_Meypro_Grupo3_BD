-- Global Brands Meypro - Punto 2: revision de la seguridad (archivo 3 de 3).
-- Conexion: SYSTEM en XEPDB1, con permisos para consultar las vistas DBA_*.
-- Ejecutar DESPUES de instalar las politicas y realizar pruebas con usuarios.
-- SOLO CONSULTAS: se puede ejecutar varias veces con F5; no modifica datos.
-- Los eventos antiguos pueden no corresponder a estas politicas.

-- 1. Resumen de los eventos de auditoria que afectan objetos del proyecto.
-- Se distingue una operacion correcta de un intento fallido (RETURN_CODE <> 0).
-- Incluye las politicas del punto 1 y las del punto 2.
SELECT DBUSERNAME,
       ACTION_NAME,
       CASE WHEN RETURN_CODE = 0 THEN 'EXITO' ELSE 'FALLO' END AS RESULTADO,
       COUNT(*) AS TOTAL
FROM UNIFIED_AUDIT_TRAIL
WHERE OBJECT_SCHEMA = 'GLOBAL_BRANDS_PROYECTO'
  AND (UNIFIED_AUDIT_POLICIES LIKE '%GB_AUD_CAMBIOS%'
    OR UNIFIED_AUDIT_POLICIES LIKE '%GB_AUD_RRHH%'
    OR UNIFIED_AUDIT_POLICIES LIKE '%POL_GB_CAMBIOS%'
    OR UNIFIED_AUDIT_POLICIES LIKE '%POL_GB_CONSULTAS%')
GROUP BY DBUSERNAME, ACTION_NAME,
         CASE WHEN RETURN_CODE = 0 THEN 'EXITO' ELSE 'FALLO' END
ORDER BY DBUSERNAME, ACTION_NAME, RESULTADO;

-- 2. INSERT/UPDATE/DELETE auditados sobre las tablas del proyecto.
-- GB_AUD_CAMBIOS audita CLIENTE, FACTURA, VISITA, PRODUCTO y RECLAMO.
-- POL_GB_CAMBIOS complementa las otras diez tablas originales.
-- Una accion con RETURN_CODE distinto de 0 es un intento FALLIDO.
SELECT EVENT_TIMESTAMP, DBUSERNAME, ACTION_NAME, OBJECT_NAME,
       RETURN_CODE,
       CASE WHEN RETURN_CODE = 0 THEN 'EXITO' ELSE 'FALLO' END AS RESULTADO,
       UNIFIED_AUDIT_POLICIES, SQL_TEXT
FROM UNIFIED_AUDIT_TRAIL
WHERE OBJECT_SCHEMA = 'GLOBAL_BRANDS_PROYECTO'
  AND ACTION_NAME IN ('INSERT', 'UPDATE', 'DELETE')
  AND (UNIFIED_AUDIT_POLICIES LIKE '%GB_AUD_CAMBIOS%'
    OR UNIFIED_AUDIT_POLICIES LIKE '%POL_GB_CAMBIOS%')
ORDER BY EVENT_TIMESTAMP DESC;

-- 3. SOLO consultas comerciales (POL_GB_CONSULTAS).
-- Corregido: no confundir lecturas de EMPLEADO/PAGO_SALARIO con consultas
-- comerciales. Se exige tanto la politica como las tres tablas cubiertas.
SELECT EVENT_TIMESTAMP, DBUSERNAME, OBJECT_NAME,
       RETURN_CODE, UNIFIED_AUDIT_POLICIES, SQL_TEXT
FROM UNIFIED_AUDIT_TRAIL
WHERE OBJECT_SCHEMA = 'GLOBAL_BRANDS_PROYECTO'
  AND ACTION_NAME = 'SELECT'
  AND OBJECT_NAME IN ('CLIENTE', 'CONTRATO', 'FACTURA')
  AND UNIFIED_AUDIT_POLICIES LIKE '%POL_GB_CONSULTAS%'
ORDER BY EVENT_TIMESTAMP DESC;

-- 4. Lecturas de columnas sensibles por FGA.
-- En algunas configuraciones, especialmente en versiones anteriores a 26ai,
-- la primera consulta puede estar vacia aunque la FGA este funcionando.
-- En ese caso revisar la segunda: DBA_FGA_AUDIT_TRAIL.
SELECT EVENT_TIMESTAMP, DBUSERNAME, FGA_POLICY_NAME,
       OBJECT_NAME, SQL_TEXT
FROM UNIFIED_AUDIT_TRAIL
WHERE OBJECT_SCHEMA = 'GLOBAL_BRANDS_PROYECTO'
  AND FGA_POLICY_NAME IN ('FGA_GB_EMPLEADO', 'FGA_GB_PAGO_SALARIO')
ORDER BY EVENT_TIMESTAMP DESC;

-- 4.1 Vista clasica FGA: en tus pruebas devolvio registros correctamente.
-- Esta consulta es valida aunque la anterior no devuelva filas.
SELECT TIMESTAMP, DB_USER, POLICY_NAME, OBJECT_NAME, SQL_TEXT
FROM DBA_FGA_AUDIT_TRAIL
WHERE OBJECT_SCHEMA = 'GLOBAL_BRANDS_PROYECTO'
  AND POLICY_NAME IN ('FGA_GB_EMPLEADO', 'FGA_GB_PAGO_SALARIO')
ORDER BY TIMESTAMP DESC;

-- 5. Sesiones de los 8 usuarios del proyecto.
-- POL_GB_SESIONES cubre LOGON/LOGOFF del propietario del esquema.
-- GB_AUD_LOGIN cubre LOGON de los siete departamentos (no necesariamente LOGOFF).
-- RETURN_CODE = 0: operacion exitosa. Otro valor: intento fallido.
SELECT EVENT_TIMESTAMP, DBUSERNAME, ACTION_NAME,
       USERHOST, RETURN_CODE, UNIFIED_AUDIT_POLICIES
FROM UNIFIED_AUDIT_TRAIL
WHERE ACTION_NAME IN ('LOGON', 'LOGOFF')
  AND (
       (DBUSERNAME = 'GLOBAL_BRANDS_PROYECTO'
        AND UNIFIED_AUDIT_POLICIES LIKE '%POL_GB_SESIONES%')
       OR
       (DBUSERNAME IN ('GB_GERENCIA', 'GB_ADMINISTRACION',
                       'GB_CONTABILIDAD', 'GB_RRHH', 'GB_SERVICIO',
                       'GB_OPERACIONES', 'GB_ALMACEN')
        AND UNIFIED_AUDIT_POLICIES LIKE '%GB_AUD_LOGIN%')
      )
ORDER BY EVENT_TIMESTAMP DESC;

-- 6. Pruebas manuales opcionales (cada una en la conexion indicada).
-- GB_SERVICIO (consultas comerciales y acceso restringido):
--   SELECT COUNT(*) FROM GLOBAL_BRANDS_PROYECTO.CLIENTE;
--   SELECT COUNT(*) FROM GLOBAL_BRANDS_PROYECTO.PAGO_SALARIO; -- ORA-00942 esperado
-- GB_RRHH (FGA y vista descifrada):
--   SELECT ID_EMPLEADO, CEDULA, TELEFONO, CORREO
--   FROM GLOBAL_BRANDS_PROYECTO.V_EMPLEADO_RRHH WHERE ID_EMPLEADO <= 5;
--   SELECT ID_PAGO, SALARIO_BRUTO, SALARIO_NETO
--   FROM GLOBAL_BRANDS_PROYECTO.PAGO_SALARIO WHERE ID_PAGO <= 5;
-- GB_OPERACIONES (no tiene acceso a la vista descifrada):
--   SELECT * FROM GLOBAL_BRANDS_PROYECTO.V_EMPLEADO_RRHH; -- ORA-00942 esperado
-- Despues volver a correr este archivo con SYSTEM para consultar los eventos.
