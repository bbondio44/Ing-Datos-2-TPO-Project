<#
  Agrega telemetria relativa al momento de ejecucion para que la demo tenga
  sensores ONLINE, recorrido GPS del dia y alertas recientes.
  Es seguro repetirlo: cada corrida agrega una pequena serie nueva y actualiza
  las tablas de ultima lectura/posicion.
#>
param(
    [Parameter(Mandatory = $true)][string]$Cassandra,
    [string]$CassandraUser = '',
    [string]$CassandraPass = ''
)

$ErrorActionPreference = 'Stop'
$invariante = [Globalization.CultureInfo]::InvariantCulture
$lineas = [Collections.Generic.List[string]]::new()
$lineas.Add('USE logistica_iot;')

$sensorGps = '18f369fe-9f0b-5ee1-8c0f-bf271eac908f'
$sensorTemperatura = 'cb6a673c-14a5-5469-a365-30fe9700c80b'
$sensorMulti = 'a752087b-202f-56ff-9b1c-83ac9d6dc748'
$contenedorGps = '4a15062a-049f-545e-b35b-911aefcc1d60'
$contenedorMulti = '03746dc1-c77b-589a-b751-b144d4e80a93'
$ahora = [DateTime]::UtcNow

function Numero([double]$valor) { $valor.ToString('0.####', $invariante) }
function Fecha([DateTime]$valor) { $valor.ToString('yyyy-MM-ddTHH:mm:ss.fffZ', $invariante) }
function Dia([DateTime]$valor) { $valor.ToString('yyyy-MM-dd', $invariante) }

function Agregar-Lectura {
    param(
        [string]$Sensor, [string]$Contenedor, [DateTime]$Momento,
        [Nullable[double]]$Temperatura, [Nullable[double]]$Humedad,
        [Nullable[double]]$Vibracion, [Nullable[double]]$Latitud,
        [Nullable[double]]$Longitud, [double]$Bateria,
        [switch]$EsUltima
    )
    $lectura = [guid]::NewGuid().ToString()
    $ts = Fecha $Momento
    $dia = Dia $Momento
    $temp = if ($null -eq $Temperatura) { 'null' } else { Numero ([double]$Temperatura) }
    $hum = if ($null -eq $Humedad) { 'null' } else { Numero ([double]$Humedad) }
    $vib = if ($null -eq $Vibracion) { 'null' } else { Numero ([double]$Vibracion) }
    $lat = if ($null -eq $Latitud) { 'null' } else { Numero ([double]$Latitud) }
    $lon = if ($null -eq $Longitud) { 'null' } else { Numero ([double]$Longitud) }
    $bat = Numero $Bateria

    $lineas.Add("INSERT INTO lecturas_por_sensor_dia (id_sensor,dia,fecha_hora,id_lectura,id_contenedor,temperatura,humedad,vibracion,latitud,longitud,bateria) VALUES ($Sensor,'$dia','$ts',$lectura,$Contenedor,$temp,$hum,$vib,$lat,$lon,$bat);")
    $lineas.Add("INSERT INTO lecturas_por_contenedor_dia (id_contenedor,dia,fecha_hora,id_sensor,id_lectura,temperatura,humedad,vibracion,latitud,longitud,bateria) VALUES ($Contenedor,'$dia','$ts',$Sensor,$lectura,$temp,$hum,$vib,$lat,$lon,$bat);")
    if ($null -ne $Latitud -and $null -ne $Longitud) {
        $lineas.Add("INSERT INTO posiciones_por_contenedor_dia (id_contenedor,dia,fecha_hora,id_sensor,id_lectura,latitud,longitud) VALUES ($Contenedor,'$dia','$ts',$Sensor,$lectura,$lat,$lon);")
    }
    if ($EsUltima) {
        $lineas.Add("INSERT INTO ultima_lectura_por_sensor (id_sensor,id_contenedor,id_lectura,fecha_hora,temperatura,humedad,vibracion,latitud,longitud,bateria) VALUES ($Sensor,$Contenedor,$lectura,'$ts',$temp,$hum,$vib,$lat,$lon,$bat);")
        if ($null -ne $Latitud -and $null -ne $Longitud) {
            $lineas.Add("INSERT INTO ultima_posicion_por_contenedor (id_contenedor,id_sensor,id_lectura,fecha_hora,latitud,longitud) VALUES ($Contenedor,$Sensor,$lectura,'$ts',$lat,$lon);")
        }
    }
}

# Seis puntos recientes entre Buenos Aires y el norte de la provincia.
$puntos = @(
    @(-34.6037, -58.3816),
    @(-34.5200, -58.5200),
    @(-34.4200, -58.6800),
    @(-34.3000, -58.8500),
    @(-34.1800, -59.0200),
    @(-34.0500, -59.1800)
)
for ($i = 0; $i -lt $puntos.Count; $i++) {
    Agregar-Lectura -Sensor $sensorGps -Contenedor $contenedorGps `
        -Momento $ahora.AddMinutes(-25 + 5 * $i) -Latitud $puntos[$i][0] -Longitud $puntos[$i][1] `
        -Bateria (92 - $i) -EsUltima:($i -eq $puntos.Count - 1)
}

# Violacion y recuperacion de temperatura: queda el antecedente y el sensor online.
Agregar-Lectura -Sensor $sensorTemperatura -Contenedor $contenedorGps -Momento $ahora.AddMinutes(-20) `
    -Temperatura 1.2 -Humedad 72 -Vibracion 0.1 -Bateria 78
Agregar-Lectura -Sensor $sensorTemperatura -Contenedor $contenedorGps -Momento $ahora `
    -Temperatura 5.1 -Humedad 70 -Vibracion 0.1 -Bateria 77 -EsUltima

# Humedad alta y bateria baja en otro viaje activo.
Agregar-Lectura -Sensor $sensorMulti -Contenedor $contenedorMulti -Momento $ahora.AddMinutes(-12) `
    -Temperatura 6.0 -Humedad 96 -Vibracion 0.2 -Latitud -34.6037 -Longitud -58.3816 -Bateria 10
Agregar-Lectura -Sensor $sensorMulti -Contenedor $contenedorMulti -Momento $ahora `
    -Temperatura 6.2 -Humedad 94 -Vibracion 0.2 -Latitud -34.5000 -Longitud -58.6000 -Bateria 9 -EsUltima

$temporal = Join-Path ([IO.Path]::GetTempPath()) ("datos-promocion-" + [guid]::NewGuid().ToString('N') + '.cql')
try {
    [IO.File]::WriteAllLines($temporal, $lineas, [Text.UTF8Encoding]::new($false))
    docker cp $temporal "${Cassandra}:/tmp/04_datos_promocion.cql" | Out-Null
    $auth = @()
    if ($CassandraUser) { $auth = @('-u', $CassandraUser, '-p', $CassandraPass) }
    docker exec $Cassandra cqlsh @auth -f /tmp/04_datos_promocion.cql
    if ($LASTEXITCODE -ne 0) { throw 'Cassandra rechazo los datos de promocion' }
    'Datos IoT actuales cargados.'
} finally {
    Remove-Item -LiteralPath $temporal -Force -ErrorAction SilentlyContinue
}
