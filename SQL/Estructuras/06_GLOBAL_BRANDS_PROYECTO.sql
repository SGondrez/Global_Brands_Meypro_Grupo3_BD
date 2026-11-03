-- Conexion: GLOBAL_BRANDS_PROYECTO


-- CLIENTE (Servicio al Cliente): supermercados que contratan el servicio
CREATE TABLE CLIENTE (
  ID_CLIENTE        NUMBER(8)      PRIMARY KEY,
  CEDULA_JURIDICA   VARCHAR2(20)   NOT NULL UNIQUE,
  NOMBRE_COMERCIAL  VARCHAR2(100)  NOT NULL,
  RAZON_SOCIAL      VARCHAR2(150),
  TELEFONO          VARCHAR2(15),
  CORREO            VARCHAR2(100)  CHECK (CORREO LIKE '%@%.%'),
  ESTADO            VARCHAR2(10)   DEFAULT 'ACTIVO' NOT NULL
                                   CHECK (ESTADO IN ('ACTIVO', 'INACTIVO')),
  FECHA_REGISTRO    DATE           DEFAULT SYSDATE NOT NULL
);

-- SUCURSAL (Servicio al Cliente): locales de cada supermercado
-- Un cliente tiene una o varias sucursales
CREATE TABLE SUCURSAL (
  ID_SUCURSAL  NUMBER(8)      PRIMARY KEY,
  ID_CLIENTE   NUMBER(8)      NOT NULL REFERENCES CLIENTE (ID_CLIENTE),
  NOMBRE       VARCHAR2(100)  NOT NULL,
  PROVINCIA    VARCHAR2(12)   NOT NULL
                              CHECK (PROVINCIA IN ('SAN JOSE', 'ALAJUELA', 'CARTAGO', 'HEREDIA',
                                                   'GUANACASTE', 'PUNTARENAS', 'LIMON')),
  CANTON       VARCHAR2(40)   NOT NULL,
  DIRECCION    VARCHAR2(250),
  TELEFONO     VARCHAR2(15),
  ESTADO       VARCHAR2(10)   DEFAULT 'ACTIVA' NOT NULL
                              CHECK (ESTADO IN ('ACTIVA', 'INACTIVA')),
  -- un mismo supermercado no repite el nombre de una sucursal
  UNIQUE (ID_CLIENTE, NOMBRE)
);

-- EMPLEADO (Recursos Humanos): personal de todas las areas
-- ID_SUPERVISOR apunta a la misma tabla: un supervisor tiene a cargo a
-- varios empleados y cada empleado tiene a lo sumo un supervisor
CREATE TABLE EMPLEADO (
  ID_EMPLEADO    NUMBER(8)      PRIMARY KEY,
  CEDULA         VARCHAR2(20)   NOT NULL UNIQUE,
  NOMBRE         VARCHAR2(60)   NOT NULL,
  APELLIDOS      VARCHAR2(80)   NOT NULL,
  AREA           VARCHAR2(20)   NOT NULL
                                CHECK (AREA IN ('GERENCIA', 'ADMINISTRACION', 'CONTABILIDAD',
                                                'RECURSOS_HUMANOS', 'SERVICIO_CLIENTE',
                                                'OPERACIONES', 'ALMACEN')),
  PUESTO         VARCHAR2(15)   NOT NULL
                                CHECK (PUESTO IN ('GERENTE', 'JEFATURA', 'ASISTENTE', 'SUPERVISOR',
                                                  'MERCADERISTA', 'BODEGUERO', 'CHOFER')),
  TELEFONO       VARCHAR2(15),
  CORREO         VARCHAR2(100)  UNIQUE,
  FECHA_INGRESO  DATE           NOT NULL,
  SALARIO_BASE   NUMBER(12,2)   NOT NULL CHECK (SALARIO_BASE > 0),
  ID_SUPERVISOR  NUMBER(8)      REFERENCES EMPLEADO (ID_EMPLEADO),
  ESTADO         VARCHAR2(10)   DEFAULT 'ACTIVO' NOT NULL
                                CHECK (ESTADO IN ('ACTIVO', 'INACTIVO'))
);

-- PAGO_SALARIO (Recursos Humanos): planilla, un pago por empleado y periodo
CREATE TABLE PAGO_SALARIO (
  ID_PAGO         NUMBER(10)    PRIMARY KEY,
  ID_EMPLEADO     NUMBER(8)     NOT NULL REFERENCES EMPLEADO (ID_EMPLEADO),
  PERIODO_INICIO  DATE          NOT NULL,
  PERIODO_FIN     DATE          NOT NULL,
  SALARIO_BRUTO   NUMBER(12,2)  NOT NULL CHECK (SALARIO_BRUTO >= 0),
  MONTO_EXTRAS    NUMBER(12,2)  DEFAULT 0 NOT NULL CHECK (MONTO_EXTRAS >= 0),
  DEDUCCIONES     NUMBER(12,2)  DEFAULT 0 NOT NULL CHECK (DEDUCCIONES >= 0),
  SALARIO_NETO    NUMBER(12,2)  NOT NULL CHECK (SALARIO_NETO >= 0),
  FECHA_PAGO      DATE,
  ESTADO          VARCHAR2(10)  DEFAULT 'PENDIENTE' NOT NULL
                                CHECK (ESTADO IN ('PENDIENTE', 'PAGADO', 'ANULADO')),
  -- a un empleado no se le paga dos veces el mismo periodo
  UNIQUE (ID_EMPLEADO, PERIODO_INICIO),
  CHECK (PERIODO_FIN >= PERIODO_INICIO),
  -- neto = bruto + extras - deducciones
  CHECK (SALARIO_NETO = SALARIO_BRUTO + MONTO_EXTRAS - DEDUCCIONES),
  -- si ya se pago, tiene que tener fecha de pago
  CHECK (ESTADO IN ('PENDIENTE', 'ANULADO') OR FECHA_PAGO IS NOT NULL)
);

-- RECLAMO (Servicio al Cliente): quejas y solicitudes de los supermercados
-- La sucursal y el empleado que lo atiende son opcionales
CREATE TABLE RECLAMO (
  ID_RECLAMO     NUMBER(10)     PRIMARY KEY,
  ID_CLIENTE     NUMBER(8)      NOT NULL REFERENCES CLIENTE (ID_CLIENTE),
  ID_SUCURSAL    NUMBER(8)      REFERENCES SUCURSAL (ID_SUCURSAL),
  ID_EMPLEADO    NUMBER(8)      REFERENCES EMPLEADO (ID_EMPLEADO),
  TIPO           VARCHAR2(20)   NOT NULL
                                CHECK (TIPO IN ('VISITA_NO_REALIZADA', 'MAL_ACOMODO',
                                                'ENTREGA_INCOMPLETA', 'FACTURACION',
                                                'TRATO_PERSONAL', 'OTRO')),
  DESCRIPCION    VARCHAR2(400)  NOT NULL,
  FECHA_RECLAMO  DATE           DEFAULT SYSDATE NOT NULL,
  ESTADO         VARCHAR2(12)   DEFAULT 'ABIERTO' NOT NULL
                                CHECK (ESTADO IN ('ABIERTO', 'EN_PROCESO', 'CERRADO')),
  RESPUESTA      VARCHAR2(400),
  FECHA_CIERRE   DATE,
  -- la fecha de cierre va solo cuando el reclamo esta CERRADO
  CHECK ((ESTADO = 'CERRADO' AND FECHA_CIERRE IS NOT NULL AND FECHA_CIERRE >= FECHA_RECLAMO)
      OR (ESTADO IN ('ABIERTO', 'EN_PROCESO') AND FECHA_CIERRE IS NULL))
);

-- CONTRATO (Administracion y Contabilidad): acuerdos de servicio con cada cliente
CREATE TABLE CONTRATO (
  ID_CONTRATO     NUMBER(8)     PRIMARY KEY,
  ID_CLIENTE      NUMBER(8)     NOT NULL REFERENCES CLIENTE (ID_CLIENTE),
  CODIGO          VARCHAR2(20)  NOT NULL UNIQUE,
  FECHA_INICIO    DATE          NOT NULL,
  FECHA_FIN       DATE,
  VISITAS_SEMANA  NUMBER(2)     NOT NULL CHECK (VISITAS_SEMANA >= 1 AND VISITAS_SEMANA <= 14),
  TARIFA_VISITA   NUMBER(12,2)  NOT NULL CHECK (TARIFA_VISITA > 0),
  ESTADO          VARCHAR2(12)  DEFAULT 'VIGENTE' NOT NULL
                                CHECK (ESTADO IN ('VIGENTE', 'SUSPENDIDO', 'FINALIZADO')),
  -- FECHA_FIN queda vacia si el contrato es por tiempo indefinido
  CHECK (FECHA_FIN IS NULL OR FECHA_FIN > FECHA_INICIO)
);

-- FACTURA (Administracion y Contabilidad): cobro de las visitas de un periodo
CREATE TABLE FACTURA (
  ID_FACTURA      NUMBER(8)     PRIMARY KEY,
  ID_CONTRATO     NUMBER(8)     NOT NULL REFERENCES CONTRATO (ID_CONTRATO),
  NUMERO          VARCHAR2(20)  NOT NULL UNIQUE,
  FECHA_EMISION   DATE          NOT NULL,
  PERIODO_INICIO  DATE          NOT NULL,
  PERIODO_FIN     DATE          NOT NULL,
  SUBTOTAL        NUMBER(12,2)  NOT NULL CHECK (SUBTOTAL >= 0),
  IMPUESTO        NUMBER(12,2)  NOT NULL CHECK (IMPUESTO >= 0),
  TOTAL           NUMBER(12,2)  NOT NULL,
  ESTADO          VARCHAR2(10)  DEFAULT 'PENDIENTE' NOT NULL
                                CHECK (ESTADO IN ('PENDIENTE', 'PAGADA', 'ANULADA')),
  CHECK (PERIODO_FIN >= PERIODO_INICIO),
  -- total = subtotal + impuesto
  CHECK (TOTAL = SUBTOTAL + IMPUESTO)
);

-- MARCA (Almacen y distribucion): marcas de los productos
CREATE TABLE MARCA (
  ID_MARCA     NUMBER(6)      PRIMARY KEY,
  NOMBRE       VARCHAR2(80)   NOT NULL UNIQUE,
  FABRICANTE   VARCHAR2(100),
  PAIS_ORIGEN  VARCHAR2(40)
);

-- PRODUCTO (Almacen y distribucion): lo que se guarda en el almacen y se
-- acomoda en gondola. Una marca agrupa varios productos
CREATE TABLE PRODUCTO (
  ID_PRODUCTO    NUMBER(8)      PRIMARY KEY,
  CODIGO_BARRAS  VARCHAR2(14)   NOT NULL UNIQUE,
  NOMBRE         VARCHAR2(120)  NOT NULL,
  PRESENTACION   VARCHAR2(40),
  CATEGORIA      VARCHAR2(20)   NOT NULL
                                CHECK (CATEGORIA IN ('ABARROTES', 'LACTEOS', 'BEBIDAS', 'SNACKS',
                                                     'LIMPIEZA', 'CUIDADO_PERSONAL', 'CONGELADOS',
                                                     'EMBUTIDOS', 'PANADERIA', 'MASCOTAS',
                                                     'LICORES', 'BEBES')),
  ID_MARCA       NUMBER(6)      NOT NULL REFERENCES MARCA (ID_MARCA),
  EXISTENCIA     NUMBER(8)      DEFAULT 0 NOT NULL CHECK (EXISTENCIA >= 0),
  STOCK_MINIMO   NUMBER(8)      DEFAULT 0 NOT NULL CHECK (STOCK_MINIMO >= 0),
  ESTADO         VARCHAR2(14)   DEFAULT 'ACTIVO' NOT NULL
                                CHECK (ESTADO IN ('ACTIVO', 'DESCONTINUADO'))
);

-- ASIGNACION (Operaciones y logistica): programacion de rutas, que
-- mercaderista atiende que sucursal, que dia y a que hora
-- DIA_SEMANA: 1 es lunes y 7 es domingo
-- HORA_INICIO: hora de llegada en formato HH:MI de 24 horas, por ejemplo '08:30'
CREATE TABLE ASIGNACION (
  ID_ASIGNACION  NUMBER(8)    PRIMARY KEY,
  ID_EMPLEADO    NUMBER(8)    NOT NULL REFERENCES EMPLEADO (ID_EMPLEADO),
  ID_SUCURSAL    NUMBER(8)    NOT NULL REFERENCES SUCURSAL (ID_SUCURSAL),
  DIA_SEMANA     NUMBER(1)    NOT NULL CHECK (DIA_SEMANA IN (1, 2, 3, 4, 5, 6, 7)),
  HORA_INICIO    VARCHAR2(5)  NOT NULL,
  FECHA_DESDE    DATE         NOT NULL,
  FECHA_HASTA    DATE,
  -- el mismo mercaderista no se programa dos veces en la misma sucursal y dia
  UNIQUE (ID_EMPLEADO, ID_SUCURSAL, DIA_SEMANA, FECHA_DESDE),
  -- FECHA_HASTA queda vacia mientras la asignacion siga vigente
  CHECK (FECHA_HASTA IS NULL OR FECHA_HASTA >= FECHA_DESDE)
);

-- VISITA (Operaciones y logistica): cada visita de un mercaderista a una sucursal
-- FECHA_VISITA se guarda sin hora; las horas van en HORA_ENTRADA y HORA_SALIDA
-- ID_FACTURA queda vacia mientras la visita no se haya cobrado
CREATE TABLE VISITA (
  ID_VISITA      NUMBER(10)     PRIMARY KEY,
  ID_EMPLEADO    NUMBER(8)      NOT NULL REFERENCES EMPLEADO (ID_EMPLEADO),
  ID_SUCURSAL    NUMBER(8)      NOT NULL REFERENCES SUCURSAL (ID_SUCURSAL),
  FECHA_VISITA   DATE           NOT NULL,
  HORA_ENTRADA   DATE,
  HORA_SALIDA    DATE,
  ESTADO         VARCHAR2(12)   DEFAULT 'PROGRAMADA' NOT NULL
                                CHECK (ESTADO IN ('PROGRAMADA', 'REALIZADA', 'NO_REALIZADA',
                                                  'CANCELADA')),
  OBSERVACIONES  VARCHAR2(400),
  ID_FACTURA     NUMBER(8)      REFERENCES FACTURA (ID_FACTURA),
  -- no se registra dos veces la misma visita (mercaderista, sucursal y dia)
  UNIQUE (ID_EMPLEADO, ID_SUCURSAL, FECHA_VISITA),
  -- la salida es despues de la entrada
  CHECK (HORA_SALIDA IS NULL OR (HORA_ENTRADA IS NOT NULL AND HORA_SALIDA > HORA_ENTRADA)),
  -- una visita REALIZADA tiene hora de entrada y de salida
  CHECK (ESTADO IN ('PROGRAMADA', 'NO_REALIZADA', 'CANCELADA')
      OR (HORA_ENTRADA IS NOT NULL AND HORA_SALIDA IS NOT NULL)),
  -- solo se cobra una visita REALIZADA
  CHECK (ID_FACTURA IS NULL OR ESTADO = 'REALIZADA')
);

-- DETALLE_VISITA (Operaciones y logistica): lo que se hizo con cada producto
-- en una visita. La llave primaria es la pareja visita + producto
-- AGOTADO: 'S' = no habia producto para reponer, 'N' = habia producto
CREATE TABLE DETALLE_VISITA (
  ID_VISITA            NUMBER(10)    REFERENCES VISITA (ID_VISITA),
  ID_PRODUCTO          NUMBER(8)     REFERENCES PRODUCTO (ID_PRODUCTO),
  UNIDADES_ACOMODADAS  NUMBER(6)     NOT NULL CHECK (UNIDADES_ACOMODADAS >= 0),
  UNIDADES_RETIRADAS   NUMBER(6)     DEFAULT 0 NOT NULL CHECK (UNIDADES_RETIRADAS >= 0),
  AGOTADO              VARCHAR2(1)   DEFAULT 'N' NOT NULL CHECK (AGOTADO IN ('S', 'N')),
  PRECIO_GONDOLA       NUMBER(10,2)  CHECK (PRECIO_GONDOLA > 0),
  PRIMARY KEY (ID_VISITA, ID_PRODUCTO)
);

-- INCIDENCIA (Operaciones y logistica): problemas que reporta el mercaderista
-- en una visita. El producto es opcional (por ejemplo, falta de espacio)
CREATE TABLE INCIDENCIA (
  ID_INCIDENCIA  NUMBER(10)     PRIMARY KEY,
  ID_VISITA      NUMBER(10)     NOT NULL REFERENCES VISITA (ID_VISITA),
  ID_PRODUCTO    NUMBER(8)      REFERENCES PRODUCTO (ID_PRODUCTO),
  TIPO           VARCHAR2(20)   NOT NULL
                                CHECK (TIPO IN ('PRODUCTO_VENCIDO', 'PRODUCTO_DANADO', 'FALTANTE',
                                                'PRECIO_INCORRECTO', 'FALTA_ESPACIO', 'OTRO')),
  DESCRIPCION    VARCHAR2(400)  NOT NULL,
  FECHA_REPORTE  DATE           DEFAULT SYSDATE NOT NULL,
  ESTADO         VARCHAR2(12)   DEFAULT 'ABIERTA' NOT NULL
                                CHECK (ESTADO IN ('ABIERTA', 'EN_PROCESO', 'CERRADA')),
  FECHA_CIERRE   DATE,
  -- la fecha de cierre va solo cuando la incidencia esta CERRADA
  CHECK ((ESTADO = 'CERRADA' AND FECHA_CIERRE IS NOT NULL AND FECHA_CIERRE >= FECHA_REPORTE)
      OR (ESTADO IN ('ABIERTA', 'EN_PROCESO') AND FECHA_CIERRE IS NULL))
);

-- DESPACHO (Almacen y distribucion): envios de mercaderia del almacen a una sucursal
CREATE TABLE DESPACHO (
  ID_DESPACHO    NUMBER(10)     PRIMARY KEY,
  ID_SUCURSAL    NUMBER(8)      NOT NULL REFERENCES SUCURSAL (ID_SUCURSAL),
  ID_EMPLEADO    NUMBER(8)      NOT NULL REFERENCES EMPLEADO (ID_EMPLEADO),
  FECHA_SALIDA   DATE           NOT NULL,
  FECHA_ENTREGA  DATE,
  ESTADO         VARCHAR2(12)   DEFAULT 'PENDIENTE' NOT NULL
                                CHECK (ESTADO IN ('PENDIENTE', 'EN_RUTA', 'ENTREGADO', 'CANCELADO')),
  OBSERVACIONES  VARCHAR2(400),
  -- la fecha de entrega va solo cuando el despacho esta ENTREGADO
  CHECK ((ESTADO = 'ENTREGADO' AND FECHA_ENTREGA IS NOT NULL AND FECHA_ENTREGA >= FECHA_SALIDA)
      OR (ESTADO IN ('PENDIENTE', 'EN_RUTA', 'CANCELADO') AND FECHA_ENTREGA IS NULL))
);

-- DETALLE_DESPACHO (Almacen y distribucion): productos y cantidades de cada
-- despacho. La llave primaria es la pareja despacho + producto
-- CANTIDAD_RECIBIDA queda vacia hasta que la sucursal confirma la entrega
CREATE TABLE DETALLE_DESPACHO (
  ID_DESPACHO        NUMBER(10)  REFERENCES DESPACHO (ID_DESPACHO),
  ID_PRODUCTO        NUMBER(8)   REFERENCES PRODUCTO (ID_PRODUCTO),
  CANTIDAD           NUMBER(8)   NOT NULL CHECK (CANTIDAD > 0),
  CANTIDAD_RECIBIDA  NUMBER(8),
  PRIMARY KEY (ID_DESPACHO, ID_PRODUCTO),
  -- la sucursal no puede recibir mas de lo que salio del almacen
  CHECK (CANTIDAD_RECIBIDA >= 0 AND CANTIDAD_RECIBIDA <= CANTIDAD)
);


-- =====================================================================
-- 2. INDICES
-- Oracle ya crea por su cuenta un indice para cada PRIMARY KEY y cada
-- UNIQUE. Estos 21 son los demas.
-- =====================================================================

-- Llaves foraneas que no quedan cubiertas por una PRIMARY KEY o un UNIQUE
CREATE INDEX IDX_RECLAMO_CLIENTE       ON RECLAMO (ID_CLIENTE, FECHA_RECLAMO);
CREATE INDEX IDX_RECLAMO_SUCURSAL      ON RECLAMO (ID_SUCURSAL);
CREATE INDEX IDX_RECLAMO_EMPLEADO      ON RECLAMO (ID_EMPLEADO);
CREATE INDEX IDX_CONTRATO_CLIENTE      ON CONTRATO (ID_CLIENTE);
CREATE INDEX IDX_FACTURA_CONTRATO      ON FACTURA (ID_CONTRATO);
CREATE INDEX IDX_EMPLEADO_SUPERVISOR   ON EMPLEADO (ID_SUPERVISOR);
CREATE INDEX IDX_ASIGNACION_SUCURSAL   ON ASIGNACION (ID_SUCURSAL);
CREATE INDEX IDX_VISITA_SUCURSAL_FECHA ON VISITA (ID_SUCURSAL, FECHA_VISITA);
CREATE INDEX IDX_VISITA_FACTURA        ON VISITA (ID_FACTURA);
CREATE INDEX IDX_DETALLE_PRODUCTO      ON DETALLE_VISITA (ID_PRODUCTO);
CREATE INDEX IDX_INCIDENCIA_VISITA     ON INCIDENCIA (ID_VISITA);
CREATE INDEX IDX_INCIDENCIA_PRODUCTO   ON INCIDENCIA (ID_PRODUCTO);
CREATE INDEX IDX_PRODUCTO_MARCA        ON PRODUCTO (ID_MARCA);
CREATE INDEX IDX_DESPACHO_SUCURSAL     ON DESPACHO (ID_SUCURSAL, FECHA_SALIDA);
CREATE INDEX IDX_DESPACHO_EMPLEADO     ON DESPACHO (ID_EMPLEADO);
CREATE INDEX IDX_DET_DESP_PRODUCTO     ON DETALLE_DESPACHO (ID_PRODUCTO);

-- Busquedas frecuentes
CREATE INDEX IDX_CLIENTE_NOMBRE        ON CLIENTE (NOMBRE_COMERCIAL);
CREATE INDEX IDX_EMPLEADO_APELLIDOS    ON EMPLEADO (APELLIDOS);
CREATE INDEX IDX_FACTURA_ESTADO_FECHA  ON FACTURA (ESTADO, FECHA_EMISION);
CREATE INDEX IDX_PAGO_PERIODO          ON PAGO_SALARIO (PERIODO_INICIO);
CREATE INDEX IDX_VISITA_FECHA_ESTADO   ON VISITA (FECHA_VISITA, ESTADO);

-- Validacion de estructuras (solo consultar)
SELECT COUNT(*) AS TOTAL_TABLAS FROM USER_TABLES;
SELECT COUNT(*) AS TOTAL_FK FROM USER_CONSTRAINTS WHERE CONSTRAINT_TYPE = 'R';
SELECT COUNT(*) AS TOTAL_INDICES FROM USER_INDEXES WHERE INDEX_NAME LIKE 'IDX_%';
