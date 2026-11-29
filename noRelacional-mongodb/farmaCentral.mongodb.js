// =====================================================================
// FARMA CENTRAL EN MONGODB
// farmaCentral.mongodb.js
//
// Evaluación Parcial 3, BDY1103 Taller de Base de Datos (Duoc UC).
// Conversión de la base Oracle de packages-triggers/ a MongoDB.
//
// El CRUD imita una parte del paquete pkg_inventario_precios
// (p_evaluar_alertas_sucursal): las alertas de stock crítico y vencido.
//   READ   : búsqueda general de lotes vencidos y de stock crítico en las farmacias.
//   CREATE : registro de las alertas encontradas.
//   UPDATE : reposición desde la bodega y cierre de la alerta.
//   DELETE : eliminación del lote vencido retirado y de las alertas atendidas.
//
// Fecha de referencia de la demo: 28-11-2026 (equivale a TRUNC(SYSDATE)).
// Las fechas se guardan como tipo fecha con new Date("aaaa-mm-dd");
// al lado de cada inserción se indica la fecha en dd-mm-aaaa.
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
// 1. CARGA DE DATOS
// =====================================================================
// Todos los datos de 01_tablas_farma_central.sql. Las 17 tablas con datos
// quedan en 10 colecciones (auditoria_stock y auditoria_operaciones estaban vacías):
//   - lo que se lee siempre junto se EMBEBE (comunas, tipo, cargo, dirección,
//     categoría, tipo de receta, datos del medicamento y sucursal en el lote,
//     detalle de venta y de envío);
//   - lo que cambia o se comparte queda en su propia colección y se referencia por _id.
// Se conservan los identificadores de Oracle como _id.

// --- 1.1 Regiones y comunas (region + comuna) ------------------------

// insertMany con un arreglo de subdocumentos: cada región EMBEBE sus comunas.
// En Oracle eran 2 tablas unidas por la FK comuna.id_region.
db.regiones.insertMany([
  { _id: 1, nombre: "Arica y Parinacota", comunas: [
      { _id: 101, nombre: "Arica" }, { _id: 102, nombre: "Camarones" }, { _id: 103, nombre: "Putre" },
      { _id: 104, nombre: "General Lagos" }
  ] },
  { _id: 2, nombre: "Tarapacá", comunas: [
      { _id: 201, nombre: "Iquique" }, { _id: 202, nombre: "Alto Hospicio" }, { _id: 203, nombre: "Pozo Almonte" },
      { _id: 204, nombre: "Camiña" }, { _id: 205, nombre: "Colchane" }, { _id: 206, nombre: "Huara" },
      { _id: 207, nombre: "Pica" }
  ] },
  { _id: 3, nombre: "Antofagasta", comunas: [
      { _id: 301, nombre: "Antofagasta" }, { _id: 302, nombre: "Mejillones" }, { _id: 303, nombre: "Sierra Gorda" },
      { _id: 304, nombre: "Taltal" }, { _id: 305, nombre: "Calama" }, { _id: 306, nombre: "Ollagüe" },
      { _id: 307, nombre: "San Pedro de Atacama" }
  ] },
  { _id: 4, nombre: "Atacama", comunas: [
      { _id: 401, nombre: "Copiapó" }, { _id: 402, nombre: "Caldera" }, { _id: 403, nombre: "Tierra Amarilla" },
      { _id: 404, nombre: "Chañaral" }, { _id: 405, nombre: "Diego de Almagro" }, { _id: 406, nombre: "Vallenar" },
      { _id: 407, nombre: "Freirina" }, { _id: 408, nombre: "Huasco" }, { _id: 409, nombre: "Alto del Carmen" }
  ] },
  { _id: 5, nombre: "Coquimbo", comunas: [] },
  { _id: 6, nombre: "Valparaíso", comunas: [] },
  { _id: 7, nombre: "Metropolitana de Santiago", comunas: [
      { _id: 701, nombre: "Santiago" }, { _id: 702, nombre: "Cerrillos" }, { _id: 703, nombre: "Cerro Navia" },
      { _id: 704, nombre: "Conchalí" }, { _id: 705, nombre: "El Bosque" }, { _id: 706, nombre: "Estación Central" },
      { _id: 707, nombre: "Huechuraba" }, { _id: 708, nombre: "Independencia" }, { _id: 709, nombre: "La Cisterna" },
      { _id: 710, nombre: "La Florida" }, { _id: 711, nombre: "La Granja" }, { _id: 712, nombre: "La Pintana" },
      { _id: 713, nombre: "La Reina" }, { _id: 714, nombre: "Las Condes" }, { _id: 715, nombre: "Lo Barnechea" },
      { _id: 716, nombre: "Lo Espejo" }, { _id: 717, nombre: "Lo Prado" }, { _id: 718, nombre: "Macul" },
      { _id: 719, nombre: "Maipú" }, { _id: 720, nombre: "Ñuñoa" }, { _id: 721, nombre: "Pedro Aguirre Cerda" },
      { _id: 722, nombre: "Peñalolén" }, { _id: 723, nombre: "Providencia" }, { _id: 724, nombre: "Pudahuel" },
      { _id: 725, nombre: "Quilicura" }, { _id: 726, nombre: "Quinta Normal" }, { _id: 727, nombre: "Recoleta" },
      { _id: 728, nombre: "Renca" }, { _id: 729, nombre: "San Joaquín" }, { _id: 730, nombre: "San Miguel" },
      { _id: 731, nombre: "San Ramón" }, { _id: 732, nombre: "Vitacura" }, { _id: 733, nombre: "Puente Alto" },
      { _id: 734, nombre: "Pirque" }, { _id: 735, nombre: "San José de Maipo" }, { _id: 736, nombre: "Colina" },
      { _id: 737, nombre: "Lampa" }, { _id: 738, nombre: "Tiltil" }, { _id: 739, nombre: "San Bernardo" }
  ] },
  { _id: 8, nombre: "O’Higgins", comunas: [] },
  { _id: 9, nombre: "Maule", comunas: [] },
  { _id: 10, nombre: "Ñuble", comunas: [] },
  { _id: 11, nombre: "Biobío", comunas: [] },
  { _id: 12, nombre: "Araucanía", comunas: [] },
  { _id: 13, nombre: "Los Ríos", comunas: [] },
  { _id: 14, nombre: "Los Lagos", comunas: [] },
  { _id: 15, nombre: "Aysén", comunas: [] },
  { _id: 16, nombre: "Magallanes", comunas: [] }
]);

// --- 1.2 Catálogos (tipo_sucursal, cargo, categoria_medicamento, tipo_receta, estado_envio)

// Un documento por cada tabla de catálogo, con todos sus valores en un arreglo.
// Así no se pierden valores que hoy no usa ningún registro (ej. categorías sin medicamentos).
db.catalogos.insertMany([
  { _id: "tipo_sucursal", valores: [
      { _id: 1, nombre: "Farmacia" }, { _id: 2, nombre: "Bodega" }
  ] },
  { _id: "cargo", valores: [
      { _id: 1, nombre: "Farmacéutico" }, { _id: 2, nombre: "Químico Farmacéutico" }, { _id: 3, nombre: "Auxiliar de Farmacia" },
      { _id: 4, nombre: "Cajero" }, { _id: 5, nombre: "Administrador de Sucursal" }, { _id: 6, nombre: "Bodeguero" },
      { _id: 7, nombre: "Encargado de Inventario" }, { _id: 8, nombre: "Repartidor" }
  ] },
  { _id: "categoria_medicamento", valores: [
      { _id: 1, nombre: "Antibióticos" }, { _id: 2, nombre: "Analgésicos" }, { _id: 3, nombre: "Antiinflamatorios" },
      { _id: 4, nombre: "Antihistamínicos" }, { _id: 5, nombre: "Antipiréticos" }, { _id: 6, nombre: "Anticonceptivos" },
      { _id: 7, nombre: "Vitaminas y Suplementos" }, { _id: 8, nombre: "Antidepresivos" }, { _id: 9, nombre: "Antihipertensivos" },
      { _id: 10, nombre: "Antidiabéticos" }, { _id: 11, nombre: "Antifúngicos" }, { _id: 12, nombre: "Antivirales" },
      { _id: 13, nombre: "Productos Oftálmicos" }, { _id: 14, nombre: "Productos Dermatológicos" }, { _id: 15, nombre: "Productos Gastrointestinales" },
      { _id: 16, nombre: "Productos Respiratorios" }, { _id: 17, nombre: "Vacunas" }, { _id: 18, nombre: "Homeopáticos y Naturales" },
      { _id: 19, nombre: "Productos Pediátricos" }, { _id: 20, nombre: "Productos Geriátricos" }
  ] },
  { _id: "tipo_receta", valores: [
      { _id: 1, descripcion: "Venta libre" }, { _id: 2, descripcion: "Receta médica" }, { _id: 3, descripcion: "Receta retenida" }
  ] },
  { _id: "estado_envio", valores: [
      { _id: 1, descripcion: "Pendiente" }, { _id: 2, descripcion: "En Tránsito" }, { _id: 3, descripcion: "Finalizado" }
  ] }
]);

// --- 1.3 Sucursales (sucursal + tipo_sucursal + comuna + region) ----

// El tipo (Farmacia o Bodega) y la dirección quedan EMBEBIDOS.
db.sucursales.insertMany([
  { _id: 1001, nombre: "Farmacia Central Santiago", tipo: "Farmacia",
    direccion: { calle: "Av. Libertador Bernardo O’Higgins 1234", id_comuna: 701, comuna: "Santiago", region: "Metropolitana de Santiago" } },
  { _id: 1002, nombre: "Farmacia Providencia", tipo: "Farmacia",
    direccion: { calle: "Av. Providencia 1456", id_comuna: 723, comuna: "Providencia", region: "Metropolitana de Santiago" } },
  { _id: 1003, nombre: "Farmacia Peñalolén", tipo: "Farmacia",
    direccion: { calle: "Av. Grecia 5678", id_comuna: 722, comuna: "Peñalolén", region: "Metropolitana de Santiago" } },
  { _id: 1004, nombre: "Farmacia Ñuñoa", tipo: "Farmacia",
    direccion: { calle: "Av. Irarrázaval 2233", id_comuna: 720, comuna: "Ñuñoa", region: "Metropolitana de Santiago" } },
  { _id: 1005, nombre: "Farmacia La Florida", tipo: "Farmacia",
    direccion: { calle: "Av. Vicuña Mackenna 8900", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } },
  { _id: 1006, nombre: "Farmacia Maipú", tipo: "Farmacia",
    direccion: { calle: "Av. Pajaritos 4567", id_comuna: 719, comuna: "Maipú", region: "Metropolitana de Santiago" } },
  { _id: 1007, nombre: "Farmacia Las Condes", tipo: "Farmacia",
    direccion: { calle: "Av. Apoquindo 7654", id_comuna: 714, comuna: "Las Condes", region: "Metropolitana de Santiago" } },
  { _id: 1008, nombre: "Farmacia San Bernardo", tipo: "Farmacia",
    direccion: { calle: "Av. Portales 234", id_comuna: 739, comuna: "San Bernardo", region: "Metropolitana de Santiago" } },
  { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega",
    direccion: { calle: "Camino a Nos 345", id_comuna: 739, comuna: "San Bernardo", region: "Metropolitana de Santiago" } },
  { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega",
    direccion: { calle: "Av. Américo Vespucio 789", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } }
]);

// --- 1.4 Empleados (empleado + cargo + comuna + region) -------------

// Cada empleado REFERENCIA su sucursal con id_sucursal y EMBEBE su cargo y dirección.
db.empleados.insertMany([
  { _id: 6001, id_sucursal: 1001, rut: "21.111.111-1", nombre: "Carlos", apellido: "Pérez", telefono: "912345001",
    cargo: { _id: 1, nombre: "Farmacéutico" },
    direccion: { calle: "Av. Libertador 1234", id_comuna: 701, comuna: "Santiago", region: "Metropolitana de Santiago" } },
  { _id: 6002, id_sucursal: 1001, rut: "21.111.111-2", nombre: "María", apellido: "González", telefono: "912345002",
    cargo: { _id: 3, nombre: "Auxiliar de Farmacia" },
    direccion: { calle: "Av. Libertador 1240", id_comuna: 701, comuna: "Santiago", region: "Metropolitana de Santiago" } },
  { _id: 6003, id_sucursal: 1001, rut: "21.111.111-3", nombre: "Juan", apellido: "Ramírez", telefono: "912345003",
    cargo: { _id: 4, nombre: "Cajero" },
    direccion: { calle: "Av. Libertador 1250", id_comuna: 701, comuna: "Santiago", region: "Metropolitana de Santiago" } },
  { _id: 6004, id_sucursal: 1002, rut: "22.111.111-1", nombre: "Sofía", apellido: "Martínez", telefono: "913456001",
    cargo: { _id: 1, nombre: "Farmacéutico" },
    direccion: { calle: "Av. Providencia 1456", id_comuna: 723, comuna: "Providencia", region: "Metropolitana de Santiago" } },
  { _id: 6005, id_sucursal: 1002, rut: "22.111.111-2", nombre: "Diego", apellido: "Fernández", telefono: "913456002",
    cargo: { _id: 3, nombre: "Auxiliar de Farmacia" },
    direccion: { calle: "Av. Providencia 1460", id_comuna: 723, comuna: "Providencia", region: "Metropolitana de Santiago" } },
  { _id: 6006, id_sucursal: 1002, rut: "22.111.111-3", nombre: "Valentina", apellido: "Rojas", telefono: "913456003",
    cargo: { _id: 4, nombre: "Cajero" },
    direccion: { calle: "Av. Providencia 1470", id_comuna: 723, comuna: "Providencia", region: "Metropolitana de Santiago" } },
  { _id: 6007, id_sucursal: 1003, rut: "23.111.111-1", nombre: "Felipe", apellido: "Silva", telefono: "914567001",
    cargo: { _id: 1, nombre: "Farmacéutico" },
    direccion: { calle: "Av. Grecia 5678", id_comuna: 722, comuna: "Peñalolén", region: "Metropolitana de Santiago" } },
  { _id: 6008, id_sucursal: 1003, rut: "23.111.111-2", nombre: "Daniela", apellido: "Reyes", telefono: "914567002",
    cargo: { _id: 3, nombre: "Auxiliar de Farmacia" },
    direccion: { calle: "Av. Grecia 5680", id_comuna: 722, comuna: "Peñalolén", region: "Metropolitana de Santiago" } },
  { _id: 6009, id_sucursal: 1003, rut: "23.111.111-3", nombre: "Matías", apellido: "Herrera", telefono: "914567003",
    cargo: { _id: 4, nombre: "Cajero" },
    direccion: { calle: "Av. Grecia 5690", id_comuna: 722, comuna: "Peñalolén", region: "Metropolitana de Santiago" } },
  { _id: 6010, id_sucursal: 1004, rut: "24.111.111-1", nombre: "Paula", apellido: "Cortés", telefono: "915678001",
    cargo: { _id: 1, nombre: "Farmacéutico" },
    direccion: { calle: "Av. Irarrázaval 2233", id_comuna: 720, comuna: "Ñuñoa", region: "Metropolitana de Santiago" } },
  { _id: 6011, id_sucursal: 1004, rut: "24.111.111-2", nombre: "Rodrigo", apellido: "Fuentes", telefono: "915678002",
    cargo: { _id: 3, nombre: "Auxiliar de Farmacia" },
    direccion: { calle: "Av. Irarrázaval 2240", id_comuna: 720, comuna: "Ñuñoa", region: "Metropolitana de Santiago" } },
  { _id: 6012, id_sucursal: 1004, rut: "24.111.111-3", nombre: "Isabel", apellido: "Mendoza", telefono: "915678003",
    cargo: { _id: 4, nombre: "Cajero" },
    direccion: { calle: "Av. Irarrázaval 2250", id_comuna: 720, comuna: "Ñuñoa", region: "Metropolitana de Santiago" } },
  { _id: 6013, id_sucursal: 1005, rut: "25.111.111-1", nombre: "Gabriel", apellido: "Araya", telefono: "916789001",
    cargo: { _id: 1, nombre: "Farmacéutico" },
    direccion: { calle: "Av. Vicuña Mackenna 8900", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } },
  { _id: 6014, id_sucursal: 1005, rut: "25.111.111-2", nombre: "Fernanda", apellido: "Carrasco", telefono: "916789002",
    cargo: { _id: 3, nombre: "Auxiliar de Farmacia" },
    direccion: { calle: "Av. Vicuña Mackenna 8910", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } },
  { _id: 6015, id_sucursal: 1005, rut: "25.111.111-3", nombre: "Sebastián", apellido: "Bravo", telefono: "916789003",
    cargo: { _id: 4, nombre: "Cajero" },
    direccion: { calle: "Av. Vicuña Mackenna 8920", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } },
  { _id: 6016, id_sucursal: 1006, rut: "26.111.111-1", nombre: "Ignacio", apellido: "Campos", telefono: "917890001",
    cargo: { _id: 1, nombre: "Farmacéutico" },
    direccion: { calle: "Av. Pajaritos 4567", id_comuna: 719, comuna: "Maipú", region: "Metropolitana de Santiago" } },
  { _id: 6017, id_sucursal: 1006, rut: "26.111.111-2", nombre: "Josefa", apellido: "Aguilar", telefono: "917890002",
    cargo: { _id: 3, nombre: "Auxiliar de Farmacia" },
    direccion: { calle: "Av. Pajaritos 4570", id_comuna: 719, comuna: "Maipú", region: "Metropolitana de Santiago" } },
  { _id: 6018, id_sucursal: 1006, rut: "26.111.111-3", nombre: "Mauricio", apellido: "Espinoza", telefono: "917890003",
    cargo: { _id: 4, nombre: "Cajero" },
    direccion: { calle: "Av. Pajaritos 4580", id_comuna: 719, comuna: "Maipú", region: "Metropolitana de Santiago" } },
  { _id: 6019, id_sucursal: 1007, rut: "27.111.111-1", nombre: "Patricia", apellido: "Valenzuela", telefono: "918901001",
    cargo: { _id: 1, nombre: "Farmacéutico" },
    direccion: { calle: "Av. Apoquindo 7654", id_comuna: 714, comuna: "Las Condes", region: "Metropolitana de Santiago" } },
  { _id: 6020, id_sucursal: 1007, rut: "27.111.111-2", nombre: "Cristina", apellido: "Aravena", telefono: "918901002",
    cargo: { _id: 3, nombre: "Auxiliar de Farmacia" },
    direccion: { calle: "Av. Apoquindo 7660", id_comuna: 714, comuna: "Las Condes", region: "Metropolitana de Santiago" } },
  { _id: 6021, id_sucursal: 1007, rut: "27.111.111-3", nombre: "Felipe", apellido: "Bustamante", telefono: "918901003",
    cargo: { _id: 4, nombre: "Cajero" },
    direccion: { calle: "Av. Apoquindo 7670", id_comuna: 714, comuna: "Las Condes", region: "Metropolitana de Santiago" } },
  { _id: 6022, id_sucursal: 1008, rut: "28.111.111-1", nombre: "Andrea", apellido: "Silva", telefono: "919012001",
    cargo: { _id: 1, nombre: "Farmacéutico" },
    direccion: { calle: "Av. Portales 234", id_comuna: 739, comuna: "San Bernardo", region: "Metropolitana de Santiago" } },
  { _id: 6023, id_sucursal: 1008, rut: "28.111.111-2", nombre: "Rodrigo", apellido: "Tapia", telefono: "919012002",
    cargo: { _id: 3, nombre: "Auxiliar de Farmacia" },
    direccion: { calle: "Av. Portales 240", id_comuna: 739, comuna: "San Bernardo", region: "Metropolitana de Santiago" } },
  { _id: 6024, id_sucursal: 1008, rut: "28.111.111-3", nombre: "Marcela", apellido: "Figueroa", telefono: "919012003",
    cargo: { _id: 4, nombre: "Cajero" },
    direccion: { calle: "Av. Portales 250", id_comuna: 739, comuna: "San Bernardo", region: "Metropolitana de Santiago" } },
  { _id: 6025, id_sucursal: 2001, rut: "29.111.111-1", nombre: "Luis", apellido: "Moreno", telefono: "920123001",
    cargo: { _id: 6, nombre: "Bodeguero" },
    direccion: { calle: "Camino a Nos 345", id_comuna: 739, comuna: "San Bernardo", region: "Metropolitana de Santiago" } },
  { _id: 6026, id_sucursal: 2001, rut: "29.111.111-2", nombre: "Carolina", apellido: "Fuenzalida", telefono: "920123002",
    cargo: { _id: 7, nombre: "Encargado de Inventario" },
    direccion: { calle: "Camino a Nos 350", id_comuna: 739, comuna: "San Bernardo", region: "Metropolitana de Santiago" } },
  { _id: 6027, id_sucursal: 2001, rut: "29.111.111-3", nombre: "Miguel", apellido: "Arriagada", telefono: "920123003",
    cargo: { _id: 8, nombre: "Repartidor" },
    direccion: { calle: "Camino a Nos 360", id_comuna: 739, comuna: "San Bernardo", region: "Metropolitana de Santiago" } },
  { _id: 6028, id_sucursal: 2002, rut: "30.111.111-1", nombre: "Claudio", apellido: "Poblete", telefono: "921234001",
    cargo: { _id: 6, nombre: "Bodeguero" },
    direccion: { calle: "Av. Américo Vespucio 789", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } },
  { _id: 6029, id_sucursal: 2002, rut: "30.111.111-2", nombre: "Verónica", apellido: "Sandoval", telefono: "921234002",
    cargo: { _id: 7, nombre: "Encargado de Inventario" },
    direccion: { calle: "Av. Américo Vespucio 790", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } },
  { _id: 6030, id_sucursal: 2002, rut: "30.111.111-3", nombre: "Esteban", apellido: "Riquelme", telefono: "921234003",
    cargo: { _id: 8, nombre: "Repartidor" },
    direccion: { calle: "Av. Américo Vespucio 791", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } }
]);

// --- 1.5 Clientes (cliente + comuna + region) -----------------------

db.clientes.insertMany([
  { _id: 7001, rut: "31.111.111-1", nombre: "Alejandro", apellido: "Pérez", telefono: "931111111",
    direccion: { calle: "Av. Libertador 2000", id_comuna: 701, comuna: "Santiago", region: "Metropolitana de Santiago" } },
  { _id: 7002, rut: "31.111.111-2", nombre: "Beatriz", apellido: "González", telefono: "932222222",
    direccion: { calle: "Av. Providencia 3000", id_comuna: 723, comuna: "Providencia", region: "Metropolitana de Santiago" } },
  { _id: 7003, rut: "31.111.111-3", nombre: "Claudio", apellido: "Ramírez", telefono: "933333333",
    direccion: { calle: "Av. Grecia 4000", id_comuna: 722, comuna: "Peñalolén", region: "Metropolitana de Santiago" } },
  { _id: 7004, rut: "31.111.111-4", nombre: "Daniela", apellido: "Torres", telefono: "934444444",
    direccion: { calle: "Av. Irarrázaval 5000", id_comuna: 720, comuna: "Ñuñoa", region: "Metropolitana de Santiago" } },
  { _id: 7005, rut: "31.111.111-5", nombre: "Eduardo", apellido: "López", telefono: "935555555",
    direccion: { calle: "Av. Vicuña Mackenna 6000", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } },
  { _id: 7006, rut: "31.111.111-6", nombre: "Fernanda", apellido: "Martínez", telefono: "936666666",
    direccion: { calle: "Av. Pajaritos 7000", id_comuna: 719, comuna: "Maipú", region: "Metropolitana de Santiago" } },
  { _id: 7007, rut: "31.111.111-7", nombre: "Gustavo", apellido: "Silva", telefono: "937777777",
    direccion: { calle: "Av. Apoquindo 8000", id_comuna: 714, comuna: "Las Condes", region: "Metropolitana de Santiago" } },
  { _id: 7008, rut: "31.111.111-8", nombre: "Helena", apellido: "Morales", telefono: "938888888",
    direccion: { calle: "Av. Portales 9000", id_comuna: 739, comuna: "San Bernardo", region: "Metropolitana de Santiago" } },
  { _id: 7009, rut: "31.111.111-9", nombre: "Ignacio", apellido: "Rojas", telefono: "939999999",
    direccion: { calle: "Av. Américo Vespucio 1000", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } },
  { _id: 7010, rut: "31.111.111-0", nombre: "Josefa", apellido: "Castro", telefono: "930000000",
    direccion: { calle: "Av. La Florida 1100", id_comuna: 710, comuna: "La Florida", region: "Metropolitana de Santiago" } }
]);

// --- 1.6 Medicamentos (medicamento + categoria + tipo_receta) -------

// La categoría y el tipo de receta quedan EMBEBIDOS (antes eran 2 FK).
// Los medicamentos 100041 a 100045 son los de prueba del script Oracle.
db.medicamentos.insertMany([
  { _id: 100001, nombre: "Paracetamol 500mg", precio: 1200, categoria: { _id: 2, nombre: "Analgésicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100002, nombre: "Ibuprofeno 400mg", precio: 1500, categoria: { _id: 2, nombre: "Analgésicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100003, nombre: "Aspirina 100mg", precio: 1000, categoria: { _id: 2, nombre: "Analgésicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100004, nombre: "Naproxeno 250mg", precio: 1800, categoria: { _id: 2, nombre: "Analgésicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100005, nombre: "Amoxicilina 500mg", precio: 3500, categoria: { _id: 1, nombre: "Antibióticos" }, tipo_receta: { _id: 3, descripcion: "Receta retenida" } },
  { _id: 100006, nombre: "Ciprofloxacino 500mg", precio: 4200, categoria: { _id: 1, nombre: "Antibióticos" }, tipo_receta: { _id: 3, descripcion: "Receta retenida" } },
  { _id: 100007, nombre: "Azitromicina 500mg", precio: 4000, categoria: { _id: 1, nombre: "Antibióticos" }, tipo_receta: { _id: 3, descripcion: "Receta retenida" } },
  { _id: 100008, nombre: "Cefalexina 500mg", precio: 3800, categoria: { _id: 1, nombre: "Antibióticos" }, tipo_receta: { _id: 3, descripcion: "Receta retenida" } },
  { _id: 100009, nombre: "Diclofenaco 50mg", precio: 2500, categoria: { _id: 3, nombre: "Antiinflamatorios" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100010, nombre: "Ketorolaco 10mg", precio: 2800, categoria: { _id: 3, nombre: "Antiinflamatorios" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100011, nombre: "Prednisona 5mg", precio: 3000, categoria: { _id: 3, nombre: "Antiinflamatorios" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100012, nombre: "Meloxicam 15mg", precio: 3200, categoria: { _id: 3, nombre: "Antiinflamatorios" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100013, nombre: "Loratadina 10mg", precio: 2200, categoria: { _id: 4, nombre: "Antihistamínicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100014, nombre: "Cetirizina 10mg", precio: 2300, categoria: { _id: 4, nombre: "Antihistamínicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100015, nombre: "Fexofenadina 120mg", precio: 2600, categoria: { _id: 4, nombre: "Antihistamínicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100016, nombre: "Clorfenamina 4mg", precio: 1500, categoria: { _id: 4, nombre: "Antihistamínicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100017, nombre: "Metamizol 500mg", precio: 2000, categoria: { _id: 5, nombre: "Antipiréticos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100018, nombre: "Ibuprofeno suspensión pediátrica", precio: 1800, categoria: { _id: 5, nombre: "Antipiréticos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100019, nombre: "Paracetamol suspensión pediátrica", precio: 1700, categoria: { _id: 5, nombre: "Antipiréticos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100020, nombre: "Ácido acetilsalicílico 500mg", precio: 1600, categoria: { _id: 5, nombre: "Antipiréticos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100021, nombre: "Vitamina C 1g", precio: 2500, categoria: { _id: 7, nombre: "Vitaminas y Suplementos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100022, nombre: "Multivitamínico adulto", precio: 3500, categoria: { _id: 7, nombre: "Vitaminas y Suplementos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100023, nombre: "Hierro 325mg", precio: 2800, categoria: { _id: 7, nombre: "Vitaminas y Suplementos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100024, nombre: "Vitamina D 2000UI", precio: 3000, categoria: { _id: 7, nombre: "Vitaminas y Suplementos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100025, nombre: "Losartán 50mg", precio: 3200, categoria: { _id: 9, nombre: "Antihipertensivos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100026, nombre: "Enalapril 10mg", precio: 3100, categoria: { _id: 9, nombre: "Antihipertensivos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100027, nombre: "Amlodipino 5mg", precio: 3300, categoria: { _id: 9, nombre: "Antihipertensivos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100028, nombre: "Propranolol 40mg", precio: 2900, categoria: { _id: 9, nombre: "Antihipertensivos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100029, nombre: "Metformina 850mg", precio: 2800, categoria: { _id: 10, nombre: "Antidiabéticos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100030, nombre: "Glibenclamida 5mg", precio: 2700, categoria: { _id: 10, nombre: "Antidiabéticos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100031, nombre: "Insulina NPH 100UI/ml", precio: 8500, categoria: { _id: 10, nombre: "Antidiabéticos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100032, nombre: "Insulina Glargina 100UI/ml", precio: 12000, categoria: { _id: 10, nombre: "Antidiabéticos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100033, nombre: "Fluconazol 150mg", precio: 3500, categoria: { _id: 11, nombre: "Antifúngicos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100034, nombre: "Itraconazol 100mg", precio: 4200, categoria: { _id: 11, nombre: "Antifúngicos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100035, nombre: "Ketoconazol 200mg", precio: 3800, categoria: { _id: 11, nombre: "Antifúngicos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100036, nombre: "Clotrimazol crema 1%", precio: 2500, categoria: { _id: 11, nombre: "Antifúngicos" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100037, nombre: "Aciclovir 400mg", precio: 3600, categoria: { _id: 12, nombre: "Antivirales" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100038, nombre: "Oseltamivir 75mg", precio: 9500, categoria: { _id: 12, nombre: "Antivirales" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100039, nombre: "Valaciclovir 500mg", precio: 4800, categoria: { _id: 12, nombre: "Antivirales" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100040, nombre: "Zidovudina 300mg", precio: 5200, categoria: { _id: 12, nombre: "Antivirales" }, tipo_receta: { _id: 2, descripcion: "Receta médica" } },
  { _id: 100041, nombre: "Amoxicilina 500mg (Prueba 50%)", precio: 10000, categoria: { _id: 1, nombre: "Antibióticos" }, tipo_receta: { _id: 3, descripcion: "Receta retenida" } },
  { _id: 100042, nombre: "Ibuprofeno 600mg (Prueba 30%)", precio: 8000, categoria: { _id: 2, nombre: "Analgésicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100043, nombre: "Omeprazol 20mg (Prueba 15%)", precio: 12000, categoria: { _id: 15, nombre: "Productos Gastrointestinales" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100044, nombre: "Paracetamol 500mg (Prueba 0%)", precio: 5000, categoria: { _id: 2, nombre: "Analgésicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } },
  { _id: 100045, nombre: "Loratadina 10mg (Prueba Vencido)", precio: 6000, categoria: { _id: 4, nombre: "Antihistamínicos" }, tipo_receta: { _id: 1, descripcion: "Venta libre" } }
]);

// --- 1.7 Lotes de stock --------------------------------------------

// Colección propia: la cantidad cambia en cada venta o reposición.
// EMBEBE los datos estables del medicamento y de la sucursal (no el precio, que cambia),
// para que las búsquedas de stock no necesiten $lookup. El _id embebido sirve como referencia.
// Comentario al final de cada línea: fecha de ingreso / fecha de vencimiento en dd-mm-aaaa.
// Los lotes 900000000000041 a 045 en Oracle usaban TRUNC(SYSDATE) +/- N días; aquí quedan
// con fechas fijas calculadas desde el 28-11-2026 (vencen en 5, 12, 25 y 60 días; el 045 venció hace 5).
db.lotes_stock.insertMany([
  { _id: 900000000000001, cantidad: 5, fecha_ingreso: new Date("2026-01-10"), fecha_vencimiento: new Date("2026-08-01"),   // 10-01-2026 / 01-08-2026
    medicamento: { _id: 100001, nombre: "Paracetamol 500mg", categoria: "Analgésicos" },
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago", tipo: "Farmacia" } },
  { _id: 900000000000002, cantidad: 250, fecha_ingreso: new Date("2026-01-05"), fecha_vencimiento: new Date("2027-01-15"),   // 05-01-2026 / 15-01-2027
    medicamento: { _id: 100001, nombre: "Paracetamol 500mg", categoria: "Analgésicos" },
    sucursal: { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega" } },
  { _id: 900000000000003, cantidad: 12, fecha_ingreso: new Date("2026-02-15"), fecha_vencimiento: new Date("2027-03-20"),   // 15-02-2026 / 20-03-2027
    medicamento: { _id: 100002, nombre: "Ibuprofeno 400mg", categoria: "Analgésicos" },
    sucursal: { _id: 1002, nombre: "Farmacia Providencia", tipo: "Farmacia" } },
  { _id: 900000000000004, cantidad: 150, fecha_ingreso: new Date("2026-02-01"), fecha_vencimiento: new Date("2027-09-10"),   // 01-02-2026 / 10-09-2027
    medicamento: { _id: 100002, nombre: "Ibuprofeno 400mg", categoria: "Analgésicos" },
    sucursal: { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega" } },
  { _id: 900000000000005, cantidad: 0, fecha_ingreso: new Date("2026-03-01"), fecha_vencimiento: new Date("2026-12-01"),   // 01-03-2026 / 01-12-2026
    medicamento: { _id: 100003, nombre: "Aspirina 100mg", categoria: "Analgésicos" },
    sucursal: { _id: 1003, nombre: "Farmacia Peñalolén", tipo: "Farmacia" } },
  { _id: 900000000000006, cantidad: 180, fecha_ingreso: new Date("2026-03-05"), fecha_vencimiento: new Date("2027-06-01"),   // 05-03-2026 / 01-06-2027
    medicamento: { _id: 100003, nombre: "Aspirina 100mg", categoria: "Analgésicos" },
    sucursal: { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega" } },
  { _id: 900000000000007, cantidad: 8, fecha_ingreso: new Date("2026-03-10"), fecha_vencimiento: new Date("2027-02-28"),   // 10-03-2026 / 28-02-2027
    medicamento: { _id: 100004, nombre: "Naproxeno 250mg", categoria: "Analgésicos" },
    sucursal: { _id: 1004, nombre: "Farmacia Ñuñoa", tipo: "Farmacia" } },
  { _id: 900000000000008, cantidad: 200, fecha_ingreso: new Date("2026-03-20"), fecha_vencimiento: new Date("2027-08-31"),   // 20-03-2026 / 31-08-2027
    medicamento: { _id: 100004, nombre: "Naproxeno 250mg", categoria: "Analgésicos" },
    sucursal: { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega" } },
  { _id: 900000000000009, cantidad: 10, fecha_ingreso: new Date("2026-04-05"), fecha_vencimiento: new Date("2026-09-30"),   // 05-04-2026 / 30-09-2026
    medicamento: { _id: 100005, nombre: "Amoxicilina 500mg", categoria: "Antibióticos" },
    sucursal: { _id: 1005, nombre: "Farmacia La Florida", tipo: "Farmacia" } },
  { _id: 900000000000010, cantidad: 120, fecha_ingreso: new Date("2026-04-01"), fecha_vencimiento: new Date("2027-04-30"),   // 01-04-2026 / 30-04-2027
    medicamento: { _id: 100005, nombre: "Amoxicilina 500mg", categoria: "Antibióticos" },
    sucursal: { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega" } },
  { _id: 900000000000011, cantidad: 15, fecha_ingreso: new Date("2026-05-01"), fecha_vencimiento: new Date("2027-05-20"),   // 01-05-2026 / 20-05-2027
    medicamento: { _id: 100006, nombre: "Ciprofloxacino 500mg", categoria: "Antibióticos" },
    sucursal: { _id: 1006, nombre: "Farmacia Maipú", tipo: "Farmacia" } },
  { _id: 900000000000012, cantidad: 90, fecha_ingreso: new Date("2026-05-10"), fecha_vencimiento: new Date("2027-12-15"),   // 10-05-2026 / 15-12-2027
    medicamento: { _id: 100006, nombre: "Ciprofloxacino 500mg", categoria: "Antibióticos" },
    sucursal: { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega" } },
  { _id: 900000000000013, cantidad: 3, fecha_ingreso: new Date("2026-06-01"), fecha_vencimiento: new Date("2027-03-01"),   // 01-06-2026 / 01-03-2027
    medicamento: { _id: 100007, nombre: "Azitromicina 500mg", categoria: "Antibióticos" },
    sucursal: { _id: 1007, nombre: "Farmacia Las Condes", tipo: "Farmacia" } },
  { _id: 900000000000014, cantidad: 200, fecha_ingreso: new Date("2026-06-05"), fecha_vencimiento: new Date("2027-09-01"),   // 05-06-2026 / 01-09-2027
    medicamento: { _id: 100007, nombre: "Azitromicina 500mg", categoria: "Antibióticos" },
    sucursal: { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega" } },
  { _id: 900000000000015, cantidad: 7, fecha_ingreso: new Date("2026-06-15"), fecha_vencimiento: new Date("2028-01-01"),   // 15-06-2026 / 01-01-2028
    medicamento: { _id: 100008, nombre: "Cefalexina 500mg", categoria: "Antibióticos" },
    sucursal: { _id: 1008, nombre: "Farmacia San Bernardo", tipo: "Farmacia" } },
  { _id: 900000000000016, cantidad: 300, fecha_ingreso: new Date("2026-06-20"), fecha_vencimiento: new Date("2028-06-01"),   // 20-06-2026 / 01-06-2028
    medicamento: { _id: 100008, nombre: "Cefalexina 500mg", categoria: "Antibióticos" },
    sucursal: { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega" } },
  { _id: 900000000000017, cantidad: 0, fecha_ingreso: new Date("2026-07-01"), fecha_vencimiento: new Date("2026-12-01"),   // 01-07-2026 / 01-12-2026
    medicamento: { _id: 100009, nombre: "Diclofenaco 50mg", categoria: "Antiinflamatorios" },
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago", tipo: "Farmacia" } },
  { _id: 900000000000018, cantidad: 180, fecha_ingreso: new Date("2026-07-05"), fecha_vencimiento: new Date("2027-04-30"),   // 05-07-2026 / 30-04-2027
    medicamento: { _id: 100009, nombre: "Diclofenaco 50mg", categoria: "Antiinflamatorios" },
    sucursal: { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega" } },
  { _id: 900000000000019, cantidad: 14, fecha_ingreso: new Date("2026-07-10"), fecha_vencimiento: new Date("2027-05-15"),   // 10-07-2026 / 15-05-2027
    medicamento: { _id: 100010, nombre: "Ketorolaco 10mg", categoria: "Antiinflamatorios" },
    sucursal: { _id: 1002, nombre: "Farmacia Providencia", tipo: "Farmacia" } },
  { _id: 900000000000020, cantidad: 220, fecha_ingreso: new Date("2026-07-15"), fecha_vencimiento: new Date("2027-11-30"),   // 15-07-2026 / 30-11-2027
    medicamento: { _id: 100010, nombre: "Ketorolaco 10mg", categoria: "Antiinflamatorios" },
    sucursal: { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega" } },
  { _id: 900000000000021, cantidad: 6, fecha_ingreso: new Date("2026-08-01"), fecha_vencimiento: new Date("2026-12-15"),   // 01-08-2026 / 15-12-2026
    medicamento: { _id: 100011, nombre: "Prednisona 5mg", categoria: "Antiinflamatorios" },
    sucursal: { _id: 1003, nombre: "Farmacia Peñalolén", tipo: "Farmacia" } },
  { _id: 900000000000022, cantidad: 160, fecha_ingreso: new Date("2026-08-05"), fecha_vencimiento: new Date("2027-06-30"),   // 05-08-2026 / 30-06-2027
    medicamento: { _id: 100011, nombre: "Prednisona 5mg", categoria: "Antiinflamatorios" },
    sucursal: { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega" } },
  { _id: 900000000000023, cantidad: 9, fecha_ingreso: new Date("2026-08-10"), fecha_vencimiento: new Date("2027-01-31"),   // 10-08-2026 / 31-01-2027
    medicamento: { _id: 100012, nombre: "Meloxicam 15mg", categoria: "Antiinflamatorios" },
    sucursal: { _id: 1004, nombre: "Farmacia Ñuñoa", tipo: "Farmacia" } },
  { _id: 900000000000024, cantidad: 190, fecha_ingreso: new Date("2026-08-15"), fecha_vencimiento: new Date("2027-07-31"),   // 15-08-2026 / 31-07-2027
    medicamento: { _id: 100012, nombre: "Meloxicam 15mg", categoria: "Antiinflamatorios" },
    sucursal: { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega" } },
  { _id: 900000000000025, cantidad: 0, fecha_ingreso: new Date("2026-09-01"), fecha_vencimiento: new Date("2027-11-01"),   // 01-09-2026 / 01-11-2027
    medicamento: { _id: 100013, nombre: "Loratadina 10mg", categoria: "Antihistamínicos" },
    sucursal: { _id: 1005, nombre: "Farmacia La Florida", tipo: "Farmacia" } },
  { _id: 900000000000026, cantidad: 220, fecha_ingreso: new Date("2026-09-05"), fecha_vencimiento: new Date("2027-05-20"),   // 05-09-2026 / 20-05-2027
    medicamento: { _id: 100013, nombre: "Loratadina 10mg", categoria: "Antihistamínicos" },
    sucursal: { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega" } },
  { _id: 900000000000027, cantidad: 11, fecha_ingreso: new Date("2026-09-10"), fecha_vencimiento: new Date("2027-02-01"),   // 10-09-2026 / 01-02-2027
    medicamento: { _id: 100014, nombre: "Cetirizina 10mg", categoria: "Antihistamínicos" },
    sucursal: { _id: 1006, nombre: "Farmacia Maipú", tipo: "Farmacia" } },
  { _id: 900000000000028, cantidad: 200, fecha_ingreso: new Date("2026-09-15"), fecha_vencimiento: new Date("2027-08-01"),   // 15-09-2026 / 01-08-2027
    medicamento: { _id: 100014, nombre: "Cetirizina 10mg", categoria: "Antihistamínicos" },
    sucursal: { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega" } },
  { _id: 900000000000029, cantidad: 15, fecha_ingreso: new Date("2026-10-01"), fecha_vencimiento: new Date("2027-03-01"),   // 01-10-2026 / 01-03-2027
    medicamento: { _id: 100015, nombre: "Fexofenadina 120mg", categoria: "Antihistamínicos" },
    sucursal: { _id: 1007, nombre: "Farmacia Las Condes", tipo: "Farmacia" } },
  { _id: 900000000000030, cantidad: 180, fecha_ingreso: new Date("2026-10-05"), fecha_vencimiento: new Date("2027-09-01"),   // 05-10-2026 / 01-09-2027
    medicamento: { _id: 100015, nombre: "Fexofenadina 120mg", categoria: "Antihistamínicos" },
    sucursal: { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega" } },
  { _id: 900000000000031, cantidad: 4, fecha_ingreso: new Date("2026-10-10"), fecha_vencimiento: new Date("2027-12-01"),   // 10-10-2026 / 01-12-2027
    medicamento: { _id: 100016, nombre: "Clorfenamina 4mg", categoria: "Antihistamínicos" },
    sucursal: { _id: 1008, nombre: "Farmacia San Bernardo", tipo: "Farmacia" } },
  { _id: 900000000000032, cantidad: 210, fecha_ingreso: new Date("2026-10-15"), fecha_vencimiento: new Date("2027-06-01"),   // 15-10-2026 / 01-06-2027
    medicamento: { _id: 100016, nombre: "Clorfenamina 4mg", categoria: "Antihistamínicos" },
    sucursal: { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega" } },
  { _id: 900000000000033, cantidad: 7, fecha_ingreso: new Date("2026-11-01"), fecha_vencimiento: new Date("2027-03-01"),   // 01-11-2026 / 01-03-2027
    medicamento: { _id: 100017, nombre: "Metamizol 500mg", categoria: "Antipiréticos" },
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago", tipo: "Farmacia" } },
  { _id: 900000000000034, cantidad: 200, fecha_ingreso: new Date("2026-11-05"), fecha_vencimiento: new Date("2027-09-01"),   // 05-11-2026 / 01-09-2027
    medicamento: { _id: 100017, nombre: "Metamizol 500mg", categoria: "Antipiréticos" },
    sucursal: { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega" } },
  { _id: 900000000000035, cantidad: 2, fecha_ingreso: new Date("2026-11-10"), fecha_vencimiento: new Date("2027-12-15"),   // 10-11-2026 / 15-12-2027
    medicamento: { _id: 100018, nombre: "Ibuprofeno suspensión pediátrica", categoria: "Antipiréticos" },
    sucursal: { _id: 1002, nombre: "Farmacia Providencia", tipo: "Farmacia" } },
  { _id: 900000000000036, cantidad: 150, fecha_ingreso: new Date("2026-11-15"), fecha_vencimiento: new Date("2027-07-15"),   // 15-11-2026 / 15-07-2027
    medicamento: { _id: 100018, nombre: "Ibuprofeno suspensión pediátrica", categoria: "Antipiréticos" },
    sucursal: { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega" } },
  { _id: 900000000000037, cantidad: 13, fecha_ingreso: new Date("2026-12-01"), fecha_vencimiento: new Date("2027-01-15"),   // 01-12-2026 / 15-01-2027
    medicamento: { _id: 100019, nombre: "Paracetamol suspensión pediátrica", categoria: "Antipiréticos" },
    sucursal: { _id: 1003, nombre: "Farmacia Peñalolén", tipo: "Farmacia" } },
  { _id: 900000000000038, cantidad: 180, fecha_ingreso: new Date("2026-12-05"), fecha_vencimiento: new Date("2027-08-15"),   // 05-12-2026 / 15-08-2027
    medicamento: { _id: 100019, nombre: "Paracetamol suspensión pediátrica", categoria: "Antipiréticos" },
    sucursal: { _id: 2001, nombre: "Bodega Central Nos", tipo: "Bodega" } },
  { _id: 900000000000039, cantidad: 0, fecha_ingreso: new Date("2026-12-10"), fecha_vencimiento: new Date("2027-11-30"),   // 10-12-2026 / 30-11-2027
    medicamento: { _id: 100020, nombre: "Ácido acetilsalicílico 500mg", categoria: "Antipiréticos" },
    sucursal: { _id: 1004, nombre: "Farmacia Ñuñoa", tipo: "Farmacia" } },
  { _id: 900000000000040, cantidad: 200, fecha_ingreso: new Date("2026-12-15"), fecha_vencimiento: new Date("2027-12-31"),   // 15-12-2026 / 31-12-2027
    medicamento: { _id: 100020, nombre: "Ácido acetilsalicílico 500mg", categoria: "Antipiréticos" },
    sucursal: { _id: 2002, nombre: "Bodega Oriente", tipo: "Bodega" } },
  { _id: 900000000000041, cantidad: 50, fecha_ingreso: new Date("2026-11-18"), fecha_vencimiento: new Date("2026-12-03"),   // 18-11-2026 / 03-12-2026
    medicamento: { _id: 100041, nombre: "Amoxicilina 500mg (Prueba 50%)", categoria: "Antibióticos" },
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago", tipo: "Farmacia" } },
  { _id: 900000000000042, cantidad: 40, fecha_ingreso: new Date("2026-11-18"), fecha_vencimiento: new Date("2026-12-10"),   // 18-11-2026 / 10-12-2026
    medicamento: { _id: 100042, nombre: "Ibuprofeno 600mg (Prueba 30%)", categoria: "Analgésicos" },
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago", tipo: "Farmacia" } },
  { _id: 900000000000043, cantidad: 30, fecha_ingreso: new Date("2026-11-18"), fecha_vencimiento: new Date("2026-12-23"),   // 18-11-2026 / 23-12-2026
    medicamento: { _id: 100043, nombre: "Omeprazol 20mg (Prueba 15%)", categoria: "Productos Gastrointestinales" },
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago", tipo: "Farmacia" } },
  { _id: 900000000000044, cantidad: 100, fecha_ingreso: new Date("2026-11-18"), fecha_vencimiento: new Date("2027-01-27"),   // 18-11-2026 / 27-01-2027
    medicamento: { _id: 100044, nombre: "Paracetamol 500mg (Prueba 0%)", categoria: "Analgésicos" },
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago", tipo: "Farmacia" } },
  { _id: 900000000000045, cantidad: 20, fecha_ingreso: new Date("2026-10-29"), fecha_vencimiento: new Date("2026-11-23"),   // 29-10-2026 / 23-11-2026
    medicamento: { _id: 100045, nombre: "Loratadina 10mg (Prueba Vencido)", categoria: "Antihistamínicos" },
    sucursal: { _id: 1001, nombre: "Farmacia Central Santiago", tipo: "Farmacia" } }
]);

// --- 1.8 Ventas (venta + detalle_venta) ----------------------------

// Cada venta EMBEBE sus líneas de detalle (en Oracle: tabla detalle_venta con PK id_venta + id_lote).
db.ventas.insertMany([
  { _id: 500001, id_cliente: 7001, id_empleado: 6003, id_sucursal: 1001, fecha: new Date("2026-09-10"), total: 2400,   // 10-09-2026
    detalle: [
      { id_lote: 900000000000001, cantidad: 2, precio_normal: 1200, porcentaje_descuento: 0, precio_final: 1200, subtotal: 2400 }
    ] },
  { _id: 500002, id_cliente: 7002, id_empleado: 6006, id_sucursal: 1002, fecha: new Date("2026-09-11"), total: 3000,   // 11-09-2026
    detalle: [
      { id_lote: 900000000000003, cantidad: 2, precio_normal: 1500, porcentaje_descuento: 0, precio_final: 1500, subtotal: 3000 }
    ] },
  { _id: 500003, id_cliente: 7003, id_empleado: 6009, id_sucursal: 1003, fecha: new Date("2026-09-12"), total: 5600,   // 12-09-2026
    detalle: [
      { id_lote: 900000000000007, cantidad: 2, precio_normal: 1800, porcentaje_descuento: 0, precio_final: 1800, subtotal: 3600 },
      { id_lote: 900000000000017, cantidad: 1, precio_normal: 2000, porcentaje_descuento: 0, precio_final: 2000, subtotal: 2000 }
    ] },
  { _id: 500004, id_cliente: 7004, id_empleado: 6012, id_sucursal: 1004, fecha: new Date("2026-09-13"), total: 3600,   // 13-09-2026
    detalle: [
      { id_lote: 900000000000007, cantidad: 2, precio_normal: 1800, porcentaje_descuento: 0, precio_final: 1800, subtotal: 3600 }
    ] },
  { _id: 500005, id_cliente: 7005, id_empleado: 6015, id_sucursal: 1005, fecha: new Date("2026-09-14"), total: 7000,   // 14-09-2026
    detalle: [
      { id_lote: 900000000000009, cantidad: 2, precio_normal: 3500, porcentaje_descuento: 0, precio_final: 3500, subtotal: 7000 }
    ] },
  { _id: 500006, id_cliente: 7006, id_empleado: 6018, id_sucursal: 1006, fecha: new Date("2026-09-15"), total: 8400,   // 15-09-2026
    detalle: [
      { id_lote: 900000000000011, cantidad: 2, precio_normal: 4200, porcentaje_descuento: 0, precio_final: 4200, subtotal: 8400 }
    ] }
]);

// --- 1.9 Envíos de bodega (envio_bodega + detalle_envio + estado_envio)

db.envios_bodega.insertMany([
  { _id: 800001, id_sucursal_origen: 2001, id_sucursal_destino: 1001, fecha_envio: new Date("2026-09-15"), estado: "En Tránsito",   // 15-09-2026
    detalle: [ { id_lote: 900000000000002, cantidad: 50, observacion: "Reposición Paracetamol" } ] },
  { _id: 800002, id_sucursal_origen: 2002, id_sucursal_destino: 1002, fecha_envio: new Date("2026-09-16"), estado: "Finalizado",   // 16-09-2026
    detalle: [ { id_lote: 900000000000004, cantidad: 30, observacion: "Reposición Ibuprofeno" } ] },
  { _id: 800003, id_sucursal_origen: 2001, id_sucursal_destino: 1003, fecha_envio: new Date("2026-09-17"), estado: "Pendiente",   // 17-09-2026
    detalle: [ { id_lote: 900000000000006, cantidad: 40, observacion: "Reposición Aspirina" } ] }
]);
// --- 1.10 Alertas de inventario iniciales (las 3 de Oracle) ----------

db.alertas_inventario.insertMany([
  { _id: 1001, tipo: "STOCK_CRITICO", sucursal: { _id: 1003, nombre: "Farmacia Peñalolén" }, medicamento: { _id: 100003, nombre: "Aspirina 100mg" },
    cantidad: 0, mensaje: "Stock crítico: Lote 900000000000005 sin existencias.", fecha_registro: new Date("2026-09-15"), estado: "pendiente" },   // 15-09-2026
  { _id: 1002, tipo: "STOCK_CRITICO", sucursal: { _id: 1001, nombre: "Farmacia Central Santiago" }, medicamento: { _id: 100009, nombre: "Diclofenaco 50mg" },
    cantidad: 0, mensaje: "Stock crítico: Lote 900000000000017 sin existencias.", fecha_registro: new Date("2026-09-15"), estado: "pendiente" },   // 15-09-2026
  { _id: 1003, tipo: "STOCK_CRITICO", sucursal: { _id: 1005, nombre: "Farmacia La Florida" }, medicamento: { _id: 100013, nombre: "Loratadina 10mg" },
    cantidad: 0, mensaje: "Stock crítico: Lote 900000000000025 sin existencias.", fecha_registro: new Date("2026-09-16"), estado: "pendiente" }    // 16-09-2026
]);

// Verificación de la carga. Esperado según Oracle: 10 sucursales, 30 empleados, 45 medicamentos y 45 lotes.
use("farmaCentral");
db.sucursales.countDocuments();
use("farmaCentral");
db.empleados.countDocuments();
use("farmaCentral");
db.medicamentos.countDocuments();
use("farmaCentral");
db.lotes_stock.countDocuments();


// =====================================================================
// 2. READ: búsqueda general de problemas de stock en las farmacias
// =====================================================================

// Lotes vencidos (fecha de vencimiento anterior al 28-11-2026) en todas las farmacias.
// Resultado: 3 lotes (Paracetamol en Central Santiago, Amoxicilina en La Florida
// y Loratadina de prueba en Central Santiago).
use("farmaCentral");
db.lotes_stock.find(
  { fecha_vencimiento: { $lt: new Date("2026-11-28") }, "sucursal.tipo": "Farmacia" },
  { "sucursal.nombre": 1, "medicamento.nombre": 1, cantidad: 1, fecha_vencimiento: 1 }
);

// Stock crítico: medicamentos con 15 unidades vigentes o menos por farmacia
// (GROUP BY sucursal, medicamento HAVING SUM(cantidad) <= 15). Resultado: 18 casos.
use("farmaCentral");
db.lotes_stock.aggregate([
  { $match: { fecha_vencimiento: { $gte: new Date("2026-11-28") }, "sucursal.tipo": "Farmacia" } },
  { $group: { _id: { sucursal: "$sucursal", medicamento: "$medicamento.nombre" }, total: { $sum: "$cantidad" } } },
  { $match: { total: { $lte: 15 } } },
  { $sort: { "_id.sucursal._id": 1, total: 1 } }
]);

// Validación antes de registrar: alertas que YA están pendientes, para no duplicarlas.
// Resultado: las 3 alertas de Oracle cubren 3 de los 18 casos (Aspirina, Diclofenaco y Loratadina).
use("farmaCentral");
db.alertas_inventario.find({ estado: "pendiente" }, { "sucursal.nombre": 1, "medicamento.nombre": 1 });


// =====================================================================
// 3. CREATE: registro de las alertas encontradas
// =====================================================================
// 3 alertas de vencimiento + 15 de stock crítico (los otros 3 casos ya tenían alerta).
use("farmaCentral");
db.alertas_inventario.insertMany([
  // Vencidos
  { tipo: "VENCIDO", sucursal: { _id: 1001, nombre: "Farmacia Central Santiago" }, medicamento: { _id: 100001, nombre: "Paracetamol 500mg" }, id_lote: 900000000000001, cantidad: 5, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "VENCIDO", sucursal: { _id: 1001, nombre: "Farmacia Central Santiago" }, medicamento: { _id: 100045, nombre: "Loratadina 10mg (Prueba Vencido)" }, id_lote: 900000000000045, cantidad: 20, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "VENCIDO", sucursal: { _id: 1005, nombre: "Farmacia La Florida" }, medicamento: { _id: 100005, nombre: "Amoxicilina 500mg" }, id_lote: 900000000000009, cantidad: 10, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  // Stock crítico
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1001, nombre: "Farmacia Central Santiago" }, medicamento: { _id: 100017, nombre: "Metamizol 500mg" }, cantidad: 7, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1002, nombre: "Farmacia Providencia" }, medicamento: { _id: 100018, nombre: "Ibuprofeno suspensión pediátrica" }, cantidad: 2, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1002, nombre: "Farmacia Providencia" }, medicamento: { _id: 100002, nombre: "Ibuprofeno 400mg" }, cantidad: 12, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1002, nombre: "Farmacia Providencia" }, medicamento: { _id: 100010, nombre: "Ketorolaco 10mg" }, cantidad: 14, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1003, nombre: "Farmacia Peñalolén" }, medicamento: { _id: 100011, nombre: "Prednisona 5mg" }, cantidad: 6, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1003, nombre: "Farmacia Peñalolén" }, medicamento: { _id: 100019, nombre: "Paracetamol suspensión pediátrica" }, cantidad: 13, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1004, nombre: "Farmacia Ñuñoa" }, medicamento: { _id: 100020, nombre: "Ácido acetilsalicílico 500mg" }, cantidad: 0, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1004, nombre: "Farmacia Ñuñoa" }, medicamento: { _id: 100004, nombre: "Naproxeno 250mg" }, cantidad: 8, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1004, nombre: "Farmacia Ñuñoa" }, medicamento: { _id: 100012, nombre: "Meloxicam 15mg" }, cantidad: 9, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1006, nombre: "Farmacia Maipú" }, medicamento: { _id: 100014, nombre: "Cetirizina 10mg" }, cantidad: 11, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1006, nombre: "Farmacia Maipú" }, medicamento: { _id: 100006, nombre: "Ciprofloxacino 500mg" }, cantidad: 15, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1007, nombre: "Farmacia Las Condes" }, medicamento: { _id: 100007, nombre: "Azitromicina 500mg" }, cantidad: 3, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1007, nombre: "Farmacia Las Condes" }, medicamento: { _id: 100015, nombre: "Fexofenadina 120mg" }, cantidad: 15, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1008, nombre: "Farmacia San Bernardo" }, medicamento: { _id: 100016, nombre: "Clorfenamina 4mg" }, cantidad: 4, fecha_registro: new Date("2026-11-28"), estado: "pendiente" },
  { tipo: "STOCK_CRITICO", sucursal: { _id: 1008, nombre: "Farmacia San Bernardo" }, medicamento: { _id: 100008, nombre: "Cefalexina 500mg" }, cantidad: 7, fecha_registro: new Date("2026-11-28"), estado: "pendiente" }
]);

// Verificación: 21 alertas pendientes (3 de Oracle + 18 nuevas).
use("farmaCentral");
db.alertas_inventario.countDocuments({ estado: "pendiente" });


// =====================================================================
// 4. UPDATE: reposición desde la bodega y cierre de la alerta
// =====================================================================
// Caso: Metamizol 500mg tiene 7 unidades en Farmacia Central Santiago (lote ...033).

// Validación (READ): bodega con al menos 50 unidades vigentes. Resultado: lote ...034 de Bodega Central Nos (200 un.).
use("farmaCentral");
db.lotes_stock.find(
  { "medicamento._id": 100017, "sucursal.tipo": "Bodega", cantidad: { $gte: 50 }, fecha_vencimiento: { $gte: new Date("2026-11-28") } },
  { "sucursal.nombre": 1, cantidad: 1 }
);

// Descuenta 50 unidades de la bodega. El filtro cantidad >= 50 es la validación:
// si no hubiera stock suficiente, matchedCount sería 0 y no se descontaría nada.
use("farmaCentral");
db.lotes_stock.updateOne({ _id: 900000000000034, cantidad: { $gte: 50 } }, { $inc: { cantidad: -50 } });

// Suma las 50 unidades al lote de la farmacia (7 -> 57).
use("farmaCentral");
db.lotes_stock.updateOne({ _id: 900000000000033 }, { $inc: { cantidad: 50 } });

// La alerta queda atendida, con el registro de la acción.
use("farmaCentral");
db.alertas_inventario.updateOne(
  { tipo: "STOCK_CRITICO", "sucursal._id": 1001, "medicamento._id": 100017, estado: "pendiente" },
  { $set: { estado: "atendida", accion: "Reposición de 50 un. desde Bodega Central Nos", fecha_atencion: new Date("2026-11-28") } }
);


// =====================================================================
// 5. DELETE: eliminación del lote vencido retirado y de las alertas atendidas
// =====================================================================
// Caso: el lote ...045 (Loratadina de prueba, vencido el 23-11-2026) se retira de la farmacia.

// Validación (READ): ninguna venta debe usar el lote (en Oracle lo impedía la clave foránea). Resultado: 0.
use("farmaCentral");
db.ventas.countDocuments({ "detalle.id_lote": 900000000000045 });

// Elimina el lote. El filtro de fecha es la validación: solo se elimina si está vencido.
use("farmaCentral");
db.lotes_stock.deleteOne({ _id: 900000000000045, fecha_vencimiento: { $lt: new Date("2026-11-28") } });

// Su alerta de vencimiento queda atendida.
use("farmaCentral");
db.alertas_inventario.updateOne(
  { tipo: "VENCIDO", id_lote: 900000000000045 },
  { $set: { estado: "atendida", accion: "Lote retirado y eliminado", fecha_atencion: new Date("2026-11-28") } }
);

// Elimina las alertas atendidas (Metamizol y Loratadina). Resultado: deletedCount 2.
use("farmaCentral");
db.alertas_inventario.deleteMany({ estado: "atendida" });

// Estado final: 19 alertas pendientes y 44 lotes.
use("farmaCentral");
db.alertas_inventario.countDocuments({ estado: "pendiente" });
db.lotes_stock.countDocuments();
