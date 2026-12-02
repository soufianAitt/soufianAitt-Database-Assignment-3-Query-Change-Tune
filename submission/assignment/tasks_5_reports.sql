/* Task 5 - Management reports. One table per query, no JOIN, no subquery. */

-- 5.1  Course catalog, heaviest first then A-Z
SELECT   Code AS [Course Code], Title AS [Course Title], CreditHours AS [Credit Hours]
FROM     academic.Courses
ORDER BY CreditHours DESC, Title;

-- 5.2  5 random students (different every run)
SELECT TOP (5) Id, StudentNumber
FROM   identity.StudentProfiles
ORDER BY NEWID();

-- 5.3  Emails padded with spaces. DATALENGTH also catches trailing spaces (which = ignores).
SELECT Id, Email
FROM   identity.Users
WHERE  DATALENGTH(Email) <> DATALENGTH(TRIM(Email));

-- 5.4  Emails not lowercase. Forced case-sensitive compare.
SELECT Id, Email
FROM   identity.Users
WHERE  Email COLLATE Latin1_General_CS_AS <> LOWER(Email);

-- 5.5  Invalid emails: no @, nothing before @, or no dot after @
SELECT Id, Email
FROM   identity.Users
WHERE  CHARINDEX('@', Email) = 0
    OR CHARINDEX('@', Email) = 1
    OR CHARINDEX('.', Email, CHARINDEX('@', Email)) = 0;

-- 5.6  Email providers, each once, A-Z
SELECT DISTINCT LOWER(SUBSTRING(Email, CHARINDEX('@', Email) + 1, 320)) AS Provider
FROM     identity.Users
WHERE    CHARINDEX('@', Email) > 0
ORDER BY Provider;

-- 5.7  Last login newest first, never-logged-in last
SELECT   Id, Email, LastLoginAtUtc
FROM     identity.Users
ORDER BY CASE WHEN LastLoginAtUtc IS NULL THEN 1 ELSE 0 END, LastLoginAtUtc DESC;

-- 5.8  Payments in October 2026 (half-open range keeps all of 31 Oct)
SELECT Id, InvoiceId, Amount, PaidAtUtc
FROM   finance.Payments
WHERE  PaidAtUtc >= '2026-10-01' AND PaidAtUtc < '2026-11-01';

-- 5.9  Payments between 00:00 and 05:00 Cairo time (stored UTC)
SELECT Id, InvoiceId, Amount,
       PaidAtUtc AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time' AS PaidAtCairo
FROM   finance.Payments
WHERE  DATEPART(HOUR, PaidAtUtc AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time') < 5;

-- 5.10  Attendance sessions on a Friday (1900-01-05 was a Friday)
SELECT Id, SessionDate, Topic
FROM   attendance.AttendanceSessions
WHERE  DATEDIFF(DAY, '19000105', SessionDate) % 7 = 0;

-- 5.11  Egyptian mobiles: 010/011/012/015 + 8 digits, local or +20
SELECT Id, PhoneNumber
FROM   identity.Users
WHERE  PhoneNumber LIKE '01[0125][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
    OR PhoneNumber LIKE '+201[0125][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]';

-- 5.12  Mask phone: first 3 and last 2 visible
SELECT Id,
       CASE WHEN LEN(PhoneNumber) > 5
            THEN LEFT(PhoneNumber, 3) + REPLICATE('*', LEN(PhoneNumber) - 5) + RIGHT(PhoneNumber, 2)
            ELSE PhoneNumber END AS MaskedPhone
FROM   identity.Users
WHERE  PhoneNumber IS NOT NULL;

-- 5.13  Running number after the last dash, as a number
SELECT   InvoiceNumber,
         TRY_CAST(RIGHT(InvoiceNumber, CHARINDEX('-', REVERSE(InvoiceNumber) + '-') - 1) AS INT) AS RunningNumber
FROM     finance.Invoices
ORDER BY RunningNumber;

-- 5.14  Lesson length
SELECT Id, Title,
       CASE WHEN EstimatedMinutes IS NULL THEN 'Not set'
            WHEN EstimatedMinutes < 60    THEN CONCAT(EstimatedMinutes, ' min')
            ELSE CONCAT(EstimatedMinutes / 60, ' h ', EstimatedMinutes % 60, ' min') END AS Length
FROM   content.Lessons;

-- 5.15  Announcements mentioning a percentage ([%] = a literal percent sign)
SELECT Id, Title
FROM   communication.Announcements
WHERE  Title LIKE '%[0-9][%]%' OR Title LIKE '%[0-9] [%]%'
    OR Body  LIKE '%[0-9][%]%' OR Body  LIKE '%[0-9] [%]%';

-- 5.16  5 largest invoices plus any tied with the 5th
SELECT TOP (5) WITH TIES InvoiceNumber, TotalAmount
FROM   finance.Invoices
ORDER BY TotalAmount DESC;

-- 5.17  Top 10% of payments by amount
SELECT TOP (10) PERCENT Id, InvoiceId, Amount
FROM   finance.Payments
ORDER BY Amount DESC;

-- 5.18  Everything except Hall A, including sections with no location
SELECT Id, CourseId, TermId, SectionCode, Location
FROM   delivery.Sections
WHERE  Location <> N'Hall A' OR Location IS NULL;

-- 5.19  Invoices with money owed (zero total never breaks the percentage)
SELECT   InvoiceNumber,
         TotalAmount - PaidAmount AS AmountOwed,
         CASE WHEN PaidAmount > 0 THEN 'Partially paid' ELSE 'Not paid' END AS PaymentState,
         CASE WHEN DueAtUtc < SYSUTCDATETIME() THEN 'Overdue' ELSE 'Not overdue' END AS DueState,
         CAST(ROUND(100.0 * PaidAmount / NULLIF(TotalAmount, 0), 1) AS DECIMAL(5,1)) AS PercentPaid
FROM     finance.Invoices
WHERE    PaidAmount < TotalAmount AND TotalAmount > 0
ORDER BY AmountOwed DESC;

-- 5.20  Admin screen, 20 per page, newest first, page 3
SELECT   Id, Email, CreatedAtUtc
FROM     identity.Users
ORDER BY CreatedAtUtc DESC, Id DESC
OFFSET 40 ROWS FETCH NEXT 20 ROWS ONLY;

-- 5.21  Keyset paging: next 50 after the last id shown (stays fast on any page)
DECLARE @LastId BIGINT = 0;
SELECT TOP (50) Id, OccurredAtUtc, ActionCode
FROM   operations.AuditLogs
WHERE  Id > @LastId
ORDER BY Id;

-- 5.22  Latest 10 payments (the colleague's query was missing ORDER BY)
SELECT TOP (10) Id, InvoiceId, Amount, PaidAtUtc
FROM   finance.Payments
ORDER BY PaidAtUtc DESC, Id DESC;

-- 5.23  (Challenge) 10 longest published lesson titles over 40 chars, each once
SELECT TOP (10)
       UPPER(TRIM(Title)) AS Title,
       LEN(TRIM(Title))   AS TitleLength,
       CASE WHEN MAX(EstimatedMinutes) IS NULL THEN 'Not set'
            WHEN MAX(EstimatedMinutes) <= 15   THEN 'Quick'
            WHEN MAX(EstimatedMinutes) <= 45   THEN 'Standard'
            ELSE 'Long' END AS Kind
FROM     content.Lessons
WHERE    IsPublished = 1 AND LEN(TRIM(Title)) > 40
GROUP BY UPPER(TRIM(Title)), LEN(TRIM(Title))
ORDER BY TitleLength DESC, Title;

-- 5.24  (Challenge) Overdue unpaid overview, 12 newest months
SELECT TOP (12)
       CONVERT(CHAR(7), DueAtUtc, 126) AS DueMonth,
       CurrencyCode,
       CASE WHEN PaidAmount > 0 THEN 'Partially paid' ELSE 'Not paid' END AS PaymentState,
       COUNT(*) AS Invoices,
       SUM(TotalAmount - PaidAmount) AS TotalOwed
FROM     finance.Invoices
WHERE    DueAtUtc < SYSUTCDATETIME() AND PaidAmount < TotalAmount
GROUP BY CONVERT(CHAR(7), DueAtUtc, 126), CurrencyCode,
         CASE WHEN PaidAmount > 0 THEN 'Partially paid' ELSE 'Not paid' END
ORDER BY DueMonth DESC, CurrencyCode, PaymentState;
