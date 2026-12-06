-- Deletes income / expense / detail rows that no bill links to.
-- They were left behind by older erase/migration runs and made search show duplicates.
-- Take a backup first (./db-backup.sh). Runs in one transaction.

START TRANSACTION;

-- Expenses not linked to any bill
CREATE TEMPORARY TABLE orphan_expense AS
SELECT e.id FROM expense e
 WHERE NOT EXISTS (SELECT 1 FROM bill_expenses be WHERE be.expenses_id = e.id);

-- Details belonging to those expenses
CREATE TEMPORARY TABLE orphan_detail AS
SELECT ed.details_id AS id FROM expense_details ed
  JOIN orphan_expense oe ON oe.id = ed.expense_id;

DELETE ed FROM expense_details ed JOIN orphan_expense oe ON oe.id = ed.expense_id;
DELETE d  FROM detail d           JOIN orphan_detail  od ON od.id = d.id;
DELETE e  FROM expense e          JOIN orphan_expense oe ON oe.id = e.id;

-- Details not linked to any expense
DELETE d FROM detail d
 WHERE NOT EXISTS (SELECT 1 FROM expense_details ed WHERE ed.details_id = d.id);

-- Incomes not linked to any bill
DELETE i FROM income i
 WHERE NOT EXISTS (SELECT 1 FROM bill_incomes bi WHERE bi.incomes_id = i.id);

DROP TEMPORARY TABLE orphan_expense;
DROP TEMPORARY TABLE orphan_detail;

COMMIT;
