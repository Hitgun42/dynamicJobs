# NX Dynamic Jobs (`nx_dynamicjobs`)

Sistema de **misiones dinámicas en 1 clic** y **limpieza visual de establecimientos estilo Housing (con props reales de suciedad)** para **QBOX (`qbx_core`)**, **QBCore (`qb-core`)** y **ESX Legacy (`es_extended`)**.

---

## 1. Características Principales
- **Panel Admin Ultra-Fácil (`/misionesadmin`):** 5 secciones claras con asistentes visuales, interruptores ON/OFF y colocación In-Game sin escribir coordenadas.
- **Limpieza Estilo Housing:** Dibuja el perímetro del negocio con líneas láser 3D (`[E]` añadir vértice, `[BACKSPACE]` deshacer, `[ENTER]` guardar) y el sistema genera automáticamente **props reales de suciedad** (`prop_oil_spill_01`, `prop_rub_binbag_01`, `prop_food_bs_bag_01`, etc.) solo cuando hay jugadores cerca (`lib.points`, **0.00ms en reposo**).
- **Grúa y Depósito Municipal:** Botón **"Fijar Depósito Aquí"** en 1 clic. Todos los vehículos generados spawnean **100% desbloqueados** (`SetVehicleDoorsLocked(veh, 1)` + llaves vía `bridge/vehiclekeys.lua`).
- **Asistencia Mecánica:** Vehículos averiados siempre desbloqueados, diagnóstico con `ox_target`, reparación en carretera o en taller.
- **Taxista con Avisos Individuales:** Cada taxista conectado recibe sus propias llamadas privadas independientes.
- **Repartidor de Comida / Pedidos:** Recogida en establecimiento y entrega a cliente NPC con `ox_target`.

---

## 2. Instalación
1. Coloca `nx_dynamicjobs` dentro de `resources/[negocios]/`.
2. Las tablas SQL (`sql/install.sql`) se crean automáticamente al iniciar el recurso con `oxmysql`.
3. Añade permisos ACE en `server.cfg`:
   ```cfg
   add_ace group.admin nx_dynamicjobs.admin allow
   add_ace group.god nx_dynamicjobs.admin allow
   ```
4. Asegúrate de iniciar `ox_lib`, `ox_target`, `oxmysql` y tu framework antes de `nx_dynamicjobs`.

---

## 3. Comandos
- `/misionesadmin` — Abre el Panel de Administración NUI.
- `/misiones` (o tecla `F7`) — Abre el Panel de Misiones del Jugador.
- `/cancelarmision` — Cancela la misión activa.
