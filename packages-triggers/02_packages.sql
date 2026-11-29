/*
* Evaluación 2 de Taller de Base de Datos, DuocUC.
* Profesor:	    Don Jorge Zúñiga.
* Caso: 	    FarmaCentral: Una farmacia que contrata estudiantes para ordenar su BDD.
* Integrantes: 	Alberto Conejeros, W. Franco Rodríguez y Manu Valenzuela (36 ¬¬).

* Componentes:
 
* 1. pkg_ventas_farmacia
    * p_procesar_venta (Procedimiento público con parámetros): Procesa regla de inventario (fefo), validaciones y trazabilidad en el detalle.
    * f_obtener_total_ventas_dia (Función pública con parámetros): Retorna el monto acumulado de ventas diarias para una sucursal específica.
    * f_validar_stock_suficiente (Función privada con parámetros): Verifica stock vigente antes de permitir la venta.

* 2. pkg_inventario_precios
    * p_evaluar_alertas_sucursal (Procedimiento público con parámetros): Detecta, registra e imprime alertas de stock crítico/vencido.
    * p_generar_ofertas_descuento (Procedimiento público sin parámetros): Genera liquidación para los lotes por vencer en los siguientes 30 días.
    * f_calcular_precio_oferta (Función pública con parámetros): Calcula el precio final rebajado por fecha (fefo).
    * f_calcular_porcentaje_descuento (Función privada con parámetros): Define el porcentaje de rebaja.

* 3. TRIGGERS DE AUDITORÍA
    * trg_audit_stock_fila: Audita automáticamente cada cambio de cantidad en la tabla 'lote_stock'.
    * trg_audit_venta_sentencia: Registra la bitácora general de operaciones tras cada inserción en la tabla 'venta'.
    
* 4. LLAMADAS
    * Llamadas de variados sabores.
*/

SET SERVEROUTPUT ON;
--Para fechas que no tienen nada que ocultar.
ALTER SESSION SET NLS_DATE_FORMAT = 'DD/MM/YYYY HH24:MI:SS';

-- 1. ESPECIFICACIÓN DE PAQUETES (Referencias cruzadas permitidas)

CREATE OR REPLACE PACKAGE pkg_ventas_farmacia AS

    -- Variable global para almacenar el empleado actual de la transacción
    g_id_empleado_actual empleado.id_empleado%TYPE := NULL;

    -- Excepciones personalizadas expuestas
    e_stock_insuficiente EXCEPTION;
    e_empleado_no_existe EXCEPTION;
    e_cliente_no_existe  EXCEPTION;
    e_sucursal_no_existe EXCEPTION;
    e_cantidad_invalida  EXCEPTION;
    e_empleado_sucursal_invalida EXCEPTION;

    -- Procedimiento Público 1: Procesa la venta y descuenta stock FEFO
    PROCEDURE p_procesar_venta (
        p_id_cliente     IN cliente.id_cliente%TYPE,
        p_id_empleado    IN empleado.id_empleado%TYPE,
        p_id_sucursal    IN sucursal.id_sucursal%TYPE,
        p_id_medicamento IN medicamento.id_medicamento%TYPE,
        p_cantidad       IN NUMBER
    );

    -- Función Pública 1: Retorna el monto acumulado de ventas del día
    FUNCTION f_obtener_total_ventas_dia (
        p_id_sucursal IN sucursal.id_sucursal%TYPE,
        p_fecha       IN DATE DEFAULT SYSDATE
    ) RETURN NUMBER;

END pkg_ventas_farmacia;
/

CREATE OR REPLACE PACKAGE pkg_inventario_precios AS

    -- VARRAY con capacidad de 100 elementos
    TYPE medicamentos_varray IS VARRAY(100) OF VARCHAR2(250);

    e_sin_vencidos  EXCEPTION;
    e_sin_problemas EXCEPTION;

    PROCEDURE p_evaluar_alertas_sucursal (
        p_id_sucursal IN sucursal.id_sucursal%TYPE DEFAULT NULL
    );

    PROCEDURE p_generar_ofertas_descuento;

    FUNCTION f_calcular_precio_oferta (
        p_id_medicamento IN medicamento.id_medicamento%TYPE,
        p_precio_base    IN NUMBER
    ) RETURN NUMBER;

END pkg_inventario_precios;
/

-- 2. CUERPO DEL PAQUETE DE VENTAS

CREATE OR REPLACE PACKAGE BODY pkg_ventas_farmacia AS

    -- FUNCIÓN PRIVADA 1: Valida si existe stock vigente suficiente
    
    FUNCTION f_validar_stock_suficiente (
        p_id_sucursal    IN sucursal.id_sucursal%TYPE,
        p_id_medicamento IN medicamento.id_medicamento%TYPE,
        p_cantidad       IN NUMBER
    ) RETURN BOOLEAN IS
        v_stock_disponible NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(cantidad), 0)
        INTO v_stock_disponible
        FROM lote_stock
        WHERE id_sucursal = p_id_sucursal
          AND id_medicamento = p_id_medicamento
          AND fecha_vencimiento >= TRUNC(SYSDATE)
          AND cantidad > 0;

        RETURN (v_stock_disponible >= p_cantidad);
    EXCEPTION
        WHEN OTHERS THEN
            RETURN FALSE;
    END f_validar_stock_suficiente;

    -- FUNCIÓN PÚBLICA 1: Retorna total de ventas diarias por sucursal
    
    FUNCTION f_obtener_total_ventas_dia (
        p_id_sucursal IN sucursal.id_sucursal%TYPE,
        p_fecha       IN DATE DEFAULT SYSDATE
    ) RETURN NUMBER IS
        v_total_dia NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(total), 0)
        INTO v_total_dia
        FROM venta
        WHERE id_sucursal = p_id_sucursal
          AND TRUNC(fecha) = TRUNC(p_fecha);

        RETURN v_total_dia;
    EXCEPTION
        WHEN OTHERS THEN
            RETURN 0;
    END f_obtener_total_ventas_dia;

    -- PROCEDIMIENTO PÚBLICO 1: Procesamiento transaccional de venta
    
    PROCEDURE p_procesar_venta (
        p_id_cliente       IN cliente.id_cliente%TYPE,
        p_id_empleado      IN empleado.id_empleado%TYPE,
        p_id_sucursal      IN sucursal.id_sucursal%TYPE,
        p_id_medicamento   IN medicamento.id_medicamento%TYPE,
        p_cantidad         IN NUMBER
    ) IS
        v_existe              NUMBER := 0;
        v_precio_normal       medicamento.precio%TYPE;
        v_precio_unitario     medicamento.precio%TYPE;
        v_pct_descuento       NUMBER := 0;
        v_cant_pendiente      NUMBER := p_cantidad;
        v_descuento_lote      NUMBER := 0;

        -- Declaración de Registros basados en %ROWTYPE
        v_reg_venta   venta%ROWTYPE;
        v_reg_detalle detalle_venta%ROWTYPE;

        CURSOR c_lotes_fefo IS
            SELECT id_lote, cantidad
            FROM lote_stock
            WHERE id_sucursal = p_id_sucursal
              AND id_medicamento = p_id_medicamento
              AND fecha_vencimiento >= TRUNC(SYSDATE)
              AND cantidad > 0
            ORDER BY fecha_vencimiento ASC;

    BEGIN
        -- 1. Validar Cantidad
        IF p_cantidad <= 0 THEN
            RAISE e_cantidad_invalida;
        END IF;

        -- 2. Validar Existencia de Cliente
        SELECT COUNT(*) INTO v_existe FROM cliente WHERE id_cliente = p_id_cliente;
        IF v_existe = 0 THEN
            RAISE e_cliente_no_existe;
        END IF;

        -- 3. Validar Existencia de Sucursal
        SELECT COUNT(*) INTO v_existe FROM sucursal WHERE id_sucursal = p_id_sucursal;
        IF v_existe = 0 THEN
            RAISE e_sucursal_no_existe;
        END IF;

        -- 4. Validar Existencia de Empleado
        SELECT COUNT(*) INTO v_existe FROM empleado WHERE id_empleado = p_id_empleado;
        IF v_existe = 0 THEN
            RAISE e_empleado_no_existe;
        END IF;
        
        -- 4.1. Validar que el empleado pertenece a su sucursal
        SELECT COUNT(*) INTO v_existe 
        FROM empleado 
        WHERE id_empleado = p_id_empleado 
          AND id_sucursal = p_id_sucursal;
          
        IF v_existe = 0 THEN
            RAISE e_empleado_sucursal_invalida;
        END IF;

        -- 5. Asignar empleado a variable global para auditores
        g_id_empleado_actual := p_id_empleado;

        -- 6. Validar Stock Vigente
        IF NOT f_validar_stock_suficiente(p_id_sucursal, p_id_medicamento, p_cantidad) THEN
            RAISE e_stock_insuficiente;
        END IF;

        -- 7. Obtener precio base, aplicar descuento FEFO y calcular porcentaje de rebaja
        SELECT precio INTO v_precio_normal
        FROM medicamento
        WHERE id_medicamento = p_id_medicamento;

        v_precio_unitario := pkg_inventario_precios.f_calcular_precio_oferta(p_id_medicamento, v_precio_normal);

        IF v_precio_normal > 0 THEN
            v_pct_descuento := ROUND((1 - (v_precio_unitario / v_precio_normal)) * 100, 2);
        END IF;

        -- 8. Poblar e Insertar Cabecera de Venta con Precio Descontado
        v_reg_venta.id_venta    := seq_id_venta.NEXTVAL;
        v_reg_venta.id_cliente  := p_id_cliente;
        v_reg_venta.id_empleado := p_id_empleado;
        v_reg_venta.id_sucursal := p_id_sucursal;
        v_reg_venta.fecha       := SYSDATE;
        v_reg_venta.total       := v_precio_unitario * p_cantidad;

        INSERT INTO venta VALUES v_reg_venta;

        -- 9. Recorrer Lotes FEFO y Descontar Stock
        FOR r_lote IN c_lotes_fefo LOOP
            EXIT WHEN v_cant_pendiente = 0;

            IF r_lote.cantidad >= v_cant_pendiente THEN
                v_descuento_lote := v_cant_pendiente;
            ELSE
                v_descuento_lote := r_lote.cantidad;
            END IF;

            -- Poblar e Insertar Detalle de Venta con Trazabilidad del Descuento
            v_reg_detalle.id_venta             := v_reg_venta.id_venta;
            v_reg_detalle.id_lote              := r_lote.id_lote;
            v_reg_detalle.cantidad             := v_descuento_lote;
            v_reg_detalle.precio_normal        := v_precio_normal;
            v_reg_detalle.porcentaje_descuento := v_pct_descuento;
            v_reg_detalle.precio_final         := v_precio_unitario;
            v_reg_detalle.subtotal             := v_descuento_lote * v_precio_unitario;

            INSERT INTO detalle_venta VALUES v_reg_detalle;

            UPDATE lote_stock
            SET cantidad = cantidad - v_descuento_lote
            WHERE id_lote = r_lote.id_lote;

            v_cant_pendiente := v_cant_pendiente - v_descuento_lote;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Venta registrada exitosamente. ID Venta: ' || v_reg_venta.id_venta || 
                             ' | P. Normal: $' || v_precio_normal || 
                             ' | Desc: ' || v_pct_descuento || '%' ||
                             ' | Total Cobrado: $' || v_reg_venta.total);

    EXCEPTION
        WHEN e_cantidad_invalida THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('Error de Negocio: La cantidad ingresada (' || p_cantidad || ') debe ser mayor a cero.');

        WHEN e_cliente_no_existe THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('Error de Negocio: El cliente ID ' || p_id_cliente || ' no está registrado.');

        WHEN e_sucursal_no_existe THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('Error de Negocio: La sucursal ID ' || p_id_sucursal || ' no existe.');

        WHEN e_empleado_no_existe THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('Error de Negocio: El empleado ID ' || p_id_empleado || ' no está registrado.');

        WHEN e_empleado_sucursal_invalida THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('Error de Venta ò.ó: El empleado ID ' || p_id_empleado || ' no pertenece a la sucursal ID ' || p_id_sucursal || '.');

        WHEN e_stock_insuficiente THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('Error de Venta ó.ò: Sin stock disponible para medicamento ID ' || p_id_medicamento);

        WHEN OTHERS THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('Error inesperado en el paquete: ' || SQLERRM);
    END p_procesar_venta;

END pkg_ventas_farmacia;
/

-- 3. CUERPO DEL PAQUETE DE INVENTARIO Y PRECIOS

CREATE OR REPLACE PACKAGE BODY pkg_inventario_precios AS

    -- FUNCIÓN PRIVADA 2: Determina el porcentaje de descuento
    
    FUNCTION f_calcular_porcentaje_descuento (
        p_dias_vencimiento IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        IF p_dias_vencimiento <= 7 THEN
            RETURN 0.50;
        ELSIF p_dias_vencimiento <= 15 THEN
            RETURN 0.30;
        ELSIF p_dias_vencimiento <= 30 THEN
            RETURN 0.15;
        ELSE
            RETURN 0.00;
        END IF;
    END f_calcular_porcentaje_descuento;

    -- FUNCIÓN PÚBLICA 2: Invocable directamente en sentencias SQL
    
    FUNCTION f_calcular_precio_oferta (
        p_id_medicamento IN medicamento.id_medicamento%TYPE,
        p_precio_base    IN NUMBER
    ) RETURN NUMBER IS
        v_dias_minimos NUMBER;
        v_pct_descto   NUMBER := 0;
    BEGIN
        SELECT MIN(TRUNC(fecha_vencimiento) - TRUNC(SYSDATE))
        INTO v_dias_minimos
        FROM lote_stock
        WHERE id_medicamento = p_id_medicamento
          AND fecha_vencimiento >= TRUNC(SYSDATE)
          AND cantidad > 0;

        IF v_dias_minimos IS NOT NULL THEN
            v_pct_descto := f_calcular_porcentaje_descuento(v_dias_minimos);
        END IF;

        RETURN ROUND(p_precio_base * (1 - v_pct_descto));
    EXCEPTION
        WHEN OTHERS THEN
            RETURN p_precio_base;
    END f_calcular_precio_oferta;

    -- PROCEDIMIENTO PÚBLICO 2: Evalúa alertas por sucursal
    
    PROCEDURE p_evaluar_alertas_sucursal (
        p_id_sucursal IN sucursal.id_sucursal%TYPE DEFAULT NULL
    ) IS
        -- Registros personalizados
        TYPE r_datos_sucursal IS RECORD (
            id_sucursal sucursal.id_sucursal%TYPE,
            nombre      sucursal.nombre%TYPE
        );
        v_sucursal r_datos_sucursal;

        TYPE r_vencido IS RECORD (
            id_medicamento    medicamento.id_medicamento%TYPE,
            id_sucursal       lote_stock.id_sucursal%TYPE,
            nombre            medicamento.nombre%TYPE,
            cantidad          lote_stock.cantidad%TYPE,
            fecha_vencimiento lote_stock.fecha_vencimiento%TYPE
        );
        v_vencido r_vencido;

        TYPE r_stock IS RECORD (
            id_medicamento medicamento.id_medicamento%TYPE,
            nombre         medicamento.nombre%TYPE,
            total_cantidad NUMBER
        );
        v_stock_bajo r_stock;

        -- Registro basado en la tabla de Alertas
        v_reg_alerta alerta_inventario%ROWTYPE;

        -- VARRAYs locales con capacidad de 100 posiciones
        v_meds_criticos medicamentos_varray;
        v_meds_vencidos medicamentos_varray;

        -- Variable local para reutilizar la cadena formateada
        v_mensaje VARCHAR2(250);

        -- ACUMULADORES GLOBALES PARA EL RESUMEN FINAL
        v_total_vencidos_global NUMBER := 0;
        v_total_criticos_global NUMBER := 0;

        CURSOR c_sucursales IS
            SELECT id_sucursal, nombre
            FROM sucursal
            WHERE id_tipo = 1
              AND (p_id_sucursal IS NULL OR id_sucursal = p_id_sucursal);

        CURSOR c_vencido (p_suc NUMBER) IS
            SELECT m.id_medicamento,
                   l.id_sucursal,
                   m.nombre,
                   l.cantidad,
                   l.fecha_vencimiento
            FROM lote_stock l
            JOIN medicamento m ON l.id_medicamento = m.id_medicamento
            WHERE l.id_sucursal = p_suc
              AND l.fecha_vencimiento < TRUNC(SYSDATE);

        CURSOR c_stock_bajo (p_suc NUMBER) IS
            SELECT m.id_medicamento,
                   m.nombre,
                   SUM(l.cantidad) AS total_cantidad
            FROM lote_stock l
            JOIN medicamento m ON l.id_medicamento = m.id_medicamento
            WHERE l.id_sucursal = p_suc
              AND l.fecha_vencimiento >= TRUNC(SYSDATE)
            GROUP BY m.id_medicamento, m.nombre
            HAVING SUM(l.cantidad) <= 15;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== EVALUACIÓN DE ALERTAS DE INVENTARIO ===');

        OPEN c_sucursales;
        LOOP
            FETCH c_sucursales INTO v_sucursal;
            EXIT WHEN c_sucursales%NOTFOUND;

            v_meds_criticos := medicamentos_varray();
            v_meds_vencidos := medicamentos_varray();

            DBMS_OUTPUT.PUT_LINE('Revisando Sucursal ID: ' || v_sucursal.id_sucursal || ' - ' || v_sucursal.nombre);

            -- CASO 1: Procesar productos vencidos
            OPEN c_vencido(v_sucursal.id_sucursal);
            LOOP
                FETCH c_vencido INTO v_vencido;
                EXIT WHEN c_vencido%NOTFOUND;

                v_mensaje := 'VENCIDO: ' || v_vencido.nombre ||
                             ' (Cant: ' || v_vencido.cantidad ||
                             ' un.) F.Venc: ' || TO_CHAR(v_vencido.fecha_vencimiento, 'DD/MM/YYYY');

                -- Guardar en el VARRAY hasta su límite de 100
                IF v_meds_vencidos.COUNT < 100 THEN
                    v_meds_vencidos.EXTEND;
                    v_meds_vencidos(v_meds_vencidos.COUNT) := v_mensaje;
                END IF;

                -- Incrementar acumulador global de vencidos
                v_total_vencidos_global := v_total_vencidos_global + 1;

                v_reg_alerta.id_alerta      := seq_id_alerta_inventario.NEXTVAL;
                v_reg_alerta.id_sucursal    := v_sucursal.id_sucursal;
                v_reg_alerta.mensaje        := v_mensaje;
                v_reg_alerta.fecha_registro := SYSDATE;

                INSERT INTO alerta_inventario VALUES v_reg_alerta;
            END LOOP;
            CLOSE c_vencido;

            -- CASO 2: Procesar stock crítico
            OPEN c_stock_bajo(v_sucursal.id_sucursal);
            LOOP
                FETCH c_stock_bajo INTO v_stock_bajo;
                EXIT WHEN c_stock_bajo%NOTFOUND;

                v_mensaje := 'STOCK CRÍTICO: ' || v_stock_bajo.nombre ||
                             ' (Total disp: ' || v_stock_bajo.total_cantidad || ' un.)';

                -- Guardar en el VARRAY hasta su límite de 100
                IF v_meds_criticos.COUNT < 100 THEN
                    v_meds_criticos.EXTEND;
                    v_meds_criticos(v_meds_criticos.COUNT) := v_mensaje;
                END IF;

                -- Incrementar acumulador global de críticos
                v_total_criticos_global := v_total_criticos_global + 1;

                v_reg_alerta.id_alerta      := seq_id_alerta_inventario.NEXTVAL;
                v_reg_alerta.id_sucursal    := v_sucursal.id_sucursal;
                v_reg_alerta.mensaje        := v_mensaje;
                v_reg_alerta.fecha_registro := SYSDATE;

                INSERT INTO alerta_inventario VALUES v_reg_alerta;
            END LOOP;
            CLOSE c_stock_bajo;

            -- Salida por pantalla desde el VARRAY (Por sucursal)
            BEGIN
                IF v_meds_vencidos.COUNT = 0 THEN
                    RAISE e_sin_vencidos;
                ELSE
                    DBMS_OUTPUT.PUT_LINE(' -> Total productos vencidos (muestra en memoria): ' || v_meds_vencidos.COUNT);
                    FOR i IN 1..v_meds_vencidos.COUNT LOOP
                        DBMS_OUTPUT.PUT_LINE('    [Alerta Vencimiento ' || i || '] ' || v_meds_vencidos(i));
                    END LOOP;
                END IF;
            EXCEPTION
                WHEN e_sin_vencidos THEN
                    DBMS_OUTPUT.PUT_LINE(' -> No hay medicamentos vencidos en esta sucursal.');
            END;

            BEGIN
                IF v_meds_criticos.COUNT = 0 THEN
                    RAISE e_sin_problemas;
                ELSE
                    DBMS_OUTPUT.PUT_LINE(' -> Total productos en stock crítico (muestra en memoria): ' || v_meds_criticos.COUNT);
                    FOR i IN 1..v_meds_criticos.COUNT LOOP
                        DBMS_OUTPUT.PUT_LINE('    [Alerta Stock ' || i || '] ' || v_meds_criticos(i));
                    END LOOP;
                END IF;
            EXCEPTION
                WHEN e_sin_problemas THEN
                    DBMS_OUTPUT.PUT_LINE(' -> Todos los medicamentos vigentes superan el stock mínimo.');
            END;

            DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
        END LOOP;
        CLOSE c_sucursales;

        -- RESUMEN GLOBAL AL FINALIZAR EL RECORRIDO DE TODAS LAS SUCURSALES
        DBMS_OUTPUT.PUT_LINE('==================================================');
        DBMS_OUTPUT.PUT_LINE(' RESUMEN GLOBAL DE ALERTAS (TODAS LAS SUCURSALES)');
        DBMS_OUTPUT.PUT_LINE('Total general de eventos de medicamentos vencidos: ' || v_total_vencidos_global);
        DBMS_OUTPUT.PUT_LINE('Total general de eventos de stock crítico:       ' || v_total_criticos_global);
        DBMS_OUTPUT.PUT_LINE('==================================================');

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Error en evaluación de inventario: ' || SQLERRM);
    END p_evaluar_alertas_sucursal;

    -- PROCEDIMIENTO PÚBLICO 3: Genera reporte de ofertas
    
    PROCEDURE p_generar_ofertas_descuento IS
        v_ofertas_list medicamentos_varray := medicamentos_varray();
        v_pct_descto NUMBER;
        v_precio_ofr NUMBER;
        v_linea      VARCHAR2(250);

        CURSOR c_lotes_proximos IS
            SELECT s.nombre AS sucursal,
                   m.id_medicamento,
                   m.nombre AS medicamento,
                   m.precio AS precio_normal,
                   l.cantidad,
                   l.fecha_vencimiento,
                   TRUNC(l.fecha_vencimiento) - TRUNC(SYSDATE) AS dias_restantes
            FROM lote_stock l
            JOIN medicamento m ON l.id_medicamento = m.id_medicamento
            JOIN sucursal s ON l.id_sucursal = s.id_sucursal
            WHERE l.fecha_vencimiento BETWEEN TRUNC(SYSDATE) AND TRUNC(SYSDATE) + 30
              AND l.cantidad > 0
            ORDER BY l.fecha_vencimiento ASC;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== INFORME GLOBAL DE MEDICAMENTOS EN OFERTA ===');

        FOR r_lote IN c_lotes_proximos LOOP
            v_pct_descto := f_calcular_porcentaje_descuento(r_lote.dias_restantes);
            v_precio_ofr := ROUND(r_lote.precio_normal * (1 - v_pct_descto));

            v_linea := 'Sucursal: ' || r_lote.sucursal ||
                       ' | Med: ' || r_lote.medicamento ||
                       ' | Días p/Vencer: ' || r_lote.dias_restantes ||
                       ' | P. Normal: $' || r_lote.precio_normal ||
                       ' | Desc: ' || (v_pct_descto * 100) || '%' ||
                       ' | P. Oferta: $' || v_precio_ofr;

            IF v_ofertas_list.COUNT < 100 THEN
                v_ofertas_list.EXTEND;
                v_ofertas_list(v_ofertas_list.COUNT) := v_linea;
            END IF;
        END LOOP;

        IF v_ofertas_list.COUNT = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No hay productos próximos a vencer en los siguientes 30 días.');
        ELSE
            FOR i IN 1..v_ofertas_list.COUNT LOOP
                DBMS_OUTPUT.PUT_LINE(v_ofertas_list(i));
            END LOOP;
            DBMS_OUTPUT.PUT_LINE('Total de lotes en liquidación: ' || v_ofertas_list.COUNT);
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Error al generar ofertas: ' || SQLERRM);
    END p_generar_ofertas_descuento;

END pkg_inventario_precios;
/

-- 4. TRIGGERS DE AUDITORÍA (Implementan RECORD %ROWTYPE)

-- Trigger 1 (A nivel de FILA): Audita cambios directos en lote_stock
CREATE OR REPLACE TRIGGER trg_audit_stock_fila
AFTER UPDATE OF cantidad ON lote_stock
FOR EACH ROW
DECLARE
    v_reg_audit auditoria_stock%ROWTYPE;
BEGIN
    v_reg_audit.id_auditoria      := seq_id_auditoria.NEXTVAL;
    v_reg_audit.id_lote           := :OLD.id_lote;
    v_reg_audit.cantidad_anterior := :OLD.cantidad;
    v_reg_audit.cantidad_nueva    := :NEW.cantidad;
    v_reg_audit.id_empleado       := pkg_ventas_farmacia.g_id_empleado_actual;
    v_reg_audit.fecha_operacion   := SYSDATE;

    INSERT INTO auditoria_stock VALUES v_reg_audit;
END;
/

-- Trigger 2 (A nivel de SENTENCIA): Audita inserciones en venta
CREATE OR REPLACE TRIGGER trg_audit_venta_sentencia
AFTER INSERT ON venta
DECLARE
    v_reg_log auditoria_operaciones%ROWTYPE;
BEGIN
    v_reg_log.id_log      := seq_id_log.NEXTVAL;
    v_reg_log.operacion   := 'Registro de transacción de venta en tabla VENTA';
    v_reg_log.id_empleado := pkg_ventas_farmacia.g_id_empleado_actual;
    v_reg_log.fecha       := SYSDATE;

    INSERT INTO auditoria_operaciones VALUES v_reg_log;
END;
/

-- 5. LLAMADAS DE EJECUCIÓN Y VERIFICACIÓN

-- Llamada 1: Venta de producto (Aplica descuento dinámico y persiste en VENTA y DETALLE_VENTA)

-- Medicamento no disponible (VENCIDO):
BEGIN
    pkg_ventas_farmacia.p_procesar_venta(
        p_id_cliente     => 7001,
        p_id_empleado    => 6003,
        p_id_sucursal    => 1001,
        p_id_medicamento => 100001,
        p_cantidad       => 2
    );
END;
/

-- Medicamento no disponible (SIN STOCK):
BEGIN
    pkg_ventas_farmacia.p_procesar_venta(
        p_id_cliente     => 7001,
        p_id_empleado    => 6003,
        p_id_sucursal    => 1001,
        p_id_medicamento => 100009,
        p_cantidad       => 1
    );
END;
/

-- Medicamento disponible: (NOTA: Cambiar ID de cliente, de empleado y de sucursal para jugar con las validaciones)
BEGIN
    pkg_ventas_farmacia.p_procesar_venta(
        p_id_cliente     => 7001,
        p_id_empleado    => 6016,
        p_id_sucursal    => 2001,
        p_id_medicamento => 100009,
        p_cantidad       => 1
    );
END;
/

-- Medicamento disponible (POR VENCER):

BEGIN
    pkg_ventas_farmacia.p_procesar_venta(
        p_id_cliente     => 7001,
        p_id_empleado    => 6003,
        p_id_sucursal    => 1001,
        p_id_medicamento => 100042,
        p_cantidad       => 1
    );
END;
/

-- Llamada 2: Evaluación de alertas por sucursal
-- Evalúa una farmacia en particular
BEGIN
    pkg_inventario_precios.p_evaluar_alertas_sucursal(p_id_sucursal => 1001);
END;
/
-- Evalúa todas las farmacias
BEGIN
    pkg_inventario_precios.p_evaluar_alertas_sucursal();
END;
/

-- Llamada 3: Generación de ofertas global (Sin parámetros)
BEGIN
    pkg_inventario_precios.p_generar_ofertas_descuento;
END;
/

-- Llamada 4: Ventas de una sucursal:
BEGIN
    DBMS_OUTPUT.PUT_LINE('Total de ventas del día: $' || pkg_ventas_farmacia.f_obtener_total_ventas_dia(1001));
END;
/

-- Consultas de verificación de datos guardados
SELECT * FROM venta ORDER BY id_venta DESC;
SELECT * FROM detalle_venta ORDER BY id_venta DESC;
-- Para revisar el stock actual
SELECT * FROM lote_stock;
-- Revisa cambios en niveles de stock con ventas (Triggers)
SELECT * FROM auditoria_stock ORDER BY id_auditoria DESC;
SELECT * FROM auditoria_operaciones ORDER BY id_log DESC;