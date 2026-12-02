
-- 8.0  Build ~1,048,576 wide rows
DROP TABLE IF EXISTS dbo.Lab3_SpillDemo;
CREATE TABLE dbo.Lab3_SpillDemo (Id INT IDENTITY(1,1) PRIMARY KEY, GroupKey INT NOT NULL, Payload CHAR(400) NOT NULL);
INSERT INTO dbo.Lab3_SpillDemo (GroupKey, Payload) VALUES (1, REPLICATE('x', 400));
DECLARE @i INT = 0;
WHILE @i < 20
BEGIN
    INSERT INTO dbo.Lab3_SpillDemo (GroupKey, Payload)
    SELECT ABS(CHECKSUM(NEWID())) % 1000, REPLICATE(CHAR(65 + ABS(CHECKSUM(NEWID())) % 26), 400)
    FROM dbo.Lab3_SpillDemo;
    SET @i += 1;
END;
SELECT COUNT(*) AS TotalRows FROM dbo.Lab3_SpillDemo;

-- 8.1  Spill: a table variable has no stats -> estimate 1 row -> too little memory -> Sort spills to tempdb
DECLARE @t TABLE (Id INT, GroupKey INT, Payload CHAR(400));
INSERT INTO @t SELECT Id, GroupKey, Payload FROM dbo.Lab3_SpillDemo;
SELECT Id, GroupKey, Payload FROM @t ORDER BY Payload
-- Screenshot the yellow warning on the Sort.

-- 8.2  Fix: a #temp table has stats -> right estimate -> no spill
DROP TABLE IF EXISTS #t;
SELECT Id, GroupKey, Payload INTO #t FROM dbo.Lab3_SpillDemo;
SELECT Id, GroupKey, Payload FROM #t ORDER BY Payload;
DROP TABLE IF EXISTS #t;

-- 9.1  DISTINCT, no index -> Hash Match (Aggregate)
SELECT DISTINCT GroupKey FROM dbo.Lab3_SpillDemo;

-- 9.2  The cheaper way: with an index the data is ordered -> Stream Aggregate (no hash, no grant)
CREATE INDEX IX_Lab3_SpillDemo_GroupKey ON dbo.Lab3_SpillDemo (GroupKey);
SELECT DISTINCT GroupKey FROM dbo.Lab3_SpillDemo;
DROP INDEX IX_Lab3_SpillDemo_GroupKey ON dbo.Lab3_SpillDemo;

-- 9.3  DISTINCT on a unique column -> no aggregate at all, the PK proves uniqueness
SELECT DISTINCT Id FROM dbo.Lab3_SpillDemo;
