/* Database Assignment 3 - LmsTrainingLab - Tasks 1-4 */

/* ===== TASK 1 - Finance meeting ===== */
-- Run 1.1-1.3 together (select all, Ctrl+Enter): the # temp table is session-only.

-- 1.1 + 1.2  Overdue, not fully paid, with priority
DROP TABLE IF EXISTS #OverdueInvoices;
SELECT  i.Id AS InvoiceId,
        i.StudentId,
        i.TotalAmount,
        i.PaidAmount,
        i.TotalAmount - i.PaidAmount AS Remaining,
        DATEDIFF(DAY, i.DueAtUtc, SYSUTCDATETIME()) AS DaysLate,
        CASE WHEN i.DueAtUtc < DATEADD(MONTH, -2, SYSUTCDATETIME())
                  OR i.TotalAmount - i.PaidAmount > 10000 THEN 'Urgent'
             WHEN i.DueAtUtc < DATEADD(MONTH, -1, SYSUTCDATETIME()) THEN 'Medium'
             ELSE 'Low' END AS Priority
INTO    #OverdueInvoices
FROM    finance.Invoices AS i
WHERE   i.DueAtUtc < SYSUTCDATETIME()
  AND   i.PaidAmount < i.TotalAmount;

-- 1.3  Urgent first, largest amount first
SELECT   InvoiceId, StudentId, TotalAmount, PaidAmount, Remaining, DaysLate, Priority
FROM     #OverdueInvoices
ORDER BY CASE Priority WHEN 'Urgent' THEN 1 WHEN 'Medium' THEN 2 ELSE 3 END,
         Remaining DESC;

/* ===== TASK 2 - New department ===== */
-- If a value already exists, add your initials (e.g. DSAI-AM) and reuse it below.

-- 2.1
INSERT INTO academic.Departments (Code, Name)
VALUES ('DSAI', N'Data Science & Artificial Intelligence');

-- 2.2
INSERT INTO academic.Courses (DepartmentId, Code, Title, CreditHours, PassingScore)
VALUES ((SELECT Id FROM academic.Departments WHERE Code = 'DSAI'),
        'DSAI-101', N'Introduction to Data Analysis', 3, 60);

-- 2.3
INSERT INTO delivery.AcademicTerms
       (AcademicYear, TermCode, Name, StartDate, EndDate, RegistrationStartDate, RegistrationEndDate)
VALUES (2027, 'SUMMER', N'Summer 2027', '2027-06-15', '2027-08-31', '2027-05-01', '2027-06-10');

-- 2.4  To all students: SectionId NULL. Status 2 = published (needs PublishedAtUtc).
INSERT INTO communication.Announcements
       (SectionId, Title, Body, PublishedAtUtc, CreatedByUserId, Status)
VALUES (NULL,
        N'Summer 2027 registration opens on 1 May',
        N'Registration for Summer 2027 opens on 1 May 2027 and closes on 10 June 2027.',
        SYSUTCDATETIME(),
        (SELECT MIN(Id) FROM [identity].Users),
        2);

-- 2.5
INSERT INTO [identity].Roles (Code, Name)
VALUES ('TEACHING_ASSISTANT', N'Teaching Assistant');

/* ===== TASK 3 - Invoice numbers ===== */

-- 3.1  A sequence: not tied to any table, shared by every app, always increasing.
--      Starts after the highest LAB-INV number already used. Run as one batch.
DROP SEQUENCE IF EXISTS finance.InvoiceNumberSeq;

DECLARE @lastNumber BIGINT;

SELECT @lastNumber = ISNULL(MAX(
           TRY_CAST(
               RIGHT(InvoiceNumber, CHARINDEX('-', REVERSE(InvoiceNumber)) - 1)
               AS BIGINT)
       ), 0)
FROM   finance.Invoices
WHERE  InvoiceNumber LIKE 'LAB-INV-%';

DECLARE @startFrom BIGINT = @lastNumber + 1;

DECLARE @createSequence NVARCHAR(300) =
    N'CREATE SEQUENCE finance.InvoiceNumberSeq AS BIGINT START WITH '
    + CAST(@startFrom AS NVARCHAR(20))
    + N' INCREMENT BY 1 NO CACHE;';

EXEC sp_executesql @createSequence;
-- 3.2  One invoice: 4,500 EGP, due in 30 days, nothing paid
INSERT INTO finance.Invoices
       (InvoiceNumber, StudentId, TermId, CurrencyCode, IssuedAtUtc, DueAtUtc, TotalAmount, PaidAmount)
VALUES (CONCAT('LAB-INV-', YEAR(SYSUTCDATETIME()), '-',
               FORMAT(NEXT VALUE FOR finance.InvoiceNumberSeq, '000000')),
        (SELECT MIN(Id) FROM identity.StudentProfiles),
        (SELECT TOP (1) Id FROM delivery.AcademicTerms
         WHERE StartDate <= CAST(SYSUTCDATETIME() AS DATE) ORDER BY StartDate DESC),
        'EGP', SYSUTCDATETIME(), DATEADD(DAY, 30, SYSUTCDATETIME()), 4500, 0);

SELECT TOP (1) InvoiceNumber, StudentId, TotalAmount, PaidAmount, DueAtUtc
FROM   finance.Invoices ORDER BY Id DESC;

-- 3.3  A number taken inside a rolled-back transaction is lost (gap). Run as one batch.
BEGIN TRANSACTION;
    SELECT NEXT VALUE FOR finance.InvoiceNumberSeq AS TakenInsideTransaction;
ROLLBACK TRANSACTION;
SELECT NEXT VALUE FOR finance.InvoiceNumberSeq AS NextAfterRollback;

/* ===== TASK 4 - Copy sections into Summer 2027 ===== */
-- One statement; OUTPUT shows the new sections. Status/instructors/slots are not copied.
INSERT INTO delivery.Sections (CourseId, TermId, SectionCode, Capacity, Location, DeliveryMode)
OUTPUT inserted.Id, inserted.CourseId, inserted.SectionCode, inserted.Capacity, inserted.Location
SELECT s.CourseId,
       (SELECT Id FROM delivery.AcademicTerms WHERE Name = N'Summer 2027'),
       s.SectionCode, s.Capacity, s.Location, s.DeliveryMode
FROM   delivery.Sections AS s
WHERE  s.TermId = (SELECT TOP (1) Id FROM delivery.AcademicTerms
                   WHERE StartDate < '2027-06-15' ORDER BY StartDate DESC);
