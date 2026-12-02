
## Task 5 — explanations of the tricky ones

| # | Key idea |
|---|----------|
| 5.2 | `ORDER BY NEWID()`: a new GUID per row on every run, so a different 5 every time. |
| 5.3 | `Email <> TRIM(Email)` **misses trailing spaces**: SQL Server ignores trailing spaces in `=`/`<>`. `DATALENGTH` counts real bytes and sees them. |
| 5.4 | Default collation is case-insensitive, so `Email <> LOWER(Email)` finds nothing. Forcing `COLLATE Latin1_General_CS_AS` makes it case-sensitive. |
| 5.7 | NULLs sort first in ascending and last in descending in SQL Server, but I made it explicit with `CASE WHEN … IS NULL` so it never depends on that. |
| 5.8 | `>= '2026-10-01' AND < '2026-11-01'`. Using `<= '2026-10-31'` means midnight 31 Oct and loses the whole last day. |
| 5.9 | Stored time is UTC. `AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time'` converts and handles Egypt's DST (needs up-to-date Windows time-zone data). |
| 5.10 | `DATEDIFF(DAY,'19000105',x) % 7 = 0` (1900-01-05 was a Friday) works under any language/`DATEFIRST` setting, unlike `DATENAME`. |
| 5.15 | `%` is a wildcard; `[%]` makes it a literal percent sign. |
| 5.16 | `TOP (5) WITH TIES` keeps rows tied with the 5th. |
| 5.18 | `<> 'Hall A'` drops NULL locations (NULL <> x is UNKNOWN), so `OR Location IS NULL`. |
| 5.19 | `NULLIF(TotalAmount, 0)` turns a zero total into NULL → no divide-by-zero. |
| 5.20 | Page 3 of 20 = `OFFSET 40`; `Id` as tie-breaker avoids duplicates between pages. |
| 5.21 | Keyset paging: `WHERE Id > @LastSeenId ORDER BY Id` seeks directly into the index. `OFFSET` must read and discard all previous rows, so page 10,000 would be slow. |
| 5.22 | `TOP 10` without `ORDER BY` returns *any* 10 rows. Needs `ORDER BY PaidAtUtc DESC`. |
| 5.23 | Lessons with the same trimmed title but different minutes would repeat under `DISTINCT`, so I group by title and use `MAX(EstimatedMinutes)` for the category. |
| 5.24 | `CONVERT(CHAR(7), DueAtUtc, 126)` gives `yyyy-mm`; `TOP (12)` after ordering by month DESC. |

---

## Task 6 — Reading the plan

**Operator explanations (right to left = data flow):**

- **Clustered Index Scan on `Invoices` (PK_Invoices)**: 76% of the cost..the dominant operator.. it reads the whole tale and applies the where filter while reading, becasue no index can ee on the two columns test
- **Compute Scalar**  builds `Remaining = TotalAmount - PaidAmount`. it is cheap becaue no IO operations
- **Adaptive Join (Inner Join)**  chooses between Hash Match and Nested Loops at run time
- **Sort (Top N Sort)**  sits **after** the join; keeps only the 15 rows needed for `TOP (15) ... ORDER BY Remaining DESC`.
- **Parallelism (Gather Streams)** — merges the parallel worker threads back into one stream (the plan ran in parallel).
- **Top** enforces `TOP (15)`.
- **Compute Scalar**  the `Urgency` CASE.
- **SELECT** returns the 15 rows.

**Where my guess was wrong:**
1. The guess said the join would be **Nested Loops + a seek** on StudentProfiles. The real plan used an **Adaptive Join** that chose the **Hash** path (an Index Scan on the unique index), leaving the Clustered Index Seek branch unused (0 executions).
2. The guess assumed a **single-threaded** plan; the real one ran in **parallel** (Gather Streams present; CPU ~650 ms far above elapsed ~130 ms).
3. The cardinality estimate was off: **401.6K actual vs 285.2K estimated (190%)** on the Invoices scan.
The one thing the guess got right: the dominant cost is the full **Clustered Index Scan on Invoices**, and the **Sort runs after the join**.

Screenshots: `screenshots/task6_io_time.png`, `screenshots/task6_plan.png`.

---

## Task 7 — Make it faster


| # | Problem | Fix |
|---|---------|-----|
| 7.1 | `YEAR()`/`MONTH()` are on the column | Range `>= '2026-03-01' AND < '2026-04-01'` |
| 7.2 | `DATEDIFF` on the column | `PaidAtUtc >= DATEADD(DAY,-30, midnight today)`  keeps the exact day meaning of `DATEDIFF(DAY…) <= 30` |
| 7.3 | `LEFT(col,3)` | `LIKE N'Abd%'` (trailing wildcard only) |
| 7.4 | `Id + 1 = 50001` | `Id = 50000` |
| 7.5 | `InvoiceNumber` is VARCHAR(30) but the literal is NVARCHAR → implicit conversion of the column (NVARCHAR has higher type precedence), `CONVERT_IMPLICIT` warning on SELECT. Measured: the column conversion forced a full scan (3,440 reads); the VARCHAR literal gave a seek (6 reads). | Same-type literal / parameter (`'LAB-INV-...'` without `N`) |
| 7.6 | `UPPER(Email)` + the DB collation is already case-insensitive | `Email = @Email` |
| 7.7 | `@x IS NULL OR col = @x` — one cached plan must work for NULL too | `OPTION (RECOMPILE)` (or dynamic SQL / IF) |
| 7.8 | My example: `DATEADD(DAY,30,CreatedAtUtc) < now` | `CreatedAtUtc < DATEADD(DAY,-30, now)` |

**Before/after logical reads (measured):**

| # | Before | After | Change |
|---|--------|-------|--------|
| 7.1 | Scan, 4,629 | Seek, 77 | -98% |
| 7.2 | Scan, 1,876 | Seek, 68 | -96% |
| 7.3 | Scan, 5,691 | Seek, 204 | -96% |
| 7.4 | Scan (parallel), 127,998 | Seek, 4 | -99.99% |
| 7.5 | Scan, 3,440 | Seek, 6 | -99.8% |
| 7.6 | Scan, 4,629 | Seek, 3 | -99.9% |
| 7.7 | Scan, 5,691 | Seek, 191 | -97% |
| 7.8 | Scan, 4,629 | 4,471 | nothing big I think |



---

## Task 8 — Spill

**What happened:** `SELECT … FROM @t ORDER BY Payload` where `@t` is a table variable holding ~1,048,576 wide rows. A table variable has no statistics, so the optimizer estimated **1 row**. A Sort needs a memory grant decided *before* the query starts, so it received the minimum. While running, the data did not fit, so the sort wrote pages to **tempdb**.

**Spill level:** Level 1 = one pass: the sort wrote its data to tempdb and read it back. Level 2 (and higher) = the spilled partitions did not fit either and had to be split and written again recursively — multiple extra passes over disk. (Hash spills are the same idea.) The warning shows *Spill Level*, *Spilled Threads*, *Written/Read pages*.

**Why slow:** tempdb is disk. Instead of one in-memory sort, SQL Server writes and re-reads the whole data set, adding I/O and extra waits (`IO_COMPLETION`, `SORT_…`) — and the memory grant cannot be changed mid-query.

**Fix (the cause is the wrong estimate):** use a `#temp table` (has statistics → correct estimate → correct grant) or add `OPTION (RECOMPILE)` so the statement sees the real row count (or run at compatibility level 150+, which has table-variable deferred compilation). After the fix: estimated ≈ actual rows, no warning.

Screenshots: `screenshots/task8_spill_warning.png`, `screenshots/task8_fixed.png`. **[FILL IN the spill level, estimated vs actual rows and the memory grant that you see.]**

---

## Task 9 — One of each

- **Hash Match (Aggregate)**: it reads all the rows and hashes
- The cheaper way: **Stream Aggregate**. it needs input "alredy stored" by the colum.. it just compares each row with the prevous without hash table
- `SELECT DISTINCT Id` (primary key): the plan is only a **Clustered Index Scan**. No aggregate operator: the unique key proves there are no duplicates, so the optimizer removes `DISTINCT` completely.

---

## Task 10 — Numbers (INT/BIGINT) vs GUIDs for ids

| | INT / BIGINT (identity/sequence) | GUID (UNIQUEIDENTIFIER) |
|---|---|---|
| Size | 4 / 8 bytes | 16 bytes — copied into **every** nonclustered index and every foreign key, so more memory, more reads |
| Clustered-index insert | Always at the end of the index: little fragmentation, fast | Random `NEWID()` inserts into the middle → page splits, fragmentation, cache misses; `NEWSEQUENTIALID()` / UUIDv7 fixes this mostly |
| Where it is created | Database (needs a round-trip to get the id after insert) | Anywhere: app, mobile, offline, other services — id known before the insert, easy batching |
| Merging / many databases / microservices | Collisions between systems | Globally unique, merges and replication are easy |
| Security / leaks | Guessable: `/invoice/1001` → `1002` (enumeration, reveals business volume) | Not guessable (not a security control on its own, but helps) |
| Readability, debugging | Easy to read, type and sort by creation time | Long and hard to read |
| Contention | Last-page "hot spot" at very high insert rates | Spreads inserts around |



