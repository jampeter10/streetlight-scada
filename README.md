# Street Light SCADA: Ignition + SQL Server

A working SCADA system for monitoring 50 municipal street lights, built with **Inductive Automation Ignition 8.3** and **Microsoft SQL Server 2019**. It includes a live operator dashboard, alarm management, tag history stored in SQL Server, and T-SQL operational reports for energy use, fault analysis and communication health.

The street lights are simulated, but the architecture, data flow and reporting mirror how a city lighting or utilities team runs SCADA in production.

![Dashboard](docs/screenshots/dashboard.png)

---
## Screenshots

| Live map | Power history |
|---|---|
| ![Map](docs/screenshots/map.png) | ![Power chart](docs/screenshots/power_chart.png) |

**Fault history report (T-SQL)**

![SQL fault report](docs/screenshots/sql_reports.png)

---
## Architecture

```mermaid
flowchart LR
    SIM["Gateway timer script<br/>50 simulated street lights<br/>(every 5 s)"] --> TAGS["Ignition tags<br/>StreetLight UDT x 50"]
    TAGS --> ALM["Alarming<br/>LampOut / DayBurner / CommsLoss"]
    TAGS --> HIST["SQL Historian"]
    HIST --> DB[("SQL Server<br/>StreetLightDB")]
    ASSET["dbo.StreetLight<br/>asset registry"] --> DB
    DB --> TAGS
    TAGS --> UI["Perspective dashboard<br/>alarms, status table, map, power chart"]
    ALM --> UI
    DB --> RPT["T-SQL reports<br/>energy, faults, comms health"]
```

| Layer | Technology |
|---|---|
| SCADA platform | Ignition 8.3 (Perspective, Tag Historian / SQL Historian, Alarming) |
| Database | SQL Server 2019 Developer (named instance, static TCP port) |
| Scripting | Jython 2.7 (gateway timer events, binding transforms) |
| Reporting | T-SQL: window functions, dynamic SQL, partition metadata |

---

## Features

**Asset model**
- `dbo.StreetLight` asset registry in SQL Server (location, zone, lamp rating, install date) is the source of truth.
- A `StreetLight` UDT (template) with 12 tags; 50 instances generated **from the SQL table by script**, not by hand.

**Simulation**
- Fast clock: 1 real minute = 1 simulated hour, so a full night cycle runs in 24 minutes.
- Lights switch on at 19:00, dim to 60% after midnight to save energy, and switch off at 07:00.
- Random faults with random repair times: **lamp out**, **day burner** (on during the day), **no communication** (values freeze).

**Alarming**
- Three alarms on the `FaultCode` tag with priorities, labels and manual acknowledgement.
- Operators acknowledge alarms from the dashboard; the full alarm life cycle (active, acknowledged, cleared) is visible.

**History**
- PowerW, On, DimLevel, Voltage and FaultCode historized to SQL Server through a SQL Historian (250 tags).

**Operator dashboard (Perspective)**
- Alarm status table with acknowledge / shelve.
- Live status table of all 50 lights, refreshed every 5 seconds.
- Map of Grand Prairie, TX with color-coded markers (on, off, lamp out, day burner, no comms).
- Power history chart showing the on / dim / off cycle and fault events.

---

## SQL reporting

`sql/02_history_view.sql` creates **`dbo.usp_RefreshLightHistoryView`**. Ignition's historian writes a new data table every month (`sqlt_data_1_2026_12`, ...), so the procedure reads Ignition's partition metadata (`sqlth_partitions`) and rebuilds `dbo.vw_LightHistory` over every partition with dynamic SQL. It also:
- converts Ignition's epoch-millisecond timestamps to `datetime` (UTC),
- parses tag paths into `LightID` and `TagName`,
- keeps only good-quality data (`dataintegrity = 192`).

`sql/03_reports.sql` contains four reports:

| Report | Technique | Question it answers |
|---|---|---|
| Energy per light (kWh) | `LEAD()` time-weighting of on-change values | Which lights use the most energy? |
| Energy per zone (kWh) | Same, rolled up by zone | How do areas compare? |
| Fault history and repair time | `LAG()` to find fault starts, `LEAD()` for repairs | Which lights fail most, and how fast are they fixed? |
| Communication health | Time since last report | Which lights have stopped reporting? |

### Findings from the data

- **Zone energy was balanced** (North 1.035 kWh vs South 1.011 kWh in one hour), matching an identical lamp mix in both zones.
- **Average repair time matched the simulation's design**: most lights averaged 170–435 s against a theoretical mean of about 250 s, which validated the report logic.
- **Outages distort repair times.** A few lights showed 3,000–6,000 s repair times. These were faults open while the gateway was stopped, not slow repairs. Repair-time reporting should exclude or flag outage periods.
- **Frozen values distort energy.** The light with the highest energy (SL-009) was in a communication loss: its last power reading was held in history and counted as real consumption. Energy reports should exclude or estimate periods with no communication. Reports 3 and 4 identify exactly those periods.

---

## Repository contents

```
sql/
  01_setup_database.sql        Database, Ignition login, asset table, 50 sample lights
  02_history_view.sql          Self-maintaining history view over monthly partitions
  03_reports.sql               Energy, fault and communication reports
ignition/
  scripts/
    create_streetlight_tags.py             Script Console: build 50 UDT instances from SQL
    gateway_timer_streetlight_sim.py       Gateway timer: the simulation
    perspective_status_table_transform.py  Status table binding transform
    perspective_map_markers_transform.py   Map markers binding transform
  StreetLights_project_export.zip          Ignition project export (views, scripts)
  StreetLight_tags.json                    Tag / UDT export
docs/
  screenshots/
```

---

## How to run it

1. **SQL Server**: enable TCP/IP and mixed-mode authentication, then run `sql/01_setup_database.sql` (set your own password first).
2. **Ignition 8.3** (Maker Edition or trial):
   - Gateway: create a database connection `StreetLightDB` (`jdbc:sqlserver://localhost:<port>`, `databaseName=StreetLightDB;trustServerCertificate=true`).
   - Gateway: **Services > Historians > Create Historian > SQL Historian** named `StreetLightHistory` on that connection.
   - Designer: import `ignition/StreetLight_tags.json` (or create the `StreetLight` UDT and run `create_streetlight_tags.py`).
   - Import the project export, or recreate the gateway timer script and Perspective view from `ignition/scripts/`.
3. Let the simulation run for a while, then run `sql/02_history_view.sql` and `sql/03_reports.sql`.

---

## Problems solved along the way

- **SQL Server would not start after a restart (TDSSNIClient error 0x2740).** Two instances were configured for port 1433. Assigned the named instance a static port (14330) and pointed the JDBC URL at it. The earlier "Login failed" from Ignition had the same root cause: it was reaching the other instance.
- **Designer writes rejected.** The Designer defaults to read-only communication; switched to Read/Write for setup scripts.
- **Jython indentation errors** in timer scripts and transforms: Ignition 8.3 wraps timer code in a function, and mixing tabs and spaces breaks the block.
- **Map "Component Error".** The Map component rejected markers missing required keys (`properties`, `event`, `popup`) and an icon name not in Ignition's library. Built markers from the component's own default schema.
- **Flex layout squeezing components.** Set `shrink: 0` with explicit `basis` values and `overflow: auto` on the root container.

---

## Possible next steps

- Replace tag-path parsing in the view with a tag-ID lookup table so reports stay fast at scale.
- Schedule the view refresh with a SQL Server Agent job (1st of each month).
- Add an alarm journal in SQL Server and report alarm response times.
- Feed the reports into Power BI or a Perspective report page.

---

**Author:** Peter Ashie, SQL Server / Azure Database Administrator
