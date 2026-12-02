-- 11.1  DSAI pass mark -> 65
UPDATE academic.Courses
SET    PassingScore = 65
WHERE  DepartmentId = (SELECT Id FROM academic.Departments WHERE Code = 'DSAI');

-- 11.2  Letter grades for finished enrollments with a score
UPDATE delivery.Enrollments
SET    FinalGrade = CASE WHEN FinalScore >= 90 THEN 'A'
                        WHEN FinalScore >= 80 THEN 'B'
                        WHEN FinalScore >= 70 THEN 'C'
                        WHEN FinalScore >= 60 THEN 'D'
                        ELSE 'F' END
WHERE  FinalScore IS NOT NULL
  AND  EnrollmentStatusId IN (SELECT Id FROM ref.EnrollmentStatuses WHERE IsFinal = 1);

-- 11.3  Remove the Teaching Assistant role
DELETE FROM identity.Roles WHERE Code = 'TEACHING_ASSISTANT';

-- 11.4  Staging table, 3 payments, emptied with TRUNCATE (minimal logging, resets identity)
DROP TABLE IF EXISTS finance.Lab3_PaymentStaging;
CREATE TABLE finance.Lab3_PaymentStaging
(
    Id BIGINT IDENTITY(1,1) PRIMARY KEY,
    InvoiceId BIGINT NOT NULL,
    PaymentMethodId TINYINT NOT NULL,
    Amount DECIMAL(18,2) NOT NULL,
    PaidAtUtc DATETIME2 NOT NULL
);
INSERT INTO finance.Lab3_PaymentStaging (InvoiceId, PaymentMethodId, Amount, PaidAtUtc)
VALUES (1, 1, 1500.00, SYSUTCDATETIME()),
       (2, 2,  750.50, SYSUTCDATETIME()),
       (3, 3, 3000.00, SYSUTCDATETIME());
SELECT * FROM finance.Lab3_PaymentStaging;
TRUNCATE TABLE finance.Lab3_PaymentStaging;
SELECT COUNT(*) AS RowsLeft FROM finance.Lab3_PaymentStaging;

/* ===== TASK 12 ===== */

-- 12.1  Change the pass mark and record its history in one statement
DROP TABLE IF EXISTS academic.Lab3_CoursePassMarkHistory;
CREATE TABLE academic.Lab3_CoursePassMarkHistory
(
    Id INT IDENTITY(1,1) PRIMARY KEY,
    CourseId INT NOT NULL,
    OldPassMark DECIMAL(9,2) NULL,
    NewPassMark DECIMAL(9,2) NULL,
    ChangedAtUtc DATETIME2 NOT NULL,
    ChangedBy NVARCHAR(128) NOT NULL
);
UPDATE academic.Courses
SET    PassingScore = 70
OUTPUT inserted.Id, deleted.PassingScore, inserted.PassingScore, SYSUTCDATETIME(), SUSER_SNAME()
INTO   academic.Lab3_CoursePassMarkHistory (CourseId, OldPassMark, NewPassMark, ChangedAtUtc, ChangedBy)
WHERE  DepartmentId = (SELECT Id FROM academic.Departments WHERE Code = 'DSAI');
SELECT * FROM academic.Lab3_CoursePassMarkHistory;

-- 12.2  Delete announcements expired > 6 months ago and archive them in one statement
DROP TABLE IF EXISTS communication.Lab3_AnnouncementsArchive;
SELECT TOP (0) CAST(Id AS BIGINT) AS Id, Title, Body, PublishedAtUtc, ExpiresAtUtc,
       CreatedByUserId, SYSUTCDATETIME() AS ArchivedAtUtc
INTO   communication.Lab3_AnnouncementsArchive
FROM   communication.Announcements;
DELETE FROM communication.Announcements
OUTPUT deleted.Id, deleted.Title, deleted.Body, deleted.PublishedAtUtc, deleted.ExpiresAtUtc,
       deleted.CreatedByUserId, SYSUTCDATETIME()
INTO   communication.Lab3_AnnouncementsArchive
WHERE  ExpiresAtUtc < DATEADD(MONTH, -6, SYSUTCDATETIME());
SELECT COUNT(*) AS Archived FROM communication.Lab3_AnnouncementsArchive;

