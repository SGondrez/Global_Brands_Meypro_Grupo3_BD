-- SC-503 | Grupo 3 | Global Brands Meypro | Parte 4
-- Proposito: comparar dos formas de consultar los mismos datos.
-- Conexion: GLOBAL_BRANDS_PROYECTO. Ejecutar completo con F5.
-- Usar una hoja sin cambios pendientes. Detenerse si aparece un error.

SET ECHO ON
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 100
SET TIMING ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

-- 0. Verificar la conexion y los datos necesarios
PROMPT 0. Verificar usuario, facturas y visitas
DECLARE
  v_facturas NUMBER;
  v_visitas NUMBER;
BEGIN
  -- Confirmar que se trabaja con el propietario del proyecto.
  IF USER <> 'GLOBAL_BRANDS_PROYECTO' THEN
    RAISE_APPLICATION_ERROR(-20001, 'Usar la conexion GLOBAL_BRANDS_PROYECTO.');
  END IF;
  -- Contar las facturas disponibles para la comparacion.
  SELECT COUNT(*) INTO v_facturas FROM FACTURA;
  -- Contar las visitas disponibles para la comparacion.
  SELECT COUNT(*) INTO v_visitas FROM VISITA;
  IF v_facturas = 0 OR v_visitas = 0 THEN
    RAISE_APPLICATION_ERROR(-20003, 'Revisar la carga de FACTURA y VISITA antes de comparar.');
  END IF;
END;
/

PROMPT === Facturas: comprobacion del subtotal de facturas ===

-- 1.1. Ejecutar la consulta antes de facturacion
PROMPT === Facturas antes: resultado y plan | Captura O_FACTURAS_ANTES ===
-- INICIO CONSULTA FACTURAS_ANTES: seleccionar este bloque para medir tiempos.
SELECT COUNT(*) AS ERRORES
FROM FACTURA f
JOIN CONTRATO c ON c.ID_CONTRATO = f.ID_CONTRATO
WHERE f.SUBTOTAL <> c.TARIFA_VISITA *
      (SELECT COUNT(*) FROM VISITA v WHERE v.ID_FACTURA = f.ID_FACTURA);
-- FIN CONSULTA FACTURAS_ANTES.

-- 1.2. Generar el plan de FACTURAS_ANTES
PROMPT 1.2. Generar plan FACTURAS_ANTES
EXPLAIN PLAN SET STATEMENT_ID = 'GB4_FACTURAS_ANTES' FOR
SELECT COUNT(*) AS ERRORES
FROM FACTURA f
JOIN CONTRATO c ON c.ID_CONTRATO = f.ID_CONTRATO
WHERE f.SUBTOTAL <> c.TARIFA_VISITA *
      (SELECT COUNT(*) FROM VISITA v WHERE v.ID_FACTURA = f.ID_FACTURA);

-- 1.3. Mostrar el plan de FACTURAS_ANTES
PROMPT 1.3. Mostrar plan FACTURAS_ANTES
SELECT PLAN_TABLE_OUTPUT
FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE','GB4_FACTURAS_ANTES','TYPICAL'));

-- 1.4. Ejecutar la consulta despues de facturacion
PROMPT === Facturas despues: resultado y plan | Captura O_FACTURAS_DESPUES ===
-- INICIO CONSULTA FACTURAS_DESPUES: seleccionar este bloque para medir tiempos.
WITH VISITAS_POR_FACTURA AS (
  -- Contar las visitas vinculadas a cada factura.
  SELECT ID_FACTURA, COUNT(*) AS CANTIDAD_VISITAS
  FROM VISITA
  WHERE ID_FACTURA IS NOT NULL
  GROUP BY ID_FACTURA
)
-- Contar las facturas con diferencias, incluyendo las que no tienen visitas.
SELECT COUNT(*) AS ERRORES
FROM FACTURA f
JOIN CONTRATO c ON c.ID_CONTRATO = f.ID_CONTRATO
LEFT JOIN VISITAS_POR_FACTURA v ON v.ID_FACTURA = f.ID_FACTURA
WHERE f.SUBTOTAL <> c.TARIFA_VISITA * NVL(v.CANTIDAD_VISITAS, 0);
-- FIN CONSULTA FACTURAS_DESPUES.

-- 1.5. Generar el plan de FACTURAS_DESPUES
PROMPT 1.5. Generar plan FACTURAS_DESPUES
EXPLAIN PLAN SET STATEMENT_ID = 'GB4_FACTURAS_DESPUES' FOR
WITH VISITAS_POR_FACTURA AS (
  -- Contar las visitas vinculadas a cada factura.
  SELECT ID_FACTURA, COUNT(*) AS CANTIDAD_VISITAS
  FROM VISITA
  WHERE ID_FACTURA IS NOT NULL
  GROUP BY ID_FACTURA
)
-- Contar las facturas con diferencias, incluyendo las que no tienen visitas.
SELECT COUNT(*) AS ERRORES
FROM FACTURA f
JOIN CONTRATO c ON c.ID_CONTRATO = f.ID_CONTRATO
LEFT JOIN VISITAS_POR_FACTURA v ON v.ID_FACTURA = f.ID_FACTURA
WHERE f.SUBTOTAL <> c.TARIFA_VISITA * NVL(v.CANTIDAD_VISITAS, 0);

-- 1.6. Mostrar el plan de FACTURAS_DESPUES
PROMPT 1.6. Mostrar plan FACTURAS_DESPUES
SELECT PLAN_TABLE_OUTPUT
FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE','GB4_FACTURAS_DESPUES','TYPICAL'));

-- 1.7. Comprobar que ambas versiones detecten las mismas facturas
PROMPT === Equivalencia de facturas | Captura O_FACTURAS_CONTROL ===
WITH VISITAS_POR_FACTURA AS (
  -- Contar las visitas vinculadas a cada factura.
  SELECT ID_FACTURA, COUNT(*) AS CANTIDAD_VISITAS
  FROM VISITA
  WHERE ID_FACTURA IS NOT NULL
  GROUP BY ID_FACTURA
),
ANTES AS (
  -- Identificar las facturas detectadas por la consulta original.
  SELECT f.ID_FACTURA
  FROM FACTURA f
  JOIN CONTRATO c ON c.ID_CONTRATO = f.ID_CONTRATO
  WHERE f.SUBTOTAL <> c.TARIFA_VISITA *
        (SELECT COUNT(*) FROM VISITA v WHERE v.ID_FACTURA = f.ID_FACTURA)
),
DESPUES AS (
  -- Identificar las facturas detectadas por la alternativa.
  SELECT f.ID_FACTURA
  FROM FACTURA f
  JOIN CONTRATO c ON c.ID_CONTRATO = f.ID_CONTRATO
  LEFT JOIN VISITAS_POR_FACTURA v ON v.ID_FACTURA = f.ID_FACTURA
  WHERE f.SUBTOTAL <> c.TARIFA_VISITA * NVL(v.CANTIDAD_VISITAS, 0)
)
-- Resumir conteos y diferencias entre los conjuntos de identificadores.
SELECT (SELECT COUNT(*) FROM ANTES) AS ERRORES_ANTES,
       (SELECT COUNT(*) FROM DESPUES) AS ERRORES_DESPUES,
       (SELECT COUNT(*) FROM
         (SELECT ID_FACTURA FROM ANTES MINUS SELECT ID_FACTURA FROM DESPUES)) AS SOLO_ANTES,
       (SELECT COUNT(*) FROM
         (SELECT ID_FACTURA FROM DESPUES MINUS SELECT ID_FACTURA FROM ANTES)) AS SOLO_DESPUES
FROM DUAL;

PROMPT === Visitas: seguimiento de visitas de una sucursal ===

-- Variante compatible con SQL Developer: sin variables de enlace (:).
-- Elige en cada consulta la primera visita por fecha e ID como parametro comun.
-- Ejecutar de principio a fin con F5. No requiere Enter Binds.

-- 2.1. Mostrar los parametros de la visita usada como referencia
PROMPT === Parametros de la consulta de visitas | Captura O_VISITAS_PARAMETROS ===
SELECT ID_SUCURSAL AS GB_SUCURSAL,
       TO_CHAR(FECHA_VISITA, 'YYYY-MM-DD') AS GB_FECHA_V
FROM VISITA
ORDER BY FECHA_VISITA, ID_VISITA
FETCH FIRST 1 ROW ONLY;

-- 2.3. Ejecutar la consulta antes de visitas
PROMPT === Visitas antes: resultado y plan | Captura O_VISITAS_ANTES ===
-- INICIO CONSULTA VISITAS_ANTES: seleccionar desde WITH hasta SELECT para medir.
WITH PARAMETROS AS (
  SELECT ID_SUCURSAL AS P_SUCURSAL, TRUNC(FECHA_VISITA) AS P_DIA
  FROM (
    SELECT ID_SUCURSAL, FECHA_VISITA
    FROM VISITA
    ORDER BY FECHA_VISITA, ID_VISITA
  )
  WHERE ROWNUM = 1
)
SELECT v.ID_VISITA, v.FECHA_VISITA, v.ID_SUCURSAL, v.ESTADO
FROM VISITA v CROSS JOIN PARAMETROS p
WHERE v.ID_SUCURSAL = p.P_SUCURSAL
  AND TRUNC(v.FECHA_VISITA) = p.P_DIA
ORDER BY v.ID_VISITA;
-- FIN CONSULTA VISITAS_ANTES.

-- 2.4. Generar el plan de VISITAS_ANTES
PROMPT 2.4. Generar plan VISITAS_ANTES
EXPLAIN PLAN SET STATEMENT_ID = 'GB4_VISITAS_ANTES' FOR
WITH PARAMETROS AS (
  SELECT ID_SUCURSAL AS P_SUCURSAL, TRUNC(FECHA_VISITA) AS P_DIA
  FROM (
    SELECT ID_SUCURSAL, FECHA_VISITA
    FROM VISITA
    ORDER BY FECHA_VISITA, ID_VISITA
  )
  WHERE ROWNUM = 1
)
SELECT v.ID_VISITA, v.FECHA_VISITA, v.ID_SUCURSAL, v.ESTADO
FROM VISITA v CROSS JOIN PARAMETROS p
WHERE v.ID_SUCURSAL = p.P_SUCURSAL
  AND TRUNC(v.FECHA_VISITA) = p.P_DIA
ORDER BY v.ID_VISITA;

-- 2.5. Mostrar el plan de VISITAS_ANTES
PROMPT 2.5. Mostrar plan VISITAS_ANTES
SELECT PLAN_TABLE_OUTPUT
FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE','GB4_VISITAS_ANTES','TYPICAL'));

-- 2.6. Ejecutar la consulta despues de visitas
PROMPT === Visitas despues: resultado y plan | Captura O_VISITAS_DESPUES ===
-- INICIO CONSULTA VISITAS_DESPUES: seleccionar desde WITH hasta SELECT para medir.
WITH PARAMETROS AS (
  SELECT ID_SUCURSAL AS P_SUCURSAL, TRUNC(FECHA_VISITA) AS P_DIA
  FROM (
    SELECT ID_SUCURSAL, FECHA_VISITA
    FROM VISITA
    ORDER BY FECHA_VISITA, ID_VISITA
  )
  WHERE ROWNUM = 1
)
SELECT v.ID_VISITA, v.FECHA_VISITA, v.ID_SUCURSAL, v.ESTADO
FROM VISITA v CROSS JOIN PARAMETROS p
WHERE v.ID_SUCURSAL = p.P_SUCURSAL
  AND v.FECHA_VISITA >= p.P_DIA
  AND v.FECHA_VISITA < p.P_DIA + 1
ORDER BY v.ID_VISITA;
-- FIN CONSULTA VISITAS_DESPUES.

-- 2.7. Generar el plan de VISITAS_DESPUES
PROMPT 2.7. Generar plan VISITAS_DESPUES
EXPLAIN PLAN SET STATEMENT_ID = 'GB4_VISITAS_DESPUES' FOR
WITH PARAMETROS AS (
  SELECT ID_SUCURSAL AS P_SUCURSAL, TRUNC(FECHA_VISITA) AS P_DIA
  FROM (
    SELECT ID_SUCURSAL, FECHA_VISITA
    FROM VISITA
    ORDER BY FECHA_VISITA, ID_VISITA
  )
  WHERE ROWNUM = 1
)
SELECT v.ID_VISITA, v.FECHA_VISITA, v.ID_SUCURSAL, v.ESTADO
FROM VISITA v CROSS JOIN PARAMETROS p
WHERE v.ID_SUCURSAL = p.P_SUCURSAL
  AND v.FECHA_VISITA >= p.P_DIA
  AND v.FECHA_VISITA < p.P_DIA + 1
ORDER BY v.ID_VISITA;

-- 2.8. Mostrar el plan de VISITAS_DESPUES
PROMPT 2.8. Mostrar plan VISITAS_DESPUES
SELECT PLAN_TABLE_OUTPUT
FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE','GB4_VISITAS_DESPUES','TYPICAL'));

-- 2.9. Comprobar que ambas versiones devuelvan las mismas visitas
PROMPT === Equivalencia de visitas | Captura O_VISITAS_CONTROL ===
WITH PARAMETROS AS (
  SELECT ID_SUCURSAL AS P_SUCURSAL, TRUNC(FECHA_VISITA) AS P_DIA
  FROM (
    SELECT ID_SUCURSAL, FECHA_VISITA
    FROM VISITA
    ORDER BY FECHA_VISITA, ID_VISITA
  )
  WHERE ROWNUM = 1
)
, ANTES AS (
  SELECT v.ID_VISITA FROM VISITA v CROSS JOIN PARAMETROS p
  WHERE v.ID_SUCURSAL = p.P_SUCURSAL
    AND TRUNC(v.FECHA_VISITA) = p.P_DIA
), DESPUES AS (
  SELECT v.ID_VISITA FROM VISITA v CROSS JOIN PARAMETROS p
  WHERE v.ID_SUCURSAL = p.P_SUCURSAL
    AND v.FECHA_VISITA >= p.P_DIA
    AND v.FECHA_VISITA < p.P_DIA + 1
)
SELECT (SELECT COUNT(*) FROM ANTES) AS FILAS_ANTES,
       (SELECT COUNT(*) FROM DESPUES) AS FILAS_DESPUES,
       (SELECT COUNT(*) FROM
         (SELECT ID_VISITA FROM ANTES MINUS SELECT ID_VISITA FROM DESPUES)) AS SOLO_ANTES,
       (SELECT COUNT(*) FROM
         (SELECT ID_VISITA FROM DESPUES MINUS SELECT ID_VISITA FROM ANTES)) AS SOLO_DESPUES
FROM DUAL;

-- 3. Comparar los tiempos de las consultas
PROMPT === Fin de planes y controles. Continuar con las mediciones de tiempo ===
-- Para medir, repetir solo los bloques INICIO CONSULTA / FIN CONSULTA con F5.
-- Por caso: una ejecucion inicial y luego cinco alternadas por variante.
-- En VISITAS_ANTES y VISITAS_DESPUES incluir el WITH PARAMETROS al seleccionar.
-- Nota: ambos planes incluyen el costo de localizar una visita de referencia.
-- Comparar medianas, sin afirmar mejor rendimiento si no hay evidencia.
-- Mantener la misma sesion y los mismos datos durante las mediciones.
WHENEVER SQLERROR CONTINUE NONE
