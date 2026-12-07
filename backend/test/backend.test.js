const test = require('node:test');
const assert = require('node:assert/strict');
const { validarRegistro } = require('../src/validar');
const { crearApp } = require('../src/app');

const ID = '11111111-2222-4333-8444-555555555555';
const SESION = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
const FECHA = '2026-11-11T18:30:00Z';
const punto = (extra = {}) => ({
  id: ID, tipo: 'punto',
  datos: { sesion_id: SESION, fecha: FECHA, latitud: 19.43, longitud: -99.13, velocidad_kmh: 42.5, ...extra },
});

test('acepta un punto valido y completa los campos opcionales', () => {
  const r = validarRegistro(punto());
  assert.equal(r.datos.velocidad_kmh, 42.5);
  assert.equal(r.datos.satelites, null);
});

test('rechaza coordenadas, fechas y tipos invalidos', () => {
  assert.throws(() => validarRegistro(punto({ latitud: 91 })), /latitud/);
  assert.throws(() => validarRegistro(punto({ fecha: '11/11/2026' })), /fecha/);
  assert.throws(() => validarRegistro(punto({ sesion_id: 'x' })), /sesion_id/);
  assert.throws(() => validarRegistro({ id: ID, tipo: 'otro', datos: {} }), /desconocido/);
});

test('descarta campos que el dispositivo no debe fijar', () => {
  const r = validarRegistro(punto({ dispositivo_id: 'otro-equipo' }));
  assert.equal('dispositivo_id' in r.datos, false);
});

test('verificacion: conductor solo cuando esta autorizado', () => {
  const v = datos => validarRegistro({ id: ID, tipo: 'verificacion', datos: { sesion_id: SESION, ...datos } });
  assert.equal(v({ resultado: 'no_concluyente' }).datos.conductor_id, null);
  assert.equal(v({ resultado: 'autorizado', conductor_id: ID }).datos.conductor_id, ID);
  assert.throws(() => v({ resultado: 'autorizado' }), /conductor_id/);
  assert.throws(() => v({ resultado: 'no_reconocido', conductor_id: ID }), /conductor_id/);
});

function supabaseSimulado(resultado, escrituras = []) {
  const cadena = tabla => {
    const p = new Proxy(function () {}, {
      get: (_, nombre) => {
        if (nombre === 'then') return resolver => resolver(resultado);
        return (...args) => {
          if (['upsert', 'update', 'insert', 'delete'].includes(nombre)) escrituras.push({ tabla, nombre, args });
          return p;
        };
      },
    });
    return p;
  };
  return {
    from: cadena,
    auth: { getUser: async () => ({ data: { user: null }, error: { message: 'token invalido' } }) },
    storage: { from: () => ({}) },
  };
}

async function conServidor(supabase, prueba) {
  const servidor = crearApp(supabase).listen(0, '127.0.0.1');
  await new Promise(listo => servidor.once('listening', listo));
  try {
    await prueba(`http://127.0.0.1:${servidor.address().port}`);
  } finally {
    servidor.close();
  }
}

test('sin credenciales no se entra a ninguna ruta', async () => {
  await conServidor(supabaseSimulado({ data: null, error: null }), async base => {
    assert.equal((await fetch(base + '/')).status, 200);
    assert.equal((await fetch(base + '/dispositivo/estado')).status, 401);
    assert.equal((await fetch(base + '/api/sesiones')).status, 401);
    const desconocido = await fetch(base + '/dispositivo/estado', { headers: { Authorization: 'Bearer ' + 'x'.repeat(40) } });
    assert.equal(desconocido.status, 401);
    const supervisor = await fetch(base + '/api/sesiones', { headers: { Authorization: 'Bearer falso' } });
    assert.equal(supervisor.status, 401);
  });
});

test('un lote confirma lo valido y aparta lo invalido', async () => {
  const escrituras = [];
  const dispositivo = { id: 'pi-1', supervisor_id: 'u-1', limite_velocidad_kmh: 80 };
  await conServidor(supabaseSimulado({ data: dispositivo, error: null }, escrituras), async base => {
    const malo = { id: SESION, tipo: 'punto', datos: { sesion_id: SESION, fecha: FECHA, latitud: 200, longitud: 0 } };
    const r = await fetch(base + '/dispositivo/registros', {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + 't'.repeat(40), 'Content-Type': 'application/json' },
      body: JSON.stringify({ registros: [punto({ dispositivo_id: 'otro-equipo' }), malo] }),
    });
    assert.equal(r.status, 200);
    const cuerpo = await r.json();
    assert.deepEqual(cuerpo.confirmados, [ID]);
    assert.equal(cuerpo.rechazados[0].id, SESION);
    assert.equal(escrituras.length, 1);
    assert.equal(escrituras[0].tabla, 'puntos');
    assert.equal(escrituras[0].args[0].dispositivo_id, 'pi-1');
    assert.equal(escrituras[0].args[0].id, ID);
  });
});

test('un fallo de la base responde 502 para que el dispositivo reintente', async () => {
  let llamadas = 0;
  const supabase = supabaseSimulado(null);
  const dispositivo = { id: 'pi-1', supervisor_id: 'u-1', limite_velocidad_kmh: 80 };
  supabase.from = () => {
    const resultado = llamadas++ === 0 ? { data: dispositivo, error: null } : { data: null, error: { code: '08006', message: 'sin conexion' } };
    return supabaseSimulado(resultado).from('x');
  };
  await conServidor(supabase, async base => {
    const r = await fetch(base + '/dispositivo/registros', {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + 't'.repeat(40), 'Content-Type': 'application/json' },
      body: JSON.stringify({ registros: [punto()] }),
    });
    assert.equal(r.status, 502);
  });
});

test('evidencias: no se puede pedir un vehiculo ajeno ni una fecha invalida', async () => {
  const supabase = supabaseSimulado({ data: [{ id: 'pi-1' }], error: null });
  supabase.auth.getUser = async () => ({ data: { user: { id: 'u-1' } }, error: null });
  await conServidor(supabase, async base => {
    const pedir = consulta => fetch(base + '/api/evidencias' + consulta, { headers: { Authorization: 'Bearer valido' } });
    assert.equal((await pedir('?dispositivo_id=pi-ajeno')).status, 404);
    assert.equal((await pedir('?antes=ayer')).status, 400);
    assert.equal((await pedir('?dispositivo_id=pi-1')).status, 200);
  });
});

test('alerta de verificacion no concluyente', () => {
  const r = validarRegistro({ id: ID, tipo: 'alerta', datos: {
    sesion_id: SESION, tipo: 'verificacion_no_concluyente', fecha: FECHA,
    detalle: { cuadros: 40, cuadros_con_rostro: 0, motivos: { sin_rostro: 40 } } } });
  assert.equal(r.datos.tipo, 'verificacion_no_concluyente');
  assert.equal(r.datos.latitud, null);
});

test('rostro: valida cantidad y tamano de las muestras', () => {
  const muestra = Array.from({ length: 128 }, (_, i) => i / 128);
  const rostro = descriptores => validarRegistro({ id: ID, tipo: 'rostro', datos: { conductor_id: ID, descriptores } });
  assert.equal(rostro([muestra, muestra, muestra]).datos.descriptores.length, 3);
  assert.equal(rostro([muestra, muestra, muestra]).datos.comando_id, null);
  assert.throws(() => rostro([muestra, muestra]), /entre 3 y 20/);
  assert.throws(() => rostro([muestra, muestra, muestra.slice(1)]), /128/);
  assert.throws(() => rostro([muestra, muestra, [...muestra.slice(1), NaN]]), /128/);
});

test('supervisor: comandos y listas paginadas validan sus parametros', async () => {
  const supabase = supabaseSimulado({ data: [{ id: 'pi-1' }], error: null });
  supabase.auth.getUser = async () => ({ data: { user: { id: 'u-1' } }, error: null });
  await conServidor(supabase, async base => {
    const cabeceras = { Authorization: 'Bearer valido', 'Content-Type': 'application/json' };
    const comando = cuerpo => fetch(base + '/api/comandos', { method: 'POST', headers: cabeceras, body: JSON.stringify(cuerpo) });
    assert.equal((await comando({ dispositivo_id: 'pi-1', tipo: 'otro' })).status, 400);
    assert.equal((await comando({ dispositivo_id: 'pi-1', tipo: 'registro_rostro' })).status, 400);
    assert.equal((await comando({ dispositivo_id: 'pi-ajeno', tipo: 'foto' })).status, 404);
    const pedir = ruta => fetch(base + ruta, { headers: cabeceras });
    assert.equal((await pedir('/api/sesiones?antes=ayer')).status, 400);
    assert.equal((await pedir('/api/alertas?dispositivo_id=pi-ajeno')).status, 404);
    assert.equal((await pedir('/api/alertas?dispositivo_id=pi-1')).status, 200);
    const pendientes = await pedir('/api/alertas/pendientes');
    assert.equal(pendientes.status, 200);
    assert.equal(typeof (await pendientes.json()).pendientes, 'number');
  });
});

test('sesion_fin: valido es opcional y debe ser booleano', () => {
  const fin = extra => validarRegistro({ id: ID, tipo: 'sesion_fin',
    datos: { sesion_id: SESION, fecha: FECHA, distancia_m: 120, ...extra } });
  assert.equal(fin({}).datos.valido, null);
  assert.equal(fin({ valido: false }).datos.valido, false);
  assert.throws(() => fin({ valido: 'si' }), /valido/);
});

test('posicion estacionado y alerta de bateria baja', () => {
  const p = validarRegistro({ id: ID, tipo: 'posicion', datos: { fecha: FECHA, latitud: 32.5, longitud: -117 } });
  assert.deepEqual(p.datos, { fecha: FECHA, latitud: 32.5, longitud: -117, velocidad_kmh: null });
  assert.throws(() => validarRegistro({ id: ID, tipo: 'posicion', datos: { fecha: FECHA, latitud: 99, longitud: 0 } }),
    /latitud/);
  const a = validarRegistro({ id: ID, tipo: 'alerta',
    datos: { tipo: 'bateria_baja', fecha: FECHA, detalle: { porcentaje: 19 } } });
  assert.equal(a.datos.tipo, 'bateria_baja');
  assert.equal(a.datos.sesion_id, null);
});

test('supervisor: alta de vehiculo valida ID y nombre', async () => {
  const supabase = supabaseSimulado({ data: [{ id: 'pi-1' }], error: null });
  supabase.auth.getUser = async () => ({ data: { user: { id: 'u-1' } }, error: null });
  await conServidor(supabase, async base => {
    const cabeceras = { Authorization: 'Bearer valido', 'Content-Type': 'application/json' };
    const alta = cuerpo => fetch(base + '/api/dispositivos', { method: 'POST', headers: cabeceras, body: JSON.stringify(cuerpo) });
    assert.equal((await alta({ id: 'auto con espacios', nombre: 'Auto' })).status, 400);
    assert.equal((await alta({ id: 'pi-2', nombre: '   ' })).status, 400);
  });
});

test('supervisor: zona permitida se valida', async () => {
  const supabase = supabaseSimulado({ data: [{ id: 'pi-1' }], error: null });
  supabase.auth.getUser = async () => ({ data: { user: { id: 'u-1' } }, error: null });
  await conServidor(supabase, async base => {
    const cabeceras = { Authorization: 'Bearer valido', 'Content-Type': 'application/json' };
    const cambiar = cuerpo => fetch(base + '/api/dispositivos/pi-1', { method: 'PATCH', headers: cabeceras, body: JSON.stringify(cuerpo) });
    assert.equal((await cambiar({ zona: { latitud: 32.5, longitud: -117, radio_m: 50 } })).status, 400);
    assert.equal((await cambiar({ zona: { latitud: 99, longitud: -117, radio_m: 5000 } })).status, 400);
    assert.equal((await cambiar({})).status, 400);
    assert.equal((await cambiar({ zona: { latitud: 32.5, longitud: -117, radio_m: 15000 } })).status, 200);
    assert.equal((await cambiar({ zona: null })).status, 200);
  });
  const alerta = validarRegistro({ id: ID, tipo: 'alerta', datos: { tipo: 'fuera_de_zona', fecha: FECHA } });
  assert.equal(alerta.datos.tipo, 'fuera_de_zona');
});

test('sesion_fin: parcial es opcional y debe ser booleano', () => {
  const fin = extra => validarRegistro({ id: ID, tipo: 'sesion_fin',
    datos: { sesion_id: SESION, fecha: FECHA, distancia_m: 120, ...extra } });
  assert.equal(fin({}).datos.parcial, null);
  assert.equal(fin({ parcial: true }).datos.parcial, true);
  assert.throws(() => fin({ parcial: 1 }), /parcial/);
});

test('supervisor: filtro por fecha y consentimiento del conductor', async () => {
  const supabase = supabaseSimulado({ data: [{ id: 'pi-1' }], error: null });
  supabase.auth.getUser = async () => ({ data: { user: { id: 'u-1' } }, error: null });
  await conServidor(supabase, async base => {
    const cabeceras = { Authorization: 'Bearer valido', 'Content-Type': 'application/json' };
    const pedir = ruta => fetch(base + ruta, { headers: cabeceras });
    assert.equal((await pedir('/api/sesiones?desde=hoy')).status, 400);
    assert.equal((await pedir('/api/sesiones?desde=2026-11-23T08:00:00Z&antes=2026-11-24T08:00:00Z')).status, 200);
    assert.equal((await pedir('/api/alertas?desde=2026-11-23T08:00:00Z')).status, 200);
    const alta = cuerpo => fetch(base + '/api/conductores', { method: 'POST', headers: cabeceras, body: JSON.stringify(cuerpo) });
    assert.equal((await alta({ nombre: 'Vale' })).status, 400);
    assert.equal((await alta({ nombre: 'Vale', consentimiento: true })).status, 201);
  });
});

test('estado: el dispositivo confirma el limite que aplico', async () => {
  const escrituras = [];
  const supabase = supabaseSimulado({ data: { id: 'pi-1', supervisor_id: 'u-1', limite_velocidad_kmh: 90 }, error: null },
                                    escrituras);
  await conServidor(supabase, async base => {
    const cabeceras = { Authorization: 'Bearer ' + 'x'.repeat(40) };
    assert.equal((await fetch(base + '/dispositivo/estado?limite=90&bateria=80', { headers: cabeceras })).status, 200);
    assert.equal((await fetch(base + '/dispositivo/estado?limite=5', { headers: cabeceras })).status, 200);
  });
  const cambios = escrituras.filter(e => e.tabla === 'dispositivos' && e.nombre === 'update').map(e => e.args[0]);
  assert.equal(cambios[0].limite_aplicado_kmh, 90);
  assert.equal(cambios[0].bateria_porcentaje, 80);
  assert.equal('limite_aplicado_kmh' in cambios[1], false);
});
