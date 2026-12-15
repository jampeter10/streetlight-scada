# Gateway Events > Timer > StreetLightSim
# Delay: 5000 ms, Fixed Delay, Shared threading
#
# Simulates 50 street lights reporting to SCADA.
# Fast clock: 1 real minute = 1 simulated hour (full day/night cycle in 24 minutes).
#   - On at 19:00, dimmed to 60% from 00:00, off at 07:00
#   - Random faults: 1 = lamp out, 2 = day burner, 3 = no comms (values freeze)
#   - Faults are "repaired" at random (~250 s average)

def handleTimerEvent():

    import random

    BASE = "[default]StreetLights/"
    ids = ["SL-%03d" % i for i in range(1, 51)]

    now = system.date.now()
    simHour = (system.date.getHour24(now) * 60 + system.date.getMinute(now)) % 24
    isNight = simHour >= 19 or simHour < 7
    dimLevel = 100 if simHour >= 19 else 60      # dim to 60% after midnight

    # Current fault state and lamp size for every light (one read call)
    readPaths = []
    for lid in ids:
        readPaths += [BASE + lid + "/FaultCode", BASE + lid + "/RatedWatts"]
    current = system.tag.readBlocking(readPaths)

    paths, values = ["[default]SimHour"], [simHour]

    for i, lid in enumerate(ids):
        code = current[2 * i].value or 0
        rated = current[2 * i + 1].value or 100

        # Repair existing faults sometimes, create new ones rarely
        if code != 0:
            if random.random() < 0.02:
                code = 0
        else:
            r = random.random()
            if r < 0.002:
                code = 1        # lamp out
            elif r < 0.003:
                code = 2        # day burner
            elif r < 0.004:
                code = 3        # no comms

        p = BASE + lid + "/"

        if code == 3:           # no comms: only the fault flags change, readings freeze
            paths += [p + "Fault", p + "FaultCode"]
            values += [True, 3]
            continue

        on = isNight or code == 2
        dim = (100 if code == 2 else dimLevel) if on else 0
        if on and code != 1:
            power = round(rated * dim / 100.0 * random.uniform(0.95, 1.05), 1)
        else:
            power = 0.0
        voltage = round(random.uniform(118.0, 122.0), 1)

        paths += [p + "On", p + "DimLevel", p + "PowerW", p + "Voltage",
                  p + "Fault", p + "FaultCode", p + "LastUpdate"]
        values += [on, dim, power, voltage, code != 0, code, now]

    # One write call for all 50 lights
    system.tag.writeBlocking(paths, values)
