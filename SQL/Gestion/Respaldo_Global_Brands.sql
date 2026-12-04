-- VERSION COMPATIBILIZADA XE/local: no depende de DBMS_CLOUD.
-- Requiere un DIRECTORY DATA_PUMP_DIR accesible y permisos READ, WRITE.
-- El dump vive en el SERVIDOR de la BD, no en la PC por ejecutar SQL Developer.
-- Nombres *_02 son para la primera ejecucion. Cambiarlos en nuevas ejecuciones.
-- respaldo logico con Data Pump.
-- PLAN: respaldo diario del esquema, retencion propuesta de 30 dias,
-- copia externa privada en Object Storage y prueba semanal de recuperacion.
--(validar con pruebas)
-- Responsable: administrador de BD. Registrar fecha, archivos y errores.
-- La frecuencia y copia externa se deben configurar aparte.
-- Ejecutar por bloques, NO todo el archivo de una vez.
-- Conexion: GLOBAL_BRANDS_PROYECTO.

SELECT USER, SYSDATE FROM DUAL;
SELECT JOB_NAME, STATE FROM USER_DATAPUMP_JOBS;

-- Verificar privilegios antes de continuar. Si faltan, ejecutar desde un ADMIN autorizado:
-- GRANT READ, WRITE ON DIRECTORY DATA_PUMP_DIR TO GLOBAL_BRANDS_PROYECTO;

-- Inventario de TODAS las tablas, incluida BITACORA_SALARIOS.
SELECT TABLE_NAME FROM USER_TABLES ORDER BY TABLE_NAME;
SET SERVEROUTPUT ON
DECLARE
    n NUMBER;
BEGIN
    FOR t IN (SELECT TABLE_NAME FROM USER_TABLES WHERE NESTED = 'NO' AND TEMPORARY = 'N' ORDER BY TABLE_NAME) LOOP
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || DBMS_ASSERT.ENQUOTE_NAME(t.TABLE_NAME) INTO n;
        DBMS_OUTPUT.PUT_LINE(t.TABLE_NAME || ': ' || n);
    END LOOP;
END;
/
-- Guardar conteos como evidencia; realizar en ventana sin cambios.

-- Ejecutar el bloque completo. Cambiar sufijo 02 en futuras copias.
-- DETACH evita esperar la finalizacion dentro de SQL Developer.
DECLARE
    h NUMBER;
BEGIN
    h := DBMS_DATAPUMP.OPEN('EXPORT', 'SCHEMA', job_name => 'GB_EXP_02');
    DBMS_DATAPUMP.ADD_FILE(h, 'gb_respaldo_02.dmp', 'DATA_PUMP_DIR');
    DBMS_DATAPUMP.ADD_FILE(h, 'gb_exp_02.log', 'DATA_PUMP_DIR',
        filetype => DBMS_DATAPUMP.KU$_FILE_TYPE_LOG_FILE);
    DBMS_DATAPUMP.METADATA_FILTER(h, 'SCHEMA_EXPR', '= ''GLOBAL_BRANDS_PROYECTO''');
    -- Para una demostracion academica: ejecutar en ventana sin escrituras.
    -- FLASHBACK_SCN se omite para no exigir permisos de DBMS_FLASHBACK.
    -- Con actividad concurrente se debe configurar respaldo consistente.
    DBMS_DATAPUMP.START_JOB(h);
    DBMS_DATAPUMP.DETACH(h);
END;
/

-- Ejecutar estas consultas por separado hasta que finalice el trabajo.
SELECT JOB_NAME, STATE FROM USER_DATAPUMP_JOBS;
-- Comprobar presencia de los archivos con UTL_FILE (READ sobre directorio).
SET SERVEROUTPUT ON
DECLARE
  existe BOOLEAN; tam NUMBER; blksize NUMBER;
BEGIN
  UTL_FILE.FGETATTR('DATA_PUMP_DIR', 'gb_respaldo_02.dmp', existe, tam, blksize);
  DBMS_OUTPUT.PUT_LINE('DUMP: ' || CASE WHEN existe THEN 'EXISTE (' || tam || ' bytes)' ELSE 'NO EXISTE' END);
  UTL_FILE.FGETATTR('DATA_PUMP_DIR', 'gb_exp_02.log', existe, tam, blksize);
  DBMS_OUTPUT.PUT_LINE('LOG: ' || CASE WHEN existe THEN 'EXISTE (' || tam || ' bytes)' ELSE 'NO EXISTE' END);
END;
/

-- Verificar el log: debe indicar finalizacion exitosa sin errores.
-- Si falta permiso DBMS_CLOUD, pedir a ADMIN que consulte el log.
SET SERVEROUTPUT ON
DECLARE
    f UTL_FILE.FILE_TYPE;
    linea VARCHAR2(32767);
BEGIN
    f := UTL_FILE.FOPEN('DATA_PUMP_DIR', 'gb_exp_02.log', 'R', 32767);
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
-- No continuar a recuperacion hasta verificar el log completo.
-- Guardar una copia externa privada del dump y del log; no subir a GitHub.

-- Incluye todas las tablas y objetos exportables del esquema.
-- Conservar aparte scripts de usuarios, roles, perfiles y auditoria.
-- Proteger el dump: contiene datos sensibles y codigo de cifrado.
-- Registrar fecha, archivo, resultado y copia externa; programacion pendiente.
