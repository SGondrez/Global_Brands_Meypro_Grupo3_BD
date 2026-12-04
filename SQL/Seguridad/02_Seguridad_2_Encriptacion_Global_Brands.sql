-- Punto 2. Seguridad de Global Brands Meypro, archivo 2 de 3: encriptacion.
-- Conexion: GLOBAL_BRANDS_PROYECTO, sin otros cambios pendientes.
-- Antes tiene que haberse corrido 02_Seguridad_1_Auditoria_Global_Brands.sql
-- con ADMIN, porque ahi se da el permiso sobre DBMS_CRYPTO.
-- Ejecutar completo con F5.
--
-- Que se cifra: la cedula, el telefono y el correo de EMPLEADO, que son los
-- datos personales del sistema.
-- Que no se cifra y por que:
--   Los salarios y los montos de PAGO_SALARIO son NUMBER, tienen CHECK
--   (SALARIO_BASE > 0, neto = bruto + extras - deducciones) y la verificacion
--   del punto 6 hace cuentas con ellos. Esos datos quedan cubiertos con la
--   FGA del archivo 1 y con la bitacora del paso 7, ademas de los permisos
--   que ya tiene cada rol.
--   En CLIENTE el correo tiene un CHECK que pide '@' y la cedula juridica de
--   una empresa es un dato publico; sus consultas quedan auditadas.

SHOW USER;

-- Paso 1. Revisar el permiso: tiene que salir EXECUTE sobre DBMS_CRYPTO.
-- Si no sale nada, falta correr el archivo 1 con ADMIN.
SELECT TABLE_NAME, PRIVILEGE
FROM USER_TAB_PRIVS
WHERE TABLE_NAME = 'DBMS_CRYPTO';

-- Paso 2. Funciones para cifrar y descifrar con AES de 128 bits.
-- La clave mide 16 caracteres porque AES128 usa una clave de 16 bytes.
-- El resultado se guarda en hexadecimal (RAWTOHEX) para que quepa en VARCHAR2.
-- Con la misma clave, un mismo texto siempre da el mismo cifrado. Por eso los
-- UNIQUE de CEDULA y CORREO siguen funcionando con los datos cifrados.
-- Estas funciones no se le dan a ningun rol.
CREATE OR REPLACE FUNCTION GB_ENCRIPTAR (p_texto VARCHAR2) RETURN VARCHAR2 IS
  l_clave RAW(16) := UTL_RAW.CAST_TO_RAW('GlobalBrands2026');
BEGIN
  IF p_texto IS NULL THEN
    RETURN NULL;
  END IF;
  RETURN RAWTOHEX(DBMS_CRYPTO.ENCRYPT(
           src => UTL_RAW.CAST_TO_RAW(p_texto),
           typ => DBMS_CRYPTO.ENCRYPT_AES128 + DBMS_CRYPTO.CHAIN_CBC + DBMS_CRYPTO.PAD_PKCS5,
           key => l_clave));
END;
/

CREATE OR REPLACE FUNCTION GB_DESENCRIPTAR (p_hex VARCHAR2) RETURN VARCHAR2 IS
  l_clave RAW(16) := UTL_RAW.CAST_TO_RAW('GlobalBrands2026');
BEGIN
  IF p_hex IS NULL THEN
    RETURN NULL;
  END IF;
  RETURN UTL_RAW.CAST_TO_VARCHAR2(DBMS_CRYPTO.DECRYPT(
           src => HEXTORAW(p_hex),
           typ => DBMS_CRYPTO.ENCRYPT_AES128 + DBMS_CRYPTO.CHAIN_CBC + DBMS_CRYPTO.PAD_PKCS5,
           key => l_clave));
END;
/

-- IMPORTANTE: SCRIPT DE INSTALACION INICIAL; NO volver a ejecutar completo.
-- Antes de ejecutarlo hacer un respaldo y comprobar que las filas estan en texto plano.
-- Si el esquema ya tiene datos cifrados, usar solo las consultas de revision.
-- Paso 3. Agrandar las columnas.
-- AES cifra en bloques de 16 bytes y el hexadecimal usa dos caracteres por
-- byte. Una cedula de 20 caracteres queda en 32 bytes (64 en hexadecimal),
-- un telefono de 15 en 16 bytes (32) y un correo de 100 en 112 bytes (224).
ALTER TABLE EMPLEADO MODIFY (
  CEDULA   VARCHAR2(64),
  TELEFONO VARCHAR2(32),
  CORREO   VARCHAR2(224)
);

-- Paso 4. Cifrar empleados cargados. El filtro por longitud es valido
-- unicamente para los datos de prueba originales del proyecto; no es un detector
-- universal de texto cifrado. NO ejecutar dos veces la carga completa.
UPDATE EMPLEADO
SET CEDULA   = GB_ENCRIPTAR(CEDULA),
    TELEFONO = GB_ENCRIPTAR(TELEFONO),
    CORREO   = GB_ENCRIPTAR(CORREO)
WHERE LENGTH(CEDULA) <= 20;
COMMIT;

-- Paso 5. Trigger para que los empleados nuevos y los cambios que haga
-- Recursos Humanos se guarden cifrados sin llamar la funcion a mano.
-- Como las columnas ahora son mas grandes, el trigger revisa el largo original
-- (20, 15 y 100) antes de cifrar.
CREATE OR REPLACE TRIGGER TRG_GB_ENCRIPTAR_EMPLEADO
BEFORE INSERT OR UPDATE OF CEDULA, TELEFONO, CORREO ON EMPLEADO
FOR EACH ROW
BEGIN
  -- Solo se cifra el valor que viene nuevo. Si el UPDATE no cambio la columna,
  -- :new trae el mismo dato ya cifrado de :old y se deja como esta.
  IF :old.CEDULA IS NULL OR :new.CEDULA <> :old.CEDULA THEN
    IF LENGTH(:new.CEDULA) > 20 THEN
      RAISE_APPLICATION_ERROR(-20021, 'La cedula admite 20 caracteres como maximo.');
    END IF;
    :new.CEDULA := GB_ENCRIPTAR(:new.CEDULA);
  END IF;

  IF :old.TELEFONO IS NULL OR :new.TELEFONO <> :old.TELEFONO THEN
    IF LENGTH(:new.TELEFONO) > 15 THEN
      RAISE_APPLICATION_ERROR(-20022, 'El telefono admite 15 caracteres como maximo.');
    END IF;
    :new.TELEFONO := GB_ENCRIPTAR(:new.TELEFONO);
  END IF;

  IF :old.CORREO IS NULL OR :new.CORREO <> :old.CORREO THEN
    IF LENGTH(:new.CORREO) > 100 THEN
      RAISE_APPLICATION_ERROR(-20023, 'El correo admite 100 caracteres como maximo.');
    END IF;
    :new.CORREO := GB_ENCRIPTAR(:new.CORREO);
  END IF;
END;
/

-- Paso 6. Vista con los datos legibles, solo para Recursos Humanos.
-- Los otros roles que consultan EMPLEADO (Servicio y Operaciones) ven la
-- cedula, el telefono y el correo cifrados. Recursos Humanos no necesita
-- permiso sobre GB_DESENCRIPTAR: la vista corre con los permisos de
-- GLOBAL_BRANDS_PROYECTO.
CREATE OR REPLACE VIEW V_EMPLEADO_RRHH AS
SELECT ID_EMPLEADO,
       GB_DESENCRIPTAR(CEDULA)   AS CEDULA,
       NOMBRE,
       APELLIDOS,
       AREA,
       PUESTO,
       GB_DESENCRIPTAR(TELEFONO) AS TELEFONO,
       GB_DESENCRIPTAR(CORREO)   AS CORREO,
       FECHA_INGRESO,
       SALARIO_BASE,
       ID_SUPERVISOR,
       ESTADO
FROM EMPLEADO;

GRANT SELECT ON V_EMPLEADO_RRHH TO ROL_GB_RRHH;

-- Paso 7. Bitacora de salarios.
-- Cada cambio de un salario queda con el monto anterior, el nuevo, el usuario
-- que lo hizo y la fecha. A esta tabla no se le da permiso a ningun rol: solo
-- la llenan los triggers.
CREATE TABLE BITACORA_SALARIOS (
  ID_BITACORA     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  TABLA           VARCHAR2(30)   NOT NULL,
  ID_REGISTRO     NUMBER(10)     NOT NULL,
  MONTO_ANTERIOR  NUMBER(12,2),
  MONTO_NUEVO     NUMBER(12,2),
  USUARIO         VARCHAR2(128)  NOT NULL,
  FECHA_CAMBIO    DATE           NOT NULL
);

-- Cambios del salario base de un empleado.
CREATE OR REPLACE TRIGGER TRG_BITACORA_SALARIO_BASE
AFTER UPDATE OF SALARIO_BASE ON EMPLEADO
FOR EACH ROW
BEGIN
  INSERT INTO BITACORA_SALARIOS (TABLA, ID_REGISTRO, MONTO_ANTERIOR, MONTO_NUEVO, USUARIO, FECHA_CAMBIO)
  VALUES ('EMPLEADO', :old.ID_EMPLEADO, :old.SALARIO_BASE, :new.SALARIO_BASE, USER, SYSDATE);
END;
/

-- Cambios en los montos de un pago de planilla. Se guarda el neto de antes y
-- el de despues, que es lo que al final recibe el empleado.
CREATE OR REPLACE TRIGGER TRG_BITACORA_PAGO_SALARIO
AFTER UPDATE OF SALARIO_BRUTO, MONTO_EXTRAS, DEDUCCIONES, SALARIO_NETO ON PAGO_SALARIO
FOR EACH ROW
BEGIN
  INSERT INTO BITACORA_SALARIOS (TABLA, ID_REGISTRO, MONTO_ANTERIOR, MONTO_NUEVO, USUARIO, FECHA_CAMBIO)
  VALUES ('PAGO_SALARIO', :old.ID_PAGO, :old.SALARIO_NETO, :new.SALARIO_NETO, USER, SYSDATE);
END;
/

-- Paso 8. Revision.
-- Los siete objetos nuevos tienen que salir VALID.
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN ('GB_ENCRIPTAR', 'GB_DESENCRIPTAR', 'TRG_GB_ENCRIPTAR_EMPLEADO',
                      'V_EMPLEADO_RRHH', 'BITACORA_SALARIOS',
                      'TRG_BITACORA_SALARIO_BASE', 'TRG_BITACORA_PAGO_SALARIO')
ORDER BY OBJECT_TYPE, OBJECT_NAME;

-- Empleados que quedaron sin cifrar: tiene que dar 0.
SELECT COUNT(*) AS SIN_CIFRAR
FROM EMPLEADO
WHERE LENGTH(CEDULA) <= 20 OR INSTR(CORREO, '@') > 0;

-- Asi queda guardado en la tabla (cifrado)...
SELECT ID_EMPLEADO, CEDULA, TELEFONO, CORREO
FROM EMPLEADO
WHERE ID_EMPLEADO <= 5
ORDER BY ID_EMPLEADO;

-- ...y asi lo ve Recursos Humanos por la vista (legible).
SELECT ID_EMPLEADO, CEDULA, TELEFONO, CORREO
FROM V_EMPLEADO_RRHH
WHERE ID_EMPLEADO <= 5
ORDER BY ID_EMPLEADO;

-- Permiso de la vista: solo ROL_GB_RRHH.
SELECT GRANTEE, TABLE_NAME, PRIVILEGE
FROM USER_TAB_PRIVS_MADE
WHERE TABLE_NAME = 'V_EMPLEADO_RRHH';

-- Paso 9. Prueba con un empleado ficticio (ID 999) que se borra al final.
-- 9.1 Se inserta con los datos legibles y el trigger los guarda cifrados.
INSERT INTO EMPLEADO (ID_EMPLEADO, CEDULA, NOMBRE, APELLIDOS, AREA, PUESTO, TELEFONO, CORREO,
                      FECHA_INGRESO, SALARIO_BASE, ID_SUPERVISOR, ESTADO)
VALUES (999, 'FICT-EMP-999', 'Prueba', 'Seguridad Cifrado', 'RECURSOS_HUMANOS', 'ASISTENTE',
        '0002-0999', 'empleado999@example.com', SYSDATE, 500000, 4, 'ACTIVO');

SELECT ID_EMPLEADO, CEDULA, TELEFONO, CORREO FROM EMPLEADO WHERE ID_EMPLEADO = 999;
SELECT ID_EMPLEADO, CEDULA, TELEFONO, CORREO FROM V_EMPLEADO_RRHH WHERE ID_EMPLEADO = 999;

-- 9.2 Un aumento de salario y una correccion en la planilla quedan en la bitacora.
UPDATE EMPLEADO SET SALARIO_BASE = 525000 WHERE ID_EMPLEADO = 999;

INSERT INTO PAGO_SALARIO (ID_PAGO, ID_EMPLEADO, PERIODO_INICIO, PERIODO_FIN, SALARIO_BRUTO,
                          MONTO_EXTRAS, DEDUCCIONES, SALARIO_NETO, ESTADO)
VALUES (999, 999, DATE '2026-11-01', DATE '2026-11-30', 525000, 0, 55000, 470000, 'PENDIENTE');

UPDATE PAGO_SALARIO SET DEDUCCIONES = 60000, SALARIO_NETO = 465000 WHERE ID_PAGO = 999;

SELECT * FROM BITACORA_SALARIOS ORDER BY ID_BITACORA;

-- 9.3 Se borra la prueba. En la bitacora quedan los dos cambios registrados.
-- Antes de borrar, capturar las consultas anteriores como evidencia.
DELETE FROM PAGO_SALARIO WHERE ID_PAGO = 999;
DELETE FROM EMPLEADO WHERE ID_EMPLEADO = 999;
COMMIT;

-- Al terminar, 06_Verificacion_Global_Brands.sql tiene que seguir dando 0 en
-- todas las consultas del paso 3. Despues correr el archivo 3 con ADMIN.
