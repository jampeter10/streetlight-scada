# Perspective > Dashboard view > Map component
# Binding on props.layers.ui.marker: Expression  now(5000)
# Transform: Script
#
# Builds one map marker per light, colored by status. Each marker must contain
# every key the Map expects (properties, event, popup, icon.style...), otherwise
# the component shows "Component Error". The icon must exist in Ignition's icon
# library: "material/location_on" works.

def transform(self, value, quality, timestamp):
    base = "[default]StreetLights/"
    ids = ["SL-%03d" % i for i in range(1, 51)]
    fields = ["Latitude", "Longitude", "Street", "On", "PowerW", "FaultCode"]
    statusText = {0: "OK", 1: "Lamp out", 2: "Day burner", 3: "No comms"}

    paths = [base + lid + "/" + f for lid in ids for f in fields]
    vals = [qv.value for qv in system.tag.readBlocking(paths)]

    markers = []
    n = len(fields)
    for i, lid in enumerate(ids):
        lat, lng, street, on, power, code = vals[i * n:(i + 1) * n]
        code = code or 0
        if code == 1:
            color = "#E53935"      # red: lamp out
        elif code == 2:
            color = "#FB8C00"      # orange: day burner
        elif code == 3:
            color = "#212121"      # black: no comms
        elif on:
            color = "#FDD835"      # yellow: on
        else:
            color = "#9E9E9E"      # grey: off

        text = "%s | %s | %s W | %s" % (lid, street, power, statusText.get(code, "Unknown"))

        markers.append({
            "name": lid,
            "properties": {},
            "enabled": True,
            "lat": lat,
            "lng": lng,
            "opacity": 1,
            "icon": {
                "path": "material/location_on",
                "color": color,
                "rotate": 0,
                "size": {"width": 28, "height": 28},
                "style": {"classes": ""}
            },
            "event": {"stopPropagation": False},
            "tooltip": {
                "content": {"text": text, "view": {"path": "", "params": {}}},
                "direction": "auto",
                "permanent": False,
                "sticky": False,
                "opacity": 1
            },
            "popup": {
                "enabled": False,
                "content": {"text": "", "view": {"path": "", "params": {}}},
                "width": {"max": 300, "min": 50},
                "height": {"max": None},
                "pan": {"auto": True},
                "closeButton": True,
                "autoClose": True,
                "closeOnEscapeKey": True,
                "closeOnClick": None
            }
        })
    return markers
