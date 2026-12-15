/* =====================================================================
   Street Light SCADA - 01: Database setup
   Creates the StreetLightDB database, a SQL login for Ignition, and the
   street light asset registry with 50 sample lights (Grand Prairie, TX).

   Prerequisites on the SQL Server instance:
     - TCP/IP enabled (SQL Server Configuration Manager)
     - Mixed mode authentication (SQL Server and Windows Authentication)
   ===================================================================== */

CREATE DATABASE StreetLightDB;
GO

-- Replace the password before running. Never commit real passwords.
CREATE LOGIN ignition_svc WITH PASSWORD = '<CHANGE_ME_Str0ng!>';
GO

USE StreetLightDB;
GO

CREATE USER ignition_svc FOR LOGIN ignition_svc;
ALTER ROLE db_owner ADD MEMBER ignition_svc;   -- Ignition creates its own history tables
GO

-- Asset registry: the physical details of each street light
CREATE TABLE dbo.StreetLight (
    LightID      VARCHAR(10)   NOT NULL PRIMARY KEY,   -- e.g. SL-001
    Street       VARCHAR(100)  NOT NULL,
    Zone         VARCHAR(20)   NOT NULL,               -- North / South
    Latitude     DECIMAL(9,6)  NOT NULL,
    Longitude    DECIMAL(9,6)  NOT NULL,
    RatedWatts   INT           NOT NULL,
    InstallDate  DATE          NOT NULL
);
GO

-- 50 sample lights on a 10 x 5 grid in Grand Prairie, TX
;WITH n AS (
    SELECT TOP (50) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects
)
INSERT dbo.StreetLight (LightID, Street, Zone, Latitude, Longitude, RatedWatts, InstallDate)
SELECT
    'SL-' + RIGHT('000' + CAST(i AS VARCHAR(3)), 3),
    CHOOSE((i - 1) % 5 + 1, 'Main St', 'Carrier Pkwy', 'Belt Line Rd', 'Tarrant Rd', 'Great Southwest Pkwy'),
    CASE WHEN i <= 25 THEN 'North' ELSE 'South' END,
    32.7460 + ((i - 1) / 10) * 0.0030,
    -97.0100 + ((i - 1) % 10) * 0.0030,
    CASE WHEN i % 3 = 0 THEN 150 ELSE 100 END,
    DATEADD(DAY, -i * 30, '2026-01-01')
FROM n;
GO

SELECT COUNT(*) AS Lights FROM dbo.StreetLight;   -- expect 50
GO
