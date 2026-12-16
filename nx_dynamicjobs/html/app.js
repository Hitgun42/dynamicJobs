(() => {
  'use strict';

  const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'nx_dynamicjobs';
  const $ = (s) => document.querySelector(s);
  const $$ = (s) => Array.from(document.querySelectorAll(s));
  const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const num = (v, fb = 0) => { const n = Number(v); return Number.isFinite(n) ? n : fb; };

  const state = {
    tab: 'overview',
    boot: null,
    offer: null,
    offerTimer: null,
    bizDraft: null,
    pointContext: null,
    ptFilter: 'all',
    ptSearch: '',
  };

  async function nui(ev, data = {}) {
    const r = await fetch(`https://${RES}/${ev}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=utf-8' },
      body: JSON.stringify(data),
    });
    const j = await r.json().catch(() => ({}));
    if (j && j.ok === false) throw new Error(j.error || 'Error');
    return j && Object.prototype.hasOwnProperty.call(j, 'data') ? j.data : j;
  }

  function toast(msg, type = 'ok') {
    const el = document.createElement('div');
    el.className = `toast ${type}`;
    el.textContent = msg;
    $('#toasts').appendChild(el);
    setTimeout(() => el.remove(), 3200);
  }

  async function safe(p, okMsg) {
    try {
      const res = await p;
      if (okMsg) toast(okMsg, 'ok');
      return res;
    } catch (e) {
      toast(e.message || String(e), 'err');
      return null;
    }
  }

  function updateNavCounts() {
    if (!state.boot) return;
    const set = (id, v) => { const el = $(id); if (el) el.textContent = String(v); };
    set('#navCntJobs', (state.boot.jobs || []).length);
    set('#navCntBiz', (state.boot.businesses || []).length);
    set('#navCntPts', (state.boot.points || []).length);
  }

  async function refresh() {
    const d = await safe(nui('admin_bootstrap'));
    if (!d) return;
    state.boot = d;
    updateNavCounts();
    render();
  }

  const tabsMeta = {
    overview: ['Inicio', 'Actividad registrada desde el último reinicio (se vacía automáticamente en cada reinicio)'],
    businesses: ['Locales', 'Dibuja la zona de tu local desde el aire y coloca su contenedor o papelera'],
    templates: ['Misiones y Puntos', 'Activa misiones, ajusta cuánto pagan y gestiona ubicaciones en 1 clic'],
    jobs: ['Trabajos', 'Elige qué misiones tiene cada trabajo, sus ítems de Delivery y sus puntos propios'],
  };

  const PT_LABELS = {
    taxi_point: 'Parada de Taxi',
    mechanic_spawn: 'Avería en carretera',
    tow_spawn: 'Coche abandonado',
    impound_depot: 'Depósito Municipal',
    workshop: 'Taller Mecánico',
    workshop_dropoff: 'Entrega fuera del taller',
    delivery_dropoff: 'Entrega a cliente',
    delivery_pickup: 'Recogida en local',
    news_point: 'Escena de Noticias',
    news_hq: 'Redacción de Noticias',
    cleaning_window: 'Ventana / Cristal',
    cleaning_surface: 'Barra / Pared',
  };
  const ptLabel = (t) => PT_LABELS[t] || t;

  function switchTab(tab) {
    state.tab = tab;
    $$('#adminNav .nav-btn').forEach((b) => b.classList.toggle('active', b.dataset.tab === tab));
    const [t, s] = tabsMeta[tab] || ['Panel', ''];
    $('#tabTitle').textContent = t;
    $('#tabSub').textContent = s;
    render();
  }

  function render() {
    if (!state.boot) return;
    const host = $('#tabContent');
    if (state.tab === 'overview') host.innerHTML = viewOverview();
    else if (state.tab === 'businesses') host.innerHTML = viewBusinesses();
    else if (state.tab === 'templates') host.innerHTML = viewTemplates();
    else if (state.tab === 'jobs') host.innerHTML = viewJobs();
    else if (state.tab === 'live') host.innerHTML = viewLive();
  }

  function viewOverview() {
    const k = state.boot.kpi || {};
    const hist = state.boot.history || [];
    const audit = state.boot.audit || [];
    return `
      <div class="kpi-grid">
        <div class="kpi"><span class="muted">Completadas desde el reinicio</span><strong style="color:#22d3ee">${num(k.completed)}</strong></div>
        <div class="kpi"><span class="muted">De servicio ahora</span><strong>${num(k.onDuty)}</strong></div>
        <div class="kpi"><span class="muted">Suciedad media</span><strong style="color:#fbbf24">${num(k.avgDirt)}%</strong></div>
        <div class="kpi"><span class="muted">Dinero pagado (sesión)</span><strong>$${num(k.totalPaid).toLocaleString()}</strong></div>
      </div>
      <div class="card">
        <div class="card-head">
          <h3>Misiones desde el último reinicio</h3>
          <span class="muted small">Se reinicia a 0 en cada reinicio del servidor</span>
        </div>
        <table>
          <thead><tr><th>Hora</th><th>Jugador</th><th>Misión</th><th>Trabajo</th><th>Estado</th><th>Pago</th></tr></thead>
          <tbody>
            ${hist.length ? hist.map((h) => `
              <tr>
                <td class="muted small">${esc(h.created_at || '')}</td>
                <td><strong>${esc(h.player_name)}</strong></td>
                <td>${esc(h.mission_title)}</td>
                <td><span class="pill pill-info">${esc(h.job_name)}</span></td>
                <td><span class="pill ${h.status === 'completed' ? 'pill-success' : 'pill-danger'}">${esc(h.status)}</span></td>
                <td>$${num(h.reward_cash) + num(h.reward_bank) + num(h.reward_society)}</td>
              </tr>
            `).join('') : '<tr><td colspan="6" class="muted">Aún no se ha completado ninguna misión desde este reinicio.</td></tr>'}
          </tbody>
        </table>
      </div>
      ${audit.length ? `
      <div class="card">
        <div class="card-head"><h3>Cambios de administración en esta sesión</h3></div>
        <table>
          <thead><tr><th>Hora</th><th>Admin</th><th>Acción</th><th>Elemento</th></tr></thead>
          <tbody>
            ${audit.slice(0, 20).map((a) => `
              <tr>
                <td class="muted small">${esc(a.created_at || '')}</td>
                <td><strong>${esc(a.admin_name)}</strong></td>
                <td><span class="pill pill-info">${esc(a.action)}</span></td>
                <td>${esc(a.target)}</td>
              </tr>
            `).join('')}
          </tbody>
        </table>
      </div>` : ''}
    `;
  }

  function viewBusinesses() {
    const list = state.boot.businesses || [];
    return `
      <div class="row" style="justify-content:space-between">
        <p class="muted">Delimita tu local con líneas láser 3D, fija el contenedor de basura y tus empleados recogerán basura en bolsa y limpiarán manchas reales.</p>
        <button class="btn btn-accent" data-act="new-biz"><i class="fa-solid fa-plus"></i> Nuevo Establecimiento</button>
      </div>
      <div class="cards-2">
        ${list.length ? list.map((b) => {
          const hasBin = Math.abs(num(b.bin_x)) > 0.1 || Math.abs(num(b.bin_y)) > 0.1;
          return `
          <div class="card">
            <div class="card-head">
              <div>
                <h3>${esc(b.name)}</h3>
                <span class="muted">Job: <strong>${esc(b.job_name)}</strong> · ${(b.polygon || []).length} vértices · Contenedor: ${hasBin ? '<span style="color:#16a34a">Fijado</span>' : '<span style="color:#d97706">Sin fijar</span>'}</span>
              </div>
              <span class="pill" style="background:${esc(b.dirt_info.color)}33;color:${esc(b.dirt_info.color)}">${num(b.dirt_level)}% · ${esc(b.dirt_info.label)}</span>
            </div>
            <div class="bar-bg"><div class="bar-fg" style="width:${num(b.dirt_level)}%;background:${esc(b.dirt_info.color)}"></div></div>
            <div class="row">
              <button class="btn btn-sm btn-accent" data-act="set-biz-bin" data-id="${b.id}"><i class="fa-solid fa-dumpster"></i> Fijar Contenedor Aquí</button>
              <button class="btn btn-sm btn-success" data-act="set-dirt" data-id="${b.id}" data-dirt="0">Limpiar 0%</button>
              <button class="btn btn-sm btn-danger" data-act="set-dirt" data-id="${b.id}" data-dirt="85">Ensuciar 85%</button>
              <button class="btn btn-sm" data-act="add-window-pt" data-id="${b.id}" data-job="${esc(b.job_name)}"><i class="fa-solid fa-window-maximize"></i> + Ventana Aquí</button>
              <button class="btn btn-sm" data-act="add-surface-pt" data-id="${b.id}" data-job="${esc(b.job_name)}"><i class="fa-solid fa-spray-can-sparkles"></i> + Barra/Pared Aquí</button>
              <button class="btn btn-sm" data-act="tp" data-x="${b.center_x}" data-y="${b.center_y}" data-z="${b.center_z}"><i class="fa-solid fa-location-arrow"></i> TP</button>
              <button class="btn btn-sm" data-act="edit-biz" data-id="${b.id}">Editar</button>
              <button class="btn btn-sm btn-danger" data-act="del-biz" data-id="${b.id}"><i class="fa-solid fa-trash"></i></button>
            </div>
          </div>`;
        }).join('') : '<div class="card"><p class="muted">No hay establecimientos creados todavía. Pulsa «Nuevo Establecimiento».</p></div>'}
      </div>
    `;
  }

  function viewTemplates() {
    const tpls = state.boot.templates || [];
    const depot = state.boot.impoundDepot;
    const allPts = state.boot.points || [];
    const countType = (t) => allPts.filter((p) => p.point_type === t).length;

    const filteredPts = allPts.filter((p) => {
      const catOk = state.ptFilter === 'all' || p.point_type === state.ptFilter;
      const q = state.ptSearch.trim().toLowerCase();
      const searchOk = !q || String(p.label || '').toLowerCase().includes(q) || String(p.point_type || '').toLowerCase().includes(q);
      return catOk && searchOk;
    });

    const filters = [
      ['all', `Todos (${allPts.length})`],
      ['taxi_point', `Taxi (${countType('taxi_point')})`],
      ['mechanic_spawn', `Mecánico (${countType('mechanic_spawn')})`],
      ['tow_spawn', `Grúa (${countType('tow_spawn')})`],
      ['impound_depot', `Depósitos (${countType('impound_depot')})`],
      ['workshop', `Talleres (${countType('workshop')})`],
      ['delivery_dropoff', `Delivery (${countType('delivery_dropoff')})`],
      ['news_point', `Noticias (${countType('news_point')})`],
      ['delivery_pickup', `Recogidas (${countType('delivery_pickup')})`],
    ];

    return `
      <div class="cards-2">
        ${tpls.map((t) => {
          let quickBtns = '';
          if (t.id === 'tow_impound') {
            quickBtns = `
              <div class="muted small">Depósito: ${depot ? `<span style="color:#16a34a">${esc(depot.label)}</span>` : '<span style="color:#dc2626">Sin fijar</span>'} · Coches abandonados: ${countType('tow_spawn')}</div>
              <div class="row">
                <button class="btn btn-sm btn-accent" data-act="set-depot-here"><i class="fa-solid fa-warehouse"></i> Fijar Depósito Aquí</button>
                <button class="btn btn-sm btn-primary" data-act="add-pt-here" data-ptype="tow_spawn" data-label="Coche Abandonado"><i class="fa-solid fa-plus"></i> + Añadir punto aquí</button>
              </div>`;
          } else if (t.id === 'mechanic') {
            quickBtns = `
              <div class="muted small">Averías: ${countType('mechanic_spawn')} · Talleres: ${countType('workshop')}</div>
              <div class="row">
                <button class="btn btn-sm btn-primary" data-act="add-pt-here" data-ptype="mechanic_spawn" data-label="Avería en Ruta"><i class="fa-solid fa-plus"></i> + Avería Aquí</button>
                <button class="btn btn-sm" data-act="add-pt-here" data-ptype="workshop" data-label="Taller Mecánico"><i class="fa-solid fa-wrench"></i> + Taller Aquí</button>
              </div>`;
          } else if (t.id === 'taxi') {
            quickBtns = `
              <div class="muted small">Paradas / Destinos Taxi: ${countType('taxi_point')} (avisos individuales activos)</div>
              <div class="row">
                <button class="btn btn-sm btn-accent" data-act="add-pt-here" data-ptype="taxi_point" data-label="Parada Taxi"><i class="fa-solid fa-plus"></i> + Añadir punto aquí</button>
              </div>`;
          } else if (t.id === 'delivery') {
            const cfg = t.config || {};
            const payCh = num(cfg.payChance, 75);
            const sizes = Array.isArray(cfg.orderSizes) && cfg.orderSizes.length ? cfg.orderSizes : [3, 5];
            const menusCount = Array.isArray(cfg.jobMenus) && cfg.jobMenus.length ? cfg.jobMenus.length : 1;
            quickBtns = `
              <div class="muted small">Entregas: ${countType('delivery_dropoff')} · Menús: ${menusCount} · Pedidos: ${sizes.map((s) => `${s}x${s}`).join(', ')} · Pago: <strong style="color:#16a34a">${payCh}%</strong> / Robo: <strong style="color:#dc2626">${100 - payCh}%</strong></div>
              <div class="row">
                <button class="btn btn-sm btn-accent" data-act="cfg-delivery"><i class="fa-solid fa-sliders"></i> Configurar Ítems y Robo</button>
                <button class="btn btn-sm btn-primary" data-act="add-pt-here" data-ptype="delivery_dropoff" data-label="Entrega Cliente"><i class="fa-solid fa-plus"></i> + Punto Entrega Aquí</button>
              </div>`;
          } else if (t.id === 'news') {
            quickBtns = `
              <div class="muted small">Escenas propias: ${countType('news_point')} (si es 0 usa plazas/aceras del mapa) · 4 eventos poco invasivos</div>
              <div class="row">
                <button class="btn btn-sm btn-primary" data-act="add-pt-here" data-ptype="news_point" data-label="Escena Noticias"><i class="fa-solid fa-camera"></i> + Escena Noticias Aquí</button>
              </div>`;
          }
          const rw = (t.config && t.config.reward) || {};
          const payOn = rw.payEnabled !== false;
          const minPl = num(t.config && t.config.minPlayers, 0);
          const rwBadge = payOn
            ? `<span class="pill pill-success">$${num(rw.cashMin, 0)}-$${num(rw.cashMax, 0)}${num(rw.bankMax, 0) > 0 ? ` · B:$${num(rw.bankMax)}` : ''}${num(rw.societyMax, 0) > 0 ? ` · S:$${num(rw.societyMax)}` : ''}</span>`
            : `<span class="pill pill-danger">Sin pago ($0)</span>`;
          const minPlBadge = minPl > 0 ? `<span class="pill pill-warn">Mín. ${minPl} jug.</span>` : '';
          return `
            <div class="card">
              <div class="card-head">
                <div class="row">
                  <i class="${esc(t.icon)}" style="color:${esc(t.color)};font-size:18px"></i>
                  <h3>${esc(t.title)}</h3>
                  ${rwBadge}
                  ${minPlBadge}
                </div>
                <label class="switch">
                  <input type="checkbox" data-act="toggle-tpl" data-tid="${esc(t.id)}" ${t.enabled ? 'checked' : ''}>
                  <span class="slider"></span>
                </label>
              </div>
              <p class="muted">${esc(t.description)}</p>
              ${quickBtns}
              <div class="row" style="border-top:1px solid var(--line);padding-top:10px;margin-top:2px;justify-content:space-between">
                <span class="muted small">Control de pago de esta misión</span>
                <button class="btn btn-sm" data-act="cfg-tpl-reward" data-tid="${esc(t.id)}"><i class="fa-solid fa-coins"></i> Configurar Dinero</button>
              </div>
            </div>
          `;
        }).join('')}
      </div>

      <div class="card">
        <div class="card-head">
          <h3>Ubicaciones del Mapa (${filteredPts.length} mostradas)</h3>
          <div class="row">
            <button class="btn btn-sm btn-success" data-act="seed-defaults"><i class="fa-solid fa-download"></i> Cargar +115 Puntos</button>
            <input class="input" id="ptSearchInput" style="width:210px" placeholder="Buscar ubicación..." value="${esc(state.ptSearch)}">
          </div>
        </div>
        <div class="row">
          ${filters.map(([k, lbl]) => `<button class="btn btn-sm ${state.ptFilter === k ? 'btn-accent' : ''}" data-act="pt-filter" data-val="${k}">${lbl}</button>`).join('')}
        </div>
        <table>
          <thead><tr><th>Ubicación</th><th>Categoría</th><th>Acciones Rápidas (Cero Coordenadas)</th></tr></thead>
          <tbody>
            ${filteredPts.length ? filteredPts.slice(0, 60).map((p) => `
              <tr>
                <td><strong>${esc(p.label)}</strong></td>
                <td><span class="pill pill-info">${esc(ptLabel(p.point_type))}</span></td>
                <td class="row">
                  <button class="btn btn-sm btn-primary" data-act="tp" data-x="${p.x}" data-y="${p.y}" data-z="${p.z}"><i class="fa-solid fa-location-arrow"></i> TP (Ir allí)</button>
                  <button class="btn btn-sm btn-accent" data-act="move-pt-here" data-id="${p.id}"><i class="fa-solid fa-crosshairs"></i> Mover a mi posición</button>
                  <button class="btn btn-sm btn-danger" data-act="del-pt" data-id="${p.id}"><i class="fa-solid fa-trash"></i></button>
                </td>
              </tr>
            `).join('') : '<tr><td colspan="3" class="muted">Sin puntos en este filtro.</td></tr>'}
          </tbody>
        </table>
      </div>
    `;
  }

  function viewJobs() {
    const jobs = state.boot.jobs || [];
    const allPts = state.boot.points || [];
    return `
      <div class="row" style="justify-content:space-between">
        <p class="muted">Activa trabajos del servidor, configura sus ítems de Delivery propios y añade puntos exclusivos para cada taller/local.</p>
        <button class="btn btn-accent" data-act="new-job"><i class="fa-solid fa-plus"></i> Añadir Trabajo</button>
      </div>
      <div class="card">
        <table>
          <thead><tr><th>Trabajo</th><th>Misiones Habilitadas</th><th>Puntos Propios</th><th>Pago Base</th><th>ON / OFF</th><th>Acciones</th></tr></thead>
          <tbody>
            ${jobs.length ? jobs.map((j) => {
              const exCount = allPts.filter((p) => String(p.job_name || '').toLowerCase() === String(j.job_name || '').toLowerCase()).length;
              const minDuty = num(j.job_config && j.job_config.min_on_duty, 1);
              const minOnline = num(j.job_config && j.job_config.min_players_online, 0);
              return `
              <tr>
                <td><strong>${esc(j.label)}</strong> <span class="muted">(${esc(j.job_name)})</span>${minDuty > 1 ? ` <span class="pill pill-warn">Mín. ${minDuty} srv</span>` : ''}${minOnline > 0 ? ` <span class="pill pill-info">Mín. ${minOnline} jug.</span>` : ''}</td>
                <td>${(j.templates || []).map((t) => `<span class="pill pill-info">${esc(t)}</span>`).join(' ')}</td>
                <td>${exCount > 0 ? `<span class="pill pill-success">${exCount} exclusivos</span>` : '<span class="muted small">Globales</span>'}</td>
                <td>$${num(j.base_cash_min)} - $${num(j.base_cash_max)}</td>
                <td>
                  <label class="switch">
                    <input type="checkbox" data-act="toggle-job-sw" data-id="${j.id}" ${j.enabled ? 'checked' : ''}>
                    <span class="slider"></span>
                  </label>
                </td>
                <td class="row">
                  <button class="btn btn-sm btn-primary" data-act="edit-job" data-id="${j.id}"><i class="fa-solid fa-sliders"></i> Editar</button>
                  <button class="btn btn-sm btn-danger" data-act="del-job" data-id="${j.id}"><i class="fa-solid fa-trash"></i></button>
                </td>
              </tr>`;
            }).join('') : '<tr><td colspan="6" class="muted">No hay trabajos añadidos aún.</td></tr>'}
          </tbody>
        </table>
      </div>
    `;
  }

  function viewLive() {
    const live = state.boot.live || [];
    const audit = state.boot.audit || [];
    return `
      <div class="card">
        <div class="card-head"><h3>Misiones en Curso (${live.length})</h3></div>
        <table>
          <thead><tr><th>Jugador</th><th>Trabajo</th><th>Misión</th><th>Paso</th><th>Restante</th><th>Acción</th></tr></thead>
          <tbody>
            ${live.length ? live.map((l) => `
              <tr>
                <td><strong>${esc(l.playerName)}</strong></td>
                <td><span class="pill pill-primary">${esc(l.jobName)}</span></td>
                <td>${esc(l.title)}</td>
                <td>${l.currentStep}/${l.totalSteps}</td>
                <td>${l.remainingSec}s</td>
                <td><button class="btn btn-sm btn-danger" data-act="cancel-live" data-id="${l.id}"><i class="fa-solid fa-ban"></i> Cancelar Ahora</button></td>
              </tr>
            `).join('') : '<tr><td colspan="6" class="muted">Ninguna misión en curso ahora mismo.</td></tr>'}
          </tbody>
        </table>
      </div>
      <div class="card">
        <div class="card-head"><h3>Auditoría Administrativa</h3></div>
        <table>
          <thead><tr><th>Fecha</th><th>Admin</th><th>Acción</th><th>Elemento</th></tr></thead>
          <tbody>
            ${audit.length ? audit.map((a) => `
              <tr>
                <td class="muted small">${esc(a.created_at)}</td>
                <td>${esc(a.admin_name)}</td>
                <td><span class="pill pill-info">${esc(a.action)}</span></td>
                <td>${esc(a.target)}</td>
              </tr>
            `).join('') : '<tr><td colspan="4" class="muted">Sin registros de auditoría.</td></tr>'}
          </tbody>
        </table>
      </div>
    `;
  }

  /* =========================================================================
     MODALES WIZARD (CERO COORDENADAS MANUALES)
  ========================================================================= */
  function openModal(title, body, foot) {
    $('#modalTitle').textContent = title;
    $('#modalBody').innerHTML = body;
    $('#modalFoot').innerHTML = foot;
    $('#modalBg').classList.remove('hidden');
  }
  function closeModal() { $('#modalBg').classList.add('hidden'); }

  function openBusinessWizard(biz) {
    state.bizDraft = biz ? JSON.parse(JSON.stringify(biz)) : {
      id: 0, name: '', job_name: '', society_account: '', polygon: [],
      center_x: 0, center_y: 0, center_z: 0, bin_x: 0, bin_y: 0, bin_z: 0, bin_h: 0,
      cleaning_enabled: true, dirt_level: 25, dirt_rate: 3, dirt_interval: 300,
      clean_per_prop: 12, max_props: 10, reward_cash: 55, enabled: true,
    };
    const d = state.bizDraft;
    const jobOpts = (state.boot.serverJobs || []).map((j) => `<option value="${esc(j.name)}">${esc(j.label)} (${esc(j.name)})</option>`).join('');
    const hasBin = Math.abs(num(d.bin_x)) > 0.1 || Math.abs(num(d.bin_y)) > 0.1;

    openModal(d.id ? 'Editar Establecimiento' : 'Nuevo Establecimiento (Estilo Housing)', `
      <div class="grid2">
        <label class="field"><span>Nombre del Local</span><input class="input" id="bzName" value="${esc(d.name)}" placeholder="Ej: Burger Shot"></label>
        <label class="field"><span>Trabajo (Job)</span><input class="input" id="bzJob" list="srvJobs" value="${esc(d.job_name)}" placeholder="burgershot"><datalist id="srvJobs">${jobOpts}</datalist></label>
        <label class="field full"><span>Cuenta Sociedad o IBAN de Banco (vacío = nombre del job)</span><input class="input" id="bzSocAcc" value="${esc(d.society_account || '')}" placeholder="Ej: burgershot o IBAN de cuenta compartida/bancaria"></label>
        <label class="field"><span>Pago por Limpieza ($)</span><input class="input" type="number" id="bzPay" value="${num(d.reward_cash, 55)}"></label>
        <label class="field"><span>Máx. Props de Suciedad</span><input class="input" type="number" id="bzMaxP" min="1" max="14" value="${num(d.max_props, 10)}"></label>
        <label class="field"><span>Velocidad Suciedad (% / ciclo)</span><input class="input" type="number" id="bzRate" value="${num(d.dirt_rate, 3)}"></label>
        <label class="field"><span>Intervalo Suciedad (seg)</span><input class="input" type="number" id="bzInt" value="${num(d.dirt_interval, 300)}"></label>
        <div class="field full">
          <span>Delimitación Visual (${(d.polygon || []).length} esquinas) · Contenedor: ${hasBin ? 'Fijado' : 'Pendiente'}</span>
          <div class="row">
            <button class="btn btn-accent" data-act="draw-housing"><i class="fa-solid fa-draw-polygon"></i> Dibujar Zona Housing (3D)</button>
            <button class="btn btn-primary" data-act="capture-biz-pos"><i class="fa-solid fa-location-crosshairs"></i> Centro Aquí</button>
            <button class="btn btn-success" data-act="capture-biz-bin"><i class="fa-solid fa-dumpster"></i> Contenedor Aquí</button>
          </div>
        </div>
      </div>
    `, `<button class="btn" data-act="close-modal">Cancelar</button><button class="btn btn-primary" data-act="save-biz">Guardar Local</button>`);
  }

  function openTemplateRewardModal(tid) {
    const tpl = (state.boot.templates || []).find((t) => t.id === tid);
    if (!tpl) return;
    const rw = (tpl.config && tpl.config.reward) || {};
    const payOn = rw.payEnabled !== false;
    const bonusOn = rw.includeBonus !== false;
    const minPl = num(tpl.config && tpl.config.minPlayers, 0);

    openModal(`Configuración y Dinero: ${tpl.title}`, `
      <input type="hidden" id="rwTid" value="${esc(tid)}">
      <div class="grid2">
        <label class="field full"><span>Mínimo de jugadores conectados para recibir alerta (0 = sin límite)</span><input class="input" type="number" min="0" max="500" id="rwMinPlayers" value="${minPl}" placeholder="0"></label>
        <label class="field full row" style="justify-content:space-between;background:var(--card);padding:11px 14px;border-radius:8px;border:1px solid var(--border)">
          <span><strong>Activar pago de dinero en esta misión</strong><br><span class="muted small">Si lo apagas, esta misión no dará nada de dinero ($0)</span></span>
          <label class="switch"><input type="checkbox" id="rwPayOn" ${payOn ? 'checked' : ''}><span class="slider"></span></label>
        </label>
        <label class="field"><span>Efectivo Mínimo ($)</span><input class="input" type="number" min="0" max="50000" id="rwCashMin" value="${num(rw.cashMin, 0)}"></label>
        <label class="field"><span>Efectivo Máximo ($)</span><input class="input" type="number" min="0" max="50000" id="rwCashMax" value="${num(rw.cashMax, 0)}"></label>
        <label class="field"><span>Banco Mínimo ($)</span><input class="input" type="number" min="0" max="50000" id="rwBankMin" value="${num(rw.bankMin, 0)}"></label>
        <label class="field"><span>Banco Máximo ($)</span><input class="input" type="number" min="0" max="50000" id="rwBankMax" value="${num(rw.bankMax, 0)}"></label>
        <label class="field"><span>Sociedad / IBAN Mínimo ($)</span><input class="input" type="number" min="0" max="50000" id="rwSocMin" value="${num(rw.societyMin, 0)}"></label>
        <label class="field"><span>Sociedad / IBAN Máximo ($)</span><input class="input" type="number" min="0" max="50000" id="rwSocMax" value="${num(rw.societyMax, 0)}"></label>
        <label class="field full row" style="justify-content:space-between;background:var(--card);padding:11px 14px;border-radius:8px;border:1px solid var(--border)">
          <span><strong>Sumar bonus extra (distancia / avería / unidades)</strong><br><span class="muted small">Desactívalo si quieres pagar únicamente el rango exacto de arriba</span></span>
          <label class="switch"><input type="checkbox" id="rwBonusOn" ${bonusOn ? 'checked' : ''}><span class="slider"></span></label>
        </label>
      </div>
    `, `<button class="btn" data-act="close-modal">Cancelar</button><button class="btn btn-primary" data-act="save-tpl-reward">Guardar Dinero</button>`);
  }

  function openDeliveryConfigModal() {
    const tpl = (state.boot.templates || []).find((t) => t.id === 'delivery') || { enabled: true, config: {} };
    const cfg = tpl.config || {};
    const payChance = num(cfg.payChance, 75);
    const pricePerUnit = num(cfg.pricePerUnit, 40);
    const sizesStr = (Array.isArray(cfg.orderSizes) && cfg.orderSizes.length ? cfg.orderSizes : [3, 5]).join(', ');
    const menus = (Array.isArray(cfg.jobMenus) && cfg.jobMenus.length)
      ? cfg.jobMenus
      : [{ job: '*', foodItem: 'burger', foodLabel: 'Hamburguesa', drinkItem: 'water', drinkLabel: 'Agua' }];

    const jobOpts = (state.boot.serverJobs || []).map((j) => `<option value="${esc(j.name)}">${esc(j.label)} (${esc(j.name)})</option>`).join('');
    const rowHtml = (m) => `
      <div class="deliv-menu-row row" style="gap:6px;margin-bottom:6px;flex-wrap:wrap">
        <input class="input dm-job" list="srvJobsDeliv" style="width:120px" placeholder="Job (ej: bahamas)" value="${esc(m.job || '*')}">
        <input class="input dm-food" style="width:140px" placeholder="Comidas (ej: burger,taco)" value="${esc(m.foodItem || '')}">
        <input class="input dm-flbl" style="width:130px" placeholder="Nombres comida" value="${esc(m.foodLabel || '')}">
        <input class="input dm-drink" style="width:140px" placeholder="Bebidas (ej: mojito,water)" value="${esc(m.drinkItem || '')}">
        <input class="input dm-dlbl" style="width:130px" placeholder="Nombres bebida" value="${esc(m.drinkLabel || '')}">
        <button class="btn btn-sm btn-danger" data-act="del-deliv-row"><i class="fa-solid fa-trash"></i></button>
      </div>`;

    openModal('Configurar Delivery por Local (Ítems y Robo)', `
      <datalist id="srvJobsDeliv"><option value="*">General (fallback)</option>${jobOpts}</datalist>
      <div class="grid2">
        <label class="field">
          <span>Probabilidad de Pago (%) — Robo automático: <strong id="delivRobPreview" style="color:#dc2626">${100 - payChance}%</strong></span>
          <input class="input" type="number" min="0" max="100" id="dlPayChance" value="${payChance}">
        </label>
        <label class="field">
          <span>Tamaños de pedido (separados por coma, ej: 3, 5 → 3x3 y 5x5)</span>
          <input class="input" id="dlSizes" value="${esc(sizesStr)}" placeholder="3, 5">
        </label>
        <label class="field">
          <span>Pago extra por cada unidad entregada ($)</span>
          <input class="input" type="number" min="0" max="2000" id="dlUnitPrice" value="${pricePerUnit}">
        </label>
        <div class="field full">
          <div class="row" style="justify-content:space-between;margin-bottom:6px">
            <span>Menú por cada local (ej. una fila para <strong>bahamas</strong>, otra para <strong>badulaque</strong>; puedes poner varios ítems separados por coma)</span>
            <button class="btn btn-sm btn-success" data-act="add-deliv-row"><i class="fa-solid fa-plus"></i> Añadir Local</button>
          </div>
          <div id="delivMenusHost">${menus.map(rowHtml).join('')}</div>
        </div>
      </div>
    `, `<button class="btn" data-act="close-modal">Cancelar</button><button class="btn btn-primary" data-act="save-deliv-cfg">Guardar Configuración</button>`);
  }

  function renderJobPointsList(jobName) {
    const clean = String(jobName || '').trim().toLowerCase();
    const pts = (state.boot.points || []).filter((p) => clean && String(p.job_name || '').toLowerCase() === clean);
    if (!clean) return '<p class="muted small">Escribe primero el nombre del Job arriba para añadir puntos exclusivos.</p>';
    if (!pts.length) return '<p class="muted small">Sin puntos exclusivos todavía (usará los puntos globales del mapa hasta que añadas alguno aquí).</p>';
    return `
      <div style="max-height:170px;overflow-y:auto;margin-top:6px">
        <table>
          <thead><tr><th>Punto exclusivo</th><th>Tipo</th><th>Acciones</th></tr></thead>
          <tbody>
            ${pts.map((p) => `
              <tr>
                <td><strong>${esc(p.label)}</strong></td>
                <td><span class="pill pill-info">${esc(ptLabel(p.point_type))}</span></td>
                <td class="row">
                  <button class="btn btn-sm btn-primary" data-act="tp" data-x="${p.x}" data-y="${p.y}" data-z="${p.z}"><i class="fa-solid fa-location-arrow"></i> TP</button>
                  <button class="btn btn-sm btn-accent" data-act="job-move-pt" data-id="${p.id}"><i class="fa-solid fa-crosshairs"></i> Mover aquí</button>
                  <button class="btn btn-sm btn-danger" data-act="job-del-pt" data-id="${p.id}"><i class="fa-solid fa-trash"></i></button>
                </td>
              </tr>
            `).join('')}
          </tbody>
        </table>
      </div>`;
  }

  function openJobWizard(job) {
    const d = job || { id: 0, job_name: '', label: '', enabled: true, assign_interval: 90, max_concurrent: 1, base_cash_min: 180, base_cash_max: 320, base_society: 75, templates: ['mechanic'], job_config: {} };
    const jobOpts = (state.boot.serverJobs || []).map((j) => `<option value="${esc(j.name)}">${esc(j.label)} (${esc(j.name)})</option>`).join('');
    const tpls = state.boot.templates || [];
    const jDeliv = (d.job_config && d.job_config.delivery) || {};
    const hasDeliv = (d.templates || []).includes('delivery');
    const payCh = num(jDeliv.payChance, 75);
    const sizesStr = (Array.isArray(jDeliv.orderSizes) && jDeliv.orderSizes.length ? jDeliv.orderSizes : [3, 5]).join(', ');

    openModal(d.id ? `Editar Trabajo: ${d.label || d.job_name}` : 'Autorizar Trabajo', `
      <div class="grid2">
        <label class="field"><span>Job del Servidor</span><input class="input" id="jbName" list="srvJobs2" value="${esc(d.job_name)}" placeholder="mechanic, bahamas, badulaque..."><datalist id="srvJobs2">${jobOpts}</datalist></label>
        <label class="field"><span>Nombre Visible</span><input class="input" id="jbLabel" value="${esc(d.label)}" placeholder="Ej: Taller Benny's / Bahama Mamas"></label>
        <label class="field"><span>Frecuencia (seg)</span><input class="input" type="number" id="jbInt" value="${num(d.assign_interval, 90)}"></label>
        <label class="field"><span>Mín. de servicio para salir misiones</span><input class="input" type="number" min="0" max="50" id="jbMinDuty" value="${num(d.job_config && d.job_config.min_on_duty, 1)}" placeholder="1"></label>
        <label class="field"><span>Mín. jugadores conectados para alerta (0 = sin límite)</span><input class="input" type="number" min="0" max="500" id="jbMinPlayers" value="${num(d.job_config && d.job_config.min_players_online, 0)}" placeholder="0"></label>
        <label class="field"><span>Pago Sociedad ($)</span><input class="input" type="number" id="jbSoc" value="${num(d.base_society, 75)}"></label>
        <label class="field"><span>Cuenta Sociedad o IBAN (vacío = job)</span><input class="input" id="jbSocAcc" value="${esc((d.job_config && d.job_config.society_account) || '')}" placeholder="Ej: mechanic o IBAN bancario"></label>
        <label class="field"><span>Pago Mínimo ($)</span><input class="input" type="number" id="jbMin" value="${num(d.base_cash_min, 180)}"></label>
        <label class="field"><span>Pago Máximo ($)</span><input class="input" type="number" id="jbMax" value="${num(d.base_cash_max, 320)}"></label>
        <div class="field full">
          <span>Misiones Predefinidas Activas</span>
          <div class="row">
            ${tpls.map((t) => `<label class="pill pill-info" style="cursor:pointer"><input type="checkbox" class="jb-tpl" value="${esc(t.id)}" ${(d.templates || []).includes(t.id) ? 'checked' : ''}> ${esc(t.title)}</label>`).join('')}
          </div>
        </div>

        <div class="field full card ${hasDeliv ? '' : 'hidden'}" id="jbDelivBox" style="padding:12px;margin:4px 0">
          <div class="row" style="justify-content:space-between;margin-bottom:8px">
            <strong><i class="fa-solid fa-utensils" style="color:#10b981"></i> Ítems y Robo de Delivery SOLO para este Trabajo</strong>
            <span class="muted small">Pago: <strong style="color:#16a34a" id="jbPayPrev">${payCh}%</strong> · Robo: <strong style="color:#dc2626" id="jbRobPrev">${100 - payCh}%</strong></span>
          </div>
          <div class="grid2">
            <label class="field"><span>Ítems Comida (inventario, sep. por coma)</span><input class="input" id="jbDelFood" value="${esc(jDeliv.foodItems || '')}" placeholder="Ej: burger, patatas (o vacío)"></label>
            <label class="field"><span>Nombres Comida (sep. por coma)</span><input class="input" id="jbDelFoodLbl" value="${esc(jDeliv.foodLabels || '')}" placeholder="Ej: Hamburguesa, Patatas"></label>
            <label class="field"><span>Ítems Bebida (inventario, sep. por coma)</span><input class="input" id="jbDelDrink" value="${esc(jDeliv.drinkItems || '')}" placeholder="Ej: mojito, whisky, water"></label>
            <label class="field"><span>Nombres Bebida (sep. por coma)</span><input class="input" id="jbDelDrinkLbl" value="${esc(jDeliv.drinkLabels || '')}" placeholder="Ej: Mojito, Whisky, Agua"></label>
            <label class="field"><span>Tamaños Pedido (ej: 3, 5 → 3x3 y 5x5)</span><input class="input" id="jbDelSizes" value="${esc(sizesStr)}" placeholder="3, 5"></label>
            <label class="field"><span>Probabilidad de Pago (%)</span><input class="input" type="number" min="0" max="100" id="jbDelPay" value="${payCh}"></label>
            <label class="field"><span>Bonus extra por unidad entregada ($)</span><input class="input" type="number" min="0" max="2000" id="jbDelUnit" value="${num(jDeliv.pricePerUnit, 40)}"></label>
          </div>
        </div>

        <div class="field full card" style="padding:12px;margin:4px 0">
          <div class="row" style="justify-content:space-between;margin-bottom:8px">
            <strong><i class="fa-solid fa-location-dot" style="color:#0891b2"></i> Puntos Exclusivos de este Trabajo / Taller</strong>
            <span class="muted small">Cada taller DEBE tener su propio punto «Taller Mecánico» aquí</span>
          </div>
          <div class="row" style="gap:6px;flex-wrap:wrap">
            <select class="input" id="jbPtType" style="width:220px">
              <option value="workshop">Taller Mecánico (Reparación)</option>
              <option value="workshop_dropoff">Entrega Fuera del Taller (Mecánico)</option>
              <option value="mechanic_spawn">Avería en Ruta (Mecánico)</option>
              <option value="impound_depot">Depósito Municipal (Grúa)</option>
              <option value="tow_spawn">Coche Abandonado (Grúa)</option>
              <option value="delivery_dropoff">Entrega Cliente (Delivery)</option>
              <option value="news_point">Escena Noticias (Weazel News)</option>
              <option value="news_hq">Sede / Redacción (Weazel News)</option>
              <option value="taxi_point">Parada / Destino (Taxi)</option>
            </select>
            <input class="input" id="jbPtLabel" style="flex:1;min-width:140px" placeholder="Nombre del punto (ej: Taller Benny's)">
            <button class="btn btn-sm btn-success" data-act="job-add-pt-here"><i class="fa-solid fa-plus"></i> Añadir Punto Aquí</button>
          </div>
          <div id="jbPtsHost">${renderJobPointsList(d.job_name)}</div>
        </div>

        <label class="field full row"><input type="checkbox" id="jbEn" ${d.enabled ? 'checked' : ''}><span>Trabajo Activado (ON)</span></label>
      </div>
    `, `<button class="btn" data-act="close-modal">Cancelar</button><button class="btn btn-primary" data-act="save-job">Guardar Trabajo</button>`);
  }

  /* =========================================================================
     INTERACCIONES Y MENSAJES NUI
  ========================================================================= */
  document.addEventListener('input', (ev) => {
    if (ev.target && ev.target.id === 'ptSearchInput') {
      state.ptSearch = ev.target.value;
      render();
      const inp = $('#ptSearchInput');
      if (inp) { inp.focus(); inp.setSelectionRange(inp.value.length, inp.value.length); }
    } else if (ev.target && ev.target.id === 'dlPayChance') {
      const v = Math.max(0, Math.min(100, num(ev.target.value, 75)));
      const prev = $('#delivRobPreview');
      if (prev) prev.textContent = `${100 - v}%`;
    } else if (ev.target && ev.target.id === 'jbDelPay') {
      const v = Math.max(0, Math.min(100, num(ev.target.value, 75)));
      const p1 = $('#jbPayPrev'); const p2 = $('#jbRobPrev');
      if (p1) p1.textContent = `${v}%`;
      if (p2) p2.textContent = `${100 - v}%`;
    } else if (ev.target && ev.target.id === 'jbName') {
      const host = $('#jbPtsHost');
      if (host) host.innerHTML = renderJobPointsList(ev.target.value);
    }
  });

  document.addEventListener('click', async (ev) => {
    const nav = ev.target.closest('#adminNav .nav-btn');
    if (nav) { switchTab(nav.dataset.tab); return; }

    const el = ev.target.closest('[data-act]');
    if (!el) return;
    const act = el.dataset.act;
    const id = num(el.dataset.id);

    if (act === 'close-modal') closeModal();
    else if (act === 'pt-filter') { state.ptFilter = el.dataset.val; render(); }
    else if (act === 'new-biz') openBusinessWizard(null);
    else if (act === 'edit-biz') openBusinessWizard((state.boot.businesses || []).find((b) => b.id === id));
    else if (act === 'draw-housing') {
      state.bizDraft.name = $('#bzName').value;
      state.bizDraft.job_name = $('#bzJob').value;
      state.bizDraft.reward_cash = num($('#bzPay').value, 55);
      state.bizDraft.max_props = num($('#bzMaxP').value, 10);
      state.bizDraft.dirt_rate = num($('#bzRate').value, 3);
      state.bizDraft.dirt_interval = num($('#bzInt').value, 300);
      $('#adminOverlay').classList.add('hidden');
      closeModal();
      await nui('startHousingEditor', { polygon: state.bizDraft.polygon || [] });
    } else if (act === 'capture-biz-pos') {
      const c = await safe(nui('captureMyPos'), 'Centro del local fijado en tu posición');
      if (c && state.bizDraft) { state.bizDraft.center_x = c.x; state.bizDraft.center_y = c.y; state.bizDraft.center_z = c.z; }
    } else if (act === 'capture-biz-bin') {
      if (state.bizDraft) {
        state.bizDraft.name = $('#bzName').value;
        state.bizDraft.job_name = $('#bzJob').value;
        state.bizDraft.reward_cash = num($('#bzPay').value, 55);
        state.bizDraft.max_props = num($('#bzMaxP').value, 10);
        state.bizDraft.dirt_rate = num($('#bzRate').value, 3);
        state.bizDraft.dirt_interval = num($('#bzInt').value, 300);
      }
      $('#adminOverlay').classList.add('hidden');
      closeModal();
      await nui('startBinPlacer', { context: 'wizard', bizId: state.bizDraft ? state.bizDraft.id : 0, model: state.bizDraft ? state.bizDraft.bin_model : 'prop_dumpster_01a' });
    } else if (act === 'set-biz-bin') {
      const biz = (state.boot.businesses || []).find((b) => b.id === id);
      $('#adminOverlay').classList.add('hidden');
      await nui('startBinPlacer', { context: 'card', bizId: id, model: biz ? biz.bin_model : 'prop_dumpster_01a' });
    } else if (act === 'save-biz') {
      const d = state.bizDraft;
      d.name = $('#bzName').value;
      d.job_name = $('#bzJob').value;
      d.society_account = ($('#bzSocAcc') && $('#bzSocAcc').value.trim()) || '';
      d.reward_cash = num($('#bzPay').value, 55);
      d.max_props = num($('#bzMaxP').value, 10);
      d.dirt_rate = num($('#bzRate').value, 3);
      d.dirt_interval = num($('#bzInt').value, 300);
      if (await safe(nui('admin_saveBusiness', d), 'Establecimiento guardado')) { closeModal(); await refresh(); }
    } else if (act === 'del-biz') {
      if (await safe(nui('admin_deleteBusiness', { id }), 'Local eliminado')) await refresh();
    } else if (act === 'set-dirt') {
      if (await safe(nui('admin_setDirt', { id, dirt: num(el.dataset.dirt) }), 'Suciedad actualizada')) await refresh();
    } else if (act === 'add-window-pt') {
      const c = await safe(nui('captureMyPos'));
      if (c && await safe(nui('admin_savePoint', { point_type: 'cleaning_window', business_id: id, job_name: el.dataset.job, label: 'Ventana / Cristal', ...c }), 'Punto de ventana añadido aquí')) await refresh();
    } else if (act === 'add-surface-pt') {
      const c = await safe(nui('captureMyPos'));
      if (c && await safe(nui('admin_savePoint', { point_type: 'cleaning_surface', business_id: id, job_name: el.dataset.job, label: 'Barra / Superficie', ...c }), 'Punto de barra/superficie añadido aquí')) await refresh();
    } else if (act === 'set-depot-here') {
      const c = await safe(nui('captureMyPos'));
      if (c && await safe(nui('admin_setImpoundDepot', c), 'Depósito Municipal fijado en tu ubicación')) await refresh();
    } else if (act === 'add-pt-here') {
      const c = await safe(nui('captureMyPos'));
      if (c && await safe(nui('admin_savePoint', { point_type: el.dataset.ptype, label: el.dataset.label || 'Punto', ...c }), 'Nuevo punto añadido en tu posición')) await refresh();
    } else if (act === 'move-pt-here') {
      const c = await safe(nui('captureMyPos'));
      if (c && await safe(nui('admin_movePointHere', { id, ...c }), 'Punto movido a tu posición actual')) await refresh();
    } else if (act === 'cfg-tpl-reward') {
      openTemplateRewardModal(el.dataset.tid);
    } else if (act === 'save-tpl-reward') {
      const tid = $('#rwTid').value;
      const tpl = (state.boot.templates || []).find((t) => t.id === tid);
      if (!tpl) return;
      const newCfg = {
        ...(tpl.config || {}),
        minPlayers: Math.max(0, Math.min(500, Math.floor(num($('#rwMinPlayers') && $('#rwMinPlayers').value, 0)))),
        reward: {
          payEnabled: $('#rwPayOn').checked,
          includeBonus: $('#rwBonusOn').checked,
          cashMin: Math.max(0, Math.floor(num($('#rwCashMin').value, 0))),
          cashMax: Math.max(0, Math.floor(num($('#rwCashMax').value, 0))),
          bankMin: Math.max(0, Math.floor(num($('#rwBankMin').value, 0))),
          bankMax: Math.max(0, Math.floor(num($('#rwBankMax').value, 0))),
          societyMin: Math.max(0, Math.floor(num($('#rwSocMin').value, 0))),
          societyMax: Math.max(0, Math.floor(num($('#rwSocMax').value, 0))),
        },
      };
      if (await safe(nui('admin_saveTemplate', { id: tid, enabled: tpl.enabled, config: newCfg }), 'Recompensas de misión guardadas')) {
        closeModal();
        await refresh();
      }
    } else if (act === 'cfg-delivery') {
      openDeliveryConfigModal();
    } else if (act === 'add-deliv-row') {
      const host = $('#delivMenusHost');
      if (host) {
        const div = document.createElement('div');
        div.className = 'deliv-menu-row row';
        div.style.cssText = 'gap:6px;margin-bottom:6px;flex-wrap:wrap';
        div.innerHTML = `
          <input class="input dm-job" list="srvJobsDeliv" style="width:120px" placeholder="Job (ej: bahamas)" value="">
          <input class="input dm-food" style="width:140px" placeholder="Comidas (ej: burger,taco)" value="">
          <input class="input dm-flbl" style="width:130px" placeholder="Nombres comida" value="">
          <input class="input dm-drink" style="width:140px" placeholder="Bebidas (ej: mojito,water)" value="">
          <input class="input dm-dlbl" style="width:130px" placeholder="Nombres bebida" value="">
          <button class="btn btn-sm btn-danger" data-act="del-deliv-row"><i class="fa-solid fa-trash"></i></button>`;
        host.appendChild(div);
      }
    } else if (act === 'del-deliv-row') {
      const row = el.closest('.deliv-menu-row');
      if (row) row.remove();
    } else if (act === 'save-deliv-cfg') {
      const tpl = (state.boot.templates || []).find((t) => t.id === 'delivery') || { enabled: true, config: {} };
      const payChance = Math.max(0, Math.min(100, num($('#dlPayChance').value, 75)));
      const pricePerUnit = Math.max(0, Math.min(2000, num($('#dlUnitPrice').value, 40)));
      const orderSizes = String($('#dlSizes').value || '3,5')
        .split(',')
        .map((x) => Math.max(1, Math.min(25, Math.floor(num(x.trim(), 0)))))
        .filter((x) => x > 0);
      const jobMenus = $$('.deliv-menu-row').map((r) => ({
        job: r.querySelector('.dm-job').value.trim() || '*',
        foodItem: r.querySelector('.dm-food').value.trim(),
        foodLabel: r.querySelector('.dm-flbl').value.trim(),
        drinkItem: r.querySelector('.dm-drink').value.trim(),
        drinkLabel: r.querySelector('.dm-dlbl').value.trim(),
      })).filter((m) => m.foodItem || m.drinkItem);
      const newCfg = {
        ...(tpl.config || {}),
        payChance,
        pricePerUnit,
        orderSizes: orderSizes.length ? orderSizes : [3, 5],
        jobMenus: jobMenus.length ? jobMenus : [{ job: '*', foodItem: 'burger', foodLabel: 'Hamburguesa', drinkItem: 'water', drinkLabel: 'Agua' }],
      };
      if (await safe(nui('admin_saveTemplate', { id: 'delivery', enabled: tpl.enabled, config: newCfg }), 'Configuración de Delivery guardada')) {
        closeModal();
        await refresh();
      }
    } else if (act === 'seed-defaults') {
      const r = await safe(nui('admin_seedDefaults'));
      if (r) { toast(`Se cargaron ${num(r.added)} ubicaciones nuevas.`, 'ok'); await refresh(); }
    } else if (act === 'del-pt') {
      if (await safe(nui('admin_deletePoint', { id }), 'Punto eliminado')) await refresh();
    } else if (act === 'tp') {
      await safe(nui('teleportTo', { x: num(el.dataset.x), y: num(el.dataset.y), z: num(el.dataset.z) }), 'Teletransportado al punto');
    } else if (act === 'new-job') openJobWizard(null);
    else if (act === 'edit-job') openJobWizard((state.boot.jobs || []).find((j) => j.id === id));
    else if (act === 'job-add-pt-here') {
      const jName = ($('#jbName') && $('#jbName').value.trim()) || '';
      if (!jName) { toast('Escribe primero el Job del Servidor arriba.', 'err'); return; }
      const pType = ($('#jbPtType') && $('#jbPtType').value) || 'workshop';
      const pLabel = ($('#jbPtLabel') && $('#jbPtLabel').value.trim()) || `${pType} (${jName})`;
      const c = await safe(nui('captureMyPos'));
      if (c && await safe(nui('admin_savePoint', { point_type: pType, job_name: jName, label: pLabel, ...c }), `Punto exclusivo añadido para ${jName}`)) {
        const d = await safe(nui('admin_bootstrap'));
        if (d) { state.boot = d; render(); const host = $('#jbPtsHost'); if (host) host.innerHTML = renderJobPointsList(jName); }
      }
    } else if (act === 'job-move-pt') {
      const jName = ($('#jbName') && $('#jbName').value.trim()) || '';
      const c = await safe(nui('captureMyPos'));
      if (c && await safe(nui('admin_movePointHere', { id, ...c }), 'Punto movido a tu posición')) {
        const d = await safe(nui('admin_bootstrap'));
        if (d) { state.boot = d; render(); const host = $('#jbPtsHost'); if (host) host.innerHTML = renderJobPointsList(jName); }
      }
    } else if (act === 'job-del-pt') {
      const jName = ($('#jbName') && $('#jbName').value.trim()) || '';
      if (await safe(nui('admin_deletePoint', { id }), 'Punto exclusivo eliminado')) {
        const d = await safe(nui('admin_bootstrap'));
        if (d) { state.boot = d; render(); const host = $('#jbPtsHost'); if (host) host.innerHTML = renderJobPointsList(jName); }
      }
    } else if (act === 'save-job') {
      const sizes = String(($('#jbDelSizes') && $('#jbDelSizes').value) || '3, 5')
        .split(',')
        .map((x) => Math.max(1, Math.min(25, Math.floor(num(x.trim(), 0)))))
        .filter((x) => x > 0);
      const payload = {
        job_name: $('#jbName').value, label: $('#jbLabel').value,
        assign_interval: num($('#jbInt').value, 90), base_society: num($('#jbSoc').value, 75),
        base_cash_min: num($('#jbMin').value, 180), base_cash_max: num($('#jbMax').value, 320),
        templates: $$('.jb-tpl:checked').map((x) => x.value), enabled: $('#jbEn').checked,
        job_config: {
          min_on_duty: Math.max(0, Math.min(50, Math.floor(num($('#jbMinDuty') && $('#jbMinDuty').value, 1)))),
          min_players_online: Math.max(0, Math.min(500, Math.floor(num($('#jbMinPlayers') && $('#jbMinPlayers').value, 0)))),
          society_account: ($('#jbSocAcc') && $('#jbSocAcc').value.trim()) || '',
          delivery: {
            foodItems: ($('#jbDelFood') && $('#jbDelFood').value.trim()) || '',
            foodLabels: ($('#jbDelFoodLbl') && $('#jbDelFoodLbl').value.trim()) || '',
            drinkItems: ($('#jbDelDrink') && $('#jbDelDrink').value.trim()) || '',
            drinkLabels: ($('#jbDelDrinkLbl') && $('#jbDelDrinkLbl').value.trim()) || '',
            orderSizes: sizes.length ? sizes : [3, 5],
            payChance: Math.max(0, Math.min(100, num($('#jbDelPay') && $('#jbDelPay').value, 75))),
            pricePerUnit: Math.max(0, Math.min(2000, num($('#jbDelUnit') && $('#jbDelUnit').value, 40))),
          },
        },
      };
      if (await safe(nui('admin_saveJob', payload), 'Trabajo guardado')) { closeModal(); await refresh(); }
    } else if (act === 'del-job') {
      if (await safe(nui('admin_deleteJob', { id }), 'Trabajo eliminado')) await refresh();
    } else if (act === 'cancel-live') {
      if (await safe(nui('admin_cancelLiveMission', { id }), 'Misión cancelada en directo')) await refresh();
    } else if (act === 'p-gps') {
      await nui('playerGPS', { id });
    } else if (act === 'p-cancel') {
      if (await safe(nui('playerCancel', { id }), 'Misión cancelada')) closeAll();
    }
  });

  document.addEventListener('change', async (ev) => {
    const jbTpl = ev.target.closest('input.jb-tpl');
    if (jbTpl && jbTpl.value === 'delivery') {
      const box = $('#jbDelivBox');
      if (box) box.classList.toggle('hidden', !jbTpl.checked);
      return;
    }
    const swTpl = ev.target.closest('input[data-act="toggle-tpl"]');
    if (swTpl) {
      const tid = swTpl.dataset.tid;
      const tpl = (state.boot.templates || []).find((t) => t.id === tid);
      await safe(nui('admin_saveTemplate', { id: tid, enabled: swTpl.checked, config: tpl ? tpl.config : {} }), swTpl.checked ? 'Plantilla activada' : 'Plantilla desactivada');
      await refresh();
      return;
    }
    const swJob = ev.target.closest('input[data-act="toggle-job-sw"]');
    if (swJob) {
      const job = (state.boot.jobs || []).find((j) => j.id === num(swJob.dataset.id));
      if (job) {
        await safe(nui('admin_saveJob', { ...job, enabled: swJob.checked }), swJob.checked ? 'Trabajo activado' : 'Trabajo desactivado');
        await refresh();
      }
    }
  });

  function closeAll() {
    $('#adminOverlay').classList.add('hidden');
    $('#playerOverlay').classList.add('hidden');
    closeModal();
    nui('closeUI').catch(() => {});
  }

  $('#btnRefresh').addEventListener('click', refresh);
  $('#closeAdmin').addEventListener('click', closeAll);
  $('#closePlayer').addEventListener('click', closeAll);
  $('#modalClose').addEventListener('click', closeModal);

  $('#btnAccept').addEventListener('click', async () => {
    if (!state.offer) return;
    const o = state.offer;
    hideOffer();
    await safe(nui('respondOffer', { offerId: o.offerId, templateId: o.templateId, accepted: true }));
  });
  $('#btnReject').addEventListener('click', async () => {
    if (!state.offer) return;
    const o = state.offer;
    hideOffer();
    await safe(nui('respondOffer', { offerId: o.offerId, templateId: o.templateId, accepted: false }));
  });

  function showOffer(o) {
    state.offer = o;
    if (state.offerTimer) clearInterval(state.offerTimer);
    $('#offerTag').textContent = String(o.templateId || 'AVISO').toUpperCase();
    $('#offerTitle').textContent = o.title || 'Solicitud';
    $('#offerSub').textContent = o.subtitle || '';
    $('#offerDesc').textContent = o.description || '';
    $('#offerPopup').classList.remove('hidden');
    const total = Math.max(5, num(o.timeout, 45));
    let left = total;
    $('#offerSec').textContent = `${left}s`;
    $('#offerBar').style.width = '100%';
    state.offerTimer = setInterval(() => {
      left -= 1;
      if (left <= 0) { hideOffer(); return; }
      $('#offerSec').textContent = `${left}s`;
      $('#offerBar').style.width = `${Math.round((left / total) * 100)}%`;
    }, 1000);
  }
  function hideOffer() {
    if (state.offerTimer) clearInterval(state.offerTimer);
    state.offerTimer = null; state.offer = null;
    $('#offerPopup').classList.add('hidden');
  }

  function updateTracker(missions) {
    const m = missions && missions[0];
    if (!m || !m.activeStep) { $('#missionTracker').classList.add('hidden'); return; }
    $('#trkTitle').textContent = m.title;
    $('#trkStep').textContent = `${m.currentStep}/${m.totalSteps}`;
    $('#trkDesc').textContent = m.activeStep.label;
    $('#missionTracker').classList.remove('hidden');
  }

  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      if (!$('#modalBg').classList.contains('hidden')) closeModal();
      else if (!$('#adminOverlay').classList.contains('hidden') || !$('#playerOverlay').classList.contains('hidden')) closeAll();
    }
  });

  window.addEventListener('message', async (ev) => {
    const m = ev.data || {};
    if (m.action === 'openAdmin') {
      state.boot = m.data;
      updateNavCounts();
      $('#adminOverlay').classList.remove('hidden');
      switchTab(state.tab === 'live' ? 'overview' : state.tab);
    } else if (m.action === 'openPlayer') {
      $('#playerSub').textContent = m.job ? `${m.job.label || m.job.name} · ${m.job.onduty ? 'En servicio' : 'Fuera de servicio'}` : '';
      const list = m.missions || [];
      $('#playerList').innerHTML = list.length ? list.map((x) => `
        <div class="card">
          <div class="card-head"><h3>${esc(x.title)}</h3><span class="pill pill-info">Paso ${x.currentStep}/${x.totalSteps}</span></div>
          <p class="muted">${esc(x.activeStep ? x.activeStep.description : '')}</p>
          <div class="row">
            <button class="btn btn-sm btn-primary" data-act="p-gps" data-id="${x.id}"><i class="fa-solid fa-location-arrow"></i> Marcar GPS</button>
            <button class="btn btn-sm btn-danger" data-act="p-cancel" data-id="${x.id}"><i class="fa-solid fa-ban"></i> Cancelar</button>
          </div>
        </div>
      `).join('') : '<p class="muted">No tienes ninguna misión activa en este momento.</p>';
      $('#playerOverlay').classList.remove('hidden');
    } else if (m.action === 'updateTracker') {
      updateTracker(m.missions || []);
    } else if (m.action === 'showOffer' && m.offer) {
      showOffer(m.offer);
    } else if (m.action === 'hideOffer') {
      hideOffer();
    } else if (m.action === 'housingResult') {
      $('#adminOverlay').classList.remove('hidden');
      if (m.result && m.result.saved && state.bizDraft) {
        state.bizDraft.polygon = m.result.polygon;
        openBusinessWizard(state.bizDraft);
      }
    } else if (m.action === 'binPlacerResult') {
      $('#adminOverlay').classList.remove('hidden');
      if (m.result && m.result.saved) {
        if (m.context === 'wizard' && state.bizDraft) {
          state.bizDraft.bin_x = m.result.x;
          state.bizDraft.bin_y = m.result.y;
          state.bizDraft.bin_z = m.result.z;
          state.bizDraft.bin_h = m.result.heading;
          state.bizDraft.bin_model = m.result.model;
          toast('Contenedor / papelera colocado (recuerda Guardar Local)', 'ok');
          openBusinessWizard(state.bizDraft);
        } else if (m.bizId) {
          if (await safe(nui('admin_setBusinessBin', { id: m.bizId, ...m.result }), 'Contenedor / papelera guardado en la posición elegida')) {
            await refresh();
          }
        }
      } else if (m.context === 'wizard' && state.bizDraft) {
        openBusinessWizard(state.bizDraft);
      }
    }
  });
})();
