
-- 7.1  
SELECT Id, Email FROM identity.Users 
WHERE YEAR(CreatedAtUtc) = 2026 AND MONTH(CreatedAtUtc) = 3;
SELECT Id, Email FROM identity.Users 
WHERE CreatedAtUtc >= '2026-03-01' AND CreatedAtUtc < '2026-04-01';

-- 7.2  
SELECT Id, InvoiceId, Amount FROM finance.Payments 
WHERE DATEDIFF(DAY, PaidAtUtc, SYSUTCDATETIME()) <= 30;
SELECT Id, InvoiceId, Amount FROM finance.Payments
WHERE  PaidAtUtc >= DATEADD(DAY, -30, CAST(CAST(SYSUTCDATETIME() AS DATE) AS DATETIME2));

-- 7.3  
SELECT Id, FirstName, LastName FROM identity.Users 
WHERE LEFT(LastName, 3) = N'Abd';
SELECT Id, FirstName, LastName FROM identity.Users 
WHERE LastName LIKE N'Abd%';

-- 7.4  
SELECT * FROM operations.AuditLogs 
WHERE Id + 1 = 50001;
SELECT * FROM operations.AuditLogs 
WHERE Id = 50000;

-- 7.5  
SELECT Id, TotalAmount, PaidAmount FROM finance.Invoices 
WHERE InvoiceNumber = N'LAB-INV-2026-000001';
SELECT Id, TotalAmount, PaidAmount FROM finance.Invoices 
WHERE InvoiceNumber = 'LAB-INV-2026-000001';

-- 7.6  
DECLARE @Email NVARCHAR(320) = N'someone@example.com';
SELECT Id, FirstName, LastName FROM identity.Users 
WHERE UPPER(Email) = UPPER(@Email);
SELECT Id, FirstName, LastName FROM identity.Users 
WHERE Email = @Email;

-- 7.7  
DECLARE @LastName NVARCHAR(100) = N'Hassan';
SELECT Id, FirstName, Email FROM identity.Users WHERE (@LastName IS NULL OR LastName = @LastName);
SELECT Id, FirstName, Email FROM identity.Users WHERE (@LastName IS NULL OR LastName = @LastName) OPTION (RECOMPILE);

-- 7.8  
SELECT Id, Email FROM identity.Users 
WHERE DATEADD(DAY, 30, CreatedAtUtc) < SYSUTCDATETIME();
SELECT Id, Email FROM identity.Users 
WHERE CreatedAtUtc < DATEADD(DAY, -30, SYSUTCDATETIME());

