# FARMA CENTRAL: plsql-mdb-farmacentral

Trabajo grupal de Taller de Base de Datos (BDY1103, Duoc UC) sobre Farma Central, una cadena de farmacias que necesita controlar su inventario.
El repositorio junta las tres evaluaciones parciales (un bloque anónimo PL/SQL, paquetes y triggers en Oracle, y la conversión de la base a MongoDB) y la evaluación final transversal, que integra Oracle y MongoDB.
Es un respaldo del trabajo realizado: las contribuciones de los integrantes no son rastreables de acuerdo al historial de este repositorio.

## INTEGRANTES
- Alberto Conejeros Conejeros
- Willy Rodríguez
- Manuel Valenzuela

## CONTENIDO
````
plsql-mdb-farmacentral/
├── 05_MER.html                         : Modelo entidad-relación de la base de datos, para ver en el navegador.
├── bloqueAnonimo/                      : Evaluación 1. Bloque anónimo PL/SQL de control de inventario.
│   ├── 00_scripts_utiles.sql           : Para eliminar tablas, casos de prueba, etc.
│   ├── 01_nuevo_usuario.sql            : Crea un usuario para abrir una conexión nueva en SQLPlus.
│   ├── 02_tablas_farma_central.sql     : Crea las tablas de la base de datos.
│   ├── 03_datos_farma_central.sql      : Inserta los datos.
│   ├── 04_inventario.sql               : Bloque anónimo que busca problemas de stock por sucursal.
│   └── 06_presentacion.pdf             : Diapositivas de la presentación.
├── packages-triggers/                  : Evaluación 2. Paquetes y triggers en Oracle.
│   ├── 01_tablas_farma_central.sql     : Crea secuencias y tablas (19) e inserta todos los datos.
│   └── 02_packages.sql                 : Paquetes de ventas e inventario, triggers de auditoría y llamadas de prueba.
├── noRelacional-mongodb/               : Evaluación 3. La misma base en MongoDB.
│   ├── farmaCentral.mongodb.js         : Carga todos los datos y demuestra el CRUD de alertas de inventario.
│   ├── informe_farmaCentral.docx       : Informe de la evaluación (también en .pdf).
│   └── presentacion_farmaCentral.pptx  : Diapositivas con notas para presentar.
└── evaluacionTransversal/              : Evaluación final transversal. Oracle y MongoDB trabajando juntos.
    ├── 01_tablas_farma_central.sql     : Secuencias, tablas (19) y datos, con las mejoras de esta entrega.
    ├── 02_packages.sql                 : Paquetes corregidos, exportación de alertas a MongoDB, triggers y llamadas de prueba.
    ├── farmaCentral.mongodb.js         : Alertas exportadas por Oracle y CRUD del seguimiento de alertas.
    ├── informe_farmaCentral_ET.docx    : Informe de la evaluación (también en .pdf).
    └── presentacion_farmaCentral_ET.pptx : Diapositivas con notas para la defensa.
````

## RESUMEN POR CARPETA

### bloqueAnonimo
Un bloque PL/SQL recorre las farmacias y busca dos tipos de problema:
1. Lotes vencidos: fecha de vencimiento menor a la fecha actual.
2. Stock bajo: medicamentos cuyos lotes vigentes suman 15 unidades o menos en una misma sucursal.

Cada caso se imprime en consola y se registra en la tabla alerta_inventario.

### packages-triggers
La base crece a 19 tablas y la lógica pasa a dos paquetes:
- pkg_ventas_farmacia: procesa una venta. Valida cliente, empleado, sucursal y stock, aplica descuento por vencimiento y descuenta stock desde el lote que vence primero (FEFO).
- pkg_inventario_precios: evalúa las alertas por sucursal y genera ofertas para los lotes que vencen en los próximos 30 días.

Dos triggers auditan cada cambio de stock y cada venta registrada.

### noRelacional-mongodb
Se llevan los mismos datos de packages-triggers a MongoDB. Las tablas con datos quedan en 10 colecciones: lo que se lee junto va embebido. Por ejemplo, cada lote trae el nombre del medicamento y el tipo de su sucursal.

El CRUD imita una parte del paquete de inventario, el ciclo de una alerta:
1. READ: búsqueda general de lotes vencidos y de stock crítico en todas las farmacias.
2. CREATE: se registran las alertas que corresponden, sin duplicar las que ya existen.
3. UPDATE: la bodega repone un medicamento crítico y la alerta queda atendida.
4. DELETE: se elimina un lote vencido sin ventas y luego las alertas atendidas.

Solo se usan operaciones de MongoDB. Las validaciones se hacen con una consulta previa o con el filtro de la misma operación.
Las búsquedas usan una fecha fija (28-11-2026) para que el resultado sea siempre el mismo.

### evaluacionTransversal
Se parte de packages-triggers con sus errores corregidos, y cada motor queda a cargo de una parte del negocio:
- Oracle es la fuente de verdad: ventas con FEFO, descuento por lote, stock, auditoría y detección de alertas.
- MongoDB lleva el seguimiento de las alertas: qué bodega repone y cuándo se recibe. Nunca modifica stock.

Cambios principales en Oracle:
1. El descuento se calcula para cada lote vendido, con una sola función pública que guarda la regla.
2. La venta usa SAVEPOINT y bloquea los lotes con FOR UPDATE. La auditoría ya no falla cuando el cambio de stock no viene de una venta.
3. Una función privada evita alertas repetidas en el mismo día. Se agregó una función sin parámetros (f_contar_lotes_vencidos).
4. p_exportar_alertas_mongo imprime las alertas del día como un insertMany listo para MongoDB.
5. El trigger de fila audita si un lote entra, cambia o se retira, y si fue por una venta o un ajuste. El de sentencia impide borrar ventas.

En MongoDB hay dos colecciones: alertas_inventario, con su historial embebido, y solicitudes_reposicion, la cola de trabajo de cada bodega.
1. CREATE: carga de las alertas exportadas y registro de solicitudes de reposición.
2. READ: alertas pendientes, resumen por sucursal, bodegas que pueden reponer ($unwind) y cola de la bodega ($lookup).
3. UPDATE: el estado cambia con $set y cada paso se agrega al historial con $push.
4. DELETE: la solicitud recibida sale de la cola; su información queda en el historial de la alerta.

Los resultados de Oracle dependen del día de ejecución, porque los datos de prueba usan SYSDATE. Los de MongoDB no, porque el script trae una exportación guardada.

## INSTRUCCIONES

### bloqueAnonimo
  1. Abrir SQLPlus, iniciar como `/as sysdba`, pegar el contenido de 01_nuevo_usuario.sql y crear el usuario.
  2. Crear una nueva conexión de nombre `farma_central` usando el usuario recién creado.
  3. Abrir una `Hoja de trabajo de SQL` y ejecutar 02_tablas_farma_central.sql y luego 03_datos_farma_central.sql.
  4. Ejecutar 04_inventario.sql. Los comentarios del script explican cada parte.

### packages-triggers
  1. Usar la misma conexión `farma_central`.
  2. Ejecutar 01_tablas_farma_central.sql. La primera vez los DROP del inicio dan error porque los objetos no existen; no afecta.
  3. Ejecutar 02_packages.sql. Al final están las llamadas de prueba y las consultas para revisar ventas, stock y auditoría.

### noRelacional-mongodb
  1. Abrir farmaCentral.mongodb.js en VS Code con la extensión MongoDB for VS Code y conectarse al cluster.
  2. Ejecutar con `Run` (Playground). El script borra y vuelve a crear la base `farmaCentral`, así que se puede repetir desde cero.
  3. Para ver el resultado de un paso, seleccionar el comando y ejecutar solo la selección.

### evaluacionTransversal
  1. Usar la misma conexión `farma_central` y ejecutar 01_tablas_farma_central.sql y luego 02_packages.sql.
  2. La llamada 2.1 de 02_packages.sql imprime el insertMany de las alertas del día. Los datos de prueba dependen de SYSDATE, así que cambia según el día.
  3. Abrir farmaCentral.mongodb.js en VS Code y ejecutar con `Run`. El script trae la exportación del 14-12-2026; para usar una nueva, reemplazar el insertMany de la sección 1.
