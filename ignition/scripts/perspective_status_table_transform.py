# Perspective > Dashboard view > Table component
# Binding on props.data: Expression  now(5000)
# Transform: Script
#
# Reads all 50 lights in one call and returns a dataset with a fixed column order.

def transform(self, value, quality, timestamp):
    base = "[default]StreetLights/"
    ids = ["SL-%03d" % i for i in range(1, 51)]
    fields = ["Street", "Zone", "On", "DimLevel", "PowerW", "Voltage", "FaultCode", "LastUpdate"]
    status = {0: "OK", 1: "Lamp out", 2: "Day burner", 3: "No comms"}

    paths = [base + lid + "/" + f for lid in ids for f in fields]
    vals = [qv.value for qv in system.tag.readBlocking(paths)]

    rows = []
    n = len(fields)
    for i, lid in enumerate(ids):
        street, zone, on, dim, power, volts, code, last = vals[i * n:(i + 1) * n]
        rows.append({
            "Light": lid,
            "Street": street,
            "Zone": zone,
            "State": "On" if on else "Off",
            "DimPct": dim,
            "PowerW": power,
            "Voltage": volts,
            "Status": status.get(code or 0, "Unknown"),
            "LastUpdate": system.date.format(last, "HH:mm:ss") if last else ""
        })

    headers = ["Light", "Street", "Zone", "State", "DimPct", "PowerW", "Voltage", "Status", "LastUpdate"]
    data = [[r[h] for h in headers] for r in rows]
    return system.dataset.toDataSet(headers, data)
