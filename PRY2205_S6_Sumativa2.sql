/*
===============================================================================
PRY2205 - CONSULTA DE BASES DE DATOS
SEMANA 6 - ACTIVIDAD SUMATIVA 2
BANK OF BONK
Solución de los casos 1, 2 y 3

Instrucciones:
- Ejecutar conectado con el usuario PRY2205_S6.
- Ejecutar previamente el script oficial de creación y población del esquema.
- El año de análisis se determina dinámicamente a partir de SYSDATE.
- Caso 1 solicita por pantalla la cantidad mínima de transacciones.
===============================================================================
*/


/*=============================================================================
  CASO 1: REPORTERÍA DE CLIENTES
  Se consideran transacciones del año calendario anterior.
  La subconsulta INTERSECT identifica tarjetas que cumplen simultáneamente:
  1) Alcanzan la cantidad mínima de transacciones ingresada por el usuario.
  2) Registran al menos un avance o súper avance en efectivo.
=============================================================================*/

SELECT
    INITCAP(TRIM(c.pnombre || ' ' || c.appaterno || ' ' ||
                 NVL(c.apmaterno, ''))) AS "Nombre Cliente",
    TO_CHAR(c.numrun, 'FM999G999G999',
            'NLS_NUMERIC_CHARACTERS='',.''') || '-' ||
            UPPER(c.dvrun) AS "RUT Cliente",
    TO_CHAR(c.fecha_inscripcion, 'MM-YYYY') AS "Fecha Inscripción",
    CASE
        WHEN c.cod_region IN (1, 2, 3, 4, 15) THEN 'Norte'
        WHEN c.cod_region IN (5, 6, 7, 8, 13, 16) THEN 'Centro'
        WHEN c.cod_region IN (9, 10, 11, 12, 14) THEN 'Sur'
        ELSE 'Sin Clasificar'
    END AS "Zona Cliente",
    tc.nombre_tipo_cliente AS "Tipo Cliente",
    COUNT(t.nro_transaccion) AS "Transacciones",
    tar.nro_tarjeta AS "Número Tarjeta",
    '$' || TO_CHAR(tar.cupo_compra, 'FM999G999G999',
                   'NLS_NUMERIC_CHARACTERS='',.''') AS "Cupo Compra",
    '$' || TO_CHAR(tar.cupo_disp_compra, 'FM999G999G999',
                   'NLS_NUMERIC_CHARACTERS='',.''') AS "Cupo Disponible",
    ROUND(
        NVL(tar.cupo_disp_compra / NULLIF(tar.cupo_compra, 0) * 100, 0)
    ) AS "Disponibilidad %"
FROM cliente c
    INNER JOIN tipo_cliente tc
        ON tc.cod_tipo_cliente = c.cod_tipo_cliente
    INNER JOIN tarjeta_cliente tar
        ON tar.numrun = c.numrun
    INNER JOIN transaccion_tarjeta_cliente t
        ON t.nro_tarjeta = tar.nro_tarjeta
WHERE t.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
  AND t.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
  AND tar.nro_tarjeta IN
      (
          /* INTERSECT: tarjetas que cumplen las dos condiciones solicitadas. */
          SELECT t1.nro_tarjeta
          FROM transaccion_tarjeta_cliente t1
          WHERE t1.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
            AND t1.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
          GROUP BY t1.nro_tarjeta
          HAVING COUNT(*) >= TO_NUMBER('&cantidad_minima')

          INTERSECT

          SELECT DISTINCT t2.nro_tarjeta
          FROM transaccion_tarjeta_cliente t2
              INNER JOIN tipo_transaccion_tarjeta tt2
                  ON tt2.cod_tptran_tarjeta = t2.cod_tptran_tarjeta
              INNER JOIN producto p2
                  ON p2.cod_producto = tt2.cod_producto
          WHERE t2.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
            AND t2.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
            AND p2.cod_producto = 1
            AND UPPER(tt2.nombre_tptran_tarjeta) IN
                ('AVANCE EN EFECTIVO', 'SPER AVANCE EN EFECTIVO')
      )
GROUP BY
    c.pnombre,
    c.appaterno,
    c.apmaterno,
    c.numrun,
    c.dvrun,
    c.fecha_inscripcion,
    c.cod_region,
    tc.nombre_tipo_cliente,
    tar.nro_tarjeta,
    tar.cupo_compra,
    tar.cupo_disp_compra
ORDER BY
    COUNT(t.nro_transaccion) DESC,
    "Zona Cliente" ASC,
    "Nombre Cliente" ASC;


/*=============================================================================
  CASO 2: RESUMEN DE COMPRA
  Se refresca el contenido de la tabla y se insertan clientes inscritos en los
  diez años calendario anteriores (sin incluir el año actual) que posean al
  menos una tarjeta. El LEFT JOIN conserva clientes sin transacciones durante
  el año calendario anterior; para ellos el monto acumulado será cero.
=============================================================================*/

DELETE FROM resumen_compra_avance_puntos;

INSERT INTO resumen_compra_avance_puntos
    (run_cliente, nombre_cliente, monto_compras_avances,
     categorizacion_cliente, puntos)
SELECT
    TO_CHAR(c.numrun, 'FM999G999G999',
            'NLS_NUMERIC_CHARACTERS='',.''') || '-' ||
            LOWER(c.dvrun) AS run_cliente,
    INITCAP(TRIM(
        c.pnombre || ' ' ||
        NVL(c.snombre || ' ', '') ||
        c.appaterno || ' ' ||
        NVL(c.apmaterno, '')
    )) AS nombre_cliente,
    '$' || TO_CHAR(NVL(SUM(t.monto_transaccion), 0),
                   'FM999G999G999G990',
                   'NLS_NUMERIC_CHARACTERS='',.''') AS monto_compras_avances,
    CASE
        WHEN NVL(SUM(t.monto_transaccion), 0) < 100000 THEN 'SIN CATEGORIA'
        WHEN NVL(SUM(t.monto_transaccion), 0) <= 1000000 THEN 'BRONCE'
        WHEN NVL(SUM(t.monto_transaccion), 0) <= 4000000 THEN 'PLATA'
        WHEN NVL(SUM(t.monto_transaccion), 0) <= 8000000 THEN 'SILVER'
        WHEN NVL(SUM(t.monto_transaccion), 0) <= 15000000 THEN 'GOLD'
        ELSE 'PLATINUM'
    END AS categorizacion_cliente,
    0 AS puntos
FROM cliente c
    INNER JOIN tarjeta_cliente tar
        ON tar.numrun = c.numrun
    LEFT JOIN transaccion_tarjeta_cliente t
        ON t.nro_tarjeta = tar.nro_tarjeta
       AND t.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
       AND t.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
WHERE c.fecha_inscripcion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -120)
  AND c.fecha_inscripcion < TRUNC(SYSDATE, 'YYYY')
GROUP BY
    c.numrun,
    c.dvrun,
    c.pnombre,
    c.snombre,
    c.appaterno,
    c.apmaterno;


/* Verificación de los registros del resumen, ordenados por nombre. */
SELECT
    run_cliente AS "RUN_CLIENTE",
    nombre_cliente AS "NOMBRE_CLIENTE",
    monto_compras_avances AS "MONTO_COMPRAS_AVANCES",
    categorizacion_cliente AS "CATEGORIZACION_CLIENTE",
    puntos AS "PUNTOS"
FROM resumen_compra_avance_puntos
ORDER BY nombre_cliente ASC;


/*=============================================================================
  CASO 3: CÁLCULO DE PUNTOS
  Se actualizan los puntos de clientes que:
  - Pertenecen a una categoría distinta de SIN CATEGORIA.
  - Tienen al menos una tarjeta con cupo de compra >= $1.000.000.
  La subconsulta correlacionada del SET suma las transacciones del año anterior
  de todas las tarjetas del cliente. Por cada $10.000 se asignan 250 puntos.
=============================================================================*/

UPDATE resumen_compra_avance_puntos r
SET puntos =
    (
        SELECT ROUND(NVL(SUM(t.monto_transaccion), 0) / 10000 * 250)
        FROM cliente c
            INNER JOIN tarjeta_cliente tar
                ON tar.numrun = c.numrun
            INNER JOIN transaccion_tarjeta_cliente t
                ON t.nro_tarjeta = tar.nro_tarjeta
        WHERE TO_CHAR(c.numrun, 'FM999G999G999',
                      'NLS_NUMERIC_CHARACTERS='',.''') || '-' || LOWER(c.dvrun)
              = r.run_cliente
          AND t.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
          AND t.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
    )
WHERE r.categorizacion_cliente <> 'SIN CATEGORIA'
  AND EXISTS
      (
          /* Subconsulta WHERE: basta una tarjeta con cupo mínimo requerido. */
          SELECT 1
          FROM cliente c2
              INNER JOIN tarjeta_cliente tar2
                  ON tar2.numrun = c2.numrun
          WHERE TO_CHAR(c2.numrun, 'FM999G999G999',
                        'NLS_NUMERIC_CHARACTERS='',.''') || '-' ||
                LOWER(c2.dvrun) = r.run_cliente
            AND tar2.cupo_compra >= 1000000
      );


/* Verificación final de puntos, ordenada por nombre de cliente. */
SELECT
    run_cliente AS "RUN_CLIENTE",
    nombre_cliente AS "NOMBRE_CLIENTE",
    monto_compras_avances AS "MONTO_COMPRAS_AVANCES",
    categorizacion_cliente AS "CATEGORIZACION_CLIENTE",
    puntos AS "PUNTOS"
FROM resumen_compra_avance_puntos
ORDER BY nombre_cliente ASC;


/* Confirmar los cambios DML de los casos 2 y 3. */
COMMIT;
