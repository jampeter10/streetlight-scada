/* =====================================================================
   Street Light SCADA - 02: Reporting view over Ignition tag history

   Ignition's SQL Historian writes one data table per month
   (sqlt_data_1_2026_12, sqlt_data_1_2027_01, ...). A hard-coded view would
   go stale every month, so this procedure reads Ignition's own partition
   metadata (sqlth_partitions) and rebuilds the view over every partition.

   Schedule it with SQL Server Agent (e.g. 1st of each month, 00:05).
   ===================================================================== */

USE StreetLightDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_RefreshLightHistoryView
AS
BEGIN
    SET NOCOUNT ON;

    -- One SELECT per monthly partition table, combined with UNION ALL
    DECLARE @union nvarchar(max);
    SELECT @union = STRING_AGG(
               CAST(N'SELECT tagid, intvalue, floatvalue, dataintegrity, t_stamp FROM dbo.'
                    + QUOTENAME(pname) AS nvarchar(max)),
               N' UNION ALL ')
    FROM dbo.sqlth_partitions;

    DECLARE @sql nvarchar(max) = N'
CREATE OR ALTER VIEW dbo.vw_LightHistory
AS
SELECT
    UPPER(PARSENAME(REPLACE(te.tagpath, ''/'', ''.''), 2)) AS LightID,   -- sl-001 -> SL-001
    PARSENAME(REPLACE(te.tagpath, ''/'', ''.''), 1)        AS TagName,   -- powerw, faultcode, ...
    DATEADD(MILLISECOND, d.t_stamp % 1000,
            DATEADD(SECOND, d.t_stamp / 1000, ''19700101'')) AS TimeUTC, -- Ignition stores epoch ms (UTC)
    d.t_stamp,
    d.intvalue,
    d.floatvalue
FROM (' + @union + N') AS d
JOIN dbo.sqlth_te AS te ON te.id = d.tagid
WHERE d.dataintegrity = 192;   -- 192 = good quality';

    EXEC sys.sp_executesql @sql;
END;
GO

EXEC dbo.usp_RefreshLightHistoryView;
GO

-- Quick check: latest readings
SELECT TOP (10) * FROM dbo.vw_LightHistory ORDER BY t_stamp DESC;
GO
