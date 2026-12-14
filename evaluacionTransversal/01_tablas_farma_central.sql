
-- 1. ELIMINACIÓN PREVIA DE OBJETOS (LIMPIEZA DE ESQUEMA)

-- Eliminación de Tablas
DROP TABLE auditoria_operaciones CASCADE CONSTRAINTS PURGE;
DROP TABLE auditoria_stock CASCADE CONSTRAINTS PURGE;
DROP TABLE alerta_inventario CASCADE CONSTRAINTS PURGE;
DROP TABLE detalle_envio CASCADE CONSTRAINTS PURGE;
DROP TABLE envio_bodega CASCADE CONSTRAINTS PURGE;
DROP TABLE estado_envio CASCADE CONSTRAINTS PURGE;
DROP TABLE detalle_venta CASCADE CONSTRAINTS PURGE;
DROP TABLE venta CASCADE CONSTRAINTS PURGE;
DROP TABLE lote_stock CASCADE CONSTRAINTS PURGE;
DROP TABLE medicamento CASCADE CONSTRAINTS PURGE;
DROP TABLE tipo_receta CASCADE CONSTRAINTS PURGE;
DROP TABLE categoria_medicamento CASCADE CONSTRAINTS PURGE;
DROP TABLE cliente CASCADE CONSTRAINTS PURGE;
DROP TABLE empleado CASCADE CONSTRAINTS PURGE;
DROP TABLE cargo CASCADE CONSTRAINTS PURGE;
DROP TABLE sucursal CASCADE CONSTRAINTS PURGE;
DROP TABLE tipo_sucursal CASCADE CONSTRAINTS PURGE;
DROP TABLE comuna CASCADE CONSTRAINTS PURGE;
DROP TABLE region CASCADE CONSTRAINTS PURGE;

-- Eliminación de Secuencias
DROP SEQUENCE seq_id_auditoria;
DROP SEQUENCE seq_id_log;
DROP SEQUENCE seq_id_alerta_inventario;
DROP SEQUENCE seq_id_venta;
DROP SEQUENCE seq_id_detalle_venta;
DROP SEQUENCE seq_id_envio_bodega;
DROP SEQUENCE seq_id_detalle_envio;

-- 2. CREACIÓN DE SECUENCIAS

CREATE SEQUENCE seq_id_auditoria START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_id_log START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_id_alerta_inventario START WITH 010000000000001 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_id_venta START WITH 020000000000001 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_id_detalle_venta START WITH 030000000000001 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_id_envio_bodega START WITH 040000000000001 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_id_detalle_envio START WITH 050000000000001 INCREMENT BY 1 NOCACHE NOCYCLE;


-- 3. CREACIÓN DE TABLAS

-- Tabla 1: Region
CREATE TABLE region (
    id_region NUMBER(2) PRIMARY KEY,
    nombre_region VARCHAR2(50) NOT NULL
);

-- Tabla 2: Comuna
CREATE TABLE comuna (
    id_comuna NUMBER(4) PRIMARY KEY,
    nombre_comuna VARCHAR2(50) NOT NULL,
    id_region NUMBER(2) NOT NULL,
    CONSTRAINT fk_comuna_region FOREIGN KEY (id_region)
        REFERENCES region(id_region)
);

-- Tabla 3: Tipo sucursal, farmacia o bodega
CREATE TABLE tipo_sucursal (
    id_tipo NUMBER(2) PRIMARY KEY,
    nombre_tipo VARCHAR2(20) NOT NULL
);

-- Tabla 4: Sucursal, las sucursales de la cadena
CREATE TABLE sucursal (
    id_sucursal NUMBER(4) PRIMARY KEY,
    nombre VARCHAR2(50) NOT NULL,
    calle VARCHAR2(80) NOT NULL,
    id_comuna NUMBER(4) NOT NULL,
    id_region NUMBER(2) NOT NULL,
    id_tipo NUMBER(2) NOT NULL,
    CONSTRAINT fk_suc_comuna FOREIGN KEY (id_comuna)
        REFERENCES comuna(id_comuna),
    CONSTRAINT fk_suc_region FOREIGN KEY (id_region)
        REFERENCES region(id_region),
    CONSTRAINT fk_suc_tipo FOREIGN KEY (id_tipo)
        REFERENCES tipo_sucursal(id_tipo)
);

-- Tabla 5: Cargo, cargos de un empleado
CREATE TABLE cargo (
    id_cargo NUMBER(3) PRIMARY KEY,
    nombre_cargo VARCHAR2(30) NOT NULL
);

-- Tabla 6: Empleado, registro de empleados, asignados a una sucursal
CREATE TABLE empleado (
    id_empleado NUMBER(6) PRIMARY KEY,
    id_sucursal NUMBER(4) NOT NULL,
    rut VARCHAR2(12) UNIQUE NOT NULL,
    nombre VARCHAR2(30) NOT NULL,
    apellido VARCHAR2(30) NOT NULL,
    id_cargo NUMBER(3) NOT NULL,
    calle VARCHAR2(80) NOT NULL,
    id_comuna NUMBER(4) NOT NULL,
    id_region NUMBER(2) NOT NULL,
    telefono VARCHAR2(15),
    CONSTRAINT fk_emp_suc FOREIGN KEY (id_sucursal)
        REFERENCES sucursal(id_sucursal),
    CONSTRAINT fk_emp_cargo FOREIGN KEY (id_cargo)
        REFERENCES cargo(id_cargo),
    CONSTRAINT fk_emp_comuna FOREIGN KEY (id_comuna)
        REFERENCES comuna(id_comuna),
    CONSTRAINT fk_emp_region FOREIGN KEY (id_region)
        REFERENCES region(id_region)
);

-- Tabla 7: Cliente, registra los clientes de las farmacias
CREATE TABLE cliente (
    id_cliente NUMBER(8) PRIMARY KEY,
    rut VARCHAR2(12) UNIQUE NOT NULL,
    nombre VARCHAR2(30) NOT NULL,
    apellido VARCHAR2(30) NOT NULL,
    calle VARCHAR2(80) NOT NULL,
    id_comuna NUMBER(4) NOT NULL,
    id_region NUMBER(2) NOT NULL,
    telefono VARCHAR2(15),
    CONSTRAINT fk_cli_comuna FOREIGN KEY (id_comuna)
        REFERENCES comuna(id_comuna),
    CONSTRAINT fk_cli_region FOREIGN KEY (id_region)
        REFERENCES region(id_region)
);

-- Tabla 8: Categoria medicamento, son los tipos de medicamento
CREATE TABLE categoria_medicamento (
    id_categoria NUMBER(3) PRIMARY KEY,
    nombre_categoria VARCHAR2(40) NOT NULL
);

-- Tabla 9: Tipo receta, son las restricciones segun receta para los medicamentos
CREATE TABLE tipo_receta (
    id_tipo_receta NUMBER(2) PRIMARY KEY,
    descripcion VARCHAR2(20) NOT NULL
);

-- Tabla 10: Medicamento, es el catalogo de medicamentos
CREATE TABLE medicamento (
    id_medicamento NUMBER(6) PRIMARY KEY,
    id_categoria NUMBER(3) NOT NULL,
    nombre VARCHAR2(50) NOT NULL,
    id_tipo_receta NUMBER(2) NOT NULL,
    precio NUMBER(8) NOT NULL,
    CONSTRAINT fk_med_cat FOREIGN KEY (id_categoria)
        REFERENCES categoria_medicamento(id_categoria),
    CONSTRAINT fk_med_tiporec FOREIGN KEY (id_tipo_receta)
        REFERENCES tipo_receta(id_tipo_receta)
);

-- Tabla 11: Lote stock, es el inventario de las farmacias y bodegas
CREATE TABLE lote_stock (
    id_lote NUMBER(15) PRIMARY KEY,
    id_medicamento NUMBER(6) NOT NULL,
    id_sucursal NUMBER(4) NOT NULL,
    cantidad NUMBER(5) NOT NULL,
    fecha_ingreso DATE NOT NULL,
    fecha_vencimiento DATE NOT NULL,
    CONSTRAINT fk_lote_med FOREIGN KEY (id_medicamento)
        REFERENCES medicamento(id_medicamento),
    CONSTRAINT fk_lote_suc FOREIGN KEY (id_sucursal)
        REFERENCES sucursal(id_sucursal)
);

-- Tabla 12: Venta, registra una venta de medicamentos
CREATE TABLE venta (
    id_venta NUMBER(15) PRIMARY KEY,
    id_cliente NUMBER(8) NOT NULL,
    id_empleado NUMBER(6) NOT NULL,
    id_sucursal NUMBER(4) NOT NULL,
    fecha DATE NOT NULL,
    total NUMBER(9) NOT NULL,
    CONSTRAINT fk_ven_cli FOREIGN KEY (id_cliente)
        REFERENCES cliente(id_cliente),
    CONSTRAINT fk_ven_emp FOREIGN KEY (id_empleado)
        REFERENCES empleado(id_empleado),
    CONSTRAINT fk_ven_suc FOREIGN KEY (id_sucursal)
        REFERENCES sucursal(id_sucursal)
);

-- Tabla 13: Detalle venta, linea de detalle para una venta
CREATE TABLE detalle_venta (
    id_venta             NUMBER(15) NOT NULL,
    id_lote              NUMBER(15) NOT NULL,
    cantidad             NUMBER(3) NOT NULL,
    precio_normal        NUMBER(10, 2),
    porcentaje_descuento NUMBER(5, 2) DEFAULT 0,
    precio_final         NUMBER(10, 2),
    subtotal             NUMBER(10, 2) NOT NULL,
    PRIMARY KEY (id_venta, id_lote),
    CONSTRAINT fk_det_ven FOREIGN KEY (id_venta)
        REFERENCES venta(id_venta),
    CONSTRAINT fk_det_lote FOREIGN KEY (id_lote)
        REFERENCES lote_stock(id_lote)
);

-- Tabla 14: Estado envio, tipos de status para un envio de bodega
CREATE TABLE estado_envio (
    id_estado NUMBER(2) PRIMARY KEY,
    descripcion VARCHAR2(20) NOT NULL
);

-- Tabla 15: Envio bodega, contiene los envios de stock entre sucursales
CREATE TABLE envio_bodega (
    id_envio NUMBER(15) PRIMARY KEY,
    id_sucursal_origen NUMBER(4) NOT NULL,
    id_sucursal_destino NUMBER(4) NOT NULL,
    fecha_envio DATE NOT NULL,
    id_estado NUMBER(2) NOT NULL,
    CONSTRAINT fk_envio_origen FOREIGN KEY (id_sucursal_origen)
        REFERENCES sucursal(id_sucursal),
    CONSTRAINT fk_envio_destino FOREIGN KEY (id_sucursal_destino)
        REFERENCES sucursal(id_sucursal),
    CONSTRAINT fk_envio_estado FOREIGN KEY (id_estado)
        REFERENCES estado_envio(id_estado)
);

-- Tabla 16: Detalle envio, contiene lineas de detalle para un envio desde bodega
CREATE TABLE detalle_envio (
    id_envio NUMBER(15) NOT NULL,
    id_lote NUMBER(15) NOT NULL,
    cantidad NUMBER(5) NOT NULL,
    observacion VARCHAR2(100),
    PRIMARY KEY (id_envio, id_lote),
    CONSTRAINT fk_det_envio FOREIGN KEY (id_envio)
        REFERENCES envio_bodega(id_envio),
    CONSTRAINT fk_det_envio_lote FOREIGN KEY (id_lote)
        REFERENCES lote_stock(id_lote)
);

-- Tabla 17: Alerta inventario, registra los inventarios bajos para informacion de bodega
CREATE TABLE alerta_inventario (
    id_alerta NUMBER(15) PRIMARY KEY,
    id_sucursal NUMBER(4),
    mensaje VARCHAR2(200),
    fecha_registro DATE,
    -- Datos de la alerta como columnas (antes solo estaban dentro del texto 'mensaje'):
    -- permiten evitar duplicados y exportar la alerta a MongoDB.
    tipo VARCHAR2(15),
    id_medicamento NUMBER(6),
    id_lote NUMBER(15),          -- solo en alertas de vencimiento (un lote específico)
    cantidad NUMBER(5),
    CONSTRAINT fk_alerta_suc FOREIGN KEY (id_sucursal)
        REFERENCES sucursal(id_sucursal),
    CONSTRAINT fk_alerta_med FOREIGN KEY (id_medicamento)
        REFERENCES medicamento(id_medicamento),
    CONSTRAINT fk_alerta_lote FOREIGN KEY (id_lote)
        REFERENCES lote_stock(id_lote) ON DELETE SET NULL,   -- si se retira el lote vencido, la alerta se queda y solo pierde el enlace
    CONSTRAINT ck_alerta_tipo CHECK (tipo IN ('VENCIDO', 'STOCK_CRITICO'))
);

-- Tabla 18: Auditoría stock, registra cambios de stock
CREATE TABLE auditoria_stock (
    id_auditoria NUMBER(15) PRIMARY KEY,
    id_lote NUMBER(15) NOT NULL,         -- sin FK a lote_stock: si el lote se retira, su historial tiene que seguir acá
    tipo_movimiento VARCHAR2(10) NOT NULL, -- INGRESO, CAMBIO o RETIRO, según lo que le pasó al lote
    motivo VARCHAR2(20) NOT NULL,        -- VENTA si lo hizo p_procesar_venta; si no, AJUSTE
    cantidad_anterior NUMBER(5) NOT NULL, -- en un ingreso es 0, porque antes no había nada
    cantidad_nueva NUMBER(5) NOT NULL,   -- en un retiro es 0, porque el lote ya no está
    id_empleado NUMBER(6), -- NULL cuando el cambio no viene de una venta (ej.: reposición)
    fecha_operacion DATE NOT NULL,
    CONSTRAINT ck_audit_tipo CHECK (tipo_movimiento IN ('INGRESO', 'CAMBIO', 'RETIRO')),
    CONSTRAINT fk_auditoria_stock_empleado FOREIGN KEY (id_empleado)
        REFERENCES empleado(id_empleado)
);

-- Tabla 19: Auditoria operaciones, registra operaciones
CREATE TABLE auditoria_operaciones (
    id_log NUMBER(15) PRIMARY KEY,
    operacion VARCHAR2(100) NOT NULL,
    id_empleado NUMBER(6),
    fecha DATE NOT NULL,
    CONSTRAINT fk_auditoria_operaciones_empleado FOREIGN KEY (id_empleado)
        REFERENCES empleado(id_empleado)
);

--FARMA CENTRAL: DATOS

-- 1. REGION
INSERT INTO region (id_region, nombre_region) VALUES (1, 'Arica y Parinacota');
INSERT INTO region (id_region, nombre_region) VALUES (2, 'Tarapacá');
INSERT INTO region (id_region, nombre_region) VALUES (3, 'Antofagasta');
INSERT INTO region (id_region, nombre_region) VALUES (4, 'Atacama');
INSERT INTO region (id_region, nombre_region) VALUES (5, 'Coquimbo');
INSERT INTO region (id_region, nombre_region) VALUES (6, 'Valparaíso');
INSERT INTO region (id_region, nombre_region) VALUES (7, 'Metropolitana de Santiago');
INSERT INTO region (id_region, nombre_region) VALUES (8, 'O’Higgins');
INSERT INTO region (id_region, nombre_region) VALUES (9, 'Maule');
INSERT INTO region (id_region, nombre_region) VALUES (10, 'Ñuble');
INSERT INTO region (id_region, nombre_region) VALUES (11, 'Biobío');
INSERT INTO region (id_region, nombre_region) VALUES (12, 'Araucanía');
INSERT INTO region (id_region, nombre_region) VALUES (13, 'Los Ríos');
INSERT INTO region (id_region, nombre_region) VALUES (14, 'Los Lagos');
INSERT INTO region (id_region, nombre_region) VALUES (15, 'Aysén');
INSERT INTO region (id_region, nombre_region) VALUES (16, 'Magallanes');

-- 2. COMUNA
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (101, 'Arica', 1);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (102, 'Camarones', 1);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (103, 'Putre', 1);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (104, 'General Lagos', 1);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (201, 'Iquique', 2);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (202, 'Alto Hospicio', 2);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (203, 'Pozo Almonte', 2);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (204, 'Camiña', 2);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (205, 'Colchane', 2);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (206, 'Huara', 2);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (207, 'Pica', 2);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (301, 'Antofagasta', 3);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (302, 'Mejillones', 3);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (303, 'Sierra Gorda', 3);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (304, 'Taltal', 3);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (305, 'Calama', 3);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (306, 'Ollagüe', 3);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (307, 'San Pedro de Atacama', 3);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (401, 'Copiapó', 4);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (402, 'Caldera', 4);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (403, 'Tierra Amarilla', 4);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (404, 'Chañaral', 4);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (405, 'Diego de Almagro', 4);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (406, 'Vallenar', 4);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (407, 'Freirina', 4);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (408, 'Huasco', 4);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (409, 'Alto del Carmen', 4);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (701, 'Santiago', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (702, 'Cerrillos', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (703, 'Cerro Navia', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (704, 'Conchalí', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (705, 'El Bosque', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (706, 'Estación Central', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (707, 'Huechuraba', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (708, 'Independencia', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (709, 'La Cisterna', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (710, 'La Florida', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (711, 'La Granja', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (712, 'La Pintana', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (713, 'La Reina', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (714, 'Las Condes', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (715, 'Lo Barnechea', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (716, 'Lo Espejo', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (717, 'Lo Prado', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (718, 'Macul', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (719, 'Maipú', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (720, 'Ñuñoa', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (721, 'Pedro Aguirre Cerda', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (722, 'Peñalolén', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (723, 'Providencia', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (724, 'Pudahuel', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (725, 'Quilicura', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (726, 'Quinta Normal', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (727, 'Recoleta', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (728, 'Renca', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (729, 'San Joaquín', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (730, 'San Miguel', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (731, 'San Ramón', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (732, 'Vitacura', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (733, 'Puente Alto', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (734, 'Pirque', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (735, 'San José de Maipo', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (736, 'Colina', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (737, 'Lampa', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (738, 'Tiltil', 7);
INSERT INTO comuna (id_comuna, nombre_comuna, id_region) VALUES (739, 'San Bernardo', 7);

-- 3. TIPO SUCURSAL
INSERT INTO tipo_sucursal (id_tipo, nombre_tipo) VALUES (1, 'Farmacia');
INSERT INTO tipo_sucursal (id_tipo, nombre_tipo) VALUES (2, 'Bodega');

-- 4. SUCURSAL (Comunas corregidas según correspondencia con id_comuna)
INSERT INTO sucursal (id_sucursal, nombre, calle, id_comuna, id_region, id_tipo) VALUES (1001, 'Farmacia Central Santiago', 'Av. Libertador Bernardo O’Higgins 1234', 701, 7, 1);
INSERT INTO sucursal (id_sucursal, nombre, calle, id_comuna, id_region, id_tipo) VALUES (1002, 'Farmacia Providencia', 'Av. Providencia 1456', 723, 7, 1);
INSERT INTO sucursal (id_sucursal, nombre, calle, id_comuna, id_region, id_tipo) VALUES (1003, 'Farmacia Peñalolén', 'Av. Grecia 5678', 722, 7, 1);
INSERT INTO sucursal (id_sucursal, nombre, calle, id_comuna, id_region, id_tipo) VALUES (1004, 'Farmacia Ñuñoa', 'Av. Irarrázaval 2233', 720, 7, 1);
INSERT INTO sucursal (id_sucursal, nombre, calle, id_comuna, id_region, id_tipo) VALUES (1005, 'Farmacia La Florida', 'Av. Vicuña Mackenna 8900', 710, 7, 1);
INSERT INTO sucursal (id_sucursal, nombre, calle, id_comuna, id_region, id_tipo) VALUES (1006, 'Farmacia Maipú', 'Av. Pajaritos 4567', 719, 7, 1);
INSERT INTO sucursal (id_sucursal, nombre, calle, id_comuna, id_region, id_tipo) VALUES (1007, 'Farmacia Las Condes', 'Av. Apoquindo 7654', 714, 7, 1);
INSERT INTO sucursal (id_sucursal, nombre, calle, id_comuna, id_region, id_tipo) VALUES (1008, 'Farmacia San Bernardo', 'Av. Portales 234', 739, 7, 1);
INSERT INTO sucursal (id_sucursal, nombre, calle, id_comuna, id_region, id_tipo) VALUES (2001, 'Bodega Central Nos', 'Camino a Nos 345', 739, 7, 2);
INSERT INTO sucursal (id_sucursal, nombre, calle, id_comuna, id_region, id_tipo) VALUES (2002, 'Bodega Oriente', 'Av. Américo Vespucio 789', 710, 7, 2);

-- 5. CARGO
INSERT INTO cargo (id_cargo, nombre_cargo) VALUES (1, 'Farmacéutico');
INSERT INTO cargo (id_cargo, nombre_cargo) VALUES (2, 'Químico Farmacéutico');
INSERT INTO cargo (id_cargo, nombre_cargo) VALUES (3, 'Auxiliar de Farmacia');
INSERT INTO cargo (id_cargo, nombre_cargo) VALUES (4, 'Cajero');
INSERT INTO cargo (id_cargo, nombre_cargo) VALUES (5, 'Administrador de Sucursal');
INSERT INTO cargo (id_cargo, nombre_cargo) VALUES (6, 'Bodeguero');
INSERT INTO cargo (id_cargo, nombre_cargo) VALUES (7, 'Encargado de Inventario');
INSERT INTO cargo (id_cargo, nombre_cargo) VALUES (8, 'Repartidor');

-- 6. EMPLEADO
INSERT INTO empleado VALUES (6001,1001,'21.111.111-1','Carlos','Pérez',1,'Av. Libertador 1234',701,7,'912345001');
INSERT INTO empleado VALUES (6002,1001,'21.111.111-2','María','González',3,'Av. Libertador 1240',701,7,'912345002');
INSERT INTO empleado VALUES (6003,1001,'21.111.111-3','Juan','Ramírez',4,'Av. Libertador 1250',701,7,'912345003');
INSERT INTO empleado VALUES (6004,1002,'22.111.111-1','Sofía','Martínez',1,'Av. Providencia 1456',723,7,'913456001');
INSERT INTO empleado VALUES (6005,1002,'22.111.111-2','Diego','Fernández',3,'Av. Providencia 1460',723,7,'913456002');
INSERT INTO empleado VALUES (6006,1002,'22.111.111-3','Valentina','Rojas',4,'Av. Providencia 1470',723,7,'913456003');
INSERT INTO empleado VALUES (6007,1003,'23.111.111-1','Felipe','Silva',1,'Av. Grecia 5678',722,7,'914567001');
INSERT INTO empleado VALUES (6008,1003,'23.111.111-2','Daniela','Reyes',3,'Av. Grecia 5680',722,7,'914567002');
INSERT INTO empleado VALUES (6009,1003,'23.111.111-3','Matías','Herrera',4,'Av. Grecia 5690',722,7,'914567003');
INSERT INTO empleado VALUES (6010,1004,'24.111.111-1','Paula','Cortés',1,'Av. Irarrázaval 2233',720,7,'915678001');
INSERT INTO empleado VALUES (6011,1004,'24.111.111-2','Rodrigo','Fuentes',3,'Av. Irarrázaval 2240',720,7,'915678002');
INSERT INTO empleado VALUES (6012,1004,'24.111.111-3','Isabel','Mendoza',4,'Av. Irarrázaval 2250',720,7,'915678003');
INSERT INTO empleado VALUES (6013,1005,'25.111.111-1','Gabriel','Araya',1,'Av. Vicuña Mackenna 8900',710,7,'916789001');
INSERT INTO empleado VALUES (6014,1005,'25.111.111-2','Fernanda','Carrasco',3,'Av. Vicuña Mackenna 8910',710,7,'916789002');
INSERT INTO empleado VALUES (6015,1005,'25.111.111-3','Sebastián','Bravo',4,'Av. Vicuña Mackenna 8920',710,7,'916789003');
INSERT INTO empleado VALUES (6016,1006,'26.111.111-1','Ignacio','Campos',1,'Av. Pajaritos 4567',719,7,'917890001');
INSERT INTO empleado VALUES (6017,1006,'26.111.111-2','Josefa','Aguilar',3,'Av. Pajaritos 4570',719,7,'917890002');
INSERT INTO empleado VALUES (6018,1006,'26.111.111-3','Mauricio','Espinoza',4,'Av. Pajaritos 4580',719,7,'917890003');
INSERT INTO empleado VALUES (6019,1007,'27.111.111-1','Patricia','Valenzuela',1,'Av. Apoquindo 7654',714,7,'918901001');
INSERT INTO empleado VALUES (6020,1007,'27.111.111-2','Cristina','Aravena',3,'Av. Apoquindo 7660',714,7,'918901002');
INSERT INTO empleado VALUES (6021,1007,'27.111.111-3','Felipe','Bustamante',4,'Av. Apoquindo 7670',714,7,'918901003');
INSERT INTO empleado VALUES (6022,1008,'28.111.111-1','Andrea','Silva',1,'Av. Portales 234',739,7,'919012001');
INSERT INTO empleado VALUES (6023,1008,'28.111.111-2','Rodrigo','Tapia',3,'Av. Portales 240',739,7,'919012002');
INSERT INTO empleado VALUES (6024,1008,'28.111.111-3','Marcela','Figueroa',4,'Av. Portales 250',739,7,'919012003');
INSERT INTO empleado VALUES (6025,2001,'29.111.111-1','Luis','Moreno',6,'Camino a Nos 345',739,7,'920123001');
INSERT INTO empleado VALUES (6026,2001,'29.111.111-2','Carolina','Fuenzalida',7,'Camino a Nos 350',739,7,'920123002');
INSERT INTO empleado VALUES (6027,2001,'29.111.111-3','Miguel','Arriagada',8,'Camino a Nos 360',739,7,'920123003');
INSERT INTO empleado VALUES (6028,2002,'30.111.111-1','Claudio','Poblete',6,'Av. Américo Vespucio 789',710,7,'921234001');
INSERT INTO empleado VALUES (6029,2002,'30.111.111-2','Verónica','Sandoval',7,'Av. Américo Vespucio 790',710,7,'921234002');
INSERT INTO empleado VALUES (6030,2002,'30.111.111-3','Esteban','Riquelme',8,'Av. Américo Vespucio 791',710,7,'921234003');

-- 7. CLIENTE
INSERT INTO cliente VALUES (7001,'31.111.111-1','Alejandro','Pérez','Av. Libertador 2000',701,7,'931111111');
INSERT INTO cliente VALUES (7002,'31.111.111-2','Beatriz','González','Av. Providencia 3000',723,7,'932222222');
INSERT INTO cliente VALUES (7003,'31.111.111-3','Claudio','Ramírez','Av. Grecia 4000',722,7,'933333333');
INSERT INTO cliente VALUES (7004,'31.111.111-4','Daniela','Torres','Av. Irarrázaval 5000',720,7,'934444444');
INSERT INTO cliente VALUES (7005,'31.111.111-5','Eduardo','López','Av. Vicuña Mackenna 6000',710,7,'935555555');
INSERT INTO cliente VALUES (7006,'31.111.111-6','Fernanda','Martínez','Av. Pajaritos 7000',719,7,'936666666');
INSERT INTO cliente VALUES (7007,'31.111.111-7','Gustavo','Silva','Av. Apoquindo 8000',714,7,'937777777');
INSERT INTO cliente VALUES (7008,'31.111.111-8','Helena','Morales','Av. Portales 9000',739,7,'938888888');
INSERT INTO cliente VALUES (7009,'31.111.111-9','Ignacio','Rojas','Av. Américo Vespucio 1000',710,7,'939999999');
INSERT INTO cliente VALUES (7010,'31.111.111-0','Josefa','Castro','Av. La Florida 1100',710,7,'930000000');

-- 8. CATEGORIA MEDICAMENTO
INSERT INTO categoria_medicamento VALUES (1, 'Antibióticos');
INSERT INTO categoria_medicamento VALUES (2, 'Analgésicos');
INSERT INTO categoria_medicamento VALUES (3, 'Antiinflamatorios');
INSERT INTO categoria_medicamento VALUES (4, 'Antihistamínicos');
INSERT INTO categoria_medicamento VALUES (5, 'Antipiréticos');
INSERT INTO categoria_medicamento VALUES (6, 'Anticonceptivos');
INSERT INTO categoria_medicamento VALUES (7, 'Vitaminas y Suplementos');
INSERT INTO categoria_medicamento VALUES (8, 'Antidepresivos');
INSERT INTO categoria_medicamento VALUES (9, 'Antihipertensivos');
INSERT INTO categoria_medicamento VALUES (10, 'Antidiabéticos');
INSERT INTO categoria_medicamento VALUES (11, 'Antifúngicos');
INSERT INTO categoria_medicamento VALUES (12, 'Antivirales');
INSERT INTO categoria_medicamento VALUES (13, 'Productos Oftálmicos');
INSERT INTO categoria_medicamento VALUES (14, 'Productos Dermatológicos');
INSERT INTO categoria_medicamento VALUES (15, 'Productos Gastrointestinales');
INSERT INTO categoria_medicamento VALUES (16, 'Productos Respiratorios');
INSERT INTO categoria_medicamento VALUES (17, 'Vacunas');
INSERT INTO categoria_medicamento VALUES (18, 'Homeopáticos y Naturales');
INSERT INTO categoria_medicamento VALUES (19, 'Productos Pediátricos');
INSERT INTO categoria_medicamento VALUES (20, 'Productos Geriátricos');

-- 9. TIPO RECETA
INSERT INTO tipo_receta VALUES (1, 'Venta libre');
INSERT INTO tipo_receta VALUES (2, 'Receta médica');
INSERT INTO tipo_receta VALUES (3, 'Receta retenida');

-- 10. MEDICAMENTO
INSERT INTO medicamento VALUES (100001,2,'Paracetamol 500mg',1,1200);
INSERT INTO medicamento VALUES (100002,2,'Ibuprofeno 400mg',1,1500);
INSERT INTO medicamento VALUES (100003,2,'Aspirina 100mg',1,1000);
INSERT INTO medicamento VALUES (100004,2,'Naproxeno 250mg',1,1800);
INSERT INTO medicamento VALUES (100005,1,'Amoxicilina 500mg',3,3500);
INSERT INTO medicamento VALUES (100006,1,'Ciprofloxacino 500mg',3,4200);
INSERT INTO medicamento VALUES (100007,1,'Azitromicina 500mg',3,4000);
INSERT INTO medicamento VALUES (100008,1,'Cefalexina 500mg',3,3800);
INSERT INTO medicamento VALUES (100009,3,'Diclofenaco 50mg',2,2500);
INSERT INTO medicamento VALUES (100010,3,'Ketorolaco 10mg',2,2800);
INSERT INTO medicamento VALUES (100011,3,'Prednisona 5mg',2,3000);
INSERT INTO medicamento VALUES (100012,3,'Meloxicam 15mg',2,3200);
INSERT INTO medicamento VALUES (100013,4,'Loratadina 10mg',1,2200);
INSERT INTO medicamento VALUES (100014,4,'Cetirizina 10mg',1,2300);
INSERT INTO medicamento VALUES (100015,4,'Fexofenadina 120mg',1,2600);
INSERT INTO medicamento VALUES (100016,4,'Clorfenamina 4mg',1,1500);
INSERT INTO medicamento VALUES (100017,5,'Metamizol 500mg',1,2000);
INSERT INTO medicamento VALUES (100018,5,'Ibuprofeno suspensión pediátrica',1,1800);
INSERT INTO medicamento VALUES (100019,5,'Paracetamol suspensión pediátrica',1,1700);
INSERT INTO medicamento VALUES (100020,5,'Ácido acetilsalicílico 500mg',1,1600);
INSERT INTO medicamento VALUES (100021,7,'Vitamina C 1g',1,2500);
INSERT INTO medicamento VALUES (100022,7,'Multivitamínico adulto',1,3500);
INSERT INTO medicamento VALUES (100023,7,'Hierro 325mg',1,2800);
INSERT INTO medicamento VALUES (100024,7,'Vitamina D 2000UI',1,3000);
INSERT INTO medicamento VALUES (100025,9,'Losartán 50mg',2,3200);
INSERT INTO medicamento VALUES (100026,9,'Enalapril 10mg',2,3100);
INSERT INTO medicamento VALUES (100027,9,'Amlodipino 5mg',2,3300);
INSERT INTO medicamento VALUES (100028,9,'Propranolol 40mg',2,2900);
INSERT INTO medicamento VALUES (100029,10,'Metformina 850mg',2,2800);
INSERT INTO medicamento VALUES (100030,10,'Glibenclamida 5mg',2,2700);
INSERT INTO medicamento VALUES (100031,10,'Insulina NPH 100UI/ml',2,8500);
INSERT INTO medicamento VALUES (100032,10,'Insulina Glargina 100UI/ml',2,12000);
INSERT INTO medicamento VALUES (100033,11,'Fluconazol 150mg',2,3500);
INSERT INTO medicamento VALUES (100034,11,'Itraconazol 100mg',2,4200);
INSERT INTO medicamento VALUES (100035,11,'Ketoconazol 200mg',2,3800);
INSERT INTO medicamento VALUES (100036,11,'Clotrimazol crema 1%',2,2500);
INSERT INTO medicamento VALUES (100037,12,'Aciclovir 400mg',2,3600);
INSERT INTO medicamento VALUES (100038,12,'Oseltamivir 75mg',2,9500);
INSERT INTO medicamento VALUES (100039,12,'Valaciclovir 500mg',2,4800);
INSERT INTO medicamento VALUES (100040,12,'Zidovudina 300mg',2,5200);

-- 11. LOTE STOCK (Fechas de vencimiento corregidas)
INSERT INTO lote_stock VALUES (900000000000001,100001,1001,5,DATE '2026-01-10',DATE '2026-08-01');
INSERT INTO lote_stock VALUES (900000000000002,100001,2001,250,DATE '2026-01-05',DATE '2027-01-15');
INSERT INTO lote_stock VALUES (900000000000003,100002,1002,12,DATE '2026-02-15',DATE '2027-03-20');
INSERT INTO lote_stock VALUES (900000000000004,100002,2002,150,DATE '2026-02-01',DATE '2027-09-10');
INSERT INTO lote_stock VALUES (900000000000005,100003,1003,0,DATE '2026-03-01',DATE '2026-12-01');
INSERT INTO lote_stock VALUES (900000000000006,100003,2001,180,DATE '2026-03-05',DATE '2027-06-01');
INSERT INTO lote_stock VALUES (900000000000007,100004,1004,8,DATE '2026-03-10',DATE '2027-02-28');
INSERT INTO lote_stock VALUES (900000000000008,100004,2002,200,DATE '2026-03-20',DATE '2027-08-31');
INSERT INTO lote_stock VALUES (900000000000009,100005,1005,10,DATE '2026-04-05',DATE '2026-09-30');
INSERT INTO lote_stock VALUES (900000000000010,100005,2001,120,DATE '2026-04-01',DATE '2027-04-30');
INSERT INTO lote_stock VALUES (900000000000011,100006,1006,15,DATE '2026-05-01',DATE '2027-05-20');
INSERT INTO lote_stock VALUES (900000000000012,100006,2002,90,DATE '2026-05-10',DATE '2027-12-15');
INSERT INTO lote_stock VALUES (900000000000013,100007,1007,3,DATE '2026-06-01',DATE '2027-03-01');
INSERT INTO lote_stock VALUES (900000000000014,100007,2001,200,DATE '2026-06-05',DATE '2027-09-01');
INSERT INTO lote_stock VALUES (900000000000015,100008,1008,7,DATE '2026-06-15',DATE '2028-01-01');
INSERT INTO lote_stock VALUES (900000000000016,100008,2002,300,DATE '2026-06-20',DATE '2028-06-01');
INSERT INTO lote_stock VALUES (900000000000017,100009,1001,0,DATE '2026-07-01',DATE '2026-12-01');
INSERT INTO lote_stock VALUES (900000000000018,100009,2001,180,DATE '2026-07-05',DATE '2027-04-30');
INSERT INTO lote_stock VALUES (900000000000019,100010,1002,14,DATE '2026-07-10',DATE '2027-05-15');
INSERT INTO lote_stock VALUES (900000000000020,100010,2002,220,DATE '2026-07-15',DATE '2027-11-30');
INSERT INTO lote_stock VALUES (900000000000021,100011,1003,6,DATE '2026-08-01',DATE '2026-12-15');
INSERT INTO lote_stock VALUES (900000000000022,100011,2001,160,DATE '2026-08-05',DATE '2027-06-30');
INSERT INTO lote_stock VALUES (900000000000023,100012,1004,9,DATE '2026-08-10',DATE '2027-01-31');
INSERT INTO lote_stock VALUES (900000000000024,100012,2002,190,DATE '2026-08-15',DATE '2027-07-31');
INSERT INTO lote_stock VALUES (900000000000025,100013,1005,0,DATE '2026-09-01',DATE '2027-11-01');
INSERT INTO lote_stock VALUES (900000000000026,100013,2001,220,DATE '2026-09-05',DATE '2027-05-20');
INSERT INTO lote_stock VALUES (900000000000027,100014,1006,11,DATE '2026-09-10',DATE '2027-02-01');
INSERT INTO lote_stock VALUES (900000000000028,100014,2002,200,DATE '2026-09-15',DATE '2027-08-01');
INSERT INTO lote_stock VALUES (900000000000029,100015,1007,15,DATE '2026-10-01',DATE '2027-03-01');
INSERT INTO lote_stock VALUES (900000000000030,100015,2001,180,DATE '2026-10-05',DATE '2027-09-01');
INSERT INTO lote_stock VALUES (900000000000031,100016,1008,4,DATE '2026-10-10',DATE '2027-12-01');
INSERT INTO lote_stock VALUES (900000000000032,100016,2002,210,DATE '2026-10-15',DATE '2027-06-01');
INSERT INTO lote_stock VALUES (900000000000033,100017,1001,7,DATE '2026-11-01',DATE '2027-03-01');
INSERT INTO lote_stock VALUES (900000000000034,100017,2001,200,DATE '2026-11-05',DATE '2027-09-01');
INSERT INTO lote_stock VALUES (900000000000035,100018,1002,2,DATE '2026-11-10',DATE '2027-12-15');
INSERT INTO lote_stock VALUES (900000000000036,100018,2002,150,DATE '2026-11-15',DATE '2027-07-15');
INSERT INTO lote_stock VALUES (900000000000037,100019,1003,13,DATE '2026-12-01',DATE '2027-01-15');
INSERT INTO lote_stock VALUES (900000000000038,100019,2001,180,DATE '2026-12-05',DATE '2027-08-15');
INSERT INTO lote_stock VALUES (900000000000039,100020,1004,0,DATE '2026-12-10',DATE '2027-11-30');
INSERT INTO lote_stock VALUES (900000000000040,100020,2002,200,DATE '2026-12-15',DATE '2027-12-31');

-- 12. ESTADO ENVIO
INSERT INTO estado_envio VALUES (1, 'Pendiente');
INSERT INTO estado_envio VALUES (2, 'En Tránsito');
INSERT INTO estado_envio VALUES (3, 'Finalizado');

-- 13. VENTA (Ventas agregadas con totales exactos a los subtotales)
INSERT INTO venta VALUES (500001, 7001, 6003, 1001, DATE '2026-09-10', 2400);
INSERT INTO venta VALUES (500002, 7002, 6006, 1002, DATE '2026-09-11', 3000);
INSERT INTO venta VALUES (500003, 7003, 6009, 1003, DATE '2026-09-12', 5600);
INSERT INTO venta VALUES (500004, 7004, 6012, 1004, DATE '2026-09-13', 3600);
INSERT INTO venta VALUES (500005, 7005, 6015, 1005, DATE '2026-09-14', 7000);
INSERT INTO venta VALUES (500006, 7006, 6018, 1006, DATE '2026-09-15', 8400);

-- 14. DETALLE VENTA (Cantidad * Precio)
INSERT INTO detalle_venta VALUES (500001, 900000000000001, 2, 1200, 0, 1200, 2400); -- 2 x Paracetamol
INSERT INTO detalle_venta VALUES (500002, 900000000000003, 2, 1500, 0, 1500, 3000); -- 2 x Ibuprofeno
INSERT INTO detalle_venta VALUES (500003, 900000000000007, 2, 1800, 0, 1800, 3600); -- 2 x Naproxeno
INSERT INTO detalle_venta VALUES (500003, 900000000000017, 1, 2000, 0, 2000, 2000); -- 1 x Metamizol
INSERT INTO detalle_venta VALUES (500004, 900000000000007, 2, 1800, 0, 1800, 3600); -- 2 x Naproxeno
INSERT INTO detalle_venta VALUES (500005, 900000000000009, 2, 3500, 0, 3500, 7000); -- 2 x Amoxicilina
INSERT INTO detalle_venta VALUES (500006, 900000000000011, 2, 4200, 0, 4200, 8400); -- 2 x Ciprofloxacino

-- 15. ENVIO BODEGA
INSERT INTO envio_bodega VALUES (800001, 2001, 1001, DATE '2026-09-15', 2);
INSERT INTO envio_bodega VALUES (800002, 2002, 1002, DATE '2026-09-16', 3);
INSERT INTO envio_bodega VALUES (800003, 2001, 1003, DATE '2026-09-17', 1);

-- 16. DETALLE ENVIO
INSERT INTO detalle_envio VALUES (800001, 900000000000002, 50, 'Reposición Paracetamol');
INSERT INTO detalle_envio VALUES (800002, 900000000000004, 30, 'Reposición Ibuprofeno');
INSERT INTO detalle_envio VALUES (800003, 900000000000006, 40, 'Reposición Aspirina');

-- 17. ALERTA INVENTARIO (Generadas para los lotes en 0 o stock bajo)
INSERT INTO alerta_inventario VALUES (1001, 1003, 'Stock crítico: Lote 900000000000005 sin existencias.', DATE '2026-09-15', 'STOCK_CRITICO', 100003, NULL, 0);
INSERT INTO alerta_inventario VALUES (1002, 1001, 'Stock crítico: Lote 900000000000017 sin existencias.', DATE '2026-09-15', 'STOCK_CRITICO', 100009, NULL, 0);
INSERT INTO alerta_inventario VALUES (1003, 1005, 'Stock crítico: Lote 900000000000025 sin existencias.', DATE '2026-09-16', 'STOCK_CRITICO', 100013, NULL, 0);

-- 1. Nuevos Medicamentos (IDs correlativos desde el 100041)
INSERT INTO medicamento VALUES (100041, 1,  'Amoxicilina 500mg (Prueba 50%)',    3, 10000);
INSERT INTO medicamento VALUES (100042, 2,  'Ibuprofeno 600mg (Prueba 30%)',     1, 8000);
INSERT INTO medicamento VALUES (100043, 15, 'Omeprazol 20mg (Prueba 15%)',       1, 12000);
INSERT INTO medicamento VALUES (100044, 2,  'Paracetamol 500mg (Prueba 0%)',     1, 5000);
INSERT INTO medicamento VALUES (100045, 4,  'Loratadina 10mg (Prueba Vencido)',  1, 6000);

-- 2. Nuevos Lotes de Stock (IDs correlativos 15 dígitos desde el 900000000000041) para facilitar testeo
-- Uso de TRUNC(SYSDATE) +/- N para que la prueba sea dinámica cualquier día que se ejecute

-- CASO 1: Vence en 5 días -> Descuento del 50%
INSERT INTO lote_stock VALUES (900000000000041, 100041, 1001, 50, TRUNC(SYSDATE) - 10, TRUNC(SYSDATE) + 5);

-- CASO 2: Vence en 12 días -> Descuento del 30%
INSERT INTO lote_stock VALUES (900000000000042, 100042, 1001, 40, TRUNC(SYSDATE) - 10, TRUNC(SYSDATE) + 12);

-- CASO 3: Vence en 25 días -> Descuento del 15% 
INSERT INTO lote_stock VALUES (900000000000043, 100043, 1001, 30, TRUNC(SYSDATE) - 10, TRUNC(SYSDATE) + 25);

-- CASO 4: Vence en 60 días -> Sin Descuento 0%
INSERT INTO lote_stock VALUES (900000000000044, 100044, 1001, 100, TRUNC(SYSDATE) - 10, TRUNC(SYSDATE) + 60);

-- CASO 5: Vencido hace 5 días -> Inhabilitado para venta + Gatilla Alerta de Vencimiento
INSERT INTO lote_stock VALUES (900000000000045, 100045, 1001, 20, TRUNC(SYSDATE) - 30, TRUNC(SYSDATE) - 5);

COMMIT;