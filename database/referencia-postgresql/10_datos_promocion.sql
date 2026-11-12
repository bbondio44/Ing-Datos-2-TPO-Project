-- Dataset complementario para la demostracion de promocion.
-- Re-ejecutable: usa UUID y claves deterministas, ON CONFLICT y actualizaciones acotadas.
-- Las fechas operativas son relativas a now() para que la demo no quede obsoleta.
BEGIN;
SET LOCAL search_path = tp_logistica, public;

-- ---------------------------------------------------------------------------
-- Viajes actuales: se conserva una mezcla de normales, demorados y proximos.
UPDATE envio SET fecha_entrega_estimada = now() - interval '2 days'
 WHERE id_envio IN (
   '3d90a50f-7e2a-53e6-b5c6-f7a1651a3969',
   'd72d0543-b3be-54c5-9248-ceb758d30add',
   'cbb962f0-a717-5f72-8213-1ea6a59dae3e'
 ) AND estado = 'EN_TRANSITO';

UPDATE envio SET fecha_entrega_estimada = CASE id_envio
   WHEN '2f8e6cd6-3688-5d0c-8050-9f63b17bcf4f'::uuid THEN now() + interval '7 days'
   WHEN 'ec22d634-96cd-5267-b7bd-accdce959d92'::uuid THEN now() + interval '4 days'
   WHEN '986c09d3-a6be-5353-a94d-ab683bd9434c'::uuid THEN now() + interval '1 day'
   WHEN '653dad7d-e412-585e-9a1b-c1c97c370d0c'::uuid THEN now() + interval '6 days'
 END
 WHERE id_envio IN (
   '2f8e6cd6-3688-5d0c-8050-9f63b17bcf4f',
   'ec22d634-96cd-5267-b7bd-accdce959d92',
   '986c09d3-a6be-5353-a94d-ab683bd9434c',
   '653dad7d-e412-585e-9a1b-c1c97c370d0c'
 ) AND estado = 'EN_TRANSITO';

-- Los tramos que siguen abiertos deben tener una llegada coherente con el envio.
UPDATE tramo t
   SET fecha_llegada_estimada = e.fecha_entrega_estimada - interval '6 hours',
       fecha_salida = COALESCE(t.fecha_salida, now() - interval '2 days')
  FROM envio e
 WHERE t.id_envio = e.id_envio
   AND e.estado = 'EN_TRANSITO'
   AND t.estado IN ('PENDIENTE','EN_CURSO');

-- ---------------------------------------------------------------------------
-- Contenedores: los que no tienen viaje abierto vuelven a estar disponibles.
UPDATE contenedor c SET estado = 'DISPONIBLE'
 WHERE c.estado = 'EN_USO'
   AND NOT EXISTS (
     SELECT 1 FROM envio_contenedor ec
      WHERE ec.id_contenedor = c.id_contenedor AND ec.fecha_desasociacion IS NULL
   );

UPDATE contenedor c SET estado = 'EN_USO'
 WHERE EXISTS (
   SELECT 1 FROM envio_contenedor ec
    WHERE ec.id_contenedor = c.id_contenedor AND ec.fecha_desasociacion IS NULL
 );

-- Dos estados alternativos para probar filtros y restricciones del ABM.
UPDATE contenedor SET estado = 'MANTENIMIENTO' WHERE codigo_internacional = 'MSKU0000024'
 AND NOT EXISTS (SELECT 1 FROM envio_contenedor ec WHERE ec.id_contenedor=contenedor.id_contenedor AND ec.fecha_desasociacion IS NULL);
UPDATE contenedor SET estado = 'INACTIVO' WHERE codigo_internacional = 'MSKU0000025'
 AND NOT EXISTS (SELECT 1 FROM envio_contenedor ec WHERE ec.id_contenedor=contenedor.id_contenedor AND ec.fecha_desasociacion IS NULL);

-- Sensores en estados alternativos, siempre sobre sensores sin asignacion vigente.
UPDATE sensor_iot s SET estado='MANTENIMIENTO'
 WHERE id_sensor='02c4c136-b65a-5b53-ae1a-2fb639f8e342'
   AND NOT EXISTS (SELECT 1 FROM asignacion_sensor_contenedor a WHERE a.id_sensor=s.id_sensor AND a.fecha_fin IS NULL);
UPDATE sensor_iot s SET estado='FALLA'
 WHERE id_sensor='03ebe16a-2179-5a10-8ef3-9ddee070e4f2'
   AND NOT EXISTS (SELECT 1 FROM asignacion_sensor_contenedor a WHERE a.id_sensor=s.id_sensor AND a.fecha_fin IS NULL);
UPDATE sensor_iot s SET estado='INACTIVO'
 WHERE id_sensor='04b93978-b79f-5ec2-b27e-9227c53497d6'
   AND NOT EXISTS (SELECT 1 FROM asignacion_sensor_contenedor a WHERE a.id_sensor=s.id_sensor AND a.fecha_fin IS NULL);

INSERT INTO regla_alerta
 (id_regla,nombre,tipo_regla,operador,umbral,severidad,activa)
VALUES
 ('de300001-0000-4000-8000-000000000001','Regla inactiva de demostracion','HUMEDAD','>',85,'BAJA',false)
ON CONFLICT (id_regla) DO UPDATE SET activa=false;

-- Una sesion vencida permite contrastar activa, revocada y expirada.
INSERT INTO sesion
 (id_sesion,id_usuario,token_hash,fecha_inicio,fecha_expiracion,estado)
VALUES
 ('de300002-0000-4000-8000-000000000001','82a5a0ec-3fc3-5126-9ba3-366d00525da9',
  repeat('e',64),now()-interval '2 days',now()-interval '1 day','ACTIVA')
ON CONFLICT (id_sesion) DO UPDATE
 SET fecha_inicio=now()-interval '2 days',fecha_expiracion=now()-interval '1 day',estado='ACTIVA';

-- Terceros inactivos para probar filtros y baja logica sin tocar los operativos.
INSERT INTO proveedor(id_proveedor,razon_social,pais,tipo_servicio,estado)
VALUES ('de300003-0000-4000-8000-000000000001','Proveedor inactivo de demostracion','Argentina','Deposito','INACTIVO')
ON CONFLICT (id_proveedor) DO NOTHING;
INSERT INTO operador_logistico(id_operador,razon_social,pais,estado)
VALUES ('de300004-0000-4000-8000-000000000001','Operador inactivo de demostracion','Argentina','INACTIVO')
ON CONFLICT (id_operador) DO NOTHING;

-- Vehiculos para que varios operadores tengan recursos asociados.
INSERT INTO vehiculo(id_vehiculo,id_operador,tipo,identificacion,estado) VALUES
 ('de310001-0000-4000-8000-000000000001','96ac1bd1-ea98-5326-ab6d-609f870b3e93','AVION','DEMO-AEREO-01','ACTIVO'),
 ('de310002-0000-4000-8000-000000000001','4fe76672-61b9-5752-90a1-a4812a5150cd','CAMION','DEMO-RUTA-01','ACTIVO'),
 ('de310003-0000-4000-8000-000000000001','21797c7a-0338-5b31-b45f-2c487f68eb84','CAMION','DEMO-RUTA-02','MANTENIMIENTO'),
 ('de310004-0000-4000-8000-000000000001','c6d39b10-a95f-5346-90b9-0de9d2f1f771','BUQUE','DEMO-BUQUE-01','ACTIVO'),
 ('de310005-0000-4000-8000-000000000001','5cc8943e-4796-5ad4-89ab-ebbd3ce8d9cd','CAMION','DEMO-RUTA-03','ACTIVO')
ON CONFLICT (id_vehiculo) DO NOTHING;

-- Costos reales para que los promedios no dependan de una sola fila por medio.
UPDATE tramo SET costo_real = COALESCE(costo_estimado,
  CASE medio_transporte WHEN 'AEREO' THEN 120000 WHEN 'MARITIMO' THEN 80000 ELSE 35000 END)
 WHERE estado='FINALIZADO' AND costo_real IS NULL;

INSERT INTO tramo_proveedor(id_tramo,id_proveedor,servicio_prestado,costo_servicio) VALUES
 ('1fb6bb17-903d-5fee-a675-3eb489b268a3','899c5257-09ac-51ef-958e-a36a42ba6dc5','Monitoreo IoT',18000),
 ('1d914803-2c41-55ef-b2b0-981105b0db81','3fdc51d2-de47-5ef1-99e5-c9e682165415','Gestion aduanera',42000),
 ('22ff43b2-a1c6-5f83-ac06-0a4011c3d943','6a74a60b-b5fc-5d40-8879-14cf5d7ccc90','Seguro de carga',25000)
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------------------
-- Envio dedicado a facturacion automatica. Queda elegible y sin factura.
INSERT INTO envio
 (id_envio,id_cliente,origen,destino,pais_origen,pais_destino,fecha_creacion,fecha_entrega_estimada,estado,prioridad,volumen_m3)
VALUES
 ('de400001-0000-4000-8000-000000000001','0bca0b45-e7f6-59b2-a455-02191ee367f6',
  'Buenos Aires','Rosario - Demo facturacion automatica','Argentina','Argentina',now()-interval '1 day',now()+interval '3 days','EN_TRANSITO','NORMAL',12.5)
ON CONFLICT (id_envio) DO UPDATE SET
 destino='Rosario - Demo facturacion automatica',
 fecha_entrega_estimada=now()+interval '3 days',
 estado=CASE WHEN envio.estado='ENTREGADO' THEN envio.estado ELSE 'EN_TRANSITO' END;

INSERT INTO tramo
 (id_tramo,id_envio,id_operador,numero_tramo,origen,destino,medio_transporte,fecha_salida,fecha_llegada_estimada,costo_estimado,estado)
VALUES
 ('de400002-0000-4000-8000-000000000001','de400001-0000-4000-8000-000000000001',
  '4fe76672-61b9-5752-90a1-a4812a5150cd',1,'Buenos Aires','Rosario','TERRESTRE',
  now()-interval '1 day',now()+interval '2 days',45000,'EN_CURSO')
ON CONFLICT (id_tramo) DO UPDATE SET fecha_llegada_estimada=now()+interval '2 days';

-- Si el job ya facturo el caso anterior, una nueva ejecucion repone exactamente
-- un envio elegible. No se borra la factura anterior, que sigue sirviendo como evidencia.
DO $$
DECLARE v_envio uuid := gen_random_uuid(); v_tramo uuid := gen_random_uuid();
BEGIN
 IF NOT EXISTS (
   SELECT 1 FROM envio e
    WHERE e.destino='Rosario - Demo facturacion automatica'
      AND e.estado IN ('EN_TRANSITO','DEMORADO','ENTREGADO')
      AND NOT EXISTS (SELECT 1 FROM factura f WHERE f.id_envio=e.id_envio AND f.estado<>'BORRADOR')
 ) THEN
   INSERT INTO envio
    (id_envio,id_cliente,origen,destino,pais_origen,pais_destino,fecha_creacion,fecha_entrega_estimada,estado,prioridad,volumen_m3)
   VALUES
    (v_envio,'0bca0b45-e7f6-59b2-a455-02191ee367f6','Buenos Aires','Rosario - Demo facturacion automatica',
     'Argentina','Argentina',now()-interval '1 hour',now()+interval '3 days','EN_TRANSITO','NORMAL',12.5);
   INSERT INTO tramo
    (id_tramo,id_envio,id_operador,numero_tramo,origen,destino,medio_transporte,fecha_salida,fecha_llegada_estimada,costo_estimado,estado)
   VALUES
    (v_tramo,v_envio,'4fe76672-61b9-5752-90a1-a4812a5150cd',1,'Buenos Aires','Rosario','TERRESTRE',
     now()-interval '1 hour',now()+interval '2 days',45000,'EN_CURSO');
 END IF;
END $$;
-- Prediccion intermedia para contrastar riesgos bajo, medio y alto.
INSERT INTO prediccion_envio
 (id_prediccion,id_envio,modelo,eta_predicha,probabilidad_atraso,variables,fecha_prediccion)
VALUES
 ('de400003-0000-4000-8000-000000000001','2f8e6cd6-3688-5d0c-8050-9f63b17bcf4f',
  'demo-promocion-v1',now()+interval '8 days',0.55,
  '{"riesgo_operativo":"MEDIO","motivo":"demora posible por congestion"}'::jsonb,now())
ON CONFLICT (id_prediccion) DO UPDATE SET
 eta_predicha=now()+interval '8 days',probabilidad_atraso=0.55,fecha_prediccion=now();

-- ---------------------------------------------------------------------------
-- Solicitudes compatibles con los cuatro tipos que implementa ReporteService.
INSERT INTO solicitud_reporte
 (id_solicitud,id_cliente,id_usuario,tipo_reporte,parametros,estado,precio,fecha_solicitud,fecha_generacion,id_resultado_externo)
VALUES
 ('de100001-0000-4000-8000-000000000001','0bca0b45-e7f6-59b2-a455-02191ee367f6','66a14ddd-2244-5bae-8271-a2d88936ff8a','RANKING_RUTAS','{}','GENERADO',15000,now()-interval '4 hours',now()-interval '3 hours','de200001-0000-4000-8000-000000000001'),
 ('de100002-0000-4000-8000-000000000001','0bca0b45-e7f6-59b2-a455-02191ee367f6','66a14ddd-2244-5bae-8271-a2d88936ff8a','RANKING_CLIENTES','{}','GENERADO',15000,now()-interval '3 hours',now()-interval '2 hours','de200002-0000-4000-8000-000000000001'),
 ('de100003-0000-4000-8000-000000000001','0bca0b45-e7f6-59b2-a455-02191ee367f6','66a14ddd-2244-5bae-8271-a2d88936ff8a','DESEMPENO',jsonb_build_object('desde',(current_date-interval '90 days')::date,'hasta',current_date),'GENERADO',15000,now()-interval '2 hours',now()-interval '1 hour','de200003-0000-4000-8000-000000000001'),
 ('de100004-0000-4000-8000-000000000001','0bca0b45-e7f6-59b2-a455-02191ee367f6','66a14ddd-2244-5bae-8271-a2d88936ff8a','PREDICTIVO','{}','GENERADO',15000,now()-interval '1 hour',now()-interval '30 minutes','de200004-0000-4000-8000-000000000001'),
 ('de100005-0000-4000-8000-000000000001','0bca0b45-e7f6-59b2-a455-02191ee367f6','66a14ddd-2244-5bae-8271-a2d88936ff8a','DESEMPENO','{}','SOLICITADO',15000,now(),NULL,NULL)
ON CONFLICT (id_solicitud) DO NOTHING;

COMMIT;

-- Un reporte facturado prueba el ciclo solicitud -> resultado -> factura.
DO $$
DECLARE v_tarifa uuid;
BEGIN
 SELECT id_tarifa INTO v_tarifa FROM tp_logistica.tarifa_servicio
  WHERE activa AND tipo_servicio='REPORTE' AND criterio_calculo='FIJO' AND moneda='ARS'
  ORDER BY vigencia_desde DESC LIMIT 1;
 IF v_tarifa IS NOT NULL THEN
  PERFORM tp_logistica.facturar_reporte(
   'de100002-0000-4000-8000-000000000001',v_tarifa,
   'reporte:de100002-0000-4000-8000-000000000001');
 END IF;
END $$;
