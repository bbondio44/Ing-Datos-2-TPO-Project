// Datos complementarios para la promocion.
// Re-ejecutable: repone documentos deterministas y refresca sus fechas a "ahora".
const ahora = new Date();
const hace = minutos => new Date(ahora.getTime() - minutos * 60 * 1000);

function reponer(coleccion, documentos) {
  const operaciones = documentos.map(documento => ({
    replaceOne: { filter: { _id: documento._id }, replacement: documento, upsert: true }
  }));
  const resultado = db.getCollection(coleccion).bulkWrite(operaciones, { ordered: true });
  print(`${coleccion}: ${resultado.upsertedCount} nuevos, ${resultado.matchedCount} actualizados`);
}

// Alertas que faltaban en el dataset original: humedad y temperatura minima.
reponer('alertas', [
  {
    _id: 'de500001-0000-4000-8000-000000000001',
    id_regla: '8682a474-dea2-5b6e-af19-2862d4840b65',
    tipo_regla: 'HUMEDAD',
    id_sensor: 'a752087b-202f-56ff-9b1c-83ac9d6dc748',
    id_contenedor: '03746dc1-c77b-589a-b751-b144d4e80a93',
    id_envio: '2f8e6cd6-3688-5d0c-8050-9f63b17bcf4f',
    id_cliente: '63f80ae3-f1d1-58eb-9e2b-6b166d0eba42',
    id_lectura: 'de510001-0000-4000-8000-000000000001',
    id_evento: null,
    id_incidente: null,
    operador: '>',
    umbral: 90.0,
    valor_observado: 96.0,
    severidad: 'BAJA',
    estado: 'ABIERTA',
    activa: true,
    mensaje: 'Humedad 96 % supera el limite de 90 %',
    detalle: { escenario: 'promocion', medicion: 'humedad' },
    fecha: hace(12),
    fecha_lectura: hace(12),
    ultima_ocurrencia: hace(2),
    ocurrencias: NumberInt(2),
    clave_dedup: '8682a474-dea2-5b6e-af19-2862d4840b65|a752087b-202f-56ff-9b1c-83ac9d6dc748',
    historial_estados: [{ estado: 'ABIERTA', fecha: hace(12), id_usuario: null, comentario: null }]
  },
  {
    _id: 'de500002-0000-4000-8000-000000000001',
    id_regla: 'ba9fb76f-fec9-5f6e-b9b5-df61a2035234',
    tipo_regla: 'TEMPERATURA',
    id_sensor: 'cb6a673c-14a5-5469-a365-30fe9700c80b',
    id_contenedor: '4a15062a-049f-545e-b35b-911aefcc1d60',
    id_envio: '3d90a50f-7e2a-53e6-b5c6-f7a1651a3969',
    id_cliente: '0bca0b45-e7f6-59b2-a455-02191ee367f6',
    id_lectura: 'de510002-0000-4000-8000-000000000001',
    id_evento: null,
    id_incidente: null,
    operador: '<',
    umbral: 2.0,
    valor_observado: 1.2,
    severidad: 'MEDIA',
    estado: 'RECONOCIDA',
    activa: true,
    mensaje: 'Temperatura 1.2 C por debajo del limite de 2 C',
    detalle: { escenario: 'promocion', medicion: 'temperatura_minima' },
    fecha: hace(20),
    fecha_lectura: hace(20),
    ultima_ocurrencia: hace(5),
    ocurrencias: NumberInt(3),
    clave_dedup: 'ba9fb76f-fec9-5f6e-b9b5-df61a2035234|cb6a673c-14a5-5469-a365-30fe9700c80b',
    historial_estados: [
      { estado: 'ABIERTA', fecha: hace(20), id_usuario: null, comentario: null },
      { estado: 'RECONOCIDA', fecha: hace(5), id_usuario: '82a5a0ec-3fc3-5126-9ba3-366d00525da9', comentario: 'Caso de demostracion revisado' }
    ]
  }
]);

// Resultados que corresponden uno a uno con las solicitudes de PostgreSQL.
reponer('reportes_generados', [
  {
    _id: 'de200001-0000-4000-8000-000000000001',
    id_solicitud: 'de100001-0000-4000-8000-000000000001',
    id_cliente: '0bca0b45-e7f6-59b2-a455-02191ee367f6',
    solicitado_por: '66a14ddd-2244-5bae-8271-a2d88936ff8a',
    tipo: 'RANKING_RUTAS', parametros: {}, formato: 'JSON', estado: 'GENERADO',
    resultado: [
      { origen: 'Buenos Aires', destino: 'Santos', medio_transporte: 'MARITIMO', cantidad_incidentes: 4 },
      { origen: 'Buenos Aires', destino: 'Rosario', medio_transporte: 'TERRESTRE', cantidad_incidentes: 2 }
    ],
    ubicacion: null, generado_en: hace(180)
  },
  {
    _id: 'de200002-0000-4000-8000-000000000001',
    id_solicitud: 'de100002-0000-4000-8000-000000000001',
    id_cliente: '0bca0b45-e7f6-59b2-a455-02191ee367f6',
    solicitado_por: '66a14ddd-2244-5bae-8271-a2d88936ff8a',
    tipo: 'RANKING_CLIENTES', parametros: {}, formato: 'JSON', estado: 'GENERADO',
    resultado: [
      { cliente: 'Alimentos del Sur SA', volumen_m3: 168.4, cantidad_envios: 4 },
      { cliente: 'Exportadora Andina SA', volumen_m3: 135.4, cantidad_envios: 3 },
      { cliente: 'Comercial del Plata SA', volumen_m3: 99.6, cantidad_envios: 3 }
    ],
    ubicacion: null, generado_en: hace(120)
  },
  {
    _id: 'de200003-0000-4000-8000-000000000001',
    id_solicitud: 'de100003-0000-4000-8000-000000000001',
    id_cliente: '0bca0b45-e7f6-59b2-a455-02191ee367f6',
    solicitado_por: '66a14ddd-2244-5bae-8271-a2d88936ff8a',
    tipo: 'DESEMPENO', parametros: { rango: 'ultimos_90_dias' }, formato: 'JSON', estado: 'GENERADO',
    resultado: [
      { periodo: 'mes_anterior', envios_creados: 3, entregados: 2, entregados_fuera_plazo: 1, horas_promedio_entrega: 118.5 },
      { periodo: 'mes_actual', envios_creados: 4, entregados: 3, entregados_fuera_plazo: 0, horas_promedio_entrega: 92.0 }
    ],
    ubicacion: null, generado_en: hace(60)
  },
  {
    _id: 'de200004-0000-4000-8000-000000000001',
    id_solicitud: 'de100004-0000-4000-8000-000000000001',
    id_cliente: '0bca0b45-e7f6-59b2-a455-02191ee367f6',
    solicitado_por: '66a14ddd-2244-5bae-8271-a2d88936ff8a',
    tipo: 'PREDICTIVO', parametros: {}, formato: 'JSON', estado: 'GENERADO',
    resultado: [
      { escenario: 'BAJO', probabilidad_atraso: 0.18, explicacion: 'Ruta estable' },
      { escenario: 'MEDIO', probabilidad_atraso: 0.55, explicacion: 'Congestion posible' },
      { escenario: 'ALTO', probabilidad_atraso: 0.86, explicacion: 'Demora e incidentes abiertos' }
    ],
    ubicacion: null, generado_en: hace(30)
  }
]);

print('Datos complementarios de promocion cargados en MongoDB.');
