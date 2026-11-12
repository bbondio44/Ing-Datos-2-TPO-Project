<#
  Completa una instalacion existente con los escenarios necesarios para la
  demostracion de promocion. No borra datos y puede volver a ejecutarse.
#>
param()
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

function Contenedor([string]$servicio) {
    $id = docker compose ps -q $servicio
    if (-not $id) { throw "No encontre el contenedor de $servicio. Ejecuta docker compose up -d --wait." }
    $id.Trim()
}

$pg = Contenedor 'postgres'
$mongo = Contenedor 'mongo'
$cassandra = Contenedor 'cassandra'

'[1/4] PostgreSQL: finanzas, estados, reportes y casos operativos'
docker exec $pg mkdir -p /tmp/tp_promocion | Out-Null
foreach ($archivo in '09_datos_facturacion.sql', '10_datos_promocion.sql') {
    docker cp "database/referencia-postgresql/$archivo" "${pg}:/tmp/tp_promocion/$archivo" | Out-Null
    docker exec $pg sh -c "psql -v ON_ERROR_STOP=1 -q -U `$POSTGRES_USER -d `$POSTGRES_DB -f /tmp/tp_promocion/$archivo"
    if ($LASTEXITCODE -ne 0) { throw "Fallo $archivo" }
}

'[2/4] MongoDB: alertas faltantes y resultados de reportes actuales'
docker cp tp-grupo4-mongo-cassandra/mongodb/04_datos_promocion.js "${mongo}:/tmp/04_datos_promocion.js" | Out-Null
$mongoUser = docker exec $mongo printenv MONGO_INITDB_ROOT_USERNAME
$mongoPass = docker exec $mongo printenv MONGO_INITDB_ROOT_PASSWORD
$mongoDb = if ($env:MONGO_DATABASE) { $env:MONGO_DATABASE } else { 'logistica_docs' }
docker exec $mongo mongosh --quiet -u $mongoUser -p $mongoPass --authenticationDatabase admin $mongoDb /tmp/04_datos_promocion.js
if ($LASTEXITCODE -ne 0) { throw 'Fallo la carga de MongoDB' }

'[3/4] Cassandra: lecturas y recorrido con fecha actual'
& "$raiz/tp-grupo4-mongo-cassandra/cassandra/04_datos_promocion.ps1" -Cassandra $cassandra
if ($LASTEXITCODE -ne 0) { throw 'Fallo la carga de Cassandra' }

'[4/4] Verificacion resumida'
$consulta = @'
SELECT 'contenedores_disponibles',count(*) FROM tp_logistica.contenedor WHERE estado='DISPONIBLE'
UNION ALL SELECT 'envios_normales',count(*) FROM tp_logistica.envio WHERE estado='EN_TRANSITO' AND fecha_entrega_estimada>=now()
UNION ALL SELECT 'envios_demorados',count(*) FROM tp_logistica.envio WHERE estado='EN_TRANSITO' AND fecha_entrega_estimada<now()
UNION ALL SELECT 'reportes_actuales',count(*) FROM tp_logistica.solicitud_reporte WHERE tipo_reporte IN ('RANKING_RUTAS','RANKING_CLIENTES','DESEMPENO','PREDICTIVO')
UNION ALL SELECT 'facturas_borrador',count(*) FROM tp_logistica.factura WHERE estado='BORRADOR'
UNION ALL SELECT 'facturas_parciales',count(*) FROM tp_logistica.factura WHERE estado='PARCIAL'
UNION ALL SELECT 'facturas_pagadas',count(*) FROM tp_logistica.factura WHERE estado='PAGADA';
'@
$consulta | docker exec -i $pg sh -c 'psql -q -U $POSTGRES_USER -d $POSTGRES_DB -At'

$mongoResumen = 'print("reportes_actuales|" + db.reportes_generados.countDocuments({tipo: {$in:["RANKING_RUTAS","RANKING_CLIENTES","DESEMPENO","PREDICTIVO"]}})); print("alertas_humedad|" + db.alertas.countDocuments({tipo_regla:"HUMEDAD"}));'
$mongoResumen | docker exec -i $mongo mongosh --quiet -u $mongoUser -p $mongoPass --authenticationDatabase admin $mongoDb
if ($LASTEXITCODE -ne 0) { throw 'Fallo la verificacion de MongoDB' }

'Dataset de promocion listo.'
