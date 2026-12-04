-- SC-503 | Grupo 3 | Global Brands Meypro | Parte 4
-- Proposito: revisar acceso, estado de objetos, volumen de datos y espacio.
-- Conexion: GLOBAL_BRANDS_PROYECTO. Ejecutar completo con F5.
-- Usar una hoja sin cambios pendientes. Detenerse si aparece un error.

SET ECHO ON
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 100
SET TIMING ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

-- 0. Comprobar la conexion y las tablas
PROMPT 0. Comprobar usuario y tablas del proyecto
DECLARE
  v_total_tablas NUMBER;
BEGIN
  -- Verificar el usuario conectado.
  IF USER <> 'GLOBAL_BRANDS_PROYECTO' THEN
    RAISE_APPLICATION_ERROR(-20001, 'Usar la conexion GLOBAL_BRANDS_PROYECTO.');
  END IF;
  -- Contar cuantas de las 15 tablas originales existen en este esquema.
  SELECT COUNT(*) INTO v_total_tablas FROM USER_TABLES
  WHERE TABLE_NAME IN (
    'CLIENTE', 'SUCURSAL', 'EMPLEADO', 'PAGO_SALARIO', 'RECLAMO',
    'CONTRATO', 'FACTURA', 'MARCA', 'PRODUCTO', 'ASIGNACION',
    'VISITA', 'DETALLE_VISITA', 'INCIDENCIA', 'DESPACHO', 'DETALLE_DESPACHO'
  );
  IF v_total_tablas <> 15 THEN
    RAISE_APPLICATION_ERROR(-20002, 'Revisar el esquema: faltan tablas del avance 1.');
  END IF;
END;
/

PROMPT === 1. Disponibilidad y conexion | Captura M1 ===

-- 1.1. Mostrar el usuario conectado
SHOW USER;

-- 1.2. Identificar la base y el momento de la revision
PROMPT 1.2. Datos de la conexion actual
SELECT SYSTIMESTAMP AS FECHA_REVISION,
       SYS_CONTEXT('USERENV','DB_NAME') AS BASE_DATOS,
       SYS_CONTEXT('USERENV','SERVICE_NAME') AS SERVICIO,
       SYS_CONTEXT('USERENV','SESSION_USER') AS USUARIO
FROM DUAL;

PROMPT === 2. Cantidades actuales | Captura M2 ===
-- 2.1. Contar registros por tabla y reunirlos en un solo resultado.
-- Clientes registrados.
SELECT 'CLIENTE' AS TABLA, COUNT(*) AS TOTAL FROM CLIENTE
UNION ALL
-- Sucursales de los clientes.
SELECT 'SUCURSAL' AS TABLA, COUNT(*) AS TOTAL FROM SUCURSAL
UNION ALL
-- Personal registrado.
SELECT 'EMPLEADO' AS TABLA, COUNT(*) AS TOTAL FROM EMPLEADO
UNION ALL
-- Pagos salariales.
SELECT 'PAGO_SALARIO' AS TABLA, COUNT(*) AS TOTAL FROM PAGO_SALARIO
UNION ALL
-- Reclamos registrados.
SELECT 'RECLAMO' AS TABLA, COUNT(*) AS TOTAL FROM RECLAMO
UNION ALL
-- Contratos de servicio.
SELECT 'CONTRATO' AS TABLA, COUNT(*) AS TOTAL FROM CONTRATO
UNION ALL
-- Facturas registradas.
SELECT 'FACTURA' AS TABLA, COUNT(*) AS TOTAL FROM FACTURA
UNION ALL
-- Marcas registradas.
SELECT 'MARCA' AS TABLA, COUNT(*) AS TOTAL FROM MARCA
UNION ALL
-- Productos del catalogo.
SELECT 'PRODUCTO' AS TABLA, COUNT(*) AS TOTAL FROM PRODUCTO
UNION ALL
-- Asignaciones de trabajo.
SELECT 'ASIGNACION' AS TABLA, COUNT(*) AS TOTAL FROM ASIGNACION
UNION ALL
-- Visitas registradas.
SELECT 'VISITA' AS TABLA, COUNT(*) AS TOTAL FROM VISITA
UNION ALL
-- Detalles de las visitas.
SELECT 'DETALLE_VISITA' AS TABLA, COUNT(*) AS TOTAL FROM DETALLE_VISITA
UNION ALL
-- Incidencias reportadas.
SELECT 'INCIDENCIA' AS TABLA, COUNT(*) AS TOTAL FROM INCIDENCIA
UNION ALL
-- Despachos registrados.
SELECT 'DESPACHO' AS TABLA, COUNT(*) AS TOTAL FROM DESPACHO
UNION ALL
-- Detalles de los despachos.
SELECT 'DETALLE_DESPACHO' AS TABLA, COUNT(*) AS TOTAL FROM DETALLE_DESPACHO
ORDER BY TABLA;

PROMPT === 3. Objetos invalidos e indices | Captura M3 ===

-- 3.1. Buscar objetos invalidos
PROMPT 3.1. Objetos que requieren revision
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS WHERE STATUS <> 'VALID'
ORDER BY OBJECT_TYPE, OBJECT_NAME;

-- 3.2. Revisar los indices de facturas, contratos y visitas
PROMPT 3.2. Estado de los indices
SELECT INDEX_NAME, TABLE_NAME, STATUS, UNIQUENESS
FROM USER_INDEXES WHERE TABLE_NAME IN ('FACTURA','CONTRATO','VISITA')
ORDER BY TABLE_NAME, INDEX_NAME;

-- 3.3. Ver las columnas de cada indice
PROMPT 3.3. Columnas incluidas en los indices
SELECT INDEX_NAME, COLUMN_NAME, COLUMN_POSITION
FROM USER_IND_COLUMNS WHERE TABLE_NAME IN ('FACTURA','CONTRATO','VISITA')
ORDER BY INDEX_NAME, COLUMN_POSITION;

PROMPT === 4. Estadisticas disponibles | Captura M4 ===

-- 4.1. Revisar las estadisticas de las tablas
SELECT TABLE_NAME, NUM_ROWS, BLOCKS, LAST_ANALYZED, STALE_STATS
FROM USER_TAB_STATISTICS
WHERE OBJECT_TYPE = 'TABLE'
  AND TABLE_NAME IN (
    'CLIENTE', 'SUCURSAL', 'EMPLEADO', 'PAGO_SALARIO', 'RECLAMO',
    'CONTRATO', 'FACTURA', 'MARCA', 'PRODUCTO', 'ASIGNACION',
    'VISITA', 'DETALLE_VISITA', 'INCIDENCIA', 'DESPACHO', 'DETALLE_DESPACHO'
  )
ORDER BY TABLE_NAME;

PROMPT === 5. Espacio asignado al esquema | Captura M5 ===

-- 5.1. Sumar el espacio asignado al esquema
PROMPT 5.1. Espacio asignado por tipo de segmento
SELECT TABLESPACE_NAME, SEGMENT_TYPE,
       ROUND(SUM(BYTES)/1024/1024,3) AS MB_ASIGNADOS
FROM USER_SEGMENTS
GROUP BY TABLESPACE_NAME, SEGMENT_TYPE
ORDER BY TABLESPACE_NAME, SEGMENT_TYPE;

-- 5.2. Identificar los diez segmentos mas grandes
PROMPT 5.2. Segmentos de mayor tamano
SELECT SEGMENT_NAME, SEGMENT_TYPE, ROUND(BYTES/1024/1024,3) AS MB_ASIGNADOS
FROM USER_SEGMENTS
ORDER BY BYTES DESC, SEGMENT_NAME
FETCH FIRST 10 ROWS ONLY;

PROMPT === 6. Cuota del esquema | Captura M6 ===

-- 6.1. Consultar el consumo y el limite de la cuota
SELECT TABLESPACE_NAME, ROUND(BYTES/1024/1024,3) AS MB_CARGADOS_A_CUOTA,
       CASE WHEN MAX_BYTES = -1 THEN 'SIN LIMITE'
            ELSE TO_CHAR(ROUND(MAX_BYTES/1024/1024,3)) END AS CUOTA_MB,
       CASE WHEN MAX_BYTES > 0 THEN ROUND(100*BYTES/MAX_BYTES,2)
            ELSE NULL END AS PORCENTAJE_CUOTA
FROM USER_TS_QUOTAS
ORDER BY TABLESPACE_NAME;
PROMPT === Fin del monitoreo. Continuar con 04_02_Optimizacion.sql ===
SET TIMING OFF
WHENEVER SQLERROR CONTINUE NONE
