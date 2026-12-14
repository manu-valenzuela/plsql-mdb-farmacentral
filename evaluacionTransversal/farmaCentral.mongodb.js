// =====================================================================
// FARMA CENTRAL EN MONGODB
// farmaCentral.mongodb.js
//
// Evaluación Final Transversal, BDY1103 Taller de Base de Datos (Duoc UC).
//
// Reparto entre motores:
//   - Oracle es la fuente de verdad: ventas FEFO, descuentos, stock, triggers y
//     claves foráneas. Además DETECTA las alertas (p_evaluar_alertas_sucursal)
//     y las EXPORTA como documentos (p_exportar_alertas_mongo).
//   - MongoDB lleva el SEGUIMIENTO de esas alertas: qué se decidió, qué bodega
//     repone y cuándo se recibió. Nunca modifica stock; el movimiento real de
//     unidades se registra en Oracle.
//
// Colecciones:
//   - alertas_inventario     : una alerta por documento, con la sucursal y el medicamento
//                              EMBEBIDOS y dos arreglos: 'bodegas' (stock disponible para
//                              reponer, calculado por Oracle) e 'historial' (eventos de gestión).
//   - solicitudes_reposicion : cola de trabajo de las bodegas. Cada solicitud REFERENCIA
//                              su alerta por id_alerta. Va en colección aparte porque la lee
//                              la bodega, que atiende alertas de varias farmacias.
//
// CRUD:
//   CREATE : carga de las alertas exportadas por Oracle y registro de solicitudes de reposición.
//   READ   : alertas pendientes de una farmacia, resumen por sucursal, bodegas que pueden
//            reponer ($unwind) y cola de la bodega con los datos de la alerta ($lookup).
//   UPDATE : avance de la gestión con $set (estado) y $push (evento en el historial).
//   DELETE : la solicitud recibida sale de la cola; su información queda en el historial.
//
// Fecha de la demo: 14-12-2026 (día de la exportación desde Oracle).
// Las fechas se guardan como tipo fecha con new Date("aaaa-mm-dd");
// al lado de cada una se indica la fecha en dd-mm-aaaa.
//
// Ejecución: VS Code + extensión MongoDB for VS Code, botón "Run" (Playground).
// Para ver el resultado de un comando puntual, seleccionarlo y ejecutar la selección.
// =====================================================================


// =====================================================================
// 0. PREPARACIÓN
// =====================================================================

use("farmaCentral");
db.dropDatabase();
use("farmaCentral");


// =====================================================================
// 1. CREATE: carga de las alertas exportadas por Oracle
// =====================================================================
// Copia de la salida de pkg_inventario_precios.p_exportar_alertas_mongo, después de
// ejecutar p_evaluar_alertas_sucursal en 02_packages.sql.
// El _id es el id_alerta de Oracle: si se vuelve a importar la misma alerta, MongoDB la
// rechaza por clave duplicada (E11000) y no queda repetida.

use("farmaCentral");
// Exportado desde Oracle con pkg_inventario_precios.p_exportar_alertas_mongo el 14-12-2026.
// Alertas exportadas: 19. Lotes vencidos con unidades en farmacias: 3.
db.alertas_inventario.insertMany([
  { _id: 10000000000001, tipo: "VENCIDO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago" },
    medicamento: { _id: 100001, nombre: "Paracetamol 500mg" },
    cantidad: 5, id_lote: 900000000000001,
    bodegas: [
      { _id: 2001, nombre: "Bodega Central Nos", id_lote: 900000000000002, cantidad: 250, vence: new Date("2027-01-15") },   // 15-01-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000002, tipo: "VENCIDO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago" },
    medicamento: { _id: 100045, nombre: "Loratadina 10mg (Prueba Vencido)" },
    cantidad: 20, id_lote: 900000000000045,
    bodegas: [
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000003, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago" },
    medicamento: { _id: 100017, nombre: "Metamizol 500mg" },
    cantidad: 7,
    bodegas: [
      { _id: 2001, nombre: "Bodega Central Nos", id_lote: 900000000000034, cantidad: 200, vence: new Date("2027-09-01") },   // 01-09-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000004, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1002, nombre: "Farmacia Providencia" },
    medicamento: { _id: 100002, nombre: "Ibuprofeno 400mg" },
    cantidad: 12,
    bodegas: [
      { _id: 2002, nombre: "Bodega Oriente", id_lote: 900000000000004, cantidad: 150, vence: new Date("2027-09-10") },   // 10-09-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000005, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1002, nombre: "Farmacia Providencia" },
    medicamento: { _id: 100010, nombre: "Ketorolaco 10mg" },
    cantidad: 14,
    bodegas: [
      { _id: 2002, nombre: "Bodega Oriente", id_lote: 900000000000020, cantidad: 220, vence: new Date("2027-11-30") },   // 30-11-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000006, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1002, nombre: "Farmacia Providencia" },
    medicamento: { _id: 100018, nombre: "Ibuprofeno suspensión pediátrica" },
    cantidad: 2,
    bodegas: [
      { _id: 2002, nombre: "Bodega Oriente", id_lote: 900000000000036, cantidad: 150, vence: new Date("2027-07-15") },   // 15-07-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000007, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1003, nombre: "Farmacia Peñalolén" },
    medicamento: { _id: 100011, nombre: "Prednisona 5mg" },
    cantidad: 6,
    bodegas: [
      { _id: 2001, nombre: "Bodega Central Nos", id_lote: 900000000000022, cantidad: 160, vence: new Date("2027-06-30") },   // 30-06-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000008, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1003, nombre: "Farmacia Peñalolén" },
    medicamento: { _id: 100019, nombre: "Paracetamol suspensión pediátrica" },
    cantidad: 13,
    bodegas: [
      { _id: 2001, nombre: "Bodega Central Nos", id_lote: 900000000000038, cantidad: 180, vence: new Date("2027-08-15") },   // 15-08-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000009, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1004, nombre: "Farmacia Ñuñoa" },
    medicamento: { _id: 100004, nombre: "Naproxeno 250mg" },
    cantidad: 8,
    bodegas: [
      { _id: 2002, nombre: "Bodega Oriente", id_lote: 900000000000008, cantidad: 200, vence: new Date("2027-08-31") },   // 31-08-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000010, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1004, nombre: "Farmacia Ñuñoa" },
    medicamento: { _id: 100012, nombre: "Meloxicam 15mg" },
    cantidad: 9,
    bodegas: [
      { _id: 2002, nombre: "Bodega Oriente", id_lote: 900000000000024, cantidad: 190, vence: new Date("2027-07-31") },   // 31-07-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000011, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1004, nombre: "Farmacia Ñuñoa" },
    medicamento: { _id: 100020, nombre: "Ácido acetilsalicílico 500mg" },
    cantidad: 0,
    bodegas: [
      { _id: 2002, nombre: "Bodega Oriente", id_lote: 900000000000040, cantidad: 200, vence: new Date("2027-12-31") },   // 31-12-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000012, tipo: "VENCIDO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1005, nombre: "Farmacia La Florida" },
    medicamento: { _id: 100005, nombre: "Amoxicilina 500mg" },
    cantidad: 10, id_lote: 900000000000009,
    bodegas: [
      { _id: 2001, nombre: "Bodega Central Nos", id_lote: 900000000000010, cantidad: 120, vence: new Date("2027-04-30") },   // 30-04-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000013, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1005, nombre: "Farmacia La Florida" },
    medicamento: { _id: 100013, nombre: "Loratadina 10mg" },
    cantidad: 0,
    bodegas: [
      { _id: 2001, nombre: "Bodega Central Nos", id_lote: 900000000000026, cantidad: 220, vence: new Date("2027-05-20") },   // 20-05-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000014, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1006, nombre: "Farmacia Maipú" },
    medicamento: { _id: 100006, nombre: "Ciprofloxacino 500mg" },
    cantidad: 15,
    bodegas: [
      { _id: 2002, nombre: "Bodega Oriente", id_lote: 900000000000012, cantidad: 90, vence: new Date("2027-12-15") },   // 15-12-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000015, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1006, nombre: "Farmacia Maipú" },
    medicamento: { _id: 100014, nombre: "Cetirizina 10mg" },
    cantidad: 11,
    bodegas: [
      { _id: 2002, nombre: "Bodega Oriente", id_lote: 900000000000028, cantidad: 200, vence: new Date("2027-08-01") },   // 01-08-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000016, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1007, nombre: "Farmacia Las Condes" },
    medicamento: { _id: 100007, nombre: "Azitromicina 500mg" },
    cantidad: 3,
    bodegas: [
      { _id: 2001, nombre: "Bodega Central Nos", id_lote: 900000000000014, cantidad: 200, vence: new Date("2027-09-01") },   // 01-09-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000017, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1007, nombre: "Farmacia Las Condes" },
    medicamento: { _id: 100015, nombre: "Fexofenadina 120mg" },
    cantidad: 15,
    bodegas: [
      { _id: 2001, nombre: "Bodega Central Nos", id_lote: 900000000000030, cantidad: 180, vence: new Date("2027-09-01") },   // 01-09-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000018, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1008, nombre: "Farmacia San Bernardo" },
    medicamento: { _id: 100008, nombre: "Cefalexina 500mg" },
    cantidad: 7,
    bodegas: [
      { _id: 2002, nombre: "Bodega Oriente", id_lote: 900000000000016, cantidad: 300, vence: new Date("2028-06-01") },   // 01-06-2028
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
  { _id: 10000000000019, tipo: "STOCK_CRITICO", fecha_registro: new Date("2026-12-14"),   // 14-12-2026
    sucursal: { _id: 1008, nombre: "Farmacia San Bernardo" },
    medicamento: { _id: 100016, nombre: "Clorfenamina 4mg" },
    cantidad: 4,
    bodegas: [
      { _id: 2002, nombre: "Bodega Oriente", id_lote: 900000000000032, cantidad: 210, vence: new Date("2027-06-01") },   // 01-06-2027
    ],
    estado: "pendiente",
    historial: [ { fecha: new Date("2026-12-14"), evento: "Exportada desde Oracle" } ] },
]);

// Verificación de la carga: 19 alertas (3 de vencimiento y 16 de stock crítico).
use("farmaCentral");
db.alertas_inventario.countDocuments();


// =====================================================================
// 2. READ: revisión de las alertas
// =====================================================================

// Alertas pendientes de la Farmacia Central Santiago. Resultado: 3
// (2 de vencimiento: Paracetamol y Loratadina de prueba; 1 de stock crítico: Metamizol).
use("farmaCentral");
db.alertas_inventario.find(
  { "sucursal._id": 1001, estado: "pendiente" },
  { tipo: 1, "medicamento.nombre": 1, cantidad: 1 }
).sort({ tipo: 1 });

// Resumen de alertas pendientes por sucursal y tipo.
use("farmaCentral");
db.alertas_inventario.aggregate([
  { $match: { estado: "pendiente" } },
  { $group: { _id: { sucursal: "$sucursal.nombre", tipo: "$tipo" }, total: { $sum: 1 } } },
  { $sort: { "_id.sucursal": 1, "_id.tipo": 1 } }
]);

// Qué bodega puede reponer más alertas de stock crítico: $unwind abre el arreglo 'bodegas'
// (un documento por bodega) y $group suma por bodega.
// Resultado: Bodega Oriente 10 alertas (1.910 un.) y Bodega Central Nos 6 alertas (1.140 un.).
use("farmaCentral");
db.alertas_inventario.aggregate([
  { $match: { tipo: "STOCK_CRITICO", estado: "pendiente" } },
  { $unwind: "$bodegas" },
  { $group: { _id: "$bodegas.nombre", alertas: { $sum: 1 }, unidades_disponibles: { $sum: "$bodegas.cantidad" } } },
  { $sort: { alertas: -1 } }
]);


// =====================================================================
// 3. CREATE: solicitudes de reposición
// =====================================================================
// Con la información anterior, el personal decide reponer desde Bodega Central Nos:
//   - Metamizol 500mg a Farmacia Central Santiago (7 un.), alerta 10000000000003.
//   - Azitromicina 500mg a Farmacia Las Condes (3 un.), alerta 10000000000016.

// Índice único: una sola solicitud abierta por alerta.
use("farmaCentral");
db.solicitudes_reposicion.createIndex({ id_alerta: 1 }, { unique: true });

// Cada solicitud REFERENCIA su alerta (id_alerta) y embebe lo que la bodega necesita para despachar.
use("farmaCentral");
db.solicitudes_reposicion.insertMany([
  { _id: 1, id_alerta: 10000000000003, fecha_solicitud: new Date("2026-12-14"),   // 14-12-2026
    medicamento: { _id: 100017, nombre: "Metamizol 500mg" },
    bodega_origen: { _id: 2001, nombre: "Bodega Central Nos", id_lote: 900000000000034 },
    sucursal_destino: { _id: 1001, nombre: "Farmacia Central Santiago" },
    cantidad: 50, estado: "pendiente" },
  { _id: 2, id_alerta: 10000000000016, fecha_solicitud: new Date("2026-12-14"),   // 14-12-2026
    medicamento: { _id: 100007, nombre: "Azitromicina 500mg" },
    bodega_origen: { _id: 2001, nombre: "Bodega Central Nos", id_lote: 900000000000014 },
    sucursal_destino: { _id: 1007, nombre: "Farmacia Las Condes" },
    cantidad: 30, estado: "pendiente" }
]);

// Las dos alertas pasan a "en_reposicion": $set cambia el estado y $push agrega el evento
// al historial sin borrar los anteriores. Resultado: modifiedCount 2.
use("farmaCentral");
db.alertas_inventario.updateMany(
  { _id: { $in: [10000000000003, 10000000000016] }, estado: "pendiente" },
  { $set: { estado: "en_reposicion" },
    $push: { historial: { fecha: new Date("2026-12-14"), evento: "Solicitud de reposición a Bodega Central Nos" } } }
);


// =====================================================================
// 4. READ: cola de trabajo de la bodega
// =====================================================================
// $lookup trae la alerta referenciada (equivale a un JOIN) y $project da formato.
// Resultado: 2 solicitudes, con el stock que tenía la farmacia al generarse la alerta.
use("farmaCentral");
db.solicitudes_reposicion.aggregate([
  { $match: { "bodega_origen._id": 2001, estado: "pendiente" } },
  { $lookup: { from: "alertas_inventario", localField: "id_alerta", foreignField: "_id", as: "alerta" } },
  { $project: { _id: 1, medicamento: "$medicamento.nombre", destino: "$sucursal_destino.nombre", cantidad: 1,
                stock_en_farmacia: { $arrayElemAt: ["$alerta.cantidad", 0] },
                estado_alerta: { $arrayElemAt: ["$alerta.estado", 0] } } }
]);


// =====================================================================
// 5. UPDATE: recepción de la reposición
// =====================================================================
// La Farmacia Central Santiago recibe las 50 un. de Metamizol. El traspaso de stock se
// registra en Oracle (lote_stock, auditado por trg_audit_stock_fila); aquí se registra la gestión.

// La solicitud queda recibida. El filtro estado "pendiente" evita registrar dos veces la recepción.
use("farmaCentral");
db.solicitudes_reposicion.updateOne(
  { _id: 1, estado: "pendiente" },
  { $set: { estado: "recibida", fecha_recepcion: new Date("2026-12-15") } }   // 15-12-2026
);

// La alerta queda atendida y su historial guarda la recepción.
use("farmaCentral");
db.alertas_inventario.updateOne(
  { _id: 10000000000003, estado: "en_reposicion" },
  { $set: { estado: "atendida" },
    $push: { historial: { fecha: new Date("2026-12-15"), evento: "Recepción de 50 un. desde Bodega Central Nos", id_solicitud: 1 } } }   // 15-12-2026
);

// Seguimiento completo de la alerta: 3 eventos (exportada, solicitud y recepción).
use("farmaCentral");
db.alertas_inventario.find({ _id: 10000000000003 }, { estado: 1, "medicamento.nombre": 1, historial: 1 });


// =====================================================================
// 6. DELETE: la solicitud recibida sale de la cola de la bodega
// =====================================================================
// Su información ya quedó en el historial de la alerta. El filtro exige estado "recibida":
// una solicitud en curso nunca se elimina.

// Solicitud 2 (Azitromicina) sigue en curso: no se elimina. Resultado: deletedCount 0.
use("farmaCentral");
db.solicitudes_reposicion.deleteOne({ _id: 2, estado: "recibida" });

// Solicitud 1 (Metamizol) ya fue recibida: se elimina. Resultado: deletedCount 1.
use("farmaCentral");
db.solicitudes_reposicion.deleteOne({ _id: 1, estado: "recibida" });

// Estado final. Cola de la bodega: 1 solicitud (Azitromicina, pendiente).
use("farmaCentral");
db.solicitudes_reposicion.find({}, { "medicamento.nombre": 1, estado: 1 });

// Alertas por estado: 17 pendientes, 1 en reposición y 1 atendida.
use("farmaCentral");
db.alertas_inventario.aggregate([
  { $group: { _id: "$estado", total: { $sum: 1 } } },
  { $sort: { total: -1 } }
]);
