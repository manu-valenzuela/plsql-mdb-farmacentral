/*
* Evaluación Final Transversal de Taller de Base de Datos (BDY1103), DuocUC.
* Profesor:	    Don Jorge Zúñiga.
* Caso: 	    FarmaCentral: Una farmacia que contrata estudiantes para ordenar su BDD.
* Integrantes: 	Alberto Conejeros, W. Franco Rodríguez y Manu Valenzuela (36 ¬¬).

* Componentes:
 
* 1. pkg_ventas_farmacia
    * p_procesar_venta (Procedimiento público con parámetros): Procesa regla de inventario (fefo), validaciones y trazabilidad en el detalle.
    * f_obtener_total_ventas_dia (Función pública con parámetros): Retorna el monto acumulado de ventas diarias para una sucursal específica.
    * f_validar_stock_suficiente (Función privada con parámetros): Verifica stock vigente antes de permitir la venta.
      El precio de cada lote vendido se calcula con las funciones públicas de pkg_inventario_precios.

* 2. pkg_inventario_precios
    * p_evaluar_alertas_sucursal (Procedimiento público con parámetros): Detecta, registra e imprime alertas de stock crítico/vencido.
    * p_generar_ofertas_descuento (Procedimiento público sin parámetros): Genera liquidación para los lotes por vencer en los siguientes 30 días.
    * f_calcular_porcentaje_descuento (Función pública con parámetros): Define el porcentaje de rebaja según el vencimiento del lote.
    * f_calcular_precio_oferta (Función pública con parámetros): Calcula el precio final rebajado de un lote.
    * f_contar_lotes_vencidos (Función pública sin parámetros): Cuenta los lotes vencidos con unidades en las farmacias.
    * p_exportar_alertas_mongo (Procedimiento público con parámetros): Exporta las alertas del día como documentos para MongoDB.
    * f_existe_alerta (Función privada con parámetros): Evita registrar dos veces la misma alerta en el día.

* Reparto entre motores (Evaluación Transversal):
    * Oracle es la fuente de verdad: ventas FEFO, descuentos, stock, triggers y claves foráneas. También detecta las alertas.
    * MongoDB lleva el seguimiento de las alertas que Oracle exporta (ver farmaCentral.mongodb.js).

* 3. TRIGGERS DE AUDITORÍA Y CONTROL
    * trg_audit_stock_fila (fila): Registra cada ingreso, cambio o retiro de un lote, con su motivo (VENTA o AJUSTE).
    * trg_control_venta_sentencia (sentencia): Bloquea cualquier DELETE sobre 'venta' con RAISE_APPLICATION_ERROR.
    
* 4. LLAMADAS
    * Llamadas de variados sabores.
*/

SET SERVEROUTPUT ON FORMAT WRAPPED;   -- WRAPPED conserva la sangría de la exportación a MongoDB
--Para fechas que no tienen nada que ocultar.
ALTER SESSION SET NLS_DATE_FORMAT = 'DD/MM/YYYY HH24:MI:SS';

-- 1. ESPECIFICACIÓN DE PAQUETES (Referencias cruzadas permitidas)

CREATE OR REPLACE PACKAGE pkg_ventas_farmacia AS

    -- Variable global para almacenar el empleado actual de la transacción
    g_id_empleado_actual empleado.id_empleado%TYPE := NULL;
    -- motivo del cambio de stock: la venta lo deja en VENTA y el trigger lo lee; si nadie lo llena, es un AJUSTE
    g_motivo VARCHAR2(20) := NULL;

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
    e_sin_alertas_exportar EXCEPTION;

    PROCEDURE p_evaluar_alertas_sucursal (
        p_id_sucursal IN sucursal.id_sucursal%TYPE DEFAULT NULL
    );

    PROCEDURE p_generar_ofertas_descuento;

    -- Regla de descuento por vencimiento (única fuente de la regla)
    FUNCTION f_calcular_porcentaje_descuento (
        p_fecha_vencimiento IN DATE
    ) RETURN NUMBER;

    -- Precio de oferta de un lote según su fecha de vencimiento
    FUNCTION f_calcular_precio_oferta (
        p_precio_base       IN NUMBER,
        p_fecha_vencimiento IN DATE
    ) RETURN NUMBER;

    -- Cantidad de lotes vencidos con unidades en las farmacias (sin parámetros)
    FUNCTION f_contar_lotes_vencidos RETURN NUMBER;

    -- Exporta las alertas registradas en una fecha como documentos para MongoDB
    PROCEDURE p_exportar_alertas_mongo (
        p_fecha IN DATE DEFAULT SYSDATE
    );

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
          AND fecha >= TRUNC(p_fecha)
          AND fecha <  TRUNC(p_fecha) + 1;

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
        v_suc_empleado        empleado.id_sucursal%TYPE;
        v_precio_normal       medicamento.precio%TYPE;
        v_precio_unitario     medicamento.precio%TYPE;
        v_pct_descuento       NUMBER := 0;
        v_cant_pendiente      NUMBER := p_cantidad;
        v_descuento_lote      NUMBER := 0;
        v_total_venta         NUMBER := 0;

        -- Declaración de Registros basados en %ROWTYPE
        v_reg_venta   venta%ROWTYPE;
        v_reg_detalle detalle_venta%ROWTYPE;

        -- FOR UPDATE bloquea los lotes hasta terminar la transacción,
        -- así dos ventas simultáneas no descuentan el mismo stock
        CURSOR c_lotes_fefo IS
            SELECT id_lote, cantidad, fecha_vencimiento
            FROM lote_stock
            WHERE id_sucursal = p_id_sucursal
              AND id_medicamento = p_id_medicamento
              AND fecha_vencimiento >= TRUNC(SYSDATE)
              AND cantidad > 0
            ORDER BY fecha_vencimiento ASC
            FOR UPDATE OF cantidad;

    BEGIN
        -- Punto de retorno: un error deshace solo esta venta, no lo que haya hecho quien llama
        SAVEPOINT sp_inicio_venta;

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

        -- 4. Validar Existencia de Empleado y que pertenezca a la sucursal (una sola consulta)
        BEGIN
            SELECT id_sucursal INTO v_suc_empleado
            FROM empleado
            WHERE id_empleado = p_id_empleado;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE e_empleado_no_existe;
        END;

        IF v_suc_empleado <> p_id_sucursal THEN
            RAISE e_empleado_sucursal_invalida;
        END IF;

        -- 5. Asignar empleado a variable global para auditores
        g_id_empleado_actual := p_id_empleado;
        g_motivo             := 'VENTA';   -- así el trigger sabe que este descuento de stock es por una venta

        -- 6. Validar Stock Vigente
        IF NOT f_validar_stock_suficiente(p_id_sucursal, p_id_medicamento, p_cantidad) THEN
            RAISE e_stock_insuficiente;
        END IF;

        -- 7. Obtener precio base (el descuento se calcula por lote en el paso 9)
        SELECT precio INTO v_precio_normal
        FROM medicamento
        WHERE id_medicamento = p_id_medicamento;

        -- 8. Poblar e Insertar Cabecera de Venta (el total se actualiza al final)
        v_reg_venta.id_venta    := seq_id_venta.NEXTVAL;
        v_reg_venta.id_cliente  := p_id_cliente;
        v_reg_venta.id_empleado := p_id_empleado;
        v_reg_venta.id_sucursal := p_id_sucursal;
        v_reg_venta.fecha       := SYSDATE;
        v_reg_venta.total       := 0;

        INSERT INTO venta VALUES v_reg_venta;

        DBMS_OUTPUT.PUT_LINE('Procesando venta ID: ' || v_reg_venta.id_venta ||
                             ' | P. Normal: $' || v_precio_normal);

        -- 9. Recorrer Lotes FEFO, aplicar el descuento de cada lote y descontar stock
        FOR r_lote IN c_lotes_fefo LOOP
            EXIT WHEN v_cant_pendiente = 0;

            IF r_lote.cantidad >= v_cant_pendiente THEN
                v_descuento_lote := v_cant_pendiente;
            ELSE
                v_descuento_lote := r_lote.cantidad;
            END IF;

            -- Descuento según el vencimiento de este lote (regla en pkg_inventario_precios)
            v_pct_descuento   := pkg_inventario_precios.f_calcular_porcentaje_descuento(r_lote.fecha_vencimiento) * 100;
            v_precio_unitario := pkg_inventario_precios.f_calcular_precio_oferta(v_precio_normal, r_lote.fecha_vencimiento);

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

            v_total_venta    := v_total_venta + v_reg_detalle.subtotal;
            v_cant_pendiente := v_cant_pendiente - v_descuento_lote;

            DBMS_OUTPUT.PUT_LINE('   Lote ' || r_lote.id_lote || ': ' || v_descuento_lote || ' un.' ||
                                 ' | Desc: ' || v_pct_descuento || '%' ||
                                 ' | P. Final: $' || v_precio_unitario);
        END LOOP;

        -- Resguardo: si otra venta tomó el stock entre la validación y el bloqueo
        IF v_cant_pendiente > 0 THEN
            RAISE e_stock_insuficiente;
        END IF;

        -- 10. Total real de la venta (suma de los subtotales por lote)
        UPDATE venta SET total = v_total_venta WHERE id_venta = v_reg_venta.id_venta;

        DBMS_OUTPUT.PUT_LINE('Venta registrada exitosamente. Total Cobrado: $' || v_total_venta);

        -- 11. Liberar el empleado para que no quede asignado a cambios posteriores
        g_id_empleado_actual := NULL;
        g_motivo             := NULL;      -- lo mismo con el motivo: el siguiente cambio no tiene por qué ser una venta

    EXCEPTION
        WHEN e_cantidad_invalida THEN
            ROLLBACK TO sp_inicio_venta;
            g_id_empleado_actual := NULL;
            g_motivo             := NULL;
            DBMS_OUTPUT.PUT_LINE('Error de Negocio: La cantidad ingresada (' || p_cantidad || ') debe ser mayor a cero.');

        WHEN e_cliente_no_existe THEN
            ROLLBACK TO sp_inicio_venta;
            g_id_empleado_actual := NULL;
            g_motivo             := NULL;
            DBMS_OUTPUT.PUT_LINE('Error de Negocio: El cliente ID ' || p_id_cliente || ' no está registrado.');

        WHEN e_sucursal_no_existe THEN
            ROLLBACK TO sp_inicio_venta;
            g_id_empleado_actual := NULL;
            g_motivo             := NULL;
            DBMS_OUTPUT.PUT_LINE('Error de Negocio: La sucursal ID ' || p_id_sucursal || ' no existe.');

        WHEN e_empleado_no_existe THEN
            ROLLBACK TO sp_inicio_venta;
            g_id_empleado_actual := NULL;
            g_motivo             := NULL;
            DBMS_OUTPUT.PUT_LINE('Error de Negocio: El empleado ID ' || p_id_empleado || ' no está registrado.');

        WHEN e_empleado_sucursal_invalida THEN
            ROLLBACK TO sp_inicio_venta;
            g_id_empleado_actual := NULL;
            g_motivo             := NULL;
            DBMS_OUTPUT.PUT_LINE('Error de Venta ò.ó: El empleado ID ' || p_id_empleado || ' no pertenece a la sucursal ID ' || p_id_sucursal || '.');

        WHEN e_stock_insuficiente THEN
            ROLLBACK TO sp_inicio_venta;
            g_id_empleado_actual := NULL;
            g_motivo             := NULL;
            DBMS_OUTPUT.PUT_LINE('Error de Venta ó.ò: Sin stock disponible para medicamento ID ' || p_id_medicamento);

        WHEN OTHERS THEN
            ROLLBACK TO sp_inicio_venta;
            g_id_empleado_actual := NULL;
            g_motivo             := NULL;
            DBMS_OUTPUT.PUT_LINE('Error inesperado en el paquete: ' || SQLERRM);
    END p_procesar_venta;

END pkg_ventas_farmacia;
/

-- 3. CUERPO DEL PAQUETE DE INVENTARIO Y PRECIOS

CREATE OR REPLACE PACKAGE BODY pkg_inventario_precios AS

    -- FUNCIÓN PRIVADA 2: Indica si la alerta ya se registró hoy (evita duplicados al reevaluar).
    -- Compara tipo, sucursal, medicamento y lote; no el texto, que cambia si cambia la cantidad.

    FUNCTION f_existe_alerta (
        p_id_sucursal    IN sucursal.id_sucursal%TYPE,
        p_tipo           IN alerta_inventario.tipo%TYPE,
        p_id_medicamento IN medicamento.id_medicamento%TYPE,
        p_id_lote        IN lote_stock.id_lote%TYPE
    ) RETURN BOOLEAN IS
        v_cantidad NUMBER := 0;
    BEGIN
        SELECT COUNT(*)
        INTO v_cantidad
        FROM alerta_inventario
        WHERE id_sucursal = p_id_sucursal
          AND tipo = p_tipo
          AND id_medicamento = p_id_medicamento
          AND NVL(id_lote, 0) = NVL(p_id_lote, 0)
          AND fecha_registro >= TRUNC(SYSDATE);

        RETURN (v_cantidad > 0);
    END f_existe_alerta;

    -- FUNCIÓN PÚBLICA 2: Porcentaje de descuento según días para vencer (única fuente de la regla)

    FUNCTION f_calcular_porcentaje_descuento (
        p_fecha_vencimiento IN DATE
    ) RETURN NUMBER IS
        v_dias_vencimiento NUMBER := TRUNC(p_fecha_vencimiento) - TRUNC(SYSDATE);
    BEGIN
        IF v_dias_vencimiento <= 7 THEN
            RETURN 0.50;
        ELSIF v_dias_vencimiento <= 15 THEN
            RETURN 0.30;
        ELSIF v_dias_vencimiento <= 30 THEN
            RETURN 0.15;
        ELSE
            RETURN 0.00;
        END IF;
    END f_calcular_porcentaje_descuento;

    -- FUNCIÓN PÚBLICA 3: Precio de oferta de un lote. Invocable directamente en sentencias SQL

    FUNCTION f_calcular_precio_oferta (
        p_precio_base       IN NUMBER,
        p_fecha_vencimiento IN DATE
    ) RETURN NUMBER IS
    BEGIN
        RETURN ROUND(p_precio_base * (1 - f_calcular_porcentaje_descuento(p_fecha_vencimiento)));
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
            fecha_vencimiento lote_stock.fecha_vencimiento%TYPE,
            id_lote           lote_stock.id_lote%TYPE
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
        v_total_omitidas        NUMBER := 0;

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
                   l.fecha_vencimiento,
                   l.id_lote
            FROM lote_stock l
            JOIN medicamento m ON l.id_medicamento = m.id_medicamento
            WHERE l.id_sucursal = p_suc
              AND l.fecha_vencimiento < TRUNC(SYSDATE)
              AND l.cantidad > 0;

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

                -- Registrar solo si no se registró hoy (función privada)
                IF f_existe_alerta(v_sucursal.id_sucursal, 'VENCIDO', v_vencido.id_medicamento, v_vencido.id_lote) THEN
                    v_total_omitidas := v_total_omitidas + 1;
                ELSE
                    v_reg_alerta.id_alerta      := seq_id_alerta_inventario.NEXTVAL;
                    v_reg_alerta.id_sucursal    := v_sucursal.id_sucursal;
                    v_reg_alerta.mensaje        := v_mensaje;
                    v_reg_alerta.fecha_registro := SYSDATE;
                    v_reg_alerta.tipo           := 'VENCIDO';
                    v_reg_alerta.id_medicamento := v_vencido.id_medicamento;
                    v_reg_alerta.id_lote        := v_vencido.id_lote;
                    v_reg_alerta.cantidad       := v_vencido.cantidad;

                    INSERT INTO alerta_inventario VALUES v_reg_alerta;
                END IF;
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

                -- Registrar solo si no se registró hoy (función privada)
                IF f_existe_alerta(v_sucursal.id_sucursal, 'STOCK_CRITICO', v_stock_bajo.id_medicamento, NULL) THEN
                    v_total_omitidas := v_total_omitidas + 1;
                ELSE
                    v_reg_alerta.id_alerta      := seq_id_alerta_inventario.NEXTVAL;
                    v_reg_alerta.id_sucursal    := v_sucursal.id_sucursal;
                    v_reg_alerta.mensaje        := v_mensaje;
                    v_reg_alerta.fecha_registro := SYSDATE;
                    v_reg_alerta.tipo           := 'STOCK_CRITICO';
                    v_reg_alerta.id_medicamento := v_stock_bajo.id_medicamento;
                    v_reg_alerta.id_lote        := NULL;
                    v_reg_alerta.cantidad       := v_stock_bajo.total_cantidad;

                    INSERT INTO alerta_inventario VALUES v_reg_alerta;
                END IF;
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
        DBMS_OUTPUT.PUT_LINE('Alertas no registradas (ya existían hoy):        ' || v_total_omitidas);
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
            v_pct_descto := f_calcular_porcentaje_descuento(r_lote.fecha_vencimiento);
            v_precio_ofr := f_calcular_precio_oferta(r_lote.precio_normal, r_lote.fecha_vencimiento);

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

    -- FUNCIÓN PÚBLICA 4: Sin parámetros. Invocable en SQL (SELECT ... FROM dual) y desde otros programas

    FUNCTION f_contar_lotes_vencidos RETURN NUMBER IS
        v_total NUMBER := 0;
    BEGIN
        SELECT COUNT(*)
        INTO v_total
        FROM lote_stock l
        JOIN sucursal s ON s.id_sucursal = l.id_sucursal
        WHERE s.id_tipo = 1
          AND l.fecha_vencimiento < TRUNC(SYSDATE)
          AND l.cantidad > 0;

        RETURN v_total;
    END f_contar_lotes_vencidos;

    -- PROCEDIMIENTO PÚBLICO 4: Exporta las alertas de una fecha como documentos para MongoDB.
    -- Imprime un insertMany listo para pegar en farmaCentral.mongodb.js. Cada documento lleva
    -- la sucursal y el medicamento embebidos, y el arreglo 'bodegas' con el stock disponible
    -- para reponer (loop anidado con un segundo cursor con parámetro).

    PROCEDURE p_exportar_alertas_mongo (
        p_fecha IN DATE DEFAULT SYSDATE
    ) IS
        v_total_alertas NUMBER := 0;
        v_hoy           VARCHAR2(10) := TO_CHAR(SYSDATE, 'YYYY-MM-DD');

        CURSOR c_alertas (p_dia DATE) IS
            SELECT a.id_alerta,
                   a.tipo,
                   a.fecha_registro,
                   a.cantidad,
                   a.id_lote,
                   s.id_sucursal,
                   s.nombre AS sucursal,
                   m.id_medicamento,
                   m.nombre AS medicamento
            FROM alerta_inventario a
            JOIN sucursal s ON s.id_sucursal = a.id_sucursal
            JOIN medicamento m ON m.id_medicamento = a.id_medicamento
            WHERE a.fecha_registro >= TRUNC(p_dia)
              AND a.fecha_registro <  TRUNC(p_dia) + 1
            ORDER BY a.id_alerta;

        CURSOR c_bodegas (p_id_medicamento NUMBER) IS
            SELECT s.id_sucursal,
                   s.nombre,
                   l.id_lote,
                   l.cantidad,
                   l.fecha_vencimiento
            FROM lote_stock l
            JOIN sucursal s ON s.id_sucursal = l.id_sucursal
            WHERE s.id_tipo = 2
              AND l.id_medicamento = p_id_medicamento
              AND l.fecha_vencimiento >= TRUNC(SYSDATE)
              AND l.cantidad > 0
            ORDER BY l.fecha_vencimiento ASC;

    BEGIN
        SELECT COUNT(*)
        INTO v_total_alertas
        FROM alerta_inventario
        WHERE fecha_registro >= TRUNC(p_fecha)
          AND fecha_registro <  TRUNC(p_fecha) + 1;

        IF v_total_alertas = 0 THEN
            RAISE e_sin_alertas_exportar;
        END IF;

        DBMS_OUTPUT.PUT_LINE('// Exportado desde Oracle con pkg_inventario_precios.p_exportar_alertas_mongo el ' || TO_CHAR(SYSDATE, 'DD-MM-YYYY') || '.');
        DBMS_OUTPUT.PUT_LINE('// Alertas exportadas: ' || v_total_alertas || '. Lotes vencidos con unidades en farmacias: ' || f_contar_lotes_vencidos || '.');
        DBMS_OUTPUT.PUT_LINE('db.alertas_inventario.insertMany([');

        FOR r_alerta IN c_alertas(p_fecha) LOOP
            DBMS_OUTPUT.PUT_LINE('  { _id: ' || r_alerta.id_alerta ||
                                 ', tipo: "' || r_alerta.tipo || '"' ||
                                 ', fecha_registro: new Date("' || TO_CHAR(r_alerta.fecha_registro, 'YYYY-MM-DD') || '"),   // ' ||
                                 TO_CHAR(r_alerta.fecha_registro, 'DD-MM-YYYY'));
            DBMS_OUTPUT.PUT_LINE('    sucursal: { _id: ' || r_alerta.id_sucursal || ', nombre: "' || r_alerta.sucursal || '" },');
            DBMS_OUTPUT.PUT_LINE('    medicamento: { _id: ' || r_alerta.id_medicamento || ', nombre: "' || r_alerta.medicamento || '" },');
            DBMS_OUTPUT.PUT_LINE('    cantidad: ' || r_alerta.cantidad ||
                                 CASE WHEN r_alerta.id_lote IS NOT NULL THEN ', id_lote: ' || r_alerta.id_lote END || ',');
            DBMS_OUTPUT.PUT_LINE('    bodegas: [');

            -- Loop anidado: stock de bodega disponible para el medicamento de la alerta
            FOR r_bodega IN c_bodegas(r_alerta.id_medicamento) LOOP
                DBMS_OUTPUT.PUT_LINE('      { _id: ' || r_bodega.id_sucursal ||
                                     ', nombre: "' || r_bodega.nombre || '"' ||
                                     ', id_lote: ' || r_bodega.id_lote ||
                                     ', cantidad: ' || r_bodega.cantidad ||
                                     ', vence: new Date("' || TO_CHAR(r_bodega.fecha_vencimiento, 'YYYY-MM-DD') || '") },   // ' ||
                                     TO_CHAR(r_bodega.fecha_vencimiento, 'DD-MM-YYYY'));
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('    ],');
            DBMS_OUTPUT.PUT_LINE('    estado: "pendiente",');
            DBMS_OUTPUT.PUT_LINE('    historial: [ { fecha: new Date("' || v_hoy || '"), evento: "Exportada desde Oracle" } ] },');
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(']);');

    EXCEPTION
        WHEN e_sin_alertas_exportar THEN
            DBMS_OUTPUT.PUT_LINE('// No hay alertas registradas el ' || TO_CHAR(p_fecha, 'DD-MM-YYYY') || ' para exportar.');
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Error al exportar alertas: ' || SQLERRM);
    END p_exportar_alertas_mongo;

END pkg_inventario_precios;
/

-- 4. TRIGGERS DE AUDITORÍA Y CONTROL (Implementan RECORD %ROWTYPE)

-- Trigger 1 (A nivel de FILA): audita todo lo que le pasa a un lote, no solo los cambios de cantidad
CREATE OR REPLACE TRIGGER trg_audit_stock_fila
AFTER INSERT OR UPDATE OF cantidad OR DELETE ON lote_stock   -- antes solo miraba UPDATE: una reposición con lote nuevo o un lote retirado no quedaban registrados
FOR EACH ROW
DECLARE
    v_reg_audit auditoria_stock%ROWTYPE;
BEGIN
    v_reg_audit.id_auditoria := seq_id_auditoria.NEXTVAL;

    -- con :OLD y :NEW se sabe qué pasó: en un INSERT no hay :OLD y en un DELETE no hay :NEW
    IF :OLD.id_lote IS NULL THEN
        v_reg_audit.tipo_movimiento   := 'INGRESO';           -- llega un lote nuevo, por ejemplo una reposición desde bodega
        v_reg_audit.id_lote           := :NEW.id_lote;        -- en un INSERT no hay :OLD, el lote recién existe
        v_reg_audit.cantidad_anterior := 0;
        v_reg_audit.cantidad_nueva    := :NEW.cantidad;
    ELSIF :NEW.id_lote IS NOT NULL THEN
        v_reg_audit.tipo_movimiento   := 'CAMBIO';            -- una venta o un ajuste cambió la cantidad
        v_reg_audit.id_lote           := :OLD.id_lote;
        v_reg_audit.cantidad_anterior := :OLD.cantidad;
        v_reg_audit.cantidad_nueva    := :NEW.cantidad;
    ELSE
        v_reg_audit.tipo_movimiento   := 'RETIRO';            -- el lote se sacó del inventario, por ejemplo por vencido
        v_reg_audit.id_lote           := :OLD.id_lote;        -- en un DELETE no hay :NEW, el lote ya no está
        v_reg_audit.cantidad_anterior := :OLD.cantidad;
        v_reg_audit.cantidad_nueva    := 0;
    END IF;

    -- si el cambio no viene de p_procesar_venta, el motivo queda como AJUSTE y el empleado queda vacío
    v_reg_audit.motivo            := NVL(pkg_ventas_farmacia.g_motivo, 'AJUSTE');
    v_reg_audit.id_empleado       := pkg_ventas_farmacia.g_id_empleado_actual;
    v_reg_audit.fecha_operacion   := SYSDATE;

    INSERT INTO auditoria_stock VALUES v_reg_audit;
END;
/

-- Trigger 2 (A nivel de SENTENCIA): las ventas no se borran
CREATE OR REPLACE TRIGGER trg_control_venta_sentencia
BEFORE DELETE ON venta   -- antes registraba cada INSERT en venta, pero eso ya lo dice la propia tabla venta y no sabía qué venta era
BEGIN
    -- es de sentencia porque la regla no depende de las filas: se bloquea el DELETE completo, borre una venta o cien
    -- una venta con su detalle y su auditoría es historia del negocio: si hay un error, se corrige con otra operación, no borrando
    RAISE_APPLICATION_ERROR(-20001, 'Las ventas no se eliminan: corrija la venta con otra operación.');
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

-- Llamada 2.1: Exportación de las alertas del día a MongoDB (copiar la salida en farmaCentral.mongodb.js)
BEGIN
    pkg_inventario_precios.p_exportar_alertas_mongo;
END;
/

-- Llamada 2.2: Función sin parámetros usada en una sentencia SQL
SELECT pkg_inventario_precios.f_contar_lotes_vencidos AS lotes_vencidos_en_farmacias FROM dual;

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

-- Llamada 5: Triggers. Movimientos de stock que no vienen de una venta
-- Reposición manual: llega un lote nuevo de Metamizol desde Bodega Central Nos (el trigger lo anota como INGRESO / AJUSTE)
INSERT INTO lote_stock VALUES (900000000000046, 100017, 1001, 50, TRUNC(SYSDATE), DATE '2027-09-01');
-- La bodega descuenta esas 50 unidades de su lote (CAMBIO / AJUSTE, sin empleado porque no es una venta)
UPDATE lote_stock SET cantidad = cantidad - 50 WHERE id_lote = 900000000000034;
-- Se retira el lote vencido de prueba (RETIRO / AJUSTE); su historial queda aunque el lote ya no exista
DELETE FROM lote_stock WHERE id_lote = 900000000000045;

-- Llamada 6: Trigger de sentencia. Intentar borrar una venta: debe fallar con ORA-20001 y la venta sigue ahí
DELETE FROM venta WHERE id_venta = 500001;

-- Consultas de verificación de datos guardados
SELECT * FROM venta ORDER BY id_venta DESC;
SELECT * FROM detalle_venta ORDER BY id_venta DESC;
-- Para revisar el stock actual
SELECT * FROM lote_stock;
-- Revisa los movimientos de stock, por venta o por ajuste (Triggers)
SELECT * FROM auditoria_stock ORDER BY id_auditoria DESC;
SELECT * FROM auditoria_operaciones ORDER BY id_log DESC;