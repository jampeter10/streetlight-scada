# Ignition Designer > Tools > Script Console
# Creates one StreetLight UDT instance per row of dbo.StreetLight and copies
# the asset details into the tags. Designer must be in Comm Read/Write mode.
# Prerequisite: the "StreetLight" UDT definition (see README) and the
# "StreetLightDB" database connection.

DB = "StreetLightDB"
BASE = "[default]StreetLights"

# 1. Folder for the lights
system.tag.configure("[default]", [{"name": "StreetLights", "tagType": "Folder"}], "o")

# 2. Read the asset table from SQL Server
rows = system.db.runQuery(
    "SELECT LightID, Street, Zone, Latitude, Longitude, RatedWatts "
    "FROM dbo.StreetLight ORDER BY LightID", DB)

# 3. One StreetLight UDT instance per row
instances = [{"name": r["LightID"], "tagType": "UdtInstance", "typeId": "StreetLight"} for r in rows]
print system.tag.configure(BASE, instances, "o")

# 4. Copy asset details into each light's tags
paths, values = [], []
for r in rows:
    p = BASE + "/" + r["LightID"] + "/"
    for col in ["Street", "Zone", "Latitude", "Longitude", "RatedWatts"]:
        paths.append(p + col)
        values.append(r[col])
system.tag.writeBlocking(paths, values)

# 5. Simulated clock tag used by the simulation
system.tag.configure("[default]", [{
    "name": "SimHour", "tagType": "AtomicTag",
    "valueSource": "memory", "dataType": "Int4", "value": 0
}], "o")

print "Created", len(rows), "streetlights"
