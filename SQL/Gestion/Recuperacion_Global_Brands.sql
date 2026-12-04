-- VERSION COMPATIBILIZADA para USERs y sin requerir DBMS_CLOUD.
-- IMPORTANTE: importar entre esquemas puede requerir DATAPUMP_IMP_FULL_DATABASE.
-- No ejecutar importacion sin validar dump, log y permisos. NO borra datos.
-- Ejecutar por bloques. NO borrar tablas reales.
-- Usar solo un respaldo cuyo log confirme finalizacion exitosa.
-- PASO 1. ADMIN: preparar un esquema independiente y privado.
SELECT USERNAME FROM DBA_USERS WHERE USERNAME = 'GB_RECUPERACION';
-- Descomentar y cambiar contrasena antes de ejecutar, solo si no existe:
-- CREATE USER GB_RECUPERACION IDENTIFIED BY "CAMBIAR_CONTRASENA";
-- GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE,
-- CREATE TRIGGER, CREATE SEQUENCE, CREATE MATERIALIZED VIEW TO GB_RECUPERACION;
-- ALTER USER GB_RECUPERACION QUOTA UNLIMITED ON USERS;
-- GRANT EXECUTE ON DBMS_CRYPTO TO GB_RECUPERACION;
-- ADMIN necesita DATAPUMP_IMP_FULL_DATABASE para remapear a otro esquema
-- (y privilegios sobre DATA_PUMP_DIR). Comprobar antes de continuar.
-- El destino debe estar vacio; no usar el esquema principal como destino.
SELECT OBJECT_NAME FROM DBA_OBJECTS WHERE OWNER = 'GB_RECUPERACION';

-- PASO 2. ADMIN: importar TODO el esquema en el destino vacio.
DECLARE
    h NUMBER;
    n NUMBER;
BEGIN
    SELECT COUNT(*) INTO n FROM DBA_USERS WHERE USERNAME = 'GB_RECUPERACION';
    IF n = 0 THEN RAISE_APPLICATION_ERROR(-20001, 'Crear destino primero'); END IF;
    SELECT COUNT(*) INTO n FROM DBA_OBJECTS WHERE OWNER = 'GB_RECUPERACION';
    IF n > 0 THEN RAISE_APPLICATION_ERROR(-20002, 'Destino no esta vacio'); END IF;
    h := DBMS_DATAPUMP.OPEN('IMPORT', 'SCHEMA', job_name => 'GB_IMP_COMPLETO_02');
    DBMS_DATAPUMP.ADD_FILE(h, 'gb_respaldo_02.dmp', 'DATA_PUMP_DIR');
    DBMS_DATAPUMP.ADD_FILE(h, 'gb_imp_completo_02.log', 'DATA_PUMP_DIR', filetype => DBMS_DATAPUMP.KU$_FILE_TYPE_LOG_FILE);
    DBMS_DATAPUMP.METADATA_FILTER(h, 'SCHEMA_EXPR', '= ''GLOBAL_BRANDS_PROYECTO''');
    DBMS_DATAPUMP.METADATA_REMAP(h, 'REMAP_SCHEMA', 'GLOBAL_BRANDS_PROYECTO', 'GB_RECUPERACION');
    -- No conceder a los roles originales acceso a la copia de prueba.
    DBMS_DATAPUMP.METADATA_FILTER(h, 'EXCLUDE_PATH_EXPR', 'IN (''GRANT'', ''USER'')');
    DBMS_DATAPUMP.START_JOB(h);
    DBMS_DATAPUMP.DETACH(h);
END;
/
-- PASO 3. ADMIN: comprobar finalizacion y revisar el log.
SELECT OWNER_NAME, JOB_NAME, STATE FROM DBA_DATAPUMP_JOBS;
-- Comprobar dump/log mediante UTL_FILE.FGETATTR (como en Respaldo_Global_Brands.sql).
SET SERVEROUTPUT ON
DECLARE
    f UTL_FILE.FILE_TYPE;
    linea VARCHAR2(32767);
BEGIN
    f := UTL_FILE.FOPEN('DATA_PUMP_DIR', 'gb_imp_completo_02.log', 'R', 32767);
    LOOP
        BEGIN
            UTL_FILE.GET_LINE(f, linea);
            DBMS_OUTPUT.PUT_LINE(linea);
        EXCEPTION WHEN NO_DATA_FOUND THEN EXIT;
        END;
    END LOOP;
    UTL_FILE.FCLOSE(f);
END;
/
-- PASO 4. ADMIN: comprobar tablas, datos y objetos recuperados.
-- Comparar conteos con los guardados antes del respaldo.
SELECT TABLE_NAME FROM DBA_TABLES WHERE OWNER = 'GLOBAL_BRANDS_PROYECTO'
MINUS
SELECT TABLE_NAME FROM DBA_TABLES WHERE OWNER = 'GB_RECUPERACION';
SET SERVEROUTPUT ON
DECLARE
    n NUMBER;
BEGIN
    FOR t IN (SELECT TABLE_NAME FROM DBA_TABLES WHERE OWNER = 'GB_RECUPERACION' AND NESTED = 'NO' AND TEMPORARY = 'N' ORDER BY TABLE_NAME) LOOP
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM GB_RECUPERACION.' || DBMS_ASSERT.ENQUOTE_NAME(t.TABLE_NAME) INTO n;
        DBMS_OUTPUT.PUT_LINE(t.TABLE_NAME || ': ' || n);
    END LOOP;
END;
/
SELECT OBJECT_TYPE, STATUS, COUNT(*) TOTAL FROM DBA_OBJECTS WHERE OWNER = 'GB_RECUPERACION' GROUP BY OBJECT_TYPE, STATUS;
SELECT TABLE_NAME, CONSTRAINT_NAME, STATUS, VALIDATED FROM DBA_CONSTRAINTS WHERE OWNER = 'GB_RECUPERACION';
SELECT TABLE_NAME, INDEX_NAME, STATUS FROM DBA_INDEXES WHERE OWNER = 'GB_RECUPERACION';
-- Revisar referencias al esquema original, errores y seguridad antes de usar la copia.
-- Registrar duracion y resultado. No dar acceso a roles de produccion a la copia.

-- PASO 5 OPCIONAL (RIESGO ALTO). GLOBAL_BRANDS_PROYECTO:
-- SOLO si la tabla falta y tras analizar las FK y el respaldo.
-- NO ejecutar como parte de la prueba normal de recuperacion.
-- Cambiar FACTURA por el nombre de la tabla afectada; revisar dependencias FK.
-- Si existe pero tiene datos danados, conciliar desde la copia recuperada.
-- No sobrescribir ni truncar tablas existentes.
DECLARE
    h NUMBER;
    n NUMBER;
    tabla VARCHAR2(128) := 'FACTURA';
BEGIN
    SELECT COUNT(*) INTO n FROM USER_TABLES WHERE TABLE_NAME = tabla;
    IF n > 0 THEN RAISE_APPLICATION_ERROR(-20003, 'La tabla existe; no se sobrescribira'); END IF;
    h := DBMS_DATAPUMP.OPEN('IMPORT', 'TABLE', job_name => 'GB_IMP_TABLA_02');
    DBMS_DATAPUMP.ADD_FILE(h, 'gb_respaldo_02.dmp', 'DATA_PUMP_DIR');
    DBMS_DATAPUMP.ADD_FILE(h, 'gb_imp_tabla_02.log', 'DATA_PUMP_DIR', filetype => DBMS_DATAPUMP.KU$_FILE_TYPE_LOG_FILE);
    DBMS_DATAPUMP.METADATA_FILTER(h, 'SCHEMA_EXPR', '= ''GLOBAL_BRANDS_PROYECTO''');
    DBMS_DATAPUMP.METADATA_FILTER(h, 'NAME_EXPR', '= ' || DBMS_ASSERT.ENQUOTE_LITERAL(tabla));
    DBMS_DATAPUMP.START_JOB(h);
    DBMS_DATAPUMP.DETACH(h);
END;
/
SELECT JOB_NAME, STATE FROM USER_DATAPUMP_JOBS;
-- Revisar log gb_imp_tabla_02.log y datos/indices/restricciones recuperados.
-- Si se pierde la instancia: crear otra, traer dump externo, importar en esquema
-- vacio, reinstalar usuarios/roles/perfiles/auditoria y validar antes de operar.
