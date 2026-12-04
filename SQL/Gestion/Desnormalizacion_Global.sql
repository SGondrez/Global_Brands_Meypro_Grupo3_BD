-- Conexion: GLOBAL_BRANDS_PROYECTO. Ejecutar por bloques. CREAR TABLA solo una vez.
-- 1. Consulta normalizada (tablas originales).
SELECT f.ID_FACTURA, f.ID_CONTRATO, f.SUBTOTAL, c.TARIFA_VISITA
FROM FACTURA f JOIN CONTRATO c ON f.ID_CONTRATO = c.ID_CONTRATO;

-- 2. Crear una copia desnormalizada, sin modificar las tablas originales.
CREATE TABLE GB_FACTURA_DESNORMALIZADA AS
SELECT f.ID_FACTURA, f.ID_CONTRATO, f.SUBTOTAL, c.TARIFA_VISITA
FROM FACTURA f JOIN CONTRATO c ON f.ID_CONTRATO = c.ID_CONTRATO;
ALTER TABLE GB_FACTURA_DESNORMALIZADA ADD CONSTRAINT PK_GB_FACTURA_DESN PRIMARY KEY (ID_FACTURA);

-- 3. Consultar sin JOIN.
SELECT * FROM GB_FACTURA_DESNORMALIZADA;

-- 4. Comparar tiempos (ejecutar este bloque con F5 si funciona ScriptRunner).
SET TIMING ON
SELECT f.ID_FACTURA, f.ID_CONTRATO, f.SUBTOTAL, c.TARIFA_VISITA
FROM FACTURA f JOIN CONTRATO c ON f.ID_CONTRATO = c.ID_CONTRATO;
SELECT ID_FACTURA, ID_CONTRATO, SUBTOTAL, TARIFA_VISITA FROM GB_FACTURA_DESNORMALIZADA;
SET TIMING OFF
-- Alternativa: Ctrl+Enter por consulta y comparar tiempos mostrados.

-- 5. Actualizar la copia cuando cambien facturas o contratos.
-- Solo ejecutar este bloque cuando se necesite refrescar el reporte.
BEGIN
    DELETE FROM GB_FACTURA_DESNORMALIZADA;
    INSERT INTO GB_FACTURA_DESNORMALIZADA (ID_FACTURA, ID_CONTRATO, SUBTOTAL, TARIFA_VISITA)
    SELECT f.ID_FACTURA, f.ID_CONTRATO, f.SUBTOTAL, c.TARIFA_VISITA
    FROM FACTURA f JOIN CONTRATO c ON f.ID_CONTRATO = c.ID_CONTRATO;
    COMMIT;
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
-- Tarifa actual del contrato: no representa necesariamente tarifa historica.
-- No afirmar mejora de rendimiento hasta medir varias veces.
