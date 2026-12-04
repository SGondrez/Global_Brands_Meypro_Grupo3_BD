-- Global Brands Meypro - permiso administrativo previo a encriptacion.
-- Ejecutar SOLAMENTE con SYS, rol SYSDBA, en la PDB XEPDB1.
-- Conexion sugerida en SQL Developer: SYS_XEPDB1.
-- NO ejecutar desde SYSTEM ni GLOBAL_BRANDS_PROYECTO.
-- Este permiso se concede directamente al esquema porque las funciones
-- almacenadas no pueden usar un privilegio que venga solo de un rol.
-- Si el permiso ya fue concedido en la instalacion actual, NO hace falta
-- repetir el archivo; el GRANT es seguro de repetir en una nueva instalacion.

SHOW USER;
SHOW CON_NAME;

-- Debe mostrarse SYS / XEPDB1. Si no coincide, DETENERSE aqui.
SELECT OWNER, OBJECT_NAME, STATUS
FROM DBA_OBJECTS
WHERE OWNER = 'SYS'
  AND OBJECT_NAME = 'DBMS_CRYPTO'
  AND OBJECT_TYPE = 'PACKAGE';

-- EJECUTAR SOLO si las comprobaciones anteriores son correctas.
GRANT EXECUTE ON SYS.DBMS_CRYPTO TO GLOBAL_BRANDS_PROYECTO;

-- Comprobacion: una fila con EXECUTE.
SELECT GRANTEE, OWNER, TABLE_NAME, PRIVILEGE
FROM DBA_TAB_PRIVS
WHERE OWNER = 'SYS'
  AND TABLE_NAME = 'DBMS_CRYPTO'
  AND GRANTEE = 'GLOBAL_BRANDS_PROYECTO'
  AND PRIVILEGE = 'EXECUTE';
