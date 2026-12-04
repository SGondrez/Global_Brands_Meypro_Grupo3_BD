-- VERSION COMPATIBILIZADA con SQL/Seguridad/11_auditoria_usuarios.sql.
-- Punto 2. Seguridad de Global Brands Meypro, archivo 1 de 3: auditoria.
-- Conexion: SYSTEM en XEPDB1 (con permisos de auditoria).
-- Antes de este archivo:
--   1. Ejecutar 11_auditoria_usuarios.sql (punto 1 del avance).
--   2. Si aun falta el permiso DBMS_CRYPTO, ejecutar POR SEPARADO
--      SQL/Config/00_Permiso_DBMS_CRYPTO.sql con SYS AS SYSDBA en XEPDB1.
--   3. Tener creadas las 15 tablas y cargados los datos.
-- Despues: ejecutar el archivo 2 de encriptacion con GLOBAL_BRANDS_PROYECTO
-- y el archivo 3 de revision con SYSTEM en XEPDB1.
-- Este archivo NO concede permisos de SYS ni modifica los datos de las tablas.
-- ATENCION: es un script de instalacion; NO volver a ejecutarlo si las
-- politicas POL_GB_* o FGA_GB_* ya existen.

-- Paso 1. Requisito: permiso de cifrado.
-- La comprobacion es informativa; no se intenta dar el GRANT desde SYSTEM.
SELECT GRANTEE, OWNER, TABLE_NAME, PRIVILEGE
FROM DBA_TAB_PRIVS
WHERE GRANTEE = 'GLOBAL_BRANDS_PROYECTO'
  AND OWNER = 'SYS'
  AND TABLE_NAME = 'DBMS_CRYPTO'
  AND PRIVILEGE = 'EXECUTE';
-- Debe devolver una fila antes de ejecutar el archivo 2 de encriptacion.

-- Paso 2. Auditoria unificada.
-- Las politicas unificadas se consultan en UNIFIED_AUDIT_TRAIL.
-- La auditoria fina FGA puede verse en DBA_FGA_AUDIT_TRAIL en Oracle XE/19c.

-- 2.1 Cambios de datos en las otras 10 tablas (30 acciones).
-- Las 5 tablas CLIENTE, FACTURA, VISITA, PRODUCTO y RECLAMO ya
-- estan cubiertas por GB_AUD_CAMBIOS del punto 1.
-- Total combinado: 15 tablas.
--
-- lo haga el usuario que lo haga.
CREATE AUDIT POLICY POL_GB_CAMBIOS
  ACTIONS INSERT ON GLOBAL_BRANDS_PROYECTO.SUCURSAL,         UPDATE ON GLOBAL_BRANDS_PROYECTO.SUCURSAL,         DELETE ON GLOBAL_BRANDS_PROYECTO.SUCURSAL,
          INSERT ON GLOBAL_BRANDS_PROYECTO.EMPLEADO,         UPDATE ON GLOBAL_BRANDS_PROYECTO.EMPLEADO,         DELETE ON GLOBAL_BRANDS_PROYECTO.EMPLEADO,
          INSERT ON GLOBAL_BRANDS_PROYECTO.PAGO_SALARIO,     UPDATE ON GLOBAL_BRANDS_PROYECTO.PAGO_SALARIO,     DELETE ON GLOBAL_BRANDS_PROYECTO.PAGO_SALARIO,
          INSERT ON GLOBAL_BRANDS_PROYECTO.CONTRATO,         UPDATE ON GLOBAL_BRANDS_PROYECTO.CONTRATO,         DELETE ON GLOBAL_BRANDS_PROYECTO.CONTRATO,
          INSERT ON GLOBAL_BRANDS_PROYECTO.MARCA,            UPDATE ON GLOBAL_BRANDS_PROYECTO.MARCA,            DELETE ON GLOBAL_BRANDS_PROYECTO.MARCA,
          INSERT ON GLOBAL_BRANDS_PROYECTO.ASIGNACION,       UPDATE ON GLOBAL_BRANDS_PROYECTO.ASIGNACION,       DELETE ON GLOBAL_BRANDS_PROYECTO.ASIGNACION,
          INSERT ON GLOBAL_BRANDS_PROYECTO.DETALLE_VISITA,   UPDATE ON GLOBAL_BRANDS_PROYECTO.DETALLE_VISITA,   DELETE ON GLOBAL_BRANDS_PROYECTO.DETALLE_VISITA,
          INSERT ON GLOBAL_BRANDS_PROYECTO.INCIDENCIA,       UPDATE ON GLOBAL_BRANDS_PROYECTO.INCIDENCIA,       DELETE ON GLOBAL_BRANDS_PROYECTO.INCIDENCIA,
          INSERT ON GLOBAL_BRANDS_PROYECTO.DESPACHO,         UPDATE ON GLOBAL_BRANDS_PROYECTO.DESPACHO,         DELETE ON GLOBAL_BRANDS_PROYECTO.DESPACHO,
          INSERT ON GLOBAL_BRANDS_PROYECTO.DETALLE_DESPACHO, UPDATE ON GLOBAL_BRANDS_PROYECTO.DETALLE_DESPACHO, DELETE ON GLOBAL_BRANDS_PROYECTO.DETALLE_DESPACHO;

-- 2.2 Consultas a la informacion comercial: clientes, contratos y facturas.
CREATE AUDIT POLICY POL_GB_CONSULTAS
  ACTIONS SELECT ON GLOBAL_BRANDS_PROYECTO.CLIENTE,
          SELECT ON GLOBAL_BRANDS_PROYECTO.CONTRATO,
          SELECT ON GLOBAL_BRANDS_PROYECTO.FACTURA;

-- 2.3 Entradas y salidas de la base (conexiones).
-- Para el esquema propietario. Los siete usuarios departamentales ya
-- tienen LOGON auditado por GB_AUD_LOGIN del punto 1.
CREATE AUDIT POLICY POL_GB_SESIONES
  ACTIONS LOGON, LOGOFF;

-- Se encienden las politicas. Las dos primeras valen para todos los usuarios.
-- La de sesiones solo para el propietario del proyecto para evitar duplicidad
-- con GB_AUD_LOGIN. Las otras dos aplican a todos los usuarios.
AUDIT POLICY POL_GB_CAMBIOS;
AUDIT POLICY POL_GB_CONSULTAS;
AUDIT POLICY POL_GB_SESIONES BY GLOBAL_BRANDS_PROYECTO;

-- Paso 3. Auditoria fina (FGA) para los datos mas delicados.
-- Solo anota las consultas que leen alguna de las columnas indicadas.
-- audit_condition va en NULL para que cuente cualquier fila.

-- 3.1 Cedula, telefono, correo y salario base de los empleados. Tambien queda
-- anotado quien los lea por medio de la vista que crea el archivo 2.
BEGIN
  DBMS_FGA.ADD_POLICY(
    object_schema   => 'GLOBAL_BRANDS_PROYECTO',
    object_name     => 'EMPLEADO',
    policy_name     => 'FGA_GB_EMPLEADO',
    audit_condition => NULL,
    audit_column    => 'CEDULA,TELEFONO,CORREO,SALARIO_BASE',
    statement_types => 'SELECT');
END;
/

-- 3.2 Montos de la planilla.
BEGIN
  DBMS_FGA.ADD_POLICY(
    object_schema   => 'GLOBAL_BRANDS_PROYECTO',
    object_name     => 'PAGO_SALARIO',
    policy_name     => 'FGA_GB_PAGO_SALARIO',
    audit_condition => NULL,
    audit_column    => 'SALARIO_BRUTO,MONTO_EXTRAS,DEDUCCIONES,SALARIO_NETO',
    statement_types => 'SELECT');
END;
/

-- Paso 4. Revision.
-- Permiso sobre DBMS_CRYPTO: una fila con EXECUTE.
SELECT GRANTEE, TABLE_NAME, PRIVILEGE
FROM DBA_TAB_PRIVS
WHERE GRANTEE = 'GLOBAL_BRANDS_PROYECTO'
AND OWNER = 'SYS'
AND TABLE_NAME = 'DBMS_CRYPTO'
AND PRIVILEGE = 'EXECUTE';

-- Politicas encendidas: POL_GB_CAMBIOS y POL_GB_CONSULTAS con ALL USERS, y
-- POL_GB_SESIONES una vez para GLOBAL_BRANDS_PROYECTO.
SELECT POLICY_NAME, ENABLED_OPTION, ENTITY_NAME, SUCCESS, FAILURE
FROM AUDIT_UNIFIED_ENABLED_POLICIES
WHERE POLICY_NAME LIKE 'POL_GB_%'
ORDER BY POLICY_NAME, ENTITY_NAME;

-- Acciones que vigila cada politica: 30 en POL_GB_CAMBIOS (3 por cada una de las 10 tablas),
-- 3 en POL_GB_CONSULTAS y 2 en POL_GB_SESIONES.
SELECT POLICY_NAME, COUNT(*) AS ACCIONES
FROM AUDIT_UNIFIED_POLICIES
WHERE POLICY_NAME LIKE 'POL_GB_%'
GROUP BY POLICY_NAME
ORDER BY POLICY_NAME;

-- Politicas FGA: tienen que salir las dos con ENABLED = YES.
SELECT OBJECT_NAME, POLICY_NAME, POLICY_COLUMN, ENABLED, SEL
FROM DBA_AUDIT_POLICIES
WHERE OBJECT_SCHEMA = 'GLOBAL_BRANDS_PROYECTO'
ORDER BY OBJECT_NAME;

-- Si hay que volver a correr este archivo, primero se deshace lo anterior:
-- NOAUDIT POLICY POL_GB_CAMBIOS;
-- NOAUDIT POLICY POL_GB_CONSULTAS;
-- NOAUDIT POLICY POL_GB_SESIONES BY GLOBAL_BRANDS_PROYECTO;
-- DROP AUDIT POLICY POL_GB_CAMBIOS;
-- DROP AUDIT POLICY POL_GB_CONSULTAS;
-- DROP AUDIT POLICY POL_GB_SESIONES;
-- EXEC DBMS_FGA.DROP_POLICY('GLOBAL_BRANDS_PROYECTO', 'EMPLEADO', 'FGA_GB_EMPLEADO');
-- EXEC DBMS_FGA.DROP_POLICY('GLOBAL_BRANDS_PROYECTO', 'PAGO_SALARIO', 'FGA_GB_PAGO_SALARIO');
