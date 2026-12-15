/* =====================================================================
   Street Light SCADA - 03: Operational reports
   Requires dbo.vw_LightHistory (02_history_view.sql).
   Ignition stores values on change, so durations come from LEAD().
   ===================================================================== */

USE StreetLightDB;
GO

/* ---------------------------------------------------------------------
   Report 1: Energy per light, last hour (kWh)
   Time-weighted: each power reading x how long it lasted.
   --------------------------------------------------------------------- */
WITH p AS (
    SELECT LightID, TimeUTC, floatvalue AS PowerW,
           LEAD(TimeUTC) OVER (PARTITION BY LightID ORDER BY t_stamp) AS NextTime
    FROM dbo.vw_LightHistory
    WHERE TagName = 'powerw'
      AND TimeUTC >= DATEADD(HOUR, -1, SYSUTCDATETIME())
)
SELECT p.LightID, s.Street, s.Zone, s.RatedWatts,
       CAST(SUM(p.PowerW * DATEDIFF(MILLISECOND, p.TimeUTC, ISNULL(p.NextTime, SYSUTCDATETIME()))
                / 3600000.0) / 1000.0 AS decimal(10,4)) AS EnergyKWh
FROM p
JOIN dbo.StreetLight AS s ON s.LightID = p.LightID
GROUP BY p.LightID, s.Street, s.Zone, s.RatedWatts
ORDER BY EnergyKWh DESC;
GO

/* ---------------------------------------------------------------------
   Report 2: Energy per zone, last hour (kWh)
   --------------------------------------------------------------------- */
WITH p AS (
    SELECT LightID, TimeUTC, floatvalue AS PowerW,
           LEAD(TimeUTC) OVER (PARTITION BY LightID ORDER BY t_stamp) AS NextTime
    FROM dbo.vw_LightHistory
    WHERE TagName = 'powerw'
      AND TimeUTC >= DATEADD(HOUR, -1, SYSUTCDATETIME())
)
SELECT s.Zone,
       COUNT(DISTINCT p.LightID) AS Lights,
       CAST(SUM(p.PowerW * DATEDIFF(MILLISECOND, p.TimeUTC, ISNULL(p.NextTime, SYSUTCDATETIME()))
                / 3600000.0) / 1000.0 AS decimal(10,3)) AS EnergyKWh
FROM p
JOIN dbo.StreetLight AS s ON s.LightID = p.LightID
GROUP BY s.Zone
ORDER BY EnergyKWh DESC;
GO

/* ---------------------------------------------------------------------
   Report 3: Fault history and repair time (MTTR-style)
   LAG() finds where a fault starts (0 -> non-zero); LEAD() finds the repair.
   --------------------------------------------------------------------- */
WITH f AS (
    SELECT LightID, TimeUTC, intvalue AS FaultCode,
           LAG(intvalue, 1, 0) OVER (PARTITION BY LightID ORDER BY t_stamp) AS PrevCode,
           LEAD(TimeUTC)       OVER (PARTITION BY LightID ORDER BY t_stamp) AS RepairedAt
    FROM dbo.vw_LightHistory
    WHERE TagName = 'faultcode'
)
SELECT LightID,
       COUNT(*)                                       AS FaultEvents,
       SUM(CASE WHEN FaultCode = 1 THEN 1 ELSE 0 END) AS LampOut,
       SUM(CASE WHEN FaultCode = 2 THEN 1 ELSE 0 END) AS DayBurner,
       SUM(CASE WHEN FaultCode = 3 THEN 1 ELSE 0 END) AS NoComms,
       AVG(DATEDIFF(SECOND, TimeUTC, RepairedAt))     AS AvgRepairSeconds,
       SUM(CASE WHEN RepairedAt IS NULL THEN 1 ELSE 0 END) AS StillOpen
FROM f
WHERE FaultCode <> 0 AND PrevCode = 0
GROUP BY LightID
ORDER BY FaultEvents DESC;
GO

/* ---------------------------------------------------------------------
   Report 4: Communication health
   Voltage normally reports every 5 seconds; long silence = comms problem.
   --------------------------------------------------------------------- */
SELECT LightID,
       MAX(TimeUTC) AS LastReportUTC,
       DATEDIFF(SECOND, MAX(TimeUTC), SYSUTCDATETIME()) AS SecondsSilent,
       CASE WHEN DATEDIFF(SECOND, MAX(TimeUTC), SYSUTCDATETIME()) > 60
            THEN 'CHECK COMMS' ELSE 'OK' END AS CommsStatus
FROM dbo.vw_LightHistory
WHERE TagName = 'voltage'
GROUP BY LightID
ORDER BY SecondsSilent DESC;
GO
